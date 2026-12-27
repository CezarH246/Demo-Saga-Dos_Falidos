extends Node
## Optional autoload "VFX": spawn effects by id on positions, nodes or bones, hit-stop for your
## characters, camera shake, moves. Effects are maneki-vfx specs; this only adds conveniences and
## nothing in the library needs it.

## Multiplies every camera shake (0 turns it off, for accessibility settings).
var shake_scale := 1.0

var _freezables: Array[WeakRef] = []
var _freeze_left := 0.0
var _frozen: Array = []

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## Spawns an effect.
##  effect: an id ("fire/campfire"), "maneki:<example>" or a res:// path to a .vfx.json.
##  at: a Vector3 (world position), a Transform3D (world), a Node3D (follows it), or a Dictionary
##      {"node": character, "bone": "right_hand", "offset": Vector3, "bone_map": VFXBoneMap}.
##  options: maneki-vfx options (style, seed, loops, hold) plus scale, speed, follow_animation,
##      drive_camera, parent (where a world-position effect goes; default: the current scene),
##      hit_stop (true: the effect's hit_stop events freeze registered nodes; default true).
func spawn(effect: String, at: Variant = Vector3.ZERO, options: Dictionary = {}) -> Node:
	var parent: Node = options.get("parent", null)
	var local: Variant = null
	if at is Dictionary:
		parent = VFXAnchor.resolve(at.get("node"), StringName(at.get("bone", "root")), at.get("bone_map", null))
		local = at.get("offset", Vector3.ZERO)
	elif at is Node3D:
		parent = at
		local = Vector3.ZERO
	if parent == null:
		parent = get_tree().current_scene if get_tree().current_scene else get_tree().root
	var opts := options.duplicate()
	opts.erase("parent")
	var player := VFXLibrary.spawn(effect, parent, local, opts)
	if player == null:
		return null
	if at is Vector3:
		player.global_position = at
	elif at is Transform3D:
		player.global_transform = at
	if options.get("hit_stop", true) and player.has_signal("hit_stop"):
		player.hit_stop.connect(hit_stop)
	return player

## Draws each effect once on a loading screen so its first spawn does not stutter.
func warm_up(effects: Array) -> void:
	for e in effects:
		var path := VFXLibrary.resolve(String(e))
		if path != "":
			VFXLibrary.Vfx.warm_up(path, self)

# --- Game feel -------------------------------------------------------------------------------------

## Registers a character (its AnimationPlayers/AnimationTrees are found) or any node with
## speed_scale, to freeze during hit-stop. Effects hold their own hit-stops; this freezes gameplay.
func register_freezable(node: Node) -> void:
	for n in _freezable_nodes(node):
		var known := false
		for w in _freezables:
			if w.get_ref() == n:
				known = true
		if not known:
			_freezables.append(weakref(n))

## Freezes registered nodes for `duration` seconds. Overlapping hit-stops keep the longest.
## Counted in frame time (not the wall clock), so a slow frame never leaves a character frozen.
func hit_stop(duration: float) -> void:
	if duration <= 0.0:
		return
	_freeze_left = maxf(_freeze_left, duration)
	if _frozen.is_empty():
		_freeze()

func is_frozen() -> bool:
	return _freeze_left > 0.0

func _process(delta: float) -> void:
	if _freeze_left > 0.0:
		_freeze_left -= delta
		if _freeze_left <= 0.0:
			_freeze_left = 0.0
			_unfreeze()

## Adds trauma (0..1) to the active camera's VFXCameraShake (created on demand).
func shake(trauma: float) -> void:
	if shake_scale <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var shaker: VFXCameraShake = null
	for c in cam.get_children():
		if c is VFXCameraShake:
			shaker = c
	if shaker == null:
		shaker = VFXCameraShake.new()
		cam.add_child(shaker)
	shaker.add_trauma(trauma * shake_scale)

## Plays a VFXMove (resource, or an id under moves/) on a character.
func play_move(character: Node3D, move: Variant, overrides: Dictionary = {}) -> VFXMovePlayer:
	var res: VFXMove = move if move is VFXMove else VFXMove.load_id(String(move))
	if res == null:
		return null
	var mp := VFXMovePlayer.new()
	mp.move = res
	mp.character_path = NodePath("..")
	mp.free_after_play = true
	mp.overrides = overrides
	character.add_child(mp)
	mp.play()
	return mp

func _freezable_nodes(node: Node) -> Array:
	var out := []
	if node is AnimationPlayer or node is AnimationTree:
		out.append(node)
	for c in node.get_children():
		out.append_array(_freezable_nodes(c))
	return out

func _freeze() -> void:
	_frozen.clear()
	for w in _freezables:
		var n = w.get_ref()
		if n == null:
			continue
		if n is AnimationTree:
			_frozen.append([n, n.active])
			n.active = false
		elif "speed_scale" in n:
			_frozen.append([n, n.speed_scale])
			n.speed_scale = 0.0

func _unfreeze() -> void:
	for i in range(_frozen.size() - 1, -1, -1):
		var pair = _frozen[i]
		var n = pair[0]
		if is_instance_valid(n):
			if n is AnimationTree:
				n.active = pair[1]
			else:
				n.speed_scale = pair[1]
	_frozen.clear()
