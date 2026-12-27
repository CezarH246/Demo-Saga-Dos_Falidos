class_name EfeitoPixel
extends RefCounted
# Toca um efeito em pixel art (folha de sprites exportada do pixelfx) como Sprite3D no mundo.
# As folhas ficam em res://assets/vfx_pixel/<id>.png e os dados em efeitos.json.

const PASTA := "res://assets/vfx_pixel/"
const PX := 0.025   # mesmo pixel_size dos personagens
static var _dados: Dictionary = {}

static func lista() -> Array:
	_carregar()
	return _dados.keys()

static func dados(id: String) -> Dictionary:
	_carregar()
	return _dados.get(id, {})

static func nome(id: String) -> String:
	_carregar()
	return String(_dados.get(id, {}).get("nome", id))

static func _carregar() -> void:
	if not _dados.is_empty():
		return
	# efeitos da biblioteca (assets/vfx_pixel/) e os nossos (assets/vfx_pixel/fallenia/, ids "fallenia/<nome>")
	for arq in [PASTA + "efeitos.json", PASTA + "fallenia/efeitos.json"]:
		if not FileAccess.file_exists(arq):
			continue
		var arr = JSON.parse_string(FileAccess.get_file_as_string(arq))
		if arr is Array:
			for e in arr:
				_dados[String(e.id)] = e

# pai: onde o efeito entra; pos: posicao global do pivo (ex.: pes do alvo)
static func tocar(pai: Node, id: String, pos: Vector3, escala := 1.0, virado := false, duracao_loop := 2.5) -> Sprite3D:
	_carregar()
	if not _dados.has(id):
		push_warning("EfeitoPixel: efeito desconhecido " + id)
		return null
	var d: Dictionary = _dados[id]
	var w: int = int(d.tam[0])
	var h: int = int(d.tam[1])
	var col: int = int(d.colunas)
	var n: int = int(d.quadros)
	var s := Sprite3D.new()
	s.texture = load(PASTA + id + ".png")
	s.hframes = col
	s.vframes = int(ceil(float(n) / col))
	s.pixel_size = PX * escala
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.render_priority = 10
	s.flip_h = virado
	var px: float = float(d.pivo[0])
	var py: float = float(d.pivo[1])
	s.offset = Vector2((w * 0.5 - px) * (-1.0 if virado else 1.0), py - h * 0.5)
	pai.add_child(s)
	s.global_position = pos
	var fps: float = float(d.fps)
	var loop: bool = bool(d.loop)
	var total := duracao_loop if loop else n / fps
	var tw := s.create_tween()
	if loop:
		tw.tween_method(func(t: float): s.frame = int(t * fps) % n, 0.0, total, total)
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
	else:
		tw.tween_method(func(t: float): s.frame = mini(int(t * fps), n - 1), 0.0, total, total)
	tw.tween_callback(s.queue_free)
	return s
