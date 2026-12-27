extends Node3D
## Sobe e desce devagar (pergaminho preso no cristal, itens magicos).

@export var amplitude := 0.05
@export var periodo := 3.0
var _y0 := 0.0
var _t := 0.0

func _ready() -> void:
	_y0 = position.y

func _process(delta: float) -> void:
	_t += delta
	position.y = _y0 + sin(_t * TAU / periodo) * amplitude
