extends Node
## Habilidades de exploracao de cada heroi lider (tecla E):
##  - qualquer lider: abre bau perto.
##  - Guinaven: acende sozinha as tochas apagadas ao passar perto (sem apertar E).
##  - Lucratis: quebra paredes com rachaduras.
##  - Caesar (passiva): sente baus fechados por perto e mostra um alerta "!" acima da cabeca,
##    uma vez por bau ao chegar perto (so volta a avisar depois de se afastar bem).
## As animacoes exclusivas entram depois; por enquanto ha uma pausa curta e um brilho.

@export var lider: NodePath
@export var dica: NodePath                 # Label na interface ("E: acender tocha")
@export var alcance := 3.2                 # metros para interagir
@export var raio_sentido := 11.0           # Caesar sente baus a esta distancia
@export var cooldown_alerta := 6.0         # intervalo minimo entre dois alertas
@export var tecla := KEY_E
@export var alcance_tocha := 4.0           # Guinaven acende ao chegar a esta distancia

var _ocupado := false
var _avisados := {}                         # bau -> true enquanto estiver dentro do raio
var _ultimo_alerta := -100.0
var _alerta: Label3D

func _ready() -> void:
	var l := get_node_or_null(lider) as Node3D
	if l:
		_alerta = Label3D.new()
		_alerta.text = "!"
		_alerta.font_size = 96
		_alerta.outline_size = 18
		_alerta.modulate = Color(1, 0.85, 0.3)
		_alerta.outline_modulate = Color(0.25, 0.12, 0.02)
		_alerta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_alerta.no_depth_test = true
		_alerta.position = Vector3(0, 2.9, 0)
		_alerta.visible = false
		l.add_child(_alerta)

func _heroi() -> String:
	var l := get_node_or_null(lider)
	return str(l.get_meta("heroi", "Caesar")) if l else ""

func _perto(grupo: String, filtro: Callable) -> Node3D:
	var l := get_node_or_null(lider) as Node3D
	if l == null: return null
	var melhor: Node3D = null; var md := alcance
	for n in get_tree().get_nodes_in_group(grupo):
		var o := n as Node3D
		if o == null or not o.is_visible_in_tree() or not filtro.call(o): continue
		var d := Vector2(o.global_position.x - l.global_position.x, o.global_position.z - l.global_position.z).length()
		if d < md and absf(o.global_position.y - l.global_position.y) < 3.5:
			md = d; melhor = o
	return melhor

func _acao() -> Array:
	var b := _perto("bau", func(o): return not o.aberto)
	if b: return [b, "abrir", "E: abrir baú"]
	match _heroi():
		"Lucratis":
			var p := _perto("parede_rachada", func(o): return not o.quebrada)
			if p: return [p, "quebrar", "E: quebrar parede"]
	return []

func _process(delta: float) -> void:
	var d := get_node_or_null(dica) as Label
	var a := _acao()
	if d:
		d.visible = not a.is_empty() and not _ocupado
		if not a.is_empty(): d.text = a[2]
	_sentir_baus()
	_acender_automatico()

# ---------- Guinaven: acende sozinha ----------
func _acender_automatico() -> void:
	if _ocupado or _heroi() != "Guinaven": return
	var guarda := alcance
	alcance = alcance_tocha
	var t := _perto("tocha", func(o): return not o.acesa)
	alcance = guarda
	if t: _executar([t, "acender", ""])

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == tecla and not _ocupado:
		var a := _acao()
		if a.is_empty(): return
		get_viewport().set_input_as_handled()
		_executar(a)

func _executar(a: Array) -> void:
	_ocupado = true
	var l := get_node_or_null(lider) as Node3D
	var s := l.get_node_or_null("Sprite") as AnimatedSprite3D if l else null
	if s:     # brilho de "acao" ate chegar a animacao exclusiva
		var t := create_tween()
		t.tween_property(s, "modulate", Color(1.8, 1.5, 1.1), 0.15)
		t.tween_property(s, "modulate", Color.WHITE, 0.3)
	await get_tree().create_timer(0.35).timeout
	if is_instance_valid(a[0]): a[0].call(a[1])
	_ocupado = false

# ---------- Caesar: sentido de bau ----------
func _sentir_baus() -> void:
	var l := get_node_or_null(lider) as Node3D
	if l == null: return
	var e_caesar := _heroi() == "Caesar"
	var agora := Time.get_ticks_msec() / 1000.0
	for n in get_tree().get_nodes_in_group("bau"):
		var b := n as Node3D
		if b == null: continue
		var d := Vector2(b.global_position.x - l.global_position.x, b.global_position.z - l.global_position.z).length()
		if b.aberto or d > raio_sentido * 1.6:
			_avisados.erase(b)                  # saiu bem do raio: pode avisar de novo depois
			continue
		if d < raio_sentido and not _avisados.has(b) and e_caesar and agora - _ultimo_alerta > cooldown_alerta:
			_avisados[b] = true
			_ultimo_alerta = agora
			_mostrar_alerta()

func _mostrar_alerta() -> void:
	if _alerta == null: return
	_alerta.visible = true
	_alerta.scale = Vector3.ONE * 0.2
	_alerta.position = Vector3(0, 2.9, 0)
	var t := create_tween()
	t.tween_property(_alerta, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_alerta, "position:y", 3.15, 0.3)
	t.tween_property(_alerta, "position:y", 2.9, 0.3)
	t.tween_property(_alerta, "position:y", 3.15, 0.3)
	t.tween_property(_alerta, "position:y", 2.9, 0.3)
	t.tween_property(_alerta, "modulate:a", 0.0, 0.5)
	t.tween_callback(func(): _alerta.visible = false; _alerta.modulate.a = 1.0)
