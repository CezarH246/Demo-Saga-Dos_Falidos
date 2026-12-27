@tool
class_name VFXMove
extends Resource
## A whole attack: a character animation plus effects at set times, hits with hit-stop and shake.
## Works with any character that has an AnimationPlayer (or AnimationTree) and, for anchored
## effects, a Skeleton3D. Effects are ids of maneki-vfx specs. Play it with VFXMovePlayer or
## VFX.play_move(character, move).

@export var move_id: String = ""
@export_multiline var description: String = ""
## Animation to play on the character ("" = do not touch the animation, only spawn effects).
@export var animation: StringName = &""
## Seconds of the animation to skip at the start.
@export_range(0.0, 10.0, 0.01, "suffix:s") var animation_start: float = 0.0
@export_range(0.1, 4.0, 0.01) var animation_speed: float = 1.0
## Animation to return to afterwards ("" = leave it).
@export var return_animation: StringName = &""
@export var events: Array[VFXMoveEvent] = []
@export var hits: Array[VFXMoveHit] = []

func length() -> float:
	var l := 0.0
	for e in events:
		l = maxf(l, e.time)
	for h in hits:
		l = maxf(l, h.time + h.freeze)
	return l

## Loads a move by id from res://vfx/moves/ or the library's moves/.
static func load_id(move_id: String) -> VFXMove:
	for dir in [VFXLibrary.USER_DIR + "/moves", VFXLibrary.LIBRARY_DIR + "/moves"]:
		var p := "%s/%s.tres" % [dir, move_id]
		if ResourceLoader.exists(p):
			return load(p)
	push_error("godot-3d-vfx: no move '%s'" % move_id)
	return null
