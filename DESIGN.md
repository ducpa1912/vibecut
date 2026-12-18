---
name: VibeCut Classic
description: Desktop video review and reel editing in a local browser.
colors:
  primary: "#e8a266"
  background: "#0b0b0c"
  panel: "#121214"
  raised: "#1c1c1f"
  text: "#f1efe9"
  muted: "#929196"
  range: "#5b8cff"
  playhead: "#a78bfa"
  danger: "#df7d6e"
typography:
  body:
    fontFamily: "ui-sans-serif, -apple-system, BlinkMacSystemFont, Segoe UI, Helvetica, Arial, sans-serif"
    fontSize: "15px"
    lineHeight: 1.45
rounded:
  panel: "18px"
---
# VibeCut Classic

## Overview

The editor looks at a changing picture for extended periods. Use stable, dark surroundings. Keep the image large enough to see a mask edge and its effect on moving detail. This records the existing [Classic stylesheet](static/classic/style.css) and [workspace](static/classic/workspace.css). The [studies](docs/classic/design/assistant/README.md) are proposals.

## Colors

Amber identifies the primary action, focus and active selection. Blue marks time ranges. The violet playhead marks one instant. Pair color with an outline, a label or checked state. Use the body override for dim text (#9a999f). Reserve red for destructive actions and failures.

## Typography

Use system sans for controls and region names, the existing serif for spoken lines, and tabular monospace for times. Keep every visible tick and label at least 11 px. Keep OCR text, filenames and user scripts verbatim when switching interface language.

## Layout

At 1280×800 and 1440×900 the populated Clean workspace fits without page scrolling. Measure the frame from its own stage body. Place the region list beside it and the compact time ranges below. Let long lists scroll internally. Keep the selected row and its time inputs reachable. In a narrow window retain the frame, selected target and primary action before secondary tools.

## Elevation & Depth

Separate the canvas and controls with subtle surface steps. Menus open upward over the timeline. Check clipping with the last row selected.

## Shapes

Use the existing rounded outer panels. Preserve rectangular picture geometry. Selection bounds follow the mask and carry the two controls outside the upper right corner.

## Components

**Frame and list.** Clicking a box selects its row and time range. Clicking a row or pressing Enter seeks half a second before the start, clamped to zero. An outside-cut row explains its state and leaves playback alone. Keep the row mounted for double-click.

**Actions.** Show one primary commitment. A selected region can be unselected or switched between AI and Blur. Selection alone creates no layer. The first drag or resize materializes a scanned box. Keep keyboard focus visible.

**Progress.** Scan, Review, Clean and Render share one state. The Render shortcut calls the reviewed action. Name missing engines and give an available alternative.

## Do's and Don'ts

Show the exact frame under review. Keep the same source coordinates through Cut. Avoid duplicating controls in a permanent assistant rail. Never use an empty error list as proof of picture quality.
