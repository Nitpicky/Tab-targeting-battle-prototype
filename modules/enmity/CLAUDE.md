# modules/enmity

`EnmityTable` (key `enmity`, server only) is added to combatants whose `def.uses_enmity_table` is set.
- Damage taken adds threat = amount × attacker `enmity_gen_mult`.
- A heal on someone already on the list gives the healer 0.5 × the heal amount as threat.
- `EventBus.enmity_generated` covers both cases: a specific target, or -1 for "every enemy already fighting me" (the tank passive).
- The duck-typed API used by AI is `top_target()`, `add_threat()`, `get_threat()`, `has_entries()` and `clear()`.
  The table clears on the owner's death and drops entries for dead entities.

## Recap
- 2026-11-27: Created.
