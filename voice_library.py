"""Export and restore Voice Room library archives."""

import hashlib
import io
import json
import re
import zipfile
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath

from fastapi import HTTPException

import voice_clone
import voice_errors


#: A voice library backup holds only clone metadata and samples. The version
#: lets a later import refuse a manifest it does not understand.
LIBRARY_VERSION = 1
LIBRARY_MANIFEST = "manifest.json"
LIBRARY_MANIFEST_BYTES = 1024 * 1024
LIBRARY_MAX_VOICES = 500


def _library_bad_manifest() -> HTTPException:
    return HTTPException(400, voice_errors.BAD_MANIFEST)


def _library_manifest(raw: bytes) -> list[dict]:
    """The clone rows in a backup manifest, with every identity checked."""
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise _library_bad_manifest() from exc
    if not isinstance(data, dict):
        raise _library_bad_manifest()
    if str(data.get("version") or "") != str(LIBRARY_VERSION):
        raise HTTPException(400, voice_errors.OLD_BACKUP)
    voices = data.get("voices")
    if not isinstance(voices, list) or len(voices) > LIBRARY_MAX_VOICES:
        raise _library_bad_manifest()
    rows: list[dict] = []
    seen: set[str] = set()
    for item in voices:
        if not isinstance(item, dict):
            raise _library_bad_manifest()
        voice_id = str(item.get("voice_id") or "")
        if not voice_clone.is_voice_id(voice_id) or voice_id in seen:
            raise _library_bad_manifest()
        source = item.get("source")
        if source is not None and source not in voice_clone.SOURCES:
            raise _library_bad_manifest()
        created = item.get("created", 0)
        seconds = item.get("sample_seconds", 0)
        if isinstance(created, bool) or not isinstance(created, (int, float)):
            raise _library_bad_manifest()
        if isinstance(seconds, bool) or not isinstance(seconds, (int, float)):
            raise _library_bad_manifest()
        name = item.get("name")
        language = item.get("language")
        seen.add(voice_id)
        rows.append({
            "voice_id": voice_id,
            "name": name if isinstance(name, str) else "",
            "language": language if isinstance(language, str) else "",
            "source": source or "me",
            "created": float(created),
            "sample_seconds": float(seconds),
        })
    return rows


def _library_member(info: zipfile.ZipInfo) -> PurePosixPath:
    """A member path that cannot escape the archive root."""
    name = str(info.filename or "").replace("\\", "/")
    path = PurePosixPath(name)
    drive = bool(path.parts and re.match(r"^[A-Za-z]:", path.parts[0]))
    if (
        not name or "\x00" in name or name.startswith("/") or path.is_absolute()
        or ".." in path.parts or drive
    ):
        raise HTTPException(400, voice_errors.UNSAFE_BACKUP)
    return path


def _library_samples(archive: zipfile.ZipFile, voice_ids: set[str]) -> dict[str, zipfile.ZipInfo]:
    """Map each archive sample to its manifest voice; reject any other file."""
    samples: dict[str, zipfile.ZipInfo] = {}
    for info in archive.infolist():
        path = _library_member(info)
        if info.is_dir():
            continue
        if path.name == LIBRARY_MANIFEST and len(path.parts) == 1:
            continue
        parts = path.parts
        if len(parts) == 1:
            filename = parts[0]
        elif len(parts) == 2 and parts[0] == "samples":
            filename = parts[1]
        else:
            raise HTTPException(
                400, voice_errors.MISMATCHED_BACKUP,
            )
        stem = Path(filename).stem
        if (
            Path(filename).suffix.lower() != ".mp3"
            or not voice_clone.is_voice_id(stem)
            or stem not in voice_ids
        ):
            raise HTTPException(
                400, voice_errors.MISMATCHED_BACKUP,
            )
        if stem in samples:
            raise HTTPException(400, voice_errors.DUPLICATE_SAMPLE)
        samples[stem] = info
    return samples


def _copy_library_sample(archive: zipfile.ZipFile, info: zipfile.ZipInfo, target: Path) -> int:
    limit = voice_clone.MAX_REFERENCE_BYTES
    if info.file_size > limit:
        raise HTTPException(413, voice_errors.BIG_SAMPLE)
    size = 0
    with archive.open(info) as reader, target.open("wb") as writer:
        while chunk := reader.read(1024 * 1024):
            size += len(chunk)
            if size > limit:
                raise HTTPException(413, voice_errors.BIG_SAMPLE)
            writer.write(chunk)
    return size


def _sample_digest(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        while chunk := handle.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


def _library_digests() -> set[str]:
    """Fingerprints of the samples already in this library."""
    digests: set[str] = set()
    for row in voice_clone.list_clones():
        try:
            digests.add(_sample_digest(voice_clone.sample_path(row["voice_id"])))
        except OSError:
            continue
    return digests


def restore(path: Path, work: Path) -> dict:
    with zipfile.ZipFile(path) as archive:
        infos = [info for info in archive.infolist() if not info.is_dir()]
        for info in infos:
            _library_member(info)
        manifests = [info for info in infos if info.filename == LIBRARY_MANIFEST]
        if len(manifests) != 1:
            raise HTTPException(400, voice_errors.BAD_MANIFEST)
        if manifests[0].file_size > LIBRARY_MANIFEST_BYTES:
            raise _library_bad_manifest()
        rows = _library_manifest(archive.read(manifests[0]))
        samples = _library_samples(archive, {row["voice_id"] for row in rows})
        limit = voice_clone.MAX_UPLOAD_BYTES
        if sum(info.file_size for info in samples.values()) > limit:
            raise HTTPException(413, voice_errors.BIG_BACKUP)
        imported = 0
        skipped = 0
        # Restoring the same backup twice must not duplicate every voice: a
        # sample already in the library is counted, not cloned again.
        present = _library_digests()
        already = 0
        for row in rows:
            info = samples.get(row["voice_id"])
            if info is None:
                skipped += 1
                continue
            sample = work / f"{row['voice_id']}.mp3"
            if _copy_library_sample(archive, info, sample) == 0:
                skipped += 1
                continue
            digest = _sample_digest(sample)
            if digest in present:
                already += 1
                continue
            try:
                voice_clone.create_clone(
                    sample,
                    name=row["name"],
                    source=row["source"],
                    consent=True,
                    language=row["language"],
                    seconds=row["sample_seconds"],
                )
                imported += 1
                present.add(digest)
            except (OSError, voice_clone.CloneError):
                skipped += 1
    return {"imported": imported, "skipped": skipped, "already": already}


def export_zip() -> bytes:
    rows = voice_clone.list_clones()
    voices: list[dict] = []
    samples: list[tuple[str, bytes]] = []
    for row in rows:
        path = voice_clone.sample_path(row["voice_id"])
        try:
            raw = path.read_bytes()
        except OSError:
            continue
        voices.append({
            "voice_id": row["voice_id"],
            "name": row.get("name") or "",
            "language": row.get("language") or "",
            "source": row.get("source") or "me",
            "created": row.get("created") or 0,
            "sample_seconds": row.get("sample_seconds") or 0,
        })
        samples.append((f"{row['voice_id']}.mp3", raw))
    manifest = {
        "version": LIBRARY_VERSION,
        "exported_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "voices": voices,
    }
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", compression=zipfile.ZIP_STORED) as archive:
        archive.writestr(
            LIBRARY_MANIFEST, json.dumps(manifest, ensure_ascii=False, indent=1),
        )
        for name, raw in samples:
            archive.writestr(name, raw)
    return buffer.getvalue()
