@tool
extends Sprite3D
## Pano de fundo da arena: usa só a faixa de cima de uma pintura (céu,
## montanhas, castelo) como um painel no fim do campo. Ajuste no Inspetor.

## Quanto da altura da imagem usar, de cima para baixo (0.32 = 32%).
@export_range(0.05, 1.0, 0.01) var faixa_superior: float = 0.32:
	set(valor):
		faixa_superior = valor
		_ajustar()


func _ready() -> void:
	texture_changed.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	if texture == null:
		return
	var largura := float(texture.get_width())
	var altura_regiao := float(texture.get_height()) * faixa_superior
	region_enabled = true
	region_rect = Rect2(0.0, 0.0, largura, altura_regiao)
	# A base do painel encosta no chão.
	offset = Vector2(0.0, altura_regiao * 0.5)
