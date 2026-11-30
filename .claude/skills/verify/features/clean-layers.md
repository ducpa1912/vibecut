# Clean layers

Clean finds on-screen text and turns each line into a layer (fill, blur or off). The user can
remove a layer for good, and Check doesn't bring it back. Clicking a drawn box on the video selects
its layer.

## Sub-features

- `clean-list` lists layers per scene, with fill, blur and off actions.
- `clean-remove` (Remove layer) deletes a layer after one confirmation. It stays gone after re-check.
- `clean-box-select` (clicking inside a drawn box) selects that layer, and the smallest box wins on an overlap.
- `clean-brush` paints a manual layer, which can also be removed.

## How to get to it (user POV)

- Project → **Clean** tab, or the Clean inspector on the Edit screen (`data-action="inspector-tab"`).
- The layer rows (`data-action="select-layer"`) and the **Remove layer** button (`data-action="clean-remove"`).

## Driving it with drive.mjs

Import a clip with on-screen text and wait for `check.state` to be `done`. Open
`project/<id>/clean`, click `[data-action="clean-all"]` and wait for
`dialog.clean-all-modal[open]`. Click `[data-action="clean-all-confirm"]` in that dialog and
check the edit's `clean` array with `api GET /api/projects/<id>/edits/<edit>`. If the final plan
contains zero layers, record the footage check as blocked.

- **List.** Select a Layered scene with `.clean-scene:has(.chip.green)`. Click
  `[data-action="toggle-layers"]` if the list offers **Show all**. Count
  `[data-action="select-layer"]` in the scene and record the edit's global `clean` count.
- **Box select.** Before deleting a layer, use a scene with two or more layers. Click
  `[data-action="play-source"]` and pause using
  `[data-inline-player] ~ [data-player-bar] [data-action="player-play"]` while the desired
  box is on screen. The player scrubber `.inline-player .player-scrub` accepts 0–1000 across the
  video. Wait for `[data-detect-overlay] .detect-box[data-layer="<layer>"]` for a layer that
  differs from the active row, then click that same selector. Verify
  `[data-action="select-layer"][data-layer="<layer>"].is-active` and the matching
  `[data-action="clean-remove"][data-layer="<layer>"]`. If boxes overlap at the clicked point,
  expect the smallest box under the pointer to win. Close the player with
  `[data-action="close-inline-player"]`.
- **Remove.** Select the target row by its `data-layer`. Use
  `node "$D" click '[data-action="clean-remove"][data-layer="<layer>"]' accept` to answer
  the browser confirmation. Read `#toast` for
  `Layer removed. Its text comes back on the next render.` Check that both counts drop by one,
  the edit's `clean` array loses that ID, and `removed_clean` contains it.
- **Stays gone.** Click `[data-action="recheck-scene"]` in the inspector
  (**Re-check & re-apply**) and wait for `Clean re-checked and re-applied.`. If the scene has
  no remaining layers, use Clean all again. Read the edit and verify the ID is still absent
  from `clean` and present in `removed_clean`.
- **Evidence.** Save before and after screenshots, the selected edit fields and the removal toast.

## Gotchas

- Use a fresh scratch edit for removal. A span shared with another layer re-fills on the next
  render.
- Painting a brush stroke needs a pointer gesture. Record that check separately.
