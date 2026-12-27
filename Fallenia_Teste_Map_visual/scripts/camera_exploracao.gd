extends Camera3D
## Camera da exploracao no estilo Octopath: inclinada, olhando o heroi de cima
## e de frente, seguindo com atraso suave. O alvo e o heroi (NodePath).

@export var alvo: NodePath
@export var distancia := 13.0
@export var inclinacao := 32.0     # graus abaixo do horizonte
@export var altura_foco := 1.0     # olha para o peito do heroi, nao para o pe
@export var suavidade := 5.0
@export var limites_min := Vector2(-1e6, -1e6)  # x, z do mapa (opcional)
@export var limites_max := Vector2(1e6, 1e6)

# profundidade de campo tilt-shift: o foco acompanha a distancia ate o heroi
@export var dof_foco_auto := true
@export var dof_faixa_longe := 3.0   # nitido ate esta distancia alem do heroi
@export var dof_faixa_perto := 1.5   # nitido ate esta distancia antes do heroi

var _foco := Vector3.ZERO

func _ready() -> void:
	var a := get_node_or_null(alvo) as Node3D
	if a:
		_foco = a.global_position
	_posicionar()

func _process(delta: float) -> void:
	var a := get_node_or_null(alvo) as Node3D
	if a == null:
		return
	var p := a.global_position
	p.x = clamp(p.x, limites_min.x, limites_max.x)
	p.z = clamp(p.z, limites_min.y, limites_max.y)
	_foco = _foco.lerp(p, 1.0 - exp(-suavidade * delta))
	_posicionar()

func _posicionar() -> void:
	var r := deg_to_rad(inclinacao)
	var foco := _foco + Vector3(0, altura_foco, 0)
	global_position = foco + Vector3(0, sin(r), cos(r)) * distancia
	look_at(foco, Vector3.UP)
	var ca := attributes as CameraAttributesPractical
	if dof_foco_auto and ca:
		ca.dof_blur_far_distance = distancia + dof_faixa_longe
		ca.dof_blur_near_distance = maxf(distancia - dof_faixa_perto, 0.5)

# ---------- transparencia do que fica entre a camera e o heroi ----------
# Arvores e construcoes no grupo "oclusao" ficam semitransparentes quando
# cobrem o heroi (a camera fica atras e acima dele). Raio opcional por objeto
# no metadado "raio_oclusao" (metros no chao).
@export var transparencia_oclusao := 0.9
@export var raio_camera := 7.0   # tudo que estiver a esta distancia da camera (no chao) tambem some
@export var raio_padrao_oclusao := 3.6
@export var velocidade_fade := 6.0

func _physics_process(delta: float) -> void:
	var a := get_node_or_null(alvo) as Node3D
	if a == null:
		return
	var h := Vector2(a.global_position.x, a.global_position.z)
	var c := Vector2(global_position.x, global_position.z)
	var seg := c - h
	var L2 := seg.length_squared()
	for n in get_tree().get_nodes_in_group("oclusao"):
		var o := n as Node3D
		if o == null:
			continue
		var p := Vector2(o.global_position.x, o.global_position.z)
		var r: float = o.get_meta("raio_oclusao", raio_padrao_oclusao)
		var alvo_t := 0.0
		if L2 > 0.001:
			var t := clampf((p - h).dot(seg) / L2, 0.0, 1.0)
			# so o que esta do lado da camera (na frente do heroi na tela) e perto da linha de visao
			if t > 0.02 and p.distance_to(h + seg * t) < r + 0.6:
				alvo_t = transparencia_oclusao
		if p.distance_to(c) < raio_camera + r * 0.5:
			alvo_t = transparencia_oclusao
		var atual: float = o.get_meta("_fade", 0.0)
		if is_equal_approx(atual, alvo_t):
			continue
		atual = move_toward(atual, alvo_t, velocidade_fade * delta * transparencia_oclusao)
		o.set_meta("_fade", atual)
		if not o.has_meta("_malhas"):
			o.set_meta("_malhas", o.find_children("*", "GeometryInstance3D", true, false))
		for m in o.get_meta("_malhas"):
			(m as GeometryInstance3D).transparency = atual
