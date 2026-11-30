"""A verifier must identify the source being served even before a helper build."""
import importlib.util
import os
import subprocess
import sys

import pytest
from pathlib import Path


@pytest.fixture
def lifecycle():
    script = Path(__file__).resolve().parents[1] / ".claude/skills/verify/duckverify.py"
    spec = importlib.util.spec_from_file_location("duckverify", script)
    lifecycle = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lifecycle)
    return lifecycle


def test_unbuilt_checkout_and_dirty_source(lifecycle, monkeypatch, tmp_path):
    monkeypatch.setattr(lifecycle, "REPO", tmp_path)
    for name in ("duckcore", "static/duck", "tools"):
        (tmp_path / name).mkdir(parents=True)
    (tmp_path / "duck_app.py").write_text("")
    page = tmp_path / "static/duck/app.js"
    page.write_text("first")
    original = lifecycle.source_fingerprint()
    page.write_text("other")
    assert lifecycle.source_fingerprint() != original
    page.write_text("first")
    assert lifecycle.source_fingerprint() == original


def test_cleanup_rechecks_child_parent(lifecycle, monkeypatch, tmp_path):
    monkeypatch.setattr(lifecycle, "live_processes", lambda: {10: (1, 10), 11: (10, 11)})
    identities = {10: (100, 10, 1), 11: (200, 11, 99)}
    monkeypatch.setattr(lifecycle, "process_info", identities.get)
    state = {"LAUNCH_PID": 10, "PROCESS_CWD": str(tmp_path)}
    assert lifecycle.run_processes(state, {10: 100}) == {10: 100}


@pytest.mark.skipif(sys.platform != "darwin", reason="uses macOS process identity")
def test_cleanup_identifies_detached_helper(lifecycle, tmp_path):
    state = {"TOKEN": "scratch-test", "PROCESS_CWD": str(tmp_path.resolve()), "PROCESS_STARTS": {}}
    marked_env = {**os.environ, "DUCK_VERIFY_HELPER": lifecycle.helper_marker(state)}
    processes = []
    try:
        for env in (marked_env, os.environ):
            processes.append(subprocess.Popen(
                [sys.executable, "-c", "import time; time.sleep(30)"],
                cwd=tmp_path, env=env, start_new_session=True,
            ))
        helper, unrelated = processes
        with pytest.raises(lifecycle.VerifyError, match="unverified PIDs"):
            lifecycle.stop_processes(state)
        assert helper.wait(timeout=2) < 0
        assert unrelated.poll() is None
    finally:
        for process in processes:
            if process.poll() is None:
                process.terminate()
            process.wait(timeout=2)


def test_orphans_after_launcher_exit(lifecycle, monkeypatch, tmp_path):
    table = {11: (1, 10), 12: (1, 12)}
    identities = {11: (101, 10, 1), 12: (102, 12, 1)}
    monkeypatch.setattr(lifecycle, "live_processes", lambda: table)
    monkeypatch.setattr(lifecycle, "process_info", identities.get)
    monkeypatch.setattr(lifecycle, "is_run_helper", lambda pid, state: True)
    monkeypatch.setattr(lifecycle.subprocess, "run", lambda *a, **kw: subprocess.CompletedProcess([], 0, "11\n12\n", ""))
    state = {"LAUNCH_PID": 10, "PROCESS_CWD": str(tmp_path)}
    assert lifecycle.run_processes(state, {10: 100}) == {11: 101, 12: 102}
