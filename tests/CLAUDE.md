# tests/ — must pass before review

`GODOT=/path/to/godot-4.7.2 tests/run_smoke.sh` runs, in order:
1. `--import` (builds the class cache)
2. `compile_check.tscn`, which loads every script
3. `smoke/smoke_test.tscn`, 19 scripted fights run with `--fixed-fps 60`
4. `net/net_smoke.tscn`, an ENet loopback test with 2 processes (server + client)

It fails on any `SCRIPT ERROR` or parse error in any log.

- The gameplay smoke covers: shapes, cooldown rules, module discovery, targeting, autos (windup, looping chain),
  movement reset, AUTO cancel (chain kept, damage ×1.25×1.3, bonus, Special), plain Art reset, ART cancel,
  positional bonus and Special, auto-charge Arts, weapon swap (kit, cooldown, shared gauge, stowed cooldowns),
  rooting and displacement, telegraph hit and dodge (all 4 shapes), enmity and tank, the tank circle, death and
  respawn, intent validation and rate limiting, and a full 22 s arena battle.
- The net smoke covers: world replication, the client not being authoritative, teleport-hack correction, garbage
  intents, the intent target path, weapon swap replication, damage from client autos, and the snapshot overriding
  client tampering.
- **Not covered**: Steam (no Steam client in the cloud), real rendering and input devices.

## Etiquette
- `--script` mode does not resolve autoload names. Run tools and tests as scenes.
- Use `Entities.sim_time` and physics frames in the gameplay test, and real timers in the net test.

## Recap
- 2026-11-27: Created. A mutation check (breaking chain preservation) correctly fails the smoke test.
- 2026-11-27: Added `test_animation_and_feedback` (PROTOTYPE, skips if those modules are absent; delete it with them).
