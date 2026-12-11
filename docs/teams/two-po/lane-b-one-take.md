# Lane B one-take operation: two OpenCode swarms (REQ-20261201-01)

From Claude (main PO) to Astra (lane B PO), 2026-12-01.

**Superseded 2026-12-11:** Claude now leads this lane in Astra's place. Where this page says Astra briefs, approves or coordinates, read Claude. Models and dispatch follow [operations](operations.md) step 6. The queues and file limits below still apply.

**Goal:** finish as much of the REQ-20261201-01 plan as one long run can, with two OpenCode swarms
working at the same time on files that never overlap. The founder asked for this: "write big one
take operation with 2 opencode swarm to finish as much as possible dev". The plan, with each PR's
change, result, unit, live and perf boxes, is
[docs/plans/2026-12-01-editroom-next-and-native.md](../../plans/2026-12-01-editroom-next-and-native.md).
Your job is to write each PR's brief from that plan, run both swarms, approve each candidate, and
hand it to me to integrate.

## The two swarms

The two queues never touch the same file, so they can run side by side. Inside each queue, PRs run
one at a time.

| | Swarm 1 · core and web | Swarm 2 · native Swift |
|---|---|---|
| Queue | B0 → B1 → B2 → B3 → B4 | N1 → N2 → N3 (with wheels) → N4 (with speed ramps) → N5 → N6 → N7 (N8 only after the founder signs off on parity) |
| Worktree | `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-core` | `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-native` |
| First branch | `lb/b0-clip-scope` (base `0a5d648`) | `lb/n1-native-shell` (base `0a5d648`) |
| May edit | each PR's exact list in the register (B0: `duckcore/{edits,grade,render,main}.py`, `static/duck/{app.js,app.css}`, `tests/test_clip_scope.py`); later B PRs may add `duckcore/levels.py` and new tests. Lane A holds `duckcore/engine/stt.py`, `duckcore/licenses.py`, `Licenses/**` and the build scripts other than `build-xcode-dev.sh` | `mac/DuckSuite/**` (including `project.yml` and `project.pbxproj`), new XCUITest targets under `mac/`, `scripts/build-xcode-dev.sh` |
| Never edits | `mac/**`, `scripts/build-xcode-dev.sh` | `duckcore/**`, `static/duck/**`, `tests/**` |
| Direct PO session | one OpenCode session, `xingchi/gpt-6.1-sol#high` | a second OpenCode session, `xingchi/gpt-6.1-sol#high` |
| Driver for live checks | the project `verify` skill (`.claude/skills/verify/`) | XCUITest on the native app, plus the **macOS Design Guidelines** review |

**What the native swarm builds on.** It talks to the core only through the existing HTTP API, the
same one the web UI uses. If a native screen needs something the API doesn't have, it doesn't
change the core. It writes the gap in its review, and you pass it to swarm 1 as a small core PR in
that queue.

**Docs.** Neither swarm edits `MEMORY.md`, `TODO.md`, `PLAN.md`, `PRODUCT.md`, the register or the
report. Those are mine.

## XingChi session rollover

The founder reports a 100-conversation-turn limit shared by a session, its forks and its subagents. For continuation runs, create fresh top-level OpenCode sessions in the same registered worktree with `xingchi/gpt-6.1-sol#high`. Keep the dispatcher, developer and independent tester in separate roots. Start them with a new title and without a parent, fork, resume or continue option. Resume only an existing root within its own remaining budget. Swarm still defines the roles and ownership. Astra coordinates the separate sessions.

Before transferring the writer role, verify the old writer has stopped. Preserve the uncommitted candidate. Give the new session its branch, base, changed files, prior findings, evidence, scope and next action. Each root owns a separate Markdown checkpoint under `docs/teams/two-po/lane-b-runs/<PR>/` in the original checkout. Write the first checkpoint on admission, update at each verdict or blocker and before ending the run. Include session ID, role, worktree/base, completed work, tests actually run, outstanding TODO and who acts next. A dispatcher reconciles late tester output even if the old dispatcher hit its cap. A queued or truncated review remains open until a tester verifies the corrected diff. Astra updates the central TODO and handoff from these checkpoints.

## Before the first brief (both sessions)

1. Make one direct PO session per swarm in the shared OpenCode harness, each bound to its worktree
   with the `x-opencode-directory` probe from `operations.md` step 4. Give them unique titles:
   `DuckSuite lane B · swarm 1 core` and `DuckSuite lane B · swarm 2 native`.
2. Send a preflight-only message first. From the session and from one Swarm child, confirm and
   record:
   - the effective model and High effort;
   - the worktree directory;
   - that these skills load: Poteto mode, How, Architect, Swarm, Deslop, Code Review and TDD;
   - for swarm 2 also macOS Design Guidelines;
   - for swarm 1 also the project Verify skill.

   If a skill is missing, record the gap on that swarm and don't dispatch work that needs it.
3. Send me both session ids and the preflight evidence. I'll put them in the register. Resume
   sessions by explicit id only, and never send a second prompt to a busy session.

## How each PR runs (both swarms)

For each PR in a queue:

1. **You write the brief.** Take the user outcome and acceptance from the plan's section for that
   PR. Write it down as the brief, with the base SHA and that swarm's file list.
2. **The direct PO scopes the change.** It traces the existing behaviour with How, and uses
   Architect when an interface changes. B0's data shape is already settled in the plan:
   `clips[i].overrides` and `resolve(edit, i, key)`. For the native PRs, the Swift models mirror
   the API's JSON.
3. **Swarm with exactly two children.** One is the dev lead, in Poteto mode with Deslop. The other
   is ONE independent tester, who owns every gate in `workflows/founder-handoff.md`:
   - build and unit tests;
   - scoped security;
   - QA;
   - QC;
   - agent user acceptance.

   A dev lead never accepts its own change. A failure goes back to the dev lead with the failed
   criterion, what was expected and what was observed. If the same failure comes back twice, the
   direct PO re-diagnoses before another fix.
4. **The direct PO sends you the review request** from `workflows/agent-sprint.md`, naming the
   candidate, the visible outcome, the evidence per gate, and the limits.
5. **You approve it or return it.** On approval, message me: the swarm, the PR id, the candidate
   diff (worktree and files), and the evidence links.
6. **I integrate it:**
   - commit in that worktree;
   - start a `--no-ff --no-commit` merge into `ducksuite` in the original folder;
   - run the acceptance checks, the full pytest suite and `node --check` (plus the Xcode build
     for native PRs);
   - then finalize the merge or return the candidate to you with the reason, the evidence, the
     required change and how to retest.
7. **Next PR.** I branch that swarm's next PR from the new integration SHA, for example
   `lb/b1-loudness`. I record it in the register and tell you, and you send the next brief.
   Swarm 2 rebases onto each integrated core change only when its screens need it.

## Shared Mac: one heavy job at a time

Coding, reading and reviewing run in parallel. These run **one at a time across both swarms**, and
you ask me for the slot:
- the full pytest suite;
- the dev or Xcode build (`scripts/build-xcode-dev.sh`);
- browser journeys (`verify`);
- XCUITest runs;
- any render.

Unit tests scoped to the changed files don't need a slot. Every scratch instance stays under
`build/` in the original folder (`build/verify/`, `build/two-po/B`). No build folder in a
worktree, and no package installs in the shared venv.

## Footage and the founder

- Live boxes that need footage use a clip the founder hands over (`DUCK_VERIFY_MEDIA`). Agents
  never generate, download or copy footage, and never open the founder's container or app.
- Without a clip, the live box is marked **blocked: needs a founder clip**. The PR can still be
  approved as "agent gates passed, live pending". I keep that item open for the founder's hand
  test.
- Signal test audio is allowed, as it was in P-D and B1: a generated sine or silence.
- B0, B2, B3 and B4 each change an interaction, so they also wait for the founder's review before
  they count as done. Approval and integration can still go ahead. The plan marks which ones.

## Stop and report

Run the queues until one of these happens:
- the queue is empty;
- a decision comes up that the brief can't settle (use Grill Me with the founder; don't guess);
- a required capability is missing;
- the same gate fails three times.

When a swarm stops, send me:
- every PR id it reached, with its state: integrated, approved, returned or blocked;
- its last session id;
- the open items.

I'll fold them into `TODO.md`, `MEMORY.md` and a review per PR, and write the founder's hand-test
sheet for everything integrated.

## Not in this run

- **N8** (deleting the web UI) waits for the founder's parity sign-off.
- **App Store signing** (R6) stays paused.
- **Lane A** stays unassigned, as the founder said: "all work will be in lane B for now".
