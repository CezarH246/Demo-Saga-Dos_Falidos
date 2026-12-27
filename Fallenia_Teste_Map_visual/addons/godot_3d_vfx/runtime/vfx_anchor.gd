class_name VFXAnchor
extends RefCounted
## Finds where an effect should live on a character: a bone (through a BoneAttachment3D created on
## demand), or the node itself when there is no skeleton or the anchor is "root".

## Returns a Node3D to parent the effect to.
static func resolve(target: Node, anchor: StringName, bone_map: VFXBoneMap = null) -> Node3D:
	if target == null:
		push_error("godot-3d-vfx: anchor target is null")
		return null
	var node3d := target as Node3D
	# "root" is the character itself: its feet on the ground, turning with it (use "hips" for the pelvis).
	if anchor == &"" or anchor == &"root":
		return node3d if node3d else target.get_parent() as Node3D
	var skeleton := target as Skeleton3D if target is Skeleton3D else find_skeleton(target)
	if skeleton == null:
		if anchor != &"root":
			push_warning("godot-3d-vfx: %s has no Skeleton3D; '%s' falls back to the node itself" % [target.name, anchor])
		return node3d
	var idx := VFXBoneMap.find_bone_in(skeleton, anchor, bone_map)
	if idx < 0:
		push_warning("godot-3d-vfx: no bone for '%s' in %s. Use a real bone name or add it to a VFXBoneMap. Bones: %s" % [anchor, skeleton.name, _bone_names(skeleton)])
		return node3d if node3d else skeleton
	return attachment_for(skeleton, idx)

## Reuses or creates a BoneAttachment3D for a bone.
static func attachment_for(skeleton: Skeleton3D, bone_idx: int) -> BoneAttachment3D:
	var bone_name := skeleton.get_bone_name(bone_idx)
	for c in skeleton.get_children():
		if c is BoneAttachment3D and c.bone_name == bone_name and c.has_meta(&"vfx_anchor"):
			return c
	var att := BoneAttachment3D.new()
	att.name = "VFXAnchor_" + bone_name.validate_node_name()
	att.bone_name = bone_name
	att.set_meta(&"vfx_anchor", true)
	skeleton.add_child(att)
	return att

## Attachments for every bone in "body" (auras): returns an Array[Node3D].
static func resolve_body(target: Node, bone_map: VFXBoneMap = null) -> Array:
	var skeleton := find_skeleton(target)
	var out := []
	if skeleton == null:
		out.append(target)
		return out
	for b in VFXBoneMap.body_list(bone_map):
		var idx := VFXBoneMap.find_bone_in(skeleton, StringName(b), bone_map)
		if idx >= 0:
			out.append(attachment_for(skeleton, idx))
	return out

## The skeleton a node lives under (walking up from a BoneAttachment3D or any child of a character).
static func find_skeleton_upwards(node: Node) -> Skeleton3D:
	var n := node
	while n:
		if n is Skeleton3D:
			return n
		if n is BoneAttachment3D and n.get_parent() is Skeleton3D:
			return n.get_parent()
		n = n.get_parent()
	return null

static func find_skeleton(node: Node) -> Skeleton3D:
	if node == null:
		return null
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var s := find_skeleton(c)
		if s:
			return s
	return null

## Height of a character in metres (skeleton rest pose bounds), for match_target_scale.
static func character_height(target: Node) -> float:
	var skeleton := find_skeleton(target)
	if skeleton == null or skeleton.get_bone_count() == 0:
		return 0.0
	var lo := INF
	var hi := -INF
	for i in skeleton.get_bone_count():
		var y := (skeleton.global_transform * skeleton.get_bone_global_rest(i)).origin.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return hi - lo

static func _bone_names(skeleton: Skeleton3D) -> String:
	var names := []
	for i in mini(skeleton.get_bone_count(), 40):
		names.append(skeleton.get_bone_name(i))
	return ", ".join(names)
