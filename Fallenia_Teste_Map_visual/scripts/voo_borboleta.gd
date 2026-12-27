extends AnimatedSprite3D
## Borboleta voando em volta de um ponto: oito irregular, sobe e desce e vira o sprite
## conforme a direcao. O centro e a posicao onde ela foi colocada na cena.

@export var raio := Vector3(1.6, 0.45, 1.0)
@export var velocidade := 0.55
@export var fase := 0.0

var _centro: Vector3
var _t := 0.0

func _ready() -> void:
	_centro = position
	_t = fase
	play(&"voar")
	frame = randi() % 5

func _process(delta: float) -> void:
	_t += delta * velocidade
	var x := sin(_t) * raio.x + sin(_t * 2.7) * raio.x * 0.15
	var y := sin(_t * 2.1) * raio.y + sin(_t * 9.0) * 0.05
	var z := sin(_t * 0.8 + 1.3) * raio.z
	var nova := _centro + Vector3(x, y, z)
	var dx := nova.x - position.x
	if absf(dx) > 0.0005:
		flip_h = dx < 0.0
	position = nova
