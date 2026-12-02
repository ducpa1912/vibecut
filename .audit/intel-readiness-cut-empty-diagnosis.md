# Empty-cut timeout diagnosis

## Result

The historical full-suite timeout remains **INCONCLUSIVE**. The original run recorded only the `waitForFunction` timeout at `classic_cut_empty.spec.mjs:251`; its fixture directory contains no browser screenshot, trace or request log. A later browser trace cannot establish what that earlier page displayed. No product defect or invalid selector was proved, so no product or assertion change was made.

The exact original browser test passed by itself on the current app/test content. A full run with a temporary, assertion-preserving browser probe also passed. In that trace, the result view was in Edit, `#clean-scan-start` was visible and enabled, both click capture and bubble fired, and the browser sent `POST /api/jobs/j1/check` with `{"force":false,"sample_text":true}`. Its existing route fixture returned HTTP 200 with a ready, confirmed empty report. `startTextScan()` then wrote `Text on screen: 0 regions across this cut.` to `#clean-scan-status`, and the unchanged predicate passed. The observed flow is therefore not explained by a wrong mode, hidden control, missing click, wrong request or mismatched status assertion. The original divergence remains unexplained.

The instrumented full run used 2310 tests total, with 2206 passed, 104 skipped, zero failures and zero errors. It is diagnostic only because the browser spec contained temporary instrumentation during that run. The original `tests/browser/classic_cut_empty.spec.mjs` bytes were restored exactly; its SHA-256 is `24410c4bbd4b441e8edd38bc3c3d4cc7ba9a62a67dbcdba7f1b2a8735e6a233e`, matching both the prior failed run and current source. The application controller SHA-256 remains `7df56a4bc2b7ee89ca0343a977e783d3d2c9fff02e8dee72fcfab8a915b52338`.

## Evidence

- Prior exact-source full failure: `/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-readiness-keyboard/validation-signed/full.json`, `full.xml`, `full.log`; the failing test's saved fixture has only `uvicorn.log` and generated data, no browser evidence.
- Isolated original browser test: `/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-readiness-empty-cut/diagnostic-original/original.xml`; 1 passed.
- Direct instrumented browser trace and viewport screenshots: `/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-readiness-empty-cut/diagnostic-browser/`.
- Instrumented full-run JSON/JUnit/log plus actual Edit-mode status screenshots and event/request records: `/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-readiness-empty-cut/diagnostic-full/`.
- Temporary spec copy: `diagnostic-full/classic_cut_empty.spec.original.mjs`. Instrumentation added event/status/request capture only; all original waits and assertions remained unchanged. The tracked spec is restored to the recorded original digest.

Final uninstrumented expanded affected and default-full validation is still required. The affected recorder now includes `tests/test_classic_cut_empty_browser.py`; no prior output was overwritten.
