extends Node3D
## Reforco da Matriarca: uma aranha comum desce do teto num fio de teia e assume um slot vazio
## (a batalha tem 3 slots de inimigo; quando um lacaio cai e a Matriarca usa "invocar",
## o sistema de batalha chama descer() com o slot livre).
## Filhos esperados: Fio (MeshInstance3D, BoxMesh de 1 m de altura) e Aranha (AnimatedSprite3D).

signal chegou(slot: Node3D)

@export var altura_teto := 7.0
@export var duracao := 1.6
@export var testar_ao_iniciar := false
@export var slot_teste: NodePath

@onready var fio: MeshInstance3D = $Fio
@onready var aranha: AnimatedSprite3D = $Aranha

func _ready() -> void:
	visible = false
	if testar_ao_iniciar and has_node(slot_teste):
		await get_tree().create_timer(1.0).timeout
		descer(get_node(slot_teste))

## Faz a aranha descer ate o marcador do slot e ficar ali como inimigo.
func descer(slot: Node3D) -> void:
	global_position = slot.global_position
	visible = true
	aranha.play("idle")
	var t := create_tween()
	t.tween_method(_posicionar, altura_teto, 0.0, duracao).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.15)
	# chegou ao chao: o fio se recolhe para cima e some
	t.tween_property(fio, "scale:y", 0.001, 0.35)
	t.tween_callback(func(): fio.visible = false; chegou.emit(slot))

func _posicionar(h: float) -> void:
	aranha.position.y = h + _meia_altura()
	var topo := h + _meia_altura() * 1.6        # o fio sai das costas da aranha
	var comp := maxf(altura_teto - topo, 0.001)
	fio.visible = true
	fio.scale.y = comp
	fio.position.y = topo + comp / 2.0

func _meia_altura() -> float:
	var f := aranha.sprite_frames.get_frame_texture("idle", 0) if aranha.sprite_frames else null
	return (f.get_height() * aranha.pixel_size / 2.0) if f else 0.6
