extends Node
## Mostra so o corredor/sala onde o heroi esta (e o que se ve em linha reta dele).
## O resto do labirinto some (chao e paredes por shader, objetos e luzes em fade),
## para o jogador nao enxergar baus e becos de longe.

@export var heroi: NodePath
@export var origem := Vector2.ZERO
@export var celula := 7.8
@export var colunas := 9
@export var linhas := 5
@export var ligacoes := {}
@export var vistas := {}
@export var materiais: Array = []
@export var conteudos: Array[NodePath] = []
@export var avulsos: Array[NodePath] = []
@export var velocidade := 0.9                 # fade por segundo (mais baixo = mais suave)

var _img: Image
var _tex: ImageTexture
var _val := PackedFloat32Array()
var _itens: Array = []                        # [no, indice, malhas, luzes, energias]
var _cache := {}
var _atual := Vector2i(-99, -99)
var _alvo := {}

func _idx(c: Vector2i) -> int:
	return clampi(c.y, 0, linhas - 1) * colunas + clampi(c.x, 0, colunas - 1)

func _cel(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - origem.x) / celula), floori((p.z - origem.y) / celula))

func _registrar(n: Node3D) -> void:
	var malhas := n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D: malhas.append(n)
	var luzes := n.find_children("*", "Light3D", true, false)
	if n is Light3D: luzes.append(n)
	var en := []
	for l in luzes: en.append((l as Light3D).light_energy)
	_itens.append([n, _idx(_cel(n.global_position)), malhas, luzes, en])

func _ready() -> void:
	_img = Image.create(colunas, linhas, false, Image.FORMAT_R8)
	_tex = ImageTexture.create_from_image(_img)
	_val.resize(colunas * linhas)
	for m in materiais:
		(m as ShaderMaterial).set_shader_parameter("mascara", _tex)
	for caminho in conteudos:
		var n := get_node_or_null(caminho)
		if n:
			for f in n.get_children():
				if f is Node3D: _registrar(f)
	for caminho in avulsos:
		var n := get_node_or_null(caminho) as Node3D
		if n: _registrar(n)
	_atualizar(0.0, true)

func _ligadas(c: Vector2i) -> Array:
	return ligacoes.get("%d,%d" % [c.x, c.y], [])

func _visiveis(c: Vector2i) -> Dictionary:
	if _cache.has(c): return _cache[c]
	var v := {c: true}
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var a := c
		while true:
			var b: Vector2i = a + d
			if not (b in _ligadas(a)): break
			v[b] = true
			a = b
	for e in vistas.get("%d,%d" % [c.x, c.y], []):
		v[e] = true
	_cache[c] = v
	return v

func _process(delta: float) -> void:
	_atualizar(delta, false)

func _atualizar(delta: float, instantaneo: bool) -> void:
	var h := get_node_or_null(heroi) as Node3D
	if h == null: return
	var c := _cel(h.global_position)
	c = Vector2i(clampi(c.x, 0, colunas - 1), clampi(c.y, 0, linhas - 1))
	if c != _atual:
		_atual = c
		_alvo = _visiveis(c)
	var mudou := false
	for y in linhas:
		for x in colunas:
			var i := y * colunas + x
			var t := 1.0 if _alvo.has(Vector2i(x, y)) else 0.0
			var n := t if instantaneo else move_toward(_val[i], t, velocidade * delta)
			if n != _val[i] or instantaneo:
				_val[i] = n; mudou = true
				_img.set_pixel(x, y, Color(n, 0, 0))
	if mudou:
		_tex.update(_img)
		for it in _itens:
			var v: float = _val[it[1]]
			var e := v * v * (3.0 - 2.0 * v)            # curva suave
			var no := it[0] as Node3D
			no.visible = e > 0.01
			if not no.visible: continue
			if not no.is_in_group("oclusao"):         # escoras: a camera ja controla a transparencia
				for m in it[2]: (m as GeometryInstance3D).transparency = 1.0 - e
			for k in it[3].size(): (it[3][k] as Light3D).light_energy = it[4][k] * e

## Abre uma passagem nova (parede rachada quebrada): as duas celulas passam a se ver.
func abrir_ligacao(a: Vector2i, b: Vector2i) -> void:
	for par in [[a, b], [b, a]]:
		var k := "%d,%d" % [par[0].x, par[0].y]
		var lista: Array = ligacoes.get(k, []).duplicate()
		if not (par[1] in lista): lista.append(par[1])
		ligacoes[k] = lista
	_cache.clear()
	_atual = Vector2i(-99, -99)
