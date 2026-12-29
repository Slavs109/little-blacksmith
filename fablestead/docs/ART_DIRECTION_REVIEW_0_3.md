# Fablestead 0.3 — independent visual diagnosis and 0.4 look-development brief

Evidence: exact 0.3 prototype, matched 1280×720 native desktop Godot 4.8 / Compatibility rendered idle, walk and work-arrival frames. Not an Android screenshot. At 68% zoom, cottages are ~47px high, residents ~18–23px; black/olive labels reduce overlaps but still obscure some art.

## Direction
**The Little Illustrated Village:** hand-cut paper layers, ink-and-pigment storybook buildings, warm parchment and muted woodland. Keep original isometric silhouettes and projection. Avoid glossy 3D, semi-chibi reinterpretations, pixel-art redesign and feature-count-driven clutter. Palette: warm sage and olive grass, sage shadows, faded golden paths with pale worn shoulders, amber windows, blue roof accent, dusk slate; frost uses pale gray-green. Visual storytelling comes from real village progress: occupied plots and production sites become focal points, not fake functional scenery. Maintain readable labels, touch controls, accessibility, performance and deterministic save state.

## Evidence-backed weaknesses / targets
| Priority | Observed problem | Reversible pilot acceptance |
|---|---|---|
| P1 | Uniform hard tiled checkerboard and flat edges make world read as a board of stickers. | Broad organic meadow tonal patches, subdued grid, cut-paper terrain edge, restrained shadows — no simulated terrain rule or changed hit target. |
| P1 | Straight solid tan roads lack depth, paths and trees repeated. Bare settlement edges. | Coherent worn paths with shoulders, variation and clustered scenery around open ground; protect actual plots and occupants; don't imply added production. |
| P1 | Buildings and citizens tiny and clustered at actual camera; some edge structures cropped. | Match camera to prior for comparison, improve visual hierarchy and selected focus, retain pan/pinch and touch. No enlarged art that occludes controls. |
| P2 | Static repeated paper-cut silhouettes and limited scene texture; no new approved golden model. | Retain 14 existing private originals. Pilot only coherent original studio props with provenance and alpha, or native fallback. No batch replacement without owner sample approval. |
| P2 | Generic rectangular dashboard and heavy label footprint. | Cohesive parchment/ink/brass UI, intentional resource hierarchy, spacing and selection. Preserve stable controls and text. |
| P2 | Seasons are color swaps; flat ambience. | Subtle season-aware environmental accents without excessive motion, effects or fake mechanics. |
| P1 release blocker | No installed Android visual/thermal/frame-time evidence and no human prototype approval. | Desktop compares are explicitly provisional; after user plays, seek proper vertical-slice approval and exact APK device tests. |

Golden scene: same prior motion fixture (seed7 grown village, idle/walk/arrival) at 1280×720, plus founding/upgrade/dilemma and 1600×720 where available. Require independent keep/revert review, same camera/location/input, only bounded native rendering improvements. Baseline 0.3 motion draws 215–220, not physical FPS; track draw changes honestly. Model/animation production remains later-stage, no claims of new rig/mesh unless actual.
