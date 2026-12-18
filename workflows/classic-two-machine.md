# Two-machine Classic delivery workflow

Both machine branches integrate into `classic`. The Intel senior PO owns final engineering sign-off. The current founder clean-video gate is open.

## Start a lane

The founder initiates a step. Each machine has a senior Codex PO on GPT-6.2 Astra at Low, its own checkout, branch, Python environment, FFmpeg, settings, job data and local Classic server on loopback port 8796. Both produce a runnable web app. Start the two branches from the same recorded integration commit. Each PO records machine, branch, base, feature, owned paths, acceptance check and OpenCode session ID in its lane brief. Coordinate changes to shared files before assigning them.

## Deliver one change

**Founder-approved Intel continuation rule.** Once the
PO accepts a scoped work unit, worker completion triggers the next assignment.
The dispatcher stays responsible through reproduction, fix and independent
retest. It hands off before the shared turn limit. Do not restart idle workers
on a timer. Stop when no authorized work remains, a product decision is
required, or only founder or hardware evidence can advance the item.

| Role | Assignment and handoff |
|---|---|
| Intel senior PO | Order the findings, authorize exact scope, resolve product questions and sign off the combined tested revision. |
| Dispatcher | Use swarm for independent assignments. Reserve files, track workers and hand evidence to the next owner. |
| Dev lead | Own the fix. Delegate disjoint files to implementation workers only when useful. Serialize overlapping controller edits. Run deslop before submission. |
| QA | Define expected behavior and regression scenarios independently of the implementation. |
| Tester | Execute reproduction on the base and retest the candidate; return commands, observations, failures and skips. |
| QC reviewer | Inspect the diff, runtime pins and test evidence against the brief. Return specific rework or co-sign the exact candidate. Never approve one's own change. |

For the next unit, the reproduced keyboard-focus failure can enter repair;
the three static findings enter reproduction. These can run in parallel.
Run Phase 5 past its former stopping point after the focus fix. Founder
real-media acceptance and permission to push remain separate gates.

After senior PO sign-off, assign a fresh senior developer a behavior-preserving
`deslop` pass on the signed-off diff. A no-change verdict closes that sprint.
If the diff changes, independent QA and QC retest and review the revised
candidate and the PO signs off again before integration.

**XingChi session handoff.** The founder reports a 100-turn conversation budget shared with forks and subagents. Checkpoint after each work unit, leaving room for closeout. At the end of each run the lane owner updates `docs/classic/todo.md` with the next action, owner and blockers, and `docs/classic/memory.md` with branch, base/candidate SHAs, evidence, missing checks and outstanding worker IDs. Workers report to the owner rather than writing those files concurrently. Keep each machine's observations labelled.

To continue, start a new **root** dispatcher session in the existing worktree, with XingChi GPT-6.1 Sol at High. Do not continue or fork the old session or dispatch its replacement as a child. Read the handoff and check `HEAD`, the working tree and outstanding assignments before reserving files. Do not repeat active work. A fresh PO likewise starts as a root on its specified PO model.

1. The senior PO owns the brief, product decisions and documentation. Use loop-me for the recurring workflow, grilling for unresolved decisions, Impeccable for rendered UI and design guidance, and technical-writing for handoffs. Define what the user will do and what evidence will prove it.
2. Each senior PO opens one OpenCode dispatcher session scoped to that machine's checkout. Use XingChi GPT-6.1 Sol at High for dispatcher and workers. Verify model, effort, working directory and installed skills on each machine at setup. The dispatcher uses how to trace existing behavior and architect when a change crosses a module interface.
3. The dispatcher uses swarm to assign a dev lead and independent reviewers. Give each call a concrete question, relevant skill, owned paths, base commit and expected output. Parallelize disjoint work. The dev lead uses poteto-mode to implement and deslop to remove needless code before review.
4. QA reviews the spec and standards with code-review. The tester runs the affected Python/pytest backend and FFmpeg paths, JavaScript syntax checks and Playwright browser flows. Use Impeccable audit for layout, interaction and accessibility. For a provider change, exercise actual availability, errors and offline behavior on the relevant machine. Record skipped checks separately.
5. QA returns defects with reproduction, expected behavior and evidence. Dev fixes them. Independent QA retests the revised candidate. The dispatcher uses poteto-mode to compare the result with the senior PO's brief, asks the PO about unresolved intent using grilling, and either returns specific revisions or signs off on the tested commit.
6. The Intel senior PO reviews the combined candidate against the brief on the Intel Mac. Include its base and candidate SHAs, the actual Intel runtime and test results, and remaining founder checks. Request M1 verification on the same SHA when local processing depends on Apple Silicon or the change affects an M1 processing path.
7. Return defects to the owning dispatcher for revision and independent retest. Intel signs off the exact combined revision for integration into `classic`. Reverify if the base changes. The founder retains real-media acceptance and authorizes shipping.

## Runtime evidence

Both machines run FFmpeg locally. On M1, probe Apple frameworks and installed models per operation. LaMa GPU uses PyTorch MPS; CPU uses ONNX Runtime. Intel is the no-installed-model profile. Check built-in OS capabilities separately. For each affected shipping operation record the configured provider, actual engine, online/offline state, output and failure behavior. For Intel Clean, exercise an installed OpenCV fill method or Blur with the network disabled. Check both detection and the rendered result. A model readiness indicator alone cannot establish output quality.

Intel QA verifies the online-first default from fresh settings for Clean, rewriting and voice. Check the selected provider, material sent, Settings notice and result for each supported route. Also verify explicit offline selection and behavior when credentials or connectivity are missing. Record unsupported routes as gaps. Voice cloning and background music generation have separate post-acceptance roadmap entries.

## First work cycle

**Trigger.** Founder starts a step. Intel records the fetched Classic base SHA on both briefs. Verify both checkouts contain this workflow before dispatch.

| | Intel MacBook | M1 MacBook Air |
|---|---|---|
| Work branch proposal | `codex/classic-intel` | `codex/classic-m1` |
| First assignment | Run the founder checklist on the named clip, from review-first scan through download. Check queue failure isolation and reload against a named folder. Own triage and any demonstrated shared UI or backend defect. | Build the same base independently. On request, run the MPS LaMa path on the named clip. Compare the After frame with the export at the same timestamp. Record engine, dimensions and wall time. |
| Write ownership | Classic routes, controller, Settings, shared runtime pins and integration docs. Reserve each exact path in the brief before editing. | Machine-specific evidence initially. For a demonstrated local-engine defect reserve the exact engine implementation and a dedicated test. Intel owns shared registration and manifest updates. |
| Return | Base and candidate SHA, repro, observed result, tests and skipped checks. Founder records the acceptance verdict. | Base and candidate SHA, actual device and engine, picture comparison, timing, issue or pass. A missing pack is a blocked hardware check. |

Each machine activates its own Python environment and starts `scripts/serve-classic.sh` on port 8796. Check the existing listener first. Verify the home page, health and OpenAPI locally. Keep credentials, job data, models, media and build outputs on the originating machine. Independent QA tests the exact committed candidate. Run the full suite outside founder renders. Intel owns any common file either lane needs. Transfer that change as a small prerequisite commit or reassign the whole defect before editing.

## Architecture for the next cycle

Current flow: Classic Settings reads /api/settings and shows model routes as a summary. Workflow edits go through admin/routes.py. The generic settings endpoint rejects workflow changes. workflow_config.py lists rewrite, TTS and STT but has no Clean operation. Source Clean saves reviewed rows in routes_classic.py and starts clean_source only on the reviewed render action. Intel owns the Classic user-facing route choice and its persistence. Preserve the existing admin authorization for editing provider configuration.

Start provider implementation after founder clean-video acceptance. Keep voice cloning and music generation as later, separate briefs.

Considered putting provider selection inside each platform engine. That would give the two teams separate implementations of offline preference, errors and defaults. Use one operation-level routing decision on Intel instead. Keep Mac-specific engines behind their existing calls. Both lanes can build their current base while the contract is being qualified.

- **Intel I1, route qualification.** Trace fresh and saved settings through STT, transcript generation, TTS, rewrite and Clean. Test the founder’s older Intel profile with online-only speech and transcripts, even when a system voice is detected. Test a machine without local AI. FFmpeg always runs locally. Verify what each actual provider accepts and returns. For online Clean require a documented endpoint and evidence it can clean selected regions over the reviewed time ranges, preserve audio and duration, and support the preview/export comparison. A text or vision model accepting frames is insufficient. Until a provider qualifies, record the capability as unavailable.
- **Intel I2, settings and execution.** Extend existing workflow normalization where appropriate. Proposed internal contract: resolve(operation, saved settings, available engines) returns ordered supported routes or an unavailable reason. A route identifies the provider, model when required, and local or online execution. Existing jobs retain reviewed layer data. Explicit offline excludes all network calls. Preserve compatible saved choices. Surface conflicts with machine policy before dispatch. On the older Intel profile, missing or failed speech routes must never fall back to a local engine. If the online provider definitively rejects a job before acceptance, use an available local fill and show the engine used. If acceptance is uncertain, check provider status before retrying. Show the Settings disclosure in English and Vietnamese. Keep source render on its existing endpoint and review queue render-free.
- **M1 M1, compatibility.** Run offline regression on the independently runnable baseline while Intel qualifies online routes. Once Intel supplies a candidate, repeat on its exact SHA. Only acquire implementation ownership for an Apple-specific failure. Return the smallest signed change and the evidence. The Intel PO records any accepted change to the contract before another worker builds against it.
- **Intel I3, acceptance.** Test fresh settings, saved settings, no credentials, offline selection, provider timeout and duplicate submissions. Verify cancel/retry, preview/export parity and no false success or duplicate charge after an uncertain remote submission. Run the focused Python and Playwright checks, full suite, syntax, runtime pin and diff checks. Obtain M1 evidence on the combined SHA when local processing changed.

## Integration handoff

For code from the other Mac, transfer a signed candidate by Git bundle or another founder-authorized handoff. Verify its base and signature, inspect the reserved-path diff, then combine locally on Intel. The shipping script accepts a fixed set of branch names and can merge an updated upstream before pushing. Use it only on the integrated `classic` branch when shipping is requested. Coordinate a single publisher and refresh the upstream before final sign-off. If upstream changes, repeat verification on the resulting SHA before publication; an atomic reviewed-SHA guard in the shipping script is a prerequisite for unattended publishing. Hold publication when the combined SHA lacks required evidence.
