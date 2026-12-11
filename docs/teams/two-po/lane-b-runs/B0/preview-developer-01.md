# B0 normal-preview regression developer 01

Goal: close only the missing ordinary-preview per-clip grade regression.

## Admission · PASS

- Session: `ses_dce626234ffeanmblJ1QGn6cZd`; independent root developer; no parent or fork.
- Runtime: exact-session SQLite metadata binds `build`, `xingchi/gpt-6.1-sol#high` to `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-core`.
- Branch: `lb/b0-clip-scope`; HEAD/base: `0a5d648d5cc7fe2b205db9652b5418b11afbfd7a`.
- Preserved admission state: five modified production files and untracked `tests/test_clip_scope.py`; hashes recorded before source edits.
- Evidence: `build/two-po/B/rollover/B0-preview-developer-01-admission.json` in the original checkout.
- Write ownership: `tests/test_clip_scope.py` only, plus this checkpoint and uniquely named original-checkout rollover scratch/logs.
- Scope: TestClient ordinary clean-preview GET, real `render_frame`, grade/cube selection, bounded historical-signature fault, focused checks only.
- Open TODO: inspect the current B0 brief and route/test path; add regression; prove red; run requested scoped checks; record final hashes and release ownership.
- Next owner: this developer, then dispatcher `ses_dd0709682ffeoJjtiD9ux0h3gL`, then independent tester.

## Milestone 2 · historical red and focused green

- Session: `ses_dce626234ffeanmblJ1QGn6cZd`.
- Added two parameterized tests, five cases, and one shared temporary-project fixture in `tests/test_clip_scope.py`.
- Three route cases cover inherited Mono, inferred Teal and orange override, and explicit inherited clip index 2 over the repeated 1–2 second source span.
- Two direct `render_frame` cases cover source-time inference without `clip_index` for old callers.
- Passing tests retain real `render_frame`, grade resolution, cube baking, and filter construction. Only media/probe/device/process boundaries are stubbed; the process stub writes minimal mocked JPEG bytes inside pytest temporary data.
- Historical fault: `B0-preview-developer-01-historical-signature.py` replaces the renderer only in its own Python process with a forwarding adapter that lacks `clip_index`.
- Red command: `python3 <rollover>/B0-preview-developer-01-historical-signature.py -q tests/test_clip_scope.py -k test_clean_preview_route_uses_effective_clip_grade --basetemp=<rollover>/B0-preview-developer-01-red -p no:cacheprovider`.
- Red result: `3 failed, 7 deselected in 0.72s`, exit 1 as expected. Each response was HTTP 500 with `legacy_render_frame() got an unexpected keyword argument 'clip_index'`.
- Focused green command: `python3 -m pytest -q tests/test_clip_scope.py -k 'test_clean_preview_route_uses_effective_clip_grade or test_render_frame_infers_clip_grade_for_legacy_callers' --basetemp=<rollover>/B0-preview-developer-01-focused -p no:cacheprovider`.
- Focused green result: `5 passed, 5 deselected in 0.98s`, exit 0.
- Evidence: original-checkout `build/two-po/B/rollover/B0-preview-developer-01-red.log` and `B0-preview-developer-01-focused.log`. `<rollover>` is that original-checkout rollover directory.
- Open TODO: run the requested two-file pytest, JavaScript syntax, and whitespace checks; inspect the incremental test diff; verify final candidate hashes; release ownership.
- Next owner: this developer, then dispatcher `ses_dd0709682ffeoJjtiD9ux0h3gL`, then independent tester.

## Workflow decisions

- Loaded the worker contract, Poteto mode, focused TDD workflow, repository contract, working documents, and two-PO operations guide.
- User scope overrides generic delegation, production fixes, shared-document updates, Git writes, PR work, UI checks, and full-suite gates.
- Production already contains the fix. Historical red evidence will use an isolated in-memory signature fault, never a production source edit.
- No subagents, sessions, installs, downloads, live servers, browser, app, build, render process, footage, or B1 work.

## Milestone 1 · regression path scoped

- Session: `ses_dce626234ffeanmblJ1QGn6cZd`.
- Evidence: `main.py:1563–1570` calls real `render_frame` with `clip_index`; `render.py:544–644` selects a clip, bakes its effective cube, and sends the filter to `_run`.
- Test data shape: one temporary project, an edit with inherited Mono and an overridden Teal and orange clip, a repeated source span, captured process commands, and mocked JPEG bytes.
- Planned assertions: ordinary GET returns HTTP 200 with exact mocked JPEG bytes; the emitted filter contains exactly the expected real baked cube.
- Compatibility cases: omitted route `clip_index`, explicit index for a repeated source span, and direct old-style `render_frame` calls without that keyword.
- Principles applied: Test Behavior, Not Implementation changes assertions to HTTP output and the external process filter. Prove It Works requires executable historical red evidence and final file hashes.
- Checklist: `build/two-po/B/rollover/B0-preview-developer-01.todo.md` in the original checkout.
- Open TODO: add tests; run the isolated historical-signature failure; run the requested checks; release ownership.
- Next owner: this developer, then dispatcher `ses_dd0709682ffeoJjtiD9ux0h3gL`, then independent tester.

## Final status · PASS · ownership released

Goal: close only the missing ordinary-preview per-clip grade regression.

- Session: `ses_dce626234ffeanmblJ1QGn6cZd`; role remains independent root developer, `build`, `xingchi/gpt-6.1-sol#high`, no parent or fork.
- Candidate remains `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-core`, branch `lb/b0-clip-scope`, HEAD/base `0a5d648d5cc7fe2b205db9652b5418b11afbfd7a`.
- Only code/test change this session: `tests/test_clip_scope.py`, with two imports, one temporary-project fixture, and two parameterized tests totaling five cases.
- `test_clean_preview_route_uses_effective_clip_grade`: three ordinary GET cases assert HTTP 200, exact JPEG response bytes, and exactly one expected real baked-cube filter. Cases cover inherited whole-cut grade, source-time inferred clip override, and explicit clip index for a repeated source span.
- `test_render_frame_infers_clip_grade_for_legacy_callers`: two direct calls omit `clip_index` and select inherited or overridden grade by source time.
- All existing tests/helpers remain identical. A byte comparison confirms the original file payload is unchanged except for the two imports. All five inherited production-file hashes match admission.
- Historical red proof: isolated old-signature adapter, `3 failed, 7 deselected`, exit 1. Decisive response: `{"detail":"legacy_render_frame() got an unexpected keyword argument 'clip_index'"}` and `500 == 200`. No production source was edited for this fault.
- Focused new-regression command and result: `python3 -m pytest -q tests/test_clip_scope.py -k 'test_clean_preview_route_uses_effective_clip_grade or test_render_frame_infers_clip_grade_for_legacy_callers' --basetemp=<rollover>/B0-preview-developer-01-focused -p no:cacheprovider`; `5 passed, 5 deselected in 0.98s`, exit 0.
- Requested scoped command and result: `python3 -m pytest -q tests/test_clip_scope.py tests/test_cut.py --basetemp=<rollover>/B0-preview-developer-01-scoped -p no:cacheprovider`; `23 passed in 2.06s`, exit 0.
- `node --check static/duck/app.js`: exit 0, no output. `git diff --check`: exit 0, no output. The untracked test also passes an explicit trailing-whitespace check.
- All Python runs used `PYTHONDONTWRITEBYTECODE=1` and `TMPDIR=<rollover>/B0-preview-developer-01-tmp`. All pytest data, grade cubes, and logs stayed under the original checkout's rollover directory.
- Evidence files under original-checkout `build/two-po/B/rollover/`: `B0-preview-developer-01-{admission.json,red.log,focused.log,scoped.log,syntax.log,whitespace.log,final-manifest.json,test.diff,historical-signature.py,todo.md}`. The final manifest records preserved original functions, exact session metadata, branch/HEAD/status, and candidate hashes.
- No production edits, Git writes, installs, downloads, subagents, forks, new sessions, live server/browser/app/build/render jobs, actual footage, full suite, other shared docs, or PR draft edits occurred. B1 was not started.

Final SHA-256 hashes:

| Candidate file | SHA-256 |
|---|---|
| `duckcore/edits.py` | `cbbfe6d8ad1e71b181391630fa89212693eb1f2ed4a1acaad6a9b65274f4eaf6` |
| `duckcore/main.py` | `c9edff2756bf9898f4b386b900a24b9282d8bcccc2ae944193f68934ba06d78b` |
| `duckcore/render.py` | `9d27068ce1aea4c6eb93d3e741650da401a5d7e273700f1727c525681ad6516c` |
| `static/duck/app.js` | `432ca00e6a1cc951b4bed537935956880ee3543f02d65aa04bf1c19b909a03bc` |
| `static/duck/app.css` | `e84e9be46dd5e6f73ded2985e150267d75a50ace854338d25d197bbb8c81f028` |
| `tests/test_clip_scope.py` | `2de6a22019fc3899b1d8d942af7bd54ddb9660fb975919f6e3eeb69d1fc7eb0e` |

- Combined candidate SHA-256: `732510a4ed6cf6d0019a32d2a22828baaad83423e20949d3cb407c82f8a974bf`. Computed from compact, sorted JSON mapping relative candidate paths to file SHA-256 values.
- Open TODO: dispatcher admits the fresh independent tester and coordinates the reserved full-suite slot. Independent review/full-suite evidence, footage/live/performance checks, founder interaction review, integration, and final B0 approval remain pending with their existing owners.
- Ownership release: this developer releases `tests/test_clip_scope.py` now. No further code/test writes will follow this checkpoint.
- Next owner: dispatcher `ses_dd0709682ffeoJjtiD9ux0h3gL`, then the independent tester. Astra retains B0 feature approval. Stop before B1.
