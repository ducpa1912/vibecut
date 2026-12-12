from __future__ import annotations

import copy
import json
import re
import shutil
import subprocess
from pathlib import Path

import numpy as np
import pytest
from fastapi.testclient import TestClient

from duckcore import edits, grade, ink, inkcheck, media, render
from duckcore.engine import textfill
from duckcore.engine import pipeline
from duckcore.main import create_app
from duckcore.store import ProjectStore


def test_legacy_edits_resolve_whole_cut_without_migration(tmp_path: Path) -> None:
    legacy_grade = {"exposure": 25, "saturation": -10}
    value = {
        "id": "ed_legacy",
        "project_id": "prj_legacy",
        "cut": {"grade": legacy_grade},
        "clips": [{"start": 0.0, "end": 1.0}],
    }
    path = edits.edit_path(tmp_path, "prj_legacy", "ed_legacy")
    original = json.dumps(value)
    path.write_text(original, encoding="utf-8")

    loaded = edits.get_edit(tmp_path, "prj_legacy", "ed_legacy")

    assert edits.resolve(loaded, 0, "grade") == legacy_grade
    assert "overrides" not in loaded["clips"][0]
    assert path.read_text(encoding="utf-8") == original


def test_resolve_prefers_present_clip_grade_and_falls_back_for_other_clips() -> None:
    edit = {
        "cut": {"grade": {"look": "Mono"}},
        "clips": [
            {},
            {"overrides": {"grade": {"look": "Teal and orange"}}},
        ],
    }

    assert edits.resolve(edit, 0, "grade") == {"look": "Mono"}
    assert edits.resolve(edit, 1, "grade") == {"look": "Teal and orange"}


def test_grade_route_applies_clip_override_and_back_to_whole_cut(tmp_path: Path) -> None:
    edit_path = edits.edit_path(tmp_path, "prj_scope", "ed_scope")
    edit_path.write_text(json.dumps({
        "id": "ed_scope",
        "project_id": "prj_scope",
        "source": {"fps": 30, "duration": 3},
        "cut": {"grade": {"look": "Mono"}},
        "clips": [
            {"start": 0.0, "end": 1.0},
            {"start": 1.0, "end": 2.0},
            {"start": 2.0, "end": 3.0},
        ],
    }), encoding="utf-8")
    base = "/api/projects/prj_scope/edits/ed_scope"
    auth = {"Authorization": "Bearer test-token"}

    with TestClient(create_app("test-token", tmp_path)) as client:
        whole = client.get(base + "/grade/cube", headers=auth).json()
        changed = client.patch(
            base + "/clips/1/grade", headers=auth,
            json={"grade": {"look": "Teal and orange", "look_strength": 75}},
        )
        assert changed.status_code == 200
        assert changed.json()["edit"]["clips"][1]["overrides"]["grade"]["look"] == "Teal and orange"
        assert client.get(base + "/grade/cube?clip_index=0", headers=auth).json()["hash"] == whole["hash"]
        assert client.get(base + "/grade/cube?clip_index=1", headers=auth).json()["hash"] != whole["hash"]

        cleared = client.delete(base + "/clips/1/grade", headers=auth)
        assert cleared.status_code == 200
        assert "overrides" not in cleared.json()["edit"]["clips"][1]
        assert client.get(base + "/grade/cube?clip_index=1", headers=auth).json()["hash"] == whole["hash"]
        assert client.patch(base + "/clips/9/grade", headers=auth,
                            json={"grade": {"look": "Mono"}}).status_code == 404


def _render_segment_commands(
    monkeypatch, tmp_path: Path, edit: dict, *, check: bool = False,
) -> dict[int, list[str]]:
    commands: list[list[str]] = []

    monkeypatch.setattr(pipeline, "probe", lambda _source: {"width": 160, "height": 90, "fps": 30})
    monkeypatch.setattr(render, "_fill_device", lambda _root: "cpu")
    monkeypatch.setattr(media, "ffmpeg", lambda: "ffmpeg")
    monkeypatch.setattr(media, "has_audio", lambda _path: False)
    monkeypatch.setattr(render, "remember_render_time", lambda *_args: None)
    monkeypatch.setattr(render, "remember_check_time", lambda *_args: None)

    def fake_run(command: list[str], *_args, **_kwargs) -> None:
        commands.append(command)
        output = Path(command[-1])
        output.parent.mkdir(parents=True, exist_ok=True)
        output.touch()

    monkeypatch.setattr(render, "_run", fake_run)
    project = {"id": "prj_scope", "source_path": "unused-source.mp4"}
    render.render_edit(project, edit, tmp_path, check=check)
    return {
        int(match.group(1)): command
        for command in commands
        if (match := re.fullmatch(r"\.ed_scope_(\d{4})_[0-9a-f]{64}\.mp4", Path(command[-1]).name))
    }


def test_render_uses_distinct_cached_cubes_and_invalidates_only_changed_clip(
    tmp_path: Path, monkeypatch,
) -> None:
    base = {
        "id": "ed_scope",
        "project_id": "prj_scope",
        "source": {"fps": 30, "duration": 3},
        "clips": [
            {"start": 0.0, "end": 1.0},
            {"start": 1.0, "end": 2.0},
            {"start": 2.0, "end": 3.0},
        ],
        "cut": {"grade": {"look": "Mono"}},
    }

    before = _render_segment_commands(monkeypatch, tmp_path, base)
    changed_edit = json.loads(json.dumps(base))
    changed_edit["clips"][1]["overrides"] = {"grade": {"look": "Teal and orange"}}
    after = _render_segment_commands(monkeypatch, tmp_path, changed_edit)

    assert before[0][-1] == after[0][-1]
    assert before[2][-1] == after[2][-1]
    assert before[1][-1] != after[1][-1]
    assert len(list((tmp_path / "grade-cache").glob("*.cube"))) == 2
    assert len({
        command[command.index("-vf") + 1].split("lut3d=file=", 1)[1].split(":interp", 1)[0]
        for command in after.values()
    }) == 2
    assert after[0][after[0].index("-vf") + 1] == after[2][after[2].index("-vf") + 1]


def test_mixed_grade_check_reads_each_clip_with_its_own_cube(tmp_path: Path, monkeypatch) -> None:
    edit = {
        "id": "ed_scope",
        "project_id": "prj_scope",
        "source": {"fps": 30, "duration": 3},
        "clips": [
            {"start": 0.0, "end": 1.0},
            {"start": 1.0, "end": 2.0},
            {"start": 2.0, "end": 3.0},
        ],
        "cut": {"grade": {"look": "Mono"}},
    }
    edit["clips"][1]["overrides"] = {"grade": {"look": "Teal and orange"}}
    checked: list[tuple[dict, object]] = []

    def fake_check(_output, scoped_edit, _meta, **kwargs) -> dict:
        checked.append((scoped_edit, kwargs["size"]))
        return {"frames": 1, "hits": [], "times": [], "flicker": {}, "unchecked": [], "layers": 0}

    monkeypatch.setattr(inkcheck, "build_inks", lambda *_args, **_kwargs: {})
    monkeypatch.setattr(inkcheck, "check", fake_check)

    _render_segment_commands(monkeypatch, tmp_path, edit, check=True)

    assert len(checked) == 3
    chains = [view.chain for _scoped_edit, view in checked]
    assert chains[0] == chains[2]
    assert chains[0] != chains[1]
    assert [row["start"] for _edit, _view in checked for row in _edit["clips"] if row.get("kind") != "media"] == [0.0, 1.0, 2.0]
    assert checked[1][0]["clips"][0]["kind"] == "media"
    assert checked[1][0]["clips"][0]["end"] == 1.0
    assert checked[2][0]["clips"][0]["end"] == 2.0


@pytest.fixture
def preview_case(tmp_path: Path, monkeypatch):
    source = tmp_path / "source.mp4"
    source.write_bytes(b"mock source")
    project = ProjectStore(tmp_path).create("Preview grade", source)
    edit = {
        "id": "ed_preview",
        "project_id": project["id"],
        "cut": {"grade": {"look": "Mono"}},
        "clips": [
            {"start": 0.0, "end": 1.0},
            {"start": 1.0, "end": 2.0,
             "overrides": {"grade": {"look": "Teal and orange"}}},
            {"start": 1.0, "end": 2.0},
        ],
    }
    edits.edit_path(tmp_path, project["id"], edit["id"]).write_text(
        json.dumps(edit), encoding="utf-8",
    )
    commands: list[list[str]] = []
    jpeg = b"\xff\xd8mock preview\xff\xd9"

    def fake_run(command: list[str]) -> None:
        commands.append(command)
        Path(command[-1]).write_bytes(jpeg)

    monkeypatch.setattr(pipeline, "probe", lambda _source: {"width": 160, "height": 90, "fps": 30})
    monkeypatch.setattr(render, "_fill_device", lambda _root: "cpu")
    monkeypatch.setattr(media, "ffmpeg", lambda: "ffmpeg")
    monkeypatch.setattr(render, "_run", fake_run)
    return project, edit, commands, jpeg


@pytest.mark.parametrize(("when", "clip_index", "expected_look"), [
    (0.5, None, "Mono"),
    (1.5, None, "Teal and orange"),
    (1.5, 2, "Mono"),
])
def test_clean_preview_route_uses_effective_clip_grade(
    tmp_path: Path, preview_case, when: float, clip_index: int | None, expected_look: str,
) -> None:
    project, edit, commands, jpeg = preview_case
    params = {"time": when, "t": "test-token"}
    if clip_index is not None:
        params["clip_index"] = clip_index

    with TestClient(create_app("test-token", tmp_path)) as client:
        response = client.get(
            f"/api/projects/{project['id']}/edits/{edit['id']}/clean/preview", params=params,
        )

    assert response.status_code == 200, response.text
    assert response.headers["content-type"] == "image/jpeg"
    assert response.content == jpeg
    assert len(commands) == 1
    cube = grade.bake({"look": expected_look}, tmp_path)
    assert cube is not None
    chain = commands[0][commands[0].index("-vf") + 1]
    assert grade.filter_for(cube) in chain
    assert chain.count("lut3d=") == 1


@pytest.mark.parametrize(("when", "expected_look"), [
    (0.5, "Mono"),
    (1.5, "Teal and orange"),
])
def test_render_frame_infers_clip_grade_for_legacy_callers(
    tmp_path: Path, preview_case, when: float, expected_look: str,
) -> None:
    project, edit, commands, jpeg = preview_case
    output = tmp_path / "legacy-preview.jpg"

    assert render.render_frame(project, edit, tmp_path, output, when=when) == output

    assert output.read_bytes() == jpeg
    assert len(commands) == 1
    cube = grade.bake({"look": expected_look}, tmp_path)
    assert cube is not None
    chain = commands[0][commands[0].index("-vf") + 1]
    assert grade.filter_for(cube) in chain
    assert chain.count("lut3d=") == 1


def _with_beat_first(tmp_path: Path, edit: dict) -> dict:
    """Put an inserted beat first. Its own 0-5 s range overlaps source time."""
    beat = {
        "scene": None, "kind": "media", "media": "video", "file": "story/beat.mp4",
        "start": 0.0, "end": 5.0, "dur": 5.0,
        "overrides": {"grade": {"look": "Teal and orange"}},
    }
    edit = {**edit, "clips": [beat, {"start": 0.0, "end": 1.0}, {"start": 1.0, "end": 2.0}]}
    edits.edit_path(tmp_path, edit["project_id"], edit["id"]).write_text(
        json.dumps(edit), encoding="utf-8",
    )
    return edit


def test_clean_preview_by_source_time_skips_an_inserted_beat(tmp_path: Path, preview_case) -> None:
    project, edit, commands, _jpeg = preview_case
    edit = _with_beat_first(tmp_path, edit)

    with TestClient(create_app("test-token", tmp_path)) as client:
        response = client.get(
            f"/api/projects/{project['id']}/edits/{edit['id']}/clean/preview",
            params={"time": 1.5, "t": "test-token"},
        )

    assert response.status_code == 200, response.text
    cube = grade.bake({"look": "Mono"}, tmp_path)
    chain = commands[0][commands[0].index("-vf") + 1]
    assert grade.filter_for(cube) in chain


def test_render_frame_by_source_time_skips_an_inserted_beat(tmp_path: Path, preview_case) -> None:
    project, edit, commands, _jpeg = preview_case
    edit = _with_beat_first(tmp_path, edit)

    render.render_frame(project, edit, tmp_path, tmp_path / "beat-preview.jpg", when=1.5)

    cube = grade.bake({"look": "Mono"}, tmp_path)
    chain = commands[0][commands[0].index("-vf") + 1]
    assert grade.filter_for(cube) in chain
    assert "-ss" in commands[0]
    assert float(commands[0][commands[0].index("-ss") + 1]) >= 1.0


# --- Fix 1: mixed grades must prepare Clean ink exactly like one grade ---

_INK_META = {"width": 320, "height": 240, "fps": 30.0, "duration": 4.0}


def _known_ink() -> ink.Ink:
    mask = np.zeros((29, 119), dtype=bool)
    mask[5:25, 20:40:2] = True
    mask[5:25, 60:80:2] = True
    return ink.Ink(
        mask=mask, rect=(50, 90, 170, 120), first=30, last=59, fps=30.0,
        glyphs=((20, 39), (60, 79)), spans=((30, 59), (30, 74)),
    )


def _known_layer() -> dict:
    return {
        "id": "cl_a", "kind": "fill", "enabled": True, "tracklet_id": "tr_a",
        "box": {"x": 60 / 320, "y": 92 / 240, "w": 100 / 320, "h": 24 / 240},
        "ranges": [{"start": 1.0, "end": 1.9}],
        "track": [{"t": 1.2, "box": {"x": 0.2, "y": 0.4, "w": 0.3, "h": 0.1}}],
    }


def _prepared_edit(tmp_path: Path, monkeypatch, edit: dict) -> tuple[list[dict], dict, int]:
    """Run render_edit with known ink; capture what prepare_span receives."""
    built: list[int] = []
    prepared: list[tuple] = []

    def fake_build_inks(*_args, **_kwargs):
        built.append(1)
        return {"cl_a": {"inks": [_known_ink()]}}

    def fake_prepare_span(**kwargs):
        layers = copy.deepcopy(kwargs["layers"])
        strokes = {
            rect: [(first, last, hole.shape, hole.tobytes()) for first, last, hole in pieces]
            for rect, pieces in (kwargs.get("strokes") or {}).items()
        }
        prepared.append((layers, strokes))
        return None

    monkeypatch.setattr(pipeline, "probe", lambda _source: dict(_INK_META))
    monkeypatch.setattr(render, "_fill_device", lambda _root: "cpu")
    monkeypatch.setattr(media, "ffmpeg", lambda: "ffmpeg")
    monkeypatch.setattr(media, "has_audio", lambda _path: False)
    monkeypatch.setattr(render, "remember_render_time", lambda *_args: None)
    monkeypatch.setattr(render, "remember_check_time", lambda *_args: None)
    monkeypatch.setattr(inkcheck, "build_inks", fake_build_inks)
    monkeypatch.setattr(
        inkcheck, "check",
        lambda *_a, **_k: {"frames": 0, "hits": [], "flicker": {}, "unchecked": [], "layers": 1},
    )
    monkeypatch.setattr(textfill, "prepare_span", fake_prepare_span)

    def fake_run(command: list[str], *_args, **_kwargs) -> None:
        output = Path(command[-1])
        output.parent.mkdir(parents=True, exist_ok=True)
        output.touch()

    monkeypatch.setattr(render, "_run", fake_run)
    project = {"id": "prj_scope", "source_path": "unused-source.mp4"}
    render.render_edit(project, edit, tmp_path, check=True)
    layers, strokes = prepared[0]
    return layers, strokes, len(built)


def test_mixed_grade_preparation_matches_uniform_grade(tmp_path: Path, monkeypatch) -> None:
    base = {
        "id": "ed_scope", "project_id": "prj_scope",
        "source": {"fps": 30, "duration": 3},
        "clips": [{"start": 0.0, "end": 2.0}, {"start": 2.0, "end": 3.0}],
        "cut": {"grade": {"look": "Mono"}},
        "clean": [_known_layer()],
    }
    uniform_layers, uniform_strokes, uniform_builds = _prepared_edit(
        tmp_path / "uniform", monkeypatch, copy.deepcopy(base),
    )
    mixed = copy.deepcopy(base)
    mixed["clips"][1]["overrides"] = {"grade": {"look": "Teal and orange"}}
    mixed_layers, mixed_strokes, mixed_builds = _prepared_edit(
        tmp_path / "mixed", monkeypatch, mixed,
    )

    # Source-space ink does not depend on the grade: built once, not per clip.
    assert uniform_builds == 1
    assert mixed_builds == 1
    assert mixed_layers == uniform_layers
    assert mixed_strokes == uniform_strokes
    assert mixed_layers[0]["ranges"] == [{"start": 0.967, "end": 2.533}]
    assert mixed_layers[0]["ink_key"]
    assert len(mixed_strokes) == 1


# --- Fix 2: the grade panel must stay bound to the clip it shows ---

_UI_SCRIPT = r"""
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import { pathToFileURL } from 'node:url';
const root = __ROOT__;
const scenario = __SCENARIO__;
const source = fs.readFileSync(root + '/static/duck/app.js', 'utf8');
const model = await import(pathToFileURL(root + '/static/duck/timeline-model.js'));
function declaration(name, required = true) {
  const start = source.search(new RegExp(`^(?:async )?function ${name}[(]`, 'm'));
  if (start < 0) { if (required) assert.ok(false, name); return ''; }
  const tail = source.slice(start);
  const end = tail.search(/^}/m);
  assert.ok(end >= 0, name);
  return tail.slice(0, end + 1);
}
const required = ['resolve','gradeSettings','gradeOf','hasGrade','effectiveGradeOf','gradeClipIndex',
  'clipHasGradeOverride','storyClipAt','sourceToTimeline','timelineToSource','gradePicture',
  'cutFocus','refreshGradePreview','afterRender','isStoryEdit','saveGradeSettings','clearClipGrade',
  'applyCutChange','saveCut','timelineApi','seekToTime','updateGhostActive'];
const optional = ['gradeCardMarkup','shownGradeClipIndex','shownGradeOf','gradeFormIsEditing',
  'beginGradeEdit','endGradeEdit','releaseGradePointer','syncGradeForm','importGradeLut','saveGradeFromControl',
  'seamKinds','clipSeam','seamCardMarkup','syncSeamCard','speedChoices','speedLabel','speedCardMarkup','syncSpeedCard','syncClipRate'];
const listeners = {};
const video = {
  currentTime: 0.5, paused: false, seeking: false, ended: false, readyState: 0,
  addEventListener(name, cb) { listeners[name] = cb; },
  removeEventListener() {}, pause() { this.paused = true; }, play() { return Promise.resolve(); },
};
const state = {
  project: {id: 'prj_probe'}, gradeScope: 'clip', timelineTime: 0.5, previewTime: 0.5,
  cleanVersion: 0, previewCache: new Map(), previewStatus: new Map(), previewRun: 0,
  edit: {id: 'ed_probe', project_id: 'prj_probe', kind: 'full', updated: 1, cut: {grade: {exposure: 0}}, clips: [
    {start: 0, end: 1, overrides: {grade: {exposure: 10, look: 'Mono'}}},
    {start: 1, end: 2, overrides: {grade: {exposure: 20}}},
  ]},
};
const requests = [];
let visibleMarkup = '';
let cardMarkup = '';
const card = {
  dataset: {},
  set outerHTML(v) { cardMarkup = v; },
  get outerHTML() { return cardMarkup; },
};
const documentStub = {
  activeElement: null,
  querySelector(selector) {
    if (selector === 'video[data-preview]') return video;
    if (selector === '[data-grade-card]') return card;
    if (selector === '.timeline') return {dataset: {total: '2'}};
    return null;
  },
  querySelectorAll() { return []; },
};
const context = {
  state, console, document: documentStub, setTimeout,
  findStoryClip: model.storyClipAt, mapTimelineToSource: model.timelineToSource, clipSpeed: model.clipSpeed, clipDuration: model.clipDuration,
  mapSourceToTimeline: model.sourceToTimeline,
  copiedGrade: undefined, gradePreviewClipIndex: null, gradeFormClipIndex: null, gradeFormEditing: false,
  disposeGrade() {},
  currentScene: () => ({id: 'scene_probe'}), clipIndexForScene: () => 0,
  cutOutputLabel: () => '160x90', esc: String,
  storyClipLabel: (_clip, index) => `S${index + 1}`,
  enhanceInfo: () => ({upscale: false, cropped: false, source: {w: 160, h: 90}, output: {w: 160, h: 90}}),
  mediaUrl: (route, params) => route + '?' + new URLSearchParams(params),
  frameUrl: (time) => '/frame?time=' + time,
  api: async (route, options) => { requests.push({route, options}); return {edit: state.edit}; },
  applyCutChange: (edit) => { state.edit = edit; },
  toast() {}, saveCut() {}, populateLooks: async () => {},
};
for (const name of ['syncFilmstrip','setupSceneGrid','setupBrushCanvas','setupTimelineRuler',
  'setupClipMovement','setupAudioRows','loadAudioWaveforms','setupAudioDrag','setupPlayerBars','syncLayerFades',
  'updateTimelinePlayhead','syncSceneForTime','refreshTranscriptOverlay','setupInlineDetectionReview']) {
  context[name] = () => {};
}
context.setupGradePreview = () => { context.gradePreviewClipIndex = context.gradeClipIndex(); };
vm.createContext(context);
vm.runInContext(
  [...required.map(n => declaration(n)), ...optional.map(n => declaration(n, false))].join('\n\n'),
  context, {filename: 'exact-app-functions.js'},
);
let renderCalls = 0;
context.render = () => { renderCalls += 1; visibleMarkup = context.cutFocus(); cardMarkup = visibleMarkup; };
function parseCard(html) {
  const at = html.indexOf('data-grade-card');
  const slice = at >= 0 ? html.slice(at) : html;
  return {
    clip: (slice.match(/Clip \d+ ·/) || [])[0] || '',
    exposure: (slice.match(/data-grade="exposure"[^>]*value="([^"]+)"/) || [])[1] || '',
  };
}
function shownCard() { return parseCard(cardMarkup || visibleMarkup); }
visibleMarkup = context.cutFocus();
cardMarkup = visibleMarkup;
context.afterRender();
if (scenario === 'boundary') {
  assert.deepEqual(shownCard(), {clip: 'Clip 1 ·', exposure: '10'});
  video.currentTime = 1.1;
  listeners.timeupdate();
  assert.equal(renderCalls, 0, 'playback must not call full render()');
  assert.deepEqual(shownCard(), {clip: 'Clip 2 ·', exposure: '20'});
  assert.equal(context.gradeOf().exposure, 20);
  await context.saveGradeSettings({...context.gradeOf(), exposure: 11});
  assert.equal(requests.at(-1).route, '/api/projects/prj_probe/edits/ed_probe/clips/1/grade');
} else if (scenario === 'seek') {
  assert.deepEqual(shownCard(), {clip: 'Clip 1 ·', exposure: '10'});
  context.seekToTime(1.5);
  assert.equal(renderCalls, 0, 'seek redraw of the card must not call full render()');
  assert.deepEqual(shownCard(), {clip: 'Clip 2 ·', exposure: '20'});
} else if (scenario === 'drag') {
  assert.deepEqual(shownCard(), {clip: 'Clip 1 ·', exposure: '10'});
  const slider = {
    dataset: {grade: 'exposure'}, value: '99', reportValidity: () => true,
    closest: (s) => (s === '[data-grade-card]' ? card : null),
  };
  documentStub.activeElement = slider;
  context.beginGradeEdit?.();
  video.currentTime = 1.1;
  listeners.timeupdate();
  assert.equal(renderCalls, 0);
  assert.deepEqual(shownCard(), {clip: 'Clip 1 ·', exposure: '10'}, 'no redraw under a drag');
  documentStub.activeElement = slider;
  if (context.saveGradeFromControl) await context.saveGradeFromControl(slider);
  else await context.saveGradeSettings({...context.gradeOf(), exposure: 99});
  assert.equal(requests.at(-1).route, '/api/projects/prj_probe/edits/ed_probe/clips/0/grade');
  assert.equal(JSON.parse(requests.at(-1).options.body).grade.exposure, 99);
  documentStub.activeElement = null;
  context.endGradeEdit?.();
  context.syncGradeForm?.();
  assert.deepEqual(shownCard(), {clip: 'Clip 2 ·', exposure: '20'}, 'card catches up after the save');
} else if (scenario === 'release') {
  // WKWebView gives a clicked button or slider no focus, so no focusout ever ends the edit.
  context.beginGradeEdit();
  video.currentTime = 1.1;
  listeners.timeupdate();
  assert.deepEqual(shownCard(), {clip: 'Clip 1 ·', exposure: '10'}, 'no redraw while the pointer is down');
  context.releaseGradePointer({target: {id: ''}});
  assert.deepEqual(shownCard(), {clip: 'Clip 1 ·', exposure: '10'}, 'change and click must run before the redraw');
  await new Promise(resolve => setTimeout(resolve, 0));
  assert.deepEqual(shownCard(), {clip: 'Clip 2 ·', exposure: '20'}, 'card catches up after the release');
} else if (scenario === 'lut') {
  assert.equal(typeof context.importGradeLut, 'function', 'importGradeLut');
  let resolveUpload;
  const clipRequests = () => requests.filter(r => r.route.includes('/clips/'));
  context.api = async (route, options) => {
    requests.push({route, options});
    if (route.startsWith('/api/grade/luts/file')) {
      return new Promise(resolve => { resolveUpload = resolve; });
    }
    return {edit: state.edit};
  };
  const first = context.importGradeLut({name: 'x.cube'});
  assert.ok(resolveUpload, 'upload started');
  video.currentTime = 1.1;
  listeners.timeupdate();
  resolveUpload({id: 'lut1'});
  await first;
  assert.equal(clipRequests().length, 1);
  assert.equal(clipRequests()[0].route, '/api/projects/prj_probe/edits/ed_probe/clips/0/grade');
  assert.equal(JSON.parse(clipRequests()[0].options.body).grade.look, 'lut1');
  requests.length = 0;
  context.seekToTime(0.5);
  const second = context.importGradeLut({name: 'y.cube'});
  assert.ok(resolveUpload, 'second upload started');
  state.edit = {...state.edit, clips: state.edit.clips.map(c => ({...c}))};
  resolveUpload({id: 'lut2'});
  await second;
  assert.equal(clipRequests().length, 0, 'no save when the clip list changed');
} else {
  assert.ok(false, 'unknown scenario ' + scenario);
}
console.log('ok');
"""


@pytest.mark.parametrize("scenario", ["boundary", "seek", "drag", "release", "lut"])
def test_grade_panel_stays_bound_to_shown_clip(scenario: str) -> None:
    node = shutil.which("node") or "/Users/happynghia/.nvm/versions/node/v26.11.1/bin/node"
    if not Path(node).exists():
        pytest.skip("node is not available")
    root = Path(__file__).resolve().parents[1]
    script = (
        _UI_SCRIPT
        .replace("__ROOT__", json.dumps(str(root)))
        .replace("__SCENARIO__", json.dumps(scenario))
    )
    result = subprocess.run(
        [node, "--input-type=module", "-e", script],
        cwd=root, capture_output=True, text=True, timeout=30,
    )
    assert result.returncode == 0, result.stderr or result.stdout
    assert result.stdout.strip() == "ok"
