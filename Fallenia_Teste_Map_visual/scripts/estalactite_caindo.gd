extends Node3D
## Pedaco de estalactite que se solta do teto de tempos em tempos, cai, espirra agua
## e abre uma onda. Os filhos esperados: Pedra (Node3D visual), Respingo (GPUParticles3D one_shot)
## e Onda (MeshInstance3D com ondulacao_agua.gdshader).

@export var altura_queda := 11.0
@export var intervalo := Vector2(5.0, 11.0)
@export var area := Vector2(9.0, 5.0)    # meia-largura em x e z onde pode cair
@export var nivel_agua := 0.05
@export var tremor_camera := 0.06

var _pedra: Node3D
var _respingo: GPUParticles3D
var _onda: MeshInstance3D
var _centro: Vector3

func _ready() -> void:
	_centro = position
	_pedra = $Pedra
	_respingo = $Respingo
	_onda = $Onda
	_pedra.visible = false
	_agendar(randf_range(1.5, 4.0))

func _agendar(espera: float) -> void:
	await get_tree().create_timer(espera).timeout
	_cair()

func _cair() -> void:
	var alvo := _centro + Vector3(randf_range(-area.x, area.x), 0.0, randf_range(-area.y, area.y))
	alvo.y = nivel_agua
	_pedra.global_position = alvo + Vector3(0, altura_queda, 0)
	_pedra.rotation = Vector3(PI, randf() * TAU, 0)
	_pedra.visible = true
	var tw := create_tween()
	tw.tween_property(_pedra, "global_position:y", alvo.y + 0.1, sqrt(2.0 * altura_queda / 9.8)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	_pedra.visible = false
	_respingo.global_position = alvo
	_respingo.restart()
	_onda.global_position = alvo + Vector3(0, 0.03, 0)
	var mat := _onda.get_active_material(0) as ShaderMaterial
	var tw2 := create_tween()
	tw2.tween_method(func(v: float): mat.set_shader_parameter("progresso", v), 0.0, 1.0, 1.6)
	_tremer()
	_agendar(randf_range(intervalo.x, intervalo.y))

func _tremer() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or tremor_camera <= 0.0:
		return
	var base := cam.position
	for i in 6:
		cam.position = base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * tremor_camera * (1.0 - i / 6.0)
		await get_tree().create_timer(0.035).timeout
	cam.position = base
