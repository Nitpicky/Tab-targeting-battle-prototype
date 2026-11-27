# modules/feedback — PROTOTYPE (throwaway, for testing readability)

**To revert, delete this folder.** The HUD's simple damage numbers come back automatically, because the HUD
only skips them while the `floating_text` service exists.

| Node | What it shows |
|---|---|
| `FloatingText` (service `floating_text`) | Styled numbers: white; crits big, yellow and marked "!"; CANCEL and bonus tags; damage taken red (bigger on you); heals green; status names. Callouts: AUTO/ART CANCEL, bonus names, weapon swaps. Callouts stack, and other players' callouts are smaller and dimmer. |
| `WorldCues` | Your chain pips overhead; a windup ring that fills before the first auto; a gold (AUTO) or cyan (ART) ring pulsing while a cancel window is open; a blue ring when the Special is ready. Enemies: overhead cast bars, "!" when targeting you, a ground aggro line to their target. |
| `ScreenFx` | Camera shake via Camera3D `h_offset`/`v_offset` (no camera-module dependency), and a red edge vignette when you're hurt. |
| `TelegraphOutline` | A bright pulsing edge on every telegraph and a white flash when it resolves. |
| `SfxPlayer` + `SfxBank` | Placeholder sounds generated in code (swing, hit, crit, cancel, bonus, telegraph, boom, special, swap, death, heal), positioned in 3D. |
| `FeedbackSettings` (service `feedback_settings`) | Toggles for shake, flashes, hit-stop, sound, volume, numbers and overhead cues. Read via duck typing. |

## Etiquette
- Feedback is visual and audio only, driven by replicated EventBus events. Never pause the simulation.
- Untyped `Variant` for values pulled from dictionaries that may hold freed nodes.

## Recap
- 2026-11-27: Created. Callouts stack and others' callouts are softened after reviewing rendered key frames.
