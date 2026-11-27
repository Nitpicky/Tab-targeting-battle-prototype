# modules/animation — PROTOTYPE (throwaway, for testing readability)

The whole module is a placeholder until the real animation vision is implemented.
**To revert, delete this folder**: combatants fall back to the static core capsule (`Combatant.fallback_body`).

- `Puppet` (component key `puppet`, on every combatant, every peer) is a primitive rig:
  Root (lift, death topple, hit jolt) > Hip (lean, twist, squash) > torso, head, nose, and Shoulder (arm, reach) holding the weapon meshes.
  - Weapon meshes are built per weapon kit id: sword, bow, golem fists, scrapling claws, plus a generic stick for anything else.
- It is driven only by EventBus events (`ability_started`, `ability_resolved`, `action_interrupted`, `damage_dealt`,
  death and respawn), so clients animate the same way as the host. It never changes game state.
- Gameplay timing is in charge. The windup pose is reached exactly at `cast_time`, the strike snaps in within 0.08 s,
  and the pose eases back to rest over `recovery`. `ability_resolved` re-syncs the strike to the server's hit moment.
- Idle: breathing. Moving: a bob plus arm swing. With a hostile target and standing still: the weapon rises with `windup_ratio()` (the auto-attack tell).
- Hits: a white flash, a flinch and a jolt away from the attacker, plus a **visual-only** hit-stop
  (0.06 s, 0.1 s on crits) that freezes the puppet, not the simulation.
- Enemies glow orange while winding up attacks, stronger for telegraphed casts.
- `AnimStyles`: 10 styles (slash, backhand, overhead, thrust, spin, shoot, cast, slam, buff, claw), chosen per
  ability id from `OVERRIDES` or guessed from the ability's data. It respects the `feedback_settings` service
  toggles (`hitstop`, `flashes`) if that service exists.

## Recap
- 2026-11-27: Created as a throwaway procedural puppet.
