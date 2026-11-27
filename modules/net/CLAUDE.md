# modules/net

`NetService` (service `net`) handles host/join/leave through named transports (`enet` built in), and `Replication` handles the traffic.

## Security model (the host is authoritative)
- Only two RPCs are callable by clients: `_rpc_intent` and `_rpc_move`. Everything else is `authority`-only.
- Intents: a Dictionary of at most 8 keys, a token-bucket rate limit (20 burst, 10/s), and then core `Intents`
  checks the schema and resolves the actor from the sender's peer id.
- Moves: type and finiteness checks, rejected while rooted or dead, a speed check
  (speed × dt × 1.5 + 0.75 m), and collision-checked `move_and_collide`. On violation the server sends a correction.
- `server_relay = false` and `allow_object_decoding = false`. Spawn defs must pass `ContentPaths.is_safe()`.
- Snapshots run at 15 Hz, unreliable_ordered, in chunks under ~1000 bytes (the MTU). Whitelisted events go out reliable.

## Not done yet (future)
- Client-side prediction and reconciliation for Arts (clients currently wait about one RTT for the root).
- Interest management, delta compression, authority over lag compensation.

## Recap
- 2026-11-27: Created. Snapshots are chunked after an MTU warning.
- 2026-11-27: Now also forwards `ability_resolved` and `action_interrupted`, so animations sync on clients.
