# Classic editor direction approved on 13 December 2026

> yes to all 3, however, i remember i said vibecut classic is universal all machine type system. So the only thing should be enforce locally is ffmpeg since it's better & quicker to run local. This old machine can't run any other local ai llms so it only option for stt, tts, transcript is using online models.

## Product decisions

1. Use [A, guided review](design-demos/final1.png) as the default workspace. Bring [B, detailed comparison](design-demos/final2.png) into review on demand and [C, creative suggestions](design-demos/final3.png) into Moments.
2. Accept instructions across the project. Show editable proposals with the affected source times, preview and undo. The editor approves rendering.
3. Use connected AI by default. Only FFmpeg must execute locally. Local models are optional on machines that can run them. This older Intel Mac requires online STT, transcript generation and TTS. This restriction applies to the machine profile, not every Intel processor.

## Example execution on the older Mac

For “turn this interview into a narrated 30-second reel”, extract audio with local FFmpeg. Send the disclosed audio to the configured speech provider. Reuse its timed transcript when available. Send only the required excerpts for story selection. Show the proposed ranges and narration for approval. Synthesize the approved script online. Assemble, mix and encode locally with FFmpeg.

Before each online operation, show the provider, payload category and potential charge. Missing credentials lead to Setup. A failed provider leaves the draft editable. A local-only preference in conflict with online-only speech makes that task unavailable until the preference changes. Neither the system voice nor a local language model is an automatic substitute.

## Verification before rollout

Exercise each stage with no local AI installed and again with a detected native voice. Verify online requests for speech, transcript generation and voice previews, zero local speech invocations and local FFmpeg output. Test a missing key, timeout, explicit offline conflict and a previously saved native preference. Confirm that an existing transcript can be read and edited without a new provider request.

This records product direction. The [founder Clean acceptance](../../testing/clean-video-acceptance.md) remains open. Provider implementation follows that gate under the [delivery workflow](../../../../workflows/classic-two-machine.md).
