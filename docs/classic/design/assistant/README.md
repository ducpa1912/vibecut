# What should Classic help me decide?

**[Direction approved](direction-approved.md) · 13 December 2026 · implementation baseline 5033b51**

I want to bring a long recording into my browser, remove only the text I choose, and leave with a clean master or a short reel that still tells the right story. If I change my mind about the opening, I want the cleanup work to follow the footage. I want to see what connected AI will receive and what it will change before I spend money.

That is a reading of the [product brief](../../../../PRODUCT.md), not a founder quote. The strongest existing design decision is that the same source-time regions can travel from master to reel. Preserve that investment.

## The first minute

A repeat editor drops a recording and chooses Clean video. Find text scans. The editor sees the source frame, every detection and the marked removal count. The assistant can take them to an uncertain subtitle. They compare the background, keep a location label, correct a box and review the marked count. Only the reviewed render action produces a new file. Make a reel reuses the reviewed regions. A change to moment order changes which regions appear and where, without moving their original source coordinates.

A first-time operator should be able to point at what will disappear. A freelancer should be able to say what leaves the machine. A repeat editor should be able to ignore assistance and keep working at the same speed.

## One editor with three views

| Study | Try it | What would justify it |
|---|---|---|
| [A · Review uncertain text](design-demos/dir-1.html) | Choose Keep, jump to the next uncertain row, then return through the time strip. | Less hunting between frame and list with fewer accidental removals. |
| [B · Inspect a repair](design-demos/dir-2.html) | Inspect detail and compare the roof edge before choosing a version. | Editors catch bad fills before committing to a full render. |
| [C · Choose an opening](design-demos/dir-3.html) | Switch among three five-second openings and select one. | Editors choose a coherent opening sooner, without losing the rest of the reel. |

These offline studies use one stock photograph, invented timings and simulated choices. They perform no OCR, inference, upload, render or persistence. B hides an overlay to illustrate comparison. C reframes one still. Production suggestions must cite actual evidence. No scan currently establishes that letters cross a roof.

**Approved composition.** A is the main workspace. Open B for a selected repair and return to the same frame, selection and scroll position. Use C in Moments to compare openings without replacing the rest of the cut. A project-wide instruction can propose changes across these views. Show the affected ranges, preview, apply and undo through the same editing controls. Keep rendering explicit.

## What the agents challenged

1. **Does an assistant add anything to current Review?** The product advocate proposed guidance. The editor pointed out that Classic already counts uncertain detections and preselects strong ones. A must navigate unresolved decisions and preserve corrections. Start with existing confidence and time data. A new model adds no value to that test.
2. **Does a saved layer mean consent?** A queue can prepare editable layers before anybody opens the file. A manual decision, a detected candidate and a saved layer mean different things. Record Keep separately from an untouched suggestion. Preserve explicit single-file One click. The queue always stops for review.
3. **Can connected AI promise a clean result?** A provider name gives no evidence of mask fidelity. An empty residual response gives no evidence that all text is gone. Require direct inspection and distinguish unavailable checks from passed checks.
4. **What happens when an answer arrives late?** If the user has moved a box or switched jobs while a suggestion runs, discard the stale answer. Never replay it over the manual edit.

## What runs where

[Explore the current system](../../../../.archify/architecture-classic-processing-20261212-222410/classic-processing.html) · [Visual rules](../../../../DESIGN.md) · [Two-machine workflow](../../../../workflows/classic-two-machine.md)

The browser operates a local Python service. [Queue preparation](../../../../static/classic/app.js#L1668) prepares candidates. [Review storage](../../../../routes_classic.py#L2351) writes job.classic_text.source. [Source rendering](../../../../routes_classic.py#L2480) accepts submitted clips and layers. A saved review does not bind that request to an immutable version. [Residual inspection](../../../../routes_classic.py#L2410) has no second OCR pass.

The [provider registry](../../../../workflow_config.py#L44) covers operations such as rewrite and voice. Clean scanning, frame preview and source rendering follow local paths here. The approved target uses local FFmpeg and online AI by default across platforms. This older Intel Mac uses online models exclusively for STT, transcript generation and TTS. Other machines can opt into local engines. The current architecture diagram describes the baseline. See the [routing contract](direction-approved.md) for the target.

## Smallest architecture change after acceptance

Keep the local job as the authority. Use existing Classic routes, model adapters, state storage and renderer. Introduce boundaries only when the first experiment needs them.

| Owner | Responsibility | Failure behavior |
|---|---|---|
| Review selection in Classic | Derive unresolved rows from scan evidence and explicit decisions. Selecting moves the frame, row and range together. | No detections means no advice. A low score concerns detection quality, never user intent. |
| Proposal validator | Carry job, Source or Cut, input revision, source range, target ID, evidence and a permitted change. Check against the current revision on apply. | A newer edit wins. Reject unknown operations. Keep old jobs readable by treating missing decisions as unknown. |
| Edit history | Apply an accepted change through the same editor command as a manual edit. Store its inverse with that job. | Undo restores the prior mask, time and method. Dismissal leaves the draft untouched. |
| Operation routing | Resolve capability, user preference, provider, exact payload category and possible charge before dispatch. | Explicit offline blocks remote AI, including fallback. If the machine requires online speech, show Setup or retry and preserve the draft. Never invoke a native voice as a fallback. Never silently widen the payload. |
| Render service | Pin the reviewed inputs, engine and output settings. Preview and export share that specification. Reuse an identical in-flight request. | On cancellation discard partial output. On uncertain remote submission reconcile provider status before retry. Keep the original. |

A navigation-only experiment needs no new endpoint. Add server revision checks before accepting asynchronous edits. Keep any future HTTP additions in routes_classic.py. The assistant may propose a supported operation. It never receives a general shell, arbitrary file access or its own render path.

**Example after qualification.** “Make this 30 seconds and keep the answer intact.” Show the proposed source ranges and why each was chosen. Let the editor play the join, swap the first range, apply or undo. If ranking sends transcript excerpts, label the provider and transcript before dispatch. If the request needs audio or frames instead, show that change before sending. If a complete answer cannot fit, offer a longer cut. Preserve the speaker’s meaning over the duration target.

## Sequence and stop conditions

**Now.** The [founder pass](../../testing/clean-video-acceptance.md) remains pending. Use named real footage and a real pack. Check difficult edges, audio, orientation, frame rate, cancellation, reload and the queue's zero render requests. Intel owns integration. Collect M1 evidence for affected native paths. Only the founder records acceptance. Fix demonstrated blockers first.

**After acceptance.** Observe the current flow before implementing A, then test B and C in context. Record where operators hesitate or redo work. Compare the combined workflow against that baseline on comparable clips, alternating the order. Pre-label text to keep and remove independently. Count missed removals, wrong removals and corrections. Time review approval separately from acceptable download. Include low-confidence text, a fast clean case, a stale response, cancellation and a failed queue item. Drop the change if mistakes increase or the routine path slows. A faster review with worse output fails.

**Then.** Qualify each connected operation separately. For Clean, prove masks and ranges, frame parity, audio, duration, cancellation, retry and charge behavior before enabling a provider. Reuse the same review pattern for moments and script changes only if evidence supports it. No model addition or production change is approved by this document.
