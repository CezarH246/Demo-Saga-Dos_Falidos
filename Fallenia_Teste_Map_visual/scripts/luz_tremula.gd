extends OmniLight3D
# Luz que treme no ritmo de uma chama (braseiros, tochas, lareira).

@export var forca := 0.22
@export var velocidade := 9.0
var _base := 1.0
var _t := 0.0

func _ready() -> void:
	_base = light_energy
	_t = randf() * 100.0

func _process(delta: float) -> void:
	_t += delta * velocidade
	var n := sin(_t) * 0.5 + sin(_t * 2.3 + 1.7) * 0.3 + sin(_t * 5.1 + 0.4) * 0.2
	light_energy = _base * (1.0 + n * forca)
