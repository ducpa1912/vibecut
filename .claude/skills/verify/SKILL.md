---
name: verify
description: Drive DuckSuite's web UI and local Python core in an isolated Chrome session. Use to verify Welcome, Import, Settings, Edit timeline, Clean layers, and colour on a scratch instance.
---

# Verify DuckSuite

Read [the feature map](features/README.md) and the recipe for the journey you need. The harness
runs the same source page and Python core as the Mac app. Its coverage ends at the browser
boundary. Record native dialogs, the Swift shell, and WKWebView behaviour as untested.

## Dependencies

Work from the DuckSuite checkout root. Use the repo's existing Python environment with the core
dependencies installed, plus Chrome for Testing, FFmpeg and FFprobe for media journeys. Have Bash, Python 3,
curl and lsof on PATH for the lifecycle helper. The launcher finds Chrome for Testing in the local Playwright cache. For a standalone installation, set `DUCK_VERIFY_CHROME` to its executable. Consumer Chrome can start persistent Google Updater processes.

Use Node.js 22 or later with its built-in `fetch` and `WebSocket`. No npm packages are needed.

```sh
command -v bash python3 curl lsof node
node -e 'if (typeof fetch !== "function" || typeof WebSocket !== "function") process.exit(1)'
```

## Lifecycle

```sh
V=.claude/skills/verify/duckverify.sh
D=.claude/skills/verify/drive.mjs
"$V" launch
"$V" doctor
```

Use the lifecycle helper's verdict to check readiness before driving. Launch uses a fresh scratch
root and Chrome profile under `build/verify/runs/<run-id>/` and separate loopback ports. After a failed
step, run doctor again before retrying. Relaunch when you need to verify code changed since launch.
If launch itself fails, use the reported wait or process error and the evidence directory printed
by the launcher. `chrome.log` holds browser startup output when Chrome was reached,
`core.out` and `core.err` hold core output, and `launcher.log` holds launcher worker output.

The driver reads `build/verify/current.json` as data. The lifecycle helper writes it with private
permissions and uppercase `RUN_ID`, `RUN_DIR`, `EVIDENCE`, `PORT`, `CDP_PORT`, and `TOKEN` keys.
Keep that file private. Get the run ID from the lifecycle helper's safe status output. The driver
checks the authenticated health response against the run's exact scratch root, then checks the
page and its DevTools socket against the recorded loopback ports. Leave other local instances and
the founder's app and data alone.

Use only non-sensitive verification fixtures. For a footage journey, set `DUCK_VERIFY_MEDIA` to
the path of an explicitly approved MP4, MOV or M4V such as `/path/to/sample.mp4`. Pass the
quoted path to the driver and leave the original file in place. Skip footage checks without a
suitable fixture. Keep founder projects, the DuckSuite app container, and external services out
of the verification run.

For an automated Welcome and Settings smoke check, use the standalone
[smoke recipe](features/settings.md#welcome-and-settings-smoke-check) before opening a manual run.

## Drive

```sh
node "$D" goto welcome
node "$D" route
node "$D" wait '[data-dropzone]' 10000
node "$D" click '.toolbar-settings'
node "$D" click '#timeline-ruler' 0.25                 # position across element width; default centre
node "$D" click '[data-action="clean-remove"]' accept # answer the browser confirmation
node "$D" type '#translation-engine' custom           # select option or numeric input
node "$D" key Alt+ArrowRight '[data-action="select-clip"][data-clip="0"]'
node "$D" text 'dialog.modal[aria-label="Settings"] h2'
node "$D" count '.project-name'
node "$D" upload '#file-input' "$DUCK_VERIFY_MEDIA"
node "$D" size 1024 700                               # persists across steps in this run
node "$D" shot welcome-empty                         # unique label per screenshot
node "$D" api GET /api/projects
```

Do actions through visible controls. `goto` accepts `welcome` or
`project/<id>/check|edit|clean|preview|render`. After navigation or a mutation, wait for the
destination handle or recheck the expected stored value. A successful click means the event was
delivered. Use a subsequent check to establish the outcome.

The API command accepts GET for the recipe endpoints. It prints selected evidence fields from
health, settings, packs, the project list, Check status, edit lists and details, the look catalog,
and grade cube metadata. Run the project and edit list commands to obtain their respective IDs.

- `wait` defaults to 10,000 ms and accepts 1–300,000 ms. Use a selector for the specific visible
  element. `count` includes hidden matches.
- `click` defaults to the element centre and accepts a horizontal fraction strictly between 0
  and 1. Use `accept` or `dismiss` only for an expected browser confirmation dialog. Use the
  dialog's button for an in-page confirmation.
- `type` sets a select option by its value or enters a number in a numeric or range input.
  `key` supports `b`, `v`, `Escape`, `ArrowLeft` and `ArrowRight` with optional `Alt+` and a
  focus selector.
- `upload '#file-input'` accepts an absolute path or a path relative to the current directory.
  `upload '#grade-lut'` accepts a `.cube` basename in `build/verify/runs/<run-id>/fixtures/`.
  Both inputs require a regular file with a single link. Video uploads exclude the DuckSuite
  app container, including paths that resolve there through a parent-directory link.

## Evidence and cleanup

Keep screenshots and selected evidence from non-sensitive fixtures in
`build/verify/evidence/<run-id>/`. The driver saves screenshots there and appends command names
and outcomes to `steps.log`. Use unique screenshot labels. Capture the before and after state and
the relevant stored fields. Keep credentials, raw replies, real filenames, media, transcripts,
and project data out of logs and shared evidence.

Run `"$V" cleanup` after the last step, including after a failed run. Cleanup removes the scratch
instance and keeps its evidence. Verify the captured evidence still exists after cleanup.

If cleanup reports an unverified PID, it keeps the scratch state. A detached helper can be identified by its inherited run marker. macOS can hide the environment of protected executables. Let an unidentified process exit, then retry cleanup.
