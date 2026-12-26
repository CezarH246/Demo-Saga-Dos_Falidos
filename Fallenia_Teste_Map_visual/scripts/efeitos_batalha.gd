extends Node
## Efeitos das habilidades (teste de estilo). Escuta os momentos do animador (quadros de impacto do
## documento efeitos_3d_pendentes.md) e desenha cada habilidade em uma de tres versoes:
##   "3d"     - so efeitos 3D (maneki-vfx transformados em res://vfx/fallenia/ + luz, malhas e particulas)
##   "pixel"  - so efeitos em pixel art (assets/vfx_pixel/fallenia/, feitos com pixelfx)
##   "mescla" - traco em pixel art + luz, brilho e volume em 3D
## Efeitos de tela (clarao, cor do cenario, tremor) entram nas tres.

const VERSOES := ["padrao", "3d", "pixel", "mescla"]
const PX := 0.025
const VERDE := Color(0.55, 1.0, 0.25)
const ROXO := Color(0.7, 0.35, 1.0)
const AZUL := Color(0.55, 0.85, 1.0)
const BRANCO := Color(1, 1, 1)

var modo := "padrao"           # o que a tecla V escolhe: padrao, 3d, pixel ou mescla
var versao := "mescla"         # versao usada no efeito que esta tocando agora
# padrao escolhido: golpes rapidos em mescla, ultimates e area em 3d
const PADRAO := {
	"caesar:ataque": "mescla",   # Laminas Gemeas
	"caesar:ult": "3d",          # Ruptura Venenosa
	"guinaven:ataque": "mescla", # Chama das Trevas
	"guinaven:ult": "3d",        # Sussurro do Vazio
	"lucratis:hab2": "3d",       # Retaliacao do Inverno
}
var anim: Node
var cena: Node3D
var env: Environment
var sat_tw: Tween
var tela: ColorRect
var veu: ColorRect
var vazio: Array = []          # efeitos que seguem ate o fim da ultimate da Guinaven
var buraco_pixel: Sprite3D
var buraco_3d: Node3D
var sh_rastro: Shader

func _ready() -> void:
	cena = get_tree().current_scene
	await get_tree().process_frame
	await get_tree().process_frame
	var hud = cena.get_node_or_null("HudBatalha")
	if hud == null or hud.animador == null:
		push_warning("efeitos_batalha: sem HudBatalha/animador")
		return
	anim = hud.animador
	anim.momento.connect(_momento)
	var we := cena.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we:
		env = we.environment
	var camada := CanvasLayer.new()
	camada.layer = 25
	add_child(camada)
	veu = ColorRect.new()
	veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veu.color = Color(0.35, 0.1, 0.55, 0.0)
	camada.add_child(veu)
	tela = ColorRect.new()
	tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.color = Color(1, 1, 1, 0)
	camada.add_child(tela)
	sh_rastro = Shader.new()
	sh_rastro.code = _codigo_rastro()

func trocar_versao() -> String:
	modo = VERSOES[(VERSOES.find(modo) + 1) % VERSOES.size()]
	return modo

# ---------------------------------------------------------------- momentos
func _momento(id: String, acao: String, nome: String, d: Dictionary) -> void:
	var k := id + ":" + nome
	if modo == "padrao":
		versao = PADRAO.get(id + ":" + acao, "mescla")
	else:
		versao = modo
	if k == "caesar:teleporte": _teleporte(d)
	elif k == "caesar:golpe": _laminas_gemeas(d)
	elif k == "caesar:passagem": _passagem(d)
	elif k == "caesar:x": _corte_x(d)
	elif k == "guinaven:lancar" and acao == "ataque": _chama(d)
	elif k == "guinaven:impacto" and acao == "ataque": _explosao_roxa(d)
	elif k == "guinaven:abrir": _vazio_abrir(d)
	elif k == "guinaven:pulso": _vazio_pulso(d)
	elif k == "guinaven:final": _vazio_final(d)
	elif k == "guinaven:fim" and acao == "ult": _vazio_fim()
	elif k == "lucratis:erguer" and acao == "hab2": _machado(d)
	elif k == "lucratis:golpe" and acao == "hab2": _inverno(d)

func _usa_pixel() -> bool:
	return versao != "3d"

func _usa_3d() -> bool:
	return versao != "pixel"

# ---------------------------------------------------------------- Laminas Gemeas (Caesar)
func _teleporte(d: Dictionary) -> void:
	var de: Vector3 = d.de
	var para: Vector3 = d.para
	if versao == "3d":
		_rastro_3d(de, para, BRANCO, 1.0)
	else:
		_rastro_pixel(de, para, "fallenia/rastro_branco")
	if _usa_3d():
		_luz(para + Vector3(0, 1.0, 0.4), BRANCO, 6.0, 4.0, 0.25)

func _laminas_gemeas(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	if versao == "pixel":
		_px("fallenia/corte_gemeo", p, 1.8, true)
	elif versao == "3d":
		_fx3("corte_prata", p + Vector3(0, 1.3, 0.5), {"scale": 2.2})
		_fx3("corte_prata", p + Vector3(0.2, 1.1, 0.5), {"scale": 1.8, "seed": 7}, 0.09, Vector3(0, 0, 1.2))
	else:
		_px("fallenia/corte_gemeo", p, 1.8, true)
		_fx3("corte_prata", p + Vector3(0, 1.3, 0.5), {"scale": 1.6})
	if _usa_3d():
		_luz(p + Vector3(0, 1.3, 0.8), BRANCO, 8.0, 5.0, 0.2)
	_clarao(Color(1, 1, 1), 0.25, 0.12)

# ---------------------------------------------------------------- Ruptura Venenosa (ult Caesar)
func _passagem(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	var esq: bool = d.esq
	var lado := -1.0 if esq else 1.0
	# o rastro atravessa o alvo, de um lado para o outro
	var de := c + Vector3(-lado * 3.2, 0, 0.4)
	var para := c + Vector3(lado * 1.4, 0, 0.4)
	var i: int = d.i
	if versao == "pixel":
		_rastro_pixel(de, para, "fallenia/rastro_veneno")
		_px("fallenia/corte_veneno", c + Vector3(0, 0, 0.5), 1.6, esq)
	elif versao == "3d":
		_rastro_3d(de, para, VERDE, 0.7)
		# meia-lua em toda passagem, espelhada para o lado do corte
		var giro := 0.0 if esq else PI
		_fx3("corte_veneno", c + Vector3(0, 1.2, 0.5), {"scale": 1.8, "seed": i}, 0.0, Vector3(0, giro, 0.6 * lado))
	else:
		_rastro_pixel(de, para, "fallenia/rastro_veneno")
		_px("fallenia/corte_veneno", c + Vector3(0, 0, 0.5), 1.6, esq)
	if _usa_3d() and i % 3 == 0:
		_luz(c + Vector3(0, 1.2, 0.8), VERDE, 5.0, 4.0, 0.12)
	if _usa_3d():
		# bolhas pequenas saindo da linha do corte que atravessou o alvo
		var y := c.y + 1.15
		_bolhas_corte(Vector3(c.x - 1.1, y + 0.15 * lado, c.z + 0.6), Vector3(c.x + 1.1, y - 0.15 * lado, c.z + 0.6), 7)

func _corte_x(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	if versao == "pixel":
		_px("fallenia/corte_x_veneno", c + Vector3(0, 0, 0.5), 2.0, false)
	elif versao == "3d":
		_fx3("x_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 2.6})
		_fx3("corte_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 2.6}, 0.0, Vector3(0, 0, 0.8))
		_fx3("corte_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 2.6, "seed": 3}, 0.0, Vector3(0, 0, -0.8))
		_fx3_tempo("nuvem_veneno", c + Vector3(0, 0, 0.3), {"scale": 0.9}, 2.2)
		_bolhas_x(c)
	else:
		_px("fallenia/corte_x_veneno", c + Vector3(0, 0, 0.5), 2.0, false)
		_fx3("x_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 1.6})
		_fx3_tempo("nuvem_veneno", c + Vector3(0, 0, 0.3), {"scale": 0.8}, 2.2)
		_bolhas_x(c)
	if _usa_3d():
		_luz(c + Vector3(0, 1.4, 1.0), VERDE, 14.0, 8.0, 0.5)
	_clarao(Color(0.75, 1.0, 0.5), 0.55, 0.3)
	anim.tremer(8, 26)

# ---------------------------------------------------------------- Chama das Trevas (Guinaven)
func _chama(d: Dictionary) -> void:
	var de: Vector3 = d.de
	var para: Vector3 = d.para
	var dur: float = d.dur
	var no := Node3D.new()
	cena.add_child(no)
	no.global_position = de
	if versao == "pixel" or versao == "mescla":
		var s := EfeitoPixel.tocar(no, "fallenia/chama_trevas", de, 1.8, true, dur + 0.2)
		if s:
			s.position = Vector3.ZERO
	if versao == "3d":
		_bola_3d(no, ROXO)
	if _usa_3d():
		_rastro_particulas(no, ROXO)
		var l := OmniLight3D.new()
		l.light_color = ROXO
		l.light_energy = 5.0
		l.omni_range = 4.0
		no.add_child(l)
	if _usa_3d():
		_luz(de, ROXO, 6.0, 3.0, 0.2)
	var tw := no.create_tween()
	tw.tween_property(no, "global_position", para, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.5)
	tw.tween_callback(no.queue_free)

func _explosao_roxa(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	if versao == "pixel" or versao == "mescla":
		_px("fallenia/explosao_roxa", p + Vector3(0, 0, 0.5), 1.8, false)
	if versao == "3d":
		_fx3("explosao_roxa", p + Vector3(0, 0.4, 0.5), {"scale": 0.9})
	if _usa_3d():
		_luz(p + Vector3(0, 1.0, 1.0), ROXO, 10.0, 6.0, 0.35)
	_clarao(Color(0.8, 0.5, 1.0), 0.2, 0.15)

# ---------------------------------------------------------------- Sussurro do Vazio (ult Guinaven)
func _vazio_abrir(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	_cinza(true)
	var alto := c + Vector3(0, 2.3, -0.6)
	if versao == "pixel" or versao == "mescla":
		buraco_pixel = EfeitoPixel.tocar(cena, "fallenia/buraco_negro", c + Vector3(0, -0.9, -0.6), 2.4, false, 30.0)
		if buraco_pixel:
			buraco_pixel.scale = Vector3.ONE * 0.05
			buraco_pixel.create_tween().tween_property(buraco_pixel, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if versao == "3d":
		buraco_3d = Node3D.new()
		cena.add_child(buraco_3d)
		buraco_3d.global_position = alto
		var portal = VFX.spawn("fallenia/buraco_negro", buraco_3d, {"scale": 2.4})
		if portal is Node3D:
			(portal as Node3D).position = Vector3.ZERO
		buraco_3d.scale = Vector3.ONE * 0.05
		buraco_3d.create_tween().tween_property(buraco_3d, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _usa_3d():
		var l := OmniLight3D.new()
		l.light_color = ROXO
		l.light_energy = 0.0
		l.omni_range = 9.0
		cena.add_child(l)
		l.global_position = alto + Vector3(0, 0, 1.5)
		l.create_tween().tween_property(l, "light_energy", 6.0, 0.5)
		vazio.append(l)
	_clarao(Color(0.7, 0.4, 1.0), 0.45, 0.25)

func _vazio_pulso(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	_pulsar(1.35)
	if _usa_3d():
		_fx3("anel_vazio", c + Vector3(0, 0.1, 0), {"scale": 2.4})
		_luz(c + Vector3(0, 2.0, 1.5), ROXO, 14.0, 10.0, 0.3)
	_clarao(Color(0.7, 0.4, 1.0), 0.35, 0.2)
	anim.tremer(5, 16)

func _vazio_final(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	_pulsar(1.7, true)
	if versao == "pixel" or versao == "mescla":
		_px("fallenia/colapso_vazio", c + Vector3(0, -0.6, -0.2), 2.2, false)
	if versao == "3d":
		_fx3("colapso_vazio", c + Vector3(0, 1.2, 0), {"scale": 2.8})
		_fx3("anel_vazio", c + Vector3(0, 0.1, 0), {"scale": 3.6})
	for pe in d.get("alvos_pos", []):
		var p: Vector3 = pe
		if versao == "pixel":
			_px("fallenia/explosao_roxa", p + Vector3(0, 0, 0.5), 1.6, false)
		else:
			_fx3("explosao_roxa", p + Vector3(0, 0.4, 0.5), {"scale": 0.8})
	if _usa_3d():
		_luz(c + Vector3(0, 2.0, 2.0), Color(0.85, 0.5, 1.0), 24.0, 14.0, 0.6)
	_clarao(Color(1, 0.85, 1), 0.8, 0.45)
	anim.tremer(10, 30)

func _pulsar(forca: float, colapsa := false) -> void:
	for n in [buraco_pixel, buraco_3d]:
		if n == null or not is_instance_valid(n):
			continue
		var tw := (n as Node3D).create_tween()
		tw.tween_property(n, "scale", Vector3.ONE * forca, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if colapsa:
			tw.tween_property(n, "scale", Vector3.ONE * 0.02, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_callback(n.queue_free)
		else:
			tw.tween_property(n, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _vazio_fim() -> void:
	_cinza(false)
	for n in vazio:
		if is_instance_valid(n):
			var tw := (n as Node).create_tween()
			if n is OmniLight3D:
				tw.tween_property(n, "light_energy", 0.0, 0.4)
			tw.tween_callback(n.queue_free)
	vazio.clear()
	for n in [buraco_pixel, buraco_3d]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	buraco_pixel = null
	buraco_3d = null

# o cenario perde a cor (cinza e roxo) enquanto o vazio esta aberto
func _cinza(ligar: bool) -> void:
	if sat_tw:
		sat_tw.kill()
	sat_tw = create_tween().set_parallel()
	if env:
		env.adjustment_enabled = true
		sat_tw.tween_property(env, "adjustment_saturation", 0.12 if ligar else 1.0, 0.5)
	sat_tw.tween_property(veu, "color:a", 0.16 if ligar else 0.0, 0.5)

# ---------------------------------------------------------------- Retaliacao do Inverno (Lucratis)
func _machado(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var topo := p + Vector3(0.2, 2.6, 0.3)
	if versao == "pixel" or versao == "mescla":
		_px("fallenia/nevoa_machado", p + Vector3(0.2, 1.2, 0.3), 1.2, false)
	if versao == "3d":
		_fx3("nevoa_machado", p + Vector3(0, 0.2, 0.3), {"scale": 1.4})
	if _usa_3d():
		_luz(topo, AZUL, 6.0, 4.0, 0.5)

func _inverno(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	if versao == "pixel":
		_px("fallenia/espinhos_inverno", p + Vector3(0, 0, 0.5), 2.0, false)
		_px("fallenia/bloco_gelo", p + Vector3(0, 0, 0.7), 1.6, false, 0.0, 0.15)
	elif versao == "3d":
		_fx3("espinhos_gelo", p + Vector3(0, 0, 0.4), {"scale": 2.6})
		_bloco_3d(p)
	else:
		_px("fallenia/espinhos_inverno", p + Vector3(0, 0, 0.5), 2.0, false)
		_fx3("espinhos_gelo", p + Vector3(0, 0, 0.3), {"scale": 1.6})
		_bloco_3d(p)
	if _usa_3d():
		_luz(p + Vector3(0, 1.2, 1.2), AZUL, 14.0, 8.0, 0.5)
	_clarao(Color(0.85, 0.95, 1.0), 0.45, 0.25)
	anim.tremer(6, 18)

# ---------------------------------------------------------------- pecas
func _px(id: String, pos: Vector3, escala: float, virado: bool, dur_loop := 2.5, atraso := 0.0) -> void:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	EfeitoPixel.tocar(cena, id, pos, escala, virado, dur_loop)

func _fx3(id: String, pos: Vector3, opts := {}, atraso := 0.0, rot := Vector3.ZERO) -> Node:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	var t := Transform3D(Basis.from_euler(rot), pos)
	var o3 := opts.duplicate()
	o3.erase("_fica")
	var n = VFX.spawn("fallenia/" + id, t, o3)
	if n is Node and not opts.has("_fica"):
		get_tree().create_timer(3.5).timeout.connect(_apagar.bind(n))
	return n

# tira o efeito de cena de vez (evita decalques e brilhos que ficavam no lugar)
func _apagar(n) -> void:
	if is_instance_valid(n):
		var tw := (n as Node).create_tween() if n is Node3D else null
		if tw:
			tw.tween_property(n, "scale", (n as Node3D).scale * 0.001, 0.2)
			tw.tween_callback(n.queue_free)
		else:
			n.queue_free()

func _fx3_tempo(id: String, pos: Vector3, opts: Dictionary, segundos: float) -> void:
	var o2 := opts.duplicate()
	o2["_fica"] = true
	var n = await _fx3(id, pos, o2)
	if n is Node:
		get_tree().create_timer(segundos).timeout.connect(_encerrar.bind(n))

func _encerrar(n) -> void:
	if is_instance_valid(n):
		VFXLibrary.end(n)
		get_tree().create_timer(2.0).timeout.connect(_apagar.bind(n))

func _luz(pos: Vector3, cor: Color, energia: float, alcance: float, dur: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	cena.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)

func _clarao(cor: Color, forca: float, dur: float) -> void:
	tela.color = Color(cor, forca)
	var tw := tela.create_tween()
	tw.tween_property(tela, "color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# rastro em pixel art esticado entre dois pontos (a ponta fica no destino)
func _rastro_pixel(de: Vector3, para: Vector3, id: String) -> void:
	var dx := para.x - de.x
	var esc := 1.5
	var s := EfeitoPixel.tocar(cena, id, para, esc, dx < 0.0)
	if s == null:
		return
	var comprimento := 220.0 * PX * esc
	s.scale.x = clampf(absf(dx) / comprimento, 0.3, 4.0)

# rastro 3D: faixa brilhante (aditiva) entre dois pontos que risca e se recolhe para o destino
func _rastro_3d(de: Vector3, para: Vector3, cor: Color, altura: float) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	var meio := (de + para) * 0.5
	var dist := maxf(0.1, Vector2(para.x - de.x, para.z - de.z).length())
	q.size = Vector2(dist, 1.4 * altura)
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = sh_rastro
	mat.set_shader_parameter("cor", cor)
	mat.set_shader_parameter("para_direita", 1.0 if para.x > de.x else 0.0)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = meio + Vector3(0, 0.75 * altura + 0.3, 0)
	var tw := m.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("ponta", v), 0.0, 1.0, 0.06)
	tw.tween_interval(0.06)
	tw.tween_method(func(v: float): mat.set_shader_parameter("cauda", v), 0.0, 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)
	if cor == BRANCO:
		_faiscas(para + Vector3(0, 1.0, 0.3), cor, 10)

func _codigo_rastro() -> String:
	return """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 cor : source_color = vec4(1.0);
uniform float ponta = 0.0;
uniform float cauda = 0.0;
uniform float para_direita = 1.0;
float h(float n) { return fract(sin(n * 91.7) * 43758.5); }
void fragment() {
	float x = mix(1.0 - UV.x, UV.x, para_direita);      // 0 = saida, 1 = chegada
	float v = abs(UV.y - 0.5) * 2.0;
	// fiapos: linhas finas de alturas sorteadas, cada uma com comprimento proprio
	float f = floor(UV.y * 14.0);
	float d = fract(UV.y * 14.0);
	float fio = step(0.45, h(f)) * smoothstep(0.5, 0.15, abs(d - 0.5)) * step(1.0 - 0.6 * h(f + 7.0) - 0.4, x);
	float nucleo = pow(max(0.0, 1.0 - v * 2.2), 2.0);
	float corpo = max(nucleo, fio * (1.0 - v) * 0.8);
	float grad = smoothstep(cauda, mix(cauda, ponta, 0.85), x) * smoothstep(ponta + 0.001, ponta - 0.04, x);
	float a = corpo * grad * (1.0 - smoothstep(0.85, 1.0, v));
	vec3 c = mix(cor.rgb, vec3(1.0), nucleo * 0.8);
	ALBEDO = c * a * 2.5;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

func _faiscas(pos: Vector3, cor: Color, n: int) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false  # senao ja emite na origem antes de ir para o lugar
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.45
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 90.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -9.0, 0)
	p.mesh = _quad_brilho(0.14)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.color = Color(cor, 1.0)
	cena.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

func _rastro_particulas(pai: Node3D, cor: Color) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false  # senao ja emite na origem antes de ir para o lugar
	p.amount = 70
	p.lifetime = 0.4
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.15
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	p.mesh = _quad_brilho(0.35)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 1.0, 1.0))
	g.set_color(1, Color(cor.r * 0.4, cor.g * 0.2, cor.b * 0.6, 0.0))
	p.color_ramp = g
	pai.add_child(p)
	p.emitting = true

func _bola_3d(pai: Node3D, cor: Color) -> void:
	for camada in [[0.2, 6.0, 1.0], [0.42, 2.0, 0.35]]:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = camada[0]
		s.height = camada[0] * 2.0
		m.mesh = s
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var k: float = camada[1]
		mt.albedo_color = Color(lerpf(cor.r, 1.0, 0.5) * k, lerpf(cor.g, 1.0, 0.3) * k, lerpf(cor.b, 1.0, 0.5) * k, camada[2])
		m.material_override = mt
		pai.add_child(m)

# bloco de Congelamento 3D: gelo translucido que sobe em volta do alvo, segura e racha
func _bloco_3d(p: Vector3) -> void:
	await get_tree().create_timer(0.12).timeout
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.8, 2.6, 0.9)
	m.mesh = b
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(0.6, 0.85, 1.0, 0.32)
	mt.roughness = 0.05
	mt.metallic_specular = 1.0
	mt.emission_enabled = true
	mt.emission = Color(0.3, 0.6, 1.0)
	mt.emission_energy_multiplier = 0.6
	mt.rim_enabled = true
	mt.rim = 1.0
	mt.rim_tint = 0.2
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = p + Vector3(0, 0, 0.6)
	m.scale = Vector3(1, 0.01, 1)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "position:y", p.y + 1.3, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.2)
	tw.tween_callback(_racha.bind(p))
	tw.tween_property(m, "scale", Vector3(1.15, 1.05, 1.15), 0.05)
	tw.tween_property(mt, "albedo_color:a", 0.0, 0.15)
	tw.tween_callback(m.queue_free)

func _racha(p: Vector3) -> void:
	_faiscas(p + Vector3(0, 1.3, 0.8), AZUL, 30)
	_luz(p + Vector3(0, 1.3, 1.2), AZUL, 8.0, 5.0, 0.3)

var _tex_brilho: GradientTexture2D
func _quad_brilho(tam: float) -> QuadMesh:
	if _tex_brilho == null:
		_tex_brilho = GradientTexture2D.new()
		_tex_brilho.fill = GradientTexture2D.FILL_RADIAL
		_tex_brilho.fill_from = Vector2(0.5, 0.5)
		_tex_brilho.fill_to = Vector2(0.5, 0.0)
		_tex_brilho.width = 64
		_tex_brilho.height = 64
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		_tex_brilho.gradient = g
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _tex_brilho
	q.material = mt
	return q

# bolhas de veneno: nascem ao longo da linha do corte, sobem um pouco e estouram
var _tex_bolha: GradientTexture2D
func _bolhas_corte(a: Vector3, b: Vector3, n: int, vida := 0.7) -> void:
	if _tex_bolha == null:
		_tex_bolha = GradientTexture2D.new()
		_tex_bolha.fill = GradientTexture2D.FILL_RADIAL
		_tex_bolha.fill_from = Vector2(0.5, 0.5)
		_tex_bolha.fill_to = Vector2(0.5, 0.0)
		_tex_bolha.width = 32
		_tex_bolha.height = 32
		var g := Gradient.new()
		g.set_color(0, Color(0.6, 1.0, 0.4, 0.2))
		g.set_color(1, Color(0.6, 1.0, 0.4, 0.0))
		g.add_point(0.7, Color(0.75, 1.0, 0.5, 0.45))
		g.add_point(0.85, Color(1.0, 1.0, 0.9, 1.0))
		_tex_bolha.gradient = g
	var p := CPUParticles3D.new()
	p.emitting = false  # senao ja emite na origem antes de ir para o lugar
	p.amount = n
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	var pts := PackedVector3Array()
	for k in n:
		pts.append((b - a) * (float(k) + 0.5) / n + Vector3(0, randf_range(-0.06, 0.06), 0))
	p.emission_points = pts
	p.direction = Vector3(0, 1, 0)
	p.spread = 35.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.4))
	curva.add_point(Vector2(0.85, 1.0))
	curva.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = curva
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 0.6))
	g2.add_point(0.1, Color(1, 1, 1, 1))
	g2.set_color(g2.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = g2
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _tex_bolha
	mt.albedo_color = Color(1.6, 2.0, 1.2)
	q.material = mt
	p.mesh = q
	cena.add_child(p)
	p.global_position = a
	p.emitting = true
	get_tree().create_timer(vida + 0.6).timeout.connect(p.queue_free)

# no X final: bolhas ao longo das duas laminas, em duas levas
func _bolhas_x(c: Vector3) -> void:
	var z := c.z + 0.7
	for leva in 2:
		_bolhas_corte(Vector3(c.x - 1.3, c.y + 2.5, z), Vector3(c.x + 1.3, c.y + 0.3, z), 16, 1.0)
		_bolhas_corte(Vector3(c.x - 1.3, c.y + 0.3, z), Vector3(c.x + 1.3, c.y + 2.5, z), 16, 1.0)
		await get_tree().create_timer(0.35).timeout
