class_name PersonagemExploracao
extends CharacterBody3D
## Personagem andando no mapa de exploração HD-2D (8 direções).
## Cena: scenes/personagens/exploracao/cezar_exploracao.tscn
##   Cezar (CharacterBody3D)
##   ├─ Sprite  (AnimatedSprite3D em pé, virado para a câmera)
##   ├─ Sombra
##   └─ Colisao
## Animações: parado_<direção> e andando_<direção>, com direção = sul,
## sudeste, leste, nordeste, norte, noroeste, oeste, sudoeste.
## O chão é o plano X/Z: "norte" é -Z (para o fundo da tela). Setas ou WASD.

## Ordem das direções a partir do leste, girando no sentido horário (vista de cima).
const DIRECOES := ["leste", "sudeste", "sul", "sudoeste", "oeste", "noroeste", "norte", "nordeste"]

## Velocidade de caminhada (unidades do mundo por segundo).
@export var velocidade: float = 2.4
## Pode ser controlado pelo jogador (desligue para NPCs).
@export var controlavel: bool = true

var direcao: String = "sul"

@onready var sprite: AnimatedSprite3D = $Sprite


func _ready() -> void:
	sprite.play("parado_" + direcao)


func _physics_process(_delta: float) -> void:
	var entrada := _ler_entrada() if controlavel else Vector2.ZERO
	velocity = Vector3(entrada.x, 0.0, entrada.y) * velocidade
	move_and_slide()
	if entrada != Vector2.ZERO:
		direcao = direcao_de(entrada)
		_tocar("andando_" + direcao)
	else:
		_tocar("parado_" + direcao)


## Converte um vetor do chão (x, z) em uma das 8 direções.
static func direcao_de(vetor: Vector2) -> String:
	var setor := wrapi(int(round(vetor.angle() / (PI / 4.0))), 0, 8)
	return DIRECOES[setor]


func _ler_entrada() -> Vector2:
	var v := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	if v == Vector2.ZERO:
		v = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		).normalized()
	return v


func _tocar(anim: String) -> void:
	if sprite.animation != anim and sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
