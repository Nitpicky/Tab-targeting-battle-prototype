# scenes/

- `arena/arena.tscn` + `arena_director.gd`: the main scene.
  - Builds the `# PROTOTYPE:` floor, walls, light and a fallback camera, and sets `Entities.world_root`.
  - Starts the session from the command line (`--host`, `--join=`, `--port=`, `--steam-host`, `--steam-join=`), offline by default.
  - On the server it spawns the golem, 2 scraplings, the local player and a companion, plus one player (Striker) per joining peer.
  - Owns the `# PROTOTYPE:` `switch_role` intent (F2): toggles Tank and Attacker, and the companion takes the other role.

## Recap
- 2026-11-27: Created.
