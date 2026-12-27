class_name VFXCameraShake
extends Node
## Trauma-based camera shake. Add as a child of a Camera3D (VFX.shake() does it for you).
## Offset = max_offset * trauma^2 * noise; trauma decays over time.

@export_range(0.0, 1.0, 0.01) var max_offset := 0.18
@export_range(0.0, 20.0, 0.1, "suffix:deg") var max_roll := 3.0
@export_range(0.1, 5.0, 0.01) var decay := 1.6
@export_range(1.0, 60.0, 0.5) var frequency := 22.0

var trauma := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _applied_offset := Vector3.ZERO
var _applied_roll := 0.0

func _ready() -> void:
	_noise.seed = 7
	_noise.frequency = 1.0
	process_mode = Node.PROCESS_MODE_ALWAYS

func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func _process(delta: float) -> void:
	var cam := get_parent() as Camera3D
	if cam == null:
		return
	# undo last frame's offset so the camera's own movement is preserved
	cam.h_offset -= _applied_offset.x
	cam.v_offset -= _applied_offset.y
	cam.rotation.z -= _applied_roll
	_applied_offset = Vector3.ZERO
	_applied_roll = 0.0
	if trauma <= 0.0:
		return
	_t += delta * frequency
	var k := trauma * trauma
	_applied_offset = Vector3(_noise.get_noise_2d(_t, 0.0), _noise.get_noise_2d(0.0, _t), 0.0) * max_offset * k
	_applied_roll = deg_to_rad(max_roll) * k * _noise.get_noise_2d(_t, _t)
	cam.h_offset += _applied_offset.x
	cam.v_offset += _applied_offset.y
	cam.rotation.z += _applied_roll
	trauma = maxf(trauma - decay * delta, 0.0)
