# Plan: cloud detect, cut and render

Status: proposal, 2026-10-28. Target machine: Intel i5-7360U, macOS 13.7. Nothing here is built yet.

## Goal

Run scene detection, scene reading (text, faces, subject, crop) and the final
render off the machine. The Mac only uploads the source once, shows the UI and
downloads the finished reel. The local path stays as a fallback for capable
machines.

## What the smoke test measured

40 s 1080p test clip, ffmpeg 9.0.2 (conda-forge), VideoToolbox encoder:

| Stage (`analysis.timings`) | Observed |
| --- | --- |
| Scan (ffmpeg scene pass) | ~10 s |
| Reading frames (Apple Vision, `bin/vision_probe`) | ~35 s, the slowest stage |
| Crop tracking | ~10 s |
| 15 s final render (5 beats) | ~10 s |

For a 20–60 min source, scan and render grow linearly with length and the
Vision read grows with the number of deep-read scenes. **Step 0 is to run one
real long source and read `analysis.timings`** so we move the stages that hurt,
not guess.

## Where the cloud plugs in

`pipeline.analyze_source` already runs in stages with clean seams:

| Stage | Today (local) | Cloud replacement |
| --- | --- | --- |
| Source | file on disk | upload once to object storage (R2/S3), keep a presigned URL |
| `scan_scenes` | ffmpeg `select=gt(scene)` pass | same ffmpeg filter run remotely (Rendi), or Google Video Intelligence `SHOT_CHANGE_DETECTION` |
| `extract_audio` + `audio_features` | ffmpeg → WAV → numpy | remote ffmpeg writes a 16 kHz mono WAV/`astats`; download the small file |
| `extract_thumbs` + `probe_images` (Vision) | ffmpeg stills + Swift Vision | remote ffmpeg writes stills; **Gemini via OpenRouter** reads them (text, faces, subject box) |
| Crop tracking | stills + Vision per beat | Gemini returns subject boxes per still; or Cloudinary `g_auto` crop at render time |
| STT | already cloud (Groq → Deepgram) | unchanged; feed it the remote WAV URL |
| Scoring, plans, hook | Python, cheap | stays local |
| `render.py` segments + mux | local ffmpeg | the same ffmpeg commands run remotely, inputs as URLs |

## Options compared

| Need | Option | Fit | Cost (published, 2026) | Catch |
| --- | --- | --- | --- | --- |
| Run our ffmpeg remotely | **Rendi** (FFmpeg as a service) | Best: `render.py` and `scan_scenes` already build ffmpeg commands; swap file paths for URLs | ~$25/mo for ~400 GB, 16 vCPU | Inputs must be URLs; per-command time cap (10 min on entry plan); caption/text PNGs must be uploaded too |
| Shot boundaries | Google Video Intelligence | Accurate shot cuts, simple JSON | First 1,000 min/month free, then ~$0.05/min | Needs a GCP project and a GCS bucket for long files |
| Scene reading, hook, crop subject | **Gemini through OpenRouter** (key already in Setup) | Reads frames or the whole video with timestamps; one key | Per-token; Flash-Lite is cheap | Timestamps are 1 fps by default; use it for meaning and boxes, not frame-exact cuts |
| Render from a JSON timeline | Shotstack | Mature API, fast | ~$0.20–0.40 per rendered minute | Means rewriting the renderer (captions, layers, FX) to its JSON |
| Crop/trim/splice by URL | Cloudinary | AI `g_auto` 9:16 crop is strong | Most expensive per GB, credit system | Weak for layered captions and text FX |
| Templates | Creatomate | Template editor | From ~$41–54/mo, credits | Not a match for per-beat programmatic cuts |

## Recommendation

Three services, one new key each, and most of the code reused:

1. **Storage: Cloudflare R2** (S3 API, no egress fees). Upload the source once,
   with resumable multipart upload. URL imports skip the Mac entirely: yt-dlp
   runs remotely, or the URL goes straight to the processor.
2. **Compute: Rendi** for every ffmpeg step: scene scan, audio extract,
   stills, segment encode, mux. Same filters, same caching keys; outputs land
   in R2.
3. **Understanding: Gemini on OpenRouter** for the Vision stage (OCR text,
   faces, subject/crop boxes, junk-frame checks) from the remote stills. Google
   Video Intelligence stays an optional add-on if shot accuracy needs it.

The Mac keeps scoring, plans, the editor UI and a low-res proxy for preview
(made remotely, streamed from R2).

## Build steps

0. Measure: run one real long source locally and save `analysis.timings` and
   the render time.
1. `media_backend` setting (`local` | `cloud`) and an `RemoteMedia` interface:
   `put(path) -> url`, `run(ffmpeg_args, inputs, outputs) -> urls`, `get(url, path)`.
   Local implementation wraps today's `subprocess` calls, so nothing changes by
   default.
2. R2 client (presigned PUT/GET, multipart) and a source upload step in
   Import, with progress and resume.
3. Rendi adapter for `RemoteMedia.run`; move `scan_scenes`, `extract_audio`,
   `extract_thumbs` and `extract_tracking_frames` onto it.
4. Gemini Vision adapter that returns the same per-image record shape as
   `vision.probe_images`, so `_apply_scene_read` and `attach_crop_paths` are
   unchanged.
5. Remote render: run `render._segment` and the mux through `RemoteMedia`;
   upload caption/layer PNGs first; download only the final MP4 and poster.
6. Setup: R2 + Rendi keys, a "Process in the cloud" switch, cost estimate per
   job from source minutes.
7. Tests with fake adapters (same pattern as the TTS/STT tests); one opt-in
   live test behind an env flag.

## Open questions

- Source sizes and lengths you expect (sets upload time, Rendi plan and the
  10-minute command cap; long sources may need chunked scans).
- Upload speed on this machine's network: a 2 GB source at 20 Mbit/s up is
  about 15 minutes, which may dominate everything else. A URL import that never
  touches the Mac avoids it.
- Rights and privacy: footage leaves the machine. Setup should say so, and the
  rights lock should still apply before upload.
- Whether Gemini crop boxes are good enough, or Cloudinary `g_auto` should do
  the crop at render time.
