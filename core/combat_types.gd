class_name CombatTypes
extends RefCounted
## Enums shared by resources and modules (kept in core so resources never
## depend on a module).

enum CancelType { NONE, AUTO, ART }

## Hotbar slots. KBM: 1,2,3,R,4,5,6. Controller (Switch layout): X,Y,B,A,Up,Right,Down.
enum Slot { WEAPON_1, WEAPON_2, WEAPON_3, SPECIAL, CLASS_1, CLASS_2, CLASS_3 }

const SLOT_COUNT := 7
