# modules/targeting

- Server: the `set_target {target:int}` handler (-1 clears). It rejects unknown, dead and far (>50 m) targets.
- Local player: `TargetSelector` (key `target_selector`):
  - Tab / R cycles hostiles nearest-first, Shift+Tab / L cycles back.
  - Left click raycasts against layer 2 to pick a target. Esc / ZR clears.
  - Predicts the target locally and draws a yellow ring under the target.

## Recap
- 2026-11-27: Created.
