extends BattleScene
## Etapa 5: batalha HD-2D. Mesma logica, mesmo menu e mesma fila de apresentacao
## da cena 2D (herdados de BattleScene); aqui so trocamos o "palco": um mundo 3D
## com camera inclinada, sprites 2D como billboards, luzes, profundidade de
## campo, brilho (glow), nevoa e vinheta.

const CAMINHO_FUNDO_3D := "res://assets/battle/fundo/docas_batalha.jpg"
## Altura (no mundo) onde nascem efeitos e numeros, acima do chao.
const ALTURA_EFEITO := 0.7

@export_group("Camera")
@export_range(15.0, 70.0) var camera_fov: float = 32.0
@export var camera_altura: float = 4.3
@export var camera_distancia: float = 11.8
@export var camera_alvo_y: float = 0.55
## Balanco lento da camera (0 desliga).
@export_range(0.0, 1.0) var camera_balanco: float = 0.35

@export_group("Profundidade de campo")
@export var dof_ativo: bool = true
@export var dof_longe_distancia: float = 17.0
@export var dof_longe_transicao: float = 10.0
@export var dof_perto_distancia: float = 8.5
@export var dof_perto_transicao: float = 4.0
@export_range(0.0, 0.5) var dof_quantidade: float = 0.06

@export_group("Atmosfera")
@export var cor_ceu: Color = Color(0.55, 0.72, 0.92)
@export var cor_nevoa: Color = Color(0.68, 0.80, 0.92)
@export_range(0.0, 0.06) var densidade_nevoa: float = 0.004
@export_range(0.0, 2.0) var glow_intensidade: float = 0.6
@export var cor_sol: Color = Color(1.0, 0.92, 0.78)
@export_range(0.0, 4.0) var energia_sol: float = 1.1
@export_range(0.0, 1.0) var forca_vinheta: float = 0.6
@export var particulas_no_ar: bool = true

var _mundo: Node3D
var _camera: Camera3D
var _tremor: float = 0.0
var _tempo: float = 0.0


func _process(delta: float) -> void:
	super(delta)
	_tempo += delta
	_tremor = maxf(_tremor - delta * 0.6, 0.0)
	if _camera != null:
		_posicionar_camera()


# ----------------------------------------------------------------------------
# Palco 3D (troca os ganchos da cena base)
# ----------------------------------------------------------------------------

func _construir_cenario() -> void:
	# Vinheta fica entre o mundo 3D e o HUD.
	var vinheta := ColorRect.new()
	vinheta.set_anchors_preset(Control.PRESET_FULL_RECT)
	vinheta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float forca = 0.5;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = dot(uv, uv);
	COLOR = vec4(0.02, 0.03, 0.08, smoothstep(0.16, 0.6, d) * forca);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("forca", forca_vinheta)
	vinheta.material = mat
	add_child(vinheta)

	# O HUD (nome, barras, selecao) continua sendo 2D, projetado sobre o mundo.
	_campo = Node2D.new()
	add_child(_campo)
	_camada_atores = Node2D.new()
	_campo.add_child(_camada_atores)

	_mundo = Node3D.new()
	_mundo.name = "Mundo3D"
	add_child(_mundo)
	_camada_fx = Node3D.new()
	_mundo.add_child(_camada_fx)
	_camada_numeros = Node3D.new()
	_mundo.add_child(_camada_numeros)
	_montar_mundo()


## No 3D o "campo" nao precisa de escala: o HUD usa a posicao projetada.
func _ajustar_campo() -> void:
	pass


func _novo_ator() -> BattleActor:
	return BattleActor3D.new()


func _adicionar_ator(ator: BattleActor) -> void:
	super(ator)
	var ator3d := ator as BattleActor3D
	_mundo.add_child(ator3d.corpo)
	_mundo.add_child(ator3d.sombra)


func _atualizar_atores() -> void:
	super()
	if _camera == null:
		return
	for a in atores:
		(a as BattleActor3D).projetar_hud(_camera)


func _aplicar_dano(ev: BattleScene.Evento, alvo: BattleActor) -> void:
	super(ev, alvo)
	if alvo != null:
		var proporcao := float(ev.dano) / maxf(float(alvo.dados.hp_max), 1.0)
		_tremor = maxf(_tremor, clampf(proporcao * 0.6, 0.05, 0.35))


# ----------------------------------------------------------------------------
# Mundo
# ----------------------------------------------------------------------------

func _montar_mundo() -> void:
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = cor_ceu
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.74, 0.80, 0.96)
	ambiente.ambient_light_energy = 0.55
	ambiente.tonemap_mode = Environment.TONE_MAPPER_ACES
	ambiente.glow_enabled = true
	ambiente.glow_intensity = glow_intensidade
	ambiente.glow_bloom = 0.1
	ambiente.glow_hdr_threshold = 1.0
	ambiente.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	ambiente.adjustment_enabled = true
	ambiente.adjustment_contrast = 1.08
	ambiente.adjustment_saturation = 1.18
	ambiente.fog_enabled = true
	ambiente.fog_light_color = cor_nevoa
	ambiente.fog_density = densidade_nevoa
	var ambiente_no := WorldEnvironment.new()
	ambiente_no.environment = ambiente
	_mundo.add_child(ambiente_no)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sol.light_color = cor_sol
	sol.light_energy = energia_sol
	_mundo.add_child(sol)

	_camera = Camera3D.new()
	_camera.fov = camera_fov
	_camera.near = 0.1
	_camera.far = 120.0
	if dof_ativo:
		var atributos := CameraAttributesPractical.new()
		atributos.dof_blur_far_enabled = true
		atributos.dof_blur_far_distance = dof_longe_distancia
		atributos.dof_blur_far_transition = dof_longe_transicao
		atributos.dof_blur_near_enabled = true
		atributos.dof_blur_near_distance = dof_perto_distancia
		atributos.dof_blur_near_transition = dof_perto_transicao
		atributos.dof_blur_amount = dof_quantidade
		_camera.attributes = atributos
	_mundo.add_child(_camera)
	_camera.current = true
	_posicionar_camera()

	_montar_chao()
	_montar_fundo_3d()
	if particulas_no_ar:
		_montar_particulas()


func _posicionar_camera() -> void:
	var balanco := Vector3(sin(_tempo * 0.31) * 0.5, sin(_tempo * 0.23) * 0.12, 0.0) * camera_balanco
	var tremor := Vector3.ZERO
	if _tremor > 0.0:
		tremor = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _tremor * 0.3
	var posicao := Vector3(0.0, camera_altura, camera_distancia) + balanco + tremor
	_camera.look_at_from_position(posicao, Vector3(balanco.x * 0.4, camera_alvo_y, 0.0), Vector3.UP)


func _montar_chao() -> void:
	var chao := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(80.0, 50.0)
	chao.mesh = plano
	chao.position = Vector3(0.0, 0.0, -9.0)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	float n = vnoise(p * 0.8) * 0.55 + vnoise(p * 3.5) * 0.3 + vnoise(p * 14.0) * 0.15;
	vec3 grama = mix(vec3(0.10, 0.27, 0.07), vec3(0.26, 0.44, 0.11), n);
	grama *= 0.88 + 0.22 * step(0.82, hash(floor(p * 26.0)));
	float caminho = 0.9 + sin(p.x * 0.33) * 0.8 + vnoise(p * 0.6) * 0.6;
	float d = abs(p.y - caminho) + vnoise(p * 3.0) * 0.45;
	float t = smoothstep(2.3, 1.5, d);
	vec3 terra = mix(vec3(0.33, 0.23, 0.12), vec3(0.47, 0.35, 0.20), vnoise(p * 9.0));
	terra *= 0.9 + 0.2 * step(0.85, hash(floor(p * 22.0)));
	ALBEDO = mix(grama, terra, t);
	ROUGHNESS = 1.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	chao.material_override = mat
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mundo.add_child(chao)


## O ceu, as montanhas, o castelo e a floresta do cenario antigo viram um
## pano de fundo (so a faixa de cima da pintura) no fim do campo.
func _montar_fundo_3d() -> void:
	if not ResourceLoader.exists(CAMINHO_FUNDO_3D):
		return
	var textura := load(CAMINHO_FUNDO_3D) as Texture2D
	if textura == null:
		return
	var altura_regiao := float(textura.get_height()) * 0.32
	var fundo := Sprite3D.new()
	fundo.texture = textura
	fundo.region_enabled = true
	fundo.region_rect = Rect2(0.0, 0.0, float(textura.get_width()), altura_regiao)
	fundo.pixel_size = 0.024
	fundo.shaded = false
	fundo.double_sided = false
	fundo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fundo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fundo.position = Vector3(0.0, altura_regiao * 0.024 * 0.5, -14.0)
	_mundo.add_child(fundo)


## Poeira/polen flutuando no ar, so para dar vida.
func _montar_particulas() -> void:
	var p := CPUParticles3D.new()
	p.amount = 50
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(8.0, 1.6, 5.0)
	p.position = Vector3(0.0, 1.6, 0.0)
	p.direction = Vector3(1.0, 0.3, 0.0)
	p.spread = 60.0
	p.gravity = Vector3(0.0, 0.03, 0.0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.35
	var quadro := QuadMesh.new()
	quadro.size = Vector2(0.07, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.95, 0.7, 0.55)
	quadro.material = mat
	p.mesh = quadro
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mundo.add_child(p)


# ----------------------------------------------------------------------------
# Efeitos e numeros em 3D
# ----------------------------------------------------------------------------

func _ponto(pos2d: Vector2) -> Vector3:
	return BattleActor3D.ponto_no_chao(pos2d) + Vector3(0.0, ALTURA_EFEITO, 0.0)


func _novo_efeito_3d(nome: StringName, ponto: Vector3) -> AnimatedSprite3D:
	var fx := AnimatedSprite3D.new()
	fx.sprite_frames = _efeitos
	fx.pixel_size = BattleActor3D.ESCALA_MUNDO
	fx.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fx.shaded = false
	fx.no_depth_test = true
	fx.render_priority = 5
	fx.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	fx.modulate = Color(1.5, 1.5, 1.5, 1.0)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.speed_scale = velocidade_animacao
	fx.position = ponto
	_camada_fx.add_child(fx)
	fx.play(nome)
	return fx


func _efeito(nome: StringName, pos2d: Vector2) -> float:
	if _efeitos == null or not _efeitos.has_animation(nome):
		return 0.0
	var ponto := _ponto(pos2d)
	var fx := _novo_efeito_3d(nome, ponto)
	var dur := BattleActor.duracao_anim(_efeitos, nome)
	if _efeitos.get_animation_loop(nome):
		get_tree().create_timer(_t(dur)).timeout.connect(fx.queue_free)
	else:
		fx.animation_finished.connect(fx.queue_free)
	_clarao(nome, ponto, dur)
	return dur


func _projetil(nome: StringName, de: Vector2, para: Vector2, tempo: float) -> void:
	if _efeitos == null or not _efeitos.has_animation(nome):
		return
	var origem := _ponto(de)
	var fx := _novo_efeito_3d(nome, origem)
	var luz := _nova_luz(nome, origem)
	luz.light_energy = 2.0
	var voo := create_tween()
	voo.set_parallel(true)
	voo.tween_property(fx, "position", _ponto(para), _t(tempo))
	voo.tween_property(luz, "position", _ponto(para), _t(tempo))
	voo.finished.connect(fx.queue_free)
	voo.finished.connect(luz.queue_free)


func _cor_da_luz(nome: StringName) -> Color:
	var texto := String(nome)
	if texto.begins_with("cezar"):
		return Color(0.45, 1.0, 0.45)
	if texto.begins_with("guilherme"):
		return Color(0.72, 0.45, 1.0)
	if texto.begins_with("lucas"):
		return Color(0.55, 0.85, 1.0)
	if texto.begins_with("inimigo"):
		return Color(1.0, 0.5, 0.4)
	return Color(1.0, 0.9, 0.7)


func _nova_luz(nome: StringName, ponto: Vector3) -> OmniLight3D:
	var luz := OmniLight3D.new()
	luz.light_color = _cor_da_luz(nome)
	luz.omni_range = 6.0
	luz.light_energy = 0.0
	luz.shadow_enabled = false
	luz.position = ponto + Vector3(0.0, 0.3, 1.0)
	_camada_fx.add_child(luz)
	return luz


## Clarao colorido que ilumina o cenario enquanto o efeito toca.
func _clarao(nome: StringName, ponto: Vector3, duracao: float) -> void:
	var luz := _nova_luz(nome, ponto)
	var total := maxf(_t(duracao), 0.2)
	var tween := luz.create_tween()
	tween.tween_property(luz, "light_energy", 3.5, total * 0.2)
	tween.tween_property(luz, "light_energy", 0.0, total * 0.8)
	tween.finished.connect(luz.queue_free)


func _numero(pos2d: Vector2, texto: String, cor: Color) -> void:
	var rotulo := Label3D.new()
	rotulo.text = texto
	rotulo.font_size = 72
	rotulo.pixel_size = 0.0085
	rotulo.outline_size = 14
	rotulo.modulate = cor
	rotulo.outline_modulate = Color.BLACK
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.shaded = false
	rotulo.no_depth_test = true
	rotulo.render_priority = 10
	rotulo.position = BattleActor3D.ponto_no_chao(pos2d) + Vector3(0.0, 1.55, 0.3)
	_camada_numeros.add_child(rotulo)
	var tween := rotulo.create_tween()
	tween.set_parallel(true)
	tween.tween_property(rotulo, "position:y", rotulo.position.y + 0.9, 1.0)
	tween.tween_property(rotulo, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tween.finished.connect(rotulo.queue_free)
