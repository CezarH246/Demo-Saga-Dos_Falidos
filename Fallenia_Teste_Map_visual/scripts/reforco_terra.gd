extends Node3D
## Reforco da Matriarca que sai da terra (escorpiao de cristal). Quando a Matriarca usa "invocar",
## o sistema de batalha chama emergir() com o slot livre (a batalha tem 3 slots de inimigo).
## Se os SpriteFrames tiverem a animacao "emergir" (feita no PixelLab), ela e usada;
## enquanto nao existir, o sprite sobe de dentro do chao com terra e pedras voando.
## Filhos esperados: Bicho (AnimatedSprite3D), Terra (GPUParticles3D one_shot), Brilho (OmniLight3D).
## Opcional: Emergir (AnimatedSprite3D com a animacao "emergir" do PixelLab, em escala propria);
## toca ela e depois troca para o Bicho no idle (o ultimo quadro ja casa com o idle).

signal chegou(slot: Node3D)

@export var duracao := 1.4
@export var tremor_camera := 0.03
@export var testar_ao_iniciar := false
@export var slot_teste: NodePath

@onready var bicho: AnimatedSprite3D = $Bicho
@onready var terra: GPUParticles3D = $Terra
@onready var brilho: OmniLight3D = $Brilho

var _y_final := 0.0

func _ready() -> void:
	_y_final = bicho.position.y
	visible = false
	if has_node("Emergir"): $Emergir.visible = false
	brilho.light_energy = 0.0
	if testar_ao_iniciar and has_node(slot_teste):
		await get_tree().create_timer(1.0).timeout
		emergir(get_node(slot_teste))

func emergir(slot: Node3D) -> void:
	global_position = slot.global_position
	visible = true
	terra.restart()
	var luz := create_tween()
	luz.tween_property(brilho, "light_energy", 2.2, 0.25)
	luz.tween_property(brilho, "light_energy", 0.0, duracao)
	_tremer()
	var em := get_node_or_null("Emergir") as AnimatedSprite3D
	if em:
		bicho.visible = false
		em.visible = true
		em.frame = 0
		em.play("emergir")
		await em.animation_finished
		em.visible = false
		bicho.visible = true
		bicho.position.y = _y_final
	elif bicho.sprite_frames and bicho.sprite_frames.has_animation("emergir"):
		bicho.position.y = _y_final
		bicho.play("emergir")
		await bicho.animation_finished
	else:
		# provisorio: sobe de dentro do chao (o chao esconde a parte enterrada) com um tremido
		var alt := _altura()
		bicho.play("idle")
		bicho.position.y = _y_final - alt
		var t := create_tween()
		t.tween_interval(0.25)
		t.tween_property(bicho, "position:y", _y_final + 0.15, duracao * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(bicho, "position:y", _y_final, 0.2)
		await t.finished
	bicho.play("idle")
	chegou.emit(slot)

func _altura() -> float:
	var f := bicho.sprite_frames.get_frame_texture("idle", 0) if bicho.sprite_frames else null
	return (f.get_height() * bicho.pixel_size) if f else 2.0

func _tremer() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or tremor_camera <= 0.0:
		return
	var base := cam.position
	for i in 10:
		cam.position = base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * tremor_camera
		await get_tree().create_timer(0.04).timeout
	cam.position = base
