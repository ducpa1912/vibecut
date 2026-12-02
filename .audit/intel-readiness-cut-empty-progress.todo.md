# Intel empty-cut readiness continuation

## Goal and done predicate

- Goal: prove the empty-cut browser timeout's first cause, correct only a demonstrated defect, preserve all strict keyboard/source-save assertions, pass expanded affected and default-full validation, sign and freeze the exact final SHA, then collect independent exact-SHA QA/QC for the parent.
- Done only if the reported timeout has a reproduced, instrumented cause or a clearly verified invalid observation; any correction passes the original surface; expanded affected and default-full test runs pass with all four required overrides unset; recorded source/config hashes match; scoped changes are signed; exact-final-SHA QA and QC return terminal PASS with raw evidence inspected; and Classic runtime/signatures are checked. If the historical timeout remains unexplained, report INCONCLUSIVE and do not call readiness closed.
- Parent still owns PO signoff, later fresh senior-dev deslop, M1 evidence request, integration and any authorized push. Founder acceptance stays open.

## Phase A — frame

- [x] Read the poteto-mode Principles section and the current project/readiness notes before acting.
- [x] State scope, gate, existing blockers and done predicate before the long run.
- [x] Preserve all prior `.audit`/`.archify` work and failed evidence.

## Phase B — design

- [x] Trace one browser interaction as event/state/request/response/controller/DOM observations; retain timestamped JSON and screenshots.
- [x] Build a one-off instrumented harness outside tracked source before changing behavior; compare the actual element, rendered status, request, response and controller state at the timed-out predicate.
- [x] Choose the smallest evidence-backed response. No product or assertion change is justified by the current evidence; the historical trigger remains unresolved.
- [x] Expand the existing affected recorder by including the empty-cut module, without changing the strict keyboard or source-save-before-cut assertions.
- [ ] Run fresh exact-final-SHA QA and QC only after tracked source/test/docs are signed and frozen.

## Phase C — experiments and corrections

- [x] Attempt reproduction on the exact current source/test/controller at the matching surface. `INCONCLUSIVE`: isolated, instrumented and full-suite reruns pass; the original failure artifact contains no browser state.
- [ ] Prove the original timeout's trigger. The current actual UI trace validates the locator, Edit state, click event, POST 200 ready response, controller status write and strict predicate, but does not identify why the historical run differed.
- [x] No product correction was made because no product defect was reproduced or proved. The strict assertion remains unchanged.
- [x] Run the original uninstrumented empty-cut surface and expanded affected suite, preserving each output directory.
- [x] Run corrected default-full validation with `VIBECUT_EDITION`, `VIBECUT_FEATURES`, `NODE_OPTIONS`, and `CLASSIC_QUEUE_APP_OVERRIDE` unset.

## Phase D — audit trail

- [ ] Append decision points to `.audit/intel-readiness-cut-empty-progress.tsv`.
- [x] Complete scoped comment review and remove the unused recorder docstring.
- [ ] Record commands, counts, skip reasons, hashes, runtime and test artifacts in a durable handoff note.
- [ ] Inspect terminal JUnit/JSON/logs directly; do not rely on runner summaries.

## Phase E — verify and hand back

- [x] Update `docs/classic/memory.md` and `docs/classic/todo.md` with actual verified results and remaining founder gate.
- [ ] Sign only the scoped source/test/docs changes; verify exact HEAD, range signatures and working tree.
- [ ] Dispatch fresh independent QA and QC on the same exact final signed SHA, adding the empty-cut module to the supplied review brief.
- [ ] Read each reviewer's final JSON, Markdown and raw evidence; freeze files and identity.
- [ ] Recheck live `8796` health/OpenAPI and served `app.js` bytes against final HEAD.
- [ ] Return explicit parent handoff for PO signoff, then the separately queued extra fresh senior-dev deslop.
- [ ] Record any inapplicable step as `skip: <reason>` rather than implying it ran.

## Bug-fix playbook

- [x] Attempt reproduction yourself on the matching surface. `INCONCLUSIVE`: exact-head test and instrumented full run passed; original failure's browser state was not retained.
- [ ] Binary-search the cause. Form hypotheses, trace the subsystem and obtain runtime evidence until one mechanism survives.
- [x] No implementation plan was needed because no defect was established. `skip: no ownership, concurrency, interface, schema, migration, security, transaction or routing change was justified.`
- [x] Verify the current observed behavior on the same surface at 1440×900 and 1280×800. Historical failure remains unexplained.
- [ ] Stage commits so a failing repro lands before its fix, or record why this cannot be done without rewriting signed inherited history.
- [ ] Run Opening a PR. `skip: PR would require publication and the requested handoff is local; no push or PR publication is authorized.`
