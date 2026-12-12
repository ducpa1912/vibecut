"""B3: constant clip speed (0.25× to 4×).

A clip's speed lives in ``clips[i].overrides.speed``. Its length on the output
timeline is its source span over its speed, and everything that maps output
time to source time goes through that. Render reads the source span as at 1×
(so fill, blur and grade, and the fill cache, stay in source time) and then
retimes it with ``setpts`` and pitch-kept ``atempo``.
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import wave
from pathlib import Path

import numpy as np
import pytest

from duckcore import captions, edits, inkcheck, media, render
from duckcore.engine import pipeline, textfill


def _clip(start: float, end: float, speed: float | None = None, **extra) -> dict:
    clip = {"start": start, "end": end, "dur": round(end - start, 3), **extra}
    if speed is not None:
        clip["overrides"] = {"speed": speed}
    return clip


# ── The time map ──

def test_clip_length_is_the_source_span_over_the_speed() -> None:
    assert edits.clip_speed(_clip(0, 4)) == 1.0
    assert edits.clip_length(_clip(2, 6, 2.0)) == 2.0
    assert edits.clip_length(_clip(2, 6, 0.25)) == 16.0
    assert edits.clip_speed(_clip(0, 1, 9.0)) == 4.0  # a bad stored value is clamped
    assert edits.clip_speed({"start": 0, "end": 1, "overrides": {"speed": "fast"}}) == 1.0


@pytest.mark.parametrize("speed,chain", [
    (0.25, "atempo=0.5,atempo=0.5"),
    (0.5, "atempo=0.5"),
    (1.5, "atempo=1.5"),
    (3.0, "atempo=2,atempo=1.5"),
    (4.0, "atempo=2,atempo=2"),
])
def test_atempo_chain_keeps_each_stage_in_range(speed: float, chain: str) -> None:
    assert render.atempo_chain(speed) == chain


@pytest.mark.parametrize("speed", [0.25, 4.0])
def test_atempo_chain_keeps_pitch_and_divides_length_on_a_real_tone(tmp_path: Path, speed: float) -> None:
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        pytest.skip("ffmpeg is not available")
    out = tmp_path / "tone.wav"
    subprocess.run([
        ffmpeg, "-v", "error", "-f", "lavfi", "-i", "sine=frequency=440:duration=4:sample_rate=48000",
        "-af", render.atempo_chain(speed), "-ac", "1", str(out),
    ], check=True)
    with wave.open(str(out)) as handle:
        rate = handle.getframerate()
        samples = np.frombuffer(handle.readframes(handle.getnframes()), dtype="<i2").astype(np.float32)
    # atempo may end a few hundredths early; render pads with apad (see below).
    assert len(samples) / rate == pytest.approx(4.0 / speed, rel=0.01)
    spectrum = np.abs(np.fft.rfft(samples * np.hanning(len(samples))))
    peak = np.fft.rfftfreq(len(samples), 1 / rate)[int(np.argmax(spectrum))]
    assert peak == pytest.approx(440.0, abs=5.0)


# ── Setting a speed: captions stay on their words, later things move ──

def _edit() -> dict:
    return {
        "id": "ed_speed", "project_id": "prj_speed", "kind": "story", "start": 0.0, "end": 9.0,
        "clips": [_clip(0, 3), _clip(10, 14), _clip(20, 22)],
        "captions": {"cues": [
            {"id": "a", "start": 1.0, "end": 2.0, "text": "first"},
            {"id": "b", "start": 4.0, "end": 6.0, "text": "on clip two"},
            {"id": "c", "start": 7.5, "end": 8.5, "text": "after"},
        ]},
        "sfx": [
            {"id": "t", "kind": "text", "start": 5.0, "end": 7.0},
            {"id": "s", "kind": "sound", "start": 5.0, "end": 6.0},
        ],
        "audio_tracks": [{"id": "v", "kind": "voice", "start": 7.0, "duration": 3.0}],
        "voice": {"id": "v", "audio": "voice.wav"},
    }


def test_set_clip_speed_moves_the_timeline_through_the_new_lengths() -> None:
    edit = edits.set_clip_speed(_edit(), 1, 2.0)
    assert edit["clips"][1]["overrides"] == {"speed": 2.0}
    assert edit["end"] == 7.0
    cues = {cue["id"]: (cue["start"], cue["end"]) for cue in edit["captions"]["cues"]}
    assert cues == {"a": (1.0, 2.0), "b": (3.5, 4.5), "c": (5.5, 6.5)}
    effects = {item["id"]: (item["start"], item["end"]) for item in edit["sfx"]}
    assert effects["t"] == (4.0, 5.0)    # picture effect scales with its clip
    assert effects["s"] == (4.0, 5.0)    # sound keeps its own length
    assert edit["audio_tracks"][0] == {"id": "v", "kind": "voice", "start": 5.0, "duration": 3.0}
    assert edit["voice"]["start"] == 5.0


def test_back_to_normal_speed_restores_times_and_drops_the_override() -> None:
    edit = edits.set_clip_speed(_edit(), 1, 0.5)
    edit = edits.set_clip_speed(edit, 1, 1.0)
    assert "overrides" not in edit["clips"][1]
    assert [(cue["start"], cue["end"]) for cue in edit["captions"]["cues"]] == [
        (1.0, 2.0), (4.0, 6.0), (7.5, 8.5)]
    assert edit["end"] == 9.0


def test_set_clip_speed_refuses_out_of_range_values() -> None:
    for value, message in [
        (0.1, "Speed must be 0.25× to 4×."), (5, "Speed must be 0.25× to 4×."),
        ("x", "Speed must be a number."), (float("nan"), "Speed must be 0.25× to 4×."),
    ]:
        with pytest.raises(edits.EditError, match=re.escape(message)):
            edits.set_clip_speed(_edit(), 0, value)
    with pytest.raises(edits.EditError, match="Clip not found."):
        edits.set_clip_speed(_edit(), 9, 2)


def test_split_and_cut_read_output_time_through_the_speed(tmp_path: Path) -> None:
    edit = {"id": "ed_split", "project_id": "prj_speed", "kind": "story",
            "clips": [_clip(0, 2), _clip(10, 14, 2.0)], "updated": 1.0}
    edits.edit_path(tmp_path, "prj_speed", "ed_split").write_text(json.dumps(edit), encoding="utf-8")
    edit = edits.get_edit(tmp_path, "prj_speed", "ed_split")
    edit = edits.split_at(edit, tmp_path, 3.0)  # 1 s into the 2× clip = source 12
    assert [(clip["start"], clip["end"]) for clip in edit["clips"]] == [(0, 2), (10, 12.0), (12.0, 14)]
    assert all(clip["overrides"]["speed"] == 2.0 for clip in edit["clips"][1:])
    assert edit["end"] == 4.0

    edit = edits.cut_spans(edit, tmp_path, [(2.5, 3.0)])  # half a second of output in clip 2
    assert [(clip["start"], clip["end"]) for clip in edit["clips"]] == [(0, 2), (10, 11.0), (12.0, 14)]
    assert edit["end"] == 3.5


def test_move_keeps_captions_on_a_sped_clip(tmp_path: Path) -> None:
    edit = {"id": "ed_move", "project_id": "prj_speed", "kind": "story", "updated": 1.0,
            "clips": [_clip(0, 2), _clip(10, 14, 2.0)],
            "captions": {"cues": [{"id": "w", "start": 2.5, "end": 3.0, "text": "word"}]}}
    edits.edit_path(tmp_path, "prj_speed", "ed_move").write_text(json.dumps(edit), encoding="utf-8")
    edit = edits.move_clip(edits.get_edit(tmp_path, "prj_speed", "ed_move"), tmp_path, 1, 0)
    assert [(clip["start"], clip["end"]) for clip in edit["clips"]] == [(10, 14), (0, 2)]
    assert [(cue["start"], cue["end"]) for cue in edit["captions"]["cues"]] == [(0.5, 1.0)]


def test_generated_captions_land_on_the_sped_words(tmp_path: Path) -> None:
    edit = {"id": "ed_cap", "project_id": "prj_speed", "kind": "story",
            "clips": [_clip(0, 2), _clip(10, 14, 2.0)]}
    edits.edit_path(tmp_path, "prj_speed", "ed_cap").write_text(json.dumps(edit), encoding="utf-8")
    transcript = {"segments": [{"start": 12.0, "end": 13.0, "text": "hello there"}]}
    track = captions.generate(edit, transcript, tmp_path)
    (cue,) = track["cues"]
    # Source 12 s is 2 s into the 2× clip: output 2 + 1 = 3.
    assert cue["start"] == pytest.approx(3.0, abs=0.01)
    assert cue["end"] == pytest.approx(3.5, abs=0.05)


def test_leftover_check_skips_sped_clips_and_keeps_later_frames_aligned() -> None:
    edit = {"clips": [_clip(0, 2), _clip(10, 14, 2.0), _clip(20, 22)]}
    assert inkcheck.timeline(edit, 30.0) == [(0.0, 2.0, 0), (20.0, 22.0, 120)]


# ── Render: the source span as at 1×, then retimed ──

def _render(monkeypatch, tmp_path: Path, edit: dict, *, audio: bool = True, fills=None):
    commands: list[list[str]] = []
    monkeypatch.setattr(pipeline, "probe", lambda _source: {
        "width": 160, "height": 90, "fps": 30, "duration": 60.0})
    monkeypatch.setattr(render, "_fill_device", lambda _root: "cpu")
    monkeypatch.setattr(media, "ffmpeg", lambda: "ffmpeg")
    monkeypatch.setattr(media, "has_audio", lambda _path: audio)
    monkeypatch.setattr(render, "_audio_rate", lambda _path: 48000)
    monkeypatch.setattr(render, "remember_render_time", lambda *_args: None)

    def fake_run(command: list[str], *_args, **_kwargs) -> None:
        commands.append(command)
        output = Path(command[-1])
        output.parent.mkdir(parents=True, exist_ok=True)
        output.touch()

    monkeypatch.setattr(render, "_run", fake_run)
    render.render_edit({"id": "prj_speed", "source_path": "unused.mp4"}, edit, tmp_path, check=False)
    return [command for command in commands if "-ss" in command], commands


def _value(command: list[str], flag: str) -> str | None:
    return command[command.index(flag) + 1] if flag in command else None


def test_sped_clip_reads_its_source_span_and_retimes_it(monkeypatch, tmp_path: Path) -> None:
    edit = {"id": "ed_speed", "project_id": "prj_speed",
            "clips": [_clip(0, 3), _clip(10, 14, 2.0)]}
    draws, _commands = _render(monkeypatch, tmp_path, edit)
    normal, fast = draws
    assert (_value(normal, "-ss"), _value(normal, "-t")) == ("0.000000", "3.000000")
    assert "-af" not in normal and "setpts" not in _value(normal, "-vf")
    assert (_value(fast, "-ss"), _value(fast, "-t")) == ("10.000000", "4.000000")
    assert _value(fast, "-vf").endswith(",setpts=(PTS-STARTPTS)/2,fps=30")
    assert _value(fast, "-af") == "atempo=2,apad"
    assert "-shortest" in fast


def test_a_transition_into_a_sped_clip_borrows_speed_times_the_source(monkeypatch, tmp_path: Path) -> None:
    edit = {"id": "ed_speed", "project_id": "prj_speed",
            "clips": [_clip(0, 3, seam={"kind": "dissolve", "seconds": 1.0}), _clip(10, 14, 2.0)]}
    draws, _commands = _render(monkeypatch, tmp_path, edit, audio=False)
    spans = [(float(_value(c, "-ss")), float(_value(c, "-t"))) for c in draws]
    # Body A, A's tail (1 s), B's head (1 s of output = 2 s of source), body B.
    assert spans == [(0.0, 2.5), (2.5, 1.0), (9.0, 2.0), (11.0, 3.0)]


def test_fill_runs_on_the_same_source_span_at_any_speed(monkeypatch, tmp_path: Path) -> None:
    from duckcore import inkcheck as checker

    spans = []
    monkeypatch.setattr(checker, "build_inks", lambda *args, **kwargs: {})
    monkeypatch.setattr(render, "_inked_layers", lambda layers, inks, meta: (layers, {}))

    def capture(**kwargs):
        spans.append((kwargs["start"], kwargs["duration"]))
        return None

    monkeypatch.setattr(textfill, "prepare_span", capture)
    layer = {"id": "f", "kind": "fill", "enabled": True,
             "box": {"x": 0.4, "y": 0.4, "w": 0.1, "h": 0.1}, "ranges": [{"start": 0.0, "end": 30.0}]}
    for speed in (None, 2.0, 0.5):
        edit = {"id": "ed_speed", "project_id": "prj_speed", "clean": [layer],
                "clips": [_clip(10, 14, speed)]}
        _render(monkeypatch, tmp_path, edit)
    assert spans == [(10.0, 4.0)] * 3


# ── The screen ──

def _node(script: str) -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node is not available")
    result = subprocess.run([node, "--input-type=module", "-e", script],
                            capture_output=True, text=True, timeout=30,
                            cwd=Path(__file__).resolve().parents[1])
    assert result.returncode == 0, result.stderr
    return result.stdout


def test_timeline_model_maps_both_ways_through_the_speed() -> None:
    clips = [_clip(0, 4, 2.0), _clip(10, 12)]
    out = _node(
        "const m = await import('./static/duck/timeline-model.js');\n"
        f"const clips = {json.dumps(clips)};\n"
        "console.log(JSON.stringify([m.storyDuration(clips), m.timelineToSource(clips, 1),"
        " m.timelineToSource(clips, 3), m.sourceToTimeline(clips, 2), m.sourceToTimeline(clips, 11),"
        " m.storyRanges(clips).map(r => [r.start, r.end])]));"
    )
    assert json.loads(out) == [4, 2, 11, 1, 3, [[0, 2], [2, 4]]]


def test_speed_card_shows_the_selected_clip_speed() -> None:
    app = (Path(__file__).resolve().parents[1] / "static/duck/app.js").read_text(encoding="utf-8")
    parts = []
    for name in ("speedChoices", "speedLabel", "speedBadge", "speedCardMarkup"):
        start = app.index(f"function {name}(")
        parts.append(app[start:app.index("\n}\n", start) + 3])
    clips = [_clip(0, 4, 2.0), _clip(10, 12)]
    out = _node(
        "const { clipSpeed } = await import('./static/duck/timeline-model.js');\n"
        f"const state = {{edit: {{clips: {json.dumps(clips)}}}}};\n"
        "const esc = String; const storyClipLabel = (_c, i) => `S${i + 1}`;\n"
        "let picked = 0; const gradeClipIndex = () => picked;\n"
        + "".join(parts)
        + "const first = speedCardMarkup(); picked = 1; const second = speedCardMarkup();\n"
        "const sel = (html) => (html.match(/<option value=\"([^\"]*)\" selected>/) || [])[1];\n"
        "console.log(JSON.stringify([sel(first), sel(second), speedBadge(state.edit.clips[0]), speedBadge(state.edit.clips[1])]));"
    )
    first, second, badge, none = json.loads(out)
    assert (first, second) == ("2", "1")
    assert ">2×</span>" in badge
    assert none == ""
