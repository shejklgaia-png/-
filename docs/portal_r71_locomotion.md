# Portal R71 — native gameplay locomotion

Source: Create_Tool commit 843fe681670b3c353aee472bebdaac6f975b7224,
docs/previews/motion/birdleg/r71.html (blob eff9bd85571b2a56a345e3ad1143c48828736454).
R37 underlying provider and R71 patches, standard bank and shared rigid-leg solver
from that same commit. Source: https://shejklgaia-png.github.io/Create_Tool/previews/motion/birdleg/r71.html

- Standard A: 24 directions, 32 phases, four speed levels (0.75, 2.03125, 4.0625, 6.5 m/s).
- Bird C: 24 directions, 32 phases, three directional reference speed ratios (0.5, 1.0, 1.6).
- 19 joints, signed 16-bit quaternion components, three signed 16-bit millimetre root offsets; 158 bytes/frame. Speed-major, direction-major, phase-major. Source poses are converted into local gameplay joint rotations.
- Source bake applies speed adaptation, R51 bird lateral hop, R52 articulation, R71 standard low-speed swing/rear corrections and the source rigid-leg solver. Finite sample counts A 3072 / C 2304; source solver reported knee-axis error zero, thigh-twist residual below 2e-16 and no negative minimum sole height. These are source bake diagnostics, not native runtime results.
- Native runtime interpolates cyclic phase, direction and speed, clamps outside the sampled range, and blends to WAIT at low speed. Native V107 start/stop, foot placement, target following and equipment attachment/hinge correction remain active. R71 turn threshold/cap/timing and rear cadence are ported. Bird directional speed envelope is relative to equipment forward speed, including the portal's additional lateral 85% factor.
- The original HTML's frame-history ankle cap and dynamic transition solver are not reproduced exactly; no browser, Godot runtime or Android validation is asserted. Native meshes/attachments and sampled interpolation can differ from the portal. Verify visually before declaring motion parity.
- B/D and other leg types retain existing paths; non-locomotion clips, equipment parameters and boss animation are not modified.
