# modules/ — removable gameplay features

Each folder containing a `module.gd` (extends `GameModule`) is a module, discovered by `core/module_loader.gd`.

## Rules
1. A module may use `core/` and `resources/`. It **must not** reference another module's `class_name`.
   Cross-module access goes through `combatant.get_component(&"key")` (duck typing),
   `Services.get_service()`, `EventBus` and `Intents`.
2. A module attaches components in `_on_entity()` and registers intent handlers in `_install()`
   (with a schema!). Authoritative logic runs only when `is_authority()` is true.
3. Deleting the folder must leave the game booting without script errors. To check this, copy the project
   without the folder, then run `--import` and boot the arena headless (done for every module on 2026-11-27).
   `tests/` may reference module classes; the tests are expected to fail when their module is removed.

| Module | Component key / service | Notes |
|---|---|---|
| combat (prio -10) | `combat` | Autos, chain, cancels, Arts, cooldowns, Special, weapon swap. |
| targeting | `target_selector` | Tab/click selection plus the server `set_target` handler. |
| enmity | `enmity` | Threat tables (server). |
| roles | `role` | Role stat mods, passive enmity, aura (tank circle). |
| ai | `brain` | Enemy brain and the PROTOTYPE companion. |
| input | `controller` | Input actions (KBM plus Switch-layout pad) and local movement. |
| camera | — | Orbit camera for the local player. |
| telegraph | — | Ground AoE visuals. |
| ui | — | HUD and floating text. |
| net (prio -20) | service `net` | Transports, replication, validation. |
| steam | service `steam` | Optional GodotSteam transport. |

## Recap
- 2026-11-27: Created the 11 modules and verified each can be removed on its own.
- 2026-11-27: Added the PROTOTYPE modules `animation` (key `puppet`) and `feedback` (services `floating_text`, `feedback_settings`). Both verified removable.
