extends Node
## O Pergaminho do Cristal pulsa de tempos em tempos: as luzes do pedestal sobem e voltam,
## e uma rajada de faiscas brancas sai dele. Funciona junto com luz_tremula.gd (mexe na base dela).

@export var luzes: Array[NodePath] = []
@export var faiscas: NodePath
@export var intervalo := Vector2(7.0, 13.0)
@export var forca := 1.8          # multiplica a energia no pico
@export var subida := 0.5
@export var descida := 1.6

var _bases := {}

func _ready() -> void:
	for p in luzes:
		var l := get_node_or_null(p) as Light3D
		if l: _bases[l] = l.light_energy
	_agendar()

func _agendar() -> void:
	await get_tree().create_timer(randf_range(intervalo.x, intervalo.y)).timeout
	_pulsar()
	_agendar()

func _pulsar() -> void:
	var f := get_node_or_null(faiscas) as GPUParticles3D
	if f: f.restart()
	for l in _bases:
		var b: float = _bases[l]
		var t := create_tween()
		t.tween_method(_aplicar.bind(l), b, b * forca, subida).set_trans(Tween.TRANS_SINE)
		t.tween_method(_aplicar.bind(l), b * forca, b, descida).set_trans(Tween.TRANS_SINE)

func _aplicar(v: float, l: Light3D) -> void:
	if "_base" in l: l.set("_base", v)   # luz com luz_tremula: o tremor continua por cima
	else: l.light_energy = v
