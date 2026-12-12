"""DuckSuite edit documents.

A full-video edit is created first. A story edit is either a manual range or a
smart story candidate. Clean layers live on the edit.
"""

from __future__ import annotations

import copy
import math
import json
import secrets
import time
from pathlib import Path
from threading import Lock


_save_lock = Lock()


class EditError(ValueError):
    pass


class EditConflict(EditError):
    """A timeline change was prepared against an older edit."""


def edits_dir(data_root: Path, project_id: str) -> Path:
    path = Path(data_root) / "projects" / project_id / "edits"
    path.mkdir(parents=True, exist_ok=True)
    return path


def edit_path(data_root: Path, project_id: str, edit_id: str) -> Path:
    if not edit_id.startswith("ed_") or "/" in edit_id:
        raise EditError("Invalid edit id.")
    return edits_dir(data_root, project_id) / f"{edit_id}.json"


def _clip(scene: dict | None, start: float, end: float, role: str = "body") -> dict:
    return {
        "scene": (scene or {}).get("id"),
        "start": round(float(start), 3),
        "end": round(float(max(start, end)), 3),
        "dur": round(float(max(0.0, end - start)), 3),
        "role": role,
    }


SPEED_RANGE = (0.25, 4.0)


def clip_speed(clip: dict) -> float:
    """The clip's constant speed (``overrides.speed``), 1.0 when unset."""
    overrides = clip.get("overrides") if isinstance(clip, dict) else None
    value = overrides.get("speed") if isinstance(overrides, dict) else None
    try:
        speed = float(value) if value is not None else 1.0
    except (TypeError, ValueError):
        return 1.0
    low, high = SPEED_RANGE
    return min(high, max(low, speed)) if math.isfinite(speed) else 1.0


def clip_length(clip: dict) -> float:
    """Seconds the clip lasts on the output timeline: its source span over its speed."""
    span = max(0.0, float(clip.get("end") or 0.0) - float(clip.get("start") or 0.0))
    return span / clip_speed(clip)


def _full_clips(check: dict) -> list[dict]:
    scenes = [item for item in check.get("scenes") or [] if isinstance(item, dict)]
    if scenes:
        return [
            _clip(scene, float(scene.get("start") or 0.0), float(scene.get("end") or 0.0))
            for scene in scenes
            if float(scene.get("end") or 0.0) > float(scene.get("start") or 0.0)
        ]
    meta = check.get("meta") or {}
    duration = float(meta.get("duration") or 0.0)
    return [_clip(None, 0.0, duration)] if duration > 0 else []


def _story_end(clips: list[dict]) -> float:
    return round(sum(clip_length(clip) for clip in clips), 3)


def _latest_full_edit(data_root: Path, project_id: str) -> dict | None:
    for row in list_edits(data_root, project_id):
        if row.get("kind") == "full":
            try:
                return get_edit(data_root, project_id, str(row.get("id")))
            except (KeyError, EditError):
                return None
    return None


def _inherit_story(edit: dict, check: dict, data_root: Path) -> None:
    """Carry the full edit's protection and caption style into a story."""
    full = _latest_full_edit(data_root, str(edit["project_id"]))
    source_track = None
    if full is not None:
        edit["clean"] = copy.deepcopy(full.get("clean") or [])
        track = full.get("captions")
        if isinstance(track, dict):
            source_track = copy.deepcopy(track)
    transcript = check.get("transcript")
    if not isinstance(transcript, dict) or not isinstance(transcript.get("segments"), list):
        try:
            from duckcore.engine.stt import load_latest_transcript
            transcript = load_latest_transcript(
                Path(data_root) / "projects" / str(edit["project_id"])
            ) or {}
        except (ImportError, OSError):
            transcript = {}
    if not isinstance(transcript, dict) or not transcript.get("segments"):
        return
    try:
        from duckcore import captions
        track = captions.generate(edit, transcript, data_root)
    except (ValueError, OSError):
        return
    if source_track:
        for key, value in source_track.items():
            if key not in {"cues", "track_id"}:
                track[key] = copy.deepcopy(value)
        save_edit(edit, data_root)


def create_full(project_id: str, check: dict, data_root: Path) -> dict:
    now = time.time()
    edit_id = f"ed_{secrets.token_hex(6)}"
    meta = check.get("meta") or {}
    duration = float(meta.get("duration") or 0.0)
    edit = {
        "schema": 1,
        "id": edit_id,
        "project_id": project_id,
        "kind": "full",
        "title": "Full video",
        "created": now,
        "updated": now,
        "source": {
            "fingerprint": meta.get("fingerprint") or "",
            "duration": duration,
            "width": int(meta.get("width") or 0),
            "height": int(meta.get("height") or 0),
            "fps": float(meta.get("fps") or 0.0),
        },
        "start": 0.0,
        "end": round(duration, 3),
        "clips": _full_clips(check),
        "clean": [],
        "captions": None,
        "audio": {"mode": "original"},
    }
    save_edit(edit, data_root)
    return edit


def create_story(
    project_id: str,
    check: dict,
    data_root: Path,
    *,
    story_id: str = "",
    start: float | None = None,
    end: float | None = None,
    title: str = "",
) -> dict:
    story = None
    if story_id:
        for item in (check.get("stories") or {}).get("stories") or []:
            if str(item.get("id")) == story_id:
                story = item
                break
        if story is None:
            raise EditError("Story not found in this check.")

    if story is not None:
        start = float(story.get("start") or 0.0)
        end = float(story.get("end") or 0.0)
        clips = [
            _clip(
                {"id": clip.get("scene")} if clip.get("scene") is not None else None,
                float(clip.get("start") or 0.0),
                float(clip.get("end") or 0.0),
                str(clip.get("role") or "body"),
            )
            for clip in story.get("clips") or []
            if float(clip.get("end") or 0.0) > float(clip.get("start") or 0.0)
        ]
        title = title or str(story.get("title") or "Smart story")
    else:
        meta = check.get("meta") or {}
        duration = float(meta.get("duration") or 0.0)
        start = max(0.0, float(start if start is not None else 0.0))
        end = min(duration, float(end if end is not None else duration))
        if end <= start:
            raise EditError("Story end must be after its start.")
        clips = [_clip(None, start, end)]
        title = title or "Story"

    if not clips:
        raise EditError("This story has no clips.")

    now = time.time()
    edit_id = f"ed_{secrets.token_hex(6)}"
    meta = check.get("meta") or {}
    edit = {
        "schema": 1,
        "id": edit_id,
        "project_id": project_id,
        "kind": "story",
        "story_id": story_id or "",
        "title": title[:120],
        "created": now,
        "updated": now,
        "source": {
            "fingerprint": meta.get("fingerprint") or "",
            "duration": float(meta.get("duration") or 0.0),
            "width": int(meta.get("width") or 0),
            "height": int(meta.get("height") or 0),
            "fps": float(meta.get("fps") or 0.0),
        },
        "start": round(float(start or 0.0), 3),
        "end": round(float(end or 0.0), 3),
        "clips": clips,
        "clean": [],
        "captions": None,
        "audio": {"mode": "original"},
    }
    edit["start"] = 0.0
    edit["end"] = _story_end(edit["clips"])
    _inherit_story(edit, check, data_root)
    save_edit(edit, data_root)
    return edit


def create_story_from_scenes(
    project_id: str,
    check: dict,
    data_root: Path,
    *,
    scene_ids: list[int],
    title: str = "",
) -> dict:
    by_id = {
        int(scene.get("id")): scene
        for scene in check.get("scenes") or []
        if isinstance(scene, dict) and scene.get("id") is not None
    }
    ordered = [by_id[int(scene_id)] for scene_id in scene_ids if int(scene_id) in by_id]
    if not ordered:
        raise EditError("Select at least one scene for the story.")
    clips = [
        _clip(scene, float(scene.get("start") or 0.0), float(scene.get("end") or 0.0))
        for scene in ordered
        if float(scene.get("end") or 0.0) > float(scene.get("start") or 0.0)
    ]
    if not clips:
        raise EditError("The selected scenes have no usable duration.")
    duration = sum(float(clip.get("dur") or 0.0) for clip in clips)
    meta = check.get("meta") or {}
    now = time.time()
    edit_id = f"ed_{secrets.token_hex(6)}"
    edit = {
        "schema": 1,
        "id": edit_id,
        "project_id": project_id,
        "kind": "story",
        "story_id": "selected-scenes",
        "scene_ids": [int(scene.get("id")) for scene in ordered],
        "title": (title or "Selected scenes")[:120],
        "created": now,
        "updated": now,
        "source": {
            "fingerprint": meta.get("fingerprint") or "",
            "duration": float(meta.get("duration") or 0.0),
            "width": int(meta.get("width") or 0),
            "height": int(meta.get("height") or 0),
            "fps": float(meta.get("fps") or 0.0),
        },
        "start": 0.0,
        "end": round(duration, 3),
        "clips": clips,
        "clean": [],
        "captions": None,
        "audio": {"mode": "original"},
    }
    _inherit_story(edit, check, data_root)
    save_edit(edit, data_root)
    return edit


def _story_clips(edit: dict) -> list[dict]:
    if edit.get("kind") != "story":
        raise EditError("This action only applies to a story edit.")
    clips = [clip for clip in edit.get("clips") or [] if isinstance(clip, dict)]
    if not clips:
        raise EditError("This story has no beats.")
    return clips


def _refresh_story(edit: dict, clips: list[dict] | None = None) -> None:
    if clips is None:
        clips = _story_clips(edit)
    edit["clips"] = clips
    edit["scene_ids"] = [
        int(clip["scene"]) for clip in clips
        if clip.get("kind") != "media" and clip.get("scene") is not None
    ]
    edit["start"] = 0.0
    edit["end"] = _story_end(clips)
    title = str(edit.get("title") or "")
    if title.startswith("Story · "):
        scene_count = len([clip for clip in clips if clip.get("kind") != "media"])
        edit["title"] = f"Story · {scene_count} scenes"


def add_story_scene(
    edit: dict, check: dict, data_root: Path, *, scene_id: int, index: int | None = None,
) -> dict:
    clips = _story_clips(edit)
    scene = next(
        (item for item in check.get("scenes") or []
         if isinstance(item, dict) and int(item.get("id") if item.get("id") is not None else -1) == int(scene_id)),
        None,
    )
    if scene is None:
        raise EditError("Scene not found in this check.")
    start = float(scene.get("start") or 0.0)
    end = float(scene.get("end") or 0.0)
    if end <= start:
        raise EditError("That scene has no usable duration.")
    clip = _clip(scene, start, end)
    at = len(clips) if index is None else max(0, min(len(clips), int(index)))
    clips.insert(at, clip)
    _refresh_story(edit, clips)
    save_edit(edit, data_root)
    return edit


def add_story_media(
    edit: dict,
    data_root: Path,
    *,
    kind: str,
    filename: str,
    raw: bytes,
    duration: float,
    index: int | None = None,
) -> dict:
    clips = _story_clips(edit)
    if kind not in {"image", "video"}:
        raise EditError("Story beats must be an image or a video.")
    suffix = Path(filename or "").suffix.lower()
    image_suffixes = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".heic"}
    video_suffixes = {".mp4", ".mov", ".m4v", ".webm", ".mkv"}
    allowed = image_suffixes if kind == "image" else video_suffixes
    if suffix not in allowed:
        raise EditError("Use a supported image or video file.")
    if not raw:
        raise EditError("The beat file is empty.")
    seconds = max(0.2, min(120.0, float(duration or (3.0 if kind == "image" else 5.0))))
    folder = Path(data_root) / "projects" / str(edit["project_id"]) / "story"
    folder.mkdir(parents=True, exist_ok=True)
    name = f"{secrets.token_hex(8)}{suffix}"
    saved = folder / name
    saved.write_bytes(raw)
    if kind == "video":
        try:
            from duckcore import media
            probed = float(media.duration(saved) or 0.0)
            if probed > 0:
                seconds = min(seconds, max(0.2, probed))
        except (ImportError, OSError, ValueError):
            pass
    clip = {
        "scene": None,
        "kind": "media",
        "media": kind,
        "file": f"story/{name}",
        "label": (Path(filename or "").stem or kind)[:80],
        "start": 0.0,
        "end": round(seconds, 3),
        "dur": round(seconds, 3),
        "role": "beat",
    }
    at = len(clips) if index is None else max(0, min(len(clips), int(index)))
    clips.insert(at, clip)
    _refresh_story(edit, clips)
    save_edit(edit, data_root)
    return edit


def remove_story_clip(edit: dict, data_root: Path, index: int) -> dict:
    clips = _story_clips(edit)
    if len(clips) <= 1:
        raise EditError("A story needs at least one beat.")
    if index < 0 or index >= len(clips):
        raise EditError("Story beat not found.")
    clips.pop(index)
    _refresh_story(edit, clips)
    save_edit(edit, data_root)
    return edit


def move_story_clip(edit: dict, data_root: Path, index: int, delta: int) -> dict:
    clips = _story_clips(edit)
    target = index + int(delta)
    if index < 0 or index >= len(clips) or target < 0 or target >= len(clips):
        raise EditError("Story beat cannot move there.")
    clips.insert(target, clips.pop(index))
    _refresh_story(edit, clips)
    save_edit(edit, data_root)
    return edit


def split_at(edit: dict, data_root: Path, output_time: float) -> dict:
    """Split the clip under an output-timeline time into two clips."""
    time_value = max(0.0, float(output_time))
    clips = [clip for clip in edit.get("clips") or [] if isinstance(clip, dict)]
    if not clips:
        raise EditError("This edit has no clips.")
    cursor = 0.0
    for index, clip in enumerate(clips):
        start = float(clip.get("start") or 0.0)
        end = float(clip.get("end") or 0.0)
        length = clip_length(clip)
        if time_value < cursor + length:
            split = round(start + (time_value - cursor) * clip_speed(clip), 3)
            if min(split - start, end - split) < 0.04 - 1e-8:
                raise EditError("Move the playhead inside a clip to split it.")
            first = _slice_clip(clip, 0, split - start)
            second = _slice_clip(clip, split - start, end - start)
            clips[index:index + 1] = [first, second]
            _refresh_story(edit, clips)
            return save_edit(edit, data_root, expected_updated=edit.get("updated"))
        cursor += length
    raise EditError("Move the playhead inside a clip to split it.")


def _slice_clip(clip, lo, hi):
    part = copy.deepcopy(clip)
    part.update(start=round(clip["start"] + lo, 3), end=round(clip["start"] + hi, 3),
                dur=round(hi - lo, 3))
    # The transition out of a clip belongs to its last frame.
    if hi < float(clip["end"]) - float(clip["start"]) - 1e-6:
        part.pop("seam", None)
    if clip.get("kind") == "media":
        part["offset"] = round(clip.get("offset", 0) + lo, 3)
    return part


def _remap_rows(rows, windows, audio=False):
    result = []
    seen = set()
    for lo, hi, dest in windows:
        for row in rows:
            start = float(row.get("start", 0))
            duration = float(row.get("duration", 0)) if audio else float(row["end"]) - start
            a, b = max(start, lo), min(start + duration, hi)
            if b <= a + 1e-8:
                continue
            part = copy.deepcopy(row)
            if row.get("id") in seen:
                part["id"] = f"{row['id']}_{secrets.token_hex(4)}"
            if row.get("id"):
                seen.add(row["id"])
            part["start"] = round(dest + a - lo, 3)
            if audio:
                part["duration"] = round(b - a, 3)
            else:
                part["end"] = round(dest + b - lo, 3)
            if audio or row.get("kind") == "sound":
                part["offset"] = round(row.get("offset", 0) + a - start, 3)
                part["fade_offset"] = round(row.get("fade_offset", 0) + a - start, 3)
                part["fade_duration"] = row.get("fade_duration", duration)
            result.append(part)
    return result


def _apply_pieces(edit, root, pieces):
    """Map old output intervals to new output intervals by clip occurrence."""
    clips = edit["clips"]
    starts = []
    cursor = 0
    for clip in clips:
        starts.append(cursor)
        cursor += clip_length(clip)
    windows, new = [], []
    cursor = 0
    for index, lo, hi in pieces:
        # Pieces are source offsets inside the clip; windows are output time.
        speed = clip_speed(clips[index])
        new.append(_slice_clip(clips[index], lo, hi))
        a, b = starts[index] + lo / speed, starts[index] + hi / speed
        if windows and abs(windows[-1][1] - a) < 1e-8:
            windows[-1][1] = b
        else:
            windows.append([a, b, cursor])
        cursor += (hi - lo) / speed
    if not new:
        raise EditError("Keep at least one part of the video.")
    if edit.get("captions"):
        track = edit["captions"]
        track["cues"] = _remap_rows(track.get("cues", []), windows)
    edit["audio_tracks"] = _remap_rows(ensure_audio_tracks(edit), windows, audio=True)
    for kind in ("voice", "dub", "music"):
        if edit.get(kind):
            first = next((r for r in edit["audio_tracks"] if r.get("kind") == kind), None)
            edit[kind] = {**edit[kind], **first} if first else None
    edit["sfx"] = _remap_rows(edit.get("sfx", []), windows)
    # Clean ranges already reference absolute source time.
    _refresh_story(edit, new)
    return save_edit(edit, root, expected_updated=edit.get("updated"))


def move_clip(edit, root, index, target):
    clips = edit["clips"]
    if not (0 <= index < len(clips) and 0 <= target < len(clips)):
        raise EditError("Choose a clip on the timeline.")
    order = list(range(len(clips)))
    order.insert(target, order.pop(index))
    return _apply_pieces(edit, root, [(i, 0, clips[i]["end"] - clips[i]["start"]) for i in order])


def cut_spans(edit, root, spans):
    pieces = []
    cursor = 0
    for i, clip in enumerate(edit["clips"]):
        # Spans are output time; pieces are source offsets inside the clip.
        speed = clip_speed(clip)
        end = cursor + clip_length(clip)
        keep = cursor
        for a, b in spans:
            if a >= end or b <= cursor:
                continue
            if a > keep:
                pieces.append((i, (keep - cursor) * speed, (min(a, end) - cursor) * speed))
            keep = max(keep, b)
        if keep < end - 1e-8:
            pieces.append((i, (keep - cursor) * speed, clip["end"] - clip["start"]))
        cursor = end
    return _apply_pieces(edit, root, pieces)


def ensure_audio_tracks(edit: dict) -> list[dict]:
    existing = edit.get("audio_tracks")
    if isinstance(existing, list) and existing:
        return existing
    rows = []
    dub = edit.get("dub")
    voice = edit.get("voice")
    music = edit.get("music")
    if isinstance(dub, dict):
        dub.setdefault("id", f"at_{secrets.token_hex(5)}")
        rows.append({
            "id": dub["id"], "kind": "dub",
            "name": dub.get("voice") or "Dub", "audio": dub.get("audio"),
            "duration": dub.get("duration") or 0.0, "start": 0.0,
            "volume": 1.0, "mode": "voice_only",
        })
    if isinstance(voice, dict):
        voice.setdefault("id", f"at_{secrets.token_hex(5)}")
        rows.append({
            "id": voice["id"], "kind": "voice",
            "name": voice.get("voice") or "Voice-over", "audio": voice.get("audio"),
            "duration": voice.get("duration") or 0.0, "start": 0.0,
            "volume": 1.0, "mode": voice.get("mode") or "voice_over",
            "engine": voice.get("engine") or "",
        })
    if isinstance(music, dict):
        music.setdefault("id", f"at_{secrets.token_hex(5)}")
        rows.append({
            "id": music["id"], "kind": "music",
            "name": music.get("name") or "Music", "audio": music.get("audio"),
            "duration": music.get("duration") or 0.0, "start": 0.0,
            "volume": float(music.get("volume") or 0.25),
        })
    edit["audio_tracks"] = rows
    return rows


def patch_audio_track(edit: dict, track_id: str, values: dict) -> dict:
    rows = ensure_audio_tracks(edit)
    row = next((item for item in rows if str(item.get("id")) == str(track_id)), None)
    if row is None:
        raise KeyError(track_id)
    if "start" in values and values["start"] is not None:
        row["start"] = max(0.0, float(values["start"]))
    if "duration" in values and values["duration"] is not None:
        row["duration"] = max(0.2, float(values["duration"]))
    if "offset" in values and values["offset"] is not None:
        row["offset"] = max(0.0, float(values["offset"]))
    if "volume" in values and values["volume"] is not None:
        row["volume"] = max(0.0, min(1.5, float(values["volume"])))
    if "muted" in values:
        row["muted"] = bool(values["muted"])
    if "solo" in values:
        row["solo"] = bool(values["solo"])
    if "fade_in" in values and values["fade_in"] is not None:
        row["fade_in"] = max(0.0, float(values["fade_in"]))
    if "fade_out" in values and values["fade_out"] is not None:
        row["fade_out"] = max(0.0, float(values["fade_out"]))
    if "name" in values and values["name"]:
        row["name"] = str(values["name"])[:120]
    return row


def remove_audio_track(edit: dict, track_id: str) -> list[dict]:
    rows = ensure_audio_tracks(edit)
    remaining = [row for row in rows if str(row.get("id")) != str(track_id)]
    if len(remaining) == len(rows):
        raise KeyError(track_id)
    edit["audio_tracks"] = remaining
    for key in ("voice", "dub", "music"):
        item = edit.get(key)
        if isinstance(item, dict) and str(item.get("id")) == str(track_id):
            edit.pop(key, None)
    return remaining


def clip_bounds(clips, index, duration):
    """Constrain adjacent cuts only when the neighbours are in source order."""
    clip = clips[index]
    lower, upper = 0, duration
    if index and clips[index - 1]["end"] <= clip["start"]:
        lower = clips[index - 1]["end"]
    if index + 1 < len(clips) and clips[index + 1]["start"] >= clip["end"]:
        upper = clips[index + 1]["start"]
    return lower, upper


def slip_clip(edit: dict, data_root: Path, clip_index: int, delta: float) -> dict:
    clips = [clip for clip in edit.get("clips") or [] if isinstance(clip, dict)]
    if clip_index < 0 or clip_index >= len(clips):
        raise EditError("Clip not found.")
    clip = clips[clip_index]
    start = float(clip.get("start") or 0.0)
    end = float(clip.get("end") or 0.0)
    duration = max(0.0, end - start)
    if duration <= 0:
        raise EditError("This clip has no duration.")
    source_duration = float((edit.get("source") or {}).get("duration") or end)
    lower, upper = clip_bounds(clips, clip_index, source_duration)
    new_start = max(lower, min(upper - duration, start + float(delta)))
    if abs(new_start - start) < 0.001:
        raise EditError("The clip is already at its slip limit.")
    clip["start"] = round(new_start, 3)
    clip["end"] = round(new_start + duration, 3)
    clip["dur"] = round(duration, 3)
    edit["clips"] = clips
    save_edit(edit, data_root)
    return edit


CUT_ASPECTS = ("source", "9:16", "1:1", "4:5", "16:9")
from duckcore import grade as grading

GRADE_KEYS = grading.SLIDERS
ENHANCE_KEYS = ("enabled", "sharpen")


SEAM_KINDS = ("cut", "dissolve", "dip", "wipe")
SEAM_SECONDS = (0.1, 2.0)


def set_clip_seam(edit: dict, clip_index: int, kind: str, seconds: float = 0.5) -> dict:
    """Set the transition from clip ``clip_index`` into the next clip.

    It is stored on the clip (``clip["seam"]``), so it moves with the clip and
    a split keeps it on the half that holds the clip's last frame. Cut removes it.
    """
    clips = edit.get("clips") or []
    if clip_index < 0 or clip_index >= len(clips) or not isinstance(clips[clip_index], dict):
        raise EditError("Clip not found.")
    if clip_index == len(clips) - 1:
        raise EditError("The last clip has no next clip to blend into.")
    kind = str(kind or "").strip().lower()
    if kind not in SEAM_KINDS:
        raise EditError("Transition must be cut, dissolve, dip or wipe.")
    clip = clips[clip_index]
    if kind == "cut":
        clip.pop("seam", None)
        return edit
    try:
        value = float(seconds)
    except (TypeError, ValueError) as exc:
        raise EditError("Transition length must be a number of seconds.") from exc
    low, high = SEAM_SECONDS
    if not low <= value <= high:
        raise EditError(f"Transition length must be {low} to {high} seconds.")
    clip["seam"] = {"kind": kind, "seconds": round(value, 2)}
    return edit


def _retime(old: list[tuple[float, float]], new: list[tuple[float, float]], when: float) -> float:
    """Move an output time across a change of clip lengths, staying on the same frame."""
    for (old_start, old_length), (new_start, new_length) in zip(old, new):
        if when < old_start + old_length - 1e-9:
            if when <= old_start:
                return new_start + (when - old_start)
            return new_start + (when - old_start) * (new_length / old_length if old_length else 1.0)
    if not old:
        return when
    (old_start, old_length), (new_start, new_length) = old[-1], new[-1]
    return when - (old_start + old_length) + (new_start + new_length)


def _clip_windows(clips: list[dict]) -> list[tuple[float, float]]:
    out, cursor = [], 0.0
    for clip in clips:
        length = clip_length(clip) if isinstance(clip, dict) else 0.0
        out.append((cursor, length))
        cursor += length
    return out


def set_clip_speed(edit: dict, clip_index: int, speed: float) -> dict:
    """Set one clip's constant speed; everything on the timeline after it follows.

    Captions and picture effects scale with the clip they sit on, so they stay
    on their words and frames. Voice, music and sound effects keep their own
    length and move to where their first moment now plays.
    """
    clips = edit.get("clips") or []
    if clip_index < 0 or clip_index >= len(clips) or not isinstance(clips[clip_index], dict):
        raise EditError("Clip not found.")
    try:
        value = float(speed)
    except (TypeError, ValueError) as exc:
        raise EditError("Speed must be a number.") from exc
    low, high = SPEED_RANGE
    if not math.isfinite(value) or not low <= value <= high:
        raise EditError(f"Speed must be {low}× to {high:g}×.")
    clip = clips[clip_index]
    overrides = clip.get("overrides")
    if overrides is not None and not isinstance(overrides, dict):
        raise EditError("Clip overrides must be an object.")
    old = _clip_windows(clips)
    if abs(value - 1.0) < 1e-9:
        if isinstance(overrides, dict):
            overrides.pop("speed", None)
            if not overrides:
                clip.pop("overrides", None)
    else:
        clip.setdefault("overrides", {})["speed"] = round(value, 3)
    new = _clip_windows(clips)
    if old == new:
        return edit

    def move(when) -> float:
        return round(_retime(old, new, float(when or 0.0)), 3)

    track = edit.get("captions")
    if isinstance(track, dict):
        for cue in track.get("cues") or []:
            if isinstance(cue, dict):
                cue["start"], cue["end"] = move(cue.get("start")), move(cue.get("end"))
    for item in edit.get("sfx") or []:
        if not isinstance(item, dict):
            continue
        start = float(item.get("start") or 0.0)
        end = float(item.get("end") or start)
        item["start"] = move(start)
        item["end"] = round(item["start"] + (end - start), 3) if item.get("kind") == "sound" else move(end)
    if isinstance(edit.get("audio_tracks"), list):
        for row in edit["audio_tracks"]:
            if isinstance(row, dict):
                row["start"] = move(row.get("start"))
        for kind in ("voice", "dub", "music"):
            if isinstance(edit.get(kind), dict):
                first = next((row for row in edit["audio_tracks"] if row.get("kind") == kind), None)
                if first:
                    edit[kind] = {**edit[kind], **first}
    edit["end"] = round(float(edit.get("start") or 0.0) + _story_end(
        [item for item in clips if isinstance(item, dict)]), 3)
    return edit


def clip_index_at_source(edit: dict, when: float) -> int | None:
    """The clip that shows source time ``when``; the last clip when none does.

    An inserted beat (``kind == "media"``) has its own file times, so it never
    matches a source time.
    """
    rows = [
        (index, clip) for index, clip in enumerate(edit.get("clips") or [])
        if isinstance(clip, dict)
        and float(clip.get("end") or 0) > float(clip.get("start") or 0)
    ]
    for index, clip in rows:
        if clip.get("kind") != "media" and (
            float(clip.get("start") or 0.0) <= when < float(clip.get("end") or 0.0)
        ):
            return index
    return rows[-1][0] if rows else None


def resolve(edit: dict, clip_index: int | None, key: str):
    """Read one visual setting from a clip override or its whole-cut value."""
    cut = edit.get("cut") or {}
    if clip_index is not None:
        clips = edit.get("clips") or []
        if clip_index < 0 or clip_index >= len(clips):
            raise EditError("Clip not found.")
        clip = clips[clip_index]
        overrides = clip.get("overrides") if isinstance(clip, dict) else None
        if isinstance(overrides, dict) and key in overrides:
            return overrides[key]
    return cut.get(key)


def set_clip_grade(edit: dict, clip_index: int, grade: dict | None) -> dict:
    clips = edit.get("clips") or []
    if clip_index < 0 or clip_index >= len(clips) or not isinstance(clips[clip_index], dict):
        raise EditError("Clip not found.")
    try:
        normalized = grading.normalize(grade)
    except ValueError as exc:
        raise EditError(str(exc)) from exc
    clip = clips[clip_index]
    overrides = clip.setdefault("overrides", {})
    if not isinstance(overrides, dict):
        raise EditError("Clip overrides must be an object.")
    overrides["grade"] = normalized
    return edit


def clear_clip_grade(edit: dict, clip_index: int) -> dict:
    clips = edit.get("clips") or []
    if clip_index < 0 or clip_index >= len(clips) or not isinstance(clips[clip_index], dict):
        raise EditError("Clip not found.")
    clip = clips[clip_index]
    overrides = clip.get("overrides")
    if isinstance(overrides, dict):
        overrides.pop("grade", None)
        if not overrides:
            clip.pop("overrides", None)
    return edit


# Export loudness targets in LUFS: YouTube and Spotify, podcasts, broadcast.
LOUDNESS_TARGETS = (-14, -16, -23)


def set_cut(
    edit: dict, *, aspect: str = "source", fit: str = "fit",
    crop: dict | None = None, grade: dict | None = None,
    enhance: dict | None = None, loudness: dict | None = None,
) -> dict:
    """Store the visual treatment and the export loudness target.

    Crop is normalized to the source frame. A call without ``loudness`` keeps
    the stored target; old edits have none and render with the target Off.
    """
    aspect = str(aspect or "source").strip()
    if aspect not in CUT_ASPECTS:
        raise EditError("Aspect must be source, 9:16, 1:1, 4:5 or 16:9.")
    fit = str(fit or "fit").strip().lower()
    if fit not in {"fit", "fill"}:
        raise EditError("Fit must be fit or fill.")
    clean_crop = None
    if crop:
        try:
            x = float(crop.get("x") or 0.0)
            y = float(crop.get("y") or 0.0)
            w = float(crop.get("w") or 0.0)
            h = float(crop.get("h") or 0.0)
        except (TypeError, ValueError) as exc:
            raise EditError("Crop needs four numbers: x, y, w, h.") from exc
        if not all(value == value for value in (x, y, w, h)):
            raise EditError("Crop needs four numbers: x, y, w, h.")
        w = max(0.02, min(1.0, w))
        h = max(0.02, min(1.0, h))
        x = max(0.0, min(1.0 - w, x))
        y = max(0.0, min(1.0 - h, y))
        clean_crop = {"x": round(x, 5), "y": round(y, 5), "w": round(w, 5), "h": round(h, 5)}
    try:
        clean_grade = grading.normalize(grade)
    except ValueError as exc:
        raise EditError(str(exc)) from exc
    clean_enhance = {"enabled": False, "sharpen": 0}
    if enhance:
        clean_enhance["enabled"] = bool(enhance.get("enabled"))
        try:
            sharpen = float(enhance.get("sharpen", 0) or 0)
        except (TypeError, ValueError) as exc:
            raise EditError("Sharpen must be a number.") from exc
        if sharpen != sharpen:
            raise EditError("Sharpen must be a number.")
        clean_enhance["sharpen"] = int(round(max(0.0, min(100.0, sharpen))))
    # A caller that does not send loudness keeps the stored target.
    clean_loudness = (edit.get("cut") or {}).get("loudness")
    if loudness is not None:
        target = loudness.get("target_lufs") if isinstance(loudness, dict) else None
        if not isinstance(loudness, dict) or (target is not None and (
            isinstance(target, bool) or not isinstance(target, int)
            or target not in LOUDNESS_TARGETS
        )):
            raise EditError("Loudness must be Off, -14, -16 or -23 LUFS.")
        clean_loudness = {"target_lufs": target}
    edit["cut"] = {
        "aspect": aspect, "fit": fit, "crop": clean_crop,
        "grade": clean_grade, "enhance": clean_enhance,
    }
    if clean_loudness is not None:
        edit["cut"]["loudness"] = clean_loudness
    return edit


def remove_clean_layer(edit: dict, layer_id: str) -> dict:
    """Drop one Clean layer from the edit and remember that choice.

    The layer leaves the edit for good, not just Off. The id is kept in
    ``removed_clean`` so a later Clean re-plan does not put the same detected
    line back.
    """
    wanted = str(layer_id)
    kept = []
    found = False
    for layer in edit.get("clean") or []:
        if isinstance(layer, dict) and str(layer.get("id")) == wanted:
            found = True
            continue
        kept.append(layer)
    if not found:
        raise KeyError(layer_id)
    edit["clean"] = kept
    removed = [
        str(item) for item in edit.get("removed_clean") or []
        if str(item) != wanted
    ]
    removed.append(wanted)
    edit["removed_clean"] = removed
    return edit


def drop_removed_layers(edit: dict) -> dict:
    """Keep removed layers out of a Clean re-plan that rebuilt them."""
    removed = {str(item) for item in edit.get("removed_clean") or []}
    if not removed:
        return edit
    edit["clean"] = [
        layer for layer in edit.get("clean") or []
        if not (isinstance(layer, dict) and str(layer.get("id")) in removed)
    ]
    return edit


def save_edit(edit: dict, data_root: Path, *, expected_updated: float | None = None) -> dict:
    from duckcore.render import output_fps

    source = edit.setdefault("source", {})
    source["output_fps"] = output_fps(source)
    path = edit_path(data_root, str(edit["project_id"]), str(edit["id"]))
    with _save_lock:
        if expected_updated is not None and json.loads(path.read_text())["updated"] != expected_updated:
            raise EditConflict("The timeline changed. Reload the edit.")
        edit["updated"] = time.time()
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(edit, indent=2, sort_keys=True), encoding="utf-8")
        temporary.replace(path)
    return edit


def get_edit(data_root: Path, project_id: str, edit_id: str) -> dict:
    path = edit_path(data_root, project_id, edit_id)
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError as exc:
        raise KeyError(edit_id) from exc
    except (OSError, json.JSONDecodeError) as exc:
        raise EditError("Edit file is unreadable.") from exc
    if not isinstance(value, dict):
        raise EditError("Edit file is not an object.")
    from duckcore.render import output_fps

    source = value.setdefault("source", {})
    source["output_fps"] = output_fps(source)
    return value


def list_edits(data_root: Path, project_id: str) -> list[dict]:
    rows = []
    for path in edits_dir(data_root, project_id).glob("ed_*.json"):
        try:
            value = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        if isinstance(value, dict):
            rows.append({
                "id": value.get("id"),
                "kind": value.get("kind"),
                "title": value.get("title"),
                "story_id": value.get("story_id"),
                "start": value.get("start"),
                "end": value.get("end"),
                "clean": len(value.get("clean") or []),
                "updated": value.get("updated"),
            })
    rows.sort(key=lambda item: float(item.get("updated") or 0.0), reverse=True)
    return rows
