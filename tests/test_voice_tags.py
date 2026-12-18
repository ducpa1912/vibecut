"""Voice tags: one script, the syntax of the selected engine.

HeyGen takes square-bracket tags in the text. MiniMax takes one emotion
field per request plus parenthesis interjections and <#x#> pauses.
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

import audio
import settings_store
import stt
import tts
import voice_takes
import voice_tags

ROOT = Path(__file__).resolve().parents[1]
def test_heygen_keeps_its_tags_and_lowercases_them():
    out = voice_tags.prepare("[SAD] I walked past the house. [sighs] The garden is gone.", "heygen")
    assert out["text"] == "[sad] I walked past the house. [sighs] The garden is gone."
    assert out["emotion"] == ""


def test_heygen_picker_adds_one_span_tag_and_intensity():
    assert voice_tags.prepare("Hello", "heygen", "sad")["text"] == "[sad] Hello"
    assert voice_tags.prepare("Hello", "heygen", "slightly sad")["text"] == "[slightly sad] Hello"
    # A tag already in the script wins; do not stack two.
    out = voice_tags.prepare("[happy] Hello", "heygen", "sad")
    assert out["text"] == "[happy] Hello"


def test_minimax_gets_emotion_events_and_pauses_not_square_tags():
    out = voice_tags.prepare("[sad] I missed you. [sighs] It is late. [pause]", "minimax")
    assert out["emotion"] == "sad"
    assert "[" not in out["text"]
    assert "(sighs)" in out["text"]
    assert "<#0.50#>" in out["text"]


def test_minimax_maps_the_picker_and_says_what_it_cannot_do():
    out = voice_tags.prepare("Hello", "minimax", "fearful")
    assert out["emotion"] == "fearful"
    assert out["text"] == "Hello"

    whisper = voice_tags.prepare("[whispers] A secret", "minimax")
    assert whisper["emotion"] == "calm"
    assert "no whisper" in " ".join(whisper["notes"])
    assert "[" not in whisper["text"]

    shout = voice_tags.prepare("[shouts] Stop", "minimax")
    assert shout["emotion"] == ""
    assert "cannot perform" in " ".join(shout["notes"])


def test_other_engines_never_speak_the_tags():
    out = voice_tags.prepare("[sad] Hello [laughs]", "say")
    assert out["text"] == "Hello"
    assert out["notes"]


def test_compare_text_removes_marks_but_keeps_words():
    script = "[sad] I missed you. (sighs) It is late. <#0.5#>"
    assert voice_tags.compare_text(script) == "I missed you. It is late."
    # A normal parenthesis is speech, not a MiniMax event.
    assert voice_tags.compare_text("(important) Hello") == "(important) Hello"
    assert voice_tags.prepare("(important) Hello", "say")["text"] == "(important) Hello"


def test_catalog_has_engine_specific_options():
    catalog = voice_tags.catalog()["engines"]
    assert [row["id"] for row in catalog["heygen"]["options"]][:3] == ["auto", "happy", "sad"]
    assert "whispers" in [row["id"] for row in catalog["heygen"]["options"]]
    minimax = [row["id"] for row in catalog["minimax"]["options"]]
    assert "fearful" in minimax and "whispers" not in minimax
    assert "no whisper" in catalog["minimax"]["hint"]


def test_a_429_is_retried_before_the_line_fails(monkeypatch, tmp_path):
    import urllib.error

    monkeypatch.setattr(tts.audio, "openrouter_key", lambda: "key")
    monkeypatch.setattr(tts.audio, "openrouter_blocked", lambda: False)
    monkeypatch.setattr(tts.voice_clone, "is_clone", lambda voice: False)
    monkeypatch.setattr(tts.time, "sleep", lambda seconds: None)
    monkeypatch.setattr(
        tts.audio, "_convert",
        lambda source, output, extra=None: output.write_bytes(b"RIFF" + b"0" * 64),
    )
    calls = []

    class Reply:
        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

        def read(self):
            return b"\x00\x00" * 100

    def fake_urlopen(request, timeout=0):
        calls.append(request)
        if len(calls) < 3:
            raise urllib.error.HTTPError(request.full_url, 429, "Too Many Requests", {}, None)
        return Reply()

    monkeypatch.setattr(tts.urllib.request, "urlopen", fake_urlopen)
    output = tmp_path / "line.wav"
    tts._openrouter_voice("Hello", "bram", output, engine="heygen", model="heygen/heygen-voice-1-turbo")
    assert len(calls) == 3
    assert output.is_file()
    calls.clear()
    with pytest.raises(tts.audio.AudioError):
        tts._openrouter_voice("Hello", "bram", output, engine="heygen", attempts=1)
    assert len(calls) == 1


def test_a_daily_quota_is_not_retried_and_is_explained(monkeypatch, tmp_path):
    import io
    import urllib.error

    monkeypatch.setattr(tts.audio, "openrouter_key", lambda: "key")
    monkeypatch.setattr(tts.audio, "openrouter_blocked", lambda: False)
    monkeypatch.setattr(tts.voice_clone, "is_clone", lambda voice: False)
    monkeypatch.setattr(tts.time, "sleep", lambda seconds: None)
    calls = []

    def fake_urlopen(request, timeout=0):
        calls.append(request)
        body = io.BytesIO(b'{"error":{"message":"Rate limit exceeded: free-models-per-day"}}')
        raise urllib.error.HTTPError(request.full_url, 429, "Too Many Requests", {}, body)

    monkeypatch.setattr(tts.urllib.request, "urlopen", fake_urlopen)
    with pytest.raises(tts.audio.AudioError) as caught:
        tts._openrouter_voice(
            "Hello", "bram", tmp_path / "line.wav", engine="heygen",
            model="heygen/heygen-voice-1-turbo",
        )
    message = str(caught.value)
    assert "daily allowance" in message
    assert "free-models-per-day" in message
    assert len(calls) == 1


def test_cache_key_changes_with_emotion():
    plain = tts.line_cache_key("minimax", "", "voice", "hello", 1.0, "en")
    sad = tts.line_cache_key("minimax", "", "voice", "hello", 1.0, "en", "sad")
    assert plain != sad


def test_minimax_request_carries_the_emotion_and_clean_text(monkeypatch, tmp_path):
    import urllib.request

    monkeypatch.setattr(tts.audio, "minimax_key", lambda: "test-key")
    monkeypatch.setattr(tts.audio, "_convert", lambda source, output, extra=None: output.write_bytes(b"RIFF" + b"0" * 64))
    seen = {}

    class Reply:
        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

        def read(self):
            return json.dumps({"data": {"audio": "00" * 100}, "base_resp": {"status_code": 0}}).encode()

    def fake_urlopen(request, timeout=0):
        seen["body"] = json.loads(request.data.decode())
        return Reply()

    monkeypatch.setattr(urllib.request, "urlopen", fake_urlopen)
    tts._minimax_voice("I missed you.", "female-shaonv", tmp_path / "out.wav", emotion="sad")
    assert seen["body"]["voice_setting"]["emotion"] == "sad"
    assert seen["body"]["text"] == "I missed you."
    for automatic in ("", "auto"):
        tts._minimax_voice("Hello.", "female-shaonv", tmp_path / "auto.wav", emotion=automatic)
        assert "emotion" not in seen["body"]["voice_setting"]


def test_voiceover_prepares_each_line_for_the_selected_engine(monkeypatch, tmp_path):
    monkeypatch.setattr(settings_store, "DATA", tmp_path)
    monkeypatch.setattr(settings_store, "get_secret", lambda name: "sk-test" if name == "openrouter" else "")
    monkeypatch.setattr(audio, "openrouter_available", lambda: True)
    monkeypatch.setattr(audio, "openrouter_blocked", lambda: False)
    monkeypatch.setattr(audio, "openrouter_media_available", lambda: True)
    monkeypatch.setattr(stt, "_whisper_command", lambda: None)
    calls = []

    def fake_sample(engine, voice, text, cache, rate=1.0, language="", emotion="", model="", **options):
        calls.append((engine, text, emotion))
        path = Path(cache) / f"line-{len(calls)}.wav"
        path.write_bytes(b"RIFF" + b"0" * 64)
        return path

    monkeypatch.setattr(tts, "voice_sample", fake_sample)
    monkeypatch.setattr(voice_takes, "_probe", lambda path: 0.4)
    monkeypatch.setattr(voice_takes, "_check", lambda path: {"available": True, "duration": 0.4})
    monkeypatch.setattr(
        voice_takes, "_concat",
        lambda parts, output: output.write_bytes(parts[0].read_bytes()),
    )
    import app

    api = TestClient(app.app)
    reply = api.post("/api/voices/voiceovers", json={
        "engine": "minimax", "voice": "female-shaonv",
        "text": "Hello. [sad] I missed you. [laughs] It is late, [scared] who is there?",
    })
    assert reply.status_code == 400
    assert calls == []
    reply = api.post("/api/voices/voiceovers", json={
        "engine": "minimax", "voice": "female-shaonv", "text": "[sad] Hello. [laughs] Goodbye.",
    })
    assert reply.status_code == 200
    assert calls == [("minimax", "Hello. (laughs) Goodbye.", "sad")]


def test_heygen_voiceover_keeps_tags_in_the_text(monkeypatch, tmp_path):
    monkeypatch.setattr(settings_store, "DATA", tmp_path)
    monkeypatch.setattr(stt, "_whisper_command", lambda: None)
    calls = []

    def fake_sample(engine, voice, text, cache, rate=1.0, language="", emotion="", model="", **options):
        calls.append((text, emotion))
        path = Path(cache) / f"line-{len(calls)}.wav"
        path.write_bytes(b"RIFF" + b"0" * 64)
        return path

    monkeypatch.setattr(tts, "voice_sample", fake_sample)
    monkeypatch.setattr(voice_takes, "_probe", lambda path: 0.4)
    monkeypatch.setattr(voice_takes, "_check", lambda path: {"available": True, "duration": 0.4})
    monkeypatch.setattr(
        voice_takes, "_concat",
        lambda parts, output: output.write_bytes(parts[0].read_bytes()),
    )
    import app

    api = TestClient(app.app)
    script = "[sad] " + "Wait… " * 832 + "OK"
    assert len(script) == 5000
    reply = api.post("/api/voices/voiceovers", json={
        "engine": "heygen", "voice": "bram", "text": script,
    })
    assert reply.status_code == 200, reply.text
    assert calls == [(script, "")]
    assert reply.json()["model"] == tts.DEFAULT_MODELS["heygen"]
    take = reply.json()
    assert take["voice_name"] == "bram"
    assert take["started"] <= take["created"]
    assert take["label"] == voice_takes.generation_title(take["model"], "bram", take["started"])
    assert "missed you" not in take["label"]


def test_catalog_exposes_the_tag_options_and_the_page_uses_them():
    from pathlib import Path as P

    import app

    catalog = TestClient(app.app).get("/api/voices/catalog").json()
    assert catalog["voice_tags"]["heygen"]["options"]
    assert catalog["voice_tags"]["minimax"]["options"]
    page = (P(__file__).resolve().parents[1] / "static" / "voice" / "next.js").read_text()
    assert "emotionRows" in page and "Emotion" in page
    assert "emotion: scriptEmotion" in page

def test_automatic_preview_never_promotes_a_midline_emotion():
    import app
    response = TestClient(app.app).post("/api/voices/sample", json={
        "engine": "minimax", "text": "Hello, [scared] who is there?", "emotion": "auto",
    })
    assert response.status_code == 400
    assert "Voiceover" in response.json()["detail"]


def test_automatic_preserves_only_authored_heygen_directions():
    for default in ("auto", ""):
        text = "Hello, [scared] who is there?"
        assert voice_tags.prepare(text, "heygen", default)["text"] == text
        assert voice_tags.prepare("Hello.", "heygen", default)["text"] == "Hello."
