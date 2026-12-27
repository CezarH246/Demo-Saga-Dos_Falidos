extends AnimatedSprite3D
## Passaro cruzando o ceu ao fundo. Voa em linha com uma leve ondulacao,
## e quando sai de um lado volta pelo outro depois de uma pausa.

@export var velocidade := 7.0        # metros por segundo; negativo = para a esquerda
@export var limite_x := 90.0
@export var ondulacao := 0.6
@export var pausa := 6.0

var _base_y: float
var _t := 0.0
var _espera := 0.0

func _ready() -> void:
	_base_y = position.y
	_t = randf() * 10.0
	play(&"voar")
	frame = randi() % 7
	flip_h = velocidade > 0.0   # o sprite olha para a esquerda

func _process(delta: float) -> void:
	if _espera > 0.0:
		_espera -= delta
		visible = false
		return
	visible = true
	_t += delta
	position.x += velocidade * delta
	# vira o sprite pelo sentido do voo NA TELA (o desenho olha para a esquerda),
	# assim fica certo em qualquer camera, inclusive a da exploracao
	var cam := get_viewport().get_camera_3d()
	if cam:
		var na_tela := cam.global_basis.x.dot(global_basis.x * velocidade)
		flip_h = na_tela > 0.0
	position.y = _base_y + sin(_t * 1.3) * ondulacao
	if absf(position.x) > limite_x:
		position.x = -signf(velocidade) * limite_x
		_base_y += randf_range(-2.0, 2.0)
		_espera = pausa * randf_range(0.5, 1.5)
