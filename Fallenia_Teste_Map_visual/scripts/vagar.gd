extends AnimatedSprite3D
## Bicho vagando em volta de um ponto (caranguejo na borda da poca, peixe dentro dela):
## oito irregular no plano do chao, pausas curtas e o sprite virado para onde anda.

@export var animacao := &"andar"
@export var raio := Vector2(1.2, 0.4)   # x e z
@export var velocidade := 0.5
@export var fase := 0.0
@export var olha_direita := true          # para onde o desenho olha sem virar
@export var vira := true                  # caranguejo anda de lado: nao precisa virar
@export var para := 0.35                  # 0 = nunca para; 1 = para bastante

var _centro: Vector3
var _t := 0.0

func _ready() -> void:
	_centro = position
	_t = fase
	play(animacao)
	frame = randi() % 6

func _process(delta: float) -> void:
	var ritmo := 1.0 - para * smoothstep(0.6, 1.0, sin(_t * 0.37 + fase))
	_t += delta * velocidade * ritmo
	speed_scale = 0.3 + 0.7 * ritmo
	var nova := _centro + Vector3(sin(_t) * raio.x + sin(_t * 2.3) * raio.x * 0.2, 0.0, sin(_t * 0.7 + 1.1) * raio.y)
	var dx := nova.x - position.x
	if vira and absf(dx) > 0.0004:
		flip_h = (dx < 0.0) == olha_direita
	position = nova
