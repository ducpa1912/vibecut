# DuckSuite verification map

Run the lifecycle and dependency checks in [Verify DuckSuite](../SKILL.md) before using a recipe.
Define `D=.claude/skills/verify/drive.mjs` from the checkout root. Run each command as
`node "$D" <step> …`.

Start footage journeys with [Welcome and Import](./welcome-and-import.md). Read project IDs from
`api GET /api/projects` and edit IDs from `api GET /api/projects/<project>/edits`. Replace angle
brackets with the returned scratch IDs. Wait for the UI handle or stored value named in the
recipe after each asynchronous action.

Capture the visible result and relevant stored fields. Use screenshots only with non-sensitive
fixtures. Include the feature and step in each screenshot label. Mark footage checks blocked if
the required fixture is unavailable. Record native paths as untested.

- [Settings](./settings.md) covers engine rows, translation selection, model slot affordances,
  packs and storage, with an automated Welcome and Settings smoke check. No footage required.
- [Welcome and Import](./welcome-and-import.md) covers the empty state and the browser file input.
  Pass the approved clip path in `DUCK_VERIFY_MEDIA`.
- [Edit timeline](./edit-timeline.md) covers the filmstrip, split, blade, keyboard reorder and
  silence removal. Use a clip with suitable duration and audio.
- [Clean layers](./clean-layers.md) covers detected layer selection, removal and re-application.
  Use a clip with detectable text.
- [Colour looks and LUTs](./grade-colour.md) covers the look catalog, colour controls, LUT import
  and grade cube metadata. The catalog requires no footage.
