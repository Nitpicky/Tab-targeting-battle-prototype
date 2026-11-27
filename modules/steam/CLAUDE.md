# modules/steam (optional)

The `SteamTransport` uses GodotSteam lobbies plus `SteamMultiplayerPeer` on App ID **480 (Spacewar)**.
It registers itself as transport `steam` only if the `Steam` singleton and the `SteamMultiplayerPeer` class exist,
and it never names GodotSteam types, so the project parses without the extension.

## Status: UNVERIFIED
- I could not check GodotSteam support for Godot 4.7.2 or its current API: the project moved to Codeberg, and
  godotsteam.com and codeberg.org were unreachable from the cloud session. The calls used are from memory of the
  GodotSteam 4.x API: `steamInitEx`, `createLobby`, `joinLobby`, `setLobbyData`, `requestLobbyList`,
  `getLobbyOwner`, `run_callbacks`, the signals `lobby_created`, `lobby_joined`, `lobby_match_list` and
  `join_requested`, and `SteamMultiplayerPeer.create_host(0)` / `create_client(owner_id, 0)`.
- It is never run by the smoke test, because the cloud has no Steam client. Test it locally with Steam running.
- App 480 is shared by everyone, so lobbies are tagged `tab_target_proto=v1` and searches filter on that tag.

## Install (local)
Put the GodotSteam GDExtension build for your Godot version in `addons/godotsteam/` (gitignored), keep
`steam_appid.txt` (480) in the project root, and run Steam. Then:
`godot --path . -- --steam-host` and `godot --path . -- --steam-join=<lobby id>`.

## Recap
- 2026-11-27: Created as an optional, unverified transport.
