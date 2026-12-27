extends Node3D
## Pedaco de madeira em chamas que se solta de uma casa de tempos em tempos,
## cai girando, solta fagulhas no chao e fica queimando um pouco antes de sumir.
## Filhos esperados: Peca (Node3D visual) e Impacto (GPUParticles3D one_shot).

@export var origens: Array[Vector3] = []
@export var intervalo := Vector2(4.0, 9.0)
@export var chao := 0.05
@export var avanco := 2.0       # quanto a peca anda para a frente da casa enquanto cai
@export var tempo_queimando := 2.5

var _peca: Node3D
var _impacto: GPUParticles3D

func _ready() -> void:
	_peca = $Peca
	_impacto = $Impacto
	_peca.visible = false
	_agendar(randf_range(2.0, 4.0))

func _agendar(espera: float) -> void:
	await get_tree().create_timer(espera).timeout
	_cair()

func _cair() -> void:
	if origens.is_empty():
		return
	var o: Vector3 = origens[randi() % origens.size()]
	var alvo := o + Vector3(randf_range(-0.8, 0.8), 0.0, avanco + randf_range(0.0, 1.0))
	alvo.y = chao
	_peca.global_position = o
	_peca.scale = Vector3.ONE
	_peca.visible = true
	var t := sqrt(2.0 * max(o.y - chao, 0.5) / 9.8)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_peca, "global_position:y", alvo.y + 0.15, t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_peca, "global_position:x", alvo.x, t)
	tw.tween_property(_peca, "global_position:z", alvo.z, t)
	await tw.finished
	_impacto.global_position = alvo + Vector3(0, 0.1, 0)
	_impacto.restart()
	await get_tree().create_timer(tempo_queimando).timeout
	var tw2 := create_tween()
	tw2.tween_property(_peca, "scale", Vector3(0.6, 0.05, 0.6), 0.6)
	await tw2.finished
	_peca.visible = false
	_agendar(randf_range(intervalo.x, intervalo.y))
