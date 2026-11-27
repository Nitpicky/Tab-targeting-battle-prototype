# modules/input

- `InputSetup` registers every action in code (skipping any that already exist, so the project's InputMap can override them).
- The controller layout is **positional**, using Switch names:
  - X / Y / B (top / left / bottom) = weapon Arts 1–3, A (right) = Special.
  - D-pad Up / Right / Down = class Arts 1–3, D-pad Left = weapon swap.
  - R / L = next / previous target, ZR = clear target, ZL = free.
- Godot's `JOY_BUTTON_*` names follow Xbox positions (A = bottom, B = right, X = left, Y = top).
- Keyboard and mouse: WASD to move; 1 2 3 weapon Arts, R Special, 4 5 6 class Arts, F swap,
  Tab / Shift+Tab targets, Esc clears, F2 toggles the role (`# PROTOTYPE:` debug).
- `PlayerController` (key `controller`) is attached only to the locally owned player.
  - Movement is camera-relative and blocked while rooted or dead. When idle, the player faces the target.
  - Hotbar keys send `use_slot` intents.

## Recap
- 2026-11-27: Created (hotbar on keyboard, two crosses on the pad).
