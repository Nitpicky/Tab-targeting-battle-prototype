# resources/ — generic, reusable data classes

These are building blocks only. Game data lives in `content/`. Every class is a `Resource`, so it can be edited
in the inspector, and shared sub-resources stay stateless (runtime state lives in `CooldownState` etc.).

- `shape/` — `ShapeDef` (circle/cone/line/donut, `contains()`, `to_dict()` for the network) and `ShapeMesh`
  (flat mesh builder). Used by Art AoEs, telegraphs, the tank aura and the target ring.
- `effect/` — `EffectDef` base plus Damage, Heal, Enmity, ApplyStatus and Displace. Applied with an `EffectContext`.
  Add a new effect by subclassing and overriding `apply()`.
- `ability/` — `AbilityDef` (one class for auto steps, Arts, Specials and enemy AoEs), cooldown rules
  (`TimeCooldown`, `AutoChargeCooldown`, `SpecialGaugeCooldown`), `AbilityBonus` plus conditions
  (`PositionalCondition`, `CancelCondition`, `TargetStatusCondition`). A new condition automatically feeds the Special gauge.
- `stats/` — `StatBlock` (property names are the stat names) and `StatModifier` (flat / percent / multiplier).
- `status/` — `StatusDef` (modifiers plus periodic effects).
- `kit/` — `WeaponKitDef`, `ClassKitDef`, `RoleDef`, `CombatantDef`, `AbilityRotationDef` / `RotationEntry`.

## Etiquette
- Resources may reference `core/`, never `modules/`.
- Don't name enums after Godot globals (`Side` clashed with `@GlobalScope.Side`, so it's now `PositionalCondition.Facing`).
- Avoid `range` as a property name; it's `max_range`.

## Recap
- 2026-11-27: Created the full generic resource set.
