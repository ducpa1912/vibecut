"""B1: loudness target on export. Signal audio only (sine or silence), no footage."""
from __future__ import annotations

import json
import shutil
import subprocess
import threading
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from duckcore import edits, media, render
from duckcore.main import create_app
from duckcore.store import ProjectStore

FFMPEG = shutil.which("ffmpeg")
needs_ffmpeg = pytest.mark.skipif(FFMPEG is None, reason="ffmpeg is not installed")


def _tone(path: Path, *, silent: bool = False) -> Path:
    """A 3 s, 48 kHz audio-only MP4: a 1 kHz sine at -30 dBFS, or silence."""
    source = "anullsrc=r=48000:cl=mono" if silent else "sine=frequency=1000:sample_rate=48000"
    command = [FFMPEG, "-y", "-v", "error", "-f", "lavfi", "-i", source, "-t", "3"]
    if not silent:
        command += ["-af", "volume=0.0316228"]
    subprocess.run(command + ["-c:a", "aac", "-b:a", "192k", str(path)], check=True)
    return path


def _measure(path: Path) -> dict:
    """Measure a file on its own, outside the code under test."""
    result = subprocess.run(
        [FFMPEG, "-hide_banner", "-nostdin", "-i", str(path), "-map", "0:a:0",
         "-af", "loudnorm=I=-23:TP=-1:LRA=11:print_format=json", "-f", "null", "-"],
        capture_output=True, text=True, check=True,
    )
    text = result.stderr
    return json.loads(text[text.rindex("{"):text.rindex("}") + 1])


def _edit(target) -> dict:
    return {"id": "ed_loud", "cut": {"loudness": {"target_lufs": target}}}


# --- stored setting ---

@pytest.mark.parametrize("target", [None, -14, -16, -23])
def test_set_cut_stores_an_allowed_target(target) -> None:
    out = edits.set_cut({"id": "ed_loud"}, loudness={"target_lufs": target})
    assert out["cut"]["loudness"] == {"target_lufs": target}


@pytest.mark.parametrize("target", [-15, "-14", -14.0, True, 0])
def test_set_cut_refuses_any_other_target(target) -> None:
    with pytest.raises(edits.EditError):
        edits.set_cut({"id": "ed_loud"}, loudness={"target_lufs": target})


def test_old_edits_have_no_target_and_render_off(tmp_path: Path) -> None:
    out = edits.set_cut({"id": "ed_loud"})
    assert "loudness" not in out["cut"]
    file = tmp_path / "mix.mp4"
    file.write_bytes(b"untouched")
    assert render._apply_loudness("ffmpeg", file, {"id": "ed_old", "cut": {}}) is None
    assert file.read_bytes() == b"untouched"


def test_cut_route_keeps_the_target(tmp_path: Path) -> None:
    source = tmp_path / "source.mp4"
    source.write_bytes(b"mock source")
    project = ProjectStore(tmp_path).create("Loudness", source)
    edit = {"id": "ed_route", "project_id": project["id"], "clips": [{"start": 0.0, "end": 1.0}]}
    edits.edit_path(tmp_path, project["id"], edit["id"]).write_text(json.dumps(edit), encoding="utf-8")
    with TestClient(create_app("test-token", tmp_path)) as client:
        url = f"/api/projects/{project['id']}/edits/{edit['id']}/cut"
        headers = {"Authorization": "Bearer test-token"}
        saved = client.patch(url, headers=headers, json={"loudness": {"target_lufs": -14}})
        refused = client.patch(url, headers=headers, json={"loudness": {"target_lufs": -15}})
    assert saved.status_code == 200, saved.text
    assert saved.json()["edit"]["cut"]["loudness"] == {"target_lufs": -14}
    assert refused.status_code == 400


# --- the two passes ---

def test_off_leaves_the_mix_byte_identical(tmp_path: Path) -> None:
    file = tmp_path / "mix.mp4"
    file.write_bytes(b"mix bytes")
    assert render._apply_loudness("ffmpeg", file, _edit(None)) is None
    assert file.read_bytes() == b"mix bytes"


@needs_ffmpeg
@pytest.mark.parametrize("target", [-14, -16, -23])
def test_tone_lands_on_target_with_true_peak_under_ceiling(tmp_path: Path, target: int) -> None:
    file = _tone(tmp_path / "tone.mp4")
    before = _measure(file)

    report = render._apply_loudness(FFMPEG, file, _edit(target))

    after = _measure(file)
    assert abs(float(after["input_i"]) - target) <= 0.5
    assert float(after["input_tp"]) <= -1.0
    assert report["target_lufs"] == target
    assert abs(report["before_lufs"] - float(before["input_i"])) <= 0.1
    assert abs(report["after_lufs"] - target) <= 0.5
    assert report["off_target"] is False
    probe = subprocess.run(
        [shutil.which("ffprobe") or "ffprobe", "-v", "error", "-select_streams", "a:0",
         "-show_entries", "stream=sample_rate", "-of", "csv=p=0", str(file)],
        capture_output=True, text=True, check=True,
    )
    assert probe.stdout.strip() == "48000"
    assert not list(tmp_path.glob(".*loudnorm*"))


@needs_ffmpeg
def test_silent_mix_is_left_alone_and_reported(tmp_path: Path) -> None:
    file = _tone(tmp_path / "silence.mp4", silent=True)
    original = file.read_bytes()

    report = render._apply_loudness(FFMPEG, file, _edit(-14))

    assert file.read_bytes() == original
    assert report == {"target_lufs": -14, "skipped": "silent"}


def test_no_audio_stream_is_left_alone_and_reported(tmp_path: Path, monkeypatch) -> None:
    file = tmp_path / "picture-only.mp4"
    file.write_bytes(b"picture only")
    monkeypatch.setattr(media, "has_audio", lambda _path: False)
    monkeypatch.setattr(render, "_run_output", lambda *_a, **_k: pytest.fail("no ffmpeg pass"))

    report = render._apply_loudness("ffmpeg", file, _edit(-14))

    assert file.read_bytes() == b"picture only"
    assert report == {"target_lufs": -14, "skipped": "no audio"}


@needs_ffmpeg
def test_cancel_before_either_pass_keeps_the_file(tmp_path: Path, monkeypatch) -> None:
    file = _tone(tmp_path / "tone.mp4")
    original = file.read_bytes()
    cancel = threading.Event()
    cancel.set()
    with pytest.raises(render.RenderCancelled):
        render._apply_loudness(FFMPEG, file, _edit(-14), cancel_event=cancel)
    assert file.read_bytes() == original

    # Cancel between the passes: pass 1 runs, pass 2 never starts.
    cancel.clear()
    real = render._run_output

    def measure_then_cancel(command, *args, **kwargs):
        text = real(command, *args, **kwargs)
        cancel.set()
        return text

    monkeypatch.setattr(render, "_run_output", measure_then_cancel)
    with pytest.raises(render.RenderCancelled):
        render._apply_loudness(FFMPEG, file, _edit(-14), cancel_event=cancel)
    assert file.read_bytes() == original
    assert not list(tmp_path.glob(".*loudnorm*"))


# --- the report the user sees ---

def test_done_message_shows_before_and_after(tmp_path: Path) -> None:
    output = tmp_path / "ed_1.mp4"
    output.with_suffix(".fill.json").write_text(json.dumps({
        "filled_clips": 0, "reused_clips": 0,
        "loudness": {"target_lufs": -14, "before_lufs": -21.3, "after_lufs": -14.0,
                     "true_peak_dbtp": -2.1, "off_target": False},
    }), encoding="utf-8")
    assert render._done_message(output) == "Render complete · Loudness −21.3 → −14.0 LUFS"


@pytest.mark.parametrize(("loudness", "tail"), [
    ({"target_lufs": -14, "skipped": "silent"}, " · Loudness: the mix is silent, left as is"),
    ({"target_lufs": -14, "skipped": "no audio"}, " · Loudness: no audio to match"),
    ({"target_lufs": -14, "before_lufs": -3.0, "after_lufs": -12.8, "true_peak_dbtp": -1.0,
      "off_target": True},
     " · Loudness −3.0 → −12.8 LUFS (peak limit kept it off −14)"),
])
def test_done_message_says_when_loudness_did_not_land(tmp_path: Path, loudness, tail) -> None:
    output = tmp_path / "ed_2.mp4"
    output.with_suffix(".fill.json").write_text(
        json.dumps({"filled_clips": 0, "loudness": loudness}), encoding="utf-8",
    )
    assert render._done_message(output) == "Render complete" + tail


def test_render_matches_loudness_once_and_reports_it(tmp_path: Path, monkeypatch) -> None:
    from duckcore.engine import pipeline

    calls: list[tuple] = []

    def fake_loudness(ffmpeg, output, edit, progress=None, cancel_event=None):
        calls.append((Path(output).name, edit["cut"]["loudness"]["target_lufs"]))
        return {"target_lufs": -14, "before_lufs": -21.3, "after_lufs": -14.0,
                "true_peak_dbtp": -2.0, "off_target": False}

    def fake_run(command, *_args, **_kwargs) -> None:
        output = Path(command[-1])
        output.parent.mkdir(parents=True, exist_ok=True)
        output.touch()

    monkeypatch.setattr(pipeline, "probe", lambda _source: {"width": 160, "height": 90, "fps": 30.0, "duration": 2.0})
    monkeypatch.setattr(render, "_fill_device", lambda _root: "cpu")
    monkeypatch.setattr(media, "ffmpeg", lambda: "ffmpeg")
    monkeypatch.setattr(media, "has_audio", lambda _path: False)
    monkeypatch.setattr(render, "remember_render_time", lambda *_args: None)
    monkeypatch.setattr(render, "_run", fake_run)
    monkeypatch.setattr(render, "_apply_loudness", fake_loudness)
    project = {"id": "prj_loud", "source_path": "unused-source.mp4"}
    edit = {"id": "ed_wire", "project_id": "prj_loud",
            "cut": {"loudness": {"target_lufs": -14}},
            "clips": [{"start": 0.0, "end": 1.0}, {"start": 1.0, "end": 2.0}]}

    output = render.render_edit(project, edit, tmp_path, check=False)

    assert calls == [(output.name, -14)]
    summary = json.loads(output.with_suffix(".fill.json").read_text(encoding="utf-8"))
    assert summary["loudness"]["after_lufs"] == -14.0
    assert render._done_message(output) == "Render complete · Loudness −21.3 → −14.0 LUFS"


def test_a_cut_save_without_loudness_keeps_the_target() -> None:
    edit = edits.set_cut({"id": "ed_keep"}, loudness={"target_lufs": -16})
    edit = edits.set_cut(edit, aspect="9:16")
    assert edit["cut"]["loudness"] == {"target_lufs": -16}


@pytest.mark.parametrize(("cut", "selected"), [
    ({}, ""),
    ({"loudness": {"target_lufs": None}}, ""),
    ({"loudness": {"target_lufs": -14}}, "-14"),
    ({"loudness": {"target_lufs": -23}}, "-23"),
])
def test_render_screen_select_shows_the_stored_target(cut: dict, selected: str) -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node is not available")
    app = (Path(__file__).resolve().parents[1] / "static/duck/app.js").read_text(encoding="utf-8")
    start = app.index("function loudnessControl()")
    body = app[start:app.index("\n}\n", start) + 3]
    script = (f"const state = {{edit: {{cut: {json.dumps(cut)}}}}};\n{body}\n"
              "const html = loudnessControl();\n"
              "const picked = html.match(/<option value=\"([^\"]*)\" selected>/g) || [];\n"
              "console.log(JSON.stringify(picked.map(o => o.match(/value=\"([^\"]*)\"/)[1])));")
    result = subprocess.run([node, "-e", script], capture_output=True, text=True, timeout=30)
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout) == [selected]
