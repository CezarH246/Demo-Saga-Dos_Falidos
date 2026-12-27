@tool
extends MultiMeshInstance3D
## Grama 3D baixa de uma regiao de exploracao. Le o mapa de pintura do chao
## (o mesmo splat do shader chao_exploracao) e planta folhas onde e grama,
## poucas no chao de floresta e nenhuma na terra, no calcamento e nas hortas.
## Gera ao abrir (editor e jogo) e nao grava as folhas no .tscn.

@export var splat: Texture2D                  ## R terra, G grama, B calcamento; resto = floresta
@export var horta: Texture2D                  ## canteiros (sem grama)
@export var mapa_tamanho := Vector2(116.8, 86.4)   ## area coberta pelo splat, centrada na regiao
@export var area_min := Vector2(-58.4, -19.2)       ## retangulo onde plantar (coordenadas da regiao)
@export var area_max := Vector2(34.4, 43.2)
@export var densidade_grama := 70.0           ## folhas por m2 onde e grama pura
@export var densidade_floresta := 5.0         ## folhas por m2 no chao de floresta
@export var altura_min := 0.08
@export var altura_max := 0.2
@export var semente := 7
@export var regenerar := false:
	set(v):
		regenerar = false
		if is_inside_tree(): _gerar()

func _ready() -> void:
	_gerar()

func _notification(what: int) -> void:
	if not Engine.is_editor_hint(): return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		multimesh = null
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_gerar()

func _imagem(t: Texture2D) -> Image:
	if t == null: return null
	var img := t.get_image()
	if img and img.is_compressed(): img.decompress()
	return img

func _ler(img: Image, p: Vector2) -> Color:
	var uv := (p / mapa_tamanho + Vector2(0.5, 0.5)).clamp(Vector2.ZERO, Vector2(0.999, 0.999))
	return img.get_pixel(int(uv.x * img.get_width()), int(uv.y * img.get_height()))

func _folha() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 3
	var pts := []
	for i in seg + 1:
		var t := float(i) / seg
		var w := 0.035 * (1.0 - t * 0.85)
		pts.append([Vector3(-w, t, 0.06 * t * t), Vector3(w, t, 0.06 * t * t), t])
	for i in seg:
		var a0: Vector3 = pts[i][0]; var a1: Vector3 = pts[i][1]
		var b0: Vector3 = pts[i + 1][0]; var b1: Vector3 = pts[i + 1][1]
		var ta: float = pts[i][2]; var tb: float = pts[i + 1][2]
		for v in [[a0, ta], [b0, tb], [a1, ta], [a1, ta], [b0, tb], [b1, tb]]:
			st.set_uv(Vector2(0.5, 1.0 - v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	return st.commit()

func _gerar() -> void:
	var img := _imagem(splat)
	if img == null: return
	var himg := _imagem(horta)
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var area := (area_max.x - area_min.x) * (area_max.y - area_min.y)
	var tentativas := int(area * densidade_grama)
	var xs: Array[Transform3D] = []
	var cs: Array[Color] = []
	for i in tentativas:
		var p := Vector2(rng.randf_range(area_min.x, area_max.x), rng.randf_range(area_min.y, area_max.y))
		var w := _ler(img, p)
		var floresta := maxf(1.0 - w.r - w.g - w.b, 0.0)
		var chance := w.g + floresta * densidade_floresta / densidade_grama
		chance *= 1.0 - smoothstep(0.15, 0.45, w.r + w.b)   # sem grama na terra e no calcamento
		if himg and _ler(himg, p).r > 0.2: continue
		if rng.randf() > chance: continue
		var h := rng.randf_range(altura_min, altura_max) * (0.7 if floresta > 0.5 else 1.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
		b = b.scaled(Vector3(rng.randf_range(0.8, 1.3), h, 1.0))
		xs.append(Transform3D(b, Vector3(p.x, 0.0, p.y)))
		cs.append(Color(rng.randf(), 0, 0, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _folha()
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		mm.set_instance_custom_data(i, cs[i])
	multimesh = mm
