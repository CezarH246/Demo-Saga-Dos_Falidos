@tool
class_name VFXMoveEvent
extends Resource
## One effect inside a VFXMove.

enum Target { ANCHOR, FORWARD_POINT, WORLD_AT_ANCHOR }

## Seconds after the move starts (animation time, before hit-stops).
@export_range(0.0, 30.0, 0.01, "suffix:s") var time: float = 0.0
## Effect id ("fire/fireball"), "maneki:<example>" or a res:// path to a .vfx.json.
@export var effect: String = ""
## Logical anchor (right_hand, body, root...) or a real bone name.
@export var anchor: StringName = &"root"
@export var offset: Vector3 = Vector3.ZERO
## ANCHOR: the effect follows the bone. WORLD_AT_ANCHOR: it spawns where the bone is and stays.
## FORWARD_POINT: it spawns `forward_distance` metres in front of the character, on the ground.
@export var target: Target = Target.ANCHOR
@export_range(0.0, 30.0, 0.01, "suffix:m") var forward_distance: float = 3.0
## Options for the effect: maneki-vfx's (style, seed, loops, hold) plus scale, speed, follow_animation.
@export var overrides: Dictionary = {}
## Seconds after which a looping effect is stopped (0 = when the move ends).
@export_range(0.0, 30.0, 0.01, "suffix:s") var stop_after: float = 0.0
