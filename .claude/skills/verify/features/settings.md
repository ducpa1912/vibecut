# Settings

Settings shows local engine status, translation selection, model slots, optional packs, storage,
version information and the FFmpeg source offer.

## Sub-features

- `settings-open` opens Settings from the gear, engine status or a **Set up** button.
- `settings-engine` shows Engine, Vision, Speech, AI fill, Voices and Rewrite.
- `settings-translation` switches engines and requires a folder for the custom engine.
- `settings-packs` lists pack availability and Download or Remove.
- `settings-storage` shows the data root, storage totals, version and FFmpeg source offer.

## How to get to it (user POV)

Use the top-right Settings gear, `.toolbar-settings[data-action="settings"]`. It opens
`dialog.modal[aria-label="Settings"]`.

## Driving it with drive.mjs

Preconditions:

- Doctor passes. Use a fresh root without installed packs. No footage is needed.

- **Open.** Click `.toolbar-settings`, wait for `dialog.modal[aria-label="Settings"][open]`,
  and read its `h2` for `Settings`.
- **Engine and slots.** Read `.settings-grid section:first-child` for the six engine rows.
  Count `.settings-models [data-model-slot] .model-slot-status` for the three slot rows.
  Read `.settings-models` to check that the rows and **Your fill model** read `None`.
- **Storage.** Use `api GET /api/settings` and expect `storage.scratch: true`. Read the first
  row with `.settings-grid section:last-child .kv` and expect `Data root` with
  `<scratch root>` in the driver's text output. Check that `[data-action="ffmpeg-source"]`
  is present.
- **Packs.** Read `.pack-list` for `CPU fill engine` and `Speech pack · non-Apple languages`.
  Confirm `installed: false` for each in `api GET /api/packs`. Leave the Download controls idle.
- **Translation.** Run `node "$D" type '#translation-engine' custom` and read `#toast`
  immediately for `Choose a model folder first.`. Wait for
  `#translation-engine:has(option[value="auto"]:checked)`. Count one
  `#translation-path:disabled`. The API still shows
  `translation.engine: "auto"`.
- **Close.** Save the open Settings screenshot, click the dialog's
  `[data-action="close-modal"]`, and count zero open dialogs.

## Gotchas

Speech shows its selected provider or `Auto`. Vision, AI fill, voice count and Rewrite depend on
the local environment. The native folder picker requires the Mac app. Avoid entering machine
paths or service URLs into the browser fallback prompts.

## Welcome and Settings smoke check

Run from the checkout root with the dependencies listed in [Verify DuckSuite](../SKILL.md)
and no active verification run.

```sh
python3 .claude/skills/verify/smoke-settings.py
```

The script launches its own scratch run, runs doctor, captures Welcome, checks the Settings engine
rows and scratch data root, and exercises the missing translation folder message. It closes
Settings, cleans up the run, and checks that `welcome.png`, `settings-translation-refused.png`
and `steps.log` remain. On success it prints the evidence directory. This smoke check needs no
media.
