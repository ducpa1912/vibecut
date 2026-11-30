# Isolated UI verification

Revision of REQ-20261127-01. The verifier drives DuckSuite's own page and core. Claude and Codex resolve the same implementation.

## Acceptance evidence

- Welcome appeared on a fresh scratch root. Settings displayed the expected engine rows and the scratch storage location.
- Selecting a custom translation engine without a folder displayed the missing-folder message. The selection returned to Apple and the core still reported the default engine.
- The packaged smoke test captured both screens, closed Settings, stopped the run, removed scratch data and found its screenshots and step log afterward.
- A browser process that exits during startup produces a failed launch. An interruption during publication rolls the run back.
- Cleanup checks process birth and parentage. A detached marked helper and an unrelated process were started in the same directory. Cleanup stopped the helper and preserved the unrelated process. A separate regression covers two helpers surviving their launcher in different process groups.
- Consumer Chrome started detached updater processes that outlived the page. Cleanup preserved the run until they exited. The default now uses the installed Chrome for Testing with a private profile and a mock keychain.

## Coverage still open

Import, timeline, Clean and colour preview need supplied footage. The native file picker, Swift shell and WKWebView need a founder hand test. The browser evidence covers the web UI only.

## Local sign-off

Accepted on 2026-11-30. The isolated Welcome and Settings journey passed in the original checkout. Screenshots and step results are in `build/verify/evidence/20261130-231616-978dd5077a6f/`. The interrupted launch left the runs directory empty. JavaScript and shell syntax checks passed. The serial suite reported 481 passed, one skipped and five warnings. An earlier concurrent run failed the render-estimate test and timed out opening Settings. Both passed when run sequentially. The independent cleanup review accepted the orphaned-group fix.
