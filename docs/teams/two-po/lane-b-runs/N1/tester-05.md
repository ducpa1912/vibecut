# N1 independent tester 05

## Admission — 2026-12-11

- Session: `ses_d9c24b267ffeWfDUqQkqC9OQXz`. Independent top-level tester; `parent_id = null`, `fork_session_id = null`.
- Identity verified through a read-only, session-filtered SQLite query. Metadata role `build`, title `DuckSuite N1 · native build tester 05`, model `xingchi/gpt-6.1-sol#high`.
- Working directory: `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-native`.
- Branch: `lb/n1-native-shell`. HEAD and merge-base with `0a5d648`: `0a5d648d5cc7fe2b205db9652b5418b11afbfd7a`.
- Candidate preserved: four tracked modifications and five untracked Swift source/test files; index clean. All nine SHA-256 fingerprints match tester-04 exactly.
- Process admission: `lsof` found only current-directory references from this tester, its launcher and this check; no writable source handles. Process scan found no active Xcode build, XCTest, Swift compiler, pytest, ffmpeg or vision probe. No peer source writer observed.
- Disk admission: `df -g .` reports 5 GiB available. Stop threshold is below 3 GB. Build storage and evidence stay under the original checkout's `build/two-po/B/N1-native/`.
- Heavy slot: main-PO reservation is for `REQ-20261201-01 N1`, attempt 2. `started_utc` will be set before the first heavy command; release is required on every exit path.
- Read worker contract first, then N1 PR, tester-04, preflight brief, working documents and current original-checkout two-PO operations. No source/tests, Git, packages, founder data, signing identities or other docs will be changed.

### Admission commands

| Command | Exit | Evidence |
|---|---:|---|
| `pwd` | 0 | Exact assigned worktree |
| `git --no-optional-locks status --short --branch` | 0 | Four modified tracked files; untracked native files/test directories |
| `git --no-optional-locks rev-parse HEAD` | 0 | Exact pinned base |
| `git --no-optional-locks branch --show-current` | 0 | `lb/n1-native-shell` |
| `git --no-optional-locks merge-base HEAD 0a5d648` | 0 | Exact pinned base |
| `git --no-optional-locks diff --cached --quiet` | 0 | Index clean |
| `git worktree list --porcelain` | 0 | Assigned worktree registered; original checkout separate |
| `ps -axo pid,ppid,lstart,command` / focused process scan | 0 / 0 | No active heavy writer observed |
| `lsof -nP +D /Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-native` | 1 | Only cwd descriptors returned; no writable source file descriptors |
| `df -g .` | 0 | 5 GiB available |
| `printenv OPENCODE_SESSION_ID` | 0 | Session ID above |
| Python read-only identity/fingerprint/admission wrapper | 0 | Nine fingerprints match; independent session metadata |

### Gate table

| Gate | State | Evidence / open item |
|---|---|---|
| Worktree, base, candidate fingerprints, no competing writer | PASS | Admission checks above |
| App and both test targets: `xcodebuild build-for-testing` | PENDING | Inspect target generation, then unsigned/ad-hoc build |
| NativeAPIClient XCTest | PENDING | Requires compiled tests |
| Founder-container isolation before launch | PENDING | Must prove isolation; otherwise do not launch |
| Isolated XCUITest: startup failure/retry, Welcome, Settings, legacy editor | PENDING | Requires compile and isolation gates |
| Captures: 1024×700, 1280×800, 1440×900 | PENDING | Requires safe native runtime |
| Final integrity, derived cleanup, heavy-slot release | PENDING | Required even on failure |

### Build-project preparation update — 2026-12-11

- `xcode-select -p` exits 0 and selects Command Line Tools; plain `xcodebuild -version` exits 1 because that developer directory cannot provide Xcode. Explicit `/Applications/Xcode.app/Contents/Developer` reports Xcode 27.2, build 27B52.
- `xcodegen generate --spec "$PWD/mac/DuckSuite/project.yml" --project /Users/happynghia/Public/Project/Code/drop_eval/ducksuite/build/two-po/B/N1-native/project` exits 1 before project creation: missing local runtime resource directories at `mac/DuckSuite/project.yml:24,27,30` (`build/duckcore-dist/duckcore`, `build/DuckSuite.app/Contents/Helpers`, and `build/DuckSuite.app/Contents/Resources/base-models`). Expected: project generation succeeds with those build inputs available.
- A preceding generator probe also exited 1 after incorrectly setting `--project-root` to repository root; corrected by removing that override. No source, test, project, or Git state changed. Shared slot remains reserved and not started; build gate has not run.
- The original checkout has an existing `build/DuckSuite-Xcode.app` runtime payload. Next preparation uses a temporary spec in the evidence directory, pointing only those three payload inputs there and assigning test app a unique bundle identifier. This keeps code/tests from the candidate and avoids the founder's app container. No build script, installation, network access, or founder app will run.

Open items: inspect build/test launch wiring; run gates in order; stop at the first failure unless a later gate is independent. Record first real errors with commands and source locations. Do not advance to N2.

Next owner: tester 05 for this bounded validation; then an N1 developer for any defect, otherwise Astra for final feature approval. Claude owns integration.
