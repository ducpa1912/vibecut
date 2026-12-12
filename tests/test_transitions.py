"""B2: transitions between clips (dissolve, dip to black, wipe).

A transition is stored on the clip it leaves (``clips[i].seam``) and is centred
on the join: it borrows picture past both clips' edges, so the cut keeps its
length and captions, Clean, voice and effects keep their times. Only the seam
span is re-encoded; an all-cut edit renders exactly as before.
"""
from __future__ import annotations

import json
import math
import re
import shutil
import subprocess
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from duckcore import edits, media, render
from duckcore.engine import pipeline
from duckcore.main import create_app


FPS = 30.0


def _clip(start: float, end: float, **extra) -> dict:
    return {"start": start, "end": end, "dur": round(end - start, 3), **extra}


# ── The plan: centred, limited by handles and clip length, whole frames ──

def test_handles_come_from_the_source_and_the_beat_file() -> None:
    assert render.clip_handles(_clip(2.0, 5.0), source_length=10.0) == (2.0, 5.0)
    beat = {"kind": "media", "media": "video", "file": "b.mp4", "offset": 1.0, "start": 0.0, "end": 3.0}
    assert render.clip_handles(beat, source_length=10.0, media_length=6.0) == (1.0, 2.0)
    image = {"kind": "media", "media": "image", "file": "i.png", "start": 0.0, "end": 3.0}
    assert render.clip_handles(image, source_length=10.0) == (math.inf, math.inf)


def test_a_dissolve_with_room_keeps_its_length_in_whole_frames() -> None:
    clips = [_clip(2.0, 5.0, seam={"kind": "dissolve", "seconds": 1.0}), _clip(6.0, 9.0)]
    plan = render.transition_plan(clips, [(2.0, 5.0), (6.0, 1.0)], FPS)
    assert plan == [{
        "kind": "dissolve", "filter": "fade", "half": 0.5,
        "requested": 1.0, "seconds": 1.0, "shortened": False,
    }]


def test_frame_rounding_alone_is_not_called_shortened() -> None:
    clips = [_clip(2.0, 5.0, seam={"kind": "dip", "seconds": 0.5}), _clip(6.0, 9.0)]
    seam = render.transition_plan(clips, [(2.0, 5.0), (6.0, 1.0)], FPS)[0]
    assert seam["filter"] == "fadeblack"
    assert seam["half"] * FPS == pytest.approx(round(seam["half"] * FPS))
    assert seam["seconds"] <= 0.5
    assert seam["shortened"] is False


def test_too_little_handle_shortens_the_transition() -> None:
    # Clip B starts 0.2 s into the source: only 0.2 s to borrow before it.
    clips = [_clip(2.0, 5.0, seam={"kind": "wipe", "seconds": 1.0}), _clip(0.2, 3.0)]
    seam = render.transition_plan(clips, [(2.0, 5.0), (0.2, 7.0)], FPS)[0]
    assert seam["filter"] == "wipeleft"
    assert seam["half"] == pytest.approx(0.2)
    assert seam["seconds"] == pytest.approx(0.4)
    assert seam["shortened"] is True


def test_a_short_clip_limits_the_transition_and_no_handle_falls_back_to_a_cut() -> None:
    clips = [_clip(2.0, 2.5, seam={"kind": "dissolve", "seconds": 2.0}), _clip(6.0, 9.0)]
    seam = render.transition_plan(clips, [(2.0, 5.0), (6.0, 1.0)], FPS)[0]
    assert seam["half"] <= 0.25 - 0.04
    assert seam["shortened"] is True

    clips = [_clip(2.0, 5.0, seam={"kind": "dissolve", "seconds": 1.0}), _clip(0.0, 3.0)]
    seam = render.transition_plan(clips, [(2.0, 5.0), (0.0, 7.0)], FPS)[0]
    assert seam["half"] == 0.0
    assert seam["shortened"] is True


def test_cut_and_unknown_kinds_plan_no_transition() -> None:
    clips = [_clip(0, 2, seam={"kind": "cut"}), _clip(2, 4, seam={"kind": "spin"}), _clip(4, 6)]
    assert render.transition_plan(clips, [(5, 5)] * 3, FPS) == [None, None]


# ── Where it is stored: on the clip it leaves ──

def test_set_clip_seam_validates_and_cut_removes_it() -> None:
    edit = {"clips": [_clip(0, 2), _clip(2, 4)]}
    edits.set_clip_seam(edit, 0, "Dissolve", 0.5)
    assert edit["clips"][0]["seam"] == {"kind": "dissolve", "seconds": 0.5}
    edits.set_clip_seam(edit, 0, "cut")
    assert "seam" not in edit["clips"][0]

    for args, message in [
        ((5, "dissolve", 0.5), "Clip not found."),
        ((1, "dissolve", 0.5), "The last clip has no next clip to blend into."),
        ((0, "spin", 0.5), "Transition must be cut, dissolve, dip or wipe."),
        ((0, "dip", 0.05), "Transition length must be 0.1 to 2.0 seconds."),
        ((0, "dip", 3), "Transition length must be 0.1 to 2.0 seconds."),
        ((0, "dip", "long"), "Transition length must be a number of seconds."),
    ]:
        with pytest.raises(edits.EditError, match=re.escape(message)):
            edits.set_clip_seam(edit, *args)
    assert "seam" not in edit["clips"][0]


def test_a_split_keeps_the_seam_on_the_half_that_ends_the_clip() -> None:
    clip = _clip(2.0, 6.0, seam={"kind": "dissolve", "seconds": 0.5})
    first = edits._slice_clip(clip, 0.0, 1.5)
    second = edits._slice_clip(clip, 1.5, 4.0)
    assert "seam" not in first
    assert second["seam"] == {"kind": "dissolve", "seconds": 0.5}


def test_seam_route_saves_and_rejects(tmp_path: Path) -> None:
    edit_path = edits.edit_path(tmp_path, "prj_seam", "ed_seam")
    edit_path.write_text(json.dumps({
        "id": "ed_seam", "project_id": "prj_seam",
        "clips": [_clip(0, 2), _clip(2, 4)],
    }), encoding="utf-8")
    base = "/api/projects/prj_seam/edits/ed_seam/clips"
    auth = {"Authorization": "Bearer test-token"}
    with TestClient(create_app("test-token", tmp_path)) as client:
        saved = client.patch(base + "/0/seam", headers=auth, json={"kind": "wipe", "seconds": 0.8})
        assert saved.status_code == 200
        assert saved.json()["edit"]["clips"][0]["seam"] == {"kind": "wipe", "seconds": 0.8}
        assert edits.get_edit(tmp_path, "prj_seam", "ed_seam")["clips"][0]["seam"]["kind"] == "wipe"
        assert client.patch(base + "/1/seam", headers=auth, json={"kind": "wipe"}).status_code == 400
        assert client.patch(base + "/7/seam", headers=auth, json={"kind": "wipe"}).status_code == 404
        assert client.patch(base + "/0/seam", json={"kind": "wipe"}).status_code in (401, 403)


# ── Render: only the seam span re-encodes; all-cut stays byte for byte ──

def _render_commands(monkeypatch, tmp_path: Path, edit: dict, *, audio: bool = False):
    commands: list[list[str]] = []
    listings: list[list[str]] = []

    monkeypatch.setattr(pipeline, "probe", lambda _source: {
        "width": 160, "height": 90, "fps": 30, "duration": 20.0})
    monkeypatch.setattr(render, "_fill_device", lambda _root: "cpu")
    monkeypatch.setattr(media, "ffmpeg", lambda: "ffmpeg")
    monkeypatch.setattr(media, "has_audio", lambda _path: audio)
    monkeypatch.setattr(render, "_audio_rate", lambda _path: 44100)
    monkeypatch.setattr(render, "remember_render_time", lambda *_args: None)

    def fake_run(command: list[str], *_args, **_kwargs) -> None:
        commands.append(command)
        if "concat" in command:
            listing = Path(command[command.index("-i") + 1])
            listings.append([
                Path(line[len("file '"):-1]).name
                for line in listing.read_text(encoding="utf-8").splitlines()
            ])
        output = Path(command[-1])
        output.parent.mkdir(parents=True, exist_ok=True)
        output.touch()

    monkeypatch.setattr(render, "_run", fake_run)
    project = {"id": "prj_seam", "source_path": "unused-source.mp4"}
    output = render.render_edit(project, edit, tmp_path, check=False)
    return commands, listings, output


def _span(command: list[str]) -> tuple[float, float]:
    return float(command[command.index("-ss") + 1]), float(command[command.index("-t") + 1])


def _edit(seam: dict | None = None) -> dict:
    first = _clip(2.0, 5.0, **({"seam": seam} if seam else {}))
    return {"id": "ed_seam", "project_id": "prj_seam", "clips": [first, _clip(8.0, 11.0)]}


def test_all_cut_edit_renders_exactly_as_before(monkeypatch, tmp_path: Path) -> None:
    commands, listings, _output = _render_commands(monkeypatch, tmp_path, _edit({"kind": "cut"}))
    draws = [command for command in commands if "-ss" in command]
    assert [_span(command) for command in draws] == [(2.0, 3.0), (8.0, 3.0)]
    assert not any("-filter_complex" in command for command in commands)
    assert len(listings) == 1 and len(listings[0]) == 2
    assert all(re.fullmatch(r"\.ed_seam_000[01]_plain\.mp4", name) for name in listings[0])


def test_dissolve_renders_bodies_and_one_blended_seam_span(monkeypatch, tmp_path: Path) -> None:
    commands, listings, output = _render_commands(
        monkeypatch, tmp_path, _edit({"kind": "dissolve", "seconds": 1.0}))
    draws = [_span(command) for command in commands if "-ss" in command]
    # Body A ends 0.5 s early, A's tail runs 0.5 s past its end, B's head
    # starts 0.5 s early, and body B starts 0.5 s late: total length unchanged.
    assert draws == [
        (2.0, 2.5),
        (4.5, 1.0),
        (7.5, 1.0),
        (8.5, 2.5),
    ]
    assert sum(length for _start, length in (draws[0], draws[3])) + 1.0 == pytest.approx(6.0)
    joins = [command for command in commands if "-filter_complex" in command]
    assert len(joins) == 1
    graph = joins[0][joins[0].index("-filter_complex") + 1]
    assert "xfade=transition=fade:duration=1.000000:offset=0" in graph
    assert "acrossfade" not in graph  # no audio in this source
    assert listings == [[
        ".ed_seam_0000_plain.mp4", ".ed_seam_0000_seam.mp4", ".ed_seam_0001_plain.mp4",
    ]]
    summary = json.loads(output.with_suffix(".fill.json").read_text(encoding="utf-8"))
    assert summary["transitions"] == {"count": 1, "shortened": []}
    # The tail and head spans are temporary.
    assert not list((tmp_path / "projects" / "prj_seam" / "renders").glob(".*.a.mp4"))
    assert not list((tmp_path / "projects" / "prj_seam" / "renders").glob(".*.b.mp4"))


def test_seam_audio_crossfades_at_the_tail_rate(monkeypatch, tmp_path: Path) -> None:
    commands, _listings, _output = _render_commands(
        monkeypatch, tmp_path, _edit({"kind": "dip", "seconds": 0.4}), audio=True)
    join = next(command for command in commands if "-filter_complex" in command)
    graph = join[join.index("-filter_complex") + 1]
    assert "xfade=transition=fadeblack:duration=0.400000" in graph
    assert "[aa][ab]acrossfade=d=0.400000[au]" in graph
    assert join[join.index("-ar") + 1] == "44100"
    assert ["-map", "[au]"] == join[join.index("[au]") - 1:join.index("[au]") + 1]


def test_shortened_transition_is_reported_in_the_done_message(monkeypatch, tmp_path: Path) -> None:
    edit = _edit({"kind": "dissolve", "seconds": 2.0})
    edit["clips"][1] = _clip(0.3, 3.0)
    _commands, _listings, output = _render_commands(monkeypatch, tmp_path, edit)
    summary = json.loads(output.with_suffix(".fill.json").read_text(encoding="utf-8"))
    assert summary["transitions"]["shortened"] == [{"seam": 1, "requested": 2.0, "seconds": 0.6}]
    assert render._done_message(output).endswith(" · 1 transition shortened to fit")


# ── The screen: the transition card shows the stored seam ──

def _node_eval(script: str) -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node is not available")
    result = subprocess.run([node, "-e", script], capture_output=True, text=True, timeout=30)
    assert result.returncode == 0, result.stderr
    return result.stdout


def _app_functions(*names: str) -> str:
    app = (Path(__file__).resolve().parents[1] / "static/duck/app.js").read_text(encoding="utf-8")
    parts = []
    for name in names:
        begin = app.index(f"function {name}(")
        parts.append(app[begin:app.index("\n}\n", begin) + 3])
    return "".join(parts)


def test_transition_card_and_timeline_marker_show_the_stored_seam() -> None:
    clips = [_clip(0, 2, seam={"kind": "wipe", "seconds": 0.8}), _clip(2, 4)]
    script = (
        f"const state = {{edit: {{clips: {json.dumps(clips)}}}}};\n"
        "const esc = (v) => String(v);\n"
        "let picked = 0; const gradeClipIndex = () => picked;\n"
        + _app_functions("seamKinds", "clipSeam", "seamCardMarkup", "seamMarkers")
        + "const card = seamCardMarkup(); picked = 1; const last = seamCardMarkup();\n"
        "console.log(JSON.stringify({\n"
        "  kind: (card.match(/<option value=\"([^\"]*)\" selected>/) || [])[1],\n"
        "  seconds: (card.match(/id=\"seam-seconds\"[^>]*value=\"([^\"]*)\"/) || [])[1],\n"
        "  last: /Select a clip that has another clip after it/.test(last),\n"
        "  endMarker: seamMarkers(0, 2), startMarker: seamMarkers(1, 2) }));"
    )
    shown = json.loads(_node_eval(script))
    assert shown["kind"] == "wipe"
    assert shown["seconds"] == "0.8"
    assert shown["last"] is True
    assert 'class="clip-seam-marker is-end" style="width:20.00%"' in shown["endMarker"]
    assert 'class="clip-seam-marker is-start" style="width:20.00%"' in shown["startMarker"]
