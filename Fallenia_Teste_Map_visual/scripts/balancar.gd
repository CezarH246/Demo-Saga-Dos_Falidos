extends Node3D
## Balanca devagar como um pendulo (casulo pendurado num fio de teia).

@export var angulo := 4.0          # graus
@export var periodo := 5.0
@export var giro := 6.0            # o casulo tambem gira um pouco no proprio fio
var _t := 0.0

func _ready() -> void:
	_t = randf() * periodo

func _process(delta: float) -> void:
	_t += delta
	var f := _t * TAU / periodo
	rotation_degrees.z = sin(f) * angulo
	rotation_degrees.x = sin(f * 0.7 + 1.3) * angulo * 0.4
	rotation_degrees.y = sin(f * 0.5) * giro
