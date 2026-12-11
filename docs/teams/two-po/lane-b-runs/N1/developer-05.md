# N1 developer 05 — checkpoint

## Admission — 2026-12-11

- Session: `ses_d9c0e4356ffeRquyzB1bLiy8AP` (`OPENCODE_SESSION_ID`, exit 0). Fresh top-level session.
- Worker contract read first: `/Users/happynghia/.local/share/pstack/skills/poteto-mode/worker.md`.
- Read: tester-05.md, PR.md, N1-brief.md (original checkout paths given in kickoff).
- `pwd` exit 0 → `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-native`.
- `git branch --show-current` exit 0 → `lb/n1-native-shell`.
- `git rev-parse HEAD` exit 0 → `0a5d648d5cc7fe2b205db9652b5418b11afbfd7a` (pinned base).
- `git status --porcelain` exit 0 → candidate preserved: modified `AppModel.swift`,
  `ContentView.swift`, `DuckSuiteApp.swift`, `project.yml`; untracked
  `LaunchConfiguration.swift`, `NativeAPIClient.swift`, `NativeShellView.swift`,
  `DuckSuiteTests/`, `DuckSuiteUITests/`.
- Process scan (`ps aux`, exit 0): only this session's own `opencode run` process references
  this worktree; other session visible is B0 tester in `ducksuite-lb-core`. No other writer here.
- Heavy slot: NOT used this run. No `xcodebuild`, XCTest, pytest, render, app launch, signing,
  installs, subagents, or Git writes (per kickoff; another session holds heavy slot).
- Scope: edit only `mac/DuckSuite/DuckSuite/**`, `mac/DuckSuite/DuckSuiteTests/**`,
  `mac/DuckSuiteUITests/**`; `project.yml` only if a fix needs it (say why).

Open items: (1) reproduce AppModel.swift:55 with whole-target `swiftc -typecheck`;
(2) fix observer ownership + synchronous stop on willTerminate; (3) gate native chrome
behind `usesNativeUI`, restore base window/scene/commands when flag off; (4) unit tests
(flag default, synchronous stop); (5) whole-target typecheck clean + `git diff --check`.

Next owner after this run: independent native tester (build, XCTest, XCUITest). Claude reviews/integrates.

## Reproduction (before any fix)

Whole app target, `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`,
SDK MacOSX27.2, `-target arm64-apple-macos26.0 -swift-version 6 -strict-concurrency=minimal`
(project.yml values):

| Command | Exit | Result |
|---|---:|---|
| `xcrun swiftc -typecheck … mac/DuckSuite/DuckSuite/*.swift` | 0 | **Misses the bug.** No AppModel diagnostic. A minimal 3-line `@MainActor` probe confirms: `-typecheck` exit 0, full `-c` exit 1 with the same deinit error. Typecheck-only (like the earlier parse-only checks) cannot prove this target compiles. |
| `xcrun swiftc -c … -module-name DuckSuite <all 7 app files>` (in temp dir) | 1 | Reproduces exactly: `AppModel.swift:55:9: error: cannot access property 'terminationObserver' with a non-Sendable type '(any NSObjectProtocol)?' from nonisolated deinit`. Sole error. |

All proof below therefore uses `-c` (full compile) plus the kickoff `-typecheck` form.

## Verdicts and fixes

### 1. AppModel.swift:55 — compile error. FIXED (ownership, no silencing)

`terminationObserver` moved out of the `@MainActor` class into a new nonisolated
`WillTerminateObserver` (`AppModel.swift`, internal) that owns the `NSObjectProtocol`
token and removes it in its own (nonisolated) `deinit`. `AppModel` stores only the
wrapper and has no `deinit`. No `nonisolated(unsafe)`, no `@unchecked Sendable`, no
`SWIFT_VERSION`/`SWIFT_STRICT_CONCURRENCY` change (project.yml untouched by this run).
The two `nonisolated(unsafe)` lines in ContentView.swift:183-184 are pre-existing at
base 0a5d648 (verified `git show`), untouched.

### 2. Quit leaves core running — FIXED (synchronous stop)

Handler is now `queue: nil` delivery + `MainActor.assumeIsolated { self?.stop() }`:
`NotificationCenter` runs the block synchronously on the posting thread before
`post` returns, and NSApplication posts `willTerminate` on the main thread, so
`Sidecar.stop()` finishes before exit. No `Task` wrap. Window-close path unchanged:
`ContentView.onDisappear { model.stop() }` (sync), plus `Sidecar.deinit` backstop.
Caveat stated in code: if any other thread ever posts this notification,
`assumeIsolated` traps — same assumption the base made.

### 3. Legacy mode = base window — FIXED, one residual (below)

SwiftUI scenes cannot switch at runtime in this SDK, probed with `swiftc -c`:
multi-scene `if/else` in `SceneBuilder` → "closure containing control flow statement
cannot be used with result builder 'SceneBuilder'"; conditional `Settings` scene →
"generic parameter 'S' could not be inferred". `CommandsBuilder` if/else **does**
compile. Design follows the kickoff fallback (AppKit for style):

| Base item (flag off) | Now |
|---|---|
| `fullSizeContentView`, transparent titlebar, hidden title, separator `.none`, calibrated bg (0.965/0.941/0.91), movable-by-background | Delegate legacy branch, verbatim lines, gated on `!usesNativeUI` |
| `.windowStyle(.hiddenTitleBar)` | Unconditional on the one WindowGroup (exact for legacy). Native reverses via AppKit in delegate: `styleMask.remove(.fullSizeContentView)`, visible/non-transparent title, `.automatic` separator, not movable |
| `.windowToolbarStyle(.unified)` (candidate, native only) | Removed from scene; native sets `window.toolbarStyle = .unified` via AppKit. Legacy untouched (automatic, no toolbar items) |
| Min 1280×800 | `.frame(minWidth:minHeight:)` ternary on launch flag (800×560 native) |
| `.ignoresSafeArea(.container, edges: .top)` | Restored, gated: `usesNativeUI ? [] : [.top]` |
| Menu: disabled "New Project" ⌘N replacing `.newItem` | Exact branch inside `.commands` (CommandsBuilder if/else compiles) |
| `asyncAfter 1.0s` chrome timing | Restored for legacy; native keeps immediate `async` (needed for `--window-size`) |
| Error view after web view; no accessibility identifiers; `.onAppear` start | Restored: legacy branch order (url → error), identifiers only via conditional modifier when native, `.onAppear` start gated to legacy. `.task` start kept for both (candidate behaviour; `start()` is guarded) |
| No Settings scene | **Residual:** one unconditional `Settings` scene whose content is `EmptyView()` in legacy (native: `NativeSettingsView`). Observable difference: legacy keeps a Settings menu item opening an empty window. Conditional scenes do not compile (above), so this is the smallest available deviation; flagging for Claude/tester decision. |

Native → legacy in one session (`showingLegacyUI = true`): only the content swaps to
the web view. The window keeps launch-mode native chrome — unified toolbar style,
visible title, 800×560 minimum, top safe area not ignored, native commands and
Settings content — there is no mid-session restyle to legacy window chrome. Relaunch
without `--native-ui` to get base chrome.

### Other compile errors found and fixed (in allowed files)

| Error | Fix |
|---|---|
| `NativeAPIClient.swift:288`: sending `self.session` (non-Sendable existential) to `@concurrent data(for:)` | `NativeAPITransport: Sendable`; `URLSessionNativeAPITransport` stores only the Sendable `URLSession` (URLSession retains its delegate, so the stored delegate property was dropped); test `StubTransport` handler is `@MainActor` (a `@MainActor` function type is Sendable; existing test closures capture the @MainActor test case, which `@Sendable` broke with 16 errors) |
| `NativeShellUITests`: `XCUIApplication` main-actor-isolated default value; `.running` case removed in this SDK | `@MainActor` on the test class; `.running` → `!= .notRunning` (3 sites) |

## Proof (after fixes, same flags/SDK as reproduction)

| Command | Exit | Result |
|---|---:|---|
| Whole app target `swiftc -c` (7 files, `-enable-testing`, module emitted to temp) | 0 | 0 errors. Only warning: pre-existing `WKUIDelegate` near-match in ContentView (present at base) |
| Whole app target `swiftc -typecheck` (kickoff form) | 0 | 0 errors (necessary, not sufficient — see reproduction) |
| Unit tests `swiftc -typecheck` + `-c` against built app module (`-I` module dir, XCTest overlay from `MacOSX.platform/Developer/usr/lib`, `-F` XCTest.framework) | 0 / 0 | 0 errors, 0 warnings |
| UI tests `swiftc -typecheck` + `-c` (same XCTest paths) | 0 / 0 | 0 errors, 0 warnings |
| `git diff --check` | 0 | Clean. No trailing whitespace in touched text files |

Raw `swiftc` without the XCTest overlay `-I/-F` paths reports false "no such module /
macro unavailable" errors; with Xcode's own paths both test targets are clean.
XCTest/XCUITest were **not run** (heavy slot held by another session) — listed as
pending for the tester, including whether posting a synthetic
`willTerminateNotification` inside the hosted test app is benign there.

New unit tests (`DuckSuiteTests/AppModelTerminationTests.swift`, not run here):
flag parsing defaults to legacy for no flag and for `DUCK_N1_TEST_INSTANCE` ∈
{0,false,no,""}`; willTerminate runs `stop()` synchronously (url nil immediately
after `post` returns — a Task-deferred handler fails this).

Files touched this run (all inside the allowed scope; `project.yml` untouched):
`AppModel.swift`, `DuckSuiteApp.swift`, `ContentView.swift`, `NativeAPIClient.swift`,
`DuckSuiteTests/NativeAPIClientTests.swift` (stub only),
`DuckSuiteUITests/NativeShellUITests.swift`, new `DuckSuiteTests/AppModelTerminationTests.swift`.

Open items for next owner (independent native tester): xcodebuild build-for-testing,
XCTest run, XCUITest run + captures, visual check of native chrome reversal timing
(AppKit style flip happens on the next main-queue turn after launch) and of the
legacy empty-Settings residual above.

**Next owner: independent native tester.** Claude reviews, approves, integrates. No Git writes made.
