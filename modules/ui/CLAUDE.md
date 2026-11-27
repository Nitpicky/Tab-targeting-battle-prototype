# modules/ui

`BattleHud` (`# PROTOTYPE:` layout) shows player and party frames, the target frame (target-of-target, cast bar),
a 7-slot hotbar plus swap with cooldown shading, chain pips, a CANCEL prompt, the Special gauge, the weapon line,
an event feed and floating damage numbers. It is read-only and duck-typed, and works on clients from replicated state.

## Recap
- 2026-11-27: Created.
- 2026-11-27: Floating numbers are skipped while the `floating_text` service exists.
