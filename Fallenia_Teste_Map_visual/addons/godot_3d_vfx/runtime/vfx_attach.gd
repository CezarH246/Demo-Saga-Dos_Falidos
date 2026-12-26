@tool
@icon("res://addons/godot_3d_vfx/editor/icon_attach.svg")
class_name VFXAttach
extends Node3D
## Puts any effect on any character without code.
## Add it under your character, pick an effect, a bone (logical name like "right_hand", or any real
## bone from the dropdown) and when to fire it. Works with Mixamo, Godot humanoids, creatures, props.

enum Trigger { ON_READY, MANUAL, ON_SIGNAL, ON_ANIMATION }

## Effect id ("fire/burning_hands"), "maneki:<example>" or a res:// path to a .vfx.json.
@export var effect: String = "":
	set(v):
		effect = v
		update_configuration_warnings()
## The character (or any node). Its first Skeleton3D is used for bones.
@export var target_path: NodePath = ^"..":
	set(v):
		target_path = v
		notify_property_list_changed()
## Logical anchor (root, right_hand, left_hand, right_foot, left_foot, head, chest, hips, body,
## weapon_tip) or a real bone name. "body" spreads one copy over the body bones (auras).
@export var bone: StringName = &"root"
@export var bone_map: VFXBoneMap
@export var offset: Vector3 = Vector3.ZERO
@export var rotation_offset_degrees: Vector3 = Vector3.ZERO
## Keep the effect upright (world up) instead of turning with the bone.
@export var keep_upright: bool = false
## Scale the effect by the character's height relative to 1.8 m.
@export var match_target_scale: bool = false
## For effects authored on an animation (maneki-vfx motions/anchors): follow the live skeleton.
@export var follow_animation: bool = false
@export var trigger: Trigger = Trigger.ON_READY
## ON_SIGNAL: node and signal that fire the effect (for example an AnimationPlayer's "animation_started").
@export var signal_source: NodePath
@export var signal_name: StringName = &""
## ON_ANIMATION: fire when this animation starts on the character's AnimationPlayer (partial names ok).
@export var animation_name: StringName = &""
@export_range(0.0, 10.0, 0.01, "suffix:s") var animation_delay: float = 0.0
## Options for the effect: {"style": "toon", "scale": 1.5, "speed": 1.2, "seed": 3, "loops": 2, "hold": 1.5}.
@export var overrides: Dictionary = {}

@export_tool_button("Fire (preview)", "Play") var _tool_fire: Callable = fire
@export_tool_button("Stop", "Stop") var _tool_stop: Callable = stop

var _instances: Array = []

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	match trigger:
		Trigger.ON_READY:
			fire.call_deferred()
		Trigger.ON_SIGNAL:
			var src := get_node_or_null(signal_source)
			if src and signal_name != &"" and src.has_signal(signal_name):
				src.connect(signal_name, func(_a = null, _b = null, _c = null): fire())
			else:
				push_warning("godot-3d-vfx: VFXAttach '%s' cannot connect signal '%s'" % [name, signal_name])
		Trigger.ON_ANIMATION:
			var ap := VFXMovePlayer._find_anim_player(_target())
			if ap:
				ap.animation_started.connect(_on_anim_started)

## Fires the effect (again). Returns the spawned players (several for "body").
func fire() -> Array:
	if VFXLibrary.resolve(effect) == "":
		push_warning("godot-3d-vfx: VFXAttach '%s' has no valid effect ('%s')%s" % [name, effect, VFXLibrary.suggest(effect)])
		return []
	var target := _target()
	var parents: Array = []
	if bone == &"body":
		parents = VFXAnchor.resolve_body(target, bone_map)
	else:
		parents = [VFXAnchor.resolve(target, bone, bone_map)]
	var opts := overrides.duplicate()
	if match_target_scale:
		var h := VFXAnchor.character_height(target)
		if h > 0.0:
			opts["scale"] = float(opts.get("scale", 1.0)) * h / 1.8
	if follow_animation:
		opts["follow_animation"] = true
		opts["skeleton"] = VFXAnchor.find_skeleton(target)
	var spawned := []
	for p in parents:
		if p == null:
			continue
		var fx := VFXLibrary.spawn(effect, p, offset, opts)
		if fx == null:
			continue
		fx.rotation_degrees = rotation_offset_degrees
		if keep_upright:
			fx.top_level = true
			fx.global_position = (p as Node3D).global_transform * offset
		var server := get_tree().root.get_node_or_null(^"VFX") if is_inside_tree() else null
		if server and fx.has_signal("hit_stop"):
			fx.hit_stop.connect(server.hit_stop)
		spawned.append(fx)
		_instances.append(fx)
		fx.tree_exited.connect(func(): _instances.erase(fx))
	return spawned

## Ends what this attach spawned: sustained effects play their outro, loops are removed.
func stop() -> void:
	for fx in _instances.duplicate():
		VFXLibrary.end(fx)

func _process(_d: float) -> void:
	if keep_upright and not Engine.is_editor_hint():
		for fx in _instances:
			if is_instance_valid(fx) and fx.get_parent() is Node3D:
				fx.global_position = (fx.get_parent() as Node3D).global_transform * offset

func _on_anim_started(anim_name: StringName) -> void:
	if animation_name == &"" or String(anim_name).to_lower().contains(String(animation_name).to_lower()):
		if animation_delay > 0.0:
			await get_tree().create_timer(animation_delay).timeout
		fire()

func _target() -> Node:
	var t := get_node_or_null(target_path)
	return t if t else get_parent()

# Bone dropdown with the target skeleton's real bones plus the logical names.
func _validate_property(property: Dictionary) -> void:
	if property.name == "bone":
		var names := PackedStringArray(["root", "body", "right_hand", "left_hand", "right_foot", "left_foot", "head", "chest", "hips", "weapon_tip"])
		var sk := VFXAnchor.find_skeleton(_target()) if is_inside_tree() else null
		if sk:
			for i in sk.get_bone_count():
				names.append(sk.get_bone_name(i))
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = ",".join(names)

func _get_configuration_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if effect == "":
		w.append("Pick an effect id, for example fire/burning_hands.")
	return w
