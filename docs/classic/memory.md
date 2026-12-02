# Classic memory

**Intel empty-cut readiness continuation, 2026-12-02.** A fresh root continued
from signed `4b1bee33176763d9a1827cb199b58438a20a7ab5` in the existing Intel
checkout. The earlier default-full run on `da48839` timed out only at
`classic_cut_empty.spec.mjs:251`. Its retained JUnit and fixture contain no
browser state. The exact uninstrumented browser test passed alone. A temporary
browser probe then captured both viewports. Edit was active, the scan button
was visible, the click reached its handler, Check returned the expected ready
empty report, and `startTextScan()` wrote the exact status required by the
unchanged predicate. The instrumented full run also passed. These later passes
do not identify why the earlier run differed. That single timeout remains
unexplained, so no product or assertion change was made.

After restoring the browser spec byte-for-byte, the uninstrumented expanded
affected set passes **64 tests, zero failures, zero errors and zero skips**.
Default-full passes **2206 tests, zero failures, zero errors and 104 skips**.
Ninety-two skips await real media. Twelve await optional fixtures or packages.
All 313 recorded source/configuration hashes stayed unchanged. The four
edition, feature, Node-options and queue-override variables were unset. The
run also passes compile, dependency, NumPy/Torch/OpenCV/ONNX bridges, 40
JavaScript syntax checks and diff checks. The environment uses NumPy 1.26.4,
Torch 2.2.2, OpenCV 4.11.0 and ONNX Runtime 1.23.2.

The passing uninstrumented run tested `4b1bee33176763d9a1827cb199b58438a20a7ab5`.
The later signed tip adds documentation, audit records and a validation helper.
It does not change product code, tests, dependencies or runtime configuration.
Validation metadata records the exact tested source, tests and configuration.
The controller remains
`7df56a4bc2b7ee89ca0343a977e783d3d2c9fff02e8dee72fcfab8a915b52338`, and the
original browser spec hash remains
`24410c4bbd4b441e8edd38bc3c3d4cc7ba9a62a67dbcdba7f1b2a8735e6a233e`. The
keyboard fix `da48839` and all strict keyboard and source-save-before-cut
assertions remain intact. Independent QA and QC passed on signed candidate
`4ae7d978eae24571d1c79a923ae4f871fe0fb918`. QA passed six browser modules with
36 passes and zero failures, errors or skips. It exercised all 31 queue cases,
Source Clean at both viewports, native Space toggle/focus, source-save-before-cut
ordering and the empty-cut case. QC found no code blocker, verified nine signed
commits and all six runtime-pin checks, and confirmed the live server identity.
The 313 source/test/config hashes match the corrected validation. These are
engineering checks, not founder acceptance. The historical empty-cut timeout
remains unexplained, so readiness stays open for the PO's decision. Parent owns
PO signoff, the separate fresh senior-dev deslop, M1 request, integration and
any authorized push. No founder media or push was used. Founder acceptance
remains open. Evidence is under
`/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-readiness-empty-cut`
and the local diagnosis is in `.audit/intel-readiness-cut-empty-diagnosis.md`.

**Intel keyboard readiness continuation, 2026-12-02.** Fresh root
`ses_dcb93fdbfffeSjN5BMwbMOYGMX` continues signed
`5919114b40f2b8194406845c29edc9a3be37f6b8` in the existing Intel worktree.
Signed keyboard correction is
`da48839e693a4cace5108e825444d76b80d97c81`. Native traces prove timeline repaint
redundantly moved the region manager and its children to their existing
parents, blurring a connected enabled checkbox. With Space held, keydown
reached the checkbox and keyup reached BODY. Two parent checks skip those
redundant moves. The regression holds native Space across a completed frame
request; strict toggle/focus and source-save-before-cut assertions remain.
The unchanged inherited spec and strengthened spec both pass at both viewports.
Forced passing traces retain one checkbox node through Space down/up. Root's
original test set passes 19 tests. Expanded affected validation on the signed
code passes 63 tests, zero failures/errors/skips, with all 313 recorded hashes
unchanged. Default-full validation on the same signed code finished with
2205 passes, one failure and 104 skips, including 92 awaiting real media.
All 313 recorded hashes stayed unchanged. The failure is
`test_empty_confirmed_report_renders_on_first_click`, timing out at
`classic_cut_empty.spec.mjs:251` while waiting for the Edit scan's zero-region
status. Its cause is not established. Source Clean passed in that full run.
The pipeline stopped at this failure; its later checks did not run.
Candidate remains NOT READY. A fresh root must diagnose the current-head
empty-cut scan failure, preserve strict assertions, expand affected coverage
to that module, and complete corrected default-full and final signed-SHA
independent QA/QC. Earlier passing suites do not substitute.
Compile, dependency bridges and scoped deslop/comment review pass. Classic
restarted with the checkout venv on PID 97107; home, health and OpenAPI return
200 and served controller bytes match signed source. The first restart used
shared Python without uvicorn; correcting PATH needed no package/source change.
Prior evidence and untracked `.audit` and `.archify` remain preserved. Current
checklist is `.audit/intel-readiness-keyboard.todo.md`; evidence is under the
approved temporary `classic-readiness-keyboard` directory. Parent owns PO
signoff and the separately queued fresh senior-dev deslop. No push or founder
media was used. Founder acceptance remains open. The continuation brief is
`.audit/intel-readiness-cut-empty-next-root.md`. This entry supersedes status below.

**Intel readiness validation rework, 2026-12-02.** Fresh root
`ses_dcbc4ae6effezrFXhUL17SqWBG` resumes signed `6533582` after collecting
the inherited full suite and independent QA test run before tracked edits.
That full run had 2202 passes, four stale-signature failures and 104 skips.
QA passed eight cases. Its later terminal verdict was BLOCKED after optional
screenshot OCR timed out during report reconciliation. The runner's earlier
ISSUES label was provisional; both records remain retained.
The three Python source-test modules now locate `prepareResult(` without
assuming its optional arguments. Browser request traces at both viewports
prove that Source Clean mode ends before the cut lookup starts. The test now
waits for that POST response to complete and retains the strict source-save
before cut-lookup assertion. No controller or processing code changed.
Signed test candidate `ab58b76fe18b657cf87291455c28999ccfe8ffdb` passes all
63 affected tests with zero skips. Its corrected default full suite passes
2206 tests with zero failures/errors and 104 skips, including 92 awaiting
real media. Both edition overrides were unset and all 313 recorded
source/configuration hashes stayed unchanged. The corrected focused run
passes 19 tests with zero skips. Compile, all 36 static JavaScript files,
dependency bridges and 78 runtime pins pass.
Scoped comment review found no changes to make. Classic restarted on PID
89978; home, health and OpenAPI return 200 and the served controller matches
the signed source. The final signed tip, corrected affected/default full
results, skip reasons, historical keyboard failures and exact-SHA independent
QA/QC are recorded through `.audit/intel-readiness-parent-handoff.md`, with
evidence under the approved temp `classic-readiness-rework` directory. The
final docs-only checkpoint records these terminal results; its source/tests
match the validated candidate. Fresh QA/QC review that exact final signed tip.
Parent owns PO signoff, the additional fresh senior-dev deslop sprint and
authorized integration/push. Founder acceptance remains open. This entry
supersedes the readiness status below. No push or founder media was used.

**Intel readiness closeout, 2026-12-02.** Fresh root
`ses_dce3df18dffeCf5XLBoCbrV5Dw` resumes signed `0347830` on
`codex/classic-intel`. The previous root, QA and QC are idle. Their terminal
receipts are collected. Signed code candidate
`3aa4c382920ec901097df34f5f5e4fd4034d76d7` guards Clean again and revokes
Source Clean ownership before cut-navigation persistence. Direct cut navigation
acquires a token. `openJob` passes its existing token, preserving normal error
recovery. The final controller probe passes all 32 cases. Independent browser
additions cover recovery, same-job reopen, Home and late render responses.
The probe's single-microtask setup and URL-update count were corrected without
changing product code. Playwright 1.49.1 is retained without package or
requirements changes. Final signed SHA, affected/full results, skips, keyboard
qualification, browser restoration and independent QA/QC verdicts belong in
`.audit/intel-readiness-parent-handoff.md` and its linked evidence. The restarted
server returns 200 for home, health and OpenAPI. Served controller bytes match
the signed code candidate.
Parent owns PO signoff, the extra fresh senior-dev deslop sprint, integration
and authorized push to `classic`. No push or founder media is part of this run.
Founder acceptance remains open. This entry supersedes the active-work status
in the December 1 readiness entry below.

**Intel Source Clean readiness repair, 2026-12-01.** Root
`ses_dcf9fd181ffeCQaM2HOnHL3027` owns the release blocker from `a656aa6` on
`codex/classic-intel`. Exact file reservations are in
`.audit/intel-20261201-readiness-handoff.md`. Provisional queue layers now stay
locked until Check, saved review and render status load for the current open;
active Check, failed lookups and stale open/render continuations cannot unlock
another review. Independent QA owns delayed saved-empty and overlapping-open
browser regressions; independent QC reproduced the stale render-response race
and requested the corresponding identity guard. Qualified `.venv` and recorded
Playwright 1.49.1 / Chromium 131.0.6778.33 are unchanged. Initial affected run
had 19 passes and two keyboard assertion failures; subsequent base and candidate
rechecks each passed both browser modules. All runs are retained under approved
temporary `opencode/classic-readiness-{dispatch,qa,qc}` evidence directories.
Full suite and exact signed-SHA QA/QC closeout are in progress. No founder media,
render, push or integration is authorized; parent owns integration/shipping.
Founder acceptance remains open. This entry supersedes earlier readiness claims.

**Intel verification continuation, 2026-12-01.** Current root is
`ses_dcfd454d5ffeg8s9e76Du2KVVy` on XingChi Sol High in the existing Intel
checkout. Candidate remains `bf625938442df35deb7fcbc279a0837458b959ff`.
All inherited workers were idle at pickup. Their terminal receipts are collected.
The qualified default full suite passes with **2182 passed, 104 skipped, zero
failures or errors**. The affected text-fill module separately passes 88 tests,
with zero skips. The earlier corrected default suite had 2181 passes and one
Torch/NumPy failure. QA independently reproduced that sole failure on exact base
`5033b51b47e2e775d00443d34ce1b55836f4c63f`. Candidate QA passed 11 canonical
regressions and three supplemental controls. Original QC reviewer
`ses_dd005a77bffe4gUsgcpnOzadoD` returned **PASS** and co-signed the exact
candidate in the qualified Intel environment. No candidate rework or worker
result remains outstanding. The user authorized checkout-local dependency
qualification and affected/full reruns, with no shared requirements changes.
The root installed NumPy 1.26.4 and OpenCV Headless 4.11.0.86 in this checkout's
real `.venv`. Torch 2.2.2 and ONNX Runtime 1.23.2 remain unchanged. `pip check`
passes. Fresh independent tester `ses_dcfce8feaffehi32yLNe7GbCt8` completed the
runtime smoke, affected module, and one default full-suite rerun. Both edition
variables were unset; all 321 source/configuration hashes and package metadata
stayed unchanged. No inherited execution was active at dispatch. The existing
Phase 5 evidence covers all eight Source/Cut viewports. The full suite also
passes Phase 5, all 11 regressions, and all six runtime-pin tests. The 104 skips
remain unexecuted; 92 await real media and 12 await other prerequisites.
Classic restarted on PID 59482; post-test home, health, and OpenAPI return 200,
and served JS/CSS match the signed candidate. Exact candidate source, tests,
and requirements still match Git. The next owner is the Intel senior PO for
sign-off on the candidate. The dispatcher has completed the authorized batch.
Rollover evidence is
`/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-intel-rollover-ses_dcfd454d5ffeg8s9e76Du2KVVy`.
The evidence entry point is `po-handoff.md` there. Final QC is recorded in
`qc/final-verdict.md` and `qc/terminal-reconciliation.json` in the original batch
directory. The client wait timed out, but the original QC session completed
successfully and its actual terminal message and report were recovered.
PO sign-off, founder real-media acceptance, M1 evidence, and shipping remain
open. The fresh senior-developer deslop sprint remains queued until PO sign-off.
No push, integration, new commit, or extra refactor occurred. This entry
supersedes verification states in the historical checkpoints below.
The shared checkpoint is
`/Users/ducpa/code/vibecut-classic/.git/pstack/resume/2126c147-ca0e-4979-a616-4748a689aea6`.
Its verified `intel-verification-evidence.tar.gz` preserves 176 evidence files
outside temporary storage. The candidate and index remain unchanged.

**Signed Intel candidate, 2026-12-01.** Dispatcher root
`ses_dd007ae11ffeWvlx2H2yRD9QIH` created
`bf625938442df35deb7fcbc279a0837458b959ff` on `codex/classic-intel`, based on
`5033b51b47e2e775d00443d34ce1b55836f4c63f`. Signed regression commit
`d9b9718` precedes the signed fix. The tracked signature verifier reports two
signed commits, zero exceptions, and zero failures. The candidate contains
only three product files and three new regression files. Inherited handoff
documents remain unstaged. Independent QA passed all 11 canonical regressions
and all three supplemental eligibility controls on the signed SHA, with zero
failures or skips in either group. QC found no candidate issue, verified all
78 committed runtime pins and both signatures, and is ready for the tester's
terminal evidence. Exact-SHA Phase 5 now passes all eight Source/Cut viewport
cases with unchanged source hashes. The corrected default-edition full suite
is still running at this checkpoint.

Independent QA evidence is
`qa/candidate-bf625938442df35deb7fcbc279a0837458b959ff/report.md` in the batch
directory. `qc/code-review.md` records the completed code review and its
pending final co-sign. The tester has already passed product compilation,
syntax checks for 36 static JavaScript files and the new MJS spec, signature
verification, and both candidate and working-tree diff checks. These results
are separate from the still-running full-suite run.

The tester preserved an initial forced-Classic full-suite run with 2113 passed,
69 failed, and 104 skipped. Its wrapper had imposed Classic on tests that cover
the default all-edition rights and Voice Room behavior. It is not the default
suite result. The tester is rerunning the complete suite with edition variables
unset, retaining the first run and its failure index. Torch/NumPy bridge failure
is recorded as the existing optional-runtime qualification gap. No package,
product, test, or Git change was made for either test recovery.

The dev lead's frozen submission passed 59 focused checks with zero skips,
all eight Phase 5 viewport markers, and eight supplemental manual controls.
The root reviewed the diff and confirmed that canonical QA tests still match
the base reproduction hashes. Source editing keeps the existing cut APIs and
saved-cut ownership; prepared review only fills an absent snapshot. Queue
handling uses the existing Check decoder. Manual-only rendering uses the
existing source-render helper and visible-layer eligibility; persistence
continues to retain hidden layers.

Classic now runs from the existing `.venv` on PID `56819`. Home, health, and
OpenAPI returned 200 after restart. Served controller and workspace CSS bytes
match the signed candidate. The first restart used shell Python without
Uvicorn and exited. The root verified no remaining listener, then launched
with the existing virtual environment. No dependency or source change was
needed. Runtime and signature evidence are `live-runtime-candidate.json` and
`signatures.log` in this batch's evidence directory. No push or founder media
was used. Next ownership is independent verification, then Intel senior PO
sign-off. The additional fresh senior-dev deslop sprint remains queued for
the user's dispatch only after that sign-off.

**Intel implementation dispatch, 2026-12-01.** Root
`ses_dd007ae11ffeWvlx2H2yRD9QIH` owns the founder-approved repair batch from
`5033b51b47e2e775d00443d34ce1b55836f4c63f` on `codex/classic-intel`.
The founder authorized immediate implementation and continuation in this
session. The dispatcher has reserved exact paths in
`.audit/intel-20261201-implementation.todo.md`.
Dev lead `ses_dd006443fffeVyGeV3ly8VCMde` owns the focus repair and exclusive
controller edits after independent reproduction. QA
`ses_dd00609f4ffeZ0sXR22UjY0nIR` owns executable reproduction of findings
02-04. Tester `ses_dd005d3b2ffe9c10DYH0dwO4RS` owns Phase 5 and candidate
execution. QC `ses_dd005a77bffe4gUsgcpnOzadoD` owns independent review.
All workers use the verified `xingchi-sol/gpt-6.1-sol#high` model.
The three inherited document edits are preserved. No push or founder media
is authorized. A fresh senior developer's additional deslop sprint remains
queued until senior PO sign-off.

The focus work unit has executable before/after evidence in
`/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-intel-implementation-ses_dd007ae11ffeWvlx2H2yRD9QIH/dev/report.md`.
The selected keyboard bar changed from `none/0px` to `solid/2px`; pointer
selection styling stayed identical. The dev lead added three CSS lines and
left controller and backend unchanged for independent reproduction. The
tester owns the Phase 5 continuation run. QC's independent criteria are in
the adjacent `qc/review-criteria.md`; its initial check matched all 78 runtime
manifest hashes and verified the base signature. Neither result is final
candidate sign-off.

QA completed executable reproduction of 02-04 against unchanged controller
and backend hashes at the base. The combined run returned eight predicted
failures, three passing preservation controls, and zero skips. Prepared
regions disappear on open and reload; source and cut text saves and a real
carry lookup drop the review record. Failed and cancelled asynchronous Check
responses with HTTP 200 receive empty review saves and become ready. Manual
layers trigger another scan with both idle and completed-empty Check state.
The controls prove edited geometry, explicit empty source snapshots, and
deleted carried rows already persist and must keep working. Evidence is in
the same directory under `qa/base-report.md`, `qa/base-complete.log`, and
`qa/base-complete.json`. The dispatcher authorized the exclusive controller
and backend owner to repair this reproduced set using existing APIs.

The independent Phase 5 continuation passed the original selected-bar check
and exposed a region-row focus outline of `solid/1px`, below the existing
2px assertion. That completed run returned zero passed, one failed, and zero
skips. The dev lead owns its correction in the same reserved CSS file.
Later Phase 5 checks remain unexecuted at this checkpoint.

**Intel lane · 2026-12-01.** `codex/classic-intel` in `~/code/vibecut-classic-intel`; fetched base and tested candidate `5033b51b47e2e775d00443d34ce1b55836f4c63f`. Intel i5, Python 3.11.18, FFmpeg 9.0.2. Home, health and OpenAPI returned 200 on loopback 8796; health reported native Vision and no Whisper. Compilation, JS syntax and diff checks passed. Full suite: 2162 passed, 113 skipped, including 92 waiting on media. Latest Playwright Chromium installer rejected macOS 13; independent browser result pending at handoff. No founder media, verdict, M1 result or engineering sign-off.

Outgoing dispatcher `ses_dd06d4720ffewGQ1mE9jVWeyDY`; dev trace `ses_dd06580c8ffe5qkqAWiuWIa0ez`; independent QA `ses_dd06580c9ffeYCKlSdqo0Ky9cr`. Evidence directory: `$TMPDIR/opencode/classic-intel-5033b51-dispatch`. The dated Intel entry supplements the historical M1 notes below. Next actions are in `todo.md`.

Latest pickup findings and ownership are in [Intel dispatcher closeout](#intel-dispatcher-closeout-on-2026-12-01).

Durable working memory for the Classic lane. Read this before changing Clean.

Last updated: 2026-11-27. Head `77f708c` is committed, signed and pushed to
`origin/classic`. The working tree is clean. `main` was **not** merged: the
shipped tip conflicts with `origin/main` in 58 files.

## Lane facts

| Item | Value |
|---|---|
| Branch | `classic` |
| Worktree | `/Users/happynghia/Public/Project/Code/drop_eval/vibecut-classic` |
| Port | `8796` |
| Data | `~/vibecut-lanes/classic` |
| Media | `~/vibecut-lanes/media/classic` |
| Recordings | `~/vibecut-lanes/recordings/classic` |
| Fill models | `~/.cache/vibecut/models/fill` |
| Python | `3.11.7` |
| ffmpeg | `9.0.2` |
| Encoder | `videotoolbox` on this Mac |

Do not use ports `8787` (founder), `8795` (Studio) or `8797` (Voice Room).
Never `pkill` by pattern. Kill the exact listener on `8796` and restart:

```bash
pid=$(lsof -t -iTCP:8796 -sTCP:LISTEN | head -n1)
[ -n "$pid" ] && kill "$pid"
scripts/serve-classic.sh
```

For a long agent session, run it detached so a tool timeout cannot kill it:

```bash
nohup scripts/serve-classic.sh > "$HOME/vibecut-lanes/classic/server.log" 2>&1 &
```

Log: `~/vibecut-lanes/classic/server.log`.

Restart Classic after each backend or frontend fix phase.

## Current verified state

- Full suite: **2171 passed, 104 skipped**.
- The summary block reports **92** tests waiting on absent `data/media` files.
  The remaining skips are other opt-ins.
- All four Classic browser specs pass:
  - `tests/test_classic_source_clean_browser.py`
  - `tests/test_classic_source_clean_gates.py`
  - `tests/test_classic_cut_clean_browser.py`
  - `tests/test_classic_phase5_browser.py`
- `/api/health` is healthy and `/openapi.json` returns `200`.
- Final browser check at 1280×800: page height 800, frame 248×440, timeline
  139 px, lanes 44 px, 26 region rows at 51 px, phases on **Review**, Render
  enabled, no console errors.
- Founder clean-video acceptance remains **PENDING**. No real-media verdict is
  recorded.

## Shipped files in `77f708c`

| File | Purpose |
|---|---|
| `static/classic/workspace.css` | New bounded Clean workspace: frame, region list, compact timeline, slim bars, popovers upward |
| `static/classic/app.js` | Canvas sizing, region selection, review queue, source review hydration, manager mount, AI popover placement |
| `static/classic/index.html` | Workspace stylesheet, multiple file input, folder input, review queue panel, compact zoom controls |
| `static/classic/style.css` | Compact timeline chrome, manager/list rules, batch panel styles |
| `routes_classic.py` | Source review `GET`/`POST`; review record is persistence only, never a render |
| `app.py` | `XhsCookieBody` moved above its route so OpenAPI resolves |
| `classic_runtime/manifest.json` | Re-pinned after the `app.py` change |
| `tests/test_classic_textfill.py` | Saved-fill tests stub `_free_disk`; this Mac has < 10 GB free |
| `tests/browser/*.spec.mjs` | Updated to the region manager and current AI-fill chip/options |
| `tests/test_classic_clean_merge.py` | Selection assertion now checks `data-selected` and `paintCleanSelection` |
| `tests/test_classic_source_clean_ui.py` | Header copy assertion updated to `Regions` / `N found` |

## Architecture map

### Front end

- `static/classic/index.html` — Classic page and Clean markup.
- `static/classic/style.css` — base Classic UI.
- `static/classic/workspace.css` — Clean workspace overrides. It is linked after
  `style.css`, so later rules win at equal specificity; keep selector
  specificity in mind.
- `static/classic/app.js` — main controller.
  - `sizeCleanCanvas()` sizes the canvas from `.clean-stage-body`, not the pane.
  - `paintCleanTimeline()` mounts `#clean-found`, `#clean-layers` and
    `#clean-detail` into `#clean-manager` while Clean is active.
  - `paintCleanSelection()` updates `data-selected` without rebuilding rows.
  - `selectCleanBar()` seeks and selects; it must not re-render the list, or a
    double-click never reaches `dblclick`.
  - `scanCleanBatch()` runs the review queue.
  - `prepareSourceClean()` hydrates prepared source layers from
    `job.classic_text.source.clean`.
- `static/classic/clean-timeline.js` — pure timeline math, bars and ranges.
- `static/classic/clean-options.js` — AI-fill choice persistence.
- `static/classic/clean-merge.js` — carried-layer identity.

### Backend

- `routes_classic.py`
  - `POST /api/classic/jobs/{id}/clean/source/review` — validate source layers
    and store `job.classic_text.source = {clean, review_ready, updated}`.
    Returns `rendered: false`.
  - `GET /api/classic/jobs/{id}/clean/source/review` — read the stored review.
  - `POST /api/classic/jobs/{id}/clean/source/render` — the only render path.
  - Clean layers route, plan, frame, fill preview and fill estimate.
- `app.py`
  - `POST /api/jobs/upload` and `/api/jobs/path` with `mode=clean` create a
    `source_ready` job with no analysis.
  - `public_job()` includes `classic_text`; that is how Source Clean reloads a
    prepared review without an extra request.
- `routes_check.py` — one Check pass per job; source Check samples the whole
  source when scenes are empty.
- `clean_source.py` — whole-source clean render.
- `textfill/` — LaMa per-frame fill, GPU through PyTorch MPS, CPU through ONNX
  Runtime; Telea/Navier-Stokes through OpenCV.
- `classic_runtime/` — pinned copy of shared runtime files. Run
  `scripts/pin-classic-runtime.py --source '<why>' <files>` after changing a
  pinned shared file.

## Decisions that must stay true

1. **Review first is the default.** A scan alone never saves a layer or starts
   a render.
2. **The review queue never renders.** It uploads, scans, applies AI-fill
   candidates and stores a review record. Rendering needs an explicit human
   action.
3. **The source review is additive.** Stored under `job.classic_text.source`; it
   does not touch cut layers or the source file.
4. **Clean is one workspace**: frame + region list beside it + compact timeline.
   Do not reintroduce a separate right settings rail.
5. **11 px type floor.** No visible label, time or ruler tick below 11 px.
6. **No page scroll at 1280×800 or 1440×900** for the normal populated Clean
   workspace. Internal lists may scroll.
7. **AI fill engines**: LaMa CPU (ONNX) and LaMa GPU (PyTorch MPS), plus MI-GAN,
   Telea and Navier-Stokes when installed. Apple Intelligence is not a fill
   engine.
8. **No rights gate in Classic.** Plain responsibility notice only.
9. **Never generate media** for tests or acceptance. Real founder media only.
10. **Phases are state, not a new render path.** The Scan/Review/Clean/Render
    strip reports progress; Render calls the same reviewed primary action. Do
    not add a second render implementation.
11. **One selection across three surfaces.** A preview box, its region row and
    its timeline bar point at the same layer. Selecting one must select and
    reveal the other two, and keep the time inputs reachable.
12. **Auto-scanned boxes are directly editable.** A plain click selects the
    scan box and shows its handles and two actions. The first drag or resize
    materializes the Clean layer; do not create a layer on selection alone.
13. **The selected box owns two actions only**: Unselect and the AI/Blur method
    toggle. Do not add a third floating action without a product decision.

## Traps already paid for

- **Disk-space test assumption.** Saved fills stop below 10 GB free. This Mac
  has ~6–7 GB free, so saved-fill tests must stub `textfill._free_disk` to a
  value above `SAVED_MIN_FREE`. Do not weaken the production threshold.
- **Canvas sizing loop.** Sizing the canvas from `stage.clientHeight` while the
  canvas itself defines the stage height produced a tiny frame. Measure
  `.clean-stage-body` and set explicit width/height.
- **Selection rebuilt the list.** Calling `paintCleanStage()` from a row click
  replaced the DOM between the first and second click, so `dblclick` and the
  detail strip never fired. Use `paintCleanStage({ rows: false })` plus
  `paintCleanSelection()`.
- **Popover clipped by the timeline.** The AI-fill options opened downward from
  the last row and were clipped/unclickable. In Clean they open upward and the
  timeline panel overflows visibly.
- **Outside rows.** `cleanTimelineRows()` filters outside-cut rows, so a row
  click must check `cleanRowCutStart(row) === null` and call `focusCleanRow()`
  first to say **Not in this cut**.
- **Row seek convention.** Clicks and Enter seek to `start − 0.5 s`, clamped at
  0. Timeline bars seek to the bar start exactly.
- **Box action pointerdown.** The floating Unselect / method buttons sit above
  the canvas. The canvas pointerdown handler must return early for
  `[data-clean-box-action]` and `[data-scan-box-action]`; otherwise it
  deselects the box before `click` reaches the button.
- **Auto-scan drag threshold.** A selected scan box uses `pendingScan` until
  the pointer moves past 0.006 of the frame, then `ensureScanLayer()` creates
  the layer. Creating on pointerdown would make a plain click apply a box.
- **Scan box overlap.** Added rows are excluded from `cleanScanPartsAt()`, so
  the saved layer box is the only outline after materialization.
- **Phase strip width.** At narrow widths only the active phase and Render stay
  visible, and the build string is hidden. The top bar must not wrap.
- **Compileall and the venv.** `python -m compileall -q .` walks `.venv`, where
  PyTorch ships a Python 3.12-only file under a 3.11 install. Validate product
  code with `python -m compileall -q -x '/\.venv/' .`.
- **Playwright was installed late.** Browser specs were skipped until browsers
  and the Node module existed. The module is in the `~/.npm/_npx` cache and
  browsers are in `~/Library/Caches/ms-playwright`.
- **Stale browser specs.** Two specs still asserted the old settings rail and
  old AI-fill select ids. They now assert the region manager and the chip/menu
  UI. Keep specs aligned with the product, not with removed UI.
- **OpenAPI 500.** A Pydantic forward reference to `XhsCookieBody` was declared
  after its route. Moving the class above the route fixed `/openapi.json`.
  Re-pin `classic_runtime` after any `app.py` edit.

## Commands

```bash
# environment
python3.11 -m venv .venv
. .venv/bin/activate
python -m pip install -U pip
python -m pip install -r requirements.txt -r requirements-dev.txt
python -m pip install -r requirements-optional.txt   # AI fill / OpenCV / torch

# run
scripts/serve-classic.sh

# checks
pytest -q
python -m compileall -q -x '/\.venv/' .
find static -name '*.js' -print0 | xargs -0 -n1 node --check
git diff --check
pytest -q tests/test_classic_source_clean_browser.py \
  tests/test_classic_source_clean_gates.py \
  tests/test_classic_cut_clean_browser.py \
  tests/test_classic_phase5_browser.py

# runtime pin after editing a pinned shared file
python scripts/pin-classic-runtime.py --source '<why>' <files>
```

## Do not

- Do not stop or kill another lane's server.
- Do not touch Studio, DuckSuite or DuckClean worktrees.
- Do not merge Classic into Studio or `main`.
- Do not push unless asked; use `scripts/ship-lane.sh`, never `scripts/ship.sh`.
- Do not open founder media unless the request names it.
- Do not run the full suite while a founder render is running.
- Do not record acceptance. Only the founder does.

## Intel dispatcher closeout on 2026-12-01

Root `ses_dd05be081ffe4lL05HG44M1Mr1` owns this update and the matching
`todo.md` closeout. The root has no parent or fork in OpenCode's session record.
Its model is `xingchi-sol/gpt-6.1-sol#high`. The verified checkout is
`/Users/ducpa/code/vibecut-classic-intel`, branch `codex/classic-intel`, with
base and candidate `5033b51b47e2e775d00443d34ce1b55836f4c63f`. The locally
recorded `origin/classic` points to the same SHA. No fetch was performed.
A fresh root does not establish a reset of the provider conversation budget.

Poteto's installed Session pickup playbook and OpenCode mapping were read.
The shared checkpoint reader returned exit 2 with `kind: missing`. Recovery
used the lane handoff, original worker briefs, logs, and related OpenCode
session records. No prior test was rerun.

At entry, `memory.md`, `todo.md`, and `workflows/classic-two-machine.md` already
had uncommitted handoff changes. This root reserves only the two lane documents.
Both workers' original briefs prohibit documentation edits. The inherited
workflow change is preserved.

### Reconciled Intel evidence

The inherited artifact directory is
`$TMPDIR/opencode/classic-intel-5033b51-dispatch`.

- `full-suite.log` records 2162 passed and 113 skipped. Its media summary
  identifies 92 skips. The other 21 skip reasons are not enumerated in that log.
  Their causes remain unresolved. Do not combine these counts with a later run.
- `qa/browser-probe.log` records a working Node Playwright 1.49.1 browser,
  Chromium 131.0.6778.33, on Intel macOS. QA's browser installation and probe
  metadata both record exit 0. The earlier latest-browser installer blocker
  was bypassed for this focused run without changing repository requirements.
- `qa/focused-pytest.json`, `qa/focused-pytest.log`, and
  `qa/focused-junit.xml` agree on 10 tests, 9 passed, 1 failed, and no skips.
  The command used `.venv/bin/python -m pytest -q -rs` with the four Classic
  browser modules and `tests/test_classic_runtime_pin.py`. Three browser tests
  and all six runtime-pin tests passed. Phase 5 failed. The command exited 1.
  HEAD remained at the candidate SHA. The metadata records concurrent changes
  to the same three documentation files, with no product diff.
- The exact failure is `source 1440×900: DIV clean-bar is-selected has no
  focus ring (none/0)`. It occurs in
  `tests/browser/classic_phase5.spec.mjs:344` through
  `tests/test_classic_phase5_browser.py:23`. This is open finding
  `INTEL-20261201-01`. `static/classic/workspace.css:140` sets the selected
  bar's `outline` to zero. QA's final report traces the override of the
  keyboard focus outline and distinguishes it from the selection shadow.
- This root checked the existing listener on port 8796 and made read-only GET
  requests to `/`, `/api/health`, and `/openapi.json`. All returned 200.
  No listener was launched, stopped, or restarted. No pytest, browser-test,
  or FFmpeg process appeared in the process check. No test was launched here.

### Static findings and coverage gaps

Dev lead `ses_dd06580c8ffe5qkqAWiuWIa0ez` completed with verdict `ISSUES`.
Its terminal report is message `msg_22fa666ea001SKSp9xy8r1Z493`.
The following findings came from static control flow. This root checked their
referenced implementation. Runtime reproductions remain outstanding.

- `INTEL-20261201-02`. `prepareSourceClean()` loads `classic_text.source.clean`
  at `static/classic/app.js:5064`, then calls `refreshClassicText(true)` at
  line 5100. That refresh applies the hash-keyed text result at line 8929.
  `applyClassicTextCut()` replaces missing clean data with an empty list at
  line 8879. `routes_classic.py:1455` replaces `classic_text` with only
  `version` and `cuts` on a normal text save. Expected behavior is to preserve
  prepared layers on open and reload, and retain the source review record.
- `INTEL-20261201-03`. `routes_check.py:251` returns failed or cancelled Check
  state with HTTP 200. `scanCleanBatch()` tests only the HTTP status at
  `static/classic/app.js:1683`, then saves review data and marks the item ready
  at lines 1688 and 1689. Expected behavior is the correct failed or cancelled
  per-file state and continued processing of subsequent files.
- `INTEL-20261201-04`. `sourceReviewRows()` excludes manual rows at
  `static/classic/app.js:3763`. The primary source action forces another scan
  when that list is empty at line 4872. Expected behavior is to render
  explicitly reviewed manual layers through the existing primary action.

The dev lead and QA's final report both identify missing queue coverage in
the named browser modules. Their passing tests do not exercise the source
review persistence lifecycle. QA also reports that Phase 5 reads page height
without asserting the no-page-scroll contract. Checks after its first failure
remain incomplete. Neither the focused run nor the static trace establishes
real-folder queue behavior, preview/export parity, output quality, full-duration
audio, Intel offline fill, or M1/MPS compatibility.

### Ownership and resume point

Independent QA `ses_dd06580c9ffeYCKlSdqo0Ky9cr` completed with verdict
`ISSUES`. Its terminal message is `msg_22faada9d001diEI7P81q1bjpg`.
The complete assigned artifact is `qa/report.md`, with exact commands in
`qa/commands.md`. QA independently confirmed both persistence failures in
`INTEL-20261201-02` and the terminal-state handling in `INTEL-20261201-03`
through static inspection. The manual-only finding remains a dev-lead static
finding. Neither worker separately executed those reproduction procedures.
Both workers are idle with terminal reports collected. No inherited worker
report remains outstanding. No new worker or test was launched in this pickup.
Their original coordinator is `ses_dd06d4720ffewGQ1mE9jVWeyDY`.

The next owner is the Intel senior PO for triage of the four tracked findings.
The next Intel dispatcher returns the combined findings to that PO for a
scoped assignment. Product fixes require a subsequent assignment. Capture all
skip reasons with `-rs` in
the next authorized full run after checking active tests and founder renders.
The founder supplies the named clip and queue folder and retains acceptance.
M1 evidence awaits a request on the exact candidate. Engineering sign-off,
founder acceptance, and shipping remain open. Online-provider implementation
remains after founder acceptance.

This root's evidence is under
`/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-intel-5033b51-pickup-ses_dd05be081ffe4lL05HG44M1Mr1`.
It contains the pickup checklist, decision trail, worker-state snapshot,
both terminal reports, and pre-edit documentation snapshot. These are local
temporary artifacts. Preserve them before temporary-directory cleanup.
No product files, tests, packages, media, commits, or remote refs were changed
by this root.

Intel optional-runtime follow-up: OpenCV 4.14.0 and ONNX Runtime 1.23.2 import. Torch 2.2.2 imports but reports failure to initialize its NumPy bridge with NumPy 2.4.6. The earlier suite predates this environment; no fill output was tested here.

The baseline swarm completed its read-only assignment. It had a dev lead and
independent QA, with testing under QA; no implementation worker or separate
QC reviewer was assigned. The proposed continuation rule is awaiting founder
confirmation. No recurring job was started.

Intel rollover: signed candidate bf625938442df35deb7fcbc279a0837458b959ff follows regression commit d9b9718. Base QA reproduced the three static findings. The implementation dispatcher reached 100 turns during exact-candidate verification; incoming root owns collecting independent QA, tester and QC receipts and returning the candidate to the senior PO. Post-sign-off deslop remains pending.

Intel senior PO engineering sign-off: bf625938442df35deb7fcbc279a0837458b959ff, findings 01–04. Independent QC PASS; 2182 passed, 104 skipped. Post-sign-off senior-dev deslop completed with no changes. HEAD remains bf62593; the exact-SHA QA/QC verdict stands. Next: founder supplies a named clip and queue folder for real-media acceptance. Founder acceptance and publication remain open.
