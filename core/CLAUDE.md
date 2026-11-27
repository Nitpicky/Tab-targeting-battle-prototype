# core/ — the only thing everything may depend on

Keep this folder small. If something only one feature needs ends up here, it belongs in a module instead.

| File | Role |
|---|---|
| `services.gd` (autoload `Services`) | Soft service registry; `get_service(&"net")` returns null if the module is gone. |
| `event_bus.gd` (autoload `EventBus`) | Gameplay signals with network-safe payloads (ids, StringNames, Dictionaries). |
| `entity_registry.gd` (autoload `Entities`) | Live combatants, id allocation, `world_root`, `sim_time` (the sim clock), `rng`. |
| `intent_bus.gd` (autoload `Intents`) | Input → simulation. Handlers register with a schema; checks ownership and schema. |
| `module_loader.gd` (autoload `ModuleLoader`) | Discovers `res://modules/*/module.gd`, installs them, forwards entity registration. |
| `game_module.gd` | Base class for modules (`priority`, `_install`, `_on_entity`). |
| `combatant.gd` | Shared entity: team, owner peer, stats, statuses, HP, target, root flag, components, net state. |
| `stats.gd`, `status_container.gd` | Runtime stat sheet (keyed modifiers) and active statuses. |
| `net_transport.gd` | Transport interface (ENet in net, Steam in steam). |
| `combat_types.gd`, `content_paths.gd` | Shared enums; whitelist for resource paths received over the net. |

## Etiquette
- Authority checks use `multiplayer.is_server()` (also true offline).
- Use `Entities.sim_time`, never wall-clock time, for gameplay timing (tests run with `--fixed-fps`).
- Server-driven moves go through `teleport()` / `displace()` so they don't count as player movement.

## Recap
- 2026-11-27: Created. `NetTransport` moved here from modules/net so Steam doesn't depend on net.
- 2026-11-27: `fallback_body` (static capsule) can be hidden by visual modules; `body_height()`; new `action_interrupted` event.
