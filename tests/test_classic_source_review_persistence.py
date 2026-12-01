"""Source review survives normal text editing without any media or rendering."""

from __future__ import annotations

import json

import pytest
from fastapi.testclient import TestClient

import app


@pytest.fixture
def source_review(tmp_path, monkeypatch):
    jobs = tmp_path / "jobs"
    directory = jobs / "review-job"
    directory.mkdir(parents=True)
    monkeypatch.setattr(app, "JOBS", jobs)
    job = {
        "id": "review-job", "created": 1, "updated": 1,
        "status": "source_ready", "progress": 1, "message": "Source ready",
        "error": None, "mode": "clean", "options": {}, "analysis": None,
        "source": {
            "name": "review.mp4", "path": str(tmp_path / "absent-source.mp4"),
            "duration": 12, "width": 1280, "height": 720, "fps": 30,
            "has_audio": False, "size": 0,
        },
        "renders": {}, "artifacts": {}, "artifact_ids": [],
    }
    (directory / "job.json").write_text(json.dumps(job), encoding="utf-8")
    client = TestClient(app.app)
    layer = {
        "id": "prepared-region", "method": "blur", "source": "scan",
        "box": {"x": 0.2, "y": 0.6, "w": 0.5, "h": 0.12},
        "ranges": [{"start": 1, "end": 4}], "tracklet_id": "prepared-track",
        "label": "Prepared review", "radius": 8,
    }
    review_url = "/api/classic/jobs/review-job/clean/source/review"
    saved = client.post(review_url, json={"clean": [layer]})
    assert saved.status_code == 200, saved.text
    before = client.get(review_url).json()
    assert before["status"] == "review_ready"
    assert len(before["clean"]) == 1
    assert before["rendered"] is False
    return client, review_url, before


@pytest.mark.parametrize("scope", ["source", "cut"])
def test_text_save_preserves_prepared_source_review(source_review, scope):
    client, review_url, before = source_review

    clip = {"scene": 0, "start": 0, "end": 12, "dur": 12, "role": "source"}
    if scope == "cut":
        clip = {"scene": 0, "start": 2, "end": 8, "dur": 6, "role": "hook"}
    response = client.put(
        "/api/classic/jobs/review-job/text",
        json={"clips": [clip], "overlays": [], "effects": [], "clean": []},
    )
    assert response.status_code == 200, response.text
    assert response.json()["cut"]["clean"] == []

    after = client.get(review_url).json()
    assert after == before, (
        f"INTEL-20261201-02: {scope} text save lost prepared source review; "
        f"before={before!r}; after={after!r}"
    )
    reopened = client.get("/api/jobs/review-job").json()
    assert reopened["classic_text"]["source"]["clean"] == before["clean"]
    assert reopened["renders"] == {}
    assert not reopened.get("source_clean")


def test_cut_lookup_carry_preserves_prepared_source_review(source_review):
    client, review_url, before = source_review
    source_clip = {"scene": 0, "start": 0, "end": 12, "dur": 12, "role": "source"}
    source_save = client.put(
        "/api/classic/jobs/review-job/text",
        json={"clips": [source_clip], "clean": before["clean"]},
    )
    assert source_save.status_code == 200, source_save.text
    # Set up an independent prepared review after the source cut exists.
    response = client.post(review_url, json={"clean": before["clean"]})
    assert response.status_code == 200, response.text
    clip = {"scene": 0, "start": 2, "end": 8, "dur": 6, "role": "hook"}
    lookup = client.post("/api/classic/jobs/review-job/text", json={"clips": [clip]})
    assert lookup.status_code == 200, lookup.text
    payload = lookup.json()
    assert payload["source_clean_added"] == 1
    assert payload["cut"]["clean"][0]["ranges"] == [{"start": 0.0, "end": 2.0}]
    assert payload["cut"]["clean"][0]["box"] == before["clean"][0]["box"]
    after = client.get(review_url).json()
    assert after == before, (
        "INTEL-20261201-02: cut lookup carried a source layer but lost the "
        f"prepared review; before={before!r}; after={after!r}"
    )


def test_deleted_carried_cut_layer_stays_empty_on_lookup(source_review):
    client, _review_url, before = source_review
    source_clip = {"scene": 0, "start": 0, "end": 12, "dur": 12, "role": "source"}
    response = client.put(
        "/api/classic/jobs/review-job/text",
        json={"clips": [source_clip], "clean": before["clean"]},
    )
    assert response.status_code == 200, response.text
    clip = {"scene": 0, "start": 2, "end": 8, "dur": 6, "role": "hook"}
    lookup = client.post("/api/classic/jobs/review-job/text", json={"clips": [clip]})
    assert lookup.status_code == 200, lookup.text
    carried = lookup.json()["cut"]["clean"]
    assert len(carried) == 1
    deleted = client.put(
        "/api/classic/jobs/review-job/text",
        json={"clips": [clip], "clean": [], "source_clean_deleted": [carried[0]["id"]]},
    )
    assert deleted.status_code == 200, deleted.text
    assert deleted.json()["cut"]["clean"] == []
    for _ in range(2):
        reopened = client.post("/api/classic/jobs/review-job/text", json={"clips": [clip]})
        assert reopened.status_code == 200, reopened.text
        assert reopened.json()["cut"]["clean"] == []
        assert reopened.json()["source_clean_added"] == 0
