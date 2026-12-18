"""Queue review, terminal Check states and manual rendering without media."""

from pathlib import Path

import pytest

from classic_browser_harness import requirements, run_spec

ROOT = Path(__file__).resolve().parents[1]
SPEC = ROOT / "tests" / "browser" / "classic_queue_review.spec.mjs"


@pytest.mark.parametrize("scenario", [
    "prepared", "saved-edited", "saved-empty", "failed", "cancelled", "manual", "manual-scanned",
    "loading-check", "loading-text", "loading-render",
    "lookup-failed-check", "lookup-failed-text", "lookup-failed-render",
    "check-queued", "check-running",
    "check-recovers", "lookup-recovers",
    "clean-again-stale",
    "navigation-cut-save", "navigation-cut-render", "navigation-cut-render-failed",
    "navigation-cut-save-reopen", "navigation-cut-save-home",
    "overlap-job", "overlap-check", "overlap-text", "overlap-render",
    "aba-job", "aba-check", "aba-text", "aba-render",
])
def test_queue_review_observable_behavior(tmp_path, scenario):
    requirements(need_ffmpeg=False)
    data = tmp_path / "data"
    (data / "jobs").mkdir(parents=True)
    output = run_spec(
        SPEC, data, "j1", tmp_path, timeout=90, need_ffmpeg=False,
        extra_env={"CLASSIC_QUEUE_SCENARIO": scenario},
    )
    assert f"ok queue-review {scenario}" in output
