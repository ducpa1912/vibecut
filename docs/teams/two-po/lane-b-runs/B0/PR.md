# Grade one clip independently of the whole cut

Draft for lb/b0-clip-scope → ducksuite. Candidate is uncommitted.

## Why

A creator can change the look of one shot while surrounding clips keep the cut's default. Back to whole cut restores inheritance.

## Review order

1. Read duckcore/edits.py and tests/test_clip_scope.py together. Check override precedence, removing an override, and loading older edits.
2. Follow the selected clip through main.py and render.py. Check cube reuse for equivalent grades and segment cache invalidation when one clip changes.
3. In static/duck/app.js and app.css, check the scope control, timeline marker and which clip supplies the preview and filmstrip grade.

## Evidence and remaining risk

Independent tester logs record 5 focused passes and 23 scoped passes, both with exit 0. The frozen candidate digest starts with `732510a4ed6c`. Full-suite verdict, approved-footage comparison across preview, tile and export, and the 10% performance gate remain open. Founder interaction review is deferred.

## Dispatcher handoff

Keep the admitted tester on the frozen candidate. Verify the suite exit status and JUnit counts, record failures and release the shared slot when the process exits. Schedule the three-clip comparison and performance run against the same input and baseline. Record the verdict, evidence paths, remaining TODOs and next owner before rollover. Bring B0 to Astra for sign-off before B1.
