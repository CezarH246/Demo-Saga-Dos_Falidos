@tool
extends MultiMeshInstance3D
## Espalha folhas de grama 3D sobre o chao da batalha, seguindo o mesmo relevo
## e a mesma estrada do shader chao_estrada. Gera tudo ao abrir a cena (no editor
## tambem) e nao grava as folhas no arquivo .tscn.

@export var quantidade := 45000
@export var semente := 3
@export var perto_z := 9.0           # borda mais proxima da camera
@export var longe_z := -34.0         # ate onde vai a grama 3D
@export var largura_perto := 13.0    # meia largura da area perto da camera
@export var abertura := 0.75         # quanto a area alarga para o fundo
@export var altura_min := 0.09
@export var altura_max := 0.22
@export var meia_largura_estrada := 3.0
@export var caminho := PackedVector2Array()
@export var morros := PackedVector4Array()
@export var arena_centro := Vector2(0.5, -0.5)
@export var arena_meia := Vector2(11.0, 5.5)
@export var arena_borda := 6.0
@export var peso_estrada := 0.35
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

func _dist_caminho(p: Vector2) -> float:
	var best := 1e9
	for i in caminho.size() - 1:
		var a := caminho[i]; var b := caminho[i + 1]
		var ab := b - a
		var h := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * h))
	return best

func _altura(p: Vector2, dr: float) -> float:
	var h := 0.0
	for m in morros:
		var d := p - Vector2(m.x, m.y)
		h += m.w * exp(-d.dot(d) / (m.z * m.z))
	h += 0.5 * sin(p.x * 0.11 + 0.7) * sin(p.y * 0.13 + 1.9) + 0.3 * sin(p.x * 0.23 + p.y * 0.17)
	var q := ((p - arena_centro).abs() - arena_meia).max(Vector2.ZERO)
	var wa := smoothstep(0.0, arena_borda, q.length())
	var wr := lerpf(peso_estrada, 1.0, smoothstep(meia_largura_estrada, meia_largura_estrada + 5.0, dr))
	return h * wa * wr

func _folha() -> ArrayMesh:
	# folha fina em 3 segmentos, afinando e curvando um pouco para a frente
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 3
	var pts := []
	for i in seg + 1:
		var t := float(i) / seg
		var w := 0.035 * (1.0 - t * 0.85)
		var z := 0.06 * t * t
		pts.append([Vector3(-w, t, z), Vector3(w, t, z), t])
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
	if caminho.size() < 2: return
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _folha()
	var xs: Array[Transform3D] = []
	var cs: Array[Color] = []
	var tent := 0
	while xs.size() < quantidade and tent < quantidade * 4:
		tent += 1
		# mais folhas perto da camera: sorteia z com peso para perto
		var u := pow(rng.randf(), 1.6)
		var z := lerpf(perto_z, longe_z, u)
		var meia := largura_perto + (perto_z - z) * abertura
		var x := rng.randf_range(-meia, meia)
		var p := Vector2(x, z)
		var dr := _dist_caminho(p)
		var borda := meia_largura_estrada - 0.2 + rng.randf_range(-0.8, 0.8)
		if dr < borda: continue
		var y := _altura(p, dr)
		var h := rng.randf_range(altura_min, altura_max) * (0.75 if dr < meia_largura_estrada + 1.0 else 1.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
		b = b.scaled(Vector3(rng.randf_range(0.8, 1.3), h, 1.0))
		xs.append(Transform3D(b, Vector3(x, y, z)))
		cs.append(Color(rng.randf(), 0, 0, 0))
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		mm.set_instance_custom_data(i, cs[i])
	multimesh = mm
