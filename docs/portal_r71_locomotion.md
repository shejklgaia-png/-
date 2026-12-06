# R71 portal corrections — native gameplay recovery

Original source: Create_Tool commit 843fe681670b3c353aee472bebdaac6f975b7224, docs/previews/motion/birdleg/r71.html. The earlier full-body bake in PR #1856 was rejected by the user after a prototype-like regression. Its exact on-device cause has not been established. Restore the pre-#1856 native V116 controller byte-for-byte and preserve the existing rig, authored BirdLeg tracks, scene, equipment and attachment/grounding paths. Remove the three new preview bank scripts from the game project; original commit retains historical data.

Selected native corrections only:
- A: R71 bounded transverse-axis ankle heading, low-speed sole clearance reduction, and restrained rear ankle rail adjustment. Existing native IK, hinge constraints, transition control and actual equipped sole measurement retained.
- C: R46 lateral speed factor (85% at pure side input, relative to equipped forward speed), R51 lateral support/recovery timing as a bounded additive ankle-target correction, using native bird joints and native solver. Existing upper body and authored forward/back poses retained; this is not an exact R71 full-body replay.
- No change to B/D, combat, guard, boost, step, startup scene, save, camera, or equipment data. No new preloaded script or data bank.
- Native runtime, editor import, Android display and exact motion parity are not verified. No CI or tests executed per project policy. Device regression still requires user observation; do not claim confirmed resolution from GitHub alone.
