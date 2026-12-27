extends Node3D
## Lasca de cristal que se solta do teto da geoda de tempos em tempos, cai, estilhaca no chao
## com um clarao roxo e treme a camera de leve. Filhos esperados: Cristal (Node3D visual),
## Estilhacos (GPUParticles3D one_shot) e Clarao (OmniLight3D).

@export var altura_queda := 10.0
@export var intervalo := Vector2(6.0, 12.0)
@export var area := Vector2(8.0, 4.0)     # meia-largura em x e z onde pode cair
@export var energia_clarao := 3.0
@export var tremor_camera := 0.04

var _cristal: Node3D
var _estilhacos: GPUParticles3D
var _clarao: OmniLight3D
var _centro: Vector3

func _ready() -> void:
	_centro = position
	_cristal = $Cristal
	_estilhacos = $Estilhacos
	_clarao = $Clarao
	_cristal.visible = false
	_clarao.light_energy = 0.0
	_agendar(randf_range(2.0, 5.0))

func _agendar(espera: float) -> void:
	await get_tree().create_timer(espera).timeout
	_cair()

func _cair() -> void:
	var alvo := _centro + Vector3(randf_range(-area.x, area.x), 0.0, randf_range(-area.y, area.y))
	alvo.y = 0.0
	_cristal.global_position = alvo + Vector3(0, altura_queda, 0)
	_cristal.rotation = Vector3(PI + randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
	_cristal.visible = true
	var tw := create_tween().set_parallel()
	tw.tween_property(_cristal, "global_position:y", alvo.y + 0.2, sqrt(2.0 * altura_queda / 9.8)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_cristal, "rotation:y", _cristal.rotation.y + randf_range(1.0, 3.0), sqrt(2.0 * altura_queda / 9.8))
	await tw.finished
	_cristal.visible = false
	_estilhacos.global_position = alvo + Vector3(0, 0.2, 0)
	_estilhacos.restart()
	_clarao.global_position = alvo + Vector3(0, 0.8, 0)
	var tw2 := create_tween()
	tw2.tween_property(_clarao, "light_energy", energia_clarao, 0.06)
	tw2.tween_property(_clarao, "light_energy", 0.0, 0.7).set_ease(Tween.EASE_OUT)
	_tremer()
	_agendar(randf_range(intervalo.x, intervalo.y))

func _tremer() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or tremor_camera <= 0.0:
		return
	var base := cam.position
	for i in 5:
		cam.position = base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * tremor_camera * (1.0 - i / 5.0)
		await get_tree().create_timer(0.035).timeout
	cam.position = base
