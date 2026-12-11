# Lane A plan: hardening on files lane B doesn't hold (2026-12-01)

**Superseded 2026-12-11:** Claude operates and approves this lane directly. Models and dispatch follow [operations](operations.md) step 6. The lane stays held by the founder.

**Higher PO:** Claude, main PO. **Operator for now:** Astra. The founder asked Astra to run the
Lane A OpenCode sessions because Astra has more credit.

**Approval and integration:** Lane A candidates come to Claude. Claude approves or returns them,
and integrates them, the same way Astra approves lane B. So no lane approves its own work.

**Model:** the Lane A direct PO and its Swarm children run `opencode-go/hy4-flash#high`.

**Worktree:** `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-la`, first branch
`la/a1-whisper-guards`, at the base the register records.

## Why this work, and why these files

Lane B holds the clip-scope feature path:
- `duckcore/{edits,grade,render,main,levels}.py`;
- `static/duck/**`;
- `mac/**`;
- `scripts/build-xcode-dev.sh`.

Lane A takes the open items that live elsewhere: the speech engine, licence notices, bundle size,
and the analysis engine. Nothing here touches the app's screens, so Lane A never has to wait on
lane B's UI.

| Id | Outcome for the creator | Files it may touch | Needs |
|---|---|---|---|
| A1 | Whisper stops writing made-up lines over music or silence. whisper.cpp output now feeds the compression-ratio guard (computed from the text, as OpenAI's Whisper does), plus a no-speech signal if whisper.cpp offers one; if it doesn't, the review says so. | `duckcore/engine/stt.py`, `tests/test_whisper_cpp.py`, `tests/test_speech_report.py` | a founder Vietnamese or music clip for the live box; unit tests use JSON fixtures written by hand |
| A2 | The app's licence notices are generated from what is actually inside the bundle. A test fails when a component ships without a notice. The LaMa entry is corrected. (R3) | `duckcore/licenses.py`, `Licenses/**`, `scripts/gen-notices.py` (new), `tests/test_notices.py` (new) | one heavy slot: a dev build to scan |
| A3 | The app gets smaller. Remove what the bundle carries but never imports, and measure each cut. (R4) | `scripts/build-duckcore.sh`, `scripts/build-duck-dev.sh`, `scripts/check-bundle-helpers.sh`, `tests/test_bundle_helpers.py` | heavy slots: a build before and after; the app must still launch its core and pass the GPL scan |
| A4 | Check and the first render cost less time with **no pixel change** (loop 27): build the ink store during Check, and share the leftover check's decode with the render. | `duckcore/engine/pipeline.py`, `duckcore/inkcheck.py`, `duckcore/ink.py`, `tests/test_ink*.py` | GPU renders with every-frame proof of identical pixels: heavy and founder-footage dependent. It runs last and stops at agent gates if there's no clip |

**Not Lane A:**
- R5 (release mode without the runtime `swiftc`) touches `mac/`, which the native swarm holds.
  It waits for N-track coordination.
- R6 signing stays paused.
- The Core ML drift item (REQ-20261116-02) waits for a founder decision.

## How it runs

Lane A uses the same loop as lane B (`workflows/agent-sprint.md`):
1. The direct PO scopes the change with How, and with Architect if an interface changes.
2. Swarm sets up one dev lead (Poteto mode, TDD, Deslop) and one independent tester. The tester
   owns every gate in `workflows/founder-handoff.md`.
3. The direct PO sends the review request to Claude, through Astra while Astra operates the
   sessions.
4. Claude approves or returns the candidate, commits it in `ducksuite-la`, merges it into
   `ducksuite` with the full checks, and branches the next one from the new integration SHA
   (`la/a2-notices`, and so on).

**Order:** A1 → A2 → A3 → A4. A1 needs no heavy slot until its live box. A2 and A3 each need a
build: ask for the slot. Heavy jobs are one at a time across all four swarms on this Mac:
- full test suites;
- builds;
- browser journeys;
- XCUITest runs;
- renders.

**Never:** git writes from agents, edits to shared docs, generated or fetched footage, package
installs in the shared venv, the founder's app or data.
