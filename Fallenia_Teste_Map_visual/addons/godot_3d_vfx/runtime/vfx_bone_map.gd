@tool
class_name VFXBoneMap
extends Resource
## Maps logical anchor names (right_hand, body, weapon_tip...) to real bone names.
## The built-in table covers Mixamo, Godot's SkeletonProfileHumanoid and common rigs; make your own
## VFXBoneMap for creatures, robots or weapons and give it to VFXAttach / VFX.spawn.

## Logical name -> candidate bone names, tried in order.
@export var aliases: Dictionary = {}
## Bones that make up "body" for auras (logical names or real names).
@export var body_bones: PackedStringArray = []

const BUILTIN := {
	&"root": ["mixamorig:Hips", "Hips", "Root", "root", "pelvis", "Pelvis"],
	&"hips": ["mixamorig:Hips", "Hips", "pelvis", "Pelvis", "hip"],
	&"chest": ["mixamorig:Spine2", "UpperChest", "Chest", "mixamorig:Spine1", "spine_03", "Spine2", "chest", "spine.003"],
	&"head": ["mixamorig:Head", "Head", "head"],
	&"right_hand": ["mixamorig:RightHand", "RightHand", "hand_r", "Hand_R", "R_Hand", "hand.R", "RightHand_end"],
	&"left_hand": ["mixamorig:LeftHand", "LeftHand", "hand_l", "Hand_L", "L_Hand", "hand.L"],
	&"right_foot": ["mixamorig:RightFoot", "RightFoot", "foot_r", "Foot_R", "R_Foot", "foot.R"],
	&"left_foot": ["mixamorig:LeftFoot", "LeftFoot", "foot_l", "Foot_L", "L_Foot", "foot.L"],
	&"right_forearm": ["mixamorig:RightForeArm", "RightLowerArm", "lowerarm_r", "forearm.R"],
	&"left_forearm": ["mixamorig:LeftForeArm", "LeftLowerArm", "lowerarm_l", "forearm.L"],
	&"weapon_tip": ["weapon_tip", "WeaponTip", "mixamorig:RightHandIndex4", "mixamorig:RightHandMiddle4", "RightIndexDistal"],
}
const BUILTIN_BODY := [&"chest", &"hips", &"head", &"right_hand", &"left_hand", &"right_foot", &"left_foot", &"right_forearm", &"left_forearm"]

## Returns the bone index for a logical or real name, or -1.
func find_bone(skeleton: Skeleton3D, bone_name: StringName) -> int:
	return VFXBoneMap.find_bone_in(skeleton, bone_name, self)

static func find_bone_in(skeleton: Skeleton3D, bone_name: StringName, map: VFXBoneMap = null) -> int:
	if skeleton == null:
		return -1
	var direct := skeleton.find_bone(bone_name)
	if direct >= 0:
		return direct
	var candidates: Array = []
	if map and map.aliases.has(bone_name):
		candidates.append_array(map.aliases[bone_name])
	if BUILTIN.has(bone_name):
		candidates.append_array(BUILTIN[bone_name])
	for c in candidates:
		var i := skeleton.find_bone(c)
		if i < 0 and String(c).contains(":"):
			# Godot's FBX/glTF import turns "mixamorig:Hips" into "mixamorig_Hips".
			i = skeleton.find_bone(String(c).replace(":", "_"))
		if i >= 0:
			return i
	# Last resort: case-insensitive, prefix-agnostic match ("Armature_RightHand", "rig:hand_r").
	var want := String(bone_name).to_lower().replace("_", "")
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i).to_lower().replace("_", "")
		if n.ends_with(want):
			return i
	return -1

static func body_list(map: VFXBoneMap = null) -> Array:
	if map and not map.body_bones.is_empty():
		return Array(map.body_bones)
	return BUILTIN_BODY
