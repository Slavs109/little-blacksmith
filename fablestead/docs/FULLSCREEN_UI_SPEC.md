# Full-screen village interface — owner-requested 0.5 pilot
Owner: "The map should take up the whole screen. Update UI". Previous 0.4 actual desktop map viewport approximately 869×306 in 1280×720, surrounded by always-visible dashboard panels. This is a material UI correction, not an art, progression or save rewrite.

## Acceptance criteria
- Map renders under the entire landscape viewport, 1280×720 and 1600×720, and is visible through nearly all unused screen area. Overlay layers are bounded to actual controls and do not intercept empty map space.
- Default world-first view, compact resources, season/time/pause and speed, goal/action shortcut, sturdy building/people/policies/market/goals entry, zoom/center, save/load/new-world/language/settings. Preserve all existing content and actual action logic; the paper-craft skin and resource icons remain.
- Contextual side drawer or overlay opens from actual button/site/resident selection and closes through clear visible control; tapping open tab can toggle it. No invisible input capture when closed. Users can pan/pinch on uncovered map and can inspect a plot without spending.
- Important controls readable and reasonably touch-sized; EN and ES no clipping at both aspect ratios. Existing settings/dilemmas/new-world modal behavior and pause/resume remain. No layout-based gameplay rule changes.
- Use actual screenshots before/after, test viewport coverage and touch interactions, side panel visibility, save/data, normal map movements, dangerous double taps, dialogs and previous regression. Compare draw cost and actual rendered desktop evidence; do not represent it as phone validation.
- Preserve approved isometric art, all 17 private sprite hashes, signer, app ID and existing saved worlds. Keep source and shared contribution on the project-specific branches. Production stage/owner playtest and Android device gates remain mandatory.
