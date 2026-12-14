class_name Efeito3D
extends AnimatedSprite3D
## Um efeito visual da batalha (golpe, magia, projétil) com uma luz colorida
## que ilumina o cenário enquanto toca. Cena: scenes/efeitos/efeito.tscn.
## As animações ficam em data/sprites/efeitos.tres.

@onready var luz: OmniLight3D = $Luz


## Cor da luz pelo dono do efeito (prefixo do nome da animação).
static func cor_da_luz(nome: StringName) -> Color:
	var texto := String(nome)
	if texto.begins_with("cezar"):
		return Color(0.45, 1.0, 0.45)
	if texto.begins_with("guilherme"):
		return Color(0.72, 0.45, 1.0)
	if texto.begins_with("lucas"):
		return Color(0.55, 0.85, 1.0)
	if texto.begins_with("inimigo"):
		return Color(1.0, 0.5, 0.4)
	return Color(1.0, 0.9, 0.7)


func iniciar(nome: StringName, velocidade: float) -> void:
	speed_scale = velocidade
	luz.light_color = cor_da_luz(nome)
	play(nome)


## Clarão: a luz acende rápido e apaga devagar ao longo da duração (em segundos reais).
func clarao(duracao: float) -> void:
	var total := maxf(duracao, 0.2)
	var tween := luz.create_tween()
	tween.tween_property(luz, "light_energy", 3.5, total * 0.2)
	tween.tween_property(luz, "light_energy", 0.0, total * 0.8)


## Luz constante (projéteis voando).
func luz_fixa(energia: float = 2.0) -> void:
	luz.light_energy = energia
