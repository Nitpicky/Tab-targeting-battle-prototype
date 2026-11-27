# modules/combat

`CombatComponent` (key `combat`) holds the server-authoritative battle loop for one combatant. On clients it only mirrors the replicated state that the UI reads.

## Architecture
- Actions: an `ActionState` (ability, auto or not, elapsed time, resolved, target, frozen origin and forward, cancel type).
  The timeline is cast → resolve (effects applied, cancel window opens) → recovery → end. Arts set `action_locked`.
- Auto loop: if you're moving, the auto is interrupted and the chain and windup reset. Otherwise, with no action
  running and a hostile target in range, the windup counts up. Once it reaches `weapon.auto_windup`, the current
  chain step starts. The chain index advances (and wraps) on each auto resolve.
- `try_use_ability()` checks whether a cancel window is open. With no window, the chain resets to 0. It then
  interrupts the current action (autos, or an Art inside its own ART window), spends the cooldown, emits
  `cancel_performed` and begins the action.
- Payload: for each target, bonuses are evaluated and damage is multiplied by the cancel multiplier × the bonus
  multipliers. SELF-recipient effects run once. Each triggered bonus adds its `special_charge`.
- Slots: 0–2 weapon Arts, 3 Special, 4–6 class Arts (`CombatTypes.Slot`). The weapon swap is a separate intent.
- Intents: `use_slot {slot:int}` and `swap_weapon {}`.

## Etiquette
- Read-only query methods (`slot_progress`, `cast_progress`, `open_cancel_type`, ...) must work on both server and client.
- Keep tuning in resources (`WeaponKitDef`, `AbilityDef`). Only global constants go here.

## Recap
- 2026-11-27: Created: XC3 autos with windup, looping chains, AUTO/ART cancels that keep the chain, rooting, all 3 cooldown rules, the shared Special gauge, and Torna-style weapon swap (10 s, resets the chain).
- 2026-11-27: Emits `action_interrupted`; `windup_ratio()` added and replicated as `wu` for windup cues.
