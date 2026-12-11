# Two teams, one DuckSuite sprint

A higher PO starts a lane by handing its direct PO a brief with the user outcome, acceptance examples, base revision, owned files and available fixtures. The [lane register](../docs/teams/two-po/operations.md) identifies the current writer and session. An empty register row means the lane has no assignment.

| Lane | Higher PO | OpenCode direct PO and dev lead | Independent tester |
|---|---|---|---|
| A | Claude. Leads, reviews, integrates, and codes when needed. | `opencode-go/muse-ember-1.1-free#high`, fallback `openrouter/meta/muse-ember-1.1:free#high` | `xingchi/gpt-6.1-sol#high` |
| B | Claude. Leads, reviews, integrates, and codes when needed. | `opencode-go/muse-ember-1.1-free#high`, fallback `openrouter/meta/muse-ember-1.1:free#high` | `xingchi/gpt-6.1-sol#high` |

One OpenCode harness hosts two persistent direct PO sessions. Each direct PO uses Swarm to delegate to distinct child agents within its lane. Record the actual child role, model, effort, skill and result. Give every call the smallest applicable skill and an expected artifact. A worker implementing a fix cannot accept its own change.

1. **Higher PO sets intent.** Use Loop Me to define a recurring handoff and Grill Me to settle a product decision. Use Impeccable for UI direction and critique. Use Technical Writing to update the brief, decisions and open work. Identify whether the feature runs in the current JavaScript/WKWebView UI, a native migration slice, or the local engine.
2. **Direct PO scopes the change.** Use How to trace the existing behavior and Architect when a boundary or interface changes. Identify affected callers, the failure case, the expected visible result and what can be tested independently. Run Swarm with a named dev lead and an independent tester; the tester can prepare the reproduction while the dev lead implements.
3. **Dev lead implements.** Work in Poteto mode on reserved paths. Use Diagnosing Bugs for a regression, TDD for the failing behavior, and Deslop on the candidate diff. Give the tester the candidate revision or pinned base plus exact patch, reproduction and test evidence.
4. **One independent tester owns all test review.** Use Code Review against the pinned base for spec and coding standards. QA reproduces the behavior and an adjacent regression. QC inspects the actual screen or media output. Agent UAT completes the user's journey from the brief. Use the project Verify skill for the current web UI. For a migrated native view, use macOS Design Guidelines to review window behavior, keyboard access and menus, and build and run the applicable native tests. Apple silicon performance and macOS 26+ Apple Intelligence availability or fallback are checked on the Mac when the change depends on them. For Swift code, the review brief names concrete risks such as main-actor isolation, cancellation and object lifetime. macOS Design Guidelines covers interaction conventions. Confirm that the OpenCode reviewer can load it before assigning UI review. A screenshot of the web UI only proves the web behavior. The tester flags Deslop findings for the developer to fix.
5. **Revise and retest.** Return the failed criterion, observed versus expected result, evidence and requested correction to the dev lead. Independently retest the revised candidate. If the same failure recurs twice, the direct PO revisits the diagnosis before another fix.
6. **Direct PO signs off.** Use Poteto mode to compare evidence against the higher PO's original brief. Use Impeccable for a changed interface and the grilling discipline for unresolved decisions. Route implementation defects internally. Escalate only a decision the brief cannot settle. On approval, send the review request below to Claude.
7. **Claude reviews and integrates.** Claude approves the candidate, or returns it with the reason, evidence, required change and retest criteria. The dev lead revises it and the tester retests before resubmission. Claude records the integrated revision. If Claude wrote the change, the tester's pass is required and Claude's own review does not count as the independent verdict. Use the [sprint acceptance workflow](founder-handoff.md) for security checks, full suite, build, QA, QC, agent UAT and the later founder hand test.

### Review request to the higher PO

“Review [candidate and base] against [brief]. The user can now [observable outcome]. [Independent reviewer] verified [acceptance evidence]. Remaining limits or founder-only checks are [items]. The changed files are [diff]. Please approve this candidate or return the failed criterion and expected result.”

### Shared Mac

Both teams can read, plan, implement disjoint changes and review at once. Coordinate heavy builds, full test suites, browser journeys and GPU renders through the main PO, one at a time. Keep a single toolchain and build folder in the original checkout. The local product processes video on the Mac. Development-agent prompts carry code context and non-sensitive evidence only.
