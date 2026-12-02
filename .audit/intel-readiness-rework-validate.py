"""Reuse the inherited recorder without overwriting its failed-run evidence."""

import importlib.util
import datetime
import json
import os
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET


if len(sys.argv) != 3 or sys.argv[1] not in {"affected", "full"}:
    raise SystemExit("usage: intel-readiness-rework-validate.py affected|full OUTPUT_DIRECTORY")

output = Path(sys.argv[2]).resolve()
if any((output / (sys.argv[1] + suffix)).exists() for suffix in (".json", ".log", ".xml", "-data")):
    raise SystemExit("refusing to overwrite existing validation evidence")

spec = importlib.util.spec_from_file_location(
    "readiness_recorder", Path(__file__).with_name("intel-readiness-validate.py"),
)
recorder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(recorder)
mode = sys.argv[1]
paths = []
if mode == "affected":
    paths = [
        "tests/test_classic_queue_review_browser.py",
        "tests/test_classic_source_clean_ui.py",
        "tests/test_classic_cut_empty_browser.py",
        "tests/test_classic_moments_player.py",
        "tests/test_classic_translate_badge.py",
        "tests/test_classic_source_clean_gates.py",
        "tests/test_classic_source_clean_browser.py",
        "tests/test_classic_cut_clean_browser.py",
        "tests/test_classic_phase5_browser.py",
        "tests/test_classic_source_review_persistence.py",
        "tests/test_classic_runtime_pin.py",
    ]

output.mkdir(parents=True, exist_ok=True)
environment = dict(os.environ)
for name in ("VIBECUT_EDITION", "VIBECUT_FEATURES", "NODE_OPTIONS", "CLASSIC_QUEUE_APP_OVERRIDE"):
    environment.pop(name, None)
environment.update(PLAYWRIGHT_MODULE=recorder.PLAYWRIGHT, PYTHONUNBUFFERED="1", NO_COLOR="1")
command = [str(recorder.ROOT / ".venv/bin/python"), "-m", "pytest", "-q", "-rs", *paths,
           "--basetemp=" + str(output / (mode + "-data")),
           "--junitxml=" + str(output / (mode + ".xml"))]
report = {
    "started": datetime.datetime.now(datetime.timezone.utc).isoformat(),
    "head": recorder.git("rev-parse", "HEAD"),
    "branch": recorder.git("branch", "--show-current"),
    "command": command,
    "playwright": recorder.PLAYWRIGHT,
    "edition": environment.get("VIBECUT_EDITION"),
    "features": environment.get("VIBECUT_FEATURES"),
    "hashesBefore": recorder.hashes(),
}
with (output / (mode + ".log")).open("w") as log:
    result = subprocess.run(command, cwd=recorder.ROOT, env=environment, stdout=log, stderr=subprocess.STDOUT)
report["exit"] = result.returncode
report["hashesAfter"] = recorder.hashes()
report["unchanged"] = report["hashesBefore"] == report["hashesAfter"]
report["finished"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
xml = output / (mode + ".xml")
if xml.exists():
    tree = ET.parse(xml).getroot()
    suites = [tree] if tree.tag == "testsuite" else tree.findall("testsuite")
    report["counts"] = {key: sum(int(s.get(key, 0)) for s in suites)
                        for key in ("tests", "failures", "errors", "skipped")}
    report["failures"] = [
        {"test": case.get("name"), "classname": case.get("classname"),
         "detail": "\n".join(node.text or "" for node in case if node.tag in ("failure", "error"))}
        for case in tree.iter("testcase")
        if case.find("failure") is not None or case.find("error") is not None
    ]
(output / (mode + ".json")).write_text(json.dumps(report, indent=2) + "\n")
print(json.dumps({k: v for k, v in report.items() if k not in ("hashesBefore", "hashesAfter", "failures")}, indent=2))
raise SystemExit(result.returncode if report["unchanged"] else 1)
