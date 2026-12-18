# Platform capabilities

VibeCut is not a “local only” product. Local AI is a capability of the machine,
not a promise of the brand.

## Classic routing policy · 13 December 2026

For Classic, apply the [product policy](../../PRODUCT.md#provider-routing-policy) before consulting the availability examples below. FFmpeg is the sole mandatory local processing engine. The editor must support a machine with zero local AI engines.

| Operation | Founder’s older Intel Mac | Other supported machines |
|---|---|---|
| STT and transcript generation | Online only | Online by default, local optional |
| TTS and voice synthesis | Online only, including previews | Online by default, local optional |
| Other AI | Prefer qualified online routes | Prefer qualified online routes |
| FFmpeg assembly and encoding | Local | Local |

Determine eligibility per operation and machine profile. Hardware detection alone cannot select a route. A saved local speech preference on the older Mac must surface a configuration conflict before dispatch. Never silently switch an explicitly local request to a paid provider. Show the actual route and availability per task. A stored API key alone proves neither readiness nor use.

## Capability matrix

These examples describe possible engines across VibeCut products. Classic routing takes precedence over engine availability.

| Capability | macOS Apple Silicon | macOS Intel | Windows / Linux |
|---|---|---|---|
| STT / transcript | Native on-device where available | Native where available; cloud otherwise | Native where installed; cloud otherwise |
| TTS / voice | Native on-device where available | Native where available; cloud otherwise | Native where installed; cloud otherwise |
| Vision / text scan | Native on-device | Native where available; otherwise center crop / no text | Native where available; otherwise center crop / no text |
| Translation / rewrite | Native or cloud route | Native or cloud route | Cloud route |
| Render / ffmpeg | Local | Local | Local |
| File storage | Local | Local | Local |

“Local only” is a mode that can be offered on a Mac with the required native
engines. It is not the default claim for Intel Macs, Windows or Linux.

## UI labels for general capability reporting

Use capability-aware labels, not a universal “Local by default”:

- **On-device AI** — every AI capability is native and no cloud key is saved.
- **Cloud AI** — no native AI is available; a cloud route or saved key is present.
- **Mixed AI** — some capabilities are native and some use cloud or a saved key.

The label must have a tooltip or nearby detail that names the capabilities.
Do not say “local” when a cloud route can run.

## Setup examples for a native-capable machine

Setup shows one row per capability:

```text
STT / transcript   Native · Whisper on this Mac
TTS / voice        Cloud · ElevenLabs
Vision / text      Native · Apple Vision
Translation        Cloud · OpenCode Go
```

A missing native engine is not an error; it falls back to a configured cloud
route, or shows “not configured” with the Setup action.

## Copy rules

- Prefer “on this Mac” over “local” when the capability is Apple-only.
- Prefer “cloud” over “online” when naming a provider route.
- Do not promise “no cloud” on a platform that uses cloud AI.
- Do not promise “local only” in the hero, footer, pill or founder script
  unless the build is running in that mode.

## Tests

Add a capability snapshot to the server health/settings payload and test these
profiles:

- Classic on the older Intel Mac with a detected system voice. Verify online-only STT, transcript and TTS, including missing credentials, timeout and explicit offline conflicts. No native fallback.
- Classic with only FFmpeg and configured cloud AI on each OS. Exercise speech, transcript generation and local export without installing models.

- Apple Silicon with native STT/TTS/vision.
- Intel Mac with native vision and `say`, cloud Kokoro or another TTS route.
- Windows/Linux with cloud AI and local render.
- No cloud keys configured.
