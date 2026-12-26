class_name VFXLibrary
extends RefCounted
## Finds and spawns godot-3d-vfx effects. Effects are maneki-vfx specs (`.vfx.json`), played by the
## bundled maneki-vfx addon. Works without any autoload: everything here is static.
##
## Ids look like "fire/campfire". They resolve to the project's own res://vfx/<id>.vfx.json first,
## then to the bundled library, then to maneki-vfx's examples (prefix "maneki:" to ask for those).

const USER_DIR := "res://vfx"
const LIBRARY_DIR := "res://addons/godot_3d_vfx/library"
const MANEKI_EXAMPLES := "res://addons/maneki_vfx/examples"
const Vfx := preload("res://addons/maneki_vfx/maneki_vfx.gd")

## Options understood on top of maneki-vfx's own (style, seed, loops, hold):
##  "scale": float or Vector3 applied to the player node, "speed": playback rate,
##  "follow_animation": bind the effect to the nearest skeleton's live bones (effects authored on a motion),
##  "drive_camera": let the effect shake the current camera itself (default true).
const OWN_OPTIONS := ["scale", "speed", "follow_animation", "drive_camera", "skeleton"]

static func resolve(effect_id: String) -> String:
	if effect_id.begins_with("res://"):
		return effect_id if FileAccess.file_exists(effect_id) else ""
	if effect_id.begins_with("maneki:"):
		var p := "%s/%s.vfx.json" % [MANEKI_EXAMPLES, effect_id.trim_prefix("maneki:")]
		return p if FileAccess.file_exists(p) else ""
	for dir in [USER_DIR, LIBRARY_DIR]:
		var p := "%s/%s.vfx.json" % [dir, effect_id]
		if FileAccess.file_exists(p):
			return p
	return ""

## Spawns an effect under `parent` at local position `at` (Vector3, Transform3D or null) and returns
## the maneki-vfx player (a Node3D), or null. One-shots free themselves; loops must be freed; sustained
## effects end with release().
static func spawn(effect_id: String, parent: Node, at: Variant = null, options: Dictionary = {}) -> Node:
	var path := resolve(effect_id)
	if path == "":
		push_error("godot-3d-vfx: no effect '%s'.%s" % [effect_id, suggest(effect_id)])
		return null
	var mk := {}
	for k in options:
		if not k in OWN_OPTIONS:
			mk[k] = options[k]
	var player := Vfx.spawn(path, parent, at, mk)
	if player == null:
		return null
	if options.has("speed"):
		player.speed = float(options.speed)
	player.drive_camera = bool(options.get("drive_camera", true))
	if options.has("scale"):
		var s = options.scale
		player.scale = s if s is Vector3 else Vector3.ONE * float(s)
	if options.get("follow_animation", false):
		var sk: Node = options.get("skeleton", null)
		if sk == null:
			sk = VFXAnchor.find_skeleton_upwards(parent)
		if sk:
			player.bind_skeleton(sk)
	return player

## Ends an effect the polite way: sustained effects play their outro, everything else is freed.
static func end(player: Node) -> void:
	if not is_instance_valid(player):
		return
	if player.has_method("is_held") and player.is_held():
		player.release()
	elif player.has_method("is_playing") and player.is_playing() and player.get("autofree"):
		pass # a one-shot that frees itself
	else:
		player.queue_free()

## Every id available: library and project effects (user ids win).
static func list_ids() -> PackedStringArray:
	var ids := {}
	for dir in [LIBRARY_DIR, USER_DIR]:
		_scan(dir, dir, ids)
	var out := PackedStringArray(ids.keys())
	out.sort()
	return out

static func suggest(effect_id: String) -> String:
	var best := ""
	var best_score := 0.0
	for id in list_ids():
		var s := String(id).similarity(effect_id)
		if s > best_score:
			best_score = s
			best = id
	return " Did you mean '%s'?" % best if best_score > 0.4 else ""

static func _scan(root: String, dir: String, out: Dictionary) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".vfx.json"):
			out[dir.path_join(f).trim_prefix(root + "/").trim_suffix(".vfx.json")] = true
	for sub in d.get_directories():
		if not sub.begins_with(".") and sub != "moves" and sub != "motions":
			_scan(root, dir.path_join(sub), out)
