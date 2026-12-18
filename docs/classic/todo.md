# Classic TODO

**Current Intel empty-cut readiness, 2026-12-02.** The earlier full-suite
timeout at `classic_cut_empty.spec.mjs:251` remains unexplained. Its retained
artifacts contain no browser state. An exact uninstrumented rerun and an
instrumented browser run passed. The browser trace confirms Edit mode, a visible
scan button, a delivered click, a ready empty Check response and the expected
status text. No product change or assertion weakening was justified.

With the original browser spec restored, expanded affected validation passes
64 tests with zero skips. Default-full passes 2206 tests with zero failures or
errors and 104 skips. Ninety-two skips await real media; twelve await optional
fixtures or packages. All 313 source/configuration hashes stayed unchanged, and
all four environment overrides were unset. Exact results, skips and source/test
identity are in the validation artifacts under
`/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-readiness-empty-cut`.
Fresh exact-SHA QA and QC passed on `4ae7d978eae24571d1c79a923ae4f871fe0fb918`.
QA passed 36 browser cases with zero failures or skips. QC found no code blocker
and verified the signed range, runtime pins and live app. The earlier empty-cut
timeout remains unexplained, so readiness stays open for the PO's decision.
Parent owns PO signoff, then the separate fresh senior-dev deslop. No push or
founder media was used. Founder acceptance stays open. This entry supersedes the
keyboard continuation status below.

**Readiness test rework, 2026-12-02.** Root
`ses_dcbc4ae6effezrFXhUL17SqWBG` owns the bounded correction after signed
`6533582` failed validation. The four changed test files preserve behavior
assertions and wait for the actual completed cut lookup. Corrected focused
verification passes 19 tests with zero skips; controller code is unchanged.
Signed test candidate `ab58b76fe18b657cf87291455c28999ccfe8ffdb` passes the
expanded affected suite with 63 passes and zero skips. The corrected default
full suite has 2206 passes, zero failures/errors and 104 skips. Of those,
92 await real media. All 313 recorded source/configuration hashes stayed
unchanged. The final docs-only tip has the same tested source and tests.
Use `.audit/intel-readiness-parent-handoff.md` for the final signed candidate,
corrected affected/default full results and independent exact-SHA QA/QC.
Inherited failed runs remain evidence and are not final readiness results.
Next owner is the parent for PO signoff, then the additional fresh senior-dev
deslop sprint and authorized integration/push. Reverify any changed candidate.
This root does not push or record acceptance. Founder acceptance stays open.

**Readiness closeout, 2026-12-02.** Root
`ses_dce3df18dffeCf5XLBoCbrV5Dw` continues `0347830` with signed code
candidate `3aa4c382920ec901097df34f5f5e4fd4034d76d7`. Clean again,
cut navigation and positive recovery controls are the entire remaining scope.
The controller probe passes 32 cases. Final exact-SHA QA/QC and affected/full
results are recorded through `.audit/intel-readiness-parent-handoff.md`.
Next owner is the parent for PO signoff, the additional fresh senior-dev
deslop sprint, integration and authorized push to `classic`. Reverify any
changed candidate. This dispatcher does not push. Founder acceptance stays open.

**Reviewer entry point for the Intel Clean batch.** Read `d9b9718` first for
the failing queue/reload and manual-render cases, then `bf62593` for the
repair. In `routes_classic.py`, saving a cut must preserve the sibling source
review. In `static/classic/app.js`, a saved cut (even an intentionally empty
one) takes precedence over prepared layers, and a terminal Check failure must
never become ready. `static/classic/workspace.css` restores keyboard focus.
There is no data migration. Next is the founder's named-media pass; only an
accepted result opens the provider-qualification cycle.

**Current Intel verification root, 2026-12-01.**
`ses_dcfd454d5ffeg8s9e76Du2KVVy` owns completion of the existing batch on
signed candidate `bf625938442df35deb7fcbc279a0837458b959ff`. Prior workers are
idle and their receipts are collected. Candidate QA passed 11 canonical and
three supplemental cases. The qualified default suite is green with **2182
passed, zero failures/errors, and 104 skips**. The affected text-fill module
separately passes 88 tests, with zero skips. QA reproduced the former sole
Torch/NumPy failure on the exact base before the user-authorized local dependency
qualification. Shared requirements remain unchanged. All 104 skips remain
unexecuted, including 92 awaiting real media. This checkpoint supersedes pending
verification states in the historical entries below.

- [x] Qualify the local Torch/NumPy/OpenCV combination and collect tester reruns.
  Local `.venv` uses NumPy 1.26.4, OpenCV Headless 4.11.0.86, Torch 2.2.2, and
  ONNX Runtime 1.23.2. pip check, imports, bridges, and OpenCV array checks pass.
- [x] Collect QC's final exact-SHA verdict and verify the restarted Classic server.
  Original QC returned PASS with no candidate rework. PID 59482 serves the signed
  assets; home, health, and OpenAPI return 200. No worker result remains pending.
- [x] Return the evidence to the Intel senior PO for sign-off. The entry point is
  `po-handoff.md` in
  `/private/var/folders/y4/y1fd76qj20d9vyv85v_z06cr0000gn/T/opencode/classic-intel-rollover-ses_dcfd454d5ffeg8s9e76Du2KVVy`.
- [ ] Intel senior PO signs off exact candidate
  `bf625938442df35deb7fcbc279a0837458b959ff` in the recorded Intel environment.
  The PO owns any request for M1 evidence. Founder acceptance and shipping remain open.
- [ ] User dispatches the queued fresh senior-developer deslop sprint after PO
  sign-off. No extra refactor is authorized before that sign-off.

**Active Intel repair batch, 2026-12-01.** Dispatcher
`ses_dd007ae11ffeWvlx2H2yRD9QIH` owns immediate repair of finding 01 and
independent executable reproduction of 02-04, followed by fixes, candidate
retest, and QC. Founder approval in this session supersedes the prior
triage-only resume point below. The next handoff is the exact signed candidate
and evidence to the Intel senior PO. The fresh senior developer deslop sprint
stays queued until PO sign-off. Founder real-media acceptance and shipping
remain separate.

Current repair checkpoint for this root:

- [x] Independently reproduce 02-04 with executable checks. Base controller
  and backend produce eight expected failures and three passing controls.
- [x] Repair both selected-bar and region-row focus overrides. The dev lead's
  final Phase 5 run completes all eight Source/Cut viewport markers.
- [x] Dev lead completes both focus corrections and reproduced persistence,
  queue terminal-state, and manual-only primary-action fixes.
- [x] Commit regression tests and fixes with the configured signing key.
  Candidate is `bf625938442df35deb7fcbc279a0837458b959ff`; both commits verify.
- [x] Independent QA retests the exact signed candidate. Canonical regressions
  pass 11/11 and supplemental controls pass 3/3, each with zero skips.
- [ ] Independently retest and QC the exact signed candidate for senior PO.
- [ ] Senior PO signs off the candidate. Owner is the user, after evidence handoff.
- [ ] User dispatches a fresh senior developer for the additional deslop sprint
  only after that sign-off. This sprint has not started.

**Intel handoff · 2026-12-01 · `5033b51`.** Incoming dispatcher: collect the existing dev-lead trace and independent QA results (session IDs in `memory.md`); reconcile browser coverage and remaining skips. Founder: supply absolute paths for one clip and one queue folder. Then Intel checks review-first scan, queue failure isolation/reload and reviewed render through download. M1 engine checks await a request on the exact candidate. Online-first implementation remains after founder acceptance.

Latest pickup findings and ownership are in [Intel dispatcher closeout](#intel-dispatcher-closeout-on-2026-12-01).

Ordered follow-up work for the Classic lane. Do not start P1 while a P0 gate is
open unless the work is a direct blocker or a defect found by the founder pass.

Last updated: 2026-11-27. Shipped as `77f708c` on `classic`. Full suite:
**2171 passed, 104 skipped**. `main` was not merged: 58 conflicts.

## P0 — release gate

### P0.1 Founder clean-video acceptance on real media

**Owner:** founder. **Blocker:** named real footage and a real LaMa pack.

- Serve Classic on `8796`.
- Walk `docs/classic/testing/clean-video-acceptance.md` in full.
- Record every row in its Result table. Do not accept from a synthetic run.
- Fix only defects the real run exposes.
- Record P0/P1 findings in `docs/classic/memory.md` and the acceptance file.

**Done when:** the founder signs the acceptance table, or the exact failing
steps are recorded with evidence and a fix plan.

### P0.2 Real LaMa GPU render and timing

**Owner:** developer + founder verdict. **Blocker:** none on this Mac
(`big-lama.pt`, PyTorch and ONNX Runtime are installed).

- Render one real clip on GPU and the same clip on CPU.
- Confirm the picture matches within normal encoder tolerance.
- Record wall time, source duration, resolution and engine in
  `docs/classic/design/ai-fill-clean-learnings.md` or `memory.md`.
- Verify the saved-fill threshold does not silently disable GPU caching:
  this Mac currently has less than 10 GB free, so saved fills are off by design.

**Done when:** a real GPU render finishes and the timing/picture evidence is
recorded. A ready status is not evidence.

### P0.3 Review queue end to end on a real folder

**Owner:** developer + founder.

- Drop several real videos, then repeat with **Add folder**.
- Confirm sequential upload, Check, source-review save, **Review** buttons and
  that **no render request** is sent.
- Reopen Classic and confirm completed job IDs and review rows survive.
- Confirm one bad file does not stop the rest.
- Record defects in the acceptance notes.

**Done when:** every prepared file opens with its detected layers and the raw
network log shows no `/clean/source/render` or `/render` call from the queue.

### P0.4 Commit and ship the current revision

**Owner:** developer, only after P0.1–P0.3 findings are resolved.

- Re-run the full checks.
- Re-pin the shared runtime if any pinned file changed.
- Commit with the founder's signing key. Never disable signing.
- Push only when asked, with `scripts/ship-lane.sh`. Never `scripts/ship.sh`.
- Do not merge into Studio or `main`.

**Done when:** the lane tip is signed, pushed, and the founder pass is recorded
against that tip.

## P1 — review queue robustness

### P1.1 Queue controls

Add per-row **Retry**, **Remove** and **Clear completed**; add **Pause after
current file** and **Cancel current**.

**Done when:** a failed file can be retried without re-adding the folder, and
cancelling leaves no `.part` file or phantom ready row.

### P1.2 Queue persistence clarity

File handles do not survive reload. Keep completed jobs, but show a plain note:
“Unprocessed files must be added again after a reload.”

**Done when:** reload never shows a queued file that cannot run, and every
visible row has a truthful state.

### P1.3 Queue progress and duplicate protection

- Show current file, index, per-file rows found and elapsed time.
- Detect the same file name + size already completed in the queue and skip it
  with a plain note.
- Add a maximum item count with a clear message.

**Done when:** two identical drops do not create two jobs, and progress is
visible without opening the console.

### P1.4 Review record surface

Show the prepared review count and engine on the queue row and in the Source
Clean header. Opening **Review** must load exactly the saved layers once.

**Done when:** reloading a prepared job shows the same number of rows and boxes
as the moment it was saved.

## P1 — Clean workspace usability

### P1.5 Brush and manual region management

- Verify manual boxes and brush masks appear in the region list after save and
  reload.
- Delete removes the saved box or mask and Undo restores it.
- Show one clear label: **Manual box** or **Manual brush**.
- Add a delete confirmation only if Undo is unavailable; otherwise keep the
  current Undo path.

**Done when:** a brush mask can be found, selected, deleted and restored without
guessing which row it belongs to.

### P1.6 Lane discoverability

The timeline currently shows about two lanes in a 44 px area and scrolls for
more. Add a visible lane count or “scroll for more” cue only if the founder
misses rows during acceptance.

**Done when:** a multi-lane clip has no hidden rows without a visible cue.

### P1.7 Zoom and drag at high zoom

- Test 1×, 2×, 4×, 8×, 16×, 32× and Fit.
- Drag, trim and seek near both edges.
- Confirm the playhead stays anchored while zooming.

**Done when:** no drag escapes the timeline and no bar becomes unreachable.

### P1.8 Responsive and input matrix

- Re-run 1440×900, 1280×800, 1050×800, 900×800 and 734×751.
- Exercise pointer drag, touch drag and page scroll across the timeline.
- Confirm no page scroll in the normal populated case.

**Done when:** the Phase 5 browser spec and a manual pass agree.

## P1 — language and platform

### P1.9 Replace the whole-body language walk

Use `data-i18n` keys only. Do not translate user content, file names,
transcripts, OCR text or provider errors.

**Done when:** switching EN/VI leaves user content untouched and no English
sentence is machine-translated.

### P1.10 Keep glossary terms in English

Apply `docs/shared/vi-glossary.md`: product names, providers, models, units and
short editor terms stay unchanged.

**Done when:** a glossary test covers the kept terms.

### P1.11 Preserve unsaved edits across a language switch

Persist or restore Clean state instead of only warning before reload.

**Done when:** a test changes a box, switches language and gets the same box
back.

### P1.12 DOM-level language tests

Add browser coverage for English, Vietnamese and user content in Source Clean
and Cut Clean.

**Done when:** the spec runs in the normal browser suite, not only as a source
string check.

### P1.13 OS capability profiles

Add tests for Apple Silicon, Intel macOS, Windows and Linux profile logic:
health keys, Setup rows and capability labels.

**Done when:** each profile produces the correct **On-device AI / Cloud AI /
Mixed AI** label and no “local only” promise.

## P1 — engineering guards

### P1.14 OpenAPI regression test

`/openapi.json` failed when `XhsCookieBody` was declared after its route. Add a
test that builds `app.app.openapi()` and fails on any unresolved forward
reference.

**Done when:** the suite catches this class of error before runtime.

### P1.15 Compile check that ignores the venv

Use `python -m compileall -q -x '/\.venv/' .` in docs and CI. PyTorch ships a
Python 3.12-only file that makes a plain `compileall .` fail under 3.11.

**Done when:** the documented check passes on a clean developer machine.

### P1.16 Playwright availability

Document `npx playwright install chromium` and keep the browser specs runnable.
A skipped browser suite is not a pass.

**Done when:** a fresh machine can run all four Classic browser specs with the
commands in `AGENTS.md`.

## P2 — performance and scale

### P2.1 Long-source timeline

Test a 90-minute source with hundreds of bars at 1× and 8×. Keep pan, zoom,
seek and row selection responsive.

**Done when:** interaction stays usable and memory does not grow per paint.

### P2.2 Batch scale and storage

Define a queue cap and a disk preflight per file. Show free space before the
queue starts. Avoid holding decoded frames or model sessions between files.

**Done when:** a 10-file queue completes without leaking fill sessions and a
full disk fails one row, not the app.

### P2.3 Render queue separation

The review queue must never render. If a future “render approved” action is
added, it must use the normal render queue and an explicit confirmation.

**Done when:** a test asserts the review queue sends no render request.

## P2 — release mechanics

### P2.4 Merge target decision

Classic ships from its own branch. Decide explicitly whether this revision stays
lane-only or is merged to `main` by the release engineer.

### P2.5 Signed tag

After the founder pass, run `scripts/release.sh --founder-passed` from the
Classic worktree. Verify the range and tag through
`scripts/verify-signatures.sh`.

### P2.6 Documentation sync after acceptance

Update `PRODUCT.md`, `docs/classic/plan.md`, `docs/classic/memory.md` and the
acceptance table with the final tip, test count and founder verdict.

## Definition of done for any item

- Behaviour verified on the real UI or real media where the item requires it.
- Focused tests added or updated; no test weakened to match a number.
- Full suite green, JavaScript syntax green, diff check green.
- Server restarted and health checked after backend changes.
- Current tip, commands and evidence recorded in `memory.md`.

## Intel dispatcher closeout on 2026-12-01

Root `ses_dd05be081ffe4lL05HG44M1Mr1` owns this documentation update. Verified
`codex/classic-intel` at `5033b51b47e2e775d00443d34ce1b55836f4c63f` in
`/Users/ducpa/code/vibecut-classic-intel`. The session is a root with no fork,
on `xingchi-sol/gpt-6.1-sol#high`. A fresh root does not establish a reset of
the provider conversation budget.

Existing evidence is reconciled as follows.

- [x] Collect dev-lead terminal report from `ses_dd06580c8ffe5qkqAWiuWIa0ez`.
  Its verdict is `ISSUES`, based on static inspection. The worker is idle.
- [x] Read the original full-suite log and focused QA log, metadata, and JUnit.
  The full suite recorded 2162 passed and 113 skipped. Later focused QA recorded
  9 passed, 1 failed, and no skips. These are separate runs.
- [x] Collect the terminal QA report from `ses_dd06580c9ffeYCKlSdqo0Ky9cr`.
  Its verdict is `ISSUES`. Both inherited workers are idle with terminal
  reports collected. No replacement worker or duplicate test was launched.

The next owner is the Intel senior PO. Triage these open engineering findings
from the existing workers before authorizing fixes. Evidence and source
locations are in [the memory closeout](memory.md#intel-dispatcher-closeout-on-2026-12-01).

- [ ] `INTEL-20261201-01`. Phase 5 browser failure at Source Clean 1440×900.
  The selected timeline bar has no focus outline. QA traced the failure to
  selected-bar CSS overriding the keyboard focus outline.
- [ ] `INTEL-20261201-02`. Static persistence finding. Opening a prepared queue
  job replaces prepared layers, and a subsequent text save drops the source
  review record. Independently reproduce the lifecycle before fixing it.
- [ ] `INTEL-20261201-03`. Static queue finding. A failed or cancelled
  asynchronous Check can be marked ready for review because its HTTP response
  is 200. Independently verify terminal-state isolation before fixing it.
- [ ] `INTEL-20261201-04`. Static primary-action finding. A reviewed source with
  only manual layers returns to scanning instead of rendering. Independently
  reproduce the manual-only path before fixing it.

The next Intel dispatcher returns the collected findings to the Intel senior
PO for a scoped assignment. Review-queue behavior has no
coverage in the named browser modules. Phase 5 stops at the focus failure, so
its remaining checks are incomplete. The full-suite log identifies 92 media
skips but does not enumerate the other 21 skip reasons. Capture those reasons
with `-rs` in the next authorized full run, after checking active tests and
founder renders.

The founder still owns acceptance and the selection of one real clip and one
queue folder. No media is authorized by this pickup. M1 processing evidence
requires a request on the exact candidate. Engineering sign-off, founder
acceptance, online-provider implementation, and shipping remain open.

Intel environment: qualify a compatible Torch/NumPy/OpenCV combination before relying on Torch-backed processing. Keep this separate from the pending real-media and keyboard-focus checks.

Founder approved automatic continuation and this batch. Dispatcher owns focus
repair and independent reproduction of the three static findings. After PO
sign-off, a fresh senior developer owns the additional `deslop` sprint.

Intel rollover: signed candidate bf625938442df35deb7fcbc279a0837458b959ff follows regression commit d9b9718. Base QA reproduced the three static findings. The implementation dispatcher reached 100 turns during exact-candidate verification; incoming root owns collecting independent QA, tester and QC receipts and returning the candidate to the senior PO. Post-sign-off deslop remains pending.

Intel senior PO engineering sign-off: bf625938442df35deb7fcbc279a0837458b959ff, findings 01–04. Independent QC PASS; 2182 passed, 104 skipped. Post-sign-off senior-dev deslop completed with no changes. HEAD remains bf62593; the exact-SHA QA/QC verdict stands. Next: founder supplies a named clip and queue folder for real-media acceptance. Founder acceptance and publication remain open.
