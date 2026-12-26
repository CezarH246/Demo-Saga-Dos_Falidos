@tool
class_name VFXMoveHit
extends Resource
## A moment of contact inside a VFXMove: freeze (hit-stop) and camera shake.

@export_range(0.0, 30.0, 0.01, "suffix:s") var time: float = 0.0
@export_range(0.0, 0.5, 0.005, "suffix:s") var freeze: float = 0.06
@export_range(0.0, 1.0, 0.01) var shake: float = 0.3
