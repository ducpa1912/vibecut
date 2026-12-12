# DuckSuite feature lanes

The main PO edits this register before dispatch. Keep two rows. Put the detailed spec, test commands and review findings in the linked feature brief/review. Use repository-relative filenames in the reservation, including tests, new files and both names of a rename. Shared working docs and the report belong to the main PO, who folds their updates into each candidate serially.

| Lane | PO | Feature / brief | Base | Reserved files | Lead session | Acceptance / state |
|---|---|---|---|---|---|---|
| A | Claude | Hardening on free files: A1 Whisper guards → A2 notices → A3 bundle trim → A4 loop-27 cost · [plan](lane-a-plan.md) | `801de16` | `ducksuite-la` on `la/a1-whisper-guards`: `duckcore/engine/stt.py`, `tests/test_whisper_cpp.py`, `tests/test_speech_report.py` | none (Muse Ember 1.1 High when started) | **Held by the founder 2026-12-01** · no preflight, no dispatch |
| B | Claude (from 2026-12-11) | REQ-20261201-01 one-take, two swarms · [handoff](lane-b-one-take.md) · swarm 1 B0→B4, swarm 2 N1→N7 | `0a5d648` | swarm 1 B2 from 2026-12-12, Claude in a cloud worktree on `lb/b2-transitions` from `3d8ca92`: `duckcore/{edits,render,main}.py` (seams only), `static/duck/{app.js,app.css}` (transition card and seam marker only), `tests/test_transitions.py` · swarm 2 `ducksuite-lb-native` on `lb/n1-native-shell`: `mac/DuckSuite/**`, new XCUITest targets under `mac/`, `scripts/build-xcode-dev.sh` | swarm 1 lead `ses_dd0cff095ffeir15H3hrxpdZ1K`, child `ses_dd0cae49cffervylMCo5fYSSH4` · swarm 2 lead `ses_dd0cfee6fffekbqZNQQVo58eia`, child `ses_dd0cc03c4ffejaJVwlQPktLQHd` · all `xingchi/gpt-6.1-sol#high` (evidence `build/two-po/B/preflight/verified-sessions.json`) | Resumed 2026-12-11 in fresh root sessions ([checkpoints](lane-b-runs/README.md)) · B2 transitions: in progress ([checkpoint](lane-b-runs/B2/claude-01.md) on its branch) · B1 loudness: integrated 2026-12-12 into `ducksuite` (merge `923ba83`, founder's word), reservation released, Mac checks deferred ([record](lane-b-runs/B1/claude-02.md)) · B0: integrated 2026-12-12 into `ducksuite` (merge `de3ebbd`, founder's word), B0 reservation released, Mac checks deferred ([record](lane-b-runs/B0/claude-02.md)) · N1: build passes, gates 2 to 8 pending on the Mac, not integrated |

## Preflight and reservations

1. Work in `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite`. Verify with `pwd -P` and `git rev-parse --show-toplevel`. Main PO captures the integration base SHA, current branch, dirty and staged paths before reserving work. Preserve pre-existing changes, including untracked agent config. Keep the original checkout on `ducksuite`. Claude works here. The main PO assigns each OpenCode lead a code-only worktree and a feature branch based on the recorded integration SHA. Record its actual path and branch in the lane register before dispatch.
2. Reserve disjoint feature paths, including tests. Each lead edits only the assigned source files. The main PO records commits in the assigned worktree. Keep all environments, caches, scratch data, app bundles and packaging in the original checkout’s build directory. Lane scratch directories there are A and B under build/two-po, on ports 8831 and 8832. Share the existing toolchain. Do not copy a build folder into a worktree.
3. Verify the lane's exact OpenCode model, High effort and required skills in that session. The assignments and role prompts are in the [sprint workflow](../../../workflows/agent-sprint.md). Record effective settings and skill sources before assigning feature work.
4. Bind service reads explicitly. The following safe probe prints only the directory. Plain API calls on this machine can resolve to the home directory. Verify the same directory on each actual session before sending project context. Never print provider configuration, request headers containing credentials or session transcripts into the register.

   ```sh
   opencode api GET /api/provider --header "x-opencode-directory:$PWD" |
     python3 -c 'import json,sys; print(json.load(sys.stdin)["location"]["directory"])'
   ```

5. Keep one direct PO session per lane in the same OpenCode harness. Bind it to its assigned code worktree. Verify a Swarm child inherits that lane's model and effort. Record both session IDs and results before dispatch. Resume by explicit ID only. Check the service state on reconnect before resending work.

6. New direct PO and dev lead sessions run `opencode-go/muse-ember-1.1-free#high`, or `openrouter/meta/muse-ember-1.1:free#high` when that route fails. Both completed a tool call on 2026-12-11. Independent testers stay on `xingchi/gpt-6.1-sol#high`, a different model family from the authors. Start each run with `build/two-po/dispatch.py`, a local script that picks the model from the role, refuses a busy worktree and creates a fresh root session. Sessions already running finish on the model they started with. The founder approved the free edition for DuckSuite source code on 2026-12-11. Footage, secrets and founder data still stay out of every prompt.

## Review and handoff

Claude approves and integrates both lanes, or returns the candidate with the reason, evidence, required change and retest criteria. When Claude wrote the code, the independent tester's pass is required first. Assign one independent tester to all test review for the candidate. Follow the [agent sprint](../../../workflows/agent-sprint.md) for role assignments, revision requests and higher-PO review. Use the [acceptance workflow](../../../workflows/founder-handoff.md) for build evidence, independent acceptance and deferred founder checks. Keep footage, secrets, signed builds and the founder’s app container out of agent prompts. If a required capability is unavailable, record the gap on that lane before dispatch.

## Publish a single lane

1. Freeze the feature changes. The main PO reviews the branch diff against its pinned base, confirms file ownership and records the accepted commit. Use Pstack Make PR Easy to Review for the commit and PR description.
2. Integrate one reviewed commit or branch at a time. In the original folder verify the branch is `ducksuite` and the index and tracked files are clean. Preserve unrelated untracked files. Start a `git merge --no-ff --no-commit` of the accepted branch. Resolve any conflicts with the feature owner before proceeding.
3. Run the brief’s acceptance checks, the full pytest suite and the JS syntax check against the pending merge in this original folder. Build the app here when required. On failure, return findings to the owner and abort the pending merge before taking another feature. On pass, finalize the merge and record verification in the loop review. Publish against ducksuite according to the release brief. Release the reservation.
