"""Exercise Welcome and Settings in one fresh run and retain its evidence."""
import json
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
STATE = HERE.parents[2] / "build/verify/current.json"
DIALOG = 'dialog[open][aria-label="Settings"]'


def lifecycle(command):
    subprocess.run([HERE / "duckverify.sh", command], check=True)


def drive(*args):
    return subprocess.check_output(["node", HERE / "drive.mjs", *args], text=True).strip()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def main():
    lifecycle("launch")
    try:
        lifecycle("doctor")
        run = json.loads(STATE.read_text())
        drive("wait", "[data-dropzone]")
        drive("shot", "welcome")
        drive("click", ".toolbar-settings")
        drive("wait", DIALOG)
        rows = drive("text", DIALOG + " .settings-grid")
        for label in ("Vision", "Speech", "AI fill", "Voices", "Rewrite"):
            require(label in rows, f"Missing engine row: {label}")
        require("<scratch root>" in rows, "Settings shows the wrong data root")
        drive("type", "#translation-engine", "custom")
        require("Choose a model folder first." in drive("text", "#toast"), "Missing folder message")
        drive("wait", "#translation-engine:has(option[value=auto]:checked)")
        require(drive("count", "#translation-path:disabled") == "1", "Folder field stayed enabled")
        stored = json.loads(drive("api", "GET", "/api/settings"))
        require(stored["translation"]["engine"] == "auto", "Translation selection was saved")
        drive("shot", "settings-translation-refused")
        drive("click", DIALOG + ' [data-action="close-modal"]')
        require(drive("count", DIALOG) == "0", "Settings stayed open")
    finally:
        lifecycle("cleanup")
    evidence = Path(run["EVIDENCE"])
    for name in ("welcome.png", "settings-translation-refused.png", "steps.log"):
        require((evidence / name).stat().st_size > 0, f"Missing evidence: {name}")
    require(not Path(run["RUN_DIR"]).exists(), "Scratch run was retained")
    print(f"Welcome and Settings passed. Evidence: {evidence}")


if __name__ == "__main__":
    main()
