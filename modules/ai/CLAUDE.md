# modules/ai

Server only, key `brain`. It uses `combat` and `enmity` through duck typing, so it doesn't depend on either module.
- `EnemyBrain`:
  - Aggro: when its threat list is empty, it adds hostiles within `aggro_radius`. It then chases the top-enmity
    target, stopping at 80% of its auto range (with hysteresis).
  - The first ready `ai_rotation` entry wins; entries unlock after `initial_delay` seconds of combat.
  - It won't move while casting, so telegraphs stay put.
  - Leash: enmity resets past 30 m from spawn (`# PROTOTYPE:`).
- `AllyBrain` (`# PROTOTYPE:`): fights the leader's target from behind it, to show off back attacks.
  It uses Arts only inside cancel windows, to show off cancels.

## Recap
- 2026-11-27: Created. Typed `CombatComponent` references were removed to keep the module removable.
