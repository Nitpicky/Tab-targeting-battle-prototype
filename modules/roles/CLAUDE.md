# modules/roles

`RoleComponent` (key `role`) applies the class kit's `RoleDef` and re-applies it on `class_kit_changed`.
- Server: permanent stat modifiers (key `role`), passive enmity per second, and an aura. The aura re-applies
  `aura_status` to allies inside `aura_shape` every `aura_interval`. For the tank, that's the Guarded status (×0.7 damage taken) in a 6 m circle.
- All peers: a translucent ring showing the aura.

## Recap
- 2026-11-27: Created (Tank and Attacker roles in content).
