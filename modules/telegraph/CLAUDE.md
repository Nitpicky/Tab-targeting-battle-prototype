# modules/telegraph

Visual only. It listens to `telegraph_started` / `telegraph_resolved`, which are replicated to clients, and draws a
`TelegraphDecal`: a faint full shape plus a fill that grows until the hit, then flashes. Hit detection happens in
the combat module using the same `ShapeDef`, so what you see is what hits.

## Recap
- 2026-11-27: Created (circle, cone, line, donut).
- 2026-11-27: Dictionary lookups typed as Variant (freed-decal crash fix).
