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
# padrao escolhido: tudo em 3d (mais impacto). Mude aqui uma habilidade se quiser outra versao
const PADRAO := {
	"caesar:ataque": "3d",       # Laminas Gemeas
	"caesar:ult": "3d",          # Ruptura Venenosa
	"guinaven:ataque": "3d",     # Chama das Trevas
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
		versao = PADRAO.get(id + ":" + acao, "3d")
	else:
		versao = modo
	if k == "caesar:teleporte": _teleporte(d, acao)
	elif k == "caesar:golpe": _laminas_gemeas(d)
	elif k == "caesar:passagem": _passagem(d)
	elif k == "caesar:x": _corte_x(d)
	elif k == "guinaven:lancar" and acao == "ataque": _chama(d)
	elif k == "guinaven:impacto" and acao == "ataque": _explosao_roxa(d)
	elif k == "guinaven:abrir": _vazio_abrir(d)
	elif k == "guinaven:pulso": _vazio_pulso(d)
	elif k == "guinaven:final": _vazio_final(d)
	elif k == "guinaven:fim" and acao == "ult": _vazio_fim()
	elif k == "caesar:disparo": _virote_voo(d)
	elif k == "caesar:virote": _virote_impacto(d)
	elif k == "caesar:furacao": _furacao_inicio(d)
	elif k == "caesar:giro": _furacao_giro(d)
	elif k == "caesar:aparar": _aparar(d)
	elif k == "caesar:pausa": _pausa_ult(d)
	elif k == "caesar:x_fim": _ult_caesar_fim()
	elif k == "caesar:fim" and acao == "ult": _ult_caesar_fim()
	elif nome == "cura": _cura(d)
	elif k == "lucratis:erguer" and acao == "hab2": _machado(d)
	elif k == "lucratis:golpe" and acao == "hab2": _inverno(d)

func _usa_pixel() -> bool:
	return versao != "3d"

func _usa_3d() -> bool:
	return versao != "pixel"

# ---------------------------------------------------------------- Laminas Gemeas (Caesar)
func _teleporte(d: Dictionary, acao := "") -> void:
	var de: Vector3 = d.de
	var para: Vector3 = d.para
	# no ataque basico o rastro e verde: cada golpe aplica veneno (passiva do Caesar)
	var verde := acao == "ataque"
	var cor := VERDE if verde else BRANCO
	if versao == "3d":
		_rastro_3d(de, para, cor, 1.0)
	else:
		_rastro_pixel(de, para, "fallenia/rastro_veneno" if verde else "fallenia/rastro_branco")
	if _usa_3d():
		_luz(para + Vector3(0, 1.0, 0.4), cor, 6.0, 4.0, 0.25)

func _laminas_gemeas(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	# lâminas verdes de veneno (passiva: cada golpe aplica 1 acumulo)
	if versao == "pixel":
		_px("fallenia/corte_veneno", p, 1.8, true)
	elif versao == "3d":
		_fx3("corte_veneno", p + Vector3(0, 1.3, 0.5), {"scale": 2.2})
		_fx3("corte_veneno", p + Vector3(0.2, 1.1, 0.5), {"scale": 1.8, "seed": 7}, 0.09, Vector3(0, 0, 1.2))
		_bolhas_corte(p + Vector3(-0.7, 1.4, 0.6), p + Vector3(0.7, 1.0, 0.6), 8)
	else:
		_px("fallenia/corte_veneno", p, 1.8, true)
		_fx3("corte_veneno", p + Vector3(0, 1.3, 0.5), {"scale": 1.6})
	if _usa_3d():
		_luz(p + Vector3(0, 1.3, 0.8), VERDE, 8.0, 5.0, 0.2)
	_clarao(Color(0.7, 1.0, 0.5), 0.22, 0.12)
	if d.has("alvo"):
		envenenar(int(d.alvo), 1)

# ---------------------------------------------------------------- Ruptura Venenosa (ult Caesar)
func _passagem(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	var esq: bool = d.esq
	var lado := -1.0 if esq else 1.0
	var ang: float = d.get("ang", 0.0)
	# direcao do corte: lado na horizontal, inclinado pelo angulo da passagem
	var dir := Vector3(lado * cos(ang), sin(ang), 0)
	var corpo := c + Vector3(0, 1.15, 0)
	# o rastro atravessa o alvo, de um lado para o outro (de base no chao, como antes)
	var de := corpo - dir * 3.2 - Vector3(0, 1.15, 0) + Vector3(0, 0, 0.4)
	var para := corpo + dir * 1.4 - Vector3(0, 1.15, 0) + Vector3(0, 0, 0.4)
	var i: int = d.i
	if versao == "pixel":
		_rastro_pixel(de, para, "fallenia/rastro_veneno")
		_px("fallenia/corte_veneno", c + Vector3(0, 0, 0.5), 1.6, esq)
	elif versao == "3d":
		_rastro_3d(de - Vector3(0, 0, 0.15), para - Vector3(0, 0, 0.15), VERDE, 0.7)
		# meia-lua em toda passagem, espelhada para o lado do corte
		var giro := 0.0 if esq else PI
		# atras do Caesar (que passa em z + 0.4), na frente do alvo
		_fx3("corte_veneno", c + Vector3(0, 1.2, 0.1), {"scale": 1.8, "seed": i}, 0.0, Vector3(0, giro, 0.6 * lado + ang * 0.5))
	else:
		_rastro_pixel(de, para, "fallenia/rastro_veneno")
		_px("fallenia/corte_veneno", c + Vector3(0, 0, 0.5), 1.6, esq)
	if _usa_3d():
		get_tree().create_timer(0.03).timeout.connect(_copias_caesar.bind(dir))
	if i == 0:
		_escurecer(true, c + Vector3(0, 1.1, 0))
		_apagar_resto(true, c)
		_hud_foco(true, c)
		_grade(1)
	elif i == 10:
		_grade(2)
	elif i == 20:
		_grade(3)
	else:
		_mirar_foco(c + Vector3(0, 1.1, 0))   # a camera pode mexer: o foco acompanha o alvo
	if _usa_3d():
		if i >= TEIA_DESDE:
			# ultimas passagens: o corte fica no ar formando a teia que estoura no X
			var dy := float((i * 37) % 7 - 3) * 0.13
			var incl := (0.3 if i % 2 == 0 else -0.26) * float((i * 13) % 5 + 1) / 3.0
			_corte_longo(c + Vector3(0, 1.15 + dy, 0.22), lado, incl * 0.5 + ang * lado, 20.0, true)
		else:
			_corte_longo(c + Vector3(0, 1.15, 0.22), lado, ang * lado, 20.0)
		# passagens rapidas: linhas de velocidade nas bordas da tela
		if i >= 10:
			_linhas_velocidade(lado, 3 if i < 20 else 6)
	if _usa_3d() and i % 3 == 0:
		_luz(c + Vector3(0, 1.2, 0.8), VERDE, 5.0, 4.0, 0.12)
	if _usa_3d():
		# bolhas pequenas saindo da linha do corte que atravessou o alvo
		var y := c.y + 1.15
		if absf(ang) > 0.05:
			_bolhas_corte(corpo + Vector3(0, 0, 0.6) - dir * 1.1, corpo + Vector3(0, 0, 0.6) + dir * 1.1, 7)
			return
		_bolhas_corte(Vector3(c.x - 1.1, y + 0.15 * lado, c.z + 0.6), Vector3(c.x + 1.1, y - 0.15 * lado, c.z + 0.6), 7)

func _corte_x(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	var k_x: int = int(d.get("alvo", -1))
	_fechar_close()
	_estourar_teia()
	if versao != "pixel":
		_estouro_tela(c + Vector3(0, 1.3, 0))
		_ruptura.call_deferred(c, k_x)
		_hit_stop.call_deferred(0.16)
	if versao == "pixel":
		_px("fallenia/corte_x_veneno", c + Vector3(0, 0, 0.5), 2.0, false)
	elif versao == "3d":
		_fx3("x_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 4.2})
		_fx3("corte_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 4.0}, 0.0, Vector3(0, 0, 0.8))
		_fx3("corte_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 4.0, "seed": 3}, 0.0, Vector3(0, 0, -0.8))
		_x_tela(c + Vector3(0, 1.3, 0))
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

# corte longo horizontal: risco verde que se estende no sentido da passagem e some afinando
var _tex_corte: GradientTexture2D
const TEIA_DESDE := 28        # das 40 passagens, as ultimas 12 deixam o corte no ar
var teia: Array = []
func _corte_longo(centro: Vector3, lado: float, incl := 0.0, comp := 5.5, fica := false) -> void:
	if _tex_corte == null:
		_tex_corte = GradientTexture2D.new()
		_tex_corte.fill = GradientTexture2D.FILL_RADIAL
		_tex_corte.fill_from = Vector2(0.5, 0.5)
		_tex_corte.fill_to = Vector2(0.5, 0.0)
		_tex_corte.width = 128
		_tex_corte.height = 32
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		_tex_corte.gradient = g
	var no := Node3D.new()
	cena.add_child(no)
	no.global_position = centro - Vector3(lado * comp * 0.45, 0, 0)
	no.rotation.z = incl
	# duas camadas: brilho verde largo e nucleo branco fino
	for camada in [[0.55, Color(0.9, 2.4, 0.5, 0.9)], [0.12, Color(2.5, 3.0, 2.2, 1.0)]]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(comp, camada[0])
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.albedo_texture = _tex_corte
		mt.albedo_color = camada[1]
		q.material = mt
		m.mesh = q
		m.position.x = comp * 0.5   # comeca na ponta de onde ele vem
		no.add_child(m)
	no.scale = Vector3(0.02 * lado, 1.0, 1.0)
	var tw := no.create_tween()
	tw.tween_property(no, "scale", Vector3(lado, 1.0, 1.0), 0.06).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.05)
	if fica:
		# afina e fica pulsando no ar ate o X
		tw.tween_property(no, "scale", Vector3(lado, 0.45, 1.0), 0.15)
		tw.tween_callback(_tremular.bind(no, lado))
		teia.append(no)
		return
	tw.tween_property(no, "scale", Vector3(lado * 1.08, 0.05, 1.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(no.queue_free)

func _tremular(no: Node3D, lado: float) -> void:
	if not is_instance_valid(no):
		return
	var tw := no.create_tween().set_loops()
	tw.tween_property(no, "scale", Vector3(lado, 0.6, 1.0), 0.07)
	tw.tween_property(no, "scale", Vector3(lado, 0.38, 1.0), 0.09)
	no.set_meta("tw", tw)

# no X: todos os cortes da teia brilham, racham e estouram juntos
func _estourar_teia() -> void:
	for no in teia:
		if not is_instance_valid(no):
			continue
		var n3 := no as Node3D
		if n3.has_meta("tw"):
			(n3.get_meta("tw") as Tween).kill()
		var lado := signf(n3.scale.x)
		# faiscas ao longo do corte
		var b := n3.global_transform.basis
		for k in 3:
			var p := n3.global_position + b.x * (1.2 + 1.6 * k) * absf(n3.scale.x) * signf(lado)
			_faiscas(p, VERDE, 6)
		var tw := n3.create_tween()
		tw.tween_property(n3, "scale", Vector3(lado * 1.05, 2.6, 1.0), 0.05)
		tw.tween_property(n3, "scale", Vector3(lado * 1.25, 0.0, 1.0), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_callback(n3.queue_free)
	teia.clear()

# ---------------------------------------------------------------- cenario escuro na ult do Caesar
var vinheta: ColorRect
var vin_tw: Tween
func _escurecer(ligar: bool, foco_3d := Vector3.ZERO) -> void:
	if vinheta == null:
		var camada := CanvasLayer.new()
		camada.layer = 5   # acima do cenario 3D, abaixo da HUD (10)
		add_child(camada)
		vinheta = ColorRect.new()
		vinheta.set_anchors_preset(Control.PRESET_FULL_RECT)
		vinheta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
uniform float forca = 0.0;
uniform vec2 foco = vec2(0.5, 0.5);
uniform float aspecto = 1.777;
void fragment() {
	// so o alvo e o Caesar (que passa por ele) ficam na luz; o resto da tela apaga
	vec2 d = (UV - foco) * vec2(aspecto, 1.0);
	float v = smoothstep(0.16, 0.42, length(d * vec2(0.62, 1.0)));
	COLOR = vec4(0.0, 0.02, 0.008, forca * (0.05 + 0.72 * v));
}"""
		sm.shader = sh
		sm.set_shader_parameter("forca", 0.0)   # sem valor inicial o tween nao acha o parametro
		vinheta.material = sm
		camada.add_child(vinheta)
	if ligar:
		var cam := get_viewport().get_camera_3d()
		var tam := get_viewport().get_visible_rect().size
		if cam:
			var sp := cam.unproject_position(foco_3d)
			vinheta.material.set_shader_parameter("foco", sp / tam)
		vinheta.material.set_shader_parameter("aspecto", tam.x / tam.y)
	if vin_tw:
		vin_tw.kill()
	vin_tw = create_tween().set_parallel()
	vin_tw.tween_property(vinheta.material, "shader_parameter/forca", 1.0 if ligar else 0.0, 0.45 if ligar else 0.4)

func _mirar_foco(p: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if vinheta and cam:
		vinheta.material.set_shader_parameter("foco", cam.unproject_position(p) / get_viewport().get_visible_rect().size)

# o resto da cena (outros inimigos, Guinaven, Lucratis) some quase todo: so o Caesar e o alvo ficam
var apagados: Array = []
func _apagar_resto(ligar: bool, alvo_pos := Vector3.ZERO) -> void:
	if ligar:
		apagados.clear()
		var hud = anim.hud
		for k in hud.inimigos.size():
			var no := hud.inimigos[k].no3d as Node3D
			if no and no.global_position.distance_to(alvo_pos) > 0.3:
				apagados.append(no)
		for id in ["guinaven", "lucratis"]:
			var spr = anim._spr_heroi(id)
			if spr:
				apagados.append(spr.get_parent())
	var tw := create_tween().set_parallel()
	for no in apagados:
		if is_instance_valid(no):
			for g in _geometrias(no):
				tw.tween_property(g, "transparency", 0.9 if ligar else 0.0, 0.4)
	if not ligar:
		apagados.clear()

func _geometrias(no: Node) -> Array:
	var r: Array = []
	if no is GeometryInstance3D:
		r.append(no)
	for f in no.get_children():
		r.append_array(_geometrias(f))
	return r

# so ficam os efeitos, a barra de vida do alvo e os numeros
func _hud_foco(ligar: bool, alvo_pos := Vector3.ZERO) -> void:
	var hud = anim.hud
	var k_alvo := -1
	if ligar:
		for k in hud.inimigos.size():
			if (hud.inimigos[k].no3d as Node3D).global_position.distance_to(alvo_pos) < 0.3:
				k_alvo = k
	hud.foco_ult(ligar, k_alvo)
	_faixas_cinema(ligar)
	# a legenda e o retrato do testador tambem saem
	var t := cena.get_node_or_null("TestadorEfeitos")
	if t:
		for f in t.get_children():
			if f is CanvasLayer:
				f.visible = not ligar

# ---------------------------------------------------------------- efeitos de tela (bordas)
var tela_fx: CanvasLayer
var mat_add: CanvasItemMaterial
func _camada_tela() -> CanvasLayer:
	if tela_fx == null:
		tela_fx = CanvasLayer.new()
		tela_fx.layer = 7   # acima das faixas de cinema, abaixo da HUD
		add_child(tela_fx)
		mat_add = CanvasItemMaterial.new()
		mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return tela_fx

# riscos verdes cruzando a tela inteira perto das bordas, no sentido do Caesar
func _linhas_velocidade(lado: float, n: int) -> void:
	var cam := _camada_tela()
	var tam := get_viewport().get_visible_rect().size
	for k in n:
		var r := ColorRect.new()
		r.material = mat_add
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var larg := randf_range(0.35, 0.8) * tam.x
		var borda := randf() < 0.5
		var y := randf_range(0.11, 0.3) * tam.y if borda else randf_range(0.7, 0.89) * tam.y
		r.size = Vector2(larg, randf_range(2.0, 5.0))
		r.color = Color(0.6, 1.0, 0.4, randf_range(0.35, 0.8)) if k % 3 else Color(1, 1, 1, 0.7)
		var x0 := -larg if lado > 0 else tam.x
		var x1 := tam.x if lado > 0 else -larg
		r.position = Vector2(x0, y)
		cam.add_child(r)
		var tw := r.create_tween()
		tw.tween_property(r, "position:x", x1, randf_range(0.12, 0.22))
		tw.tween_callback(r.queue_free)

# no X: duas laminas de luz cruzam a tela de canto a canto
func _x_tela(alvo: Vector3) -> void:
	var cam := _camada_tela()
	var tam := get_viewport().get_visible_rect().size
	var diag := tam.length() * 1.6
	var centro := tam * 0.5
	var c3 := get_viewport().get_camera_3d()
	if c3:
		centro = c3.unproject_position(alvo)
	for ang in [atan2(tam.y, tam.x), -atan2(tam.y, tam.x)]:
		for camada in [[60.0, Color(0.5, 1.0, 0.3, 0.55)], [14.0, Color(1.0, 1.0, 0.95, 1.0)]]:
			var r := ColorRect.new()
			r.material = mat_add
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.color = camada[1]
			r.size = Vector2(diag, camada[0])
			r.pivot_offset = r.size * 0.5
			r.position = centro - r.size * 0.5
			r.rotation = ang
			r.scale = Vector2(0.05, 1.0)
			cam.add_child(r)
			var tw := r.create_tween()
			tw.tween_property(r, "scale", Vector2(1.0, 1.0), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.12)
			tw.tween_property(r, "scale", Vector2(1.1, 0.0), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(r.queue_free)

# copias translucidas verdes do Caesar ficando para tras no caminho do corte
func _copias_caesar(dir: Vector3, n := 4) -> void:
	var spr = anim._spr_heroi("caesar")
	if spr == null or not spr.visible or spr.sprite_frames == null:
		return
	# usa o ultimo quadro do corte (a pose limpa dele), nao o borrao do comeco
	var ultimo: int = spr.sprite_frames.get_frame_count(spr.animation) - 1
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, ultimo)
	if tex == null:
		return
	var base: Vector3 = spr.global_position
	# quad com a textura do quadro atual (recorte do atlas por UV), aditivo e verde
	var img_tex: Texture2D = tex
	var uv_esc := Vector3.ONE
	var uv_off := Vector3.ZERO
	var tam := tex.get_size()
	if tex is AtlasTexture:
		var at := tex as AtlasTexture
		img_tex = at.atlas
		var ts := at.atlas.get_size()
		uv_esc = Vector3(at.region.size.x / ts.x, at.region.size.y / ts.y, 1)
		uv_off = Vector3(at.region.position.x / ts.x, at.region.position.y / ts.y, 0)
		tam = at.region.size
	if spr.flip_h:
		uv_off.x += uv_esc.x
		uv_esc.x = -uv_esc.x
	var esc: Vector3 = spr.global_basis.get_scale()
	for k in range(1, n + 1):
		var g := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = tam * spr.pixel_size * Vector2(esc.x, esc.y)
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mt.albedo_texture = img_tex
		mt.uv1_scale = uv_esc
		mt.uv1_offset = uv_off
		var forca := 1.0 - float(k - 1) / float(n)
		mt.albedo_color = Color(0.45, 1.6, 0.4, 0.9 * forca)
		q.material = mt
		g.mesh = q
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(g)
		var p := base - dir * (0.95 * k)
		p.y = maxf(p.y, 0.0)
		g.global_position = p + Vector3(0, 0, 0.05)
		var tw := g.create_tween()
		tw.tween_property(mt, "albedo_color:a", 0.0, 0.18 + 0.05 * k)
		tw.tween_callback(g.queue_free)

# ---------------------------------------------------------------- direcao da ult (referencia: FF Resonance)
# cor da cena por fase: 1 escuro esverdeado, 2 verde mais forte, 3 verde toxico saturado,
# 4 pausa quase cinza, 5 estouro de luz no X, 0 normal
var tinta: ColorRect
var grade_tw: Tween
func _grade(fase: int) -> void:
	if tinta == null:
		var camada := CanvasLayer.new()
		camada.layer = 5
		add_child(camada)
		tinta = ColorRect.new()
		tinta.set_anchors_preset(Control.PRESET_FULL_RECT)
		tinta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		tinta.material = m
		tinta.color = Color(0, 0, 0, 0)
		camada.add_child(tinta)
	# [cor somada, brilho, saturacao, contraste, duracao]
	var tab := {
		0: [Color(0, 0, 0, 0), 1.0, 1.0, 1.0, 0.4],
		1: [Color(0.0, 0.05, 0.02, 1), 0.72, 0.8, 1.05, 0.45],
		2: [Color(0.02, 0.1, 0.03, 1), 0.78, 1.15, 1.15, 0.5],
		3: [Color(0.04, 0.16, 0.03, 1), 0.85, 1.4, 1.25, 0.5],
		4: [Color(0.0, 0.02, 0.01, 1), 0.55, 0.15, 1.3, 0.25],
		5: [Color(0.35, 0.55, 0.3, 1), 1.9, 1.3, 1.1, 0.05],
	}
	var v: Array = tab[fase]
	if grade_tw:
		grade_tw.kill()
	grade_tw = create_tween().set_parallel()
	grade_tw.tween_property(tinta, "color", v[0], v[4])
	if env:
		env.adjustment_enabled = true
		grade_tw.tween_property(env, "adjustment_brightness", v[1], v[4])
		grade_tw.tween_property(env, "adjustment_saturation", v[2], v[4])
		grade_tw.tween_property(env, "adjustment_contrast", v[3], v[4])

# pausa antes do X: tudo para, a teia congela no ar, close nos olhos do Caesar e a frase
var close_no: Control
func _pausa_ult(d: Dictionary) -> void:
	_grade(4)
	for no in teia:
		if is_instance_valid(no) and no.has_meta("tw"):
			(no.get_meta("tw") as Tween).pause()
	var hud = anim.hud
	var tam := get_viewport().get_visible_rect().size
	_camada_tela()   # cria o material aditivo
	# o close fica por cima de tudo, ate dos numeros de dano da HUD
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)
	close_no = Control.new()
	close_no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_no.size = tam
	camada.add_child(close_no)
	# faixa dos olhos atravessando a tela inteira, com brilho verde e aproximacao lenta
	var alt := tam.y * 0.42
	var faixa := Control.new()
	faixa.clip_contents = true
	faixa.position = Vector2(0, tam.y * 0.5 - alt * 0.5)
	faixa.size = Vector2(tam.x, alt)
	close_no.add_child(faixa)
	var fundo := ColorRect.new()
	fundo.color = Color(0.0, 0.03, 0.01, 0.96)
	fundo.size = faixa.size
	faixa.add_child(fundo)
	var tex: Texture2D = hud._tex("corte_caesar")
	var olhos := TextureRect.new()
	olhos.texture = tex
	olhos.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	olhos.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	olhos.size = Vector2(tam.x * 1.15, alt * 1.15)
	olhos.position = Vector2(-tam.x * 0.075, -alt * 0.075)
	olhos.pivot_offset = olhos.size * 0.5
	olhos.modulate = Color(0.85, 1.1, 0.85)
	faixa.add_child(olhos)
	# bordas verdes da faixa
	for y in [0.0, alt - 6.0]:
		var b := ColorRect.new()
		b.color = Color(0.55, 1.0, 0.3)
		b.position = Vector2(0, y)
		b.size = Vector2(tam.x, 6)
		faixa.add_child(b)
	# frase do Caesar em legenda
	var frase := Label.new()
	frase.text = "— Já corre no seu sangue."
	frase.add_theme_font_override("font", hud.f_italico)
	frase.add_theme_font_size_override("font_size", 46)
	frase.add_theme_color_override("font_color", Color(0.92, 1.0, 0.85))
	frase.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.02))
	frase.add_theme_constant_override("outline_size", 10)
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frase.size = Vector2(tam.x, 60)
	frase.position = Vector2(0, tam.y * 0.5 + alt * 0.5 + 24)
	frase.modulate.a = 0.0
	close_no.add_child(frase)
	# entra cortando da esquerda, aproxima devagar, a frase aparece
	faixa.position.x = -tam.x
	var tw := close_no.create_tween()
	tw.tween_property(faixa, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(olhos, "scale", Vector2(1.08, 1.08), 1.5)
	tw.parallel().tween_property(frase, "modulate:a", 1.0, 0.3).set_delay(0.3)
	# um brilho verde varre os olhos no fim
	var risco := ColorRect.new()
	risco.material = mat_add
	risco.color = Color(0.5, 1.0, 0.4, 0.8)
	risco.size = Vector2(tam.x * 0.08, alt)
	risco.position = Vector2(-tam.x * 0.1, 0)
	faixa.add_child(risco)
	tw.parallel().tween_property(risco, "position:x", tam.x * 1.05, 0.35).set_delay(1.15)

func _fechar_close() -> void:
	if close_no and is_instance_valid(close_no):
		close_no.get_parent().queue_free()
	close_no = null

# congela tudo um instante no impacto (o golpe "trava" antes de estourar)
func _hit_stop(dur: float) -> void:
	var antes := Engine.time_scale
	Engine.time_scale = antes * 0.02
	await get_tree().create_timer(dur, true, false, true).timeout
	Engine.time_scale = antes

# X: a tela estoura de luz, linhas radiais, aneis e bolhas de veneno voando para fora da tela
var _tex_disco: GradientTexture2D
var _tex_anel: GradientTexture2D
func _estouro_tela(alvo: Vector3) -> void:
	_grade(5)
	get_tree().create_timer(0.25).timeout.connect(_grade.bind(3))
	var cam := _camada_tela()
	var tam := get_viewport().get_visible_rect().size
	var c3 := get_viewport().get_camera_3d()
	var centro := tam * 0.5
	if c3:
		centro = c3.unproject_position(alvo)
	if _tex_disco == null:
		_tex_disco = _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.55, Color(1, 1, 1, 0.5)], [1.0, Color(1, 1, 1, 0)]])
		_tex_anel = _textura_radial([[0.0, Color(1, 1, 1, 0)], [0.7, Color(1, 1, 1, 0)], [0.85, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]])
	# linhas radiais saindo do alvo ate fora da tela
	for k in 28:
		var r := ColorRect.new()
		r.material = mat_add
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.color = Color(0.7, 1.0, 0.5, randf_range(0.5, 1.0)) if k % 4 else Color(1, 1, 1, 1)
		r.size = Vector2(tam.x * randf_range(0.5, 0.9), randf_range(3.0, 9.0))
		r.pivot_offset = Vector2(0, r.size.y * 0.5)
		r.position = centro - Vector2(0, r.size.y * 0.5)
		r.rotation = TAU * float(k) / 28.0 + randf_range(-0.08, 0.08)
		r.scale = Vector2(0.0, 1.0)
		cam.add_child(r)
		var tw := r.create_tween()
		tw.tween_property(r, "scale", Vector2(1.0, 1.0), 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(r, "modulate:a", 0.0, 0.35)
		tw.tween_callback(r.queue_free)
	# aneis de luz
	for k in 3:
		var a := TextureRect.new()
		a.texture = _tex_anel
		a.material = mat_add
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a.size = Vector2(200, 200)
		a.pivot_offset = a.size * 0.5
		a.position = centro - a.size * 0.5
		a.modulate = Color(0.6, 1.0, 0.45) if k != 1 else Color(1, 1, 1)
		a.scale = Vector2(0.2, 0.2)
		cam.add_child(a)
		var tw := a.create_tween()
		tw.tween_interval(0.05 * k)
		tw.tween_property(a, "scale", Vector2.ONE * (9.0 + 4.0 * k), 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(a, "modulate:a", 0.0, 0.5)
		tw.tween_callback(a.queue_free)
	# bolhas e gotas de veneno vindo na direcao da camera (crescem e saem pelas bordas)
	for k in 26:
		var b := TextureRect.new()
		b.texture = _tex_bolha if _tex_bolha else _tex_disco
		b.material = mat_add
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var t0 := randf_range(18.0, 46.0)
		b.size = Vector2(t0, t0)
		b.pivot_offset = b.size * 0.5
		b.position = centro - b.size * 0.5
		b.modulate = Color(0.7, 1.0, 0.45, 0.9)
		cam.add_child(b)
		var ang := randf() * TAU
		var dist := tam.length() * randf_range(0.45, 0.8)
		var tw := b.create_tween().set_parallel()
		var dur := randf_range(0.45, 0.8)
		tw.tween_property(b, "position", b.position + Vector2(cos(ang), sin(ang)) * dist, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE * randf_range(3.0, 6.0), dur)
		tw.tween_property(b, "modulate:a", 0.0, dur).set_delay(dur * 0.5)
		tw.chain().tween_callback(b.queue_free)

func _textura_radial(pontos: Array) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 256
	t.height = 256
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(pontos.map(func(p): return p[0]))
	g.colors = PackedColorArray(pontos.map(func(p): return p[1]))
	t.gradient = g
	return t

# ruptura: meio segundo depois do X o veneno explode de dentro do alvo numa coluna verde
# a Ruptura detona todos os acumulos do alvo: quanto mais acumulos, maior a explosao
func _ruptura(c: Vector3, k := -1) -> void:
	await get_tree().create_timer(0.5).timeout
	var n_acum: int = veneno[k].n if veneno.has(k) else 0
	if k >= 0:
		curar_veneno(k)
	var f := 1.0 + 0.15 * n_acum   # 5 acumulos: explosao 75% maior
	var alt := 14.0
	var no := Node3D.new()
	cena.add_child(no)
	no.global_position = c + Vector3(0, 0, 0.3)
	if _tex_corte == null:
		_corte_longo(Vector3(0, -100, 0), 1.0)   # so para criar a textura
	for camada in [[2.4, Color(0.5, 1.8, 0.3, 0.8)], [0.7, Color(2.0, 3.0, 1.6, 1.0)]]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(alt, camada[0])
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.albedo_texture = _tex_corte
		mt.albedo_color = camada[1]
		q.material = mt
		m.mesh = q
		m.rotation.z = PI * 0.5   # o risco longo em pe
		m.position.y = alt * 0.5
		no.add_child(m)
	no.scale = Vector3(f, 0.02, 1.0)
	var tw := no.create_tween()
	tw.tween_property(no, "scale", Vector3(f, 1.0, 1.0), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(no, "scale", Vector3(1.8 * f, 1.0, 1.0), 0.25)
	tw.tween_property(no, "scale", Vector3(0.0, 1.1, 1.0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(no.queue_free)
	_fx3_tempo("nuvem_veneno", c + Vector3(0, 0, 0.3), {"scale": 1.6 * f}, 1.4)
	_fx3("impacto_virote", c + Vector3(0, 1.0, 0.6), {"scale": 1.6 * f})
	_bolhas_corte(c + Vector3(0, 0.1, 0.6), c + Vector3(0, 5.0, 0.6), 30 + 8 * n_acum, 1.0)
	_luz(c + Vector3(0, 2.0, 1.0), VERDE, 16.0 * f, 10.0, 0.5)
	_clarao(Color(0.6, 1.0, 0.45), 0.4 + 0.06 * n_acum, 0.25)
	anim.tremer(7 + n_acum, 20)

# faixas pretas de cinema em cima e embaixo, como numa cutscene
var faixas: Array = []
func _faixas_cinema(ligar: bool) -> void:
	var tam := get_viewport().get_visible_rect().size
	var alt := tam.y * 0.1
	if faixas.is_empty():
		var camada := CanvasLayer.new()
		camada.layer = 6
		add_child(camada)
		for k in 2:
			var r := ColorRect.new()
			r.color = Color(0, 0, 0, 1)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.size = Vector2(tam.x, alt)
			r.position = Vector2(0, -alt if k == 0 else tam.y)
			camada.add_child(r)
			faixas.append(r)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(faixas[0], "position:y", 0.0 if ligar else -alt, 0.35)
	tw.tween_property(faixas[1], "position:y", tam.y - alt if ligar else tam.y, 0.35)

func _ult_caesar_fim() -> void:
	if vinheta == null or float(vinheta.material.get_shader_parameter("forca")) <= 0.0 and apagados.is_empty():
		return
	_escurecer(false)
	_apagar_resto(false)
	_hud_foco(false)
	_grade(0)
	_fechar_close()
	for no in teia:
		if is_instance_valid(no):
			no.queue_free()
	teia.clear()

# ---------------------------------------------------------------- envenenamento (status Veneno)
# Visual do Veneno no inimigo, de 1 a 5 acumulos: bolhas verdes subindo do corpo, gotas pingando,
# tom verde pulsando no sprite e, com 5, uma nevoa no chao. O icone com o numero vai na HUD.
# A regra (quanto dura, dano por turno) e do sistema de batalha: ele chama envenenar() / curar_veneno().
# Enquanto esse sistema nao existe, as habilidades do Caesar chamam aqui direto (so para o teste).
const MAX_VENENO := 5
var veneno := {}   # k -> {n, bolhas, gotas, nevoa}

func envenenar(k: int, n := 1) -> void:
	var hud = anim.hud
	if k < 0 or k >= hud.inimigos.size() or hud.inimigos[k].get("morto", false):
		return
	var spr = anim._spr_inimigo(k)
	if spr == null:
		return
	var v: Dictionary = veneno.get(k, {"n": 0})
	var antes: int = v.n
	v.n = mini(MAX_VENENO, antes + n)
	veneno[k] = v
	hud.status_inimigo(k, "veneno", v.n)
	var no := hud.inimigos[k].no3d as Node3D
	var corpo: Vector3 = anim._pos_inimigo(k) + Vector3(0, 1.1, 0.4)
	# respingo de aplicacao
	_bolhas_corte(corpo + Vector3(-0.4, 0.2, 0), corpo + Vector3(0.4, -0.2, 0), 6 + 2 * n, 0.6)
	_luz(corpo + Vector3(0, 0, 0.4), VERDE, 3.0 + v.n, 3.0, 0.25)
	# emissores continuos presos no inimigo (crescem com os acumulos)
	if not v.has("bolhas") or not is_instance_valid(v.bolhas):
		v.bolhas = _emissor_veneno(no, true)
		v.gotas = _emissor_veneno(no, false)
	(v.bolhas as CPUParticles3D).amount = 3 + 3 * v.n
	(v.gotas as CPUParticles3D).amount = 1 + v.n
	if v.n >= MAX_VENENO and not (v.has("nevoa") and is_instance_valid(v.nevoa)):
		v.nevoa = await _fx3("nuvem_veneno", anim._pos_inimigo(k) + Vector3(0, 0, 0.3), {"scale": 0.3, "_fica": true})

func curar_veneno(k: int) -> void:
	if not veneno.has(k):
		return
	var v: Dictionary = veneno[k]
	for chave in ["bolhas", "gotas"]:
		if v.has(chave) and is_instance_valid(v[chave]):
			var e: CPUParticles3D = v[chave]
			e.emitting = false
			get_tree().create_timer(e.lifetime + 0.2).timeout.connect(e.queue_free)
	if v.has("nevoa") and is_instance_valid(v.nevoa):
		_dispersar(v.nevoa)
	var spr = anim._spr_inimigo(k)
	if spr:
		spr.modulate = Color.WHITE
	veneno.erase(k)
	anim.hud.status_inimigo(k, "veneno", 0)

func _emissor_veneno(no: Node3D, bolhas: bool) -> CPUParticles3D:
	if _tex_bolha == null:
		_bolhas_corte(Vector3(0, -100, 0), Vector3(0, -100, 0), 1)   # cria a textura da bolha
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 6
	p.lifetime = 1.6 if bolhas else 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.45, 0.7, 0.1)
	if bolhas:
		p.direction = Vector3(0, 1, 0)
		p.spread = 20.0
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.5
		p.gravity = Vector3(0, 0.25, 0)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.3
	else:
		# gotas pingando do corpo
		p.direction = Vector3(0, -1, 0)
		p.spread = 5.0
		p.initial_velocity_min = 0.0
		p.initial_velocity_max = 0.2
		p.gravity = Vector3(0, -4.0, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 0.8
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.3))
	curva.add_point(Vector2(0.2, 1.0))
	curva.add_point(Vector2(0.85, 1.0))
	curva.add_point(Vector2(1, 1.5 if bolhas else 0.4))
	p.scale_amount_curve = curva
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.15, Color(1, 1, 1, 0.9))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11) if bolhas else Vector2(0.06, 0.09)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _tex_bolha if bolhas else _textura_radial([[0.0, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]])
	mt.albedo_color = Color(1.4, 2.0, 1.0) if bolhas else Color(0.8, 1.8, 0.5)
	q.material = mt
	p.mesh = q
	no.add_child(p)
	p.position = Vector3(0, 1.1, 0.35)
	p.emitting = true
	return p

func _inimigo_em(pos: Vector3) -> int:
	var hud = anim.hud
	for k in hud.inimigos.size():
		if (hud.inimigos[k].no3d as Node3D).global_position.distance_to(pos) < 0.3:
			return k
	return -1

# tom verde pulsando nos envenenados (mais forte com mais acumulos); o flash de dano passa por cima
func _process(_delta: float) -> void:
	if veneno.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0
	for k in veneno.keys():
		var e: Dictionary = anim.hud.inimigos[k]
		var spr = anim._spr_inimigo(k)
		if e.get("morto", false) or spr == null:
			curar_veneno(k)
			continue
		if spr.modulate.r > 1.01 or spr.modulate.g > 1.01:
			continue   # flash de dano acontecendo
		var n: int = veneno[k].n
		var f := (0.5 + 0.5 * sin(t * 3.2 + k)) * (0.12 + 0.05 * n)
		spr.modulate = Color(1.0 - f, 1.0, 1.0 - f * 1.3)

# ---------------------------------------------------------------- kit do Caesar (base 3D)
const OURO := Color(1.0, 0.85, 0.45)
var furacao_nuvem: Node

# Disparo da Mini-Besta / contra-ataque do aparar: virote verde voando
func _virote_voo(d: Dictionary) -> void:
	var de: Vector3 = d.de
	var para: Vector3 = d.para
	var dur: float = d.dur
	var no := Node3D.new()
	cena.add_child(no)
	no.global_position = de
	# haste: risco brilhante esticado na direcao do voo
	var haste := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 0.09)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.albedo_color = Color(1.6, 2.2, 1.2)
	q.material = mt
	haste.mesh = q
	no.add_child(haste)
	var dir := para - de
	haste.rotation.z = atan2(dir.y, dir.x)
	_rastro_particulas(no, VERDE, 0.12, Color(0.8, 1.0, 0.6, 0.8))
	var l := OmniLight3D.new()
	l.light_color = VERDE
	l.light_energy = 4.0
	l.omni_range = 3.0
	no.add_child(l)
	# boca da besta: so um estalo de luz verde (sem estouro em cima do proprio Caesar)
	_luz(de, VERDE, 6.0, 3.0, 0.15)
	_faiscas(de, VERDE, 8)
	_rastro_3d(de, para, VERDE, 0.25)
	var tw := no.create_tween()
	tw.tween_property(no, "global_position", para, dur)
	tw.tween_callback(haste.queue_free)
	tw.tween_interval(0.4)
	tw.tween_callback(no.queue_free)

func _virote_impacto(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	if d.has("alvo"):
		envenenar(int(d.alvo), 2)
		anim.hud.status_inimigo(int(d.alvo), "lentidao", 2)
	var c := p + Vector3(0, 1.1, 0.5)
	_fx3("impacto_virote", c, {"scale": 0.8})
	_luz(c + Vector3(0, 0, 0.4), VERDE, 9.0, 5.0, 0.25)
	_bolhas_corte(c + Vector3(-0.5, 0.1, 0.1), c + Vector3(0.5, -0.1, 0.1), 10, 0.8)
	_clarao(Color(0.7, 1.0, 0.5), 0.15, 0.12)

# Furacao de Cortes Toxicos: nuvem no grupo + um giro de corte a cada volta
# Furacao de Cortes Toxicos (manual: 3 a 4 golpes em area; espalha o Veneno de um infectado)
# - um tornado verde gira no centro do grupo durante a habilidade;
# - a cada volta: corte em anel no centro, meia-lua em cada inimigo, e o veneno de quem ja
#   esta infectado salta (rastro verde) para os outros; o ultimo golpe fecha com um X.
var furacao_tornado: Node3D
var _tex_espiral: ImageTexture

func _furacao_inicio(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	furacao_tornado = _tornado(c + Vector3(0, 0, 0.3))
	furacao_nuvem = await _fx3("nuvem_veneno", c + Vector3(0, 0.2, 0.3), {"scale": 1.3, "_fica": true})
	_luz(c + Vector3(0, 1.2, 1.0), VERDE, 5.0, 6.0, 0.4)

func _espiral() -> ImageTexture:
	if _tex_espiral:
		return _tex_espiral
	var tam := 256
	var img := Image.create(tam, tam, false, Image.FORMAT_RGBA8)
	for y in tam:
		for x in tam:
			var dx := (x - tam * 0.5) / (tam * 0.5)
			var dy := (y - tam * 0.5) / (tam * 0.5)
			var r := sqrt(dx * dx + dy * dy)
			if r > 1.0 or r < 0.18:
				continue
			var ang := atan2(dy, dx)
			# 3 bracos de espiral que afinam para fora
			var braco := pow(0.5 + 0.5 * cos(3.0 * ang + r * 7.0), 6.0)
			var borda := smoothstep(1.0, 0.75, r) * smoothstep(0.18, 0.35, r)
			var a := clampf(braco * borda, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_tex_espiral = ImageTexture.create_from_image(img)
	return _tex_espiral

# tornado: tres espirais deitadas, empilhadas, girando rapido e ficando maiores para cima
func _tornado(base: Vector3) -> Node3D:
	var no := Node3D.new()
	cena.add_child(no)
	no.global_position = base
	for k in 4:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		var raio := 1.2 + 0.55 * k
		q.size = Vector2(raio * 2.0, raio * 2.0)
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.albedo_texture = _espiral()
		mt.albedo_color = Color(0.6, 1.8, 0.45, 0.55 - 0.08 * k)
		q.material = mt
		m.mesh = q
		m.rotation.x = -PI * 0.5   # deitada no chao
		m.position.y = 0.25 + 0.6 * k
		no.add_child(m)
		var tw := m.create_tween().set_loops()
		tw.tween_property(m, "rotation:y", (-1.0 if k % 2 else 1.0) * TAU, 0.45 + 0.1 * k).as_relative()
	# entra crescendo
	no.scale = Vector3(0.2, 0.2, 0.2)
	no.create_tween().tween_property(no, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return no

func _fechar_tornado() -> void:
	if furacao_tornado and is_instance_valid(furacao_tornado):
		var no := furacao_tornado
		var tw := no.create_tween().set_parallel()
		tw.tween_property(no, "scale", Vector3(1.8, 0.4, 1.8), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for g in _geometrias(no):
			tw.tween_property(g, "transparency", 1.0, 0.5)
		tw.chain().tween_callback(no.queue_free)
	furacao_tornado = null

func _furacao_giro(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	var n: int = d.n
	var ultimo: bool = d.ultimo
	var tam := 3.2 if ultimo else 2.4
	# corte em anel no centro do grupo, cada volta numa inclinacao
	_fx3("giro_veneno", c + Vector3(0, 1.1, 0.4), {"scale": tam, "seed": n}, 0.0, Vector3(0.25 * sin(n * 1.7), n * 1.1, 0.2 * cos(n * 2.3)))
	# o tornado da um pulo a cada volta
	if furacao_tornado and is_instance_valid(furacao_tornado):
		var tw := furacao_tornado.create_tween()
		tw.tween_property(furacao_tornado, "scale", Vector3(1.25, 1.1, 1.25), 0.06)
		tw.tween_property(furacao_tornado, "scale", Vector3.ONE, 0.2)
	# um corte verde em cada inimigo vivo, alternando o lado
	var lado := 1.0 if n % 2 == 0 else -1.0
	for a in d.alvos_pos:
		var ap: Vector3 = a
		var giro := 0.0 if lado > 0 else PI
		_fx3("corte_veneno", ap + Vector3(0, 1.2, 0.5), {"scale": 1.3, "seed": n}, 0.04, Vector3(0, giro, 0.5 * lado))
		_bolhas_corte(ap + Vector3(-0.8, 1.2 + 0.15 * lado, 0.6), ap + Vector3(0.8, 1.2 - 0.15 * lado, 0.6), 5)
	# espalha o veneno: de cada infectado, um rastro verde salta para quem ainda nao tem
	_espalhar_veneno(d.alvos_pos)
	_luz(c + Vector3(0, 1.2, 1.0), VERDE, 8.0 if ultimo else 5.0, 6.0, 0.15)
	if ultimo:
		_fx3("x_veneno", c + Vector3(0, 1.1, 0.5), {"scale": 1.4})
		_clarao(Color(0.7, 1.0, 0.5), 0.3, 0.2)
		_fechar_tornado()
		if furacao_nuvem:
			get_tree().create_timer(0.8).timeout.connect(_encerrar.bind(furacao_nuvem))
			furacao_nuvem = null
	else:
		_clarao(Color(0.7, 1.0, 0.5), 0.06, 0.08)

func _espalhar_veneno(alvos_pos: Array) -> void:
	var ks: Array = []
	for a in alvos_pos:
		var k := _inimigo_em(a)
		if k >= 0:
			ks.append(k)
	var fontes: Array = []
	for k in ks:
		if veneno.has(k):
			fontes.append(k)
	if fontes.is_empty():
		return
	for k in ks:
		if veneno.has(k):
			continue
		# a fonte mais perto passa o veneno
		var melhor: int = fontes[0]
		for f in fontes:
			if anim._pos_inimigo(f).distance_to(anim._pos_inimigo(k)) < anim._pos_inimigo(melhor).distance_to(anim._pos_inimigo(k)):
				melhor = f
		var de: Vector3 = anim._pos_inimigo(melhor) + Vector3(0, 1.3, 0.5)
		var para: Vector3 = anim._pos_inimigo(k) + Vector3(0, 1.3, 0.5)
		_salto_veneno(de, para, k)

# gota de veneno que pula em arco de um inimigo para o outro e contamina na chegada
func _salto_veneno(de: Vector3, para: Vector3, k: int) -> void:
	var gota := Node3D.new()
	cena.add_child(gota)
	gota.global_position = de
	var halo := MeshInstance3D.new()
	halo.mesh = _quad_brilho(0.35)
	(halo.mesh as QuadMesh).material = (halo.mesh as QuadMesh).material.duplicate()
	((halo.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(0.7, 2.0, 0.5)
	gota.add_child(halo)
	_rastro_particulas(gota, VERDE, 0.1, Color(0.7, 1.0, 0.5, 0.8))
	var meio := (de + para) * 0.5 + Vector3(0, 1.2, 0)
	var tw := gota.create_tween()
	tw.tween_method(_arco_gota.bind(gota, de, meio, para), 0.0, 1.0, 0.35)
	tw.tween_callback(_chegou_gota.bind(k, halo))
	tw.tween_interval(0.4)
	tw.tween_callback(gota.queue_free)

func _arco_gota(t: float, gota: Node3D, de: Vector3, meio: Vector3, para: Vector3) -> void:
	if is_instance_valid(gota):
		gota.global_position = de.lerp(meio, t).lerp(meio.lerp(para, t), t)

func _chegou_gota(k: int, halo: Node) -> void:
	envenenar(k, 1)
	if is_instance_valid(halo):
		halo.queue_free()

# QTE aparar: faisca de metal na lamina
func _aparar(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	_fx3("faisca_aparar", p, {"scale": 0.55})
	_luz(p + Vector3(0, 0, 0.4), OURO, 10.0, 4.0, 0.2)
	_clarao(Color(1, 0.95, 0.8), 0.25, 0.1)

# item: brilho de cura ao terminar de beber
func _cura(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	_fx3("cura_item", p + Vector3(0, 0.05, 0.3), {"scale": 0.9})
	_luz(p + Vector3(0, 1.0, 0.8), Color(0.5, 1.0, 0.6), 4.0, 4.0, 0.8)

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
	# (VFXLibrary.end apaga efeito em loop na hora: por isso a fumaca sumia de repente)
	if is_instance_valid(n):
		_dispersar(n)

# fumaca se espalhando: cresce, sobe um pouco e vai ficando transparente ate sumir
func _dispersar(n, dur := 3.5) -> void:
	if not (is_instance_valid(n) and n is Node3D):
		return
	var no := n as Node3D
	var tw := no.create_tween().set_parallel()
	tw.tween_property(no, "scale", no.scale * 1.5, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(no, "position:y", no.position.y + 0.4, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for g in _geometrias(no):
		tw.tween_property(g, "transparency", 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(no.queue_free)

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
	var dist := maxf(0.1, Vector3(para.x - de.x, para.y - de.y, para.z - de.z).length())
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
	var dx := para.x - de.x
	m.rotation.z = signf(dx) * atan2(para.y - de.y, absf(dx))   # passagens na diagonal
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

func _rastro_particulas(pai: Node3D, cor: Color, tam := 0.35, inicio := Color(1.0, 0.85, 1.0, 1.0)) -> void:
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
	p.mesh = _quad_brilho(tam)
	var g := Gradient.new()
	g.set_color(0, inicio)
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
