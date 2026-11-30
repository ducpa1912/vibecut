# Sprint acceptance and deferred founder hand test

A bug fix or revamp enters acceptance when the lane has a candidate and observable acceptance criteria. The lane PO approves the feature after independent test review. Claude owns integration into `ducksuite`. The next sprint can start as soon as the main PO records a pass. The founder can hand-test the build later. Publication follows the [lane operations guide](../docs/teams/two-po/operations.md).

## Check one candidate

Record the candidate SHA, integration base, build path and changed behaviors in the loop review. Give the acceptance agent the user's goal and expected result before showing the implementation report. Assign one independent tester to all gates for this candidate. Record a separate result and evidence for each gate. The author fixes findings and the tester verifies the fix.

| Gate | Evidence required for a pass |
|---|---|
| Build and unit tests | The development build from the candidate succeeds, the full pytest suite passes and the JavaScript syntax check passes. Explain skips and check whether they leave a changed behavior uncovered. |
| Security | An independent reviewer examines the changed trust boundaries and records results from applicable defensive checks. For the local core, cover loopback binding, authentication, scratch-data isolation and local-only networking as applicable. Identify the scope tested and any gaps. A license scan or a green unit suite alone cannot establish penetration-test coverage. |
| QA | The tester exercises the reported bug or changed interaction and an adjacent regression case on the scratch instance. Record the expected and observed results. |
| QC | Inspect the resulting artifact. For a layout change, check the affected view at supported sizes. For a media change, inspect an approved output span including the transition where the fault could appear. |
| Agent user acceptance | An agent who did not implement the change completes the affected user journey through its ordinary interface. Record the outcome and a link to evidence. One run can supply both QA and acceptance evidence when it answers both questions. |

Run independent read-only reviews while the main PO builds or tests. On the shared Mac, finish each build, full suite or browser journey before starting the next resource-heavy check. Keep scratch runs separate. Use only approved fixtures.

## Decide and continue

The lane PO records the tester’s verdict and evidence per gate against the tested revision. Astra gives final feature approval for Lane B. Claude owns integration and can return the candidate to Astra with the reason, evidence, required change and retest criteria. A build error, failed required check, unresolved security finding affecting acceptance, or missing evidence for a required user outcome returns the candidate to its owner. Record the first failure even if a rerun passes. After a fix, identify the new revision and verify it before sign-off. The other lane can keep working within its reservations.

A native-only or footage-dependent interaction can stay on the founder list when it is supplemental to an outcome agents have already established. If that interaction is itself the acceptance criterion and agents cannot exercise it, mark that criterion blocked. Continue independent sprint work while it waits.

## Founder handoff

Keep one hand-test list for the accepted build. Give the SHA, app path, visible changes, and only the remaining actions with their expected results. Link the loop review for detailed evidence. Send a combined brief when founder testing is requested or a decision genuinely requires the founder. A later founder failure reopens the owning loop with the tested revision and observed result.
