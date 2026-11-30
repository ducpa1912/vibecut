# Welcome and Import

Welcome lists local projects and offers **Choose Video**, a drop zone, the latest render and the
render queue. A successful import opens the project's Check route.

## Sub-features

- `welcome-empty` shows the welcome headline and an empty project list.
- `welcome-projects` lists the imported project and can reopen it.
- `import-choose` runs the browser file input's change handler.
- `import-errors` reports an invalid or unreadable video.

## How to get to it (user POV)

Open Welcome. Choose Video is inside `[data-dropzone]`. The browser input is `#file-input`.
The project row uses `[data-action="open-project"]`.

## Driving it with drive.mjs

Preconditions:

- Doctor passes. Set `DUCK_VERIFY_MEDIA` to the path of an explicitly approved MP4, MOV or M4V
  outside the DuckSuite app container. Run the empty-state check either way.

- **Empty state.** Run `node "$D" goto welcome`, then wait for `[data-dropzone]`. Read
  `.dropzone h1` for `One long video in.` and `.project-list` for `No projects yet.`. Count
  `.project-name` and expect zero.
- **Import.** Run `node "$D" upload '#file-input' "$DUCK_VERIFY_MEDIA"`. Poll `node "$D" route`
  for `project/<id>/check`. The editor may open after Check starts finding scenes. Either project
  route identifies the imported project. Read `api GET /api/projects` and expect one row with
  that ID and the supplied clip's byte count.
- **Reopen.** Go to Welcome and wait for `.project-list [data-action="open-project"]`. Count one
  project row. Click it and confirm that the route points to the same project.
- **Invalid input.** On a fresh run, point `DUCK_VERIFY_MEDIA` at an approved, readable file
  with a supported extension and invalid video contents. Upload it into `#file-input`, then
  read `#toast.is-bad` and confirm that the project list is still empty. Skip this check when
  no suitable invalid fixture is available.

## Gotchas

The project list exists on Welcome. After import, wait on the route and the project API. Keep
native Choose Video and Finder drop coverage separate from the browser file input.
