@tool
class_name VFXMovePlayer
extends Node
## Plays a VFXMove on a character without code: add it as a child of the character, pick the move,
## and call play() (or tick "play_on_ready", or connect a signal to play()).

signal move_hit(index: int)
signal move_finished

@export var move: VFXMove
## The character root (needs an AnimationPlayer or AnimationTree somewhere inside).
@export var character_path: NodePath = ^".."
## Optional: a specific AnimationPlayer (otherwise the first one found under the character).
@export var animation_player_path: NodePath
@export var bone_map: VFXBoneMap
@export var play_on_ready: bool = false
@export var overrides: Dictionary = {}

var free_after_play := false
var _running := false
var _spawned: Array = []

@export_tool_button("Play move", "Play") var _tool_play: Callable = play

func _ready() -> void:
	if play_on_ready and not Engine.is_editor_hint():
		play()

func play() -> void:
	if move == null:
		push_warning("godot-3d-vfx: VFXMovePlayer has no move")
		return
	var character := get_node_or_null(character_path) as Node3D
	if character == null:
		push_error("godot-3d-vfx: VFXMovePlayer character_path is invalid")
		return
	_running = true
	var anim := _find_anim_player(character)
	var server := get_tree().root.get_node_or_null(^"VFX")
	if server:
		server.register_freezable(character)
	if anim and move.animation != &"":
		var anim_name := _find_animation(anim, move.animation)
		if anim_name != &"":
			anim.play(anim_name, 0.1, move.animation_speed)
			if move.animation_start > 0.0:
				anim.seek(move.animation_start, true)
		else:
			push_warning("godot-3d-vfx: animation '%s' not found. Available: %s" % [move.animation, anim.get_animation_list()])
	# Schedule events and hits on the animation clock (respects hit-stop since we poll the clock).
	var timeline := []
	for e in move.events:
		timeline.append({"t": e.time, "event": e})
	for i in move.hits.size():
		timeline.append({"t": move.hits[i].time, "hit": i})
	timeline.sort_custom(func(a, b): return a.t < b.t)
	var clock := 0.0
	for item in timeline:
		while clock < item.t and _running:
			await get_tree().process_frame
			var spd := 0.0 if (server and server.is_frozen()) else move.animation_speed
			clock += get_process_delta_time() * spd
		if not _running:
			return
		if item.has("event"):
			_spawn_event(character, item.event)
		else:
			var h: VFXMoveHit = move.hits[item.hit]
			move_hit.emit(item.hit)
			if server:
				if h.shake > 0.0:
					server.shake(h.shake)
				if h.freeze > 0.0:
					server.hit_stop(h.freeze)
	# let anything still running end
	var end_t := move.length() + 0.25
	while clock < end_t and _running:
		await get_tree().process_frame
		clock += get_process_delta_time()
	for fx in _spawned:
		if is_instance_valid(fx) and not fx.get("autofree"):
			VFXLibrary.end(fx)
	_spawned.clear()
	if anim and move.return_animation != &"":
		var back := _find_animation(anim, move.return_animation)
		if back != &"":
			anim.play(back, 0.25)
	_running = false
	move_finished.emit()
	if free_after_play:
		queue_free()

func cancel() -> void:
	_running = false
	for fx in _spawned:
		VFXLibrary.end(fx)
	_spawned.clear()

func _spawn_event(character: Node3D, e: VFXMoveEvent) -> void:
	var opts := e.overrides.duplicate()
	opts.merge(overrides, true)
	var fx: Node = null
	match e.target:
		VFXMoveEvent.Target.ANCHOR:
			var parent := VFXAnchor.resolve(character, e.anchor, bone_map)
			fx = VFXLibrary.spawn(e.effect, parent, e.offset, opts)
		VFXMoveEvent.Target.WORLD_AT_ANCHOR:
			var at := VFXAnchor.resolve(character, e.anchor, bone_map)
			fx = VFXLibrary.spawn(e.effect, character.get_parent(), at.global_transform * e.offset, opts)
			if fx:
				fx.global_rotation.y = character.global_rotation.y
		VFXMoveEvent.Target.FORWARD_POINT:
			var fwd := character.global_basis.z.normalized()
			var pos := character.global_position + fwd * e.forward_distance + e.offset
			fx = VFXLibrary.spawn(e.effect, character.get_parent(), pos, opts)
			if fx:
				fx.global_rotation.y = character.global_rotation.y
	if fx == null:
		push_error("godot-3d-vfx: move '%s' could not spawn '%s'" % [move.move_id, e.effect])
		return
	var server := get_tree().root.get_node_or_null(^"VFX")
	if server and fx.has_signal("hit_stop"):
		fx.hit_stop.connect(server.hit_stop)
	_spawned.append(fx)
	if e.stop_after > 0.0:
		var ref := weakref(fx)
		get_tree().create_timer(e.stop_after).timeout.connect(func():
			var f = ref.get_ref()
			if f:
				VFXLibrary.end(f))

static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var a := _find_anim_player(c)
		if a:
			return a
	return null

## Accepts "Attack", "library/Attack" or a case-insensitive partial match.
static func _find_animation(anim: AnimationPlayer, wanted: StringName) -> StringName:
	if anim.has_animation(wanted):
		return wanted
	var w := String(wanted).to_lower()
	for a in anim.get_animation_list():
		var s := String(a).to_lower()
		if s == w or s.get_slice("/", s.get_slice_count("/") - 1) == w:
			return a
	for a in anim.get_animation_list():
		if String(a).to_lower().contains(w):
			return a
	return &""
