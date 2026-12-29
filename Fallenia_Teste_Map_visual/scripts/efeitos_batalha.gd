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
	"guinaven:ult": "mescla",    # Sussurro do Vazio (raios do buraco: V compara 3D / pixel / mescla)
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
	if k == "TritaoEscaramucador:ataque": _ataque_escaramucador(d)
	elif k == "TritaoSentinelaCoral:ataque": _ataque_sentinela(d)
	elif k == "TritaoMagaProfundezas:ataque": _ataque_maga(d)
	elif k == "TritaoCantoraMares:ataque": _ataque_cantora(d)
	elif k == "TritaoBruxoAbissal:ataque": _ataque_bruxo(d)
	elif k == "TritaoGiganteMares:ataque": _ataque_gigante(d)
	elif k == "BandidoLamina:ataque": _ataque_lamina(d)
	elif k == "BandidoArqueiro:ataque": _ataque_arqueiro(d)
	elif k == "BandidoBrutamontes:ataque": _ataque_brutamontes(d)
	elif k == "EncrenqueiroBarbudo:ataque": _ataque_barbudo(d)
	elif k == "EncrenqueiroGordo:ataque": _ataque_gordo(d)
	elif k == "EncrenqueiroMagro:ataque": _ataque_magro(d)
	elif k == "LoboCinza:ataque": _ataque_lobo_cinza(d)
	elif k == "LoboPreto:ataque": _ataque_lobo_preto(d)
	elif k == "Aranha:ataque": _ataque_aranha(d)
	elif k == "AranhaCristal:ataque": _ataque_aranha_cristal(d)
	elif k == "Escorpiao:ataque": _ataque_escorpiao(d)
	elif k == "EscorpiaoCristal:ataque": _ataque_escorpiao_cristal(d)
	elif k == "BandidoChefe:inicio": _foco_miniboss(true)
	elif k == "BandidoChefe:ataque": _ataque_bandido_chefe(d)
	elif k == "TritaoCapitao:inicio": _foco_miniboss(true)
	elif k == "TritaoCapitao:ataque": _ataque_capitao(d)
	elif k == "MatriarcaCristalina:inicio" and d.get("acao", "") in ["ataque", "ferroada"]:
		_foco_miniboss(true)
		_surto_furia(d)
	elif k == "MatriarcaCristalina:ataque": _ataque_matriarca(d)
	elif k == "MatriarcaCristalina:ferroada": _ferroada_matriarca(d)
	elif k == "MatriarcaCristalina:teia": _teia_matriarca(d)
	elif k == "MatriarcaCristalina:inicio" and d.get("acao", "") == "teia": _surto_furia(d)
	elif k == "MatriarcaCristalina:inicio" and d.get("acao", "") == "invocar": _invocar_carga(d)
	elif k == "MatriarcaCristalina:invocar": _invocar_chamado(d)
	elif k == "MatriarcaCristalina:inicio" and d.get("acao", "") == "chuva_cristais":
		_surto_furia(d)
		_chuva_carga(d)
	elif k == "MatriarcaCristalina:chuva_cristais": _chuva_cristais(d)
	elif k == "MatriarcaCristalina:inicio_fase2": _furia_inicio(d)
	elif k == "MatriarcaCristalina:break": _break_matriarca(d)
	elif k == "MatriarcaCristalina:entrada": _entrada_matriarca(d)
	elif k == "MatriarcaCristalina:inicio_derrota": _derrota_inicio(d)
	elif k == "MatriarcaCristalina:derrota": _derrota_matriarca(d)
	elif k == "MatriarcaCristalina:furia": _furia_matriarca(d)
	elif k == "MatriarcaCristalina:inicio_fase1": _aura_furia(d.spr, false)
	elif k == "caesar:teleporte": _teleporte(d, acao)
	elif k == "caesar:golpe": _laminas_gemeas(d)
	elif k == "caesar:passagem": _passagem(d)
	elif k == "caesar:x": _corte_x(d)
	elif k == "guinaven:lancar" and acao == "ataque": _chama(d)
	elif k == "guinaven:impacto" and acao == "ataque": _explosao_roxa(d)
	elif k == "guinaven:inicio" and acao == "ult": _vazio_inicio(d)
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
	elif k == "guinaven:carga": _fogo_carga(d)
	elif k == "guinaven:bola_fogo": _bola_fogo(d)
	elif k == "guinaven:explosao_fogo": _explosao_fogo(d)
	elif k == "guinaven:raio_inicio": _raio_inicio(d)
	elif k == "guinaven:raio_tick": _raio_tick(d)
	elif k == "guinaven:raio_fim": _raio_fim(d)
	elif k == "guinaven:barreira": _barreira(d)
	elif nome == "cura": _cura(d)
	elif k == "lucratis:machadada": _machadada(d)
	elif k == "lucratis:batida": _batida_peito(d)
	elif k == "lucratis:grito": _grito_provocar(d)
	elif k == "lucratis:cravar": _avalanche_impacto(d)
	elif k == "lucratis:ult_carga": _avalanche_carga(d)
	elif k == "lucratis:ult_salto": _avalanche_salto(d)
	elif k == "lucratis:ult_estrela": _avalanche_estrela(d)
	elif k == "lucratis:espinhos": _avalanche_espinhos(d)
	elif k == "lucratis:ult_fim": _avalanche_fim()
	elif k == "lucratis:ult_apice": _avalanche_apice(d)
	elif k == "lucratis:close_final": _avalanche_close_final()
	elif k == "lucratis:ult_queda": _avalanche_queda(d)
	elif k == "lucratis:congelar": _avalanche_congelar(d)
	elif k == "lucratis:estilhacar": _avalanche_estilhacar(d)
	elif k == "lucratis:protecao": _avalanche_protecao(d)
	elif k == "lucratis:contra": _contra_lucratis(d)
	elif k == "lucratis:bloqueio": _bloqueio_ferro(d)
	elif k == "lucratis:segura": _bloqueio_segura(d)
	elif k == "lucratis:carga" and acao == "hab2": _retaliacao_carga(d)
	elif k == "lucratis:erguer" and acao == "hab2": _retaliacao_erguer(d)
	elif k == "lucratis:golpe" and acao == "hab2": _retaliacao_golpe(d)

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
# Chama das Trevas (ataque basico): chama NEGRA. Sai da chama do sprite no quadro 12, do mesmo
# tamanho; corpo preto-violeta com contorno magenta (paleta do sprite), pixel art; impacto 3D.
func _paleta_negra(mt: ShaderMaterial) -> void:
	# de fora (pouco calor) para dentro: borda violeta, contorno magenta, brilho claro, e o centro vai escurecendo
	mt.set_shader_parameter("k0", Vector3(0.541, 0.141, 0.765))   # #8a24c3
	mt.set_shader_parameter("k1", Vector3(0.800, 0.298, 0.925))   # #cc4cec
	mt.set_shader_parameter("k2", Vector3(0.227, 0.055, 0.361))   # #3a0e5c
	mt.set_shader_parameter("k3", Vector3(0.122, 0.027, 0.188))   # #1f0730
	mt.set_shader_parameter("k4", Vector3(0.071, 0.016, 0.110))   # #12041c
	mt.set_shader_parameter("k5", Vector3(0.039, 0.008, 0.059))   # #0a020f
	mt.set_shader_parameter("ganho", 1.0)

func _chama(d: Dictionary) -> void:
	var de: Vector3 = d.de
	var para: Vector3 = d.para
	var dur: float = d.dur
	var bola := _criar_bola_fogo(de, d.get("escala", 1.0), true)
	var mt: ShaderMaterial = bola.get_node("Chama").material_override
	mt.set_shader_parameter("raio", 0.13)
	var dir := Vector2(de.x - para.x, de.y - para.y).normalized()
	mt.set_shader_parameter("cauda", dir)
	mt.set_shader_parameter("comp_cauda", 0.32)
	mt.set_shader_parameter("vel", 1.8)
	(bola.get_node("Luz") as OmniLight3D).light_energy = 1.2
	var brasas := bola.get_node("Brasas") as CPUParticles3D
	brasas.amount = 24
	brasas.emission_sphere_radius = 0.12
	brasas.direction = Vector3(dir.x, dir.y + 0.3, 0)
	brasas.emitting = true
	var tw := bola.create_tween()
	tw.tween_property(bola, "global_position", para, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_bola_fogo_chegou.bind(bola))

func _explosao_roxa(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var c := p + Vector3(0, 1.1, 0.5)
	var esc: float = anim.escala
	_explosao_pixel(c, 0.6, 0.7, esc, true)
	_fx3("trevas_impacto", c, {"scale": 0.75})
	_luz(c + Vector3(0, 0.2, 0.5), Color(0.7, 0.25, 1.0), 8.0, 5.0, 0.3)
	_clarao(Color(0.6, 0.3, 0.9), 0.2, 0.12)
	_hit_stop(0.06)

# ---------------------------------------------------------------- ultimate do Caesar: corte longo e teia
const TEIA_DESDE := 28   # a partir desta passagem o corte fica no ar formando a teia que estoura no X
var _tex_corte: GradientTexture2D
var teia: Array = []

func _corte_longo(centro: Vector3, lado: float, incl := 0.0, comp := 5.5, fica := false, cores := []) -> void:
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
	for camada in (cores if not cores.is_empty() else [[0.55, Color(0.9, 2.4, 0.5, 0.9)], [0.12, Color(2.5, 3.0, 2.2, 1.0)]]):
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

# fim da ultimate da Guinaven: close nos olhos dela com a frase, em roxo, e some sozinho
func _close_guinaven(frase_txt: String) -> void:
	var hud = anim.hud
	var tam := get_viewport().get_visible_rect().size
	_camada_tela()
	_fechar_close()
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)
	close_no = Control.new()
	close_no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_no.size = tam
	camada.add_child(close_no)
	var alt := tam.y * 0.42
	var faixa := Control.new()
	faixa.clip_contents = true
	faixa.position = Vector2(0, tam.y * 0.5 - alt * 0.5)
	faixa.size = Vector2(tam.x, alt)
	close_no.add_child(faixa)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.0, 0.04, 0.96)
	fundo.size = faixa.size
	faixa.add_child(fundo)
	var olhos := TextureRect.new()
	olhos.texture = hud._tex("corte_guinaven_vazio")   # olhos roxos do Vazio, como na animacao da ultimate
	olhos.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	olhos.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	olhos.size = Vector2(tam.x * 1.15, alt * 1.15)
	olhos.position = Vector2(-tam.x * 0.075, -alt * 0.075)
	olhos.pivot_offset = olhos.size * 0.5
	olhos.modulate = Color(0.95, 0.85, 1.1)
	faixa.add_child(olhos)
	for y in [0.0, alt - 6.0]:
		var b := ColorRect.new()
		b.color = Color(0.78, 0.3, 1.0)
		b.position = Vector2(0, y)
		b.size = Vector2(tam.x, 6)
		faixa.add_child(b)
	var frase := Label.new()
	frase.text = frase_txt
	frase.add_theme_font_override("font", hud.f_italico)
	frase.add_theme_font_size_override("font_size", 46)
	frase.add_theme_color_override("font_color", Color(0.95, 0.88, 1.0))
	frase.add_theme_color_override("font_outline_color", Color(0.04, 0.0, 0.08))
	frase.add_theme_constant_override("outline_size", 10)
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frase.size = Vector2(tam.x, 60)
	frase.position = Vector2(0, tam.y * 0.5 + alt * 0.5 + 24)
	frase.modulate.a = 0.0
	close_no.add_child(frase)
	# entra da direita (lado dela), aproxima devagar, a frase aparece; um brilho roxo varre os olhos
	faixa.position.x = tam.x
	var tw := close_no.create_tween()
	tw.tween_property(faixa, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(olhos, "scale", Vector2(1.08, 1.08), 1.4)
	tw.parallel().tween_property(frase, "modulate:a", 1.0, 0.35).set_delay(0.3)
	var risco := ColorRect.new()
	risco.material = mat_add
	risco.color = Color(0.7, 0.3, 1.0, 0.7)
	risco.size = Vector2(tam.x * 0.08, alt)
	risco.position = Vector2(tam.x * 1.05, 0)
	faixa.add_child(risco)
	tw.parallel().tween_property(risco, "position:x", -tam.x * 0.1, 0.4).set_delay(0.9)
	# segura e some
	tw.tween_interval(0.5)
	tw.tween_property(close_no, "modulate:a", 0.0, 0.35)
	tw.tween_callback(_fechar_close)

func _close_lucratis(frase_txt: String) -> void:
	var hud = anim.hud
	var tam := get_viewport().get_visible_rect().size
	_camada_tela()
	_fechar_close()
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)
	close_no = Control.new()
	close_no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_no.size = tam
	camada.add_child(close_no)
	var alt := tam.y * 0.42
	var faixa := Control.new()
	faixa.clip_contents = true
	faixa.position = Vector2(0, tam.y * 0.5 - alt * 0.5)
	faixa.size = Vector2(tam.x, alt)
	close_no.add_child(faixa)
	var fundo := ColorRect.new()
	fundo.color = Color(0.0, 0.02, 0.05, 0.96)
	fundo.size = faixa.size
	faixa.add_child(fundo)
	var olhos := TextureRect.new()
	olhos.texture = hud._tex("corte_lucratis")
	olhos.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	olhos.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	olhos.size = Vector2(tam.x * 1.15, alt * 1.15)
	olhos.position = Vector2(-tam.x * 0.075, -alt * 0.075)
	olhos.pivot_offset = olhos.size * 0.5
	olhos.modulate = Color(0.82, 0.95, 1.15)
	faixa.add_child(olhos)
	for y in [0.0, alt - 6.0]:
		var b := ColorRect.new()
		b.color = Color(0.23, 0.89, 0.97)
		b.position = Vector2(0, y)
		b.size = Vector2(tam.x, 6)
		faixa.add_child(b)
	var frase := Label.new()
	frase.text = frase_txt
	frase.add_theme_font_override("font", hud.f_italico)
	frase.add_theme_font_size_override("font_size", 46)
	frase.add_theme_color_override("font_color", Color(0.9, 0.98, 1.0))
	frase.add_theme_color_override("font_outline_color", Color(0.0, 0.04, 0.08))
	frase.add_theme_constant_override("outline_size", 10)
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frase.size = Vector2(tam.x, 60)
	frase.position = Vector2(0, tam.y * 0.5 + alt * 0.5 + 24)
	frase.modulate.a = 0.0
	close_no.add_child(frase)
	# entra da direita (lado dela), aproxima devagar, a frase aparece; um brilho roxo varre os olhos
	faixa.position.x = tam.x
	var tw := close_no.create_tween()
	tw.tween_property(faixa, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(olhos, "scale", Vector2(1.08, 1.08), 1.4)
	tw.parallel().tween_property(frase, "modulate:a", 1.0, 0.35).set_delay(0.3)
	var risco := ColorRect.new()
	risco.material = mat_add
	risco.color = Color(0.5, 0.9, 1.0, 0.7)
	risco.size = Vector2(tam.x * 0.08, alt)
	risco.position = Vector2(tam.x * 1.05, 0)
	faixa.add_child(risco)
	tw.parallel().tween_property(risco, "position:x", -tam.x * 0.1, 0.4).set_delay(0.9)
	# segura e some
	tw.tween_interval(0.5)
	tw.tween_property(close_no, "modulate:a", 0.0, 0.35)
	tw.tween_callback(_fechar_close)

func _fechar_close() -> void:
	if close_no and is_instance_valid(close_no):
		close_no.get_parent().queue_free()
	close_no = null

# quadro de impacto (tela escura com raios claros, na cor do heroi) no golpe principal das habilidades
# e no bloqueio perfeito; nunca nos ataques basicos
# mesma tecnica do Disparo da Mini-Besta e da defesa do Caesar: o efeito de impacto 3D completo
# (linhas se fechando, estrela de luz, quadro de impacto, choque, distorcao, faiscas) na cor do heroi
func _quadro_impacto(heroi: String, pos: Vector3) -> void:
	var n = await _fx3("quadro_impacto_" + heroi, pos, {"scale": 1.5})
	_hit_stop_quando_quadro(n, 0.22)

# espera o quadro de impacto aparecer de verdade na tela e so entao congela. Em PC lento (5 fps)
# cada quadro do jogo pula ~0,2 s e a janela do quadro (0,16 s) passava inteira entre dois quadros;
# por isso, ate ele aparecer, o tempo do jogo anda no maximo ~0,04 s por quadro (uma camera lenta
# curtinha antes do golpe, que tambem ajuda a sentir o peso).
func _hit_stop_quando_quadro(n, dur: float) -> void:
	var orig := Engine.time_scale
	var t0 := Time.get_ticks_msec()
	var antes := t0
	var tempo_fx := 0.0   # quanto o efeito ja andou (tempo do jogo)
	while Time.get_ticks_msec() - t0 < 1500:
		if not is_instance_valid(n):
			break
		# congela so quando o quadro ja esta na tela E a estrela do golpe ja cresceu (~0,14 s do efeito;
		# o quadro vai de 0,085 a 0,245): antes disso o recorte por brilho fica vazio, so com as linhas
		if tempo_fx >= 0.14:
			for c in (n as Node).find_children("impact_frame", "CanvasLayer", true, false):
				var r := c.get_child(0) as ColorRect
				var amt = r.material.get_shader_parameter("u_amount") if r and r.material else null
				if amt != null and float(amt) > 0.3:
					Engine.time_scale = orig
					await _hit_stop(dur)
					# o quadro sai junto com o fim do congelamento; se ficasse, a cena voltava a andar
					# por baixo e o recorte por brilho mostrava so as linhas brancas
					if is_instance_valid(r):
						r.hide()
					return
		await get_tree().process_frame
		var agora := Time.get_ticks_msec()
		var passo := maxf((agora - antes) / 1000.0, 0.001)
		antes = agora
		tempo_fx += passo * Engine.time_scale
		Engine.time_scale = clampf(0.035 / passo, 0.05, orig) if orig > 0.1 else orig
	Engine.time_scale = orig
	_hit_stop(dur)

# o quadro de impacto dos efeitos 3D dura 1-2 quadros (~0,085 s depois do efeito nascer); com o jogo
# lento ele pode cair entre dois quadros e sumir. Este hit-stop espera ate dentro dele e segura a tela ali.
func _hit_stop_no_quadro(atraso: float, dur: float) -> void:
	await get_tree().create_timer(atraso).timeout
	_hit_stop(dur)

# congela tudo um instante no impacto (o golpe "trava" antes de estourar)
# (congeladas que se sobrepoem, ex.: dois cristais quebrando juntos, voltam ao tempo de antes da primeira)
var _hs_n := 0
var _hs_base := 1.0
func _hit_stop(dur: float) -> void:
	if _hs_n == 0:
		_hs_base = Engine.time_scale
	_hs_n += 1
	Engine.time_scale = _hs_base * 0.02
	await get_tree().create_timer(dur, true, false, true).timeout
	_hs_n -= 1
	if _hs_n <= 0:
		_hs_n = 0
		Engine.time_scale = _hs_base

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

# ---------------------------------------------------------------- kit da Guinaven (base 3D)
const LARANJA := Color(1.0, 0.55, 0.15)
const ELETRICO := Color(0.75, 0.55, 1.0)

# Chamas de Laucaris: bola de fogo de verdade (shader de chama), nao uma luz.
# Na carga a chama sobe da mao e cresce; no voo as linguas de fogo viram cauda, com brasas e fumaca.
const SH_BOLA_FOGO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec2 cauda = vec2(0.0, 1.0);
uniform float comp_cauda = 0.35;
uniform float raio = 0.2;
uniform float vel = 1.0;
uniform float semente = 0.0;
uniform float brilho = 1.0;
uniform float pixels = 168.0;   // quad de 4.2 m / 0.025 m por pixel do sprite
uniform vec3 k0 = vec3(0.929, 0.027, 0.016);
uniform vec3 k1 = vec3(0.992, 0.325, 0.008);
uniform vec3 k2 = vec3(0.988, 0.490, 0.114);
uniform vec3 k3 = vec3(0.984, 0.655, 0.220);
uniform vec3 k4 = vec3(0.996, 0.961, 0.200);
uniform vec3 k5 = vec3(0.976, 0.984, 0.431);
uniform float ganho = 0.82;

float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p){ float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++){ v += a * ruido(p); p *= 2.03; a *= 0.5; } return v; }
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0 + vec2(0.0007, 0.0013); p.y = -p.y;
	vec2 d = normalize(cauda); vec2 n = vec2(-d.y, d.x);
	float ao_longo = dot(p, d); float lado = dot(p, n);
	float t = floor(TIME * 12.0) / 12.0 * vel + semente;
	float k = clamp(ao_longo / max(comp_cauda, 0.001), 0.0, 1.0);
	float largura = mix(raio, raio * 0.12, pow(k, 0.75));
	float corpo = (ao_longo > 0.0 && ao_longo < comp_cauda) ? abs(lado) / largura : 99.0;
	float dist = min(length(p) / raio, corpo);
	vec2 q = vec2(ao_longo * 5.0 - t * 6.0, lado * 5.0);
	float nz = fbm(q + vec2(semente));
	float nz2 = fbm(p * 9.0 + vec2(t * 2.0, -t * 3.0));
	dist += (nz - 0.5) * (0.6 + 1.2 * k) + (nz2 - 0.5) * 0.35;
	float calor = 1.0 - dist - k * 0.35;
	calor = clamp(calor * 1.05, 0.0, 1.0);
	// mesma paleta e faixas duras da chama em pixel art da animacao (vermelho > laranja > amarelo)
	vec3 c = k0;
	c = mix(c, k1, step(0.22, calor));
	c = mix(c, k2, step(0.45, calor));
	c = mix(c, k3, step(0.62, calor));
	c = mix(c, k4, step(0.78, calor));
	c = mix(c, k5, step(0.93, calor));
	ALBEDO = c * brilho * ganho;   // compensa o glow da cena para bater com a cor do sprite
	ALPHA = step(0.1, calor);
}
"""
var sh_bola_fogo: Shader
var fogo_mao: Node3D

func _criar_bola_fogo(p: Vector3, esc := 1.0, negra := false) -> Node3D:
	if sh_bola_fogo == null:
		sh_bola_fogo = Shader.new()
		sh_bola_fogo.code = SH_BOLA_FOGO
	var no := Node3D.new()
	cena.add_child(no)
	no.global_position = p
	var m := MeshInstance3D.new()
	m.name = "Chama"
	var q := QuadMesh.new()
	q.size = Vector2(4.2, 4.2) * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_bola_fogo
	mt.set_shader_parameter("semente", randf() * 50.0)
	mt.set_shader_parameter("raio", 0.03)
	mt.render_priority = 10   # a chama sempre por cima da propria fumaca
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(m)
	var l := OmniLight3D.new()
	l.name = "Luz"
	l.light_color = Color(1.0, 0.5, 0.15)
	l.light_energy = 0.4
	l.omni_range = 3.5
	l.position = Vector3(0, 0, 0.6)
	no.add_child(l)
	no.add_child(_particulas_fogo("Brasas", negra))
	no.add_child(_particulas_fogo("Fumaca"))
	if negra:
		_paleta_negra(mt)
		l.light_color = Color(0.7, 0.25, 1.0)
	return no

func _textura_redonda() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t

var _gotas_cor := {}
func _tex_gota(nome: String, p: String, y: String, o: String, r: String) -> Texture2D:
	if _gotas_cor.has(nome):
		return _gotas_cor[nome]
	var cores := {"P": Color(p), "Y": Color(y), "O": Color(o), "R": Color(r)}
	var linhas := [".P.", "YPY", "YYY", "OYO", ".O.", ".R.", ".R."]
	var img := Image.create(3, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for yy in linhas.size():
		for x in 3:
			var ch: String = linhas[yy][x]
			if cores.has(ch):
				img.set_pixel(x, yy, cores[ch])
	_gotas_cor[nome] = ImageTexture.create_from_image(img)
	return _gotas_cor[nome]

var _faiscas_pixel := {}
func _tex_faisca_pixel(negra := false) -> Texture2D:
	if _faiscas_pixel.has(negra):
		return _faiscas_pixel[negra]
	var cores := {"P": Color("#f9fb6e"), "Y": Color("#fef533"), "O": Color("#fd5302"), "R": Color("#ed0704")}
	if negra:   # chama negra: centro escuro com contorno magenta
		cores = {"P": Color("#e280e8"), "Y": Color("#cc4cec"), "O": Color("#3a0e5c"), "R": Color("#1a0628")}
	var linhas := [".P.", "YPY", "YYY", "OYO", ".O.", ".R.", ".R."]
	var img := Image.create(3, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in linhas.size():
		for x in 3:
			var ch: String = linhas[y][x]
			if cores.has(ch):
				img.set_pixel(x, y, cores[ch])
	_faiscas_pixel[negra] = ImageTexture.create_from_image(img)
	return _faiscas_pixel[negra]

func _particulas_fogo(tipo: String, negra := false) -> CPUParticles3D:
	var pt := CPUParticles3D.new()
	pt.name = tipo
	pt.emitting = false
	pt.local_coords = false
	var q := QuadMesh.new()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _textura_redonda()
	var g := Gradient.new()
	mt.render_priority = 11 if tipo == "Brasas" else -2
	if tipo == "Brasas":
		# faisca em gota de pixel art (3x7 px do sprite), alinhada ao movimento: cabeca clara, rabo vermelho
		q.size = Vector2(0.075, 0.175)
		mt.albedo_texture = _tex_faisca_pixel(negra)
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		pt.particle_flag_align_y = true
		pt.amount = 40
		pt.lifetime = 0.8
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pt.emission_sphere_radius = 0.4
		pt.direction = Vector3(0, 1, 0)
		pt.spread = 70.0
		pt.initial_velocity_min = 0.3
		pt.initial_velocity_max = 1.2
		pt.gravity = Vector3(0, 0.8, 0)
		pt.scale_amount_min = 0.4
		pt.scale_amount_max = 1.3
		# a cor ja vem da textura; aqui so escurece para o vermelho e some no fim (em degraus, como pixel art)
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1.0, 0.7, 0.5, 1))
		g.add_point(0.8, Color(1.0, 0.35, 0.3, 1))
		pt.scale_amount_min = 0.6
		pt.scale_amount_max = 1.2
	else:
		q.size = Vector2(0.8, 0.8)
		pt.amount = 26
		pt.lifetime = 1.1
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pt.emission_sphere_radius = 0.3
		pt.direction = Vector3(0, 1, 0)
		pt.spread = 40.0
		pt.initial_velocity_min = 0.1
		pt.initial_velocity_max = 0.4
		pt.gravity = Vector3(0, 0.5, 0)
		pt.scale_amount_min = 0.6
		pt.scale_amount_max = 1.2
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.4))
		cv.add_point(Vector2(1, 1.6))
		pt.scale_amount_curve = cv
		g.set_color(0, Color(0.15, 0.08, 0.06, 0.0))
		g.set_color(1, Color(0.08, 0.07, 0.07, 0))
		g.add_point(0.15, Color(0.12, 0.07, 0.06, 0.55))
	pt.color_ramp = g
	q.material = mt
	pt.mesh = q
	return pt

# na carga a chama e a do proprio sprite (pixel art); aqui so brasas e o brilho na mao
func _fogo_carga(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var dur: float = d.dur
	if fogo_mao and is_instance_valid(fogo_mao):
		fogo_mao.queue_free()
	fogo_mao = _criar_bola_fogo(p, d.get("escala", 1.0))
	fogo_mao.get_node("Chama").visible = false
	(fogo_mao.get_node("Brasas") as CPUParticles3D).emitting = true
	var tw := fogo_mao.create_tween()
	tw.tween_property(fogo_mao.get_node("Luz"), "light_energy", 2.0, dur)

func _param_raio(v: float, mt: ShaderMaterial) -> void:
	mt.set_shader_parameter("raio", v)

# a bola sai da mao (do tamanho que a carga chegou) e voa ate o alvo, com a cauda de fogo para tras
func _bola_fogo(d: Dictionary) -> void:
	var de: Vector3 = d.de
	var para: Vector3 = d.para
	var dur: float = d.dur
	var bola := fogo_mao if (fogo_mao and is_instance_valid(fogo_mao)) else _criar_bola_fogo(de, d.get("escala", 1.0))
	fogo_mao = null
	bola.global_position = de
	var mt: ShaderMaterial = bola.get_node("Chama").material_override
	bola.get_node("Chama").visible = true
	mt.set_shader_parameter("raio", 0.26)
	(bola.get_node("Fumaca") as Node3D).position = Vector3(0, 0, -0.15)
	var dir := Vector2(de.x - para.x, de.y - para.y).normalized()
	mt.set_shader_parameter("cauda", dir)
	mt.set_shader_parameter("comp_cauda", 0.6)
	mt.set_shader_parameter("vel", 1.8)
	var brasas := bola.get_node("Brasas") as CPUParticles3D
	brasas.emitting = true
	brasas.amount = 60
	brasas.direction = Vector3(dir.x, dir.y + 0.3, 0)
	var tw := bola.create_tween()
	tw.tween_property(bola, "global_position", para, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_bola_fogo_chegou.bind(bola))

# some no impacto; brasas e fumaca ja soltas terminam a vida antes de liberar
func _bola_fogo_chegou(bola: Node3D) -> void:
	bola.get_node("Chama").visible = false
	(bola.get_node("Luz") as OmniLight3D).visible = false
	for n in ["Brasas", "Fumaca"]:
		(bola.get_node(n) as CPUParticles3D).emitting = false
	get_tree().create_timer(1.3).timeout.connect(bola.queue_free)

# explosao no alvo no mesmo estilo da bola: paleta do sprite, grade de pixels, 12 fps.
# Estoura rapido, abre em labaredas que sobem e se apaga em buracos. Pequenas nos vizinhos.
const SH_EXPLOSAO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float vida = 0.0;
uniform float pixels = 224.0;
uniform float vies = 0.0;   // chama negra: empurra o miolo para as faixas escuras
uniform vec3 k0 = vec3(0.929, 0.027, 0.016);
uniform vec3 k1 = vec3(0.992, 0.325, 0.008);
uniform vec3 k2 = vec3(0.988, 0.490, 0.114);
uniform vec3 k3 = vec3(0.984, 0.655, 0.220);
uniform vec3 k4 = vec3(0.996, 0.961, 0.200);
uniform vec3 k5 = vec3(0.976, 0.984, 0.431);
uniform float ganho = 0.82;
uniform float semente = 0.0;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p){ float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++){ v += a * ruido(p); p *= 2.03; a *= 0.5; } return v; }
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0; p.y = -p.y;
	float v = floor(vida * 14.0) / 14.0;
	float abre = 1.0 - pow(1.0 - clamp(v * 3.5, 0.0, 1.0), 3.0);
	float r = mix(0.08, 0.62, abre);
	// labaredas sobem e a massa achata embaixo com o tempo
	vec2 q = p - vec2(0.0, v * 0.35);
	q.y *= mix(1.0, 0.75, v);
	float d = length(q) / r;
	float n = fbm(p * 4.5 + vec2(semente, -v * 3.0));
	float n2 = fbm(p * 11.0 + vec2(-semente, -v * 6.0));
	d += (n - 0.5) * (0.7 + v) + (n2 - 0.5) * 0.4;
	// linguas de fogo para cima
	d -= smoothstep(0.0, 0.9, q.y / r) * (n2 * 0.5) * v * 1.4;
	float calor = 1.0 - d - v * 1.15;
	calor = clamp(calor * 1.1 + (1.0 - abre) * 0.6 + vies * step(0.08, calor), 0.0, 1.0);
	vec3 c = k0;
	c = mix(c, k1, step(0.22, calor));
	c = mix(c, k2, step(0.42, calor));
	c = mix(c, k3, step(0.58, calor));
	c = mix(c, k4, step(0.74, calor));
	c = mix(c, k5, step(0.9, calor));
	ALBEDO = c * ganho;
	ALPHA = step(0.1, calor);
}
"""
var sh_explosao: Shader
# onda de choque em pixel art: anel que abre rapido e afina, com as mesmas faixas de cor
const SH_ANEL_FOGO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float vida = 0.0;
uniform float pixels = 320.0;
uniform float deitado = 1.8;
uniform vec3 a0 = vec3(0.929, 0.027, 0.016);
uniform vec3 a1 = vec3(0.992, 0.325, 0.008);
uniform vec3 a2 = vec3(0.984, 0.655, 0.220);
uniform vec3 a3 = vec3(0.976, 0.984, 0.431);
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	p.y *= deitado;   // anel um pouco deitado
	float v = floor(vida * 14.0) / 14.0;
	float r = mix(0.15, 0.98, 1.0 - pow(1.0 - v, 3.0));
	float esp = mix(0.12, 0.015, v);
	float d = abs(length(p) - r) / esp;
	float calor = (1.0 - d) * (1.0 - v * 0.8);
	vec3 c = a0;
	c = mix(c, a1, step(0.2, calor));
	c = mix(c, a2, step(0.45, calor));
	c = mix(c, a3, step(0.7, calor));
	ALBEDO = c * 0.85;
	ALPHA = step(0.05, calor);
}
"""
var sh_anel_fogo: Shader

func _anel_fogo(c: Vector3, esc: float) -> void:
	if sh_anel_fogo == null:
		sh_anel_fogo = Shader.new()
		sh_anel_fogo.code = SH_ANEL_FOGO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 6.0) * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_anel_fogo
	mt.set_shader_parameter("pixels", 240.0)
	mt.render_priority = 9
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, 0.45)
	tw.tween_callback(m.queue_free)

func _explosao_pixel(c: Vector3, tam: float, dur: float, esc := 1.0, negra := false) -> void:
	if sh_explosao == null:
		sh_explosao = Shader.new()
		sh_explosao.code = SH_EXPLOSAO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.6, 5.6) * tam * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_explosao
	mt.set_shader_parameter("pixels", 224.0 * tam)   # mantem 1 pixel do efeito = 1 pixel do sprite
	mt.set_shader_parameter("semente", randf() * 40.0)
	mt.render_priority = 10
	if negra:
		_paleta_negra(mt)
		mt.set_shader_parameter("vies", 0.5)
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)
	_estilhacos_fogo(c, int(26 * tam), tam * esc, negra)

func _vida_explosao(v: float, mt: ShaderMaterial) -> void:
	mt.set_shader_parameter("vida", v)

# brasas quadradinhas que voam para fora e caem
func _estilhacos_fogo(c: Vector3, n: int, tam: float, negra := false) -> void:
	var pt := _particulas_fogo("Brasas", negra)
	cena.add_child(pt)
	pt.global_position = c
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = maxi(n, 6)
	pt.lifetime = 0.9
	pt.spread = 180.0
	pt.direction = Vector3(0, 1, 0)
	pt.initial_velocity_min = 2.0 * tam
	pt.initial_velocity_max = 5.0 * tam
	pt.gravity = Vector3(0, -6.0, 0)
	pt.damping_min = 2.0
	pt.damping_max = 4.0
	pt.emission_sphere_radius = 0.3 * tam
	pt.emitting = true
	get_tree().create_timer(1.4).timeout.connect(pt.queue_free)

func _explosao_fogo(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var c := p + Vector3(0, 1.0, 0.5)
	var esc: float = anim.escala
	_explosao_pixel(c, 1.0, 0.9, esc)
	_fx3("fogo_impacto", c, {"scale": 1.2})   # mistura: corpo do fogo em pixel art + impacto 3D (onda, faiscas, estilhacos, fumaca, chao queimado)
	_luz(c + Vector3(0, 0.3, 0.5), Color(1.0, 0.45, 0.1), 14.0, 8.0, 0.4)
	_clarao(Color(1.0, 0.7, 0.3), 0.35, 0.16)
	# peso do impacto: congela um instante, a camera da um soco e a tela treme
	_quadro_impacto("guinaven", c)
	anim.tremer(7, 9)
	var k_alvo: int = d.get("alvo", -1)
	if randf() < 0.5 or true:   # teste: sempre aplica para dar para ver; a regra (50%) e do sistema de batalha
		aplicar_status(k_alvo, "queimadura", 3)
	for i in d.vizinhos_pos.size():
		var vp: Vector3 = d.vizinhos_pos[i]
		_explosao_vizinho(vp + Vector3(0, 0.9, 0.5), esc)

func _explosao_vizinho(c: Vector3, esc: float) -> void:
	await get_tree().create_timer(0.1).timeout
	_explosao_pixel(c, 0.5, 0.7, esc)
	_fx3("fogo_impacto", c, {"scale": 0.55})
	_luz(c + Vector3(0, 0.2, 0.4), Color(1.0, 0.45, 0.1), 4.0, 3.5, 0.25)

# Tempestade Impetuosa: raio em 3D que continua o raio em pixel art que o sprite segura (mesma cor),
# sai da ponta dele e salta de alvo em alvo, com um fio secundario mais fino; impacto 3D em cada alvo.
const SH_RAIO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 segs[96];
uniform float intensidade = 1.0;
uniform int n_segs = 0;
uniform vec2 origem = vec2(0.0);
uniform vec2 tamanho = vec2(1.0);
uniform float px = 0.025;
uniform float largura = 1.0;
float dist_seg(vec2 p, vec2 a, vec2 b){
	vec2 ab = b - a; float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	return length(p - (a + ab * t));
}
void fragment(){
	vec2 w = origem + vec2(UV.x, 1.0 - UV.y) * tamanho;
	float d = 1e9;
	for (int i = 0; i < 96; i++){
		if (i >= n_segs) break;
		d = min(d, dist_seg(w, segs[i].xy, segs[i].zw));
	}
	d = d / px / largura;   // distancia em pixels do sprite
	if (d > 14.0) discard;
	// raio em 3D: nucleo quase branco, corpo magenta e um brilho largo que alimenta o bloom
	float nucleo = 1.0 - smoothstep(0.25, 1.0, d);
	float corpo = 1.0 - smoothstep(0.8, 2.8, d);
	float brilho = exp(-d * 0.42);
	vec3 c = vec3(0.776, 0.141, 0.949) * (corpo * 1.8 + brilho * 1.1) + vec3(1.0, 0.85, 1.0) * nucleo * 3.2;
	ALBEDO = c * intensidade;
}
"""
var sh_raio: Shader
# mesma geometria do raio, mas em pixel art (grade do sprite, faixas duras da paleta) para os detalhes
const SH_RAIO_PIXEL := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 segs[96];
uniform float intensidade = 1.0;
uniform int n_segs = 0;
uniform vec2 origem = vec2(0.0);
uniform vec2 tamanho = vec2(1.0);
uniform float px = 0.025;
uniform float largura = 1.0;
float dist_seg(vec2 p, vec2 a, vec2 b){
	vec2 ab = b - a; float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	return length(p - (a + ab * t));
}
void fragment(){
	vec2 w = origem + vec2(UV.x, 1.0 - UV.y) * tamanho;
	w = (floor(w / px) + 0.5) * px;
	float d = 1e9;
	for (int i = 0; i < 96; i++){
		if (i >= n_segs) break;
		d = min(d, dist_seg(w, segs[i].xy, segs[i].zw));
	}
	d = d / px / largura;
	if (d > 2.2) discard;
	vec3 c = vec3(0.541, 0.141, 0.765);
	c = mix(c, vec3(0.776, 0.141, 0.949), step(d, 1.4));
	c = mix(c, vec3(0.890, 0.690, 0.898), step(d, 0.6));
	ALBEDO = c * 0.9;
}
"""
var sh_raio_pixel: Shader
var raio_pontos: Array = []
var raio_esc := 1.0

func _raio_inicio(d: Dictionary) -> void:
	var de: Vector3 = d.de
	raio_esc = d.get("escala", 1.0)
	raio_pontos = [de]
	for p in d.cadeia_pos:
		raio_pontos.append((p as Vector3) + Vector3(0, 1.0 * raio_esc, 0.4))
	# salta de alvo em alvo (um apos o outro), cada chegada com impacto 3D
	for i in range(1, raio_pontos.size()):
		_desenhar_raio(raio_pontos.slice(0, i + 1), 0.12)
		_impacto_raio(raio_pontos[i], 0.8)
		_arcos_no_corpo(raio_pontos[i], 3)
		aplicar_status(d.cadeia[i - 1], "paralisia", 2)
		await get_tree().create_timer(0.09).timeout

func _raio_tick(d: Dictionary) -> void:
	if raio_pontos.size() < 2:
		return
	_desenhar_raio(raio_pontos, 0.13)
	# cabeca do cajado: brilho pulsando e estalos
	var ponta: Vector3 = raio_pontos[0]
	_desenhar_raio([ponta, ponta], 0.13, randf_range(2.2, 3.4), false)
	_luz(ponta + Vector3(0, 0, 0.4), Color(0.8, 0.35, 1.0), randf_range(2.0, 4.0), 2.5, 0.12)
	if randf() < 0.5:
		_faiscas(ponta, ELETRICO, 2)
	for i in range(1, raio_pontos.size()):
		var alvo: Vector3 = raio_pontos[i]
		_arcos_no_corpo(alvo, 2)
		if randf() < 0.6:
			_faiscas(alvo, ELETRICO, 3)
		# luz roxa piscando no chao embaixo do alvo
		_luz(Vector3(alvo.x, 0.25 * raio_esc, alvo.z + 0.3), Color(0.7, 0.25, 1.0), randf_range(3.0, 6.0), 3.0, 0.1)

# arcos curtos correndo pelo corpo do alvo (fica na profundidade dele)
func _arcos_no_corpo(c: Vector3, n: int) -> void:
	for _i in n:
		var a := c + Vector3(randf_range(-0.5, 0.5), randf_range(-0.8, 0.7), 0.15) * raio_esc
		var b := a + Vector3(randf_range(-0.6, 0.6), randf_range(-0.5, 0.5), 0) * raio_esc
		_desenhar_raio([a, b], randf_range(0.08, 0.16), 1.0, false, true)   # detalhe em pixel art

# golpe final: raios em estrela estourando de cada alvo
func _estrela_raios(c: Vector3) -> void:
	var n := 6
	var giro := randf() * TAU
	for i in n:
		var ang := giro + TAU * i / n + randf_range(-0.25, 0.25)
		var comp := randf_range(0.9, 1.6) * raio_esc
		var fim := c + Vector3(cos(ang), sin(ang), 0) * comp
		_desenhar_raio([c, fim], 0.25, 1.3, false, true)   # estrela em pixel art

# estalos que sobram depois que o raio some
func _estalos_residuais(pontos: Array) -> void:
	for _t in 5:
		await get_tree().create_timer(randf_range(0.08, 0.16)).timeout
		for i in range(1, pontos.size()):
			if randf() < 0.55:
				_arcos_no_corpo(pontos[i], 1)
				_faiscas(pontos[i], ELETRICO, 2)

func _raio_fim(d: Dictionary) -> void:
	if raio_pontos.size() < 2:
		return
	_desenhar_raio(raio_pontos, 0.25, 1.8)
	_desenhar_raio([raio_pontos[0], raio_pontos[0]], 0.25, 5.0, false)
	for i in range(1, raio_pontos.size()):
		_impacto_raio(raio_pontos[i], 1.2)
		_estrela_raios(raio_pontos[i])
	_estalos_residuais(raio_pontos.duplicate())
	_clarao(Color(0.8, 0.55, 1.0), 0.28, 0.14)
	_quadro_impacto("guinaven", raio_pontos[1])
	anim.tremer(5, 7)
	raio_pontos = []

func _impacto_raio(p: Vector3, f: float) -> void:
	_fx3("raio_faisca", p, {"scale": 0.8 * f})
	_luz(p + Vector3(0, 0, 0.4), Color(0.75, 0.3, 1.0), 8.0 * f, 4.0, 0.15)

# monta o raio: trechos em zigue-zague (pontas duras, como pixel art) e alguns galhos curtos
func _segmentos_raio(pontos: Array) -> Array:
	var segs: Array = []
	var passo := 0.32 * raio_esc
	for i in range(pontos.size() - 1):
		var a: Vector3 = pontos[i]
		var b: Vector3 = pontos[i + 1]
		var a2 := Vector2(a.x, a.y)
		var b2 := Vector2(b.x, b.y)
		var dir := (b2 - a2)
		var n := maxi(3, int(dir.length() / passo))
		var normal := Vector2(-dir.y, dir.x).normalized()
		var ant := a2
		var deriva := 0.0   # caminhada aleatoria: o raio serpenteia em vez de virar uma mola
		for j in range(1, n + 1):
			var t := float(j) / n
			deriva = clampf(deriva + randf_range(-0.18, 0.18) * raio_esc, -0.45 * raio_esc, 0.45 * raio_esc)
			var quebra := randf_range(-0.06, 0.06) * raio_esc
			var desvio := 0.0 if j == n else (deriva + quebra) * sin(PI * t)
			var p := a2.lerp(b2, t) + normal * desvio
			segs.append(Vector4(ant.x, ant.y, p.x, p.y))
			if j < n and randf() < 0.22:
				var g := p
				var gdir := (dir.normalized() * 0.6 + normal * randf_range(-1.0, 1.0)).normalized()
				for _k in 2:
					var g2 := g + gdir.rotated(randf_range(-0.6, 0.6)) * randf_range(0.12, 0.22) * raio_esc
					segs.append(Vector4(g.x, g.y, g2.x, g2.y))
					g = g2
			ant = p
	return segs.slice(0, 96)

func _desenhar_raio(pontos: Array, vida: float, largura := 1.0, secundario := true, pixel := false) -> void:
	if sh_raio == null:
		sh_raio = Shader.new()
		sh_raio.code = SH_RAIO
		sh_raio_pixel = Shader.new()
		sh_raio_pixel.code = SH_RAIO_PIXEL
	# o raio e desenhado num plano so; cada ponto e levado para esse plano pela linha de visao da camera,
	# assim ele chega certinho em cada alvo mesmo com os inimigos em profundidades diferentes
	# plano do raio logo a frente da Guinaven: quem esta mais perto da camera (Caesar) fica na frente do raio
	var zs: float = (pontos[0] as Vector3).z + 0.1
	var cam := get_viewport().get_camera_3d()
	var plano: Array = []
	for p in pontos:
		var v: Vector3 = p
		if cam:
			var o3 := cam.global_position
			var t := (zs - o3.z) / (v.z - o3.z) if absf(v.z - o3.z) > 0.001 else 1.0
			v = o3 + (v - o3) * t
		plano.append(Vector3(v.x, v.y, zs))
	pontos = plano
	var segs := _segmentos_raio(pontos)
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p in pontos:
		mn = mn.min(Vector2(p.x, p.y))
		mx = mx.max(Vector2(p.x, p.y))
	var margem := Vector2.ONE * (0.4 + 14.0 * 0.025 * largura) * raio_esc   # cabe o brilho inteiro, sem cortar em quadrado
	mn -= margem
	mx += margem
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = mx - mn
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_raio_pixel if pixel else sh_raio
	var arr := PackedVector4Array()
	for sgm in segs:
		arr.append(sgm)
	while arr.size() < 96:
		arr.append(Vector4.ZERO)
	mt.set_shader_parameter("segs", arr)
	mt.set_shader_parameter("n_segs", segs.size())
	mt.set_shader_parameter("origem", mn)
	mt.set_shader_parameter("tamanho", mx - mn)
	mt.set_shader_parameter("px", 0.025 * raio_esc)
	mt.set_shader_parameter("largura", largura)
	mt.render_priority = 0   # ordena pela profundidade junto com os sprites
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = Vector3((mn.x + mx.x) * 0.5, (mn.y + mx.y) * 0.5, zs)
	get_tree().create_timer(vida).timeout.connect(m.queue_free)
	if secundario:
		# fio mais fino com outro caminho, para o raio ter volume e nao parecer uma linha so
		var m2 := m.duplicate() as MeshInstance3D
		var mt2 := mt.duplicate() as ShaderMaterial
		var segs2 := _segmentos_raio(pontos)
		var arr2 := PackedVector4Array()
		for sgm in segs2:
			arr2.append(sgm)
		while arr2.size() < 96:
			arr2.append(Vector4.ZERO)
		mt2.set_shader_parameter("segs", arr2)
		mt2.set_shader_parameter("n_segs", segs2.size())
		mt2.set_shader_parameter("largura", largura * 0.45)
		mt2.set_shader_parameter("intensidade", 0.6)
		m2.material_override = mt2
		cena.add_child(m2)
		m2.global_position = m.global_position
		get_tree().create_timer(vida * 0.7).timeout.connect(m2.queue_free)

# Barreira Arcana: o escudo e o do proprio sprite (parede magenta em pixel art com runa).
# Aqui so o impacto 3D no bloqueio: onda ondulando na superficie do escudo, faiscas para o lado do golpe,
# clarao roxo e um tranco curto.
const SH_ONDA_ESCUDO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float vida = 0.0;
uniform float aspecto = 2.4;
uniform vec3 cor_borda = vec3(0.776, 0.141, 0.949);
uniform vec3 cor_miolo = vec3(1.0, 0.85, 1.0);
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	p.x *= aspecto;   // 2.4 = elipse em pe (escudo); 1 = circulo (o quad ja da a forma)
	float r = mix(0.1, 1.0, 1.0 - pow(1.0 - vida, 2.5));
	float esp = mix(0.16, 0.03, vida);
	float d = abs(length(p) - r);
	float a = (1.0 - smoothstep(0.0, esp, d)) * (1.0 - vida);
	float miolo = (1.0 - smoothstep(0.0, esp * 0.35, d)) * (1.0 - vida);
	ALBEDO = cor_borda * a * 2.2 + cor_miolo * miolo * 2.5;
}
"""
var sh_onda_escudo: Shader

func _onda_escudo(c: Vector3, esc: float, atraso := 0.0, dur := 0.45) -> void:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	if sh_onda_escudo == null:
		sh_onda_escudo = Shader.new()
		sh_onda_escudo.code = SH_ONDA_ESCUDO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 3.2) * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_onda_escudo
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)

func _barreira(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var esc: float = anim.escala
	_onda_escudo(p, esc)
	_onda_escudo(p, esc, 0.12, 0.5)
	_fx3("barreira_impacto", p + Vector3(-0.25, 0, 0.3), {"scale": 0.4})
	_estilhacos_escudo(p + Vector3(-0.2, 0, 0.3), esc)
	_luz(p + Vector3(0, 0, 0.6), ROXO, 9.0, 4.5, 0.3)
	_clarao(Color(0.85, 0.6, 1.0), 0.2, 0.1)
	_quadro_impacto("guinaven", p)
	anim.tremer(4, 6)

# faiscas em gota (pixel art) espirrando para o lado de onde veio o golpe
func _estilhacos_escudo(c: Vector3, esc: float) -> void:
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_faisca_escudo()
	cena.add_child(pt)
	pt.global_position = c
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = 18
	pt.lifetime = 0.6
	pt.direction = Vector3(-1, 0.2, 0)
	pt.spread = 55.0
	pt.initial_velocity_min = 2.5 * esc
	pt.initial_velocity_max = 5.5 * esc
	pt.gravity = Vector3(0, -5.0, 0)
	pt.damping_min = 3.0
	pt.damping_max = 5.0
	pt.emission_sphere_radius = 0.5 * esc
	pt.emitting = true
	get_tree().create_timer(1.0).timeout.connect(pt.queue_free)

var _faisca_escudo: ImageTexture
func _tex_faisca_escudo() -> Texture2D:
	if _faisca_escudo:
		return _faisca_escudo
	var cores := {"P": Color("#f4e8f6"), "Y": Color("#e280e8"), "O": Color("#cc4cec"), "R": Color("#8a24c3")}
	var linhas := [".P.", "YPY", "YYY", "OYO", ".O.", ".R.", ".R."]
	var img := Image.create(3, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in linhas.size():
		for x in 3:
			var ch: String = linhas[y][x]
			if cores.has(ch):
				img.set_pixel(x, y, cores[ch])
	_faisca_escudo = ImageTexture.create_from_image(img)
	return _faisca_escudo

# ---------------------------------------------------------------- status visuais (Queimadura, Paralisia)
# Efeito continuo no inimigo enquanto o status dura. O sistema de batalha chama aplicar_status /
# tirar_status; o icone e os turnos vao na HUD. (O Veneno tem o proprio sistema, acima.)
var status_fx := {}   # k -> {id: node}
func aplicar_status(k: int, id: String, turnos: int) -> void:
	var hud = anim.hud
	if k < 0 or k >= hud.inimigos.size() or hud.inimigos[k].get("morto", false):
		return
	hud.status_inimigo(k, id, turnos)
	var mapa: Dictionary = status_fx.get(k, {})
	if mapa.has(id) and is_instance_valid(mapa[id]):
		return   # ja tem: so renova os turnos
	var base: Vector3 = anim._pos_inimigo(k)
	var no: Node = null
	if id == "queimadura":
		no = await _fx3("queimadura", base + Vector3(0, 0.6, 0.3), {"scale": 0.4, "_fica": true})
	elif id == "paralisia":
		no = Node3D.new()   # sem aura: so marca o status (o tremor de choque vem no _process_status)
		cena.add_child(no)
	if no:
		mapa[id] = no
		status_fx[k] = mapa

func tirar_status(k: int, id: String) -> void:
	anim.hud.status_inimigo(k, id, 0)
	var mapa: Dictionary = status_fx.get(k, {})
	if mapa.has(id):
		if is_instance_valid(mapa[id]):
			_dispersar(mapa[id], 0.8)
		mapa.erase(id)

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

func _process_status() -> void:
	if status_fx.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0
	for k in status_fx.keys():
		var e: Dictionary = anim.hud.inimigos[k]
		var spr = anim._spr_inimigo(k)
		var mapa: Dictionary = status_fx[k]
		if e.get("morto", false) or spr == null:
			for id in mapa.keys():
				tirar_status(k, id)
			status_fx.erase(k)
			continue
		if veneno.has(k) or spr.modulate.r > 1.01 or spr.modulate.g > 1.01:
			continue   # o veneno ja pinta / flash de dano acontecendo
		if mapa.has("queimadura"):
			var f := (0.5 + 0.5 * sin(t * 7.0 + k)) * 0.22
			spr.modulate = Color(1.0, 1.0 - f, 1.0 - f * 1.6)
		elif mapa.has("paralisia"):
			# choque: pisca amarelo e treme de vez em quando
			var choque := fmod(t * 1.7 + k * 0.37, 1.0) < 0.08
			spr.position.x = randf_range(-2.0, 2.0) * 0.025 if choque else 0.0

# tom verde pulsando nos envenenados (mais forte com mais acumulos); o flash de dano passa por cima
func _process(_delta: float) -> void:
	_process_status()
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
	_fx3("impacto_virote", c, {"scale": 1.5})   # mesmo porte do impacto do aparar
	_luz(c + Vector3(0, 0, 0.4), VERDE, 9.0, 5.0, 0.25)
	_bolhas_corte(c + Vector3(-0.5, 0.1, 0.1), c + Vector3(0.5, -0.1, 0.1), 10, 0.8)
	# peso do impacto: clarao verde forte, um congelamento curto e tremor
	_clarao(Color(0.75, 1.0, 0.55), 0.38, 0.2)
	_luz(c + Vector3(0, 0, 0.8), Color(0.7, 1.0, 0.5), 14.0, 7.0, 0.18)
	_hit_stop_no_quadro(0.095, 0.22)   # congela dentro do quadro de impacto: aparece mesmo com o jogo lento
	anim.tremer(5, 10)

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
		_quadro_impacto("caesar", c)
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
	_hit_stop_no_quadro(0.095, 0.22)
	_luz(p + Vector3(0, 0, 0.4), OURO, 10.0, 4.0, 0.2)
	_clarao(Color(1, 0.95, 0.8), 0.25, 0.1)

# item: brilho de cura ao terminar de beber
func _cura(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	_fx3("cura_item", p + Vector3(0, 0.05, 0.3), {"scale": 0.9})
	_luz(p + Vector3(0, 1.0, 0.8), Color(0.5, 1.0, 0.6), 4.0, 4.0, 0.8)

# ---------------------------------------------------------------- Sussurro do Vazio (ult Guinaven)
# ---------------------------------------------------------------- ultimate da Guinaven: Sussurro do Vazio
# Cutscene: a cor some (cinza e roxo), HUD sai, faixas de cinema, Caesar e Lucratis em terceiro plano.
# Buraco negro 3D sobre os inimigos sugando particulas negras em pixel art; 2 pulsos e o colapso final.
# Ao fundo, a silhueta do Nihil (so a forma e o sorriso) fica mais nitida a cada pulso.
const SH_BURACO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// buraco negro estilo Gargantua: sombra preta, anel de foton, disco refratado abracando a sombra por
// cima e por baixo, disco de acrecao achatado cortando a frente e um halo enorme de poeira escura girando
uniform float nucleo = 0.27;     // raio da sombra (altura do quad = 2)
uniform float brilho = 1.0;
uniform float aspecto = 1.9;     // largura / altura do quad (o disco achatado e largo)
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment(){
	vec2 p = (UV * 2.0 - 1.0) * vec2(aspecto, -1.0);
	float rs = nucleo;
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 roxo = vec3(0.776, 0.141, 0.949);
	vec3 quente = vec3(1.0, 0.86, 1.0);
	// 1) halo enorme de poeira escura, em espiral, girando devagar (o que da o ar ameacador)
	float sw = a * 2.0 + log(r + 0.001) * 7.0 - TIME * 0.7;
	float poeira = ruido(vec2(sw * 1.6, r * 7.0)) * 0.6 + ruido(vec2(sw * 3.2, r * 16.0 + TIME * 0.4)) * 0.4;
	float faixas = 0.55 + 0.45 * sin(r * 34.0 - a * 2.0 + TIME * 1.1 + poeira * 3.0);
	float halo = smoothstep(rs * 1.1, rs * 1.9, r) * (1.0 - smoothstep(rs * 2.4, rs * 3.4, r));
	float halo_a = halo * (0.35 + 0.5 * poeira * faixas);
	vec3 c = mix(vec3(0.005, 0.0, 0.01), vec3(0.09, 0.02, 0.12), poeira * faixas);   // poeira escura, quase preta
	float alfa = halo_a * 1.15;
	// 2) a sombra
	float preto = 1.0 - smoothstep(rs * 0.97, rs, r);
	c = mix(c, vec3(0.0), preto);
	alfa = max(alfa, preto);
	// 3) disco refratado: abraca a sombra por cima (largo) e por baixo (mais fino e fraco)
	float cima = smoothstep(-0.05, 0.08, p.y);
	float larg = mix(0.45, 0.8, cima) * rs;
	float d = r - rs * 1.04;
	// faixa definida (borda de fora nitida), com estrias girando
	float lente = step(0.0, d) * exp(-d / (larg * 0.4)) * (1.0 - smoothstep(larg * 0.7, larg, d));
	// estrias finas concentricas (como o disco visto de cima), correndo devagar em volta
	float estria = ruido(vec2(a * 2.5 - TIME * 1.4, r * 140.0)) * 0.6 + ruido(vec2(a * 6.0 + TIME * 0.8, r * 60.0)) * 0.4;
	lente *= (0.55 + 0.8 * estria) * mix(0.6, 1.1, cima);
	// 4) anel de foton: linha fina e muito clara colada na sombra
	float foton = exp(-abs(r - rs * 1.015) * 110.0) * 1.8;
	// 5) disco de acrecao achatado passando na frente da sombra
	float rx = abs(p.x);
	float esp = rs * (0.09 * (1.0 - smoothstep(rs, rs * 4.6, rx)) + 0.02);
	float disco = exp(-pow(p.y / esp, 2.0)) * (1.0 - smoothstep(rs * 3.2, rs * 5.4, rx));
	disco *= (0.6 + 0.7 * ruido(vec2(rx * 6.0 - TIME * 2.2, p.y * 160.0)));
	disco *= 1.0 + 1.8 * exp(-rx / (rs * 1.4));
	disco *= 1.0 + 0.35 * clamp(p.x / rs, -1.0, 1.0);     // um lado mais forte (giro do disco)
	// brilho total: roxo por fora, quase branco onde e mais forte
	float g = (lente * 1.2 + foton + disco) * brilho;
	vec3 cg = mix(roxo * 2.2, quente * 2.8, clamp(g - 0.7, 0.0, 1.0));
	c = c * (1.0 - clamp(g, 0.0, 1.0)) + cg * g;
	alfa = max(alfa, clamp(g * 1.2, 0.0, 1.0));
	// bordas do quad somem (sem cantos)
	vec2 q = abs(UV * 2.0 - 1.0);
	alfa *= (1.0 - smoothstep(0.82, 1.0, q.x)) * (1.0 - smoothstep(0.82, 1.0, q.y));
	ALBEDO = c;
	ALPHA = clamp(alfa, 0.0, 1.0);
}
"""
var sh_buraco: Shader
# o Nihil surgindo do alem: borda em degrade, brilho roxo esfumacado, base que vira fumaca subindo,
# tremular leve; so o sorriso fica nitido
const SH_NIHIL := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D forma : source_color, filter_linear, repeat_disable;
uniform float opac = 0.0;
uniform float quadros = 9.0;     // idle do Nihil: os quadros lado a lado na textura
uniform float fps = 7.0;
uniform float chao_y = 0.0;      // altura do chao no mundo
uniform float faixa = 3.5;       // distancia acima do chao em que ja sumiu tudo
varying float mundo_y;
void vertex(){ mundo_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p){ float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++){ v += a * ruido(p); p *= 2.03; a *= 0.5; } return v; }
vec2 no_quadro(vec2 uv){
	float q = mod(floor(TIME * fps), quadros);
	return vec2((clamp(uv.x, 0.0, 1.0) + q) / quadros, uv.y);
}
float borrado(vec2 uv, float r){
	float a = 0.0;
	for (int i = 0; i < 16; i++){
		float ang = float(i) * 0.3927;
		float rr = r * (0.5 + 0.5 * float(i % 2));
		a += texture(forma, no_quadro(uv + vec2(cos(ang), sin(ang)) * rr)).a;
	}
	return a / 16.0;
}
void fragment(){
	vec2 uv = UV;
	float t = TIME;
	// tremula como se fosse feito de fumaca (mais forte embaixo)
	float onda = (fbm(vec2(uv.y * 5.0, t * 0.5)) - 0.5) * 0.03 * (0.3 + uv.y);
	uv.x += onda;
	float nitido = texture(forma, no_quadro(uv)).a;
	float suave = borrado(uv, 0.018) * 0.55 + borrado(uv, 0.045) * 0.45;
	// fumaca subindo que come a forma e solta fiapos na borda
	float fum = fbm(uv * vec2(5.0, 3.5) + vec2(0.0, t * 0.22));
	float fum2 = fbm(uv * vec2(11.0, 7.0) + vec2(t * 0.05, t * 0.4));
	float corpo = smoothstep(0.2, 0.75, suave + (fum - 0.5) * 0.45);
	float borda = smoothstep(0.02, 0.35, suave) * (1.0 - corpo) * (0.6 + 0.8 * fum2);
	// some de baixo para cima: o vulto surge do alem
	float base = smoothstep(0.98, 0.5, uv.y + (fum - 0.5) * 0.25);
	vec3 escuro = vec3(0.008, 0.0, 0.015);
	vec3 fumo = vec3(0.01, 0.0, 0.018);   // fiapos de fumaca tao escuros quanto o corpo
	vec3 c = mix(fumo, escuro, corpo);
	float a = (corpo * 0.92 + borda * 0.55) * base;
	// o sorriso: unico detalhe nitido, brilhando
	vec4 tx = texture(forma, no_quadro(UV));
	float sorriso = step(0.5, tx.r) * nitido;
	c = mix(c, vec3(1.0, 0.65, 1.0) * 1.3, sorriso);   // o sorriso e o elemento mais nitido

	ALBEDO = c;
	float solo = smoothstep(chao_y + 0.3, chao_y + faixa, mundo_y);   // nunca encosta no chao: sem linha reta
	ALPHA = max(clamp(a * opac + borda * opac * 0.35, 0.0, 1.0) * solo, sorriso * min(opac * 2.2, 0.95));
}
"""
var sh_nihil: Shader
const SH_HALO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 cor = vec3(0.012, 0.0, 0.02);
uniform float opac = 0.0;
uniform float chao_y = 0.0;
uniform float faixa = 4.0;
varying float mundo_y;
void vertex(){ mundo_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = pow(max(1.0 - r, 0.0), 1.6);
	float solo = smoothstep(chao_y + 0.3, chao_y + faixa, mundo_y);
	ALBEDO = cor;
	ALPHA = a * opac * solo * 0.8;
}
"""
var sh_halo: Shader
var buraco_mt: ShaderMaterial
var nihil: MeshInstance3D
var puxados := {}      # no3d do inimigo -> posicao original
var vazio_fov := 0.0
var herois_atras: Array = []

func _vazio_inicio(_d: Dictionary) -> void:
	_rasgo_escuridao()
	_hud_foco(true)
	_grade_vazio(1)
	_herois_ao_fundo(true)
	_nihil_aparece(0.12, 1.2)
	var cam := get_viewport().get_camera_3d()
	if cam:
		vazio_fov = cam.fov
		cam.create_tween().tween_property(cam, "fov", vazio_fov * 0.93, 3.0).set_trans(Tween.TRANS_SINE)

func _vazio_abrir(d: Dictionary) -> void:
	var c: Vector3 = d.pos
	var alto := c + Vector3(0, 2.6, -0.8)
	if sh_buraco == null:
		sh_buraco = Shader.new()
		sh_buraco.code = SH_BURACO
	buraco_3d = Node3D.new()
	cena.add_child(buraco_3d)
	buraco_3d.global_position = alto
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.0 * 1.9, 6.0)   # maior: sombra com ~0,8 de raio e disco achatado largo
	m.mesh = q
	buraco_mt = ShaderMaterial.new()
	buraco_mt.shader = sh_buraco
	m.material_override = buraco_mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	buraco_3d.add_child(m)
	# particulas negras em pixel art sendo sugadas em espiral
	var pt := _particulas_fogo("Brasas", true)
	pt.local_coords = true
	pt.amount = 70
	pt.lifetime = 1.1
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	pt.emission_sphere_radius = 3.2
	pt.gravity = Vector3.ZERO
	pt.initial_velocity_min = 0.0
	pt.initial_velocity_max = 0.2
	pt.radial_accel_min = -9.0
	pt.radial_accel_max = -6.0
	pt.tangential_accel_min = 3.0
	pt.tangential_accel_max = 5.0
	pt.scale_amount_min = 1.0
	pt.scale_amount_max = 1.8
	buraco_3d.add_child(pt)
	pt.emitting = true
	var l := OmniLight3D.new()
	l.light_color = ROXO
	l.light_energy = 0.0
	l.omni_range = 9.0
	l.position = Vector3(0, 0, 1.5)
	buraco_3d.add_child(l)
	l.create_tween().tween_property(l, "light_energy", 5.0, 0.6)
	buraco_3d.scale = Vector3.ONE * 0.05
	buraco_3d.create_tween().tween_property(buraco_3d, "scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_onda(alto + Vector3(0, 0, 0.3), 1.0, 1.0, 0.6)
	_clarao(Color(0.7, 0.4, 1.0), 0.4, 0.22)
	_puxar_inimigos(alto, 0.35)
	_grade_vazio(2)
	_raios_do_buraco()
	_escurecer(true, alto)          # bordas da tela escurecem, puxando o olhar para o buraco
	if vin_tw:
		vin_tw.kill()
	vin_tw = create_tween()
	vin_tw.tween_property(vinheta.material, "shader_parameter/forca", 0.5, 0.6)   # mais leve: a Guinaven continua visivel
	_destrocos_sugados(alto, c)

func _vazio_pulso(d: Dictionary) -> void:
	var n: int = d.get("n", 0)
	_pulsar(1.45)
	var c: Vector3 = buraco_3d.global_position if is_instance_valid(buraco_3d) else (d.pos as Vector3) + Vector3(0, 2.6, -0.8)
	_onda(c + Vector3(0, 0, 0.3), 1.6 + n * 0.4, 1.0, 0.55)
	_onda((d.pos as Vector3) + Vector3(0, 0.15, 0.6), 2.4 + n * 0.8, 0.32, 0.6)   # anel no chao (maior no 2o pulso)
	_tranco_camera(-1.0 if n == 0 else 1.0)
	_rajada_buraco(7 + n * 3, true)
	for k in anim._vivos():
		var p: Vector3 = anim._pos_inimigo(k)
		_estilhacos_fogo(p + Vector3(0, 1.0, 0.4), 12, 0.8, true)
		_arcos_negros(p + Vector3(0, 1.0, 0.3), 2)
	_luz(c + Vector3(0, 0, 1.5), ROXO, 16.0, 10.0, 0.3)
	_clarao(Color(0.75, 0.45, 1.0), 0.35, 0.18)
	_hit_stop(0.1)
	anim.tremer(5, 16)
	_puxar_inimigos(c, 0.2 + n * 0.12)
	_grade_vazio(3 + n)
	_nihil_aparece(0.3 + n * 0.12, 0.4)

func _vazio_final(d: Dictionary) -> void:
	var c: Vector3 = buraco_3d.global_position if is_instance_valid(buraco_3d) else (d.pos as Vector3) + Vector3(0, 2.6, -0.8)
	# colapsa num ponto e explode
	_pulsar(1.8, true)
	_nihil_aparece(0.5, 0.15)
	await get_tree().create_timer(0.3).timeout
	await _silencio_sorriso(0.55)
	_grade_vazio(5)
	_nihil_revela()
	_linhas_radiais(c)
	_nihil_contraluz(c)
	_cinzas(d.get("alvos_pos", []))
	_onda(c + Vector3(0, 0, 0.3), 4.5, 1.0, 0.8)
	_onda((d.pos as Vector3) + Vector3(0, 0.15, 0.6), 5.5, 0.3, 0.9)
	for pe in d.get("alvos_pos", []):
		var p: Vector3 = pe
		_explosao_pixel(p + Vector3(0, 1.1, 0.5), 0.8, 0.8, anim.escala, true)
		_fx3("trevas_impacto", p + Vector3(0, 1.1, 0.5), {"scale": 1.0})
		_arcos_negros(p + Vector3(0, 1.0, 0.3), 5)
		_estrela_raios(p + Vector3(0, 1.0, 0.4))
	_luz(c + Vector3(0, -1.0, 2.0), Color(0.85, 0.5, 1.0), 26.0, 14.0, 0.6)
	_clarao(Color(1, 0.88, 1), 0.85, 0.4)
	_hit_stop(0.18)
	anim.tremer(10, 30)
	var cam := get_viewport().get_camera_3d()
	if cam and vazio_fov > 0.0:
		var tw := cam.create_tween()
		tw.tween_property(cam, "fov", vazio_fov * 0.8, 0.06)
		tw.tween_property(cam, "fov", vazio_fov * 0.95, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_soltar_inimigos(0.5)
	await get_tree().create_timer(0.25).timeout
	_grade_vazio(2)
	await get_tree().create_timer(0.85).timeout
	_close_guinaven("— O nada também escuta.")

func _vazio_fim() -> void:
	_escurecer(false)
	for n in vazio:
		if n is CPUParticles3D and is_instance_valid(n):
			(n as CPUParticles3D).emitting = false
	_hud_foco(false)
	_grade(0)
	_herois_ao_fundo(false)
	_soltar_inimigos(0.4)
	if is_instance_valid(nihil):
		var tw := nihil.create_tween().set_parallel()
		tw.tween_property(nihil.material_override, "shader_parameter/opac", 0.0, 1.2)
		tw.tween_property((nihil.get_node("Halo") as MeshInstance3D).material_override, "shader_parameter/opac", 0.0, 1.2)
		tw.chain().tween_callback(nihil.queue_free)
	nihil = null
	var cam := get_viewport().get_camera_3d()
	if cam and vazio_fov > 0.0:
		cam.create_tween().tween_property(cam, "fov", vazio_fov, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		vazio_fov = 0.0
	for n in vazio:
		if is_instance_valid(n):
			get_tree().create_timer(3.5).timeout.connect(n.queue_free)   # cinzas terminam de cair
	vazio.clear()
	for f in fissuras_vivas:
		if is_instance_valid(f):
			var tf := (f as Node).create_tween()
			tf.tween_property(f, "transparency", 1.0, 1.0)
			tf.tween_callback(f.queue_free)
	fissuras_vivas.clear()
	if buraco_3d and is_instance_valid(buraco_3d):
		buraco_3d.queue_free()
	buraco_3d = null

func _pulsar(forca: float, colapsa := false) -> void:
	if buraco_3d == null or not is_instance_valid(buraco_3d):
		return
	var tw := buraco_3d.create_tween()
	tw.tween_property(buraco_3d, "scale", Vector3.ONE * forca, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if colapsa:
		tw.tween_property(buraco_3d, "scale", Vector3.ONE * 0.02, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(buraco_3d.queue_free)
	else:
		tw.tween_property(buraco_3d, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# onda de choque (aspecto 1 = circulo de frente; < 1 = elipse deitada, no chao)
func _onda(c: Vector3, tam: float, aspecto: float, dur: float, cor_borda := Color(0.776, 0.141, 0.949), cor_miolo := Color(1.0, 0.85, 1.0)) -> void:
	if sh_onda_escudo == null:
		sh_onda_escudo = Shader.new()
		sh_onda_escudo.code = SH_ONDA_ESCUDO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam * 2.0, tam * 2.0 * aspecto)
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_onda_escudo
	mt.set_shader_parameter("aspecto", 1.0)
	mt.set_shader_parameter("cor_borda", Vector3(cor_borda.r, cor_borda.g, cor_borda.b))
	mt.set_shader_parameter("cor_miolo", Vector3(cor_miolo.r, cor_miolo.g, cor_miolo.b))
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)

# arcos de raio negro em pixel art no corpo
func _arcos_negros(c: Vector3, n: int) -> void:
	raio_esc = anim.escala
	for _i in n:
		var a := c + Vector3(randf_range(-0.5, 0.5), randf_range(-0.8, 0.7), 0.15)
		var b := a + Vector3(randf_range(-0.7, 0.7), randf_range(-0.6, 0.6), 0)
		_desenhar_raio([a, b], randf_range(0.1, 0.2), 1.1, false, true)

# a silhueta do Nihil no fundo: so a forma e o sorriso, bem apagada
func _nihil_aparece(opacidade: float, dur: float) -> void:
	if nihil == null or not is_instance_valid(nihil):
		var tex: Texture2D = load("res://assets/efeitos/nihil_silhueta.png")
		if tex == null:
			return
		if sh_nihil == null:
			sh_nihil = Shader.new()
			sh_nihil.code = SH_NIHIL
		nihil = MeshInstance3D.new()
		var larg := 17.0
		var q := QuadMesh.new()
		q.size = Vector2(larg, larg * float(tex.get_height()) / (float(tex.get_width()) / 9.0))
		nihil.mesh = q
		var mt := ShaderMaterial.new()
		mt.shader = sh_nihil
		mt.set_shader_parameter("forma", tex)
		mt.set_shader_parameter("opac", 0.0)
		nihil.material_override = mt
		nihil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(nihil)
		# alinhado com o buraco negro na tela: o buraco fica na altura do peito dele, como se ele o segurasse
		var alto: Vector3 = anim._centro_grupo() + Vector3(0, 2.6, -0.8)
		var cam := get_viewport().get_camera_3d()
		var fundo := Vector3(alto.x, alto.y, -9.0)
		if cam:
			var o3 := cam.global_position
			var t := (-9.0 - o3.z) / (alto.z - o3.z)
			fundo = o3 + (alto - o3) * t
		nihil.global_position = fundo + Vector3(0, q.size.y * 0.1, 0)
		# luz roxa atras dele (contraluz), sumindo antes do chao
		if sh_halo == null:
			sh_halo = Shader.new()
			sh_halo.code = SH_HALO
		var halo := MeshInstance3D.new()
		halo.name = "Halo"
		var qh := QuadMesh.new()
		qh.size = Vector2(19.0, 19.0)
		halo.mesh = qh
		var mh := ShaderMaterial.new()
		mh.shader = sh_halo
		mh.set_shader_parameter("opac", 0.0)
		halo.material_override = mh
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nihil.add_child(halo)
		halo.position = Vector3(0, 0.2, -0.3)
		# vem se aproximando aos poucos durante toda a ultimate (cresce devagar e avanca um pouco)
		nihil.scale = Vector3.ONE * 0.7
		var perto := nihil.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		perto.tween_property(nihil, "scale", Vector3.ONE * 1.2, 10.0)
		perto.tween_property(nihil, "global_position", nihil.global_position + Vector3(0, -0.6, 1.5), 10.0)
	var tw := nihil.create_tween().set_parallel()
	tw.tween_property(nihil.material_override, "shader_parameter/opac", opacidade, dur)   # bem discreto
	tw.tween_property((nihil.get_node("Halo") as MeshInstance3D).material_override, "shader_parameter/opac", opacidade, dur)

# ---- entrada: tudo preto e a escuridao rasga do centro para fora, revelando a cena sem cor
func _rasgo_escuridao() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 11
	add_child(camada)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float abre = 0.0;
uniform float aspecto = 1.777;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment(){
	vec2 p = (UV - 0.5) * vec2(aspecto, 1.0);
	float a = atan(p.y, p.x);
	float borda = abre * 1.3 + (ruido(vec2(a * 4.0, abre * 3.0)) - 0.5) * 0.35 * abre + (ruido(vec2(a * 13.0, 0.0)) - 0.5) * 0.12;
	float d = length(p);
	float preto = smoothstep(borda - 0.02, borda + 0.02, d);
	float fio = (1.0 - smoothstep(0.0, 0.025, abs(d - borda))) * step(0.02, abre) * (1.0 - abre);
	COLOR = vec4(vec3(0.6, 0.2, 0.9) * fio * 2.0, max(preto, fio * 0.8));
}"""
	sm.shader = sh
	sm.set_shader_parameter("abre", 0.0)
	var tam := get_viewport().get_visible_rect().size
	sm.set_shader_parameter("aspecto", tam.x / tam.y)
	r.material = sm
	camada.add_child(r)
	var tw := r.create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(sm, "shader_parameter/abre", 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(camada.queue_free)

# ---- raios saindo do proprio buraco negro: estalos o tempo todo e rajadas nos pulsos
# versao "3d" = raio com brilho; "pixel" = raio em pixel art; "mescla" = grandes em 3D, estalos em pixel
func _raios_do_buraco() -> void:
	while buraco_3d != null and is_instance_valid(buraco_3d):
		await get_tree().create_timer(randf_range(0.18, 0.4)).timeout
		if buraco_3d == null or not is_instance_valid(buraco_3d) or buraco_3d.scale.x < 0.3:
			continue
		_rajada_buraco(randi_range(1, 2), false)

func _rajada_buraco(n: int, forte: bool) -> void:
	if buraco_3d == null or not is_instance_valid(buraco_3d):
		return
	raio_esc = anim.escala
	var c: Vector3 = buraco_3d.global_position + Vector3(0, 0, 0.35)
	var borda: float = 6.0 * 0.5 * 0.27 * buraco_3d.scale.x   # raio do horizonte (nucleo do shader)
	for _i in n:
		var ang := randf() * TAU
		var dir := Vector3(cos(ang), sin(ang), 0)
		var comp := randf_range(2.2, 3.8) if forte else randf_range(0.9, 2.0)
		var a := c + dir * borda
		var b := a + dir * comp + Vector3(0, randf_range(-0.3, 0.3), 0)
		var pts := [a, a.lerp(b, 0.5) + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), 0), b]
		var vida := randf_range(0.12, 0.2) if not forte else randf_range(0.2, 0.32)
		match versao:
			"pixel":
				_desenhar_raio(pts, vida, 1.4 if forte else 1.0, false, true)
			"mescla":
				if forte or randf() < 0.35:
					_desenhar_raio(pts, vida, 0.9 if forte else 0.6, forte, false)
				else:
					_desenhar_raio(pts, vida, 1.0, false, true)
			_:
				_desenhar_raio(pts, vida, 0.9 if forte else 0.6, forte, false)
	if forte:
		_luz(c + Vector3(0, 0, 1.0), Color(0.8, 0.35, 1.0), 10.0, 7.0, 0.18)

# ---------------------------------------------------------------- kit do Lucratis
# Machadada: o machado crava no chao do alvo (o sprite ja traz o rastro branco e a terra).
# Pixel art: poeira e terra na paleta do chao do sprite. 3D: impacto pesado (poeira, onda, rachadura, clarao).
func _paleta_poeira(mt: ShaderMaterial) -> void:
	mt.set_shader_parameter("k0", Vector3(0.20, 0.13, 0.10))   # #33211a terra escura
	mt.set_shader_parameter("k1", Vector3(0.29, 0.18, 0.14))   # #4a2e23
	mt.set_shader_parameter("k2", Vector3(0.44, 0.47, 0.51))   # #707883 pedra
	mt.set_shader_parameter("k3", Vector3(0.62, 0.66, 0.69))   # #9da8b0
	mt.set_shader_parameter("k4", Vector3(0.75, 0.85, 0.89))   # #bed9e3 aco frio
	mt.set_shader_parameter("k5", Vector3(0.91, 0.95, 0.96))   # #e8f2f6
	mt.set_shader_parameter("ganho", 0.95)

func _machadada(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var esc: float = anim.escala
	var chao := p + Vector3(0, 0.05, 0.45)
	# poeira em pixel art subindo do ponto do golpe
	if sh_explosao == null:
		sh_explosao = Shader.new()
		sh_explosao.code = SH_EXPLOSAO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.6, 5.6) * 0.75 * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_explosao
	mt.set_shader_parameter("pixels", 224.0 * 0.75)
	mt.set_shader_parameter("semente", randf() * 40.0)
	_paleta_poeira(mt)
	mt.render_priority = 10
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = chao + Vector3(0, 0.9 * esc, 0)
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, 0.65)
	tw.tween_callback(m.queue_free)
	# terra e lascas em pixel art espirrando para os lados
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("terra", "#e8f2f6", "#9da8b0", "#4a2e23", "#33211a")
	cena.add_child(pt)
	pt.global_position = chao + Vector3(0, 0.2, 0)
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = 26
	pt.lifetime = 0.8
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 70.0
	pt.initial_velocity_min = 3.0 * esc
	pt.initial_velocity_max = 6.0 * esc
	pt.gravity = Vector3(0, -12.0, 0)
	pt.damping_min = 1.0
	pt.damping_max = 2.0
	pt.emission_sphere_radius = 0.3 * esc
	pt.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pt.queue_free)
	# 3D: impacto pesado no chao + onda deitada
	_fx3("machadada_impacto", chao, {"scale": 0.9})
	_onda(chao + Vector3(0, 0.1, 0), 2.2 * esc, 0.3, 0.45, Color(0.75, 0.85, 0.89), Color(0.95, 0.98, 1.0))
	_luz(chao + Vector3(0, 0.8, 0.6), Color(0.85, 0.92, 1.0), 9.0, 5.0, 0.2)
	_clarao(Color(0.9, 0.95, 1.0), 0.22, 0.12)
	_hit_stop(0.08)   # ataque basico: sem quadro de impacto

# Provocar: batidas no peito que aceleram (pulso de luz azul e poeira nos pes, mais fortes a cada uma)
# e o grito: anel de gelo em pixel art saindo do peito, cristais voando, gelo 3D no chao em volta dele,
# onda azul, e o icone de provocacao surgindo sobre cada inimigo.
const GELO := Color(0.23, 0.89, 0.97)

func _batida_peito(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var n: int = d.get("n", 0)
	var f := 0.5 + n * 0.12
	_luz(p + Vector3(0, 0, 0.5), GELO, 2.0 + n * 0.8, 2.5, 0.12)
	_onda(p + Vector3(0, 0, 0.2), (0.35 + n * 0.05) * anim.escala, 1.0, 0.25, Color(0.18, 0.76, 0.86), Color(0.75, 0.96, 1.0))
	if n >= 4:
		anim.tremer(1 + n / 3, 4)

func _anel_gelo(c: Vector3, tam: float, deitado: float, dur: float) -> void:
	if sh_anel_fogo == null:
		sh_anel_fogo = Shader.new()
		sh_anel_fogo.code = SH_ANEL_FOGO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_anel_fogo
	mt.set_shader_parameter("pixels", tam / (0.025 * anim.escala))   # 1 pixel do anel = 1 pixel do sprite
	mt.set_shader_parameter("deitado", deitado)
	mt.set_shader_parameter("a0", Vector3(0.12, 0.43, 0.54))   # paleta do gelo do sprite
	mt.set_shader_parameter("a1", Vector3(0.18, 0.76, 0.86))   # #2ec3dc
	mt.set_shader_parameter("a2", Vector3(0.23, 0.89, 0.97))   # #3be2f8
	mt.set_shader_parameter("a3", Vector3(0.80, 0.97, 1.0))
	mt.render_priority = 9
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)

func _grito_provocar(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var pe: Vector3 = d.pe
	var esc: float = anim.escala
	# peso: quadro de impacto azul (com hit-stop), tranco de camera, tremor forte, linhas radiais de gelo
	# e os inimigos sendo empurrados pelo grito
	_quadro_impacto("lucratis", p + Vector3(0, 0, 0.5))
	_tranco_camera(1.0)
	anim.tremer(12, 16)
	_linhas_radiais(p, Color(0.85, 0.98, 1.0, 0.9), Color(0.18, 0.76, 0.86, 0.8))
	_empurrar_inimigos(pe, 0.55)
	get_tree().create_timer(0.75).timeout.connect(_soltar_inimigos.bind(0.45))
	# pixel art: dois aneis de gelo saindo do peito (rapidos) e cristais em gota voando
	_anel_gelo(p + Vector3(0, 0, 0.3), 6.0 * esc, 1.0, 0.32)
	get_tree().create_timer(0.08).timeout.connect(_anel_gelo.bind(p + Vector3(0, 0, 0.3), 10.0 * esc, 1.0, 0.42))
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("gelo", "#e8fbff", "#3be2f8", "#2ec3dc", "#1f6f8a")
	cena.add_child(pt)
	pt.global_position = p
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = 30
	pt.lifetime = 0.8
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 180.0
	pt.initial_velocity_min = 3.0 * esc
	pt.initial_velocity_max = 6.0 * esc
	pt.gravity = Vector3(0, -4.0, 0)
	pt.damping_min = 2.0
	pt.damping_max = 4.0
	pt.emission_sphere_radius = 0.3 * esc
	pt.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pt.queue_free)
	# 3D: gelo no chao em volta dele, onda azul deitada, luz e clarao
	_fx3("provocar_gelo", pe + Vector3(0, 0.05, 0.3), {"scale": 1.1})
	_onda(pe + Vector3(0, 0.12, 0.4), 3.2 * esc, 0.3, 0.55, Color(0.18, 0.76, 0.86), Color(0.8, 0.97, 1.0))
	_luz(p + Vector3(0, 0, 0.8), GELO, 6.0, 6.0, 0.3)
	_clarao(Color(0.75, 0.95, 1.0), 0.22, 0.15)
	# icone de provocacao surgindo sobre cada inimigo
	var icone: Texture2D = load("res://assets/interface/hud/estado/provocando.png")
	if icone:
		var i := 0
		for ip in d.get("inimigos", []):
			_icone_provocado((ip as Vector3) + Vector3(0, 2.55 * esc, 0.4), icone, 0.06 * i)
			i += 1

func _icone_provocado(pos: Vector3, tex: Texture2D, atraso: float) -> void:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7) * anim.escala
	m.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.albedo_texture = tex
	mt.no_depth_test = true
	mt.render_priority = 20
	m.material_override = mt
	cena.add_child(m)
	m.global_position = pos
	m.scale = Vector3.ONE * 0.2
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 1.25, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "scale", Vector3.ONE, 0.1)
	tw.tween_property(m, "position:y", pos.y + 0.15, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "transparency", 1.0, 0.35)
	tw.tween_callback(m.queue_free)

# ---- destrocos do chao (pedrinhas e folhas escuras) arrancados e sugados pelo buraco
func _destrocos_sugados(alto: Vector3, chao: Vector3) -> void:
	var pt := _particulas_fogo("Brasas", true)
	pt.local_coords = false
	pt.amount = 40
	pt.lifetime = 1.4
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(5.0, 0.1, 1.5)
	pt.gravity = (alto - chao).normalized() * 9.0
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 25.0
	pt.initial_velocity_min = 0.5
	pt.initial_velocity_max = 1.5
	pt.scale_amount_min = 0.8
	pt.scale_amount_max = 1.6
	cena.add_child(pt)
	pt.global_position = Vector3(chao.x, 0.1, chao.z + 0.3)
	pt.emitting = true
	vazio.append(pt)

# ---- 2o pulso: fissuras roxas no chao (pixel art) que ficam acesas ate o fim
var fissuras_vivas: Array = []
func _fissuras(c: Vector3) -> void:
	raio_esc = anim.escala
	for i in 6:
		var ang := PI * (0.05 + 0.9 * float(i) / 5.0) + randf_range(-0.12, 0.12)
		var dir := Vector3(cos(ang) * 1.0, 0, sin(ang) * 1.3)   # espalha em leque no chao (perspectiva)
		var pts: Array = [Vector3(c.x, 0.06, c.z + 0.5)]
		var p := pts[0] as Vector3
		for _k in 4:
			p = p + dir * randf_range(0.6, 1.1) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.1, 0.1))
			pts.append(p)
		var antes := cena.get_child_count()
		_desenhar_raio(pts, 6.0, 0.7, false, false)   # brilho 3D: fica aceso mesmo com a cena sem cor
		if cena.get_child_count() > antes:
			fissuras_vivas.append(cena.get_child(cena.get_child_count() - 1))
	_luz(Vector3(c.x, 0.4, c.z + 1.0), Color(0.7, 0.25, 1.0), 8.0, 6.0, 0.4)

func _tranco_camera(lado: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var tw := cam.create_tween()
	tw.tween_property(cam, "h_offset", 0.45 * lado, 0.05)
	tw.tween_property(cam, "h_offset", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# ---- final, 1a batida: silencio; tudo some no preto e so o sorriso do Nihil fica
func _silencio_sorriso(dur: float) -> void:
	var camada := CanvasLayer.new()
	camada.layer = 11
	add_child(camada)
	var preto := ColorRect.new()
	preto.color = Color(0, 0, 0, 0)
	preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(preto)
	var cam := get_viewport().get_camera_3d()
	if nihil and is_instance_valid(nihil) and cam:
		var q := nihil.mesh as QuadMesh
		var sz: Vector2 = q.size * nihil.scale.x
		# posicao do sorriso na textura (centro do quadro, um pouco acima do meio)
		var w3 := nihil.global_position + Vector3((0.51 - 0.5) * sz.x, (0.5 - 0.42) * sz.y, 0)
		var lado := cam.unproject_position(w3 + Vector3(sz.x * 0.03, 0, 0)).distance_to(cam.unproject_position(w3))
		var sorriso := _sorriso_tela(maxf(lado * 2.0, 30.0))
		sorriso.position = cam.unproject_position(w3) - sorriso.size * 0.5
		sorriso.modulate.a = 0.0
		camada.add_child(sorriso)
		var ts := sorriso.create_tween()
		ts.tween_property(sorriso, "modulate:a", 1.0, 0.12)
	var tw := preto.create_tween()
	tw.tween_property(preto, "color:a", 0.96, 0.08)
	await get_tree().create_timer(dur, true, false, true).timeout
	var tf := camada.create_tween()
	tf.tween_property(preto, "color:a", 0.0, 0.08)
	tf.tween_callback(camada.queue_free)
	for f in camada.get_children():
		if f is TextureRect:
			tf.parallel().tween_property(f, "modulate:a", 0.0, 0.08)

func _sorriso_tela(larg: float) -> TextureRect:
	var img := Image.create(21, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in 21:
		var t := (x - 10.0) / 10.0
		var yc := int(round(4.0 * (1.0 - t * t)))
		var esp := 2 if absf(t) > 0.7 else 3
		for dy in esp:
			if yc + dy < 7:
				img.set_pixel(x, yc + dy, Color(1.0, 0.78, 1.0) if dy == 0 else Color(0.85, 0.45, 1.0))
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(larg, larg * 7.0 / 21.0)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

# ---- final, 2a batida: linhas radiais roxas e brancas tomando a tela inteira
func _linhas_radiais(c3d: Vector3, cor_clara := Color(1.0, 0.85, 1.0, 0.9), cor := Color(0.7, 0.25, 1.0, 0.8)) -> void:
	var cam3 := get_viewport().get_camera_3d()
	var camada := _camada_tela()
	var tam := get_viewport().get_visible_rect().size
	var centro := cam3.unproject_position(c3d) if cam3 else tam * 0.5
	var raio := tam.length()
	for i in 34:
		var ang := TAU * float(i) / 34.0 + randf_range(-0.06, 0.06)
		var l := ColorRect.new()
		l.material = mat_add
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var branco := i % 3 == 0
		l.color = cor_clara if branco else cor
		var esp := randf_range(4.0, 14.0) * (1.6 if branco else 1.0)
		l.size = Vector2(raio, esp)
		l.pivot_offset = Vector2(0, esp * 0.5)
		l.position = centro - Vector2(0, esp * 0.5)
		l.rotation = ang
		l.scale = Vector2(0.05, 1.0)
		camada.add_child(l)
		var tw := l.create_tween()
		tw.tween_property(l, "scale:x", 1.0, randf_range(0.12, 0.22)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.15)
		tw.tween_callback(l.queue_free)

# ---- no clarao da explosao: o Nihil de corpo inteiro, recortado contra a luz, so por um instante
func _nihil_contraluz(c3d: Vector3) -> void:
	var tex: Texture2D = load("res://assets/efeitos/nihil_contraluz.png")
	var cam := get_viewport().get_camera_3d()
	if tex == null or cam == null:
		return
	var tam := get_viewport().get_visible_rect().size
	var camada := CanvasLayer.new()
	camada.layer = 26   # acima do clarao (25): fica recortado contra a luz
	add_child(camada)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var alt := tam.y * 0.95
	tr.size = Vector2(alt, alt)
	tr.pivot_offset = tr.size * 0.5
	var centro := cam.unproject_position(c3d)
	# o buraco fica na altura do peito dele
	tr.position = Vector2(centro.x - alt * 0.5, centro.y - alt * 0.42)
	tr.modulate.a = 0.0
	tr.scale = Vector2.ONE * 0.96
	camada.add_child(tr)
	var tw := tr.create_tween()
	tw.tween_property(tr, "modulate:a", 0.6, 0.05)   # mais transparente
	tw.parallel().tween_property(tr, "scale", Vector2.ONE * 1.02, 0.7)
	tw.tween_interval(0.25)
	tw.tween_property(tr, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(camada.queue_free)

# ---- saida: cinzas negras caindo devagar sobre os inimigos enquanto a cor volta
func _cinzas(alvos_pos: Array) -> void:
	var c: Vector3 = anim._centro_grupo()
	var pt := _particulas_fogo("Brasas", true)
	pt.local_coords = false
	pt.amount = 60
	pt.lifetime = 3.2
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(5.0, 0.2, 1.8)
	pt.gravity = Vector3(0, -0.6, 0)
	pt.direction = Vector3(0.3, -1, 0)
	pt.spread = 30.0
	pt.initial_velocity_min = 0.1
	pt.initial_velocity_max = 0.4
	pt.particle_flag_align_y = false
	pt.angular_velocity_min = -90.0
	pt.angular_velocity_max = 90.0
	pt.scale_amount_min = 0.7
	pt.scale_amount_max = 1.4
	cena.add_child(pt)
	pt.global_position = Vector3(c.x, 5.0, c.z + 0.3)
	pt.emitting = true
	vazio.append(pt)

# na explosao final o Nihil fica mais nitido por um instante e depois some na escuridao
func _nihil_revela() -> void:
	if nihil == null or not is_instance_valid(nihil):
		return
	var mt := nihil.material_override as ShaderMaterial
	var mh := (nihil.get_node("Halo") as MeshInstance3D).material_override as ShaderMaterial
	var tw := nihil.create_tween()
	tw.tween_property(mt, "shader_parameter/opac", 0.7, 0.08)
	tw.parallel().tween_property(mh, "shader_parameter/opac", 0.8, 0.08)
	tw.tween_interval(0.7)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mh, "shader_parameter/opac", 0.0, 1.4)

# Caesar e Lucratis vao para terceiro plano durante a cutscene
func _herois_ao_fundo(ligar: bool) -> void:
	if ligar:
		herois_atras.clear()
		for id in ["caesar", "lucratis"]:
			var spr = anim._spr_heroi(id)
			if spr:
				herois_atras.append(spr.get_parent())
	var tw := create_tween().set_parallel()
	for no in herois_atras:
		if is_instance_valid(no):
			for g in _geometrias(no):
				tw.tween_property(g, "transparency", 0.85 if ligar else 0.0, 0.4)
	if not ligar:
		herois_atras.clear()

# o buraco puxa os inimigos um pouco na direcao dele; voltam no fim
func _puxar_inimigos(centro: Vector3, forca: float) -> void:
	var hud = anim.hud
	for k in hud.inimigos.size():
		var no := hud.inimigos[k].no3d as Node3D
		if no == null or hud.inimigos[k].get("morto", false):
			continue
		if not puxados.has(no):
			puxados[no] = no.global_position
		var orig: Vector3 = puxados[no]
		var dir := Vector3(centro.x - orig.x, 0, 0)
		var alvo := orig + dir.normalized() * minf(dir.length(), 1.0) * forca
		no.create_tween().tween_property(no, "global_position", alvo, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# o grito empurra os inimigos para longe de quem gritou; voltam com _soltar_inimigos
func _empurrar_inimigos(origem: Vector3, forca: float) -> void:
	var hud = anim.hud
	for k in hud.inimigos.size():
		var no := hud.inimigos[k].no3d as Node3D
		if no == null or hud.inimigos[k].get("morto", false):
			continue
		if not puxados.has(no):
			puxados[no] = no.global_position
		var orig: Vector3 = puxados[no]
		var lado := signf(orig.x - origem.x)
		var tw := no.create_tween()
		tw.tween_property(no, "global_position", orig + Vector3(lado * forca, 0, 0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _soltar_inimigos(dur: float) -> void:
	for no in puxados.keys():
		if is_instance_valid(no):
			(no as Node3D).create_tween().tween_property(no, "global_position", puxados[no], dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	puxados.clear()

# cor da cena no vazio: perde a cor em degraus (cinza e roxo), 5 = estouro claro
func _grade_vazio(fase: int) -> void:
	if tinta == null:
		_grade(0)
	var tab := {
		1: [Color(0.02, 0.0, 0.04, 1), 0.8, 0.6, 1.1, 0.5],
		2: [Color(0.04, 0.0, 0.07, 1), 0.74, 0.45, 1.15, 0.5],
		3: [Color(0.05, 0.0, 0.09, 1), 0.68, 0.36, 1.2, 0.3],
		4: [Color(0.06, 0.0, 0.11, 1), 0.62, 0.28, 1.25, 0.3],
		5: [Color(0.4, 0.25, 0.5, 1), 1.9, 0.2, 1.1, 0.05],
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
	_quadro_impacto("lucratis", p + Vector3(0, 1.0, 0.5))
	anim.tremer(6, 18)

# Retaliacao do Inverno (receita nova): a nevoa, a estrela no machado, o arco e os espinhos ja estao
# em pixel art no sprite; aqui entra o peso. Erguer: luz fria no machado e o chao congelando.
# Golpe: estouro de gelo em pixel art e lascas no ponto onde o machado bate, gelo 3D, onda,
# quadro de impacto azul, tranco de camera e o alvo jogado para tras.
func _paleta_gelo(mt: ShaderMaterial) -> void:
	mt.set_shader_parameter("k0", Vector3(0.12, 0.43, 0.54))   # #1f6f8a
	mt.set_shader_parameter("k1", Vector3(0.18, 0.76, 0.86))   # #2ec3dc
	mt.set_shader_parameter("k2", Vector3(0.23, 0.89, 0.97))   # #3be2f8
	mt.set_shader_parameter("k3", Vector3(0.55, 0.93, 1.0))
	mt.set_shader_parameter("k4", Vector3(0.80, 0.97, 1.0))   # #ccf7ff
	mt.set_shader_parameter("k5", Vector3(0.95, 0.99, 1.0))
	mt.set_shader_parameter("ganho", 0.95)

# carga: a tela escurece em volta dele, uma luz fria cresce pulsando no machado e cristais de gelo
# em pixel art sao puxados de todo lado para a lamina; tudo some no golpe
var carga_nos: Array = []
func _retaliacao_carga(d: Dictionary) -> void:
	var topo: Vector3 = d.topo
	var esc: float = anim.escala
	_escurecer(true, topo)
	get_tree().create_timer(0.55).timeout.connect(_mirar_foco.bind(topo))   # a camera ainda esta fechando
	var luz := OmniLight3D.new()
	luz.light_color = GELO
	luz.omni_range = 5.0
	luz.light_energy = 0.0
	cena.add_child(luz)
	luz.global_position = topo + Vector3(0, 0, 0.5)
	var tl := luz.create_tween()
	tl.tween_property(luz, "light_energy", 6.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tl.tween_property(luz, "light_energy", 3.5, 0.15)
	tl.tween_property(luz, "light_energy", 8.0, 0.15)
	carga_nos.append(luz)
	# cristais sendo sugados para o machado
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("gelo", "#e8fbff", "#3be2f8", "#2ec3dc", "#1f6f8a")
	cena.add_child(pt)
	pt.global_position = topo
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	pt.emission_sphere_radius = 1.6 * esc
	pt.amount = 46
	pt.lifetime = 0.45
	pt.explosiveness = 0.0
	pt.direction = Vector3.ZERO
	pt.spread = 0.0
	pt.initial_velocity_min = 0.0
	pt.initial_velocity_max = 0.0
	pt.gravity = Vector3.ZERO
	pt.radial_accel_min = -22.0 * esc
	pt.radial_accel_max = -16.0 * esc
	pt.damping_min = 0.0
	pt.damping_max = 0.0
	pt.emitting = true
	carga_nos.append(pt)
	# aneis de gelo fechando no machado, cada vez mais rapidos
	for i in 4:
		get_tree().create_timer(0.1 + i * 0.28 - i * i * 0.03).timeout.connect(_anel_fechando.bind(topo, 3.2 * esc - i * 0.3 * esc))

func _anel_fechando(c: Vector3, tam: float) -> void:
	if carga_nos.is_empty():
		return
	_luz(c + Vector3(0, 0, 0.5), GELO, 3.0, 3.0, 0.15)
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	m.mesh = q
	var mt := ShaderMaterial.new()
	if sh_anel_fogo == null:
		sh_anel_fogo = Shader.new()
		sh_anel_fogo.code = SH_ANEL_FOGO
	mt.shader = sh_anel_fogo
	mt.set_shader_parameter("pixels", tam / (0.025 * anim.escala))
	mt.set_shader_parameter("deitado", 1.0)
	mt.set_shader_parameter("a0", Vector3(0.12, 0.43, 0.54))
	mt.set_shader_parameter("a1", Vector3(0.18, 0.76, 0.86))
	mt.set_shader_parameter("a2", Vector3(0.23, 0.89, 0.97))
	mt.set_shader_parameter("a3", Vector3(0.80, 0.97, 1.0))
	mt.render_priority = 9
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c + Vector3(0, 0, 0.3)
	# o anel nasce grande e encolhe ate o machado (vida do anel parada no meio, escala diminuindo)
	_vida_explosao(0.35, mt)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 0.08, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)

func _fim_carga() -> void:
	for n in carga_nos:
		if is_instance_valid(n):
			if n is CPUParticles3D:
				(n as CPUParticles3D).emitting = false
				get_tree().create_timer(0.5).timeout.connect(n.queue_free)
			else:
				n.queue_free()
	carga_nos.clear()
	# o escuro da carga sai na hora: se ficasse esmaecendo, apagava a cena justo no quadro de impacto
	# (o quadro recorta pelo brilho e so sobravam as linhas brancas)
	if vin_tw:
		vin_tw.kill()
	if vinheta:
		vinheta.material.set_shader_parameter("forca", 0.0)

func _retaliacao_erguer(d: Dictionary) -> void:
	var topo: Vector3 = d.get("topo", (d.pos as Vector3) + Vector3(0.2, 2.6, 0.3))
	var pe: Vector3 = d.pos
	# a estrela no machado: o frio "trava" um instante e estoura de luz
	_luz(topo + Vector3(0, 0, 0.4), Color(0.85, 0.98, 1.0), 10.0, 4.0, 0.3)
	_anel_gelo(topo + Vector3(0, 0, 0.3), 3.0 * anim.escala, 1.0, 0.3)
	_onda(pe + Vector3(0, 0.1, 0.3), 2.4 * anim.escala, 0.3, 0.7, Color(0.18, 0.76, 0.86), Color(0.8, 0.97, 1.0))
	_clarao(Color(0.8, 0.95, 1.0), 0.15, 0.1)
	_hit_stop(0.1)
	anim.tremer(3, 8)

func _retaliacao_golpe(d: Dictionary) -> void:
	_fim_carga()
	var esc: float = anim.escala
	var chao: Vector3 = d.get("chao", d.pos)
	chao += Vector3(0, 0.05, 0.45)
	# estouro de gelo em pixel art subindo de onde o machado bate
	if sh_explosao == null:
		sh_explosao = Shader.new()
		sh_explosao.code = SH_EXPLOSAO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.6, 5.6) * 0.6 * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_explosao
	mt.set_shader_parameter("pixels", 224.0 * 0.6)
	mt.set_shader_parameter("semente", randf() * 40.0)
	_paleta_gelo(mt)
	mt.render_priority = 10
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = chao + Vector3(0, 0.9 * esc, 0)
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, 0.55)
	tw.tween_callback(m.queue_free)
	# lascas de gelo em gota voando para cima e para os lados
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("gelo", "#e8fbff", "#3be2f8", "#2ec3dc", "#1f6f8a")
	cena.add_child(pt)
	pt.global_position = chao + Vector3(0, 0.2, 0)
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = 34
	pt.lifetime = 0.9
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 75.0
	pt.initial_velocity_min = 3.5 * esc
	pt.initial_velocity_max = 7.5 * esc
	pt.gravity = Vector3(0, -12.0, 0)
	pt.damping_min = 1.0
	pt.damping_max = 2.0
	pt.emission_sphere_radius = 0.3 * esc
	pt.emitting = true
	get_tree().create_timer(1.3).timeout.connect(pt.queue_free)
	# anel de gelo em pixel art deitado no chao
	_anel_gelo(chao + Vector3(0, 0.15, 0), 7.0 * esc, 3.2, 0.4)
	# 3D: gelo rachando o chao, onda, luz e clarao
	_fx3("provocar_gelo", chao, {"scale": 0.9})
	_onda(chao + Vector3(0, 0.1, 0), 3.0 * esc, 0.3, 0.5, Color(0.18, 0.76, 0.86), Color(0.85, 0.98, 1.0))
	_luz(chao + Vector3(0, 1.0, 0.8), GELO, 10.0, 7.0, 0.35)
	_clarao(Color(0.8, 0.95, 1.0), 0.35, 0.2)
	# peso: quadro de impacto (com hit-stop), tranco para o lado do golpe, tremor forte, alvo jogado para tras
	_quadro_impacto("lucratis", chao + Vector3(0, 1.0, 0.1))
	_tranco_camera(-1.0)
	anim.tremer(10, 18)
	var k: int = d.get("alvo", -1)
	if k >= 0 and k < anim.hud.inimigos.size():
		var no := anim.hud.inimigos[k].no3d as Node3D
		if no:
			var orig := no.global_position
			var tr := no.create_tween()
			tr.tween_interval(0.12)
			tr.tween_property(no, "global_position", orig + Vector3(-0.5, 0, 0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tr.tween_interval(0.35)
			tr.tween_property(no, "global_position", orig, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

# ---------------------------------------------------------------- Avalanche da Fortaleza (ultimate do Lucratis)
# A aura de gelo, a estrela no machado, o lago congelando e os espinhos ja estao em pixel art no sprite.
# Aqui: carga (cena esfria e escurece, neve sugada para ele, pulsos no chao no ritmo da aura), salto
# (estouro de neve nos pes), estrela no machado (trava e brilha), impacto (quadro de impacto, estouro de
# neve em pixel art, anel de gelo, gelo 3D, inimigos empurrados) e os ciclos de espinhos sob cada inimigo,
# com neve caindo ate o fim.
var aval_nos: Array = []
var neve_ult: CPUParticles3D

func _frio_ult(ligar: bool) -> void:
	if tinta == null:
		_grade(0)
	if grade_tw:
		grade_tw.kill()
	grade_tw = create_tween().set_parallel()
	grade_tw.tween_property(tinta, "color", Color(0.0, 0.03, 0.07, 1) if ligar else Color(0, 0, 0, 0), 0.5)
	if env:
		env.adjustment_enabled = true
		grade_tw.tween_property(env, "adjustment_brightness", 0.78 if ligar else 1.0, 0.5)
		grade_tw.tween_property(env, "adjustment_saturation", 0.55 if ligar else 1.0, 0.5)
		grade_tw.tween_property(env, "adjustment_contrast", 1.12 if ligar else 1.0, 0.5)

func _gelo_pixel(c: Vector3, tam: float, dur: float) -> void:
	if sh_explosao == null:
		sh_explosao = Shader.new()
		sh_explosao.code = SH_EXPLOSAO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.6, 5.6) * tam * anim.escala
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_explosao
	mt.set_shader_parameter("pixels", 224.0 * tam)
	mt.set_shader_parameter("semente", randf() * 40.0)
	_paleta_gelo(mt)
	mt.render_priority = 10
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c + Vector3(0, 0.9 * tam / 0.6 * anim.escala, 0)
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)

func _lascas_gelo(c: Vector3, qtd: int, vel: float, abre: float) -> void:
	var esc: float = anim.escala
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("gelo", "#e8fbff", "#3be2f8", "#2ec3dc", "#1f6f8a")
	cena.add_child(pt)
	pt.global_position = c
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = qtd
	pt.lifetime = 0.9
	pt.direction = Vector3(0, 1, 0)
	pt.spread = abre
	pt.initial_velocity_min = vel * 0.5 * esc
	pt.initial_velocity_max = vel * esc
	pt.gravity = Vector3(0, -12.0, 0)
	pt.damping_min = 1.0
	pt.damping_max = 2.0
	pt.emission_sphere_radius = 0.3 * esc
	pt.emitting = true
	get_tree().create_timer(1.3).timeout.connect(pt.queue_free)

func _avalanche_carga(d: Dictionary) -> void:
	var corpo: Vector3 = d.corpo
	var pe: Vector3 = d.pe
	var esc: float = anim.escala
	_hud_foco(true)   # modo cutscene: a HUD sai e entram as faixas de cinema, como nas outras ultimates
	_frio_ult(true)
	_escurecer(true, corpo)
	_geada_tela(0.45, 2.0)
	# neve e cristais sendo sugados para ele
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("gelo", "#e8fbff", "#3be2f8", "#2ec3dc", "#1f6f8a")
	cena.add_child(pt)
	pt.global_position = corpo
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	pt.emission_sphere_radius = 2.6 * esc
	pt.amount = 60
	pt.lifetime = 0.6
	pt.explosiveness = 0.0
	pt.direction = Vector3.ZERO
	pt.spread = 0.0
	pt.initial_velocity_min = 0.0
	pt.initial_velocity_max = 0.0
	pt.gravity = Vector3.ZERO
	pt.radial_accel_min = -20.0 * esc
	pt.radial_accel_max = -14.0 * esc
	pt.damping_min = 0.0
	pt.damping_max = 0.0
	pt.emitting = true
	aval_nos.append(pt)
	var luz := OmniLight3D.new()
	luz.light_color = GELO
	luz.omni_range = 6.0
	luz.light_energy = 0.0
	cena.add_child(luz)
	luz.global_position = corpo + Vector3(0, 0, 0.8)
	var tl := luz.create_tween()
	tl.tween_property(luz, "light_energy", 3.5, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	aval_nos.append(luz)
	# pulsos no chao no ritmo da aura do sprite (o loop da carga dura 1 s)
	for i in 2:
		get_tree().create_timer(0.05 + i * 1.0).timeout.connect(_pulso_carga_ult.bind(pe, corpo, i))

func _pulso_carga_ult(pe: Vector3, corpo: Vector3, i: int) -> void:
	if aval_nos.is_empty():
		return
	var esc: float = anim.escala
	_onda(pe + Vector3(0, 0.1, 0.3), (3.0 + i * 1.2) * esc, 0.3, 0.6, Color(0.18, 0.76, 0.86), Color(0.8, 0.97, 1.0))
	_anel_gelo(pe + Vector3(0, 0.12, 0.3), (5.0 + i * 2.0) * esc, 3.2, 0.4)   # deitado no chao, sem cobrir ele
	_luz(corpo + Vector3(0, 0, 0.6), GELO, 5.0 + i * 3.0, 4.0, 0.2)
	anim.tremer(2 + i * 2, 8)

func _avalanche_salto(d: Dictionary) -> void:
	var pe: Vector3 = d.pe
	for n in aval_nos:
		if is_instance_valid(n):
			if n is CPUParticles3D:
				(n as CPUParticles3D).emitting = false
				get_tree().create_timer(0.7).timeout.connect(n.queue_free)
			else:
				n.queue_free()
	aval_nos.clear()
	if vin_tw:
		vin_tw.kill()
	if vinheta:
		vinheta.material.set_shader_parameter("forca", 0.0)
	# estouro de neve nos pes no impulso do salto
	_gelo_pixel(pe + Vector3(0, 0.05, 0.4), 0.45, 0.5)
	_lascas_gelo(pe + Vector3(0, 0.2, 0.4), 20, 5.0, 60.0)
	_onda(pe + Vector3(0, 0.1, 0.4), 2.6 * anim.escala, 0.3, 0.45, Color(0.18, 0.76, 0.86), Color(0.85, 0.98, 1.0))
	anim.tremer(5, 10)

func _avalanche_estrela(d: Dictionary) -> void:
	var topo: Vector3 = d.topo
	_luz(topo + Vector3(0, 0, 0.5), Color(0.85, 0.98, 1.0), 14.0, 6.0, 0.35)
	_anel_gelo(topo + Vector3(0, 0, 0.3), 4.0 * anim.escala, 1.0, 0.35)
	_clarao(Color(0.8, 0.95, 1.0), 0.2, 0.12)
	_hit_stop(0.12)

func _avalanche_impacto(d: Dictionary) -> void:
	var esc: float = anim.escala
	var chao: Vector3 = d.get("chao", d.pos)
	chao += Vector3(0, 0.05, 0.45)
	var centro: Vector3 = d.pos
	# o golpe principal: quadro de impacto
	_quadro_impacto("lucratis", chao + Vector3(0, 1.0, 0.1))
	# avalanche: estouro grande de neve e gelo em pixel art, lascas, anel de gelo deitado bem largo
	_gelo_pixel(chao + Vector3(-0.6, 0, 0), 0.7, 0.6)   # um pouco a frente do machado, sem engolir o Lucratis
	_lascas_gelo(chao + Vector3(0, 0.2, 0), 50, 9.0, 80.0)
	_anel_gelo(chao + Vector3(0, 0.15, 0), 14.0 * esc, 3.2, 0.55)
	get_tree().create_timer(0.1).timeout.connect(_anel_gelo.bind(chao + Vector3(0, 0.15, 0), 20.0 * esc, 3.2, 0.7))
	# 3D: gelo no chao, onda que corre ate os inimigos, luz forte, clarao
	_fx3("provocar_gelo", chao, {"scale": 1.6})
	_onda(chao + Vector3(0, 0.1, 0), 6.0 * esc, 0.3, 0.7, Color(0.18, 0.76, 0.86), Color(0.85, 0.98, 1.0))
	_luz(chao + Vector3(0, 1.5, 1.0), GELO, 18.0, 12.0, 0.5)
	_clarao(Color(0.8, 0.95, 1.0), 0.4, 0.25)
	_tranco_camera(-1.0)
	anim.tremer(14, 24)
	_empurrar_inimigos(chao, 0.6)
	get_tree().create_timer(0.8).timeout.connect(_soltar_inimigos.bind(0.5))
	# a avalanche: estouros de neve rolando do ponto do golpe ate o ultimo inimigo
	var mais_longe := chao
	for ip in d.get("inimigos", []):
		if (ip as Vector3).x < mais_longe.x:
			mais_longe = ip
	for i in 6:
		var t := float(i + 1) / 6.0
		var p_av := chao.lerp(mais_longe + Vector3(0, 0.05, 0.45), t)
		get_tree().create_timer(0.08 + i * 0.07).timeout.connect(_onda_avalanche.bind(p_av, i))
	_linhas_radiais(chao + Vector3(0, 1.0, 0), Color(0.85, 0.98, 1.0, 0.9), Color(0.18, 0.76, 0.86, 0.8))
	_geada_tela(0.52, 0.25)
	# neve caindo sobre o campo ate o fim da ultimate
	_neve_ult(centro.lerp(chao, 0.4))

func _onda_avalanche(p: Vector3, i: int) -> void:
	_gelo_pixel(p, 0.55 + i * 0.03, 0.55)
	_lascas_gelo(p + Vector3(0, 0.2, 0), 10, 6.0, 55.0)
	_luz(p + Vector3(0, 1.0, 0.8), GELO, 6.0, 5.0, 0.25)
	anim.tremer(4, 4)

# geada em pixel art crescendo das bordas da tela (fica abaixo da HUD)
const SH_GEADA := """shader_type canvas_item;
// gelo quebrado nas bordas da tela: cacos facetados (cada um com sua inclinacao, luz e brilho),
// rachaduras finas e o fundo distorcido por baixo do gelo, como vidro grosso
uniform float gelo = 0.0;
uniform float quebra = 0.0;   // 0 = inteira; 0 a 1 = os cacos racham, saltam para fora da tela e somem
uniform float aspecto = 1.777;
uniform float celulas = 16.0;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
vec2 h2(vec2 p){ p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float borda_uv(vec2 uv){ return min(min(uv.x, 1.0 - uv.x) * aspecto, min(uv.y, 1.0 - uv.y)); }
void fragment(){
	vec2 esc = vec2(aspecto, 1.0) * celulas;
	// na quebra, cada pedaco e empurrado para fora (na direcao da borda mais perto)
	vec2 fora = UV - 0.5;
	fora = abs(fora.x) * aspecto > abs(fora.y) ? vec2(sign(fora.x), 0.0) : vec2(0.0, sign(fora.y));
	vec2 p = (UV - fora * quebra * quebra * 0.25) * esc;
	vec2 i = floor(p);
	float f1 = 9.0; float f2 = 9.0; vec2 id = vec2(0.0); vec2 cen = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = i + vec2(float(x), float(y));
		vec2 c = g + h2(g);
		float dd = length(p - c);
		if (dd < f1) { f2 = f1; f1 = dd; id = g; cen = c; } else if (dd < f2) { f2 = dd; }
	}
	float larg = gelo * 0.16;                                 // largura maxima da faixa (fracao da altura)
	float r = h2(id + 3.7).x;
	float bc = borda_uv(cen / esc);                           // distancia do centro do caco ate a borda
	// cada caco cresce e recua devagar no seu proprio ritmo: o gelo avanca e estala nas bordas
	float vivo = 0.88 + 0.18 * sin(TIME * (0.9 + r * 0.8) + r * 12.0);
	float dentro = step(bc, larg * (0.45 + 0.9 * r) * vivo);  // cacos inteiros: contorno quebrado
	dentro = max(dentro, step(borda_uv(UV), larg * 0.25));    // colado na borda nunca fica falha
	dentro *= step(0.001, gelo);
	// faceta: cada caco inclinado para um lado -> luz e sombra diferentes
	float giro = TIME * (0.4 + r * 0.6) * (r > 0.5 ? 1.0 : -1.0);
	vec2 n0 = normalize(h2(id + 9.1) * 2.0 - 1.0);
	vec2 n = normalize(n0 + 0.35 * vec2(cos(giro), sin(giro)));   // a faceta balanca: a luz corre pelos cacos
	float luz = 0.5 + 0.5 * dot(n, normalize(vec2(-0.6, -0.8)));
	float brilho = pow(luz, 10.0);
	// rachadura entre cacos
	float racha = 1.0 - smoothstep(0.0, 0.06, f2 - f1);
	// reflexo varrendo a moldura na diagonal e cintilas pulando de caco em caco
	float varre = smoothstep(0.0, 0.08, 0.08 - abs(fract(dot(UV * vec2(aspecto, 1.0), vec2(0.5, 0.5)) * 0.6 - TIME * 0.22) - 0.5));
	float cintila = step(0.93, fract(r * 37.0 + TIME * 0.9)) * (1.0 - smoothstep(0.0, 0.35, f1));
	// fundo distorcido pela espessura do gelo
	vec3 fundo = texture(tela, SCREEN_UV + n * (0.006 + 0.002 * sin(TIME * 1.7 + r * 6.0))).rgb;
	vec3 gelo_c = mix(vec3(0.10, 0.45, 0.60), vec3(0.62, 0.92, 1.0), luz);
	vec3 c = mix(fundo, gelo_c, 0.55) + vec3(0.9, 0.98, 1.0) * brilho * 0.8;
	c = mix(c, vec3(0.92, 0.99, 1.0), racha * 0.85);
	c += vec3(0.8, 0.95, 1.0) * (varre * 0.45 + cintila * 0.9);
	c += vec3(1.0) * racha * smoothstep(0.0, 0.15, quebra) * (1.0 - quebra) * 1.5;   // rachaduras acendem no estalo
	float a = dentro * (0.78 + 0.2 * racha) * (1.0 - smoothstep(0.35, 1.0, quebra));
	COLOR = vec4(c, a);
}"""
var geada: ColorRect
var geada_tw: Tween
func _geada_tela(alvo: float, dur: float) -> void:
	if geada == null:
		var camada := CanvasLayer.new()
		camada.layer = 6
		add_child(camada)
		geada = ColorRect.new()
		geada.set_anchors_preset(Control.PRESET_FULL_RECT)
		geada.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = SH_GEADA
		sm.shader = sh
		sm.set_shader_parameter("gelo", 0.0)
		geada.material = sm
		camada.add_child(geada)
	var tam := get_viewport().get_visible_rect().size
	geada.material.set_shader_parameter("aspecto", tam.x / tam.y)
	if geada_tw:
		geada_tw.kill()
	geada_tw = create_tween()
	geada_tw.tween_property(geada.material, "shader_parameter/gelo", alvo, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# no alto do salto: tudo para, close no rosto do Lucratis com a frase
func _avalanche_apice(_d: Dictionary) -> void:
	_geada_tela(0.5, 0.4)

func _avalanche_close_final() -> void:
	_geada_tela(0.62, 0.5)   # o gelo aperta enquanto ele fala
	_close_lucratis("— A montanha não recua.")

# a queda: riscos de velocidade subindo pela tela e um rastro de gelo atras dele
func _avalanche_queda(d: Dictionary) -> void:
	var camada := _camada_tela()
	var tam := get_viewport().get_visible_rect().size
	for k in 26:
		var r := ColorRect.new()
		r.material = mat_add
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.color = Color(0.6, 0.92, 1.0, randf_range(0.35, 0.8)) if k % 3 else Color(1, 1, 1, 0.85)
		r.size = Vector2(randf_range(3.0, 9.0), tam.y * randf_range(0.25, 0.6))
		r.position = Vector2(randf() * tam.x, tam.y + randf() * tam.y * 0.5)
		camada.add_child(r)
		var tw := r.create_tween()
		tw.tween_property(r, "position:y", -r.size.y - 50.0, randf_range(0.25, 0.45)).set_delay(randf() * 0.3)
		tw.tween_callback(r.queue_free)
	var no: Node3D = d.get("no")
	if no:
		var pt := _particulas_fogo("Brasas")
		pt.mesh.material.albedo_texture = _tex_gota("gelo", "#e8fbff", "#3be2f8", "#2ec3dc", "#1f6f8a")
		no.add_child(pt)
		pt.position = Vector3(0, 1.0 * anim.escala, 0.2)
		pt.amount = 40
		pt.lifetime = 0.5
		pt.explosiveness = 0.0
		pt.direction = Vector3(0, 1, 0)
		pt.spread = 20.0
		pt.initial_velocity_min = 2.0
		pt.initial_velocity_max = 4.0
		pt.gravity = Vector3.ZERO
		pt.local_coords = false
		pt.emission_sphere_radius = 0.5 * anim.escala
		pt.emitting = true
		get_tree().create_timer(0.9).timeout.connect(_parar_particulas.bind(pt))
		get_tree().create_timer(1.6).timeout.connect(pt.queue_free)

func _parar_particulas(pt) -> void:
	if is_instance_valid(pt):
		(pt as CPUParticles3D).emitting = false

# ultimo ciclo: cada inimigo fica preso num bloco de gelo; no grito final os blocos estouram
var prisoes: Array = []
func _avalanche_congelar(d: Dictionary) -> void:
	# casulo de cristais: prismas de gelo pontudos e inclinados crescendo em volta de cada inimigo
	var esc: float = anim.escala
	for ip in d.get("inimigos", []):
		var p: Vector3 = ip
		var mt := StandardMaterial3D.new()
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color = Color(0.6, 0.9, 1.0, 0.42)
		mt.roughness = 0.05
		mt.metallic_specular = 1.0
		mt.emission_enabled = true
		mt.emission = Color(0.25, 0.7, 1.0)
		mt.emission_energy_multiplier = 0.55
		mt.rim_enabled = true
		mt.rim = 1.0
		mt.rim_tint = 0.1
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		var grupo := Node3D.new()
		cena.add_child(grupo)
		grupo.global_position = p + Vector3(0, 0, 0.45)
		var n := 9
		for j in n:
			var cr := MeshInstance3D.new()
			var cil := CylinderMesh.new()
			var alto := randf_range(1.3, 2.6) * esc
			cil.height = alto
			cil.top_radius = 0.0
			cil.bottom_radius = randf_range(0.22, 0.42) * esc
			cil.radial_segments = randi_range(4, 6)
			cil.rings = 1
			cr.mesh = cil
			cr.material_override = mt
			cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grupo.add_child(cr)
			# espalhados em leque, os de fora mais inclinados e mais baixos
			var t := (float(j) / float(n - 1)) * 2.0 - 1.0
			var inclina := t * 0.75 + randf_range(-0.12, 0.12)
			cr.rotation = Vector3(randf_range(-0.25, 0.25), randf_range(0, TAU), -inclina)
			cr.position = Vector3(t * 0.55 * esc, alto * 0.5 * cos(inclina) - 0.1, randf_range(-0.25, 0.25))
			cr.scale = Vector3(1, 0.01, 1)
			var tw := cr.create_tween()
			tw.tween_interval(abs(t) * 0.08)
			tw.tween_property(cr, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		prisoes.append(grupo)
		_lascas_gelo(p + Vector3(0, 0.3, 0.5), 8, 4.0, 60.0)
	_luz(anim._centro_grupo() + Vector3(0, 1.2, 1.0), GELO, 10.0, 8.0, 0.4)
	_geada_tela(0.55, 0.3)

func _quebrar_geada() -> void:
	if geada == null:
		return
	if geada_tw:
		geada_tw.kill()
	geada.material.set_shader_parameter("quebra", 0.0)
	geada_tw = create_tween()
	geada_tw.tween_property(geada.material, "shader_parameter/quebra", 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	geada_tw.tween_callback(_zerar_geada)
	# cacos de gelo voando das bordas para fora da tela, girando
	var camada := geada.get_parent()
	var tam := get_viewport().get_visible_rect().size
	for k in 140:
		var caco := Polygon2D.new()
		var grande := k % 5 == 0
		var r := (randf_range(0.02, 0.045) if grande else randf_range(0.004, 0.016)) * tam.x   # proporcional a tela (4K)
		var pts := PackedVector2Array()
		var lados := randi_range(3, 5)
		for j in lados:
			var ang := TAU * j / lados + randf_range(-0.4, 0.4)
			pts.append(Vector2(cos(ang), sin(ang)) * r * randf_range(0.5, 1.0))
		caco.polygon = pts
		caco.color = Color(0.7, 0.95, 1.0, 0.85) if k % 3 else Color(0.95, 1.0, 1.0, 0.95)
		var lado := k % 4
		var pos := Vector2(tam.x - randf() * tam.x * 0.07, randf() * tam.y)
		var dir := Vector2(1, randf_range(-0.5, 0.5))
		if lado == 0:
			pos = Vector2(randf() * tam.x, randf() * tam.y * 0.1)
			dir = Vector2(randf_range(-0.5, 0.5), -1)
		elif lado == 1:
			pos = Vector2(randf() * tam.x, tam.y - randf() * tam.y * 0.1)
			dir = Vector2(randf_range(-0.5, 0.5), 1)
		elif lado == 2:
			pos = Vector2(randf() * tam.x * 0.07, randf() * tam.y)
			dir = Vector2(-1, randf_range(-0.5, 0.5))
		caco.position = pos
		camada.add_child(caco)
		var tw := caco.create_tween().set_parallel()
		# os grandes saltam para fora; os pequenos espirram e caem
		var destino := pos + dir.normalized() * randf_range(0.15, 0.35) * tam.x if grande else pos + dir.normalized() * randf_range(0.03, 0.12) * tam.x + Vector2(0, randf_range(0.1, 0.3) * tam.y)
		tw.tween_property(caco, "position", destino, randf_range(0.45, 0.8)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if grande else Tween.EASE_IN)
		tw.tween_property(caco, "rotation", randf_range(-6.0, 6.0), 0.7)
		tw.tween_property(caco, "modulate:a", 0.0, 0.7).set_delay(0.2)
		tw.chain().tween_callback(caco.queue_free)

# po de gelo: pontinhos claros que brilham e ficam flutuando um pouco antes de sumir
func _po_gelo(c: Vector3, qtd: int) -> void:
	var esc: float = anim.escala
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("neve", "#ffffff", "#e8fbff", "#bff4ff", "#8fd8ea")
	cena.add_child(pt)
	pt.global_position = c
	pt.one_shot = true
	pt.explosiveness = 0.9
	pt.amount = qtd
	pt.lifetime = 1.4
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 180.0
	pt.initial_velocity_min = 1.0 * esc
	pt.initial_velocity_max = 4.0 * esc
	pt.gravity = Vector3(0, -1.5, 0)
	pt.damping_min = 2.0
	pt.damping_max = 4.0
	pt.scale_amount_min = 0.4
	pt.scale_amount_max = 0.8
	pt.emission_sphere_radius = 0.8 * esc
	pt.emitting = true
	get_tree().create_timer(1.8).timeout.connect(pt.queue_free)

func _zerar_geada() -> void:
	geada.material.set_shader_parameter("gelo", 0.0)
	geada.material.set_shader_parameter("quebra", 0.0)

func _avalanche_estilhacar(_d: Dictionary) -> void:
	_quebrar_geada()
	for m in prisoes:
		if not is_instance_valid(m):
			continue
		var p: Vector3 = (m as Node3D).global_position
		var esc: float = anim.escala
		_gelo_pixel(p + Vector3(0, 0, 0.2), 0.6, 0.5)
		# muitas lascas: uma rajada rapida para todo lado, outra para cima e po de gelo brilhando
		_lascas_gelo(p + Vector3(0, 1.0 * esc, 0), 60, 11.0, 180.0)
		_lascas_gelo(p + Vector3(0, 0.5 * esc, 0), 40, 7.0, 50.0)
		_po_gelo(p + Vector3(0, 1.0 * esc, 0.2), 50)
		# cada cristal do casulo voa para longe girando e cai
		for cr in (m as Node3D).get_children():
			var c3 := cr as Node3D
			var lado := signf(c3.position.x) if absf(c3.position.x) > 0.05 else (1.0 if randf() > 0.5 else -1.0)
			var alvo := c3.position + Vector3(lado * randf_range(1.5, 3.2), randf_range(0.8, 2.2), randf_range(0.3, 1.2)) * esc
			var tw := c3.create_tween().set_parallel()
			tw.tween_property(c3, "position", alvo, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(c3, "rotation", c3.rotation + Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), 0.75)
			tw.tween_property(c3, "scale", Vector3.ONE * randf_range(0.3, 0.7), 0.75)
			tw.chain().tween_property(c3, "position:y", alvo.y - 3.0 * esc, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var tf := (m as Node3D).create_tween()
		tf.tween_interval(0.8)
		tf.tween_callback(m.queue_free)
	prisoes.clear()
	_clarao(Color(0.85, 0.97, 1.0), 0.45, 0.25)
	_linhas_radiais(anim._centro_grupo() + Vector3(0, 1.0, 0), Color(0.9, 0.99, 1.0, 0.9), Color(0.23, 0.89, 0.97, 0.8))
	_tranco_camera(1.0)
	anim.tremer(12, 18)
	_hit_stop(0.14)

# Protecao no grupo (a fortaleza): escudo de gelo se fechando sobre cada heroi
func _avalanche_protecao(d: Dictionary) -> void:
	var i := 0
	for hp in d.get("herois", []):
		var p: Vector3 = hp
		get_tree().create_timer(0.12 * i).timeout.connect(_escudo_gelo.bind(p))
		i += 1

func _escudo_gelo(p: Vector3) -> void:
	var esc: float = anim.escala
	var c := p + Vector3(0, 1.1 * esc, 0.5)
	_anel_gelo(c, 3.4 * esc, 1.0, 0.45)
	_onda(p + Vector3(0, 0.1, 0.4), 2.0 * esc, 0.3, 0.5, Color(0.18, 0.76, 0.86), Color(0.85, 0.98, 1.0))
	_lascas_gelo(p + Vector3(0, 0.2, 0.4), 10, 4.0, 40.0)
	_luz(c + Vector3(0, 0, 0.6), GELO, 6.0, 4.0, 0.4)

func _neve_ult(c: Vector3) -> void:
	if neve_ult and is_instance_valid(neve_ult):
		neve_ult.queue_free()
	var esc: float = anim.escala
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("neve", "#ffffff", "#e8fbff", "#bff4ff", "#8fd8ea")
	cena.add_child(pt)
	pt.global_position = c + Vector3(0, 5.0 * esc, 0.5)
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(7.0, 0.2, 1.5) * esc
	pt.amount = 70
	pt.lifetime = 2.6
	pt.explosiveness = 0.0
	pt.direction = Vector3(-0.3, -1, 0)
	pt.spread = 15.0
	pt.initial_velocity_min = 0.8 * esc
	pt.initial_velocity_max = 1.6 * esc
	pt.gravity = Vector3(0, -0.6, 0)
	pt.damping_min = 0.0
	pt.damping_max = 0.0
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 0.9
	pt.preprocess = 0.0
	pt.emitting = true
	neve_ult = pt

func _avalanche_espinhos(d: Dictionary) -> void:
	var n: int = d.get("n", 0)
	await get_tree().create_timer(float(d.get("atraso", 0.6))).timeout
	var esc: float = anim.escala
	var ultimo := n >= 3
	# inimigos mais longe da camera que o Lucratis: os espinhos deles vao para tras dele
	# (profundidade medida no chao, ao longo da direcao da camera: ele esta afundado no lago)
	var cam := get_viewport().get_camera_3d()
	var luc = anim.hud._sprite_heroi("lucratis")
	var frente := Vector3.ZERO
	var d_luc := 0.0
	if cam and luc:
		frente = -cam.global_transform.basis.z
		frente.y = 0.0
		frente = frente.normalized()
		d_luc = ((luc as Node3D).global_position - cam.global_position).dot(frente)
	for ip in d.get("inimigos", []):
		var p: Vector3 = ip
		var atras := cam != null and luc != null and (p - cam.global_position).dot(frente) > d_luc - 0.3
		# so quem fica atras dele NA TELA (os outros continuam normais, senao a agua do lago cobre os espinhos)
		if atras:
			var larg := get_viewport().get_visible_rect().size.x
			atras = absf(cam.unproject_position(p).x - cam.unproject_position((luc as Node3D).global_position).x) < larg * 0.14
		_espinhos_ult(p, 1.5 if ultimo else 1.2, atras)
		_lascas_gelo(p + Vector3(0, 0.3, 0.4), 14 if ultimo else 9, 6.5 if ultimo else 5.0, 50.0)
		_luz(p + Vector3(0, 1.0, 0.8), GELO, 6.0 if ultimo else 4.0, 4.0, 0.25)
	anim.tremer(6 if ultimo else 3, 10)
	if ultimo:
		_clarao(Color(0.8, 0.95, 1.0), 0.3, 0.2)
		_hit_stop(0.12)

func _espinhos_ult(p: Vector3, esc: float, atras: bool) -> void:
	var n = await _fx3("ult_espinhos", p + Vector3(0, 0, 0.3), {"scale": esc})
	if not atras or not (n is Node):
		return
	# as camadas do efeito vao nascendo; reaplica algumas vezes
	for i in 4:
		_prioridade(n, -40)
		await get_tree().process_frame

# render_priority em tudo que o efeito desenha (desenhado antes de quem tem prioridade maior).
# Os materiais sao copiados antes: o efeito pode dividir material com os espinhos dos outros inimigos.
func _prioridade(n: Node, pr: int) -> void:
	if not is_instance_valid(n):
		return
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.sorting_offset = -50.0
		if gi.has_meta("pr_feito"):
			continue
		if gi.material_override:
			var mo := gi.material_override.duplicate() as Material
			mo.render_priority = pr
			gi.material_override = mo
		elif gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			var mi := gi as MeshInstance3D
			for si in mi.mesh.get_surface_count():
				var m := mi.get_active_material(si)
				if m:
					var md := m.duplicate() as Material
					md.render_priority = pr
					mi.set_surface_override_material(si, md)
		gi.set_meta("pr_feito", true)

func _avalanche_fim() -> void:
	_hud_foco(false)
	_frio_ult(false)
	_geada_tela(0.0, 0.8)
	if neve_ult and is_instance_valid(neve_ult):
		neve_ult.emitting = false
		get_tree().create_timer(3.0).timeout.connect(neve_ult.queue_free)
	neve_ult = null

# ---------------------------------------------------------------- Bloqueio de Ferro (defesa do Lucratis)
# Mesma receita do aparar do Caesar: no instante do bloqueio, faiscas de aco e gelo com o quadro de
# impacto (e o hit-stop preso nele), escudo de gelo se abrindo no machado, faiscas em pixel art, ele
# arrastando um pouco para tras com poeira nos pes e o inimigo ricocheteando. Segurando: o aco range.
# Contra-ataque: estouro de gelo no inimigo, lascas, inimigo jogado para tras.
func _bloqueio_ferro(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var pe: Vector3 = d.pe
	var esc: float = anim.escala
	var n = await _fx3("bloqueio_ferro", p + Vector3(0, 0, 0.3), {"scale": 0.6})
	_hit_stop_quando_quadro(n, 0.22)
	# escudo de gelo se abrindo em volta do machado
	_anel_gelo(p + Vector3(0, 0, 0.35), 1.8 * esc, 1.0, 0.25)
	get_tree().create_timer(0.06).timeout.connect(_anel_gelo.bind(p + Vector3(0, 0, 0.35), 2.8 * esc, 1.0, 0.3))
	# faiscas de aco em pixel art (brancas e cinza) espirrando para o lado do inimigo, e lascas de gelo
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("aco", "#ffffff", "#e8f2f6", "#9da8b0", "#707883")
	cena.add_child(pt)
	pt.global_position = p + Vector3(0, 0, 0.4)
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.amount = 34
	pt.lifetime = 0.5
	pt.direction = Vector3(-1, 0.4, 0)
	pt.spread = 55.0
	pt.initial_velocity_min = 5.0 * esc
	pt.initial_velocity_max = 10.0 * esc
	pt.gravity = Vector3(0, -14.0, 0)
	pt.damping_min = 2.0
	pt.damping_max = 4.0
	pt.emission_sphere_radius = 0.1 * esc
	pt.emitting = true
	get_tree().create_timer(0.9).timeout.connect(pt.queue_free)
	_lascas_gelo(p + Vector3(0, 0, 0.4), 14, 6.0, 70.0)
	_luz(p + Vector3(0, 0, 0.6), Color(0.85, 0.97, 1.0), 10.0, 4.0, 0.25)
	_clarao(Color(0.85, 0.97, 1.0), 0.22, 0.1)
	anim.tremer(6, 10)
	# ele arrasta para tras com o tranco (poeira nos pes) e volta
	var no: Node3D = d.get("no")
	if no:
		var base := no.global_position
		var tw := no.create_tween()
		tw.tween_interval(0.1)
		tw.tween_property(no, "global_position", base + Vector3(0.3 * esc, 0, 0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(no, "global_position", base, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_gelo_pixel(pe + Vector3(0.2, 0.02, 0.4), 0.3, 0.4)
	_onda(pe + Vector3(0, 0.1, 0.4), 1.6 * esc, 0.3, 0.35, Color(0.44, 0.47, 0.51), Color(0.9, 0.95, 1.0))
	# o inimigo ricocheteia
	var k: int = d.get("alvo", -1)
	if k >= 0 and k < anim.hud.inimigos.size():
		var ne := anim.hud.inimigos[k].no3d as Node3D
		if ne:
			var orig := ne.global_position
			var te := ne.create_tween()
			te.tween_interval(0.1)
			te.tween_property(ne, "global_position", orig + Vector3(-0.4 * esc, 0, 0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			te.tween_property(ne, "global_position", orig, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _bloqueio_segura(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	for i in 4:
		get_tree().create_timer(i * 0.11).timeout.connect(_rangido_aco.bind(p))

func _rangido_aco(p: Vector3) -> void:
	var esc: float = anim.escala
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("aco", "#ffffff", "#e8f2f6", "#9da8b0", "#707883")
	cena.add_child(pt)
	pt.global_position = p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.15, 0.15), 0.4)
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.amount = 6
	pt.lifetime = 0.35
	pt.direction = Vector3(-1, 0.6, 0)
	pt.spread = 40.0
	pt.initial_velocity_min = 3.0 * esc
	pt.initial_velocity_max = 6.0 * esc
	pt.gravity = Vector3(0, -12.0, 0)
	pt.emission_sphere_radius = 0.05 * esc
	pt.emitting = true
	get_tree().create_timer(0.6).timeout.connect(pt.queue_free)
	_luz(p + Vector3(0, 0, 0.5), Color(0.9, 0.97, 1.0), 3.0, 2.5, 0.08)

func _contra_lucratis(d: Dictionary) -> void:
	var p: Vector3 = d.pos
	var esc: float = anim.escala
	var c := p + Vector3(0, 0.05, 0.45)
	# o golpe do machado manda uma onda de gelo rasgando o chao ate o inimigo
	var luc = anim.hud._sprite_heroi("lucratis")
	if luc:
		var de := ((luc as Node3D).get_parent() as Node3D).global_position + Vector3(-0.8 * esc, 0.05, 0.45)
		for i in 5:
			var t := float(i) / 5.0
			get_tree().create_timer(i * 0.025).timeout.connect(_rastro_contra.bind(de.lerp(c, t)))
	_lascas_gelo(c + Vector3(0, 0.3, 0), 10, 5.0, 40.0)
	_gelo_pixel(c, 0.45, 0.45)
	_lascas_gelo(c + Vector3(0, 1.0 * esc, 0), 26, 7.0, 90.0)
	_onda(c + Vector3(0, 0.1, 0), 2.2 * esc, 0.3, 0.4, Color(0.18, 0.76, 0.86), Color(0.85, 0.98, 1.0))
	_luz(c + Vector3(0, 1.0, 0.6), GELO, 8.0, 5.0, 0.25)
	_clarao(Color(0.8, 0.95, 1.0), 0.2, 0.12)
	_hit_stop(0.1)
	anim.tremer(6, 12)
	var k: int = d.get("alvo", -1)
	if k >= 0 and k < anim.hud.inimigos.size():
		var ne := anim.hud.inimigos[k].no3d as Node3D
		if ne:
			var orig := ne.global_position
			var te := ne.create_tween()
			te.tween_property(ne, "global_position", orig + Vector3(-0.5 * esc, 0, 0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			te.tween_interval(0.25)
			te.tween_property(ne, "global_position", orig, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _rastro_contra(p: Vector3) -> void:
	_gelo_pixel(p, 0.22, 0.3)
	_lascas_gelo(p + Vector3(0, 0.1, 0), 5, 4.0, 35.0)

# ================================================================ INIMIGOS
# Mesma receita dos herois (docs/guia_estilo_efeitos.md): o que sai do inimigo em pixel art na paleta
# dele, o impacto no heroi em 3D e peso no golpe. Ataque de inimigo nao tem quadro de impacto.

func _paleta_agua(mt: ShaderMaterial) -> void:
	# de fora para dentro: azul fundo, azul, ciano, espuma clara
	mt.set_shader_parameter("k0", Vector3(0.11, 0.30, 0.56))   # #1d4d8f
	mt.set_shader_parameter("k1", Vector3(0.18, 0.50, 0.82))   # #2f7fd0
	mt.set_shader_parameter("k2", Vector3(0.37, 0.72, 0.94))   # #5fb8f0
	mt.set_shader_parameter("k3", Vector3(0.66, 0.89, 1.0))    # #a9e4ff
	mt.set_shader_parameter("k4", Vector3(0.91, 0.98, 1.0))    # #e8fbff
	mt.set_shader_parameter("k5", Vector3(1.0, 1.0, 1.0))
	mt.set_shader_parameter("ganho", 1.0)

# Esguicho de agua em pixel art (feito do zero): arcos de liquido saindo em leque do ponto do golpe,
# cada um uma parabola grossa com miolo de espuma e borda azul funda, que se esticam, afinam e se
# quebram em gotas antes de cair. Grade de pixels do sprite (0,025 m), 12 fps.
const SH_ARCOS_AGUA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float vida = 0.0;
uniform float pixels = 160.0;
uniform float lado = 1.0;      // 1 = espirra para a direita (para longe de quem atacou)
uniform float semente = 0.0;
uniform vec3 fundo = vec3(0.05, 0.16, 0.36);    // mais escuras que a paleta: o brilho da cena clareia
uniform vec3 agua = vec3(0.13, 0.40, 0.72);
uniform vec3 claro = vec3(0.32, 0.65, 0.90);
uniform vec3 espuma = vec3(0.75, 0.90, 1.0);
float h(float x){ return fract(sin(x * 78.233 + semente) * 43758.5453); }
void fragment(){
	float v = floor(vida * 12.0) / 12.0;                   // 12 fps, em degraus como o sprite
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = (uv - 0.5) * 2.0;
	p.y = -p.y;                                          // y para cima
	p.x *= lado;
	float melhor = 9.0; float tmelhor = 0.0; float esp = 0.0; float quebra = 0.0;
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float ang = mix(-0.35, 1.45, fi / 6.0) + (h(fi) - 0.5) * 0.25;   // leque: um pouco para tras ate bem para a frente
		float vel = mix(0.85, 1.35, h(fi + 3.1)) * 1.45;
		vec2 v0 = vec2(sin(ang), cos(ang)) * vel;
		float g = 1.9;
		float cab = clamp(v * 1.25, 0.0, 1.0);                 // ponta do arco
		float rab = clamp(v * 1.25 - mix(0.25, 0.45, h(fi + 7.0)), 0.0, 1.0);   // rabo vai alcancando a ponta
		for (int k = 0; k <= 10; k++) {
			float t = mix(rab, cab, float(k) / 10.0);
			vec2 q = v0 * t + vec2(0.0, -g * t * t);
			float d = length(p - q);
			float largura = mix(0.1, 0.03, t) * (1.0 - v * 0.6);
			float dd = d - largura;
			if (dd < melhor) { melhor = dd; tmelhor = t; esp = largura; quebra = fi; }
		}
	}
	// depois do meio da vida o arco se parte em gotas (faixas que somem ao longo dele)
	float gotas = step(0.5, fract(tmelhor * 9.0 + h(quebra) * 3.0));
	float partido = mix(1.0, gotas, smoothstep(0.45, 0.75, v));
	float dentro = step(melhor, 0.0) * partido * (1.0 - step(0.96, v));
	float miolo = step(melhor, -esp * 0.45);
	vec3 c = mix(fundo, agua, step(melhor, -esp * 0.15));
	c = mix(c, claro, miolo);
	c = mix(c, espuma, step(melhor, -esp * 0.75));
	ALBEDO = c;
	ALPHA = dentro;
}
"""
var sh_arcos_agua: Shader

func _esguicho_agua(c: Vector3, tam: float, dur: float, lado: float) -> void:
	if sh_arcos_agua == null:
		sh_arcos_agua = Shader.new()
		sh_arcos_agua.code = SH_ARCOS_AGUA
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam) * anim.escala
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_arcos_agua
	mt.set_shader_parameter("pixels", tam / 0.025)
	mt.set_shader_parameter("lado", lado)
	mt.set_shader_parameter("semente", randf() * 50.0)
	mt.render_priority = 11
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)

func _respingo_agua(c: Vector3, tam: float, dur: float, qtd: int, vel: float, abre: float) -> void:
	if sh_explosao == null:
		sh_explosao = Shader.new()
		sh_explosao.code = SH_EXPLOSAO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.6, 5.6) * tam * anim.escala
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_explosao
	mt.set_shader_parameter("pixels", 224.0 * tam)
	mt.set_shader_parameter("semente", randf() * 40.0)
	_paleta_agua(mt)
	mt.render_priority = 10
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)
	if qtd > 0:
		var pt := _particulas_fogo("Brasas")
		pt.mesh.material.albedo_texture = _tex_gota("agua", "#e8fbff", "#5fb8f0", "#2f7fd0", "#1d4d8f")
		cena.add_child(pt)
		pt.global_position = c
		pt.one_shot = true
		pt.explosiveness = 0.95
		pt.amount = qtd
		pt.lifetime = 0.7
		pt.direction = Vector3(0, 1, 0)
		pt.spread = abre
		pt.initial_velocity_min = vel * 0.5 * anim.escala
		pt.initial_velocity_max = vel * anim.escala
		pt.gravity = Vector3(0, -14.0, 0)
		pt.damping_min = 1.0
		pt.damping_max = 2.0
		pt.emission_sphere_radius = 0.2 * anim.escala
		pt.emitting = true
		get_tree().create_timer(1.1).timeout.connect(pt.queue_free)

# Tritao Escaramucador (Ladino, Agua, emboscada): a estocada da lanca (quadro 4) dispara um jato de agua
# em pixel art que voa reto ate o heroi e estoura nele (respingo, gotas, impacto 3D azul, tranco).
func _ataque_escaramucador(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var ponta: Vector3 = anim._ponto_quadro(spr, Vector2(148, 52))
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.2, 0.3))   # centralizado no heroi
	_respingo_agua(ponta + Vector3(0, 0, 0.2), 0.18, 0.3, 8, 4.0, 50.0)
	var jato := _criar_bola_fogo(ponta, 0.55)
	var mt: ShaderMaterial = jato.get_node("Chama").material_override
	_paleta_agua(mt)
	(jato.get_node("Luz") as OmniLight3D).light_color = Color(0.4, 0.75, 1.0)
	(jato.get_node("Fumaca") as CPUParticles3D).emitting = false
	var gotas := jato.get_node("Brasas") as CPUParticles3D
	gotas.mesh.material.albedo_texture = _tex_gota("agua", "#e8fbff", "#5fb8f0", "#2f7fd0", "#1d4d8f")
	gotas.emitting = true
	gotas.amount = 30
	var dir := Vector2(ponta.x - alvo.x, ponta.y - alvo.y).normalized()
	mt.set_shader_parameter("raio", 0.2)
	mt.set_shader_parameter("cauda", dir)
	mt.set_shader_parameter("comp_cauda", 0.9)   # jato comprido, como uma lanca de agua
	mt.set_shader_parameter("vel", 2.5)
	gotas.direction = Vector3(dir.x, dir.y + 0.2, 0)
	# 3D: a mesma casca de agua da esfera da Maga, esticada como uma lanca de agua em volta do jato
	var casca := _casca_agua(jato, 0.32 * anim.escala)
	casca.position = Vector3(dir.x, dir.y, 0) * 0.45 * anim.escala   # o corpo da lanca fica para tras da ponta
	casca.rotation.z = atan2(-dir.y, -dir.x)
	casca.scale = Vector3(0.5, 0.3, 0.3)
	# lanca de agua: fina e comprida, no estilo da estocada dele
	casca.create_tween().tween_property(casca, "scale", Vector3(3.0, 0.42, 0.42), 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := jato.create_tween()
	tw.tween_property(jato, "global_position", alvo, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_estourar_casca.bind(casca))
	tw.tween_callback(_bola_fogo_chegou.bind(jato))
	tw.tween_callback(_impacto_agua.bind(alvo, d.get("heroi", ""), 1.0))

# Sentinela de Coral (Guerreiro, Agua, protege aliados): a maca de coral bate no chao (quadro 6) e
# manda uma faixa de agua correndo reto pelo chao ate o heroi, com esguichos brotando em sequencia e
# lascas de coral; no heroi, o impacto de agua mais pesado, com coral estilhacando.
func _lascas_coral(c: Vector3, qtd: int, vel: float, abre: float) -> void:
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("coral", "#ffd3c4", "#f2a08a", "#e8735a", "#8c3a2e")
	cena.add_child(pt)
	pt.global_position = c
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = qtd
	pt.lifetime = 0.8
	pt.direction = Vector3(0, 1, 0)
	pt.spread = abre
	pt.initial_velocity_min = vel * 0.5 * anim.escala
	pt.initial_velocity_max = vel * anim.escala
	pt.gravity = Vector3(0, -16.0, 0)
	pt.damping_min = 1.0
	pt.damping_max = 2.0
	pt.emission_sphere_radius = 0.15 * anim.escala
	pt.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pt.queue_free)

func _ataque_sentinela(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var maca: Vector3 = anim._ponto_quadro(spr, Vector2(171, 116))
	var chao := Vector3(maca.x, ((spr.get_parent() as Node3D).global_position.y), maca.z) + Vector3(0, 0.03, 0.3)
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.2, 0.3))   # centralizado no heroi
	var sh = anim.hud._sprite_heroi(d.get("heroi", ""))
	var pe_heroi: Vector3 = ((sh as Node3D).get_parent() as Node3D).global_position + Vector3(0, 0.03, 0.3) if sh else Vector3(alvo.x, chao.y, alvo.z)
	# a pancada: estouro de agua e coral onde a maca bate, poeira e tremor
	_esguicho_agua(chao + Vector3(0, 0.3 * esc, 0.05), 2.2, 0.5, 1.0)
	_respingo_agua(chao + Vector3(0, 0.2, 0), 0.25, 0.35, 16, 5.0, 60.0)
	_lascas_coral(chao + Vector3(0, 0.2, 0), 18, 6.0, 55.0)
	_luz(chao + Vector3(0, 0.6, 0.6), Color(0.5, 0.8, 1.0), 4.0, 3.0, 0.2)
	anim.tremer(5, 8)
	# a faixa de agua correndo pelo chao ate o heroi (esguichos brotando um atras do outro)
	var n := 6
	for i in n:
		var t := float(i + 1) / float(n + 1)
		get_tree().create_timer(0.04 + i * 0.045).timeout.connect(_jorro_caminho.bind(chao.lerp(pe_heroi, t), 0.7 + t * 0.6))
	# no heroi: o impacto de agua mais pesado, com coral estilhacando
	get_tree().create_timer(0.04 + n * 0.045).timeout.connect(_impacto_sentinela.bind(alvo, d.get("heroi", "")))

func _jorro_caminho(p: Vector3, tam: float) -> void:
	_esguicho_agua(p + Vector3(0, 0.25 * tam * anim.escala, 0), 1.6 * tam, 0.4, 1.0)
	_respingo_agua(p + Vector3(0, 0.1, 0), 0.12 * tam, 0.3, 6, 4.0, 40.0)
	_lascas_coral(p + Vector3(0, 0.1, 0), 4, 4.0, 40.0)

func _impacto_sentinela(alvo: Vector3, heroi: String) -> void:
	_impacto_agua(alvo, heroi, 1.25, false)   # sem congelar: a faixa de agua corre em velocidade normal
	_lascas_coral(alvo, 20, 7.0, 90.0)
	anim.tremer(7, 12)

# Maga das Profundezas (Mago, Agua, magia de agua): a esfera que o sprite junta na mao (quadros 5 a 9)
# vira uma esfera de agua em pixel art que voa em arco ate o heroi, com rastro de bolhas; no heroi
# estoura em esguicho, bolhas subindo devagar (o toque magico) e o impacto de agua.
func _bolhas(c: Vector3, qtd: int, raio: float, dur: float) -> void:
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("bolha", "#ffffff", "#cdeeff", "#7fc4f0", "#2f7fd0")
	cena.add_child(pt)
	pt.global_position = c
	pt.one_shot = true
	pt.explosiveness = 0.7
	pt.amount = qtd
	pt.lifetime = dur
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 60.0
	pt.initial_velocity_min = 0.6 * anim.escala
	pt.initial_velocity_max = 1.8 * anim.escala
	pt.gravity = Vector3(0, 1.2, 0)          # sobem, como bolhas
	pt.damping_min = 1.5
	pt.damping_max = 3.0
	pt.scale_amount_min = 0.4
	pt.scale_amount_max = 1.0
	pt.emission_sphere_radius = raio * anim.escala
	pt.emitting = true
	get_tree().create_timer(dur + 0.4).timeout.connect(pt.queue_free)

# casca 3D de agua em volta da esfera em pixel art: transparente, borda brilhante (fresnel), reflexos
# de agua correndo pela superficie, o fundo distorcido atras (refracao) e a casca balancando como gelatina
const SH_BOLHA_AGUA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform float opac = 1.0;
uniform float mistura = 0.35;   // quanto de azul por cima do fundo refratado
uniform vec3 cor_borda = vec3(0.65, 0.9, 1.0);
uniform vec3 cor_agua = vec3(0.12, 0.42, 0.78);
float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void vertex(){
	// balanca como gelatina
	float w = sin(TIME * 9.0 + VERTEX.y * 6.0) * 0.06 + sin(TIME * 7.0 + VERTEX.x * 5.0) * 0.05;
	VERTEX += NORMAL * w;
}
void fragment(){
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec2 uvs = UV * vec2(4.0, 2.0) + vec2(TIME * 0.6, TIME * 0.25);
	float caus = ruido(uvs * 3.0) * 0.6 + ruido(uvs * 7.0 + 3.1) * 0.4;
	float linhas = smoothstep(0.55, 0.62, caus) - smoothstep(0.62, 0.72, caus);   // reflexos finos correndo
	vec2 desvio = NORMAL.xy * 0.025 * (0.4 + fres);
	vec3 atras = texture(tela, SCREEN_UV - desvio).rgb;
	vec3 c = mix(atras, cor_agua, mistura + fres * 0.3);
	c += cor_borda * (fres * 0.9 + linhas * 0.6);
	float brilho = pow(max(dot(NORMAL, normalize(vec3(-0.4, 0.6, 0.7))), 0.0), 24.0);
	c += vec3(1.0) * brilho * 0.9;
	ALBEDO = c;
	ALPHA = clamp(0.55 + fres * 0.45, 0.0, 1.0) * opac;
}
"""
var sh_bolha_agua: Shader

func _casca_agua(pai: Node3D, raio: float) -> MeshInstance3D:
	if sh_bolha_agua == null:
		sh_bolha_agua = Shader.new()
		sh_bolha_agua.code = SH_BOLHA_AGUA
	var m := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = raio
	esf.height = raio * 2.0
	esf.radial_segments = 32
	esf.rings = 16
	m.mesh = esf
	var mt := ShaderMaterial.new()
	mt.shader = sh_bolha_agua
	mt.set_shader_parameter("opac", 1.0)   # precisa existir no material para o tween do estouro
	mt.render_priority = 12
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(m)
	m.position = Vector3(0, 0, 0.05)
	return m

func _ataque_maga(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	# a esfera ainda aparece no quadro 10 do sprite: a nossa sai quando a dela some
	await get_tree().create_timer(0.1).timeout
	var mao: Vector3 = anim._ponto_quadro(spr, Vector2(136, 45))
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.15, 0.3))   # centralizado no heroi
	_luz(mao + Vector3(0, 0, 0.5), Color(0.55, 0.85, 1.0), 6.0, 3.5, 0.2)
	_bolhas(mao, 8, 0.15, 0.6)
	var esfera := _criar_bola_fogo(mao, 0.6)
	var mt: ShaderMaterial = esfera.get_node("Chama").material_override
	_paleta_agua(mt)
	mt.set_shader_parameter("raio", 0.26)
	mt.set_shader_parameter("comp_cauda", 0.3)      # esfera redonda, rastro curto
	mt.set_shader_parameter("vel", 1.2)
	(esfera.get_node("Luz") as OmniLight3D).light_color = Color(0.4, 0.75, 1.0)
	(esfera.get_node("Fumaca") as CPUParticles3D).emitting = false
	var rastro := esfera.get_node("Brasas") as CPUParticles3D
	rastro.mesh.material.albedo_texture = _tex_gota("bolha", "#ffffff", "#cdeeff", "#7fc4f0", "#2f7fd0")
	rastro.amount = 36
	rastro.gravity = Vector3(0, 1.0, 0)
	rastro.emitting = true
	# 3D: a casca de agua em volta da esfera de pixel art (nasce pequena e cresce na saida da mao)
	var casca := _casca_agua(esfera, 0.42 * anim.escala)
	casca.scale = Vector3.ONE * 0.3
	casca.create_tween().tween_property(casca, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# voo em arco (sobe e desce): curva entre a mao, um ponto alto no meio e o heroi
	var meio := mao.lerp(alvo, 0.5) + Vector3(0, 1.1 * anim.escala, 0)
	var tw := esfera.create_tween()
	tw.tween_method(_voo_arco.bind(esfera, mt, mao, meio, alvo), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(_estourar_casca.bind(casca))
	tw.tween_callback(_bola_fogo_chegou.bind(esfera))
	tw.tween_callback(_impacto_maga.bind(alvo, d.get("heroi", "")))

func _voo_arco(t: float, no: Node3D, mt: ShaderMaterial, a: Vector3, b: Vector3, c: Vector3) -> void:
	var p := a.lerp(b, t).lerp(b.lerp(c, t), t)
	var antes := no.global_position
	no.global_position = p
	var dir := Vector2(antes.x - p.x, antes.y - p.y)
	if dir.length() > 0.0001:
		mt.set_shader_parameter("cauda", dir.normalized())

# a casca 3D estoura: incha rapido e some
func _estourar_casca(casca: MeshInstance3D) -> void:
	if not is_instance_valid(casca):
		return
	var mt := casca.material_override as ShaderMaterial
	var tw := casca.create_tween().set_parallel()
	tw.tween_property(casca, "scale", Vector3.ONE * 2.2, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 0.16)
	tw.chain().tween_callback(casca.queue_free)

func _impacto_maga(alvo: Vector3, heroi: String) -> void:
	_esguicho_agua(alvo + Vector3(0, 0, 0.35), 2.6, 0.6, 1.0)
	_bolhas(alvo, 26, 0.35, 1.3)
	_impacto_agua(alvo, heroi, 1.0)

# Cantora das Mares (Bardo, Agua, sustenta os tritoes): o canto na concha vira ondas sonoras de agua
# que viajam ate o heroi. Mistura: aneis 3D de agua (casca transparente com refracao, como a esfera da
# Maga) passando por dentro de aneis de pixel art, com notas musicais em pixel art flutuando junto.
# No heroi: bolhas, esguicho leve e o impacto de agua mais fraco (golpe mais magico que fisico).
var _tex_notas := {}
func _tex_nota(qual: int) -> Texture2D:
	if _tex_notas.has(qual):
		return _tex_notas[qual]
	var desenhos := [
		["...DD..", "...WWD.", "...WDWD", "...WD.W", "...W...", ".DDW...", "DWWW...", "DWWD...", ".DD...."],   # colcheia
		["..DDDDD", "..WWWWW", "..W...W", "..W...W", "..W...W", "DWW.DWW", "WWW.WWW", "DD..DD."],            # duas ligadas
	]
	var linhas: Array = desenhos[qual]
	var larg := 0
	for l in linhas:
		larg = maxi(larg, String(l).length())
	var cores := {"W": Color("#e8fbff"), "D": Color("#2f7fd0")}
	var img := Image.create(larg, linhas.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in linhas.size():
		var l: String = linhas[y]
		for x in l.length():
			if cores.has(l[x]):
				img.set_pixel(x, y, cores[l[x]])
	_tex_notas[qual] = ImageTexture.create_from_image(img)
	return _tex_notas[qual]

func _notas_musicais(de: Vector3, para: Vector3, qtd: int, dur: float) -> void:
	for i in qtd:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		var tex := _tex_nota(i % 2)
		q.size = Vector2(tex.get_width(), tex.get_height()) * 0.025 * anim.escala * 2.0
		m.mesh = q
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mt.albedo_texture = tex
		mt.render_priority = 13
		m.material_override = mt
		cena.add_child(m)
		var t0 := randf() * 0.3
		var ini := de + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.3), 0.4)
		var fim := ini.lerp(para, randf_range(0.6, 1.0)) + Vector3(0, randf_range(0.2, 0.9) * anim.escala, 0)
		m.global_position = ini
		m.scale = Vector3.ONE * 0.01
		var tw := m.create_tween()
		tw.tween_interval(t0)
		tw.tween_property(m, "scale", Vector3.ONE, 0.08)
		tw.parallel().tween_method(_nota_onda.bind(m, ini, fim, randf() * TAU), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)
		tw.tween_property(mt, "albedo_color:a", 0.0, 0.25)
		tw.tween_callback(m.queue_free)

func _nota_onda(t: float, m: Node3D, a: Vector3, b: Vector3, fase: float) -> void:
	m.global_position = a.lerp(b, t) + Vector3(0, sin(t * 9.0 + fase) * 0.15 * anim.escala, 0)

func _anel_som(de: Vector3, para: Vector3, atraso: float, dur: float) -> void:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	var esc: float = anim.escala
	var dir := (para - de).normalized()
	# 3D: anel de agua transparente (toro) de frente para o caminho, crescendo enquanto viaja
	if sh_bolha_agua == null:
		sh_bolha_agua = Shader.new()
		sh_bolha_agua.code = SH_BOLHA_AGUA
	var anel := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = 0.5 * esc
	toro.outer_radius = 0.66 * esc
	toro.rings = 32
	toro.ring_segments = 10
	anel.mesh = toro
	var mt := ShaderMaterial.new()
	mt.shader = sh_bolha_agua
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 12
	anel.material_override = mt
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(anel)
	anel.global_position = de
	# o toro deita no plano XZ: gira para o furo apontar na direcao do caminho
	anel.look_at(de + dir, Vector3.UP)
	anel.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	anel.scale = Vector3.ONE * 0.3
	var tw := anel.create_tween().set_parallel()
	tw.tween_property(anel, "global_position", para, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(anel, "scale", Vector3.ONE * 1.2, dur)
	tw.chain().tween_property(mt, "shader_parameter/opac", 0.0, 0.12)
	tw.chain().tween_callback(anel.queue_free)
	# pixel art: gotas e bolhas espirrando do anel enquanto ele viaja
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("bolha", "#ffffff", "#cdeeff", "#7fc4f0", "#2f7fd0")
	anel.add_child(pt)
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	pt.emission_ring_axis = Vector3(0, 1, 0)
	pt.emission_ring_radius = 0.5 * esc
	pt.emission_ring_inner_radius = 0.45 * esc
	pt.emission_ring_height = 0.0
	pt.amount = 24
	pt.lifetime = 0.45
	pt.explosiveness = 0.0
	pt.direction = Vector3(0, 0, 0)
	pt.spread = 180.0
	pt.initial_velocity_min = 0.4
	pt.initial_velocity_max = 1.2
	pt.gravity = Vector3(0, 0.8, 0)
	pt.scale_amount_min = 0.4
	pt.scale_amount_max = 0.8
	pt.emitting = true

func _ataque_cantora(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var concha: Vector3 = anim._ponto_quadro(spr, Vector2(85, 24))
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.1, 0.3))   # centralizado no heroi
	_luz(concha + Vector3(0, 0, 0.5), Color(0.55, 0.85, 1.0), 5.0, 3.0, 0.3)
	_bolhas(concha, 10, 0.12, 0.8)
	var dur := 0.3   # rapido: o numero de dano sai no mesmo quadro do ataque
	for i in 3:
		_anel_som(concha + Vector3(0, 0, 0.3), alvo, i * 0.07, dur)
	_notas_musicais(concha, alvo, 7, 0.8)
	get_tree().create_timer(dur).timeout.connect(_impacto_cantora.bind(alvo, d.get("heroi", "")))

func _impacto_cantora(alvo: Vector3, heroi: String) -> void:
	_bolhas(alvo, 30, 0.4, 1.4)
	_esguicho_agua(alvo + Vector3(0, 0, 0.35), 2.0, 0.5, 1.0)
	_impacto_agua(alvo, heroi, 0.7, false)

# Bruxo Abissal (Bruxo, Agua, maldicoes): no lugar do contorno branco do sprite (apagado), um espirito
# abissal em pixel art (feito do zero) sai da mao e voa ondulando ate o heroi, com rastro de nevoa escura;
# no heroi ele mergulha, um selo de maldicao em pixel art pisca sobre a cabeca e sobe nevoa 3D roxa.
const SH_ESPIRITO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 56.0;
uniform float opac = 1.0;
uniform float semente = 0.0;
float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7)) + semente) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void fragment(){
	float t = floor(TIME * 12.0) / 12.0;                       // 12 fps, como o sprite
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	p.y = -p.y;
	// cabeca a frente (direita), cauda fina ondulando para tras (esquerda)
	float cab = length((p - vec2(0.38, 0.12)) * vec2(1.0, 0.9)) - 0.34;
	float x = clamp((0.38 - p.x) / 1.3, 0.0, 1.0);              // 0 na cabeca, 1 na ponta da cauda
	float cy = 0.12 - x * 0.25 + sin(x * 7.0 - t * 10.0) * 0.12 * x;
	float larg = mix(0.3, 0.02, pow(x, 0.8));
	float cauda = (p.x < 0.38) ? abs(p.y - cy) - larg : 9.0;
	cauda = max(cauda, p.x - 0.38);
	float d = min(cab, cauda);
	d += (ruido(p * 7.0 + vec2(t * 5.0, 0.0)) - 0.5) * 0.12;      // borda esfumada que ferve
	float dentro = step(d, 0.0);
	// cor: borda azul abissal, corpo roxo escuro, miolo mais claro perto da cabeca
	// a chama da mao dele (sprite): contorno quase preto, cinza-chumbo, miolo cinza-lilas
	// (tudo um pouco mais escuro que a paleta: o brilho da cena clareia)
	vec3 c = vec3(0.035, 0.045, 0.045);                                      // #171c1b
	c = mix(c, vec3(0.1, 0.1, 0.115), step(d, -0.04));                       // #2a2a2f / #34333a
	c = mix(c, vec3(0.19, 0.19, 0.21), step(d, -0.11) * step(x, 0.45));      // #4f5056 / #5f5d63
	c = mix(c, vec3(0.3, 0.32, 0.36), step(d, -0.19) * step(x, 0.18));       // #777f8c / #888592
	// olhos ciano brilhando e boca aberta
	float olho1 = step(length(p - vec2(0.45, 0.22)), 0.06);
	float olho2 = step(length(p - vec2(0.62, 0.2)), 0.055);
	float boca = step(length((p - vec2(0.55, 0.0)) * vec2(1.6, 1.0)), 0.07);
	c = mix(c, vec3(0.85, 0.78, 0.62), max(olho1, olho2));   // olhos cor de osso, como o cranio
	c = mix(c, vec3(0.02, 0.02, 0.06), boca);
	ALBEDO = c;
	ALPHA = dentro * opac;
}
"""
var sh_espirito: Shader

func _tex_selo() -> Texture2D:
	if _gotas_cor.has("_selo"):
		return _gotas_cor["_selo"]
	var linhas := [
		"....DDDDD....",
		"..DD.....DD..",
		".D...PPP...D.",
		".D..P...P..D.",
		"D..P.CCC.P..D",
		"D..P.C.C.P..D",
		"D...P.C.P...D",
		"D....PPP....D",
		".D....P....D.",
		".D...PPP...D.",
		"..DD..P..DD..",
		"....DDDDD....",
	]
	var cores := {"D": Color("#171c1b"), "P": Color("#5f5d63"), "C": Color("#888592")}
	var img := Image.create(13, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in linhas.size():
		var l: String = linhas[y]
		for x in l.length():
			if cores.has(l[x]):
				img.set_pixel(x, y, cores[l[x]])
	_gotas_cor["_selo"] = ImageTexture.create_from_image(img)
	return _gotas_cor["_selo"]

func _ataque_bruxo(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var mao: Vector3 = anim._ponto_quadro(spr, Vector2(104, 42))
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, 0.1, 0.35))   # centralizado no heroi
	if sh_espirito == null:
		sh_espirito = Shader.new()
		sh_espirito.code = SH_ESPIRITO
	var esp := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.8, 1.8) * esc       # 72 px do sprite (0,025 m cada)
	esp.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_espirito
	mt.set_shader_parameter("pixels", 72.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.set_shader_parameter("semente", randf() * 30.0)
	mt.render_priority = 12
	esp.material_override = mt
	esp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(esp)
	esp.global_position = mao + Vector3(0.3 * esc, 0, 0.3)
	esp.scale = Vector3.ONE * 0.2
	# rastro de nevoa abissal em pixel art
	var nevoa := _particulas_fogo("Brasas")
	nevoa.mesh.material.albedo_texture = _tex_gota("chama_bruxo", "#777f8c", "#4f5056", "#34333a", "#171c1b")
	esp.add_child(nevoa)
	nevoa.position = Vector3(-0.3 * esc, 0, -0.05)
	nevoa.local_coords = false
	nevoa.amount = 30
	nevoa.lifetime = 0.5
	nevoa.explosiveness = 0.0
	nevoa.direction = Vector3(-1, 0.3, 0)
	nevoa.spread = 30.0
	nevoa.initial_velocity_min = 0.5
	nevoa.initial_velocity_max = 1.5
	nevoa.gravity = Vector3(0, 0.6, 0)
	nevoa.emitting = true
	_luz(mao + Vector3(0, 0, 0.5), Color(0.55, 0.5, 0.45), 1.5, 3.0, 0.3)
	var tw := esp.create_tween()
	tw.tween_property(esp, "scale", Vector3.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_voo_espirito.bind(esp, esp.global_position, alvo), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(_parar_particulas.bind(nevoa))
	tw.tween_callback(_impacto_bruxo.bind(alvo, d.get("heroi", "")))
	tw.tween_property(esp, "scale", Vector3(0.3, 1.6, 1.0), 0.1)
	tw.parallel().tween_property(mt, "shader_parameter/opac", 0.0, 0.1)
	tw.tween_interval(0.6)
	tw.tween_callback(esp.queue_free)

func _voo_espirito(t: float, no: Node3D, a: Vector3, b: Vector3) -> void:
	no.global_position = a.lerp(b, t) + Vector3(0, sin(t * PI * 2.0) * 0.35 * anim.escala, 0)

func _impacto_bruxo(alvo: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	_fx3("abissal_impacto", alvo + Vector3(0, -0.6, 0), {"scale": 0.8})
	_luz(alvo + Vector3(0, 0, 0.6), Color(0.55, 0.5, 0.45), 2.0, 4.0, 0.3)
	# selo de maldicao em pixel art sobre a cabeca: aparece, pisca e se desfaz
	var selo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(13, 12) * 0.025 * esc * 2.2
	selo.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.albedo_texture = _tex_selo()
	mt.no_depth_test = true
	mt.render_priority = 14
	selo.material_override = mt
	cena.add_child(selo)
	selo.global_position = alvo + Vector3(0, 0.95 * esc, 0.1)
	selo.scale = Vector3.ONE * 0.3
	var tw := selo.create_tween()
	tw.tween_property(selo, "scale", Vector3.ONE * 1.15, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(selo, "scale", Vector3.ONE, 0.08)
	for i in 3:
		tw.tween_property(mt, "albedo_color:a", 0.35, 0.08)
		tw.tween_property(mt, "albedo_color:a", 1.0, 0.08)
	tw.tween_property(selo, "position:y", selo.position.y + 0.3 * esc, 0.4)
	tw.parallel().tween_property(mt, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(selo.queue_free)
	# nevoa abissal subindo do heroi
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("chama_bruxo", "#777f8c", "#4f5056", "#34333a", "#171c1b")
	cena.add_child(pt)
	pt.global_position = alvo + Vector3(0, -0.4 * esc, 0)
	pt.one_shot = true
	pt.explosiveness = 0.6
	pt.amount = 26
	pt.lifetime = 1.0
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 40.0
	pt.initial_velocity_min = 1.0
	pt.initial_velocity_max = 2.5
	pt.gravity = Vector3(0, 0.5, 0)
	pt.emission_sphere_radius = 0.4 * esc
	pt.emitting = true
	get_tree().create_timer(1.4).timeout.connect(pt.queue_free)
	anim.tremer(3, 6)
	_recuo_heroi(heroi, 0.2)

# Gigante das Mares (Tanque, Agua, estocada pesada de tridente): onde o tridente crava (quadro 7) a agua
# estoura e levanta uma onda de mare em 3D (lamina de agua com a crista enrolando, feita do zero, com o
# mesmo shader da esfera da Maga) e espuma em pixel art na crista; ela corre pelo chao crescendo ate o
# heroi e quebra numa coluna de agua com o impacto mais pesado.
func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

var _malha_onda: ArrayMesh
func _malha_onda_3d() -> ArrayMesh:
	if _malha_onda:
		return _malha_onda
	# perfil de cima da onda (x para a frente, y para cima), origem no pe da face da frente
	var ctrl: Array[Vector2] = [Vector2(-2.3, 0.0), Vector2(-2.0, 0.0), Vector2(-1.3, 0.18), Vector2(-0.7, 0.6),
		Vector2(-0.3, 1.1), Vector2(0.05, 1.45), Vector2(0.48, 1.52), Vector2(0.82, 1.28),
		Vector2(0.8, 0.95), Vector2(0.55, 0.88), Vector2(0.48, 1.02)]
	var fora: Array[Vector2] = []
	for i in range(1, ctrl.size() - 2):
		for k in 10:
			fora.append(_catmull(ctrl[i - 1], ctrl[i], ctrl[i + 1], ctrl[i + 2], k / 10.0))
	fora.append(ctrl[ctrl.size() - 2])
	var np := fora.size()
	# linha de dentro: espessura grande no corpo (cheio ate o chao), fina no labio enrolado
	var dentro: Array[Vector2] = []
	var nor: Array[Vector2] = []
	for i in np:
		var sx := float(i) / float(np - 1)
		var tg: Vector2 = (fora[min(i + 1, np - 1)] - fora[max(i - 1, 0)]).normalized()
		var n := Vector2(-tg.y, tg.x)
		nor.append(n)
		var esp := lerpf(1.6, 0.12, smoothstep(0.35, 0.82, sx))
		var pd: Vector2 = fora[i] - n * esp
		if sx < 0.7:
			pd.y = maxf(pd.y, 0.0)
		dentro.append(pd)
	var zf := 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# faces de frente e de tras (o que a camera ve): a silhueta cheia da onda
	for lado in [1.0, -1.0]:
		var z: float = zf * float(lado)
		for i in np - 1:
			var quad := [[fora[i], 0.0, i], [fora[i + 1], 0.0, i + 1], [dentro[i + 1], 1.0, i + 1], [dentro[i], 1.0, i]]
			var tri := [0, 1, 2, 0, 2, 3] if lado > 0.0 else [0, 2, 1, 0, 3, 2]
			for t in tri:
				var v: Array = quad[t]
				st.set_normal(Vector3(0, 0, float(lado)))
				st.set_uv(Vector2(float(v[2]) / float(np - 1), float(v[1])))
				var pp: Vector2 = v[0]
				st.add_vertex(Vector3(pp.x, pp.y, z))
	# superficie de cima e de baixo, ligando as duas faces
	for camada in [[fora, 1.0, 0.14], [dentro, -1.0, 1.0]]:   # em cima: logo abaixo da espuma (so a crista fica branca)
		var linha: Array[Vector2] = camada[0]
		var sentido: float = camada[1]
		for i in np - 1:
			var vs := [[i, -zf], [i + 1, -zf], [i + 1, zf], [i, -zf], [i + 1, zf], [i, zf]]
			if sentido < 0.0:
				vs = [[i, -zf], [i + 1, zf], [i + 1, -zf], [i, -zf], [i, zf], [i + 1, zf]]
			for v in vs:
				var ii: int = v[0]
				var n2: Vector2 = nor[ii] * sentido
				st.set_normal(Vector3(n2.x, n2.y, 0))
				st.set_uv(Vector2(float(ii) / float(np - 1), float(camada[2])))
				st.add_vertex(Vector3(linha[ii].x, linha[ii].y, float(v[1])))
	_malha_onda = st.commit()
	return _malha_onda

const SH_ONDA_AGUA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform float opac = 1.0;
uniform float desfaz = 0.0;   // 0 = onda inteira, 1 = toda desfeita em respingos (da crista para a cauda)
float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void vertex(){
	// ondulacao correndo da base para a crista
	VERTEX.y += sin(UV.x * 16.0 - TIME * 14.0) * 0.04 * UV.x * (1.0 - UV.y * 0.5);
}
void fragment(){
	float t = floor(TIME * 12.0) / 12.0;                  // 12 fps, como os sprites
	float s = UV.x;                                       // 0 na cauda, 1 na ponta do labio
	vec2 g = floor(vec2(s * 90.0, UV.y * 26.0));          // grade de pixels grandes
	vec2 q = (g + 0.5) / vec2(90.0, 26.0);
	float prof = q.y;                                      // 0 na superficie, 1 no fundo
	// corpo: transparente e claro perto da superficie, azul fundo dentro
	vec3 c = mix(vec3(0.1, 0.42, 0.7), vec3(0.015, 0.07, 0.2), smoothstep(0.0, 0.75, prof));
	c = mix(c, vec3(0.08, 0.36, 0.55), smoothstep(0.6, 0.95, q.x) * (1.0 - prof));   // verde-agua no labio
	// faixas de corrente subindo pela onda (em pixels)
	float caus = ruido(vec2(q.x * 7.0 - t * 2.2, q.y * 5.0)) * 0.6 + ruido(vec2(q.x * 15.0 - t * 3.0, q.y * 11.0)) * 0.4;
	float faixa = step(0.6, caus) - step(0.67, caus);
	c = mix(c, vec3(0.3, 0.65, 0.9), faixa * 0.8 * (1.0 - prof * 0.6));
	// espuma: faixa branca na superficie, mais grossa na crista, quebrada em pixels
	float larg = mix(0.04, 0.3, smoothstep(0.45, 0.9, q.x));
	float n = h2(g + vec2(0.0, floor(TIME * 12.0) * 13.0));
	float espuma = step(prof, larg * (0.6 + 0.6 * n));
	float bolhas = step(0.93, n) * step(prof, larg * 2.2);   // bolinhas soltas abaixo da espuma
	vec3 branco = mix(vec3(0.62, 0.84, 0.95), vec3(0.9, 0.97, 1.0), step(prof, larg * 0.5));
	c = mix(c, branco, max(espuma, bolhas));
	// um pouco do fundo atras aparece pela agua
	vec3 atras = texture(tela, SCREEN_UV + vec2(sin(q.y * 30.0 + t * 6.0) * 0.004, 0.0)).rgb;
	c = mix(c, atras * vec3(0.5, 0.8, 1.0), 0.18 * (1.0 - max(espuma, bolhas)));
	// desfazendo: some em blocos de pixel, comecando pela crista (onde bateu) e correndo para a cauda
	vec2 gd = floor(vec2(s * 45.0, UV.y * 13.0));
	if (h2(gd * 1.7 + 5.0) < desfaz * 1.8 - (1.0 - q.x) * 0.8) discard;
	ALBEDO = c;
	ALPHA = opac * mix(0.85, 1.0, max(espuma, bolhas));
}
"""
var sh_onda_agua: Shader

func _ataque_gigante(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var ponta: Vector3 = anim._ponto_quadro(spr, Vector2(229, 87))
	var chao_y: float = (spr.get_parent() as Node3D).global_position.y
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.1, 0.35))   # centralizado no heroi
	var sh = anim.hud._sprite_heroi(d.get("heroi", ""))
	var pe_heroi: Vector3 = ((sh as Node3D).get_parent() as Node3D).global_position if sh else Vector3(alvo.x, chao_y, alvo.z)
	# a estocada: estouro de agua na ponta do tridente
	_esguicho_agua(ponta + Vector3(0, 0, 0.3), 2.2, 0.45, 1.0)
	_respingo_agua(ponta + Vector3(0, 0, 0.3), 0.2, 0.3, 14, 5.5, 50.0)
	_luz(ponta + Vector3(0, 0, 0.6), Color(0.5, 0.8, 1.0), 3.0, 3.0, 0.2)
	anim.tremer(4, 6)
	# a onda 3D
	if sh_onda_agua == null:
		sh_onda_agua = Shader.new()
		sh_onda_agua.code = SH_ONDA_AGUA
	var raiz := Node3D.new()
	cena.add_child(raiz)
	var onda := MeshInstance3D.new()
	onda.mesh = _malha_onda_3d()
	var mt := ShaderMaterial.new()
	mt.shader = sh_onda_agua
	mt.set_shader_parameter("opac", 1.0)
	mt.set_shader_parameter("desfaz", 0.0)
	mt.render_priority = 5            # abaixo da espuma em pixel art, para nao esconde-la
	onda.material_override = mt
	onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(onda)
	onda.scale = Vector3.ONE * 0.9 * esc
	# espuma em pixel art saindo da crista
	var espuma := _particulas_fogo("Brasas")
	espuma.mesh.material.albedo_texture = _tex_gota("espuma", "#ffffff", "#e8fbff", "#9fd6f5", "#4f9fdc")
	espuma.mesh.material.render_priority = 13
	raiz.add_child(espuma)
	espuma.position = Vector3(0.5, 1.5, 0.0) * 0.9 * esc
	espuma.local_coords = false
	espuma.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	espuma.emission_box_extents = Vector3(0.15, 0.05, 0.5) * esc
	espuma.amount = 120
	espuma.lifetime = 0.55
	espuma.explosiveness = 0.0
	espuma.direction = Vector3(0.4, 1, 0)
	espuma.spread = 50.0
	espuma.initial_velocity_min = 1.5
	espuma.initial_velocity_max = 4.0
	espuma.gravity = Vector3(0, -9.0, 0)
	espuma.emitting = true
	var ini := Vector3(ponta.x + 0.7 * esc, chao_y, pe_heroi.z + 0.1)
	var fim := Vector3(pe_heroi.x - 0.35 * esc, chao_y, pe_heroi.z + 0.1)
	raiz.global_position = ini
	raiz.scale = Vector3(0.7, 0.15, 0.7)
	var dur := 0.4
	var tw := raiz.create_tween()
	tw.tween_property(raiz, "scale", Vector3.ONE, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(raiz, "global_position", fim, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_impacto_gigante.bind(alvo, pe_heroi, d.get("heroi", "")))
	# bateu no heroi: a onda segue um pouco, abaixa e vai se desfazendo em respingos da crista para a cauda
	tw.tween_property(raiz, "global_position", fim + Vector3(0.35 * esc, 0, 0), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(raiz, "scale", Vector3(1.05, 0.75, 1.0), 0.5)
	tw.parallel().tween_property(mt, "shader_parameter/desfaz", 1.0, 0.5)
	tw.tween_callback(_parar_particulas.bind(espuma))
	tw.tween_interval(0.6)
	tw.tween_callback(raiz.queue_free)
	# os respingos saindo de onde a onda se desfaz, da crista para a cauda
	for i in 7:
		var f := float(i) / 6.0
		var px := Vector3((0.6 - f * 2.4) * 0.9 * esc, (1.3 - f * 0.9) * 0.9 * esc, 0.3)
		get_tree().create_timer(dur + 0.03 + f * 0.4).timeout.connect(_respingo_onda.bind(raiz, px, 1.0 - f * 0.5))
	# borrifos deixados pelo caminho
	for i in 5:
		var f := float(i + 1) / 6.0
		get_tree().create_timer(dur * f).timeout.connect(_respingo_agua.bind(ini.lerp(fim, f * f) + Vector3(-0.9 * esc, 0.2 * esc, 0.3), 0.12, 0.3, 7, 4.0, 45.0))

func _respingo_onda(raiz: Node3D, local: Vector3, forca: float) -> void:
	if not is_instance_valid(raiz):
		return
	var p := raiz.global_position + local
	_respingo_agua(p, 0.25 * forca, 0.4, int(16 * forca), 5.5 * forca, 70.0)
	_esguicho_agua(p + Vector3(0, 0, 0.1), 1.6 * forca, 0.45, 1.0)

func _impacto_gigante(alvo: Vector3, pe: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	# o foco e a onda quebrando em cima do heroi: a agua estoura para cima e para a frente a partir da
	# crista (sem esfera de agua, sem clarao redondo)
	_esguicho_agua(pe + Vector3(-0.1 * esc, 1.0 * esc, 0.45), 3.2, 0.6, 1.0)
	get_tree().create_timer(0.05).timeout.connect(_esguicho_agua.bind(pe + Vector3(0.2 * esc, 0.5 * esc, 0.5), 2.4, 0.5, 1.0))
	_respingo_agua(pe + Vector3(0, 1.0 * esc, 0.4), 0.3, 0.45, 34, 7.5, 70.0)
	_respingo_agua(pe + Vector3(0, 0.2 * esc, 0.4), 0.2, 0.35, 18, 5.0, 50.0)
	# a agua escorre e bate no chao aos pes dele
	get_tree().create_timer(0.08).timeout.connect(_fx3.bind("agua_respingo_chao", pe + Vector3(0, 0.03, 0.4), {"scale": 2.4}))
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		_escorrer_agua(sh as Node3D, 1.0)
	_hit_stop(0.06)
	anim.tremer(8, 12)
	_recuo_heroi(heroi, 0.4)

# Bandido Lamina (Ladino, sem elemento, emboscada): no fim do arco que o sprite desenha (quadro 4) sai
# uma meia-lua de aco em pixel art (feita do zero) que voa rasante ate o heroi deixando lascas de metal;
# no heroi, um X de dois cortes em pixel art (um depois do outro), lascas de aco e faiscas 3D.
const SH_MEIALUA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 48.0;
uniform float opac = 1.0;
void fragment(){
	float t = floor(TIME * 12.0) / 12.0;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	p.y = -p.y;
	// meia-lua: disco menos outro disco deslocado para tras; a barriga aponta para a frente (+x)
	float fora = length(p * vec2(1.25, 0.95)) - 0.82;
	float dentro = length((p - vec2(-0.45, 0.0)) * vec2(1.0, 0.95)) - 0.85;   // corta por tras: sobra a lamina fina com a barriga para o heroi
	float d = max(fora, -dentro);
	if (d > 0.0) discard;
	// do contorno escuro para o fio branco na frente
	float fio = clamp((p.x + 0.1) / 0.9, 0.0, 1.0);
	// (mais escuro que o alvo: o brilho da cena clareia)
	vec3 c = vec3(0.08, 0.09, 0.11);                                         // contorno
	c = mix(c, vec3(0.26, 0.29, 0.33), step(d, -0.035));                     // aco escuro
	c = mix(c, vec3(0.46, 0.5, 0.55), step(d, -0.07) * step(0.25, fio));     // aco claro
	c = mix(c, vec3(0.78, 0.83, 0.86), step(-0.05, fora) * step(d, -0.02) * step(0.45, fio));   // fio da lamina
	// brilho correndo pelo fio
	float corre = step(abs(p.y - (fract(t * 2.5) * 1.6 - 0.8)), 0.12);
	c = mix(c, vec3(0.95), corre * step(-0.06, fora) * step(d, -0.02));
	ALBEDO = c;
	ALPHA = opac;
}
"""
var sh_meialua: Shader

func _ataque_lamina(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var saida: Vector3 = anim._ponto_quadro(spr, Vector2(165, 50))
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, 0.05, 0.4))   # centralizado no heroi
	if sh_meialua == null:
		sh_meialua = Shader.new()
		sh_meialua.code = SH_MEIALUA
	var lua := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6) * esc            # 64 px do sprite (0,025 m cada)
	lua.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_meialua
	mt.set_shader_parameter("pixels", 64.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 12
	lua.material_override = mt
	lua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(lua)
	lua.global_position = saida + Vector3(0.1 * esc, 0, 0.3)
	lua.scale = Vector3(0.3, 0.6, 1.0)
	# lascas de metal ficando para tras
	var rastro := _particulas_fogo("Brasas")
	rastro.mesh.material.albedo_texture = _tex_gota("aco", "#ffffff", "#e8f2f6", "#9da8b0", "#707883")
	lua.add_child(rastro)
	rastro.position = Vector3(-0.25 * esc, 0, -0.05)
	rastro.local_coords = false
	rastro.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rastro.emission_box_extents = Vector3(0.05, 0.4, 0.02) * esc
	rastro.amount = 36
	rastro.lifetime = 0.22
	rastro.explosiveness = 0.0
	rastro.direction = Vector3(-1, 0, 0)
	rastro.spread = 8.0
	rastro.initial_velocity_min = 2.0
	rastro.initial_velocity_max = 4.0
	rastro.gravity = Vector3.ZERO
	rastro.emitting = false
	rastro.set_deferred("emitting", true)   # so depois de estar no lugar (senao solta um bolo no meio da cena)
	_luz(saida + Vector3(0, 0, 0.6), Color(0.9, 0.97, 1.0), 2.5, 3.0, 0.15)
	var tw := lua.create_tween()
	tw.tween_property(lua, "scale", Vector3.ONE, 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lua, "global_position", alvo, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_parar_particulas.bind(rastro))
	tw.tween_callback(_impacto_lamina.bind(alvo, d.get("heroi", "")))
	tw.tween_property(lua, "scale", Vector3(1.6, 0.15, 1.0), 0.06)
	tw.parallel().tween_property(mt, "shader_parameter/opac", 0.0, 0.06)
	tw.tween_interval(0.3)
	tw.tween_callback(lua.queue_free)

const SH_CORTE_X := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 64.0;
uniform float abre1 = 0.0;   // quanto do primeiro corte ja passou (0 a 1)
uniform float abre2 = 0.0;
uniform float opac = 1.0;
float corte(vec2 p, vec2 dir, float abre){
	// lamina fina, mais grossa no meio, que se desenha de uma ponta para a outra
	float u = dot(p, dir);
	float v = dot(p, vec2(-dir.y, dir.x));
	float meio = 1.0 - abs(u) / 0.95;
	float larg = 0.14 * pow(max(meio, 0.0), 0.7);
	float dentro = step(abs(v), larg) * step(0.001, larg) * step(u, -0.95 + abre * 1.9);
	float fio = step(abs(v), larg * 0.4);
	return dentro * (1.0 + fio);
}
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	p.y = -p.y;
	float a = corte(p, normalize(vec2(1.0, -1.0)), abre1);
	float b = corte(p, normalize(vec2(1.0, 1.0)), abre2);
	float k = max(a, b);
	if (k < 0.5) discard;
	vec3 c = k > 1.5 ? vec3(0.95, 0.97, 1.0) : vec3(0.5, 0.56, 0.62);
	ALBEDO = c;
	ALPHA = opac;
}
"""
var sh_corte_x: Shader

func _x_pixel(c: Vector3, tam: float) -> void:
	if sh_corte_x == null:
		sh_corte_x = Shader.new()
		sh_corte_x.code = SH_CORTE_X
	var x := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	x.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_corte_x
	for k in ["abre1", "abre2"]:
		mt.set_shader_parameter(k, 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 14
	x.material_override = mt
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(x)
	x.global_position = c
	var tw := x.create_tween()
	tw.tween_property(mt, "shader_parameter/abre1", 1.0, 0.05)
	tw.tween_property(mt, "shader_parameter/abre2", 1.0, 0.05)
	tw.tween_interval(0.12)
	tw.tween_property(x, "scale", Vector3(1.15, 1.15, 1.0), 0.15)
	tw.parallel().tween_property(mt, "shader_parameter/opac", 0.0, 0.15)
	tw.tween_callback(x.queue_free)

func _impacto_lamina(alvo: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	# X de prata: dois cortes cruzados em pixel art (um depois do outro) e o brilho 3D por baixo
	_x_pixel(alvo + Vector3(0, 0, 0.2), 1.5 * esc)
	_faiscas(alvo + Vector3(0, 0, 0.3), Color(0.85, 0.92, 1.0), 14)
	get_tree().create_timer(0.05).timeout.connect(_faiscas.bind(alvo + Vector3(0, 0, 0.3), Color(0.85, 0.92, 1.0), 10))
	_rangido_aco(alvo)
	get_tree().create_timer(0.07).timeout.connect(_rangido_aco.bind(alvo + Vector3(0, -0.1, 0)))
	_luz(alvo + Vector3(0, 0, 0.6), Color(0.9, 0.97, 1.0), 3.0, 2.5, 0.12)
	_hit_stop(0.05)
	anim.tremer(4, 8)
	_recuo_heroi(heroi, 0.25)

# Bandido Arqueiro (Ladino, sem elemento, ataca de longe): a flecha que o sprite desenhava no quadro 6
# foi apagada; no lugar sai uma flecha em pixel art (feita do zero, nas cores da capa e da madeira do arco)
# que voa reta e rapida com rastro de vento; no heroi ela crava, treme e some, com lascas de madeira,
# poeira e faiscas.
func _tex_flecha() -> Texture2D:
	if _gotas_cor.has("_flecha"):
		return _gotas_cor["_flecha"]
	var img := Image.create(34, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pena_e := Color("#6e2c1a")
	var pena_c := Color("#b0532f")
	var haste := Color("#4a3528")
	var haste_c := Color("#7a5a40")
	var aco_e := Color("#2a2c30")
	var aco := Color("#7d868c")
	var aco_c := Color("#d6dde0")
	for x in range(4, 29):
		img.set_pixel(x, 2, haste if x % 5 else haste_c)
	for x in 4:
		img.set_pixel(x, 0, pena_e)
		img.set_pixel(x, 4, pena_e)
	for x in range(1, 6):
		img.set_pixel(x, 1, pena_c)
		img.set_pixel(x, 3, pena_c)
	for x in range(0, 6):
		img.set_pixel(x, 2, pena_c)
	for x in range(28, 34):
		img.set_pixel(x, 2, aco_c)
	for x in range(28, 32):
		img.set_pixel(x, 1, aco)
		img.set_pixel(x, 3, aco)
	for x in range(28, 30):
		img.set_pixel(x, 0, aco_e)
		img.set_pixel(x, 4, aco_e)
	_gotas_cor["_flecha"] = ImageTexture.create_from_image(img)
	return _gotas_cor["_flecha"]

func _ataque_arqueiro(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var de: Vector3 = anim._ponto_quadro(spr, Vector2(150, 40)) + Vector3(0, 0, 0.3)
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.2 * esc, 0.4))   # centralizado no heroi
	var no := Node3D.new()
	cena.add_child(no)
	no.global_position = de
	var fl := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(34, 5) * 0.025 * esc * 1.3
	q.center_offset = Vector3(-q.size.x * 0.5, 0, 0)   # a ponta da flecha fica na origem
	fl.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mt.albedo_texture = _tex_flecha()
	mt.render_priority = 12
	fl.material_override = mt
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(fl)
	var dir := alvo - de
	no.rotation.z = atan2(dir.y, dir.x)
	# rastro de vento: riscos claros em pixel art ficando para tras
	var vento := _particulas_fogo("Brasas")
	vento.mesh.material.albedo_texture = _tex_gota("vento", "#ffffff", "#e6ecef", "#b8c4cc", "#8796a0")
	no.add_child(vento)
	vento.position = Vector3(-0.5 * esc, 0, -0.02)
	vento.local_coords = false
	vento.amount = 40
	vento.lifetime = 0.18
	vento.explosiveness = 0.0
	vento.direction = Vector3(-1, 0, 0)
	vento.spread = 4.0
	vento.initial_velocity_min = 0.5
	vento.initial_velocity_max = 1.5
	vento.gravity = Vector3.ZERO
	vento.scale_amount_min = 0.4
	vento.scale_amount_max = 0.8
	vento.emitting = false
	vento.set_deferred("emitting", true)   # so depois de estar no lugar (senao solta um bolo no meio da cena)
	# a corda estala
	_luz(de, Color(1.0, 0.95, 0.85), 1.5, 2.0, 0.08)
	var tw := no.create_tween()
	tw.tween_property(no, "global_position", alvo, 0.18)
	tw.tween_callback(_parar_particulas.bind(vento))
	tw.tween_callback(_impacto_arqueiro.bind(no, fl, mt, alvo, d.get("heroi", "")))

func _impacto_arqueiro(no: Node3D, fl: MeshInstance3D, mt: StandardMaterial3D, alvo: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	# a flecha crava: entra um pouco, fica tremendo presa no heroi e some
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		no.reparent(sh as Node3D, true)   # acompanha o heroi quando ele e empurrado
	var tw := fl.create_tween()
	tw.tween_property(fl, "position:x", 0.12 * esc, 0.04)
	for i in 4:
		tw.tween_property(fl, "rotation:z", 0.08 * (1.0 if i % 2 == 0 else -1.0) * (1.0 - i * 0.2), 0.04)
	tw.tween_property(fl, "rotation:z", 0.0, 0.04)
	tw.tween_interval(0.3)
	tw.tween_property(mt, "albedo_color:a", 0.0, 0.2)
	tw.tween_callback(no.queue_free)
	# lascas de madeira e poeira saindo para tras (de onde a flecha veio)
	var lascas := _particulas_fogo("Brasas")
	lascas.mesh.material.albedo_texture = _tex_gota("madeira", "#c9a27a", "#8a5f3e", "#5c3d28", "#2e1f16")
	cena.add_child(lascas)
	lascas.global_position = alvo
	lascas.one_shot = true
	lascas.explosiveness = 1.0
	lascas.amount = 12
	lascas.lifetime = 0.45
	lascas.direction = Vector3(-1, 0.6, 0)
	lascas.spread = 45.0
	lascas.initial_velocity_min = 2.0 * esc
	lascas.initial_velocity_max = 4.5 * esc
	lascas.gravity = Vector3(0, -12.0, 0)
	lascas.emitting = true
	get_tree().create_timer(0.8).timeout.connect(lascas.queue_free)
	var poeira := _particulas_fogo("Brasas")
	poeira.mesh.material.albedo_texture = _tex_gota("poeira_arq", "#cfc2ad", "#a8977d", "#7d6d58", "#55483a")
	cena.add_child(poeira)
	poeira.global_position = alvo
	poeira.one_shot = true
	poeira.explosiveness = 0.9
	poeira.amount = 10
	poeira.lifetime = 0.5
	poeira.direction = Vector3(-1, 0.3, 0)
	poeira.spread = 60.0
	poeira.initial_velocity_min = 0.6
	poeira.initial_velocity_max = 1.4
	poeira.gravity = Vector3(0, 0.4, 0)
	poeira.emitting = true
	get_tree().create_timer(0.9).timeout.connect(poeira.queue_free)
	_faiscas(alvo + Vector3(0, 0, 0.1), Color(1.0, 0.9, 0.7), 8)
	_luz(alvo + Vector3(0, 0, 0.5), Color(1.0, 0.95, 0.85), 2.5, 2.5, 0.1)
	_hit_stop(0.05)
	anim.tremer(3, 6)
	_recuo_heroi(heroi, 0.2)

# Bandido Brutamontes (Guerreiro, sem elemento, pancada pesada de porrete): o porrete bate no chao
# (quadro 5) e vem um terremoto: uma fenda em pixel art corre pelo chao ate o heroi e o chao em volta racha
# em placas 3D que levantam e inclinam em onda, tremem e caem, com poeira em pixel e pedras 3D; a tela treme
# o tempo todo; no heroi o chao estoura embaixo dele com lajes maiores.
func _pedras_3d(c: Vector3, qtd: int, vel: float, abre: float) -> void:
	# pedras de verdade (cubos iluminados pela cena) girando e caindo
	var esc: float = anim.escala
	var pt := CPUParticles3D.new()
	pt.emitting = false
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE * 0.08 * esc
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color("#6b5a4c")
	mt.roughness = 1.0
	bx.material = mt
	pt.mesh = bx
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.amount = qtd
	pt.lifetime = 0.9
	pt.direction = Vector3(0, 1, 0)
	pt.spread = abre
	pt.initial_velocity_min = vel * 0.5 * esc
	pt.initial_velocity_max = vel * esc
	pt.gravity = Vector3(0, -16.0, 0)
	pt.angular_velocity_min = -540.0
	pt.angular_velocity_max = 540.0
	pt.particle_flag_rotate_y = true
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.4
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pt.emission_sphere_radius = 0.12 * esc
	cena.add_child(pt)
	pt.global_position = c
	pt.emitting = true
	get_tree().create_timer(1.3).timeout.connect(pt.queue_free)

func _poeira_terra(c: Vector3, qtd: int, vel: float) -> void:
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("poeira_terra", "#c7b49a", "#9c8670", "#76624f", "#4c3e33")
	cena.add_child(pt)
	pt.global_position = c
	pt.one_shot = true
	pt.explosiveness = 0.9
	pt.amount = qtd
	pt.lifetime = 0.6
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 70.0
	pt.initial_velocity_min = vel * 0.4 * anim.escala
	pt.initial_velocity_max = vel * anim.escala
	pt.gravity = Vector3(0, -2.0, 0)
	pt.damping_min = 2.0
	pt.damping_max = 4.0
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(0.25, 0.02, 0.1) * anim.escala
	pt.emitting = true
	get_tree().create_timer(1.0).timeout.connect(pt.queue_free)

const SH_FENDA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec2 pixels = vec2(160.0, 16.0);
uniform float prog = 0.0;   // ate onde a fenda ja correu (0 a 1)
uniform float opac = 1.0;
uniform float semente = 0.0;
float h2(float x){ return fract(sin(x * 127.1 + semente) * 43758.5453); }
void fragment(){
	vec2 px = floor(UV * pixels);
	vec2 uv = (px + 0.5) / pixels;
	if (uv.x > prog) discard;
	// linha quebrada em zigue-zague, mais larga perto do porrete e afinando no caminho
	float seg = floor(uv.x * 14.0);
	float f = fract(uv.x * 14.0);
	float y0 = (h2(seg) - 0.5) * 0.5;
	float y1 = (h2(seg + 1.0) - 0.5) * 0.5;
	float cy = 0.5 + mix(y0, y1, f);
	float larg = mix(0.24, 0.12, uv.x) * (0.8 + 0.4 * h2(px.x * 0.37));
	float d = abs(uv.y - cy);
	if (d > larg + 0.12) discard;
	vec3 c = vec3(0.3, 0.25, 0.2);                     // borda de terra levantada
	if (d < larg) c = vec3(0.07, 0.055, 0.045);        // fundo da fenda
	if (d < larg * 0.4) c = vec3(0.02, 0.015, 0.012);
	ALBEDO = c;
	ALPHA = opac * (d < larg ? 1.0 : 0.75);
}
"""
var sh_fenda: Shader

func _laje_3d(p: Vector3, tam: float, lado: float) -> void:
	# laje de pedra 3D que sai do chao inclinada, fica um instante e afunda
	var esc: float = anim.escala
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.22, 0.55, 0.26) * esc * tam
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color("#8a7462").lerp(Color("#b09a80"), randf())
	mt.roughness = 1.0
	bx.material = mt
	m.mesh = bx
	cena.add_child(m)
	m.global_position = p - Vector3(0, bx.size.y * 0.6, 0)
	m.rotation = Vector3(randf_range(-0.5, 0.5), randf_range(0, TAU), lado * randf_range(0.25, 0.6))
	var topo := p + Vector3(0, bx.size.y * 0.25, 0)
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", topo, 0.05).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.22)
	tw.tween_property(m, "global_position", p - Vector3(0, bx.size.y * 0.7, 0), 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)

func _placa_chao(p: Vector3, tam: Vector2, atraso: float, sobe: float) -> void:
	# pedaco do chao 3D: o terremoto levanta e inclina a placa, ela treme e cai de volta
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(tam.x, 0.12 * anim.escala, tam.y)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color("#5a4a3e").lerp(Color("#7d6a58"), randf())
	mt.roughness = 1.0
	bx.material = mt
	m.mesh = bx
	cena.add_child(m)
	m.global_position = p - Vector3(0, 0.08 * anim.escala, 0)
	m.rotation.y = randf_range(-0.6, 0.6)
	var inc := Vector3(randf_range(-0.45, 0.45), m.rotation.y, randf_range(-0.45, 0.45))
	var tw := m.create_tween()
	tw.tween_interval(atraso)
	tw.tween_property(m, "global_position", p + Vector3(0, sobe, 0), 0.06).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "rotation", inc, 0.06)
	for i in 3:   # tremendo la em cima
		tw.tween_property(m, "rotation", inc + Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.08, 0.08)), 0.04)
	tw.tween_interval(0.12)
	tw.tween_property(m, "global_position", p - Vector3(0, 0.1 * anim.escala, 0), 0.22).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(m, "rotation", Vector3(inc.x * 0.4, inc.y, inc.z * 0.4), 0.22)
	tw.tween_callback(m.queue_free)
	get_tree().create_timer(atraso).timeout.connect(_poeira_terra.bind(p + Vector3(0, 0.05, 0.05), 5, 2.0))
	get_tree().create_timer(atraso).timeout.connect(_pedras_3d.bind(p + Vector3(0, 0.1, 0.05), 3, 4.0, 40.0))

func _terremoto(de: Vector3, para: Vector3, dur: float, larg: float, simples := false) -> void:
	# o chao entre os dois pontos racha em placas que levantam em onda, de "de" ate "para"
	var esc: float = anim.escala
	var dir := Vector3(para.x - de.x, 0, para.z - de.z)
	var comp := dir.length()
	dir = dir.normalized()
	var lado := Vector3(-dir.z, 0, dir.x)
	var passo := 0.32 * esc
	var n := int(comp / passo)
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		for j in ([0] if simples else [-1, 0, 1]):
			var off := lado * (float(j) * larg * 0.36 + randf_range(-0.05, 0.05)) + dir * randf_range(-0.05, 0.05)
			var tam := Vector2(randf_range(0.24, 0.32), randf_range(0.18, 0.26)) * esc * (1.0 + t * 0.4) * (0.6 if simples else 1.0)
			var sobe := randf_range(0.06, 0.16) * esc * (0.7 + t * 0.8) * (1.0 if j == 0 else 0.7) * (0.5 if simples else 1.0)
			_placa_chao(de + dir * comp * t + off, tam, dur * t, sobe)

func _paleta_terra(mt: ShaderMaterial) -> void:
	# a poeira da machadada do Lucratis, sem o aco frio: so terra e pedra
	mt.set_shader_parameter("k0", Vector3(0.16, 0.12, 0.09))   # #2a1f18
	mt.set_shader_parameter("k1", Vector3(0.3, 0.24, 0.19))    # #4c3e33
	mt.set_shader_parameter("k2", Vector3(0.46, 0.38, 0.31))   # #76624f
	mt.set_shader_parameter("k3", Vector3(0.6, 0.51, 0.42))    # #9c8670
	mt.set_shader_parameter("k4", Vector3(0.72, 0.64, 0.54))   # #b8a48a
	mt.set_shader_parameter("k5", Vector3(0.86, 0.8, 0.7))     # #dccbb2
	mt.set_shader_parameter("ganho", 0.9)

func _explosao_terra(chao: Vector3, tam: float, dur: float) -> void:
	# o mesmo estouro de poeira em pixel art da machadada do Lucratis, em cor de terra
	var esc: float = anim.escala
	if sh_explosao == null:
		sh_explosao = Shader.new()
		sh_explosao.code = SH_EXPLOSAO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.6, 5.6) * 0.75 * esc * tam
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_explosao
	mt.set_shader_parameter("pixels", 224.0 * 0.75 * tam)
	mt.set_shader_parameter("semente", randf() * 40.0)
	_paleta_terra(mt)
	mt.render_priority = 10
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = chao + Vector3(0, 0.9 * esc * tam, 0)
	var tw := m.create_tween()
	tw.tween_method(_vida_explosao.bind(mt), 0.0, 1.0, dur)
	tw.tween_callback(m.queue_free)
	# terra e lascas em pixel art espirrando
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("terra_bruta", "#dccbb2", "#9c8670", "#4c3e33", "#2a1f18")
	cena.add_child(pt)
	pt.global_position = chao + Vector3(0, 0.2, 0)
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = int(26 * tam)
	pt.lifetime = 0.8
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 70.0
	pt.initial_velocity_min = 3.0 * esc * tam
	pt.initial_velocity_max = 6.0 * esc * tam
	pt.gravity = Vector3(0, -12.0, 0)
	pt.damping_min = 1.0
	pt.damping_max = 2.0
	pt.emission_sphere_radius = 0.3 * esc * tam
	pt.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pt.queue_free)

func _ataque_brutamontes(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var ponta: Vector3 = anim._ponto_quadro(spr, Vector2(193, 123))
	var chao_y: float = (spr.get_parent() as Node3D).global_position.y
	var bate := Vector3(ponta.x, chao_y + 0.015, ponta.z + 0.3)
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.2, 0.35))   # centralizado no heroi
	var sh = anim.hud._sprite_heroi(d.get("heroi", ""))
	var pe_heroi: Vector3 = ((sh as Node3D).get_parent() as Node3D).global_position + Vector3(0, 0.015, 0.35) if sh else Vector3(alvo.x, chao_y, alvo.z)
	# a pancada no chao: o estouro de terra da machadada do Lucratis, rachaduras 3D e pedras
	# (versao simples: inimigo comum, nao miniboss)
	_fx3("rachadura_chao", bate, {"scale": 0.4})   # rachaduras pequenas onde o porrete bate
	_poeira_terra(bate + Vector3(0, 0.05, 0), 12, 2.5)
	_pedras_3d(bate + Vector3(0, 0.1, 0), 4, 4.0, 40.0)
	anim.tremer(4, 6)
	# a fenda corre pelo chao ate o heroi (em pixel art, deitada no chao)
	if sh_fenda == null:
		sh_fenda = Shader.new()
		sh_fenda.code = SH_FENDA
	var fenda := MeshInstance3D.new()
	var q := QuadMesh.new()
	var dist := Vector2(pe_heroi.x - bate.x, pe_heroi.z - bate.z).length()
	q.size = Vector2(dist, 0.45 * esc)
	q.center_offset = Vector3(dist * 0.5, 0, 0)
	fenda.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_fenda
	mt.set_shader_parameter("pixels", Vector2(dist / (0.025 * esc), 16.0))
	mt.set_shader_parameter("prog", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.set_shader_parameter("semente", randf() * 50.0)
	mt.render_priority = 2
	fenda.material_override = mt
	fenda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(fenda)
	fenda.global_position = bate
	fenda.rotation = Vector3(-PI * 0.5, -atan2(pe_heroi.z - bate.z, pe_heroi.x - bate.x), 0)
	var dur := 0.4
	var tw := fenda.create_tween()
	tw.tween_property(mt, "shader_parameter/prog", 1.0, dur)
	tw.tween_interval(0.5)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 0.4)
	tw.tween_callback(fenda.queue_free)
	# terremoto: o chao racha em placas 3D que levantam em onda ate o heroi; a tela fica tremendo o tempo todo
	for i in 3:   # so umas lufadas de poeira pela fenda (inimigo comum: sem placas)
		var t := float(i + 1) / 4.0
		get_tree().create_timer(dur * t).timeout.connect(_poeira_terra.bind(bate.lerp(pe_heroi, t) + Vector3(0, 0.05, 0), 5, 1.5))
	get_tree().create_timer(dur).timeout.connect(_impacto_brutamontes.bind(alvo, pe_heroi, d.get("heroi", "")))

func _impacto_brutamontes(alvo: Vector3, pe: Vector3, heroi: String) -> void:
	# no heroi: o estouro de terra grande da machadada, rachaduras 3D e o chao em placas estourando embaixo dele
	_fx3("rachadura_chao", pe, {"scale": 0.35})    # rachaduras pequenas aos pes do heroi
	_explosao_terra(pe, 0.5, 0.5)
	_pedras_3d(pe + Vector3(0, 0.2, 0), 6, 4.5, 50.0)
	_hit_stop(0.05)
	anim.tremer(5, 8)
	_recuo_heroi(heroi, 0.3)

# Encrenqueiro Barbudo (Guerreiro, sem elemento, briga de bar: tom comico): o porrete corta o ar
# (quadro 7) e o efeito fica so em cima do heroi: estrela de "POW" em pixel art (sem texto), lascas de
# madeira 3D, poeira e estrelinhas girando em volta da cabeca dele (tonto).
const SH_POW := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 48.0;
uniform float opac = 1.0;
uniform float n_pontas = 4.5;
uniform float agudo = 3.0;
uniform vec3 c0 = vec3(0.12, 0.06, 0.04);    // contorno
uniform vec3 c1 = vec3(0.85, 0.38, 0.1);     // laranja
uniform vec3 c2 = vec3(0.98, 0.78, 0.2);     // amarelo
uniform vec3 c3 = vec3(1.0, 0.97, 0.85);     // miolo claro
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p);
	// estrela de quadrinho com pontas desiguais
	float pontas = 0.62 + 0.32 * pow(abs(sin(a * n_pontas)), agudo) + 0.06 * sin(a * 13.0);
	float d = r - pontas;
	if (d > 0.0) discard;
	vec3 c = c0;
	if (d < -0.06) c = c1;
	if (d < -0.15) c = c2;
	if (r < pontas * 0.45) c = c3;
	ALBEDO = c;
	ALPHA = opac;
}
"""
var sh_pow: Shader

func _tex_estrelinha() -> Texture2D:
	if _gotas_cor.has("_estrelinha"):
		return _gotas_cor["_estrelinha"]
	var linhas := [
		"...O...",
		"..OYO..",
		"OOOYOOO",
		"OYYWYYO",
		".OYYYO.",
		".OYOYO.",
		"OO...OO",
	]
	var cores := {"O": Color("#7a3c10"), "Y": Color("#ffd23f"), "W": Color("#fffbe0")}
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 7:
		var l: String = linhas[y]
		for x in 7:
			if cores.has(l[x]):
				img.set_pixel(x, y, cores[l[x]])
	_gotas_cor["_estrelinha"] = ImageTexture.create_from_image(img)
	return _gotas_cor["_estrelinha"]

func _ataque_barbudo(d: Dictionary) -> void:
	# so o efeito em cima do heroi, no quadro do golpe (sem nada voando)
	var esc: float = anim.escala
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.1 * esc, 0.4))   # centralizado no heroi
	_impacto_barbudo(alvo, d.get("heroi", ""))

func _impacto_barbudo(alvo: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	_estrela_pow(alvo + Vector3(-0.1 * esc, 0, 0.1), 1.3 * esc, {})
	# lascas de madeira 3D, poeira em pixel
	_madeira_3d(alvo, 10, 5.0)
	_poeira_terra(alvo, 10, 2.5)
	# tonto: estrelinhas girando em volta da cabeca
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		_tonto(sh as Node3D, alvo + Vector3(0, 0.3 * esc, 0.1), 1.0)
	_luz(alvo + Vector3(0, 0, 0.5), Color(1.0, 0.9, 0.6), 2.5, 2.5, 0.12)
	_hit_stop(0.05)
	anim.tremer(4, 8)
	_recuo_heroi(heroi, 0.25)

func _estrela_pow(c: Vector3, tam: float, cores: Dictionary) -> void:
	if sh_pow == null:
		sh_pow = Shader.new()
		sh_pow.code = SH_POW
	var pow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	pow.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_pow
	mt.set_shader_parameter("opac", 1.0)
	for k in cores:
		mt.set_shader_parameter(k, cores[k])
	mt.render_priority = 13
	pow.material_override = mt
	pow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(pow)
	pow.global_position = c
	pow.rotation.z = randf_range(-0.3, 0.3)
	pow.scale = Vector3.ONE * 0.2
	var tw := pow.create_tween()
	tw.tween_property(pow, "scale", Vector3.ONE * 1.15, 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pow, "scale", Vector3.ONE, 0.05)
	tw.tween_interval(0.12)
	tw.tween_property(pow, "scale", Vector3.ONE * 0.6, 0.12)
	tw.parallel().tween_property(mt, "shader_parameter/opac", 0.0, 0.12)
	tw.tween_callback(pow.queue_free)

# Encrenqueiro Gordo (Guerreiro, sem elemento, briga de bar: tom comico): a frigideira acerta (quadro 5) e
# tudo acontece em cima do heroi: estrela de "TOIM" de metal em pixel art (prata e branco, pontas finas),
# faiscas 3D, respingo de cerveja em pixel art (da caneca), o heroi amassa e volta (de desenho animado)
# e as estrelinhas de tonto giram na cabeca.
func _ataque_gordo(d: Dictionary) -> void:
	var esc: float = anim.escala
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, -0.05 * esc, 0.4))   # centralizado no heroi
	var heroi: String = d.get("heroi", "")
	_estrela_pow(alvo + Vector3(-0.05 * esc, 0.05 * esc, 0.1), 1.4 * esc, {
		"n_pontas": 6.0, "agudo": 6.0,
		"c0": Vector3(0.1, 0.11, 0.13), "c1": Vector3(0.45, 0.5, 0.56),
		"c2": Vector3(0.78, 0.83, 0.88), "c3": Vector3(1.0, 1.0, 1.0)})
	_faiscas(alvo + Vector3(0, 0, 0.2), Color(1.0, 0.92, 0.7), 16)
	# respingo de cerveja (espuma e cerveja em pixel art)
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("cerveja", "#fff6d8", "#f2c14e", "#c98a1b", "#7a4a10")
	cena.add_child(pt)
	pt.global_position = alvo + Vector3(0, 0.1 * esc, 0.1)
	pt.one_shot = true
	pt.explosiveness = 0.95
	pt.amount = 24
	pt.lifetime = 0.7
	pt.direction = Vector3(0.3, 1, 0)
	pt.spread = 55.0
	pt.initial_velocity_min = 2.5 * esc
	pt.initial_velocity_max = 5.0 * esc
	pt.gravity = Vector3(0, -12.0, 0)
	pt.emitting = true
	get_tree().create_timer(1.1).timeout.connect(pt.queue_free)
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		_amassar(sh as Node3D)
		_tonto(sh as Node3D, alvo + Vector3(0, 0.35 * esc, 0.1), 1.1)
	_luz(alvo + Vector3(0, 0, 0.5), Color(1.0, 0.97, 0.9), 3.0, 2.5, 0.1)
	_hit_stop(0.06)
	anim.tremer(5, 8)
	_recuo_heroi(heroi, 0.2)

func _amassar(no: Node3D) -> void:
	# de desenho animado: achata com a pancada e volta balancando
	var base := no.scale
	var tw := no.create_tween()
	tw.tween_property(no, "scale", Vector3(base.x * 1.12, base.y * 0.82, base.z), 0.05)
	tw.tween_property(no, "scale", Vector3(base.x * 0.95, base.y * 1.06, base.z), 0.08)
	tw.tween_property(no, "scale", base, 0.08)

# Encrenqueiro Magro (Guerreiro, sem elemento, briga de bar: tom comico): a garrafa verde quebra (quadro 8)
# e tudo acontece em cima do heroi: estrela de pancada em pixel art (verde e branco), cacos de vidro verde
# em 3D (transparentes, girando) e em pixel art, respingo da bebida e as estrelinhas de tonto.
func _ataque_magro(d: Dictionary) -> void:
	var esc: float = anim.escala
	var alvo: Vector3 = _centro_heroi(d.get("heroi", ""), d.alvo + Vector3(0, 0.0, 0.4))   # centralizado no heroi
	var heroi: String = d.get("heroi", "")
	_estrela_pow(alvo + Vector3(-0.05 * esc, 0.05 * esc, 0.1), 1.25 * esc, {
		"n_pontas": 5.5, "agudo": 4.0,
		"c0": Vector3(0.05, 0.14, 0.07), "c1": Vector3(0.2, 0.52, 0.25),
		"c2": Vector3(0.6, 0.85, 0.55), "c3": Vector3(0.95, 1.0, 0.92)})
	_vidro_3d(alvo, 16, 5.0)
	var cacos := _particulas_fogo("Brasas")
	cacos.mesh.material.albedo_texture = _tex_gota("vidro", "#e6ffe0", "#8fd18a", "#3f8f45", "#1f4a26")
	cena.add_child(cacos)
	cacos.global_position = alvo + Vector3(0, 0.1 * esc, 0.1)
	cacos.one_shot = true
	cacos.explosiveness = 1.0
	cacos.amount = 18
	cacos.lifetime = 0.6
	cacos.direction = Vector3(0, 1, 0)
	cacos.spread = 80.0
	cacos.initial_velocity_min = 3.0 * esc
	cacos.initial_velocity_max = 6.0 * esc
	cacos.gravity = Vector3(0, -14.0, 0)
	cacos.emitting = true
	get_tree().create_timer(1.0).timeout.connect(cacos.queue_free)
	var bebida := _particulas_fogo("Brasas")
	bebida.mesh.material.albedo_texture = _tex_gota("bebida", "#f4f0c8", "#c9b25a", "#8a6d22", "#4a3a12")
	cena.add_child(bebida)
	bebida.global_position = alvo + Vector3(0, 0.15 * esc, 0.1)
	bebida.one_shot = true
	bebida.explosiveness = 0.9
	bebida.amount = 20
	bebida.lifetime = 0.7
	bebida.direction = Vector3(0.2, 1, 0)
	bebida.spread = 45.0
	bebida.initial_velocity_min = 2.0 * esc
	bebida.initial_velocity_max = 4.5 * esc
	bebida.gravity = Vector3(0, -12.0, 0)
	bebida.emitting = true
	get_tree().create_timer(1.1).timeout.connect(bebida.queue_free)
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		_tonto(sh as Node3D, alvo + Vector3(0, 0.3 * esc, 0.1), 1.0)
	_luz(alvo + Vector3(0, 0, 0.5), Color(0.8, 1.0, 0.8), 2.5, 2.5, 0.1)
	_hit_stop(0.05)
	anim.tremer(4, 8)
	_recuo_heroi(heroi, 0.2)

func _vidro_3d(c: Vector3, qtd: int, vel: float, cor := Color(0.35, 0.8, 0.4, 0.7), brilho := Color(0.1, 0.35, 0.12)) -> void:
	# cacos de vidro verde de verdade: transparentes, brilhando quando giram
	var esc: float = anim.escala
	var pt := CPUParticles3D.new()
	pt.emitting = false
	var pr := PrismMesh.new()
	pr.size = Vector3(0.07, 0.11, 0.015) * esc
	var mt := StandardMaterial3D.new()
	mt.albedo_color = cor
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.metallic = 0.3
	mt.roughness = 0.05
	mt.emission_enabled = true
	mt.emission = brilho
	pr.material = mt
	pt.mesh = pr
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.amount = qtd
	pt.lifetime = 0.8
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 85.0
	pt.initial_velocity_min = vel * 0.5 * esc
	pt.initial_velocity_max = vel * esc
	pt.gravity = Vector3(0, -14.0, 0)
	pt.angular_velocity_min = -900.0
	pt.angular_velocity_max = 900.0
	pt.particle_flag_rotate_y = true
	pt.scale_amount_min = 0.6
	pt.scale_amount_max = 1.4
	cena.add_child(pt)
	pt.global_position = c
	pt.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pt.queue_free)

# Lobo Cinza (Ladino, sem elemento, ataca em bando): a garrada (quadro 5; o sprite ja desenha o arco) e,
# so em cima do heroi, tres riscos de garra em pixel art (feitos do zero, nas cores do pelo) rasgando em
# diagonal um depois do outro, tufos de pelo em pixel art e poeira; simples, sem nada voando.
const SH_GARRA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 48.0;
uniform float abre = 0.0;   // 0 a 3: cada unidade desenha um risco
uniform float opac = 1.0;
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	p.y = -p.y;
	vec2 dir = normalize(vec2(1.0, -1.35));
	float u = dot(p, dir);
	float v = dot(p, vec2(-dir.y, dir.x));
	float k = 0.0;
	for (int i = 0; i < 3; i++){
		float fi = float(i);
		float vv = v - (fi - 1.0) * 0.32;
		float uu = u + (fi - 1.0) * 0.08;
		float meio = 1.0 - abs(uu) / 0.7;
		float larg = 0.11 * pow(max(meio, 0.0), 0.6);
		float vai = clamp(abre - fi, 0.0, 1.0);
		if (abs(vv) <= larg && larg > 0.001 && uu <= -0.7 + vai * 1.4)
			k = max(k, abs(vv) <= larg * 0.45 ? 2.0 : 1.0);
	}
	if (k < 0.5) discard;
	ALBEDO = k > 1.5 ? vec3(0.95, 0.93, 0.88) : vec3(0.45, 0.13, 0.1);
	ALPHA = opac;
}
"""
var sh_garra: Shader

func _centro_heroi(heroi: String, padrao: Vector3) -> Vector3:
	# meio do corpo do heroi (centralizado nele), um pouco a frente
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh == null:
		return padrao
	var pe := ((sh as Node3D).get_parent() as Node3D).global_position
	return pe + Vector3(0, 0.95 * anim.escala, 0.4)

func _ataque_lobo_cinza(d: Dictionary) -> void:
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	if sh_garra == null:
		sh_garra = Shader.new()
		sh_garra.code = SH_GARRA
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.3, 1.3) * esc
	g.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_garra
	mt.set_shader_parameter("abre", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 14
	g.material_override = mt
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(g)
	g.global_position = alvo
	var tw := g.create_tween()
	tw.tween_property(mt, "shader_parameter/abre", 3.0, 0.12)
	tw.tween_interval(0.15)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 0.15)
	tw.tween_callback(g.queue_free)
	# tufos de pelo e poeira
	var pelo := _particulas_fogo("Brasas")
	pelo.mesh.material.albedo_texture = _tex_gota("pelo_cinza", "#e3d6c2", "#b39d82", "#7d6a58", "#4a3d32")
	cena.add_child(pelo)
	pelo.global_position = alvo
	pelo.one_shot = true
	pelo.explosiveness = 0.9
	pelo.amount = 14
	pelo.lifetime = 0.7
	pelo.direction = Vector3(0.3, 1, 0)
	pelo.spread = 60.0
	pelo.initial_velocity_min = 1.0 * esc
	pelo.initial_velocity_max = 2.5 * esc
	pelo.gravity = Vector3(0, -3.0, 0)
	pelo.damping_min = 1.5
	pelo.damping_max = 3.0
	pelo.emitting = true
	get_tree().create_timer(1.0).timeout.connect(pelo.queue_free)
	_poeira_terra(alvo + Vector3(0, -0.6 * esc, 0), 6, 1.5)
	_hit_stop(0.04)
	anim.tremer(3, 6)
	_recuo_heroi(heroi, 0.2)

# Lobo Preto (Ladino, sem elemento, ataca em bando): a mordida (quadro 7) e, so em cima do heroi e
# centralizada nele, duas arcadas de dentes em pixel art (feitas do zero) fechando de cima e de baixo,
# tufos de pelo escuro em pixel art e um pouco de poeira; simples.
const SH_MORDIDA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 48.0;
uniform float fecha = 0.0;   // 0 = boca aberta, 1 = fechada
uniform float opac = 1.0;
float arcada(vec2 p, float y0, float lado, float desloc){
	// gengiva em arco (de cima em ∩, de baixo em ∪) + dentes triangulares apontando para o meio
	float curva = y0 - lado * 0.35 * p.x * p.x;
	float gengiva = lado > 0.0 ? step(curva, p.y) * step(p.y, curva + 0.13) : step(curva - 0.13, p.y) * step(p.y, curva);
	float cel = fract(p.x * 3.2 + 0.5 + desloc) - 0.5;
	float alto = (abs(p.x) < 0.3 ? 0.3 : 0.2) * clamp(1.0 - abs(cel) * 2.2, 0.0, 1.0);   // presas maiores no meio
	float dente = lado > 0.0 ? step(curva - alto, p.y) * step(p.y, curva) : step(curva, p.y) * step(p.y, curva + alto);
	dente *= step(0.02, alto);
	float dentro = step(abs(p.x), 0.7);
	return dentro * (gengiva > 0.5 ? 1.0 : (dente > 0.5 ? 2.0 : 0.0));
}
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	p.y = -p.y;
	float abre = mix(0.95, 0.22, fecha);
	float k = max(arcada(p, abre, 1.0, 0.0), arcada(p, -abre, -1.0, 0.5));   // dentes de baixo entre os de cima
	if (k < 0.5) discard;
	ALBEDO = k > 1.5 ? vec3(0.93, 0.9, 0.82) : vec3(0.08, 0.06, 0.07);
	ALPHA = opac;
}
"""
var sh_mordida: Shader

func _ataque_lobo_preto(d: Dictionary) -> void:
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	if sh_mordida == null:
		sh_mordida = Shader.new()
		sh_mordida.code = SH_MORDIDA
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.4, 1.4) * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_mordida
	mt.set_shader_parameter("pixels", 56.0)
	mt.set_shader_parameter("fecha", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 14
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = alvo
	# a boca aparece bem aberta, segura um instante e fecha (dá para ver a mandíbula fechando)
	m.scale = Vector3.ONE * 0.6
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.1)
	tw.tween_property(mt, "shader_parameter/fecha", 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_mordida_fecha.bind(alvo, heroi))
	# morde e chacoalha
	for i in 3:
		tw.tween_property(m, "position:x", m.position.x + (0.05 if i % 2 == 0 else -0.05) * esc, 0.04)
	tw.tween_property(m, "position:x", m.position.x, 0.04)
	tw.tween_interval(0.1)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 0.15)
	tw.tween_callback(m.queue_free)

func _mordida_fecha(alvo: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	var pelo := _particulas_fogo("Brasas")
	pelo.mesh.material.albedo_texture = _tex_gota("pelo_preto", "#8a8890", "#55535a", "#2e2d32", "#141317")
	cena.add_child(pelo)
	pelo.global_position = alvo
	pelo.one_shot = true
	pelo.explosiveness = 0.9
	pelo.amount = 14
	pelo.lifetime = 0.7
	pelo.direction = Vector3(0.3, 1, 0)
	pelo.spread = 60.0
	pelo.initial_velocity_min = 1.0 * esc
	pelo.initial_velocity_max = 2.5 * esc
	pelo.gravity = Vector3(0, -3.0, 0)
	pelo.damping_min = 1.5
	pelo.damping_max = 3.0
	pelo.emitting = true
	get_tree().create_timer(1.0).timeout.connect(pelo.queue_free)
	_poeira_terra(alvo + Vector3(0, -0.85 * esc, 0), 6, 1.5)
	_hit_stop(0.05)
	anim.tremer(4, 6)
	_recuo_heroi(heroi, 0.2)

# Aranha da Torre (Ladino, sem elemento, teia e veneno): a picada (quadro 5) e, so em cima do heroi e
# centralizada nele, uma teia em pixel art (feita do zero) que se abre grudando no heroi, gotas de veneno
# verde em pixel art escorrendo e um pouco de poeira; simples.
const SH_TEIA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 44.0;
uniform float abre = 0.0;   // 0 a 1: a teia se abre do centro
uniform float opac = 1.0;
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float n = 8.0;
	float setor = a / TAU * n;
	float f = fract(setor) - 0.5;
	// raio irregular por raio (teia torta, nao um circulo perfeito)
	float id = floor(setor);
	float alc = (0.78 + 0.18 * fract(sin(id * 12.9) * 43758.5)) * abre;
	if (r > alc) discard;
	float raio = step(abs(f) * r * TAU / n, 0.03);
	// fios em volta, poligonais (seguem os raios em linha reta)
	float rp = r * cos(f * TAU / n);
	float fio = step(abs(fract(rp * 4.5 + 0.15) - 0.5), 0.1);
	float k = max(raio, fio * step(0.12, r));
	if (k < 0.5) discard;
	vec3 c = mix(vec3(0.92, 0.93, 0.88), vec3(0.62, 0.66, 0.6), smoothstep(0.3, 0.8, r) * 0.6);
	ALBEDO = c;
	ALPHA = opac * mix(1.0, 0.75, smoothstep(0.4, 0.9, r));
}
"""
var sh_teia: Shader

func _ataque_aranha(d: Dictionary) -> void:
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	if sh_teia == null:
		sh_teia = Shader.new()
		sh_teia.code = SH_TEIA
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5) * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_teia
	mt.set_shader_parameter("abre", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 14
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = alvo
	m.rotation.z = randf_range(-0.4, 0.4)
	var tw := m.create_tween()
	tw.tween_property(mt, "shader_parameter/abre", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 0.25)
	tw.tween_callback(m.queue_free)
	# veneno verde: respingo na picada e gotas escorrendo
	var gotas := _particulas_fogo("Brasas")
	gotas.mesh.material.albedo_texture = _tex_gota("veneno_aranha", "#e6ffb0", "#9be04a", "#4f9a1f", "#22480f")
	cena.add_child(gotas)
	gotas.global_position = alvo + Vector3(0, 0.05 * esc, 0.1)
	gotas.one_shot = true
	gotas.explosiveness = 0.85
	gotas.amount = 18
	gotas.lifetime = 0.8
	gotas.direction = Vector3(0, 1, 0)
	gotas.spread = 70.0
	gotas.initial_velocity_min = 1.0 * esc
	gotas.initial_velocity_max = 3.0 * esc
	gotas.gravity = Vector3(0, -9.0, 0)
	gotas.emitting = true
	get_tree().create_timer(1.2).timeout.connect(gotas.queue_free)
	_poeira_terra(alvo + Vector3(0, -0.85 * esc, 0), 5, 1.5)
	_luz(alvo + Vector3(0, 0, 0.5), Color(0.6, 1.0, 0.4), 2.0, 2.5, 0.15)
	_hit_stop(0.04)
	anim.tremer(3, 6)
	_recuo_heroi(heroi, 0.2)

# Aranha Cristalina (Guerreiro, Terra, carapaca de cristal): os cristais da carapaca acendem (quadros 4 e 6)
# e no quadro 7 disparam: 5 estilhacos de cristal roxo em pixel art (feitos do zero, nas cores da carapaca)
# saem da carapaca em leque e voam em arco ate o heroi; la estouram em cacos de cristal 3D roxos e
# brilhinhos em pixel art.
func _tex_estilhaco() -> Texture2D:
	if _gotas_cor.has("_estilhaco"):
		return _gotas_cor["_estilhaco"]
	var linhas := [
		"....OO......",
		"..OOBCOO....",
		"OOBBCCWCOO..",
		"OBBCCCCWWCOO",
		"OOBBCCWCOO..",
		"..OOBCOO....",
		"....OO......",
	]
	var cores := {"O": Color("#2c1a52"), "B": Color("#6240a8"), "C": Color("#b879dc"), "W": Color("#f5f4fd")}
	var img := Image.create(12, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in linhas.size():
		var l: String = linhas[y]
		for x in l.length():
			if cores.has(l[x]):
				img.set_pixel(x, y, cores[l[x]])
	_gotas_cor["_estilhaco"] = ImageTexture.create_from_image(img)
	return _gotas_cor["_estilhaco"]

func _ataque_aranha_cristal(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var de: Vector3 = anim._ponto_quadro(spr, Vector2(114, 55)) + Vector3(0, 0, 0.3)
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	_luz(de + Vector3(0, 0, 0.4), Color(0.85, 0.5, 1.0), 2.5, 3.0, 0.2)
	for i in 5:
		var e := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(12, 7) * 0.025 * esc * 2.0
		e.mesh = q
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mt.albedo_texture = _tex_estilhaco()
		mt.render_priority = 13
		e.material_override = mt
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(e)
		e.global_position = de
		var altura := (0.15 + float(i) * 0.2) * esc   # leque: cada um num arco diferente, todos por cima
		var chega := alvo + Vector3(randf_range(-0.15, 0.1), (float(i) - 2.0) * 0.12, 0) * esc
		var dur := 0.3 + i * 0.03
		var tw := e.create_tween()
		tw.tween_interval(i * 0.03)
		tw.tween_method(_voo_estilhaco.bind(e, de, chega, altura), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(_estilhaco_chega.bind(chega, i == 4, heroi))
		tw.tween_callback(e.queue_free)

func _voo_estilhaco(t: float, no: Node3D, a: Vector3, b: Vector3, altura: float) -> void:
	var p := a.lerp(b, t) + Vector3(0, sin(t * PI) * altura, 0)
	var prox := a.lerp(b, minf(t + 0.05, 1.0)) + Vector3(0, sin(minf(t + 0.05, 1.0) * PI) * altura, 0)
	no.global_position = p
	no.rotation.z = atan2(prox.y - p.y, prox.x - p.x)   # aponta para onde vai

func _estilhaco_chega(c: Vector3, ultimo: bool, heroi: String) -> void:
	var esc: float = anim.escala
	_vidro_3d(c, 5, 3.5, Color(0.72, 0.47, 0.86, 0.75), Color(0.35, 0.15, 0.5))
	var br := _particulas_fogo("Brasas")
	br.mesh.material.albedo_texture = _tex_gota("brilho_cristal", "#f5f4fd", "#e5bff0", "#b879dc", "#6240a8")
	cena.add_child(br)
	br.global_position = c
	br.one_shot = true
	br.explosiveness = 1.0
	br.amount = 6
	br.lifetime = 0.4
	br.direction = Vector3(0, 1, 0)
	br.spread = 90.0
	br.initial_velocity_min = 1.0 * esc
	br.initial_velocity_max = 2.5 * esc
	br.gravity = Vector3(0, -4.0, 0)
	br.emitting = true
	get_tree().create_timer(0.7).timeout.connect(br.queue_free)
	anim.tremer(2, 3)
	if ultimo:
		_luz(c + Vector3(0, 0, 0.5), Color(0.85, 0.5, 1.0), 3.0, 3.0, 0.15)
		_hit_stop(0.05)
		anim.tremer(5, 8)
		_recuo_heroi(heroi, 0.3)

# Escorpiao da Torre (Ladino, Terra, paralisia): a ferroada com a faisca amarela (quadro 6, ja no sprite) e,
# so em cima do heroi e centralizado nele: o ferrao (recortado da cauda do sprite) crava
# no heroi, treme preso e sai; junto, um estalo de choque: raios curtos em pixel art (feitos do zero)
# piscando em volta do corpo a 12 fps, faiscas amarelas 3D e o heroi tremendo, travado (paralisia).
const SH_CHOQUE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float pixels = 48.0;
uniform float opac = 1.0;
uniform float semente = 0.0;
float h1(float x){ return fract(sin(x * 91.7 + semente) * 43758.5453); }
float raio(vec2 p, float id){
	// um raio em zigue-zague saindo do centro numa direcao, com 5 dobras
	float ang = h1(id) * 6.2831;
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 nrm = vec2(-dir.y, dir.x);
	float u = dot(p, dir);
	float v = dot(p, nrm);
	float comp = 0.45 + 0.45 * h1(id + 3.0);
	if (u < 0.1 || u > comp) return 0.0;
	float seg = floor(u * 8.0);
	float f = fract(u * 8.0);
	float y0 = (h1(id * 7.0 + seg) - 0.5) * 0.18;
	float y1 = (h1(id * 7.0 + seg + 1.0) - 0.5) * 0.18;
	float cy = mix(y0, y1, f);
	float d = abs(v - cy);
	return d < 0.025 ? 2.0 : (d < 0.06 ? 1.0 : 0.0);
}
void fragment(){
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	float k = 0.0;
	for (int i = 0; i < 5; i++) k = max(k, raio(p, float(i) * 3.1 + floor(TIME * 12.0) * 1.7));
	if (k < 0.5) discard;
	ALBEDO = k > 1.5 ? vec3(1.0, 0.98, 0.8) : vec3(0.98, 0.78, 0.15);
	ALPHA = opac;
}
"""
var sh_choque: Shader

func _ferroada(alvo: Vector3, tex: String, tam_px: Vector2, linha_ponta: float) -> void:
	# o ferrao (recortado da cauda do sprite) crava no heroi vindo da esquerda, treme preso e sai
	var esc: float = anim.escala
	var fe := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = tam_px * 0.025 * esc * 1.3
	fq.center_offset = Vector3(-fq.size.x * 0.5 + 0.02 * esc, fq.size.y * (linha_ponta / tam_px.y - 0.5), 0)   # a agulha na origem
	fe.mesh = fq
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fm.albedo_texture = load(tex)
	fm.render_priority = 15
	fe.material_override = fm
	fe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(fe)
	fe.global_position = alvo + Vector3(-0.6 * esc, 0.15 * esc, 0.05)
	var ft := fe.create_tween()
	ft.tween_property(fe, "global_position", alvo + Vector3(0.12 * esc, 0, 0.05), 0.06).set_ease(Tween.EASE_IN)
	for i in 4:
		ft.tween_property(fe, "rotation:z", (0.06 if i % 2 == 0 else -0.06), 0.04)
	ft.tween_interval(0.12)
	ft.tween_property(fe, "global_position", alvo + Vector3(-0.7 * esc, 0.2 * esc, 0.05), 0.1).set_ease(Tween.EASE_IN)
	ft.parallel().tween_property(fm, "albedo_color:a", 0.0, 0.1)
	ft.tween_callback(fe.queue_free)

# Escorpiao Cristalino (Guerreiro, Terra, guarda a geoda): a cauda brilha e ferroa com a estrela roxa
# (quadro 7, ja no sprite) e, so em cima do heroi e centralizado nele: o ferrao de cristal recortado da
# cauda do sprite crava no heroi; estrela de cristal em pixel art (roxa, pontas finas), cacos de cristal
# roxo 3D, brilhinhos em pixel art, pausa e tremor mais fortes (ele e mais pesado).
func _ataque_escorpiao_cristal(d: Dictionary) -> void:
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	_ferroada(alvo, "res://assets/inimigos/escorpiao_cristal/escorpiao_cristal_ferrao.png", Vector2(19, 16), 12.5)
	get_tree().create_timer(0.06).timeout.connect(_ferroada_cristal.bind(alvo, heroi))

func _ferroada_cristal(alvo: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	_estrela_pow(alvo + Vector3(0.05 * esc, 0, 0.1), 1.2 * esc, {
		"n_pontas": 6.0, "agudo": 8.0,
		"c0": Vector3(0.17, 0.1, 0.32), "c1": Vector3(0.38, 0.25, 0.66),
		"c2": Vector3(0.72, 0.47, 0.86), "c3": Vector3(0.96, 0.96, 0.99)})
	_vidro_3d(alvo, 12, 4.5, Color(0.72, 0.47, 0.86, 0.75), Color(0.35, 0.15, 0.5))
	var br := _particulas_fogo("Brasas")
	br.mesh.material.albedo_texture = _tex_gota("brilho_cristal", "#f5f4fd", "#e5bff0", "#b879dc", "#6240a8")
	cena.add_child(br)
	br.global_position = alvo
	br.one_shot = true
	br.explosiveness = 1.0
	br.amount = 12
	br.lifetime = 0.5
	br.direction = Vector3(0, 1, 0)
	br.spread = 90.0
	br.initial_velocity_min = 1.5 * esc
	br.initial_velocity_max = 3.0 * esc
	br.gravity = Vector3(0, -4.0, 0)
	br.emitting = true
	get_tree().create_timer(0.8).timeout.connect(br.queue_free)
	_luz(alvo + Vector3(0, 0, 0.5), Color(0.85, 0.5, 1.0), 3.5, 3.0, 0.15)
	_hit_stop(0.07)
	anim.tremer(7, 10)
	_recuo_heroi(heroi, 0.35)

func _ataque_escorpiao(d: Dictionary) -> void:
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	if sh_choque == null:
		sh_choque = Shader.new()
		sh_choque.code = SH_CHOQUE
	_ferroada(alvo, "res://assets/inimigos/escorpiao/escorpiao_ferrao.png", Vector2(22, 13), 10.5)
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6) * esc
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_choque
	mt.set_shader_parameter("opac", 1.0)
	mt.set_shader_parameter("semente", randf() * 50.0)
	mt.render_priority = 14
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = alvo
	var tw := m.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 0.12)
	tw.tween_callback(m.queue_free)
	_faiscas(alvo + Vector3(0, 0, 0.1), Color(1.0, 0.85, 0.3), 14)
	get_tree().create_timer(0.2).timeout.connect(_faiscas.bind(alvo + Vector3(0, 0, 0.1), Color(1.0, 0.85, 0.3), 8))
	_luz(alvo + Vector3(0, 0, 0.5), Color(1.0, 0.85, 0.35), 3.0, 3.0, 0.5)
	# paralisia: o heroi treme travado no lugar
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		_tremer_no(sh as Node3D, 0.5, 0.025 * esc)
	_hit_stop(0.05)
	anim.tremer(3, 6)

func _tremer_no(no: Node3D, dur: float, forca: float) -> void:
	var base := no.position
	var tw := no.create_tween()
	var n := int(dur / 0.04)
	for i in n:
		tw.tween_property(no, "position", base + Vector3(randf_range(-forca, forca), randf_range(-forca, forca) * 0.5, 0), 0.04)
	tw.tween_property(no, "position", base, 0.04)

# Chefe dos Bandidos (miniboss, Guerreiro, sem elemento): super corte seco em 3D. No quadro do golpe (5)
# um talho reto (nucleo branco, brilho de aco) sai da espada dele e rasga de uma vez ate atravessar o
# heroi, e afina; quadro de impacto vermelho, faiscas, lascas de aco, poeira, tremor forte e empurrao.
# A HUD some durante o ataque.
# ataque forte (miniboss/chefe): os cards e a HUD somem para o foco ficar no golpe, e voltam depois
func _foco_miniboss(ligar: bool) -> void:
	anim.hud.foco_ult(ligar, -1, 0.2)
	for nome in ["TestadorInimigos", "TestadorEfeitos"]:
		var t := cena.get_node_or_null(nome)
		if t:
			for f in t.get_children():
				if f is CanvasLayer:
					f.visible = not ligar

func _ataque_bandido_chefe(d: Dictionary) -> void:
	# super corte seco em meia-lua de aco: nasce encaixado no arco do sprite (quadro 5), cresce ate a
	# ponta cair no heroi e continua, atravessando o heroi ate sair da tela (mesmo encaixe do capitao)
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	# borda de fora do arco do sprite: de cima (atras da cabeca) descendo pela frente ate a espada
	var w0: Vector3 = anim._ponto_quadro(spr, Vector2(202, 27))
	var w1: Vector3 = anim._ponto_quadro(spr, Vector2(234, 63))
	var w2: Vector3 = anim._ponto_quadro(spr, Vector2(231, 97))
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	var S := Vector2(w0.x, w0.y)
	var E := Vector2(w2.x, w2.y)
	var mira := alvo + Vector3(0, -0.1 * esc, 0)
	var cam := get_viewport().get_camera_3d()
	if cam:   # o arco fica no plano do chefe: mira no ponto desse plano que aparece sobre o heroi
		var orig := cam.global_position
		var dirr := (mira - orig).normalized()
		if absf(dirr.z) > 0.0001:
			mira = orig + dirr * ((w0.z + 0.05 - orig.z) / dirr.z)
	var H := Vector2(mira.x, mira.y)
	var c := _circulo_3p(S, Vector2(w1.x, w1.y), E)
	var cen := Vector2(c.x, c.y)
	var a0 := atan2(S.y - cen.y, S.x - cen.x)
	var ae := atan2(E.y - cen.y, E.x - cen.x)
	while ae > a0:
		ae -= TAU
	var k := (H - S).length() / (E - S).length()
	var giro := (H - S).angle() - (E - S).angle()
	while giro > PI:
		giro -= TAU
	while giro < -PI:
		giro += TAU
	# como no sprite: fina nas pontas, grossa no meio (uns 13 px)
	var larg := 13.0 * ps
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 48
	for i in n + 1:
		var t := float(i) / float(n)
		var ang := lerpf(a0, ae, t)
		var nor := Vector2(cos(ang), sin(ang))
		var fora := cen + nor * c.z - S
		var w := larg * pow(sin(PI * t), 0.8)
		var dentro := fora - nor * w
		st.set_uv(Vector2(t, 0.0))
		st.add_vertex(Vector3(fora.x, fora.y, 0))
		st.set_uv(Vector2(t, 1.0))
		st.add_vertex(Vector3(dentro.x, dentro.y, 0))
	if sh_meialua_agua == null:
		sh_meialua_agua = Shader.new()
		sh_meialua_agua.code = SH_MEIALUA_AGUA
	var no := MeshInstance3D.new()
	no.mesh = st.commit()
	var mt := ShaderMaterial.new()
	mt.shader = sh_meialua_agua
	mt.set_shader_parameter("prog", 0.0)
	mt.set_shader_parameter("fim", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.set_shader_parameter("cor_dentro", Vector3(0.5, 0.6, 0.85))   # aco (sem vermelho: ele fica no quadro de impacto)
	mt.render_priority = 14
	no.material_override = mt
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(no)
	no.global_position = Vector3(S.x, S.y, w0.z + 0.05)
	var tw := no.create_tween()
	# 1) acende em cima do arco do sprite, de cima para baixo
	tw.tween_property(mt, "shader_parameter/prog", 1.0, 0.06)
	# 2) cresce a partir do comeco do arco ate a ponta cair no heroi
	tw.tween_property(no, "scale", Vector3(k, k, 1.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(no, "rotation:z", giro, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_impacto_bandido_chefe.bind(alvo, heroi))
	# 3) continua: atravessa o heroi e sai pela borda da tela enquanto some
	tw.tween_property(no, "scale", Vector3(k * 1.6, k * 1.6, 1.0), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(no, "rotation:z", giro - 0.12, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mt, "shader_parameter/fim", 1.0, 0.38).set_delay(0.08).set_ease(Tween.EASE_IN)
	tw.tween_callback(no.queue_free)
	_luz(w1 + Vector3(0, 0, 0.5), Color(0.9, 0.95, 1.0), 3.0, 3.0, 0.12)

func _impacto_bandido_chefe(alvo: Vector3, heroi: String) -> void:
	_quadro_impacto("bandido_chefe", alvo)
	_faiscas(alvo + Vector3(0, 0, 0.3), Color(1.0, 0.92, 0.85), 24)
	_rangido_aco(alvo)
	get_tree().create_timer(0.06).timeout.connect(_rangido_aco.bind(alvo + Vector3(0, -0.15, 0)))
	_poeira_terra(alvo + Vector3(0, -0.85 * anim.escala, 0), 12, 2.5)
	_luz(alvo + Vector3(0, 0, 0.6), Color(1.0, 0.7, 0.65), 5.0, 3.5, 0.2)
	anim.tremer(8, 12)
	_recuo_heroi(heroi, 0.45)
	get_tree().create_timer(1.1).timeout.connect(_foco_miniboss.bind(false))

# Tritao Capitao (miniboss, Guerreiro, Agua): o corte em arco com rastro de agua (quadro 5, ja no sprite)
# vira um super corte de agua em 3D em meia-lua (a mesma silhueta do arco do sprite, bem maior): forma de
# cima para baixo e atravessa o heroi (fio branco por fora, agua azul por dentro), soltando esguichos de
# agua em pixel art pelo arco; no heroi,
# quadro de impacto azul-escuro e o impacto de agua pesado. A HUD some durante o ataque.
const SH_MEIALUA_AGUA := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float prog = 0.0;   // a ponta do corte: vai formando de cima para baixo
uniform float fim = 0.0;    // depois o rabo some atras dela
uniform float opac = 1.0;
uniform vec3 cor_dentro = vec3(0.25, 0.75, 1.6);   // agua (capitao) ou aco (chefe dos bandidos)
void fragment(){
	float t = UV.x;          // 0 no comeco do arco (alto, atras do capitao), 1 no fim (passando do heroi)
	float v = UV.y;          // 0 na borda de fora (o fio), 1 na de dentro
	if (t > prog || t < fim) discard;
	float ponta = smoothstep(prog, prog - 0.08, t);       // a ponta que avanca e mais forte
	float rabo = smoothstep(fim, fim + 0.25, t);
	vec3 agua = cor_dentro;
	vec3 c = mix(vec3(2.4, 2.8, 3.0), agua, smoothstep(0.08, 0.35, v));   // fio branco por fora
	float a = (1.0 - smoothstep(0.35, 1.0, v)) * opac * rabo;
	ALBEDO = c * (0.7 + 0.6 * (1.0 - ponta));
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
var sh_meialua_agua: Shader

func _malha_meialua(c: Vector2, rx: float, ry: float, a0: float, a1: float, larg: float) -> ArrayMesh:
	# fita em arco (meia-lua): grossa no meio, fina nas pontas; UV.x ao longo do arco, UV.y de fora para dentro
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 48
	for i in n + 1:
		var t := float(i) / float(n)
		var ang := lerpf(a0, a1, t)
		var fora := c + Vector2(cos(ang) * rx, sin(ang) * ry)
		var nor := Vector2(cos(ang) / rx, sin(ang) / ry).normalized()
		var w := larg * pow(sin(PI * t), 0.6)
		var dentro := fora - nor * w
		st.set_uv(Vector2(t, 0.0))
		st.add_vertex(Vector3(fora.x, fora.y, 0))
		st.set_uv(Vector2(t, 1.0))
		st.add_vertex(Vector3(dentro.x, dentro.y, 0))
	return st.commit()

func _circulo_3p(p1: Vector2, p2: Vector2, p3: Vector2) -> Vector3:
	# centro (x, y) e raio (z) do circulo que passa pelos tres pontos
	var dd := 2.0 * (p1.x * (p2.y - p3.y) + p2.x * (p3.y - p1.y) + p3.x * (p1.y - p2.y))
	var ux := (p1.length_squared() * (p2.y - p3.y) + p2.length_squared() * (p3.y - p1.y) + p3.length_squared() * (p1.y - p2.y)) / dd
	var uy := (p1.length_squared() * (p3.x - p2.x) + p2.length_squared() * (p1.x - p3.x) + p3.length_squared() * (p2.x - p1.x)) / dd
	return Vector3(ux, uy, (p1 - Vector2(ux, uy)).length())

func _ataque_capitao(d: Dictionary) -> void:
	# super corte de agua: a MESMA meia-lua do arco do sprite (quadro 5), encaixada nele no comeco e
	# esticada ate a ponta cair no heroi; forma de cima para baixo
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var heroi: String = d.get("heroi", "")
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2 * esc, 0.4))
	var w0: Vector3 = anim._ponto_quadro(spr, Vector2(117, 20))    # comeco do arco do sprite (borda de fora)
	var w1: Vector3 = anim._ponto_quadro(spr, Vector2(238, 34))    # meio
	var w2: Vector3 = anim._ponto_quadro(spr, Vector2(314, 92))    # ponta (na espada)
	var S := Vector2(w0.x, w0.y)
	var E := Vector2(w2.x, w2.y)
	# o arco fica no plano do capitao: mira no ponto desse plano que aparece na tela em cima do heroi
	# (o heroi esta em outra profundidade; mirar no x,y dele direto acertava o heroi da frente)
	var mira := alvo + Vector3(0, -0.1 * esc, 0)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var orig := cam.global_position
		var dirr := (mira - orig).normalized()
		var zp := w0.z + 0.05
		if absf(dirr.z) > 0.0001:
			mira = orig + dirr * ((zp - orig.z) / dirr.z)
	var H := Vector2(mira.x, mira.y)
	var c := _circulo_3p(S, Vector2(w1.x, w1.y), E)
	var cen := Vector2(c.x, c.y)
	var a0 := atan2(S.y - cen.y, S.x - cen.x)
	var ae := atan2(E.y - cen.y, E.x - cen.x)
	while ae > a0:
		ae -= TAU
	var a1 := ae   # a ponta e a espada (no fim, o heroi)
	# semelhanca: fixa o comeco (S) e leva a ponta do arco do sprite (E) ate o heroi (H)
	var k := (H - S).length() / (E - S).length()
	var giro := (H - S).angle() - (E - S).angle()
	# a meia-lua nasce encaixada no arco do sprite (mesmo tamanho e lugar) e cresce, girando no comeco
	# do arco, ate a ponta cair no heroi
	var larg := 0.75 * esc
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 56
	for i in n + 1:
		var t := float(i) / float(n)
		var ang := lerpf(a0, a1, t)
		var nor := Vector2(cos(ang), sin(ang))
		var fora := cen + nor * c.z - S
		# como o arco do sprite: fino no comeco, engrossa ate perto da ponta e fecha afiado na espada
		var w := larg * pow(t, 0.7) * (1.0 - smoothstep(0.82, 1.0, t))
		var dentro := fora - nor * w
		st.set_uv(Vector2(t, 0.0))
		st.add_vertex(Vector3(fora.x, fora.y, 0))
		st.set_uv(Vector2(t, 1.0))
		st.add_vertex(Vector3(dentro.x, dentro.y, 0))
	if sh_meialua_agua == null:
		sh_meialua_agua = Shader.new()
		sh_meialua_agua.code = SH_MEIALUA_AGUA
	var no := MeshInstance3D.new()
	no.mesh = st.commit()
	var mt := ShaderMaterial.new()
	mt.shader = sh_meialua_agua
	mt.set_shader_parameter("prog", 0.0)
	mt.set_shader_parameter("fim", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 14
	no.material_override = mt
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(no)
	no.global_position = Vector3(S.x, S.y, w0.z + 0.05)
	var tw := no.create_tween()
	# 1) acende em cima do arco do sprite, de cima para baixo
	tw.tween_property(mt, "shader_parameter/prog", 1.0, 0.06)
	# 2) cresce a partir do comeco do arco ate a ponta atravessar o heroi
	tw.tween_property(no, "scale", Vector3(k, k, 1.0), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(no, "rotation:z", giro, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_impacto_capitao.bind(alvo, heroi))
	# 3) o corte continua: atravessa o heroi e segue descendo ate passar dele (sem parar no impacto)
	var k2 := k * 1.6
	var giro2 := giro - 0.12   # segue na direcao do golpe, passando do heroi (sem cortar no chao)
	tw.tween_property(no, "scale", Vector3(k2, k2, 1.0), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(no, "rotation:z", giro2, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mt, "shader_parameter/fim", 1.0, 0.38).set_delay(0.08).set_ease(Tween.EASE_IN)
	tw.tween_callback(no.queue_free)
	var dur := 0.2
	# esguichos de agua em pixel art soltando do arco enquanto ele desce
	for i in 4:
		var t := 0.3 + 0.15 * i
		var ang := lerpf(a0, a1, t)
		var pf := cen + Vector2(cos(ang), sin(ang)) * c.z
		var p2 := S + ((pf - S) * k).rotated(giro)
		get_tree().create_timer(dur + 0.03 * i).timeout.connect(_respingo_agua.bind(Vector3(p2.x, p2.y, w0.z + 0.1), 0.15, 0.3, 8, 4.0, 60.0))   # quando o arco ja cresceu
	_luz(w1 + Vector3(0, 0, 0.5), Color(0.6, 0.85, 1.0), 3.0, 3.0, 0.12)

func _impacto_capitao(alvo: Vector3, heroi: String) -> void:
	_quadro_impacto("tritao_capitao", alvo)
	_impacto_agua(alvo, heroi, 1.4, false)   # sem pausa propria: o quadro de impacto ja congela
	_bolhas(alvo, 20, 0.4, 1.2)
	anim.tremer(8, 12)
	_recuo_heroi(heroi, 0.45)
	get_tree().create_timer(1.1).timeout.connect(_foco_miniboss.bind(false))

# ---------------------------------------------------------------- Matriarca Cristalina: Pincas
# Varrida da cauda de cristal: meia-lua roxa 3D encaixada no arco do sprite (quadro 7), cresce ate a
# ponta cair no heroi e continua ate sair da tela (mesmo encaixe do Chefe dos Bandidos e do Capitao).
func _ataque_matriarca(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var heroi: String = d.get("heroi", "")
	var esc: float = anim.escala
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, 0.6 * esc, 0.4))
	# borda de fora do arco do sprite: ponta de cima (atras da cauda), meio (a direita) e ponta de baixo
	_meialua_encaixada(spr, [Vector2(133, 5), Vector2(296, 120), Vector2(304, 222)], 32.0,
		Vector3(0.85, 0.3, 1.5), alvo, _impacto_matriarca.bind(alvo, heroi))
	if _matriarca_furiosa():
		# furia: um segundo arco (eco de cristal, mais largo) logo atras e espinhos brotando sob o heroi
		get_tree().create_timer(0.12).timeout.connect(_meialua_encaixada.bind(spr, [Vector2(125, 0), Vector2(306, 118), Vector2(314, 228)], 44.0,
			Vector3(1.2, 0.55, 1.8), alvo + Vector3(0.2, 0.1, 0), _eco_furia.bind(alvo, heroi)))

# meia-lua 3D encaixada no arco do sprite: pts = 3 pontos da borda de fora (pixels do quadro), larg_px =
# grossura maxima no sprite, cor_dentro = cor do miolo (o fio e branco). Cresce a partir do comeco do arco
# ate a ponta cair no alvo, chama impacto e continua atravessando ate sair da tela.
func _meialua_encaixada(spr: AnimatedSprite3D, pts: Array, larg_px: float, cor_dentro: Vector3, alvo: Vector3, impacto: Callable) -> void:
	var w0: Vector3 = anim._ponto_quadro(spr, pts[0])
	var w1: Vector3 = anim._ponto_quadro(spr, pts[1])
	var w2: Vector3 = anim._ponto_quadro(spr, pts[2])
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	var S := Vector2(w0.x, w0.y)
	var E := Vector2(w2.x, w2.y)
	var mira := alvo
	var cam := get_viewport().get_camera_3d()
	if cam:   # o arco fica no plano do atacante: mira no ponto desse plano que aparece sobre o alvo
		var orig := cam.global_position
		var dirr := (mira - orig).normalized()
		if absf(dirr.z) > 0.0001:
			mira = orig + dirr * ((w0.z + 0.05 - orig.z) / dirr.z)
	var H := Vector2(mira.x, mira.y)
	var c := _circulo_3p(S, Vector2(w1.x, w1.y), E)
	var cen := Vector2(c.x, c.y)
	var a0 := atan2(S.y - cen.y, S.x - cen.x)
	var ae := atan2(E.y - cen.y, E.x - cen.x)
	while ae > a0:
		ae -= TAU
	var k := (H - S).length() / (E - S).length()
	var giro := (H - S).angle() - (E - S).angle()
	while giro > PI:
		giro -= TAU
	while giro < -PI:
		giro += TAU
	var larg := larg_px * ps
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 56
	for i in n + 1:
		var t := float(i) / float(n)
		var ang := lerpf(a0, ae, t)
		var nor := Vector2(cos(ang), sin(ang))
		var fora := cen + nor * c.z - S
		# como o arco do sprite: fino em cima, engrossa e fecha afiado na ponta
		var w := larg * pow(t, 0.7) * (1.0 - smoothstep(0.85, 1.0, t))
		var dentro := fora - nor * w
		st.set_uv(Vector2(t, 0.0))
		st.add_vertex(Vector3(fora.x, fora.y, 0))
		st.set_uv(Vector2(t, 1.0))
		st.add_vertex(Vector3(dentro.x, dentro.y, 0))
	if sh_meialua_agua == null:
		sh_meialua_agua = Shader.new()
		sh_meialua_agua.code = SH_MEIALUA_AGUA
	var no := MeshInstance3D.new()
	no.mesh = st.commit()
	var mt := ShaderMaterial.new()
	mt.shader = sh_meialua_agua
	mt.set_shader_parameter("prog", 0.0)
	mt.set_shader_parameter("fim", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.set_shader_parameter("cor_dentro", cor_dentro)
	mt.render_priority = 14
	no.material_override = mt
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(no)
	no.global_position = Vector3(S.x, S.y, w0.z + 0.05)
	var tw := no.create_tween()
	tw.tween_property(mt, "shader_parameter/prog", 1.0, 0.06)
	tw.tween_property(no, "scale", Vector3(k, k, 1.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(no, "rotation:z", giro, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(impacto)
	tw.tween_property(no, "scale", Vector3(k * 1.6, k * 1.6, 1.0), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(no, "rotation:z", giro - 0.12, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mt, "shader_parameter/fim", 1.0, 0.38).set_delay(0.08).set_ease(Tween.EASE_IN)
	tw.tween_callback(no.queue_free)
	_luz(w1 + Vector3(0, 0, 0.5), Color(cor_dentro.x, cor_dentro.y, cor_dentro.z).clamp(), 3.0, 3.0, 0.12)

# ---------------------------------------------------------------- Matriarca Cristalina: Ferroada
# A cauda chicoteia (quadro 10) e o ferrao de cristal (recortado do sprite) dispara da ponta da cauda
# ate o heroi deixando um rastro roxo, crava, treme preso e quebra em cristal. Paralisia: o heroi fica
# travado, tremendo, com faiscas lilas.
func _ferroada_matriarca(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var heroi: String = d.get("heroi", "")
	var esc: float = anim.escala
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, 0.6 * esc, 0.4))
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	var de: Vector3 = anim._ponto_quadro(spr, Vector2(298, 112)) + Vector3(0, 0, 0.3)   # ferrao na ponta da cauda
	var dir := alvo - de
	var ang := atan2(dir.y, dir.x)
	# rastro: brilho roxo largo + nucleo branco, da cauda ao heroi
	var comp := Vector2(dir.x, dir.y).length()
	var rastro := Node3D.new()
	cena.add_child(rastro)
	rastro.global_position = de
	rastro.rotation.z = ang
	if _tex_corte == null:
		_corte_longo(Vector3(0, -50, 0), 1.0)   # so para criar a textura
	for camada in [[0.5 * esc, Color(1.6, 0.6, 2.4, 0.75)], [0.12 * esc, Color(3.0, 2.6, 3.2, 1.0)]]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(comp, camada[0])
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.no_depth_test = true
		mt.albedo_texture = _tex_corte
		mt.albedo_color = camada[1]
		q.material = mt
		m.mesh = q
		m.position.x = comp * 0.5
		rastro.add_child(m)
	rastro.scale = Vector3(0.02, 1, 1)
	var tr := rastro.create_tween()
	tr.tween_property(rastro, "scale", Vector3.ONE, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tr.tween_interval(0.12)
	tr.tween_property(rastro, "scale", Vector3(1, 0.05, 1), 0.2).set_ease(Tween.EASE_IN)
	tr.tween_callback(rastro.queue_free)
	# o ferrao (pixel art do sprite, um pouco maior) voa e crava
	var tam := Vector2(35, 18)
	var fe := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = tam * ps * 1.5
	fq.center_offset = Vector3(-fq.size.x * 0.5, fq.size.y * (0.5 - 7.5 / tam.y), 0)   # a ponta na origem
	fe.mesh = fq
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fm.albedo_texture = load("res://assets/inimigos/matriarca_cristalina/matriarca_ferrao.png")
	fm.albedo_color = Color(1.3, 1.1, 1.4)
	fm.no_depth_test = true
	fm.render_priority = 16
	fe.material_override = fm
	fe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(fe)
	fe.global_position = de
	fe.rotation.z = ang
	var ft := fe.create_tween()
	ft.tween_property(fe, "global_position", alvo + dir.normalized() * 0.15 * esc, 0.08).set_ease(Tween.EASE_IN)
	ft.tween_callback(_cravada_matriarca.bind(alvo, heroi))
	for i in 6:
		ft.tween_property(fe, "rotation:z", ang + (0.07 if i % 2 == 0 else -0.07), 0.04)
	ft.tween_interval(0.15)
	ft.tween_property(fm, "albedo_color:a", 0.0, 0.15)
	ft.tween_callback(fe.queue_free)

func _cravada_matriarca(alvo: Vector3, heroi: String) -> void:
	var esc: float = anim.escala
	if _matriarca_furiosa():
		# furia: o veneno de cristal cresce em volta do heroi, um anel de espinhos que prende e estoura
		_espinhos_em_volta(heroi, alvo, 6)
	_quadro_impacto("matriarca_cristalina", alvo)
	_estrela_pow(alvo + Vector3(0, 0, 0.15), 2.2 * esc, {
		"n_pontas": 6.0, "agudo": 8.0,
		"c0": Vector3(0.17, 0.1, 0.32), "c1": Vector3(0.45, 0.25, 0.7),
		"c2": Vector3(0.8, 0.5, 0.95), "c3": Vector3(0.98, 0.95, 1.0)})
	_vidro_3d(alvo + Vector3(0, 0, 0.3), 45, 5.5, Color(0.8, 0.45, 1.0, 0.85), Color(0.5, 0.15, 0.75))
	_faiscas(alvo + Vector3(0, 0, 0.3), Color(0.9, 0.7, 1.0), 20)
	_luz(alvo + Vector3(0, 0, 0.8), Color(0.75, 0.45, 1.0), 9.0, 5.0, 0.3)
	anim.tremer(8, 12)
	# paralisia: travado, tremendo, com faiscas lilas por um tempo
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		_tremer_no(sh as Node3D, 0.9, 0.03 * esc)
	for i in 3:
		get_tree().create_timer(0.25 + 0.25 * i).timeout.connect(_faiscas.bind(alvo + Vector3(0, 0, 0.2), Color(0.85, 0.6, 1.0), 8))
	get_tree().create_timer(1.2).timeout.connect(_foco_miniboss.bind(false))

# ---------------------------------------------------------------- Matriarca Cristalina: Teia (rede)
# Habilidade de atraso (sem impacto). A rede sai da boca no MESMO formato do leque do sprite (quadros 9
# a 16): um cone de malha de teia preso na boca, que abre como no sprite e se estica ate o heroi; a ponta
# fecha em volta dele como um saco. O heroi fica preso e lento; depois a rede rasga em fiapos.
const SH_REDE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float comp = 8.0;       // da boca ate o heroi (m)
uniform float larg = 1.2;       // abertura maxima do leque (m)
uniform float k_abre = 1.8;     // quao rapido abre perto da boca (como o leque do sprite)
uniform float prog = 0.0;       // ate onde a rede ja chegou (0 boca, 1 heroi)
uniform float fechar = 0.0;     // a ponta fecha em volta do heroi
uniform float raio = 0.4;
uniform float opac = 1.0;
uniform float malhas = 26.0;
varying float u;
void vertex(){
	u = UV.x;
	float v = UV.y - 0.5;
	float d = u * comp;
	float w = larg * (1.0 - exp(-d / k_abre));
	// ponta: fecha num saco em volta do heroi (os ultimos ~18%)
	float t = smoothstep(0.82, 1.0, u) * fechar;
	float ang = v * 6.2;
	vec3 aberta = vec3(d, v * w, sin(u * 18.0 + TIME * 10.0) * 0.05 * w);
	vec3 saco = vec3(d, sin(ang) * raio * 0.95, cos(ang) * raio);
	VERTEX = mix(aberta, saco, t);
	VERTEX.y += sin(TIME * 16.0 + u * 30.0) * 0.008 * fechar;
}
float hash(float n){ return fract(sin(n * 91.345) * 47453.17); }
void fragment(){
	if (u > prog) discard;
	// mesma seda do leque do sprite: fios retos saindo da boca, paleta e sombreado do sprite
	vec3 c_luz = vec3(0.941, 0.929, 0.965);    // #f0edf6
	vec3 c_med = vec3(0.875, 0.843, 0.898);    // #dfd7e5
	vec3 c_esc = vec3(0.788, 0.776, 0.820);    // #c9c6d1
	vec3 c_som = vec3(0.620, 0.604, 0.698);    // #9e9ab2
	vec3 c_fun = vec3(0.30, 0.25, 0.42);       // vao escuro entre os fios
	float px = floor(UV.x * 220.0);
	float py = floor(UV.y * 34.0);
	float fio_id = py;
	float h = hash(fio_id * 7.1 + floor(px / 18.0) * 0.37);
	vec3 cor = h < 0.45 ? c_luz : (h < 0.75 ? c_med : c_esc);
	// linhas de sombra entre os fios (como no sprite), mais frequentes para baixo
	float sombra_fio = step(0.82 - 0.25 * UV.y, hash(fio_id * 3.3 + floor(px / 9.0)));
	cor = mix(cor, c_som, sombra_fio);
	// sombreado: luz vindo de cima, metade de baixo mais escura, borda de baixo bem escura
	float luz = 1.08 - 0.32 * UV.y;
	cor *= luz;
	cor = mix(cor, c_som * 0.8, smoothstep(0.86, 0.97, UV.y));
	// brilho que corre da boca para a ponta, so no lado de cima (reflexo de cristal)
	float reflexo = smoothstep(0.08, 0.0, abs(fract(u * 2.5 - TIME * 1.6) - 0.5) - 0.02) * (1.0 - UV.y);
	cor += vec3(0.25, 0.18, 0.35) * reflexo;
	// longe da boca a folha de seda vira rede: abre buracos em losango (a malha que prende)
	vec2 uv = floor(UV * vec2(220.0, 34.0)) / vec2(220.0, 34.0);
	vec2 g = vec2(uv.x * malhas + uv.y * 4.0, uv.x * malhas - uv.y * 4.0);
	vec2 f = abs(fract(g) - 0.5);
	float malha = max(step(0.38, max(f.x, f.y)), step(0.46, abs(uv.y - 0.5)));
	float abre = smoothstep(0.22, 0.45, u);
	if (malha < 0.5 && hash(px * 0.13 + py * 7.7) < abre) {
		// buraco: deixa ver o fundo, com um contorno escuro fino na borda do buraco
		discard;
	}
	cor = mix(cor, c_fun, (1.0 - malha) * (1.0 - abre) * 0.15);
	ALBEDO = pow(max(cor, vec3(0.0)), vec3(2.2));
	ALPHA = opac;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
var sh_rede: Shader

func _teia_matriarca(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var heroi: String = d.get("heroi", "")
	var esc: float = anim.escala
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, 0.6 * esc, 0.4))
	var boca: Vector3 = anim._ponto_quadro(spr, Vector2(238, 114)) + Vector3(0, 0, 0.3)   # ponta do leque de teia
	var mira := alvo
	var cam := get_viewport().get_camera_3d()
	if cam:   # a rede fica no plano da boca: mira no ponto desse plano que aparece sobre o heroi
		var dirr := (alvo - cam.global_position).normalized()
		if absf(dirr.z) > 0.0001:
			mira = cam.global_position + dirr * ((boca.z - cam.global_position.z) / dirr.z)
	var dir := mira - boca
	var comp := Vector2(dir.x, dir.y).length()
	if sh_rede == null:
		sh_rede = Shader.new()
		sh_rede.code = SH_REDE
	# malha: faixa comprida (u ao longo, v na largura), desenhada pelo shader
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(1, 1)
	pm.subdivide_width = 64
	pm.subdivide_depth = 16
	var rede := MeshInstance3D.new()
	rede.mesh = pm
	var rm := ShaderMaterial.new()
	rm.shader = sh_rede
	rm.set_shader_parameter("comp", comp)
	rm.set_shader_parameter("larg", 1.8 * esc)
	rm.set_shader_parameter("k_abre", 1.8 * esc * 1.6)
	rm.set_shader_parameter("prog", 0.0)
	rm.set_shader_parameter("fechar", 0.0)
	rm.set_shader_parameter("raio", 0.42 * esc)
	rm.set_shader_parameter("opac", 1.0)
	rm.render_priority = 15   # por cima do heroi (o saco fecha na frente dele)
	rede.material_override = rm
	rede.extra_cull_margin = 16.0
	rede.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(rede)
	rede.global_position = boca
	rede.rotation.z = atan2(dir.y, dir.x)
	# sombra da rede no chao, acompanhando ela
	var sombra := _sombra_chao(Vector3(boca.x, 0.02, boca.z), Vector3(alvo.x, 0.02, alvo.z), 1.4 * esc)
	var ts := sombra.create_tween()
	ts.tween_method(_sombra_cresce.bind(sombra, Vector3(boca.x, 0.02, boca.z), Vector3(alvo.x, 0.02, alvo.z)), 0.0, 1.0, 0.24)
	ts.tween_interval(0.4)
	ts.tween_property(sombra.material_override, "albedo_color:a", 0.0, 0.2)
	ts.tween_callback(sombra.queue_free)
	var tr := rede.create_tween()
	# sai da boca e se estica ate o heroi
	tr.tween_property(rm, "shader_parameter/prog", 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# a ponta fecha em volta dele
	tr.tween_callback(_teia_gruda.bind(alvo, heroi, rede))
	tr.tween_property(rm, "shader_parameter/fechar", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# a rede vira casulo: os fios enrolam o heroi de baixo para cima e a rede some
	tr.tween_callback(_casulo.bind(alvo, esc))
	if _matriarca_furiosa():
		tr.tween_callback(_casulo_cristal.bind(alvo, esc))
	tr.tween_interval(0.2)
	tr.tween_property(rm, "shader_parameter/opac", 0.0, 0.01)
	tr.tween_callback(rede.queue_free)

# casulo de teia em volta do heroi: elipsoide de seda em pixel art, fios em espiral enrolando de baixo
# para cima, brilho roxo de cristal correndo; fica enquanto ele esta preso e depois rasga em fiapos
const SH_CASULO := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float enrola = 0.0;     // 0 = nada, 1 = casulo inteiro (sobe de baixo para cima)
uniform float opac = 1.0;
uniform float rasga = 0.0;      // abre rachaduras antes de soltar
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex(){
	VERTEX.x += sin(VERTEX.y * 18.0 + TIME * 12.0) * 0.006;   // tremendo, com o heroi preso dentro
}
void fragment(){
	vec2 uv = floor(UV * vec2(64.0, 48.0)) / vec2(64.0, 48.0);   // pixel art
	float altura = 1.0 - uv.y;                                     // 0 embaixo, 1 em cima
	if (altura > enrola * 1.05) discard;
	// fios em espiral, dois sentidos, com falhas
	float s1 = abs(fract(uv.x * 6.0 + uv.y * 11.0) - 0.5);
	float s2 = abs(fract(uv.x * 5.0 - uv.y * 8.0) - 0.5);
	float fio = 1.0 - max(step(0.34, s1), step(0.40, s2));   // 0 nas linhas de sombra entre as voltas de fio
	float seda = 0.55 + 0.45 * hash(floor(uv * vec2(64.0, 48.0)));
	float a = 1.0;
	// rachaduras quando rasga
	if (rasga > 0.0 && hash(floor(uv * vec2(16.0, 12.0))) < rasga) discard;
	// paleta da seda do sprite; luz de cima/esquerda, sombra embaixo/direita
	vec3 c_luz = vec3(0.941, 0.929, 0.965);
	vec3 c_med = vec3(0.875, 0.843, 0.898);
	vec3 c_esc = vec3(0.788, 0.776, 0.820);
	vec3 c_som = vec3(0.620, 0.604, 0.698);
	vec3 cor = fio > 0.5 ? (seda > 0.6 ? c_luz : c_med) : (seda > 0.6 ? c_esc : c_som);
	vec3 n = normalize(NORMAL);
	float luz = clamp(0.5 + 0.5 * (-n.x * 0.55 + n.y * 0.85), 0.0, 1.0);
	// sombreado em degraus (pixel art): 3 tons de luz
	luz = luz > 0.62 ? 1.0 : (luz > 0.36 ? 0.74 : 0.5);
	cor *= luz;
	cor = mix(cor, c_som * 0.75, smoothstep(0.25, 0.0, altura) * 0.8);
	cor += vec3(0.2, 0.14, 0.3) * fio * (0.5 + 0.5 * sin(uv.y * 20.0 - TIME * 5.0)) * 0.4;
	cor += vec3(0.25, 0.2, 0.3) * smoothstep(0.9, 1.0, altura / max(enrola, 0.001));
	// contorno escuro na silhueta (como o contorno do pixel art)
	float borda = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	cor = mix(cor, vec3(0.30, 0.25, 0.42), step(0.72, borda));
	ALBEDO = pow(max(cor, vec3(0.0)), vec3(2.2));   // paleta pensada em sRGB: converte para linear (senao estoura em branco)
	ALPHA = clamp(a * opac, 0.0, 1.0);
}
"""
var sh_casulo: Shader

# sombra macia no chao (faixa de a ate b, com largura), para os efeitos de teia terem peso
var _tex_sombra: GradientTexture2D
# Matriarca Cristalina · Invocar filhotes (sem dano, HUD fica). O bulbo de cristal na ponta da cauda
# e o ovo: enquanto ela ergue as pincas ele acende e pulsa como um coracao (cada vez mais rapido),
# puxando faiscas lilas para dentro. No quadro 13 ele estoura num clarao: um feixe de luz sobe ao teto
# (o chamado) e um anel de luz se abre no ar. Os filhotes descem do teto em fios de seda acesos, com um
# brilho de cristal no alto e faiscas caindo pelo fio; ao tocar o chao estalam cacos de cristal, poeira
# lilas e um lampejo, e a aranha se achata e volta (aterrissagem com peso).
const BULBO_INVOCAR := [Vector2(102, 34), Vector2(103, 38), Vector2(86, 38), Vector2(88, 39), Vector2(86, 38),
	Vector2(86, 38), Vector2(85, 38), Vector2(85, 38), Vector2(85, 38), Vector2(83, 38), Vector2(85, 38),
	Vector2(84, 37), Vector2(89, 38), Vector2(97, 36), Vector2(95, 34), Vector2(96, 34), Vector2(96, 34),
	Vector2(96, 34), Vector2(95, 35), Vector2(95, 35), Vector2(96, 34), Vector2(99, 34), Vector2(99, 33)]
const LILAS := Color(0.78, 0.45, 1.0)
var _bulbo: Dictionary = {}

func _mat_brilho(cor: Color, tex: Texture2D) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.no_depth_test = true
	mt.render_priority = 12
	mt.albedo_texture = tex
	mt.albedo_color = cor
	return mt

func _invocar_carga(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	var raiz := Node3D.new()
	cena.add_child(raiz)
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.18, Color(1, 0.85, 1, 0.9)], [0.5, Color(1, 1, 1, 0.25)], [1.0, Color(1, 1, 1, 0)]])
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(120, 120) * ps
	q.material = _mat_brilho(Color(LILAS, 0.0), tex)
	halo.mesh = q
	raiz.add_child(halo)
	var nucleo := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(26, 26) * ps
	q2.material = _mat_brilho(Color(1.6, 1.3, 1.8, 0.0), tex)
	nucleo.mesh = q2
	raiz.add_child(nucleo)
	var luz := OmniLight3D.new()
	luz.light_color = LILAS
	luz.light_energy = 0.0
	luz.omni_range = 5.0
	raiz.add_child(luz)
	# faiscas sugadas para dentro do bulbo
	var pt := CPUParticles3D.new()
	pt.amount = 40
	pt.lifetime = 0.55
	pt.local_coords = true
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	pt.emission_sphere_radius = 70 * ps
	pt.spread = 0.0
	pt.gravity = Vector3.ZERO
	pt.radial_accel_min = -150 * ps / 0.3
	pt.radial_accel_max = -110 * ps / 0.3
	pt.mesh = _quad_brilho(0.16)
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.1
	var gr := Gradient.new()
	gr.set_color(0, Color(LILAS, 0.0))
	gr.add_point(0.3, Color(1.0, 0.8, 1.0, 1.0))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	pt.color_ramp = gr
	raiz.add_child(pt)
	pt.emitting = true
	_bulbo = {"raiz": raiz, "halo": halo, "nucleo": nucleo, "luz": luz, "pt": pt, "spr": spr, "fase": 0.0, "estouro": 0.0}
	var imp: int = int(spr.sprite_frames.get_meta("impacto_invocar", 13))
	var t := 0.0
	while is_inside_tree() and is_instance_valid(raiz) and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "invocar":
		var dt := get_process_delta_time()
		t += dt
		var f := spr.frame
		var px: Vector2 = BULBO_INVOCAR[mini(f, BULBO_INVOCAR.size() - 1)]
		raiz.global_position = anim._ponto_quadro(spr, px) + Vector3(0, 0, 0.25)
		# batimento: acelera ate o chamado, depois so brilha e apaga
		var carga := clampf(float(f) / float(imp), 0.0, 1.0)
		var bpm := lerpf(1.4, 5.5, carga * carga)
		_bulbo.fase += dt * bpm
		var bat := pow(maxf(0.0, sin(_bulbo.fase * TAU)), 6.0)
		var depois := f >= imp
		var forca := (0.35 + 0.65 * carga) if not depois else maxf(0.0, 1.0 - (f - imp) / 6.0) * 0.8
		var e: float = _bulbo.estouro
		halo.scale = Vector3.ONE * (0.75 + 0.35 * carga + 0.3 * bat + 1.6 * e)
		nucleo.scale = Vector3.ONE * (0.8 + 0.5 * bat + 1.2 * e)
		(q.material as StandardMaterial3D).albedo_color.a = clampf(forca * (0.75 + 0.25 * bat) + e, 0.0, 1.0)
		(q2.material as StandardMaterial3D).albedo_color.a = clampf(forca * (0.4 + 0.6 * bat) + e, 0.0, 1.0)
		luz.light_energy = 3.0 * forca * (0.6 + 0.4 * bat) + 8.0 * e
		pt.emitting = not depois
		_bulbo.estouro = maxf(0.0, e - dt * 2.5)
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if is_instance_valid(raiz):
		var tw := raiz.create_tween()
		tw.tween_property(raiz, "scale", Vector3.ONE * 0.01, 0.25)
		tw.tween_callback(raiz.queue_free)

func _invocar_chamado(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	var f := spr.frame
	var c: Vector3 = anim._ponto_quadro(spr, BULBO_INVOCAR[mini(f, BULBO_INVOCAR.size() - 1)]) + Vector3(0, 0, 0.25)
	if not _bulbo.is_empty():
		_bulbo.estouro = 1.0
	# feixe: o chamado sobe ao teto
	var lin := GradientTexture2D.new()
	lin.width = 64
	lin.height = 4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.5, 0.65, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	lin.gradient = g
	for camada in [[34.0, Color(1.4, 0.6, 2.2, 0.9)], [9.0, Color(2.6, 2.3, 3.0, 1.0)]]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(camada[0] * ps, 14.0)
		q.material = _mat_brilho(camada[1], lin)
		m.mesh = q
		cena.add_child(m)
		m.global_position = c + Vector3(0, 7.0, 0)
		m.scale = Vector3(0.2, 0.05, 1)
		var tw := m.create_tween()
		tw.tween_property(m, "scale", Vector3(1.0, 1.0, 1), 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(m, "global_position:y", c.y + 7.0, 0.09)
		tw.tween_interval(0.12)
		tw.tween_property(m, "scale:x", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(q.material, "albedo_color:a", 0.0, 0.45)
		tw.tween_callback(m.queue_free)
	# anel de luz no ar, de frente para a camera
	var anel_tex := _textura_radial([[0.0, Color(1, 1, 1, 0)], [0.78, Color(1, 1, 1, 0)], [0.88, Color(1, 1, 1, 1)], [0.93, Color(1, 1, 1, 0.3)], [1.0, Color(1, 1, 1, 0)]])
	for i in 2:
		var a := MeshInstance3D.new()
		var qa := QuadMesh.new()
		qa.size = Vector2(1, 1) * 150 * ps
		qa.material = _mat_brilho(Color(1.5, 0.8, 2.2, 0.95) if i == 0 else Color(2.2, 2.0, 2.6, 0.8), anel_tex)
		a.mesh = qa
		cena.add_child(a)
		a.global_position = c
		a.scale = Vector3.ONE * 0.08
		var tw := a.create_tween()
		tw.tween_interval(0.07 * i)
		tw.tween_property(a, "scale", Vector3.ONE * (1.0 - 0.3 * i), 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(qa.material, "albedo_color:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(a.queue_free)
	_faiscas(c, Color(1.0, 0.75, 1.0), 26)
	_luz(c, LILAS, 9.0, 9.0, 0.6)
	_clarao(Color(0.75, 0.45, 1.0), 0.28, 0.35)
	anim.tremer(3, 10)
	# os filhotes que comecam a descer ganham fio aceso e aterrissagem
	for i in 4:
		await get_tree().process_frame
		for r in cena.get_tree().current_scene.find_children("AranhaReforco*", "", true, false):
			if r is Node3D and r.visible and not r.has_meta("fx_invocar"):
				r.set_meta("fx_invocar", true)
				_filhote_desce(r)

func _filhote_desce(r: Node3D) -> void:
	var fio: Node3D = r.get_node_or_null("Fio")
	var aranha: Node3D = r.get_node_or_null("Aranha")
	if aranha == null:
		return
	# brilho de cristal no teto, onde o fio nasce
	var teto: float = r.get("altura_teto") if r.get("altura_teto") != null else 7.0
	var topo := r.global_position + Vector3(0, minf(teto, 6.2), 0.2)
	var estrela := MeshInstance3D.new()
	var qe := QuadMesh.new()
	qe.size = Vector2(1.4, 1.4)
	_quad_brilho(0.1)   # garante a textura de brilho
	qe.material = _mat_brilho(Color(2.0, 1.4, 2.6, 1.0), _tex_brilho)
	estrela.mesh = qe
	cena.add_child(estrela)
	estrela.global_position = topo
	var twe := estrela.create_tween()
	twe.tween_property(estrela, "scale", Vector3.ONE * 1.6, 0.12).from(Vector3.ONE * 0.1)
	twe.tween_property(estrela, "scale", Vector3.ONE * 0.01, 0.35)
	twe.tween_callback(estrela.queue_free)
	# fio de seda aceso: uma faixa de luz que acompanha o fio (filha dele, estica junto)
	if fio:
		var lin := GradientTexture2D.new()
		lin.width = 32
		lin.height = 4
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		lin.gradient = g
		# o fio de seda de verdade (presa na teia): linha solida cor de seda + brilho lilas em volta
		for camada in [[0.32, Color(0.9, 0.55, 1.3, 0.45), true], [0.07, Color(0.94, 0.91, 0.97, 1.0), false]]:
			var luzfio := MeshInstance3D.new()
			var qf := QuadMesh.new()
			qf.size = Vector2(camada[0], 1.0)
			var mt := _mat_brilho(camada[1], lin)
			if not camada[2]:
				mt.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
				mt.albedo_texture = null
			qf.material = mt
			luzfio.mesh = qf
			fio.add_child(luzfio)
			luzfio.position = Vector3(0, 0, 0.05)
	# faiscas caindo pelo fio, deixadas pela aranha
	var pt := CPUParticles3D.new()
	pt.amount = 36
	pt.lifetime = 0.7
	pt.local_coords = false
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pt.emission_sphere_radius = 0.25
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 30.0
	pt.initial_velocity_min = 0.2
	pt.initial_velocity_max = 0.8
	pt.gravity = Vector3(0, -1.5, 0)
	pt.mesh = _quad_brilho(0.12)
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.2
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 0.9, 1, 1))
	gr.set_color(gr.get_point_count() - 1, Color(LILAS, 0.0))
	pt.color_ramp = gr
	aranha.add_child(pt)
	pt.position = Vector3(0, 0.35, 0.1)
	pt.emitting = true
	if r.has_signal("chegou"):
		r.chegou.connect(func(_slot): _filhote_pousa(r, aranha, pt), CONNECT_ONE_SHOT)

# escorpiao aliado saindo do chao (animacao emergir): o chao racha com luz lilas, terra e pedras voam,
# cacos de cristal e tremor; ao terminar, um lampejo
func filhote_emerge(pe: Vector3, em: AnimatedSprite3D) -> void:
	var c := pe + Vector3(0, 0.1, 0.3)
	_luz(c + Vector3(0, 0.5, 0.4), LILAS, 6.0, 5.0, 1.0)
	_poeira_terra(c, 14, 2.2)
	_pedras_3d(c + Vector3(0, 0.2, 0), 10, 4.0, 1.0)
	_vidro_3d(c + Vector3(0, 0.2, 0), 12, 3.6, Color(0.75, 0.5, 1.0, 0.75), Color(0.35, 0.12, 0.5))
	_faiscas(c + Vector3(0, 0.3, 0), Color(1.0, 0.75, 1.0), 16)
	anim.tremer(3, 14)
	if is_instance_valid(em):
		await em.animation_finished
		_poeira_terra(c, 8, 1.4)
		_faiscas(c + Vector3(0, 0.6, 0), Color(1.0, 0.8, 1.0), 10)
		_luz(c + Vector3(0, 0.8, 0.4), LILAS, 4.0, 4.0, 0.35)

func _filhote_pousa(r: Node3D, aranha: Node3D, pt: CPUParticles3D) -> void:
	if is_instance_valid(pt):
		pt.emitting = false
		get_tree().create_timer(0.8).timeout.connect(pt.queue_free)
	var pe := r.global_position + Vector3(0, 0.15, 0.3)
	_vidro_3d(pe + Vector3(0, 0.1, 0), 14, 3.2, Color(0.75, 0.5, 1.0, 0.75), Color(0.35, 0.12, 0.5))
	_faiscas(pe + Vector3(0, 0.3, 0), Color(1.0, 0.75, 1.0), 14)
	_poeira_terra(pe, 10, 1.6)
	_luz(pe + Vector3(0, 0.6, 0.4), LILAS, 5.0, 4.0, 0.4)
	anim.tremer(2, 6)
	if aranha is GeometryInstance3D or aranha is SpriteBase3D:
		var base: Vector3 = aranha.scale
		var tw := aranha.create_tween()
		tw.tween_property(aranha, "scale", Vector3(base.x * 1.18, base.y * 0.78, base.z), 0.06)
		tw.tween_property(aranha, "scale", Vector3(base.x * 0.94, base.y * 1.08, base.z), 0.1)
		tw.tween_property(aranha, "scale", base, 0.12)
	if aranha is SpriteBase3D:
		var s := aranha as SpriteBase3D
		var cor := s.modulate
		s.modulate = Color(1.8, 1.4, 2.1)
		s.create_tween().tween_property(s, "modulate", cor, 0.3)
	# fio aceso se apaga com o fio
	var fio := r.get_node_or_null("Fio")
	if fio:
		for c in fio.get_children():
			get_tree().create_timer(0.35).timeout.connect(c.queue_free)

# Matriarca Cristalina · Chuva de Cristais (golpe em area, todos os herois; ataque forte: HUD some).
# Carga (quadros 3-9, pincas erguidas): o chao treme cada vez mais, brilhos lilas pulsam sob os pes de
# cada heroi (o aviso) e lasquinhas de cristal flutuam do chao. Quadro 10 (crava as pincas no chao):
# quadro de impacto roxo, clarao, tremor forte; rachaduras lilas correm pelo chao das pincas ate cada
# heroi, com espinhos de cristal pipocando no caminho; embaixo de cada heroi explode um feixe de
# cristais 3D pontudos (transparentes, com brilho interno e contorno), cacos e faiscas, o heroi recua.
# Os cristais racham e estouram e uma chuva de cacos cai do alto sobre os herois.
const PINCAS_CHUVA := Vector2(250, 240)
func _mat_cristal(claro: bool) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(0.85, 0.65, 1.0, 0.8) if claro else Color(0.55, 0.3, 0.9, 0.82)
	mt.roughness = 0.08
	mt.metallic_specular = 1.0
	mt.emission_enabled = true
	mt.emission = Color(0.7, 0.35, 1.0) if claro else Color(0.42, 0.14, 0.78)
	mt.emission_energy_multiplier = 0.9 if claro else 0.55
	mt.rim_enabled = true
	mt.rim = 1.0
	mt.rim_tint = 0.3
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt

func _prisma_cristal(pai: Node3D, alto: float, raio: float, mt: Material) -> MeshInstance3D:
	var cr := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.height = alto
	cil.top_radius = 0.0
	cil.bottom_radius = raio
	cil.radial_segments = randi_range(4, 6)
	cil.rings = 1
	cr.mesh = cil
	cr.material_override = mt
	cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(cr)
	return cr

func _chuva_carga(d: Dictionary) -> void:
	_foco_miniboss(true)
	var spr: AnimatedSprite3D = d.spr
	_cena_chuva_inicio(spr)
	var pes: Array = []
	for id in ["caesar", "guinaven", "lucratis", "mikalel"]:
		var sh = anim._spr_alvo(id)
		if sh:
			pes.append((sh.get_parent() as Node3D).global_position)
	var avisos: Array = []
	for p in pes:
		var l := OmniLight3D.new()
		l.light_color = LILAS
		l.light_energy = 0.0
		l.omni_range = 2.2
		cena.add_child(l)
		l.global_position = (p as Vector3) + Vector3(0, 0.25, 0.4)
		avisos.append(l)
		# lasquinhas de cristal subindo do chao (o chao vai estourar ali)
		var pt := CPUParticles3D.new()
		pt.amount = 14
		pt.lifetime = 0.9
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		pt.emission_box_extents = Vector3(0.5, 0.02, 0.35)
		pt.direction = Vector3(0, 1, 0)
		pt.spread = 12.0
		pt.initial_velocity_min = 0.3
		pt.initial_velocity_max = 0.9
		pt.gravity = Vector3.ZERO
		pt.mesh = _quad_brilho(0.1)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 0.85, 1, 0))
		gr.add_point(0.3, Color(0.9, 0.6, 1.0, 1))
		gr.set_color(gr.get_point_count() - 1, Color(0.6, 0.3, 1.0, 0))
		pt.color_ramp = gr
		cena.add_child(pt)
		pt.global_position = (p as Vector3) + Vector3(0, 0.05, 0.3)
		pt.emitting = true
		avisos.append(pt)
	var imp: int = int(spr.sprite_frames.get_meta("impacto_chuva_cristais", 10))
	var t := 0.0
	var ultimo_tremor := -1
	var close_feito := false
	# o "inicio" chega antes da animacao trocar: espera ela comecar
	for _i in 30:
		if spr.animation == "chuva_cristais":
			break
		await get_tree().process_frame
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "chuva_cristais" and spr.frame < imp:
		_mirar_foco(spr.global_position + Vector3(0, 1.5, 0))
		if not close_feito and spr.frame >= 6:
			close_feito = true
			await _cena_chuva_close(spr)
		t += get_process_delta_time()
		var c := clampf(float(spr.frame) / float(imp), 0.0, 1.0)
		var bat := 0.5 + 0.5 * sin(t * lerpf(6.0, 22.0, c))
		for a in avisos:
			if a is OmniLight3D:
				a.light_energy = (0.4 + 2.6 * c) * bat
		if spr.frame >= 3 and spr.frame != ultimo_tremor:
			ultimo_tremor = spr.frame
			anim.tremer(1 + int(c * 3), 5)
		await get_tree().process_frame
	if not is_inside_tree():
		return
	for a in avisos:
		if a is CPUParticles3D:
			a.emitting = false
			get_tree().create_timer(1.0).timeout.connect(a.queue_free)
		else:
			a.queue_free()

func _chuva_cristais(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var origem: Vector3 = anim._ponto_quadro(spr, PINCAS_CHUVA)
	origem.y = 0.05
	_luz(origem + Vector3(0, 0.6, 0.5), LILAS, 10.0, 6.0, 0.4)
	_vidro_3d(origem + Vector3(0, 0.2, 0.3), 24, 4.5, Color(0.75, 0.5, 1.0, 0.8), Color(0.4, 0.12, 0.6))
	_poeira_terra(origem, 12, 2.4)
	anim.tremer(10, 16)
	_clarao(Color(0.75, 0.45, 1.0), 0.3, 0.25)
	# cutscene: lampejo roxo, linhas radiais saindo das pincas, tranco e congelada
	_grade_vazio(5)
	get_tree().create_timer(0.08).timeout.connect(_grade_vazio.bind(1))
	_linhas_radiais(origem + Vector3(0, 0.5, 0), Color(1.0, 0.85, 1.0, 0.9), Color(0.7, 0.25, 1.0, 0.8))
	_tranco_camera(1.0)
	_hit_stop(0.1)
	get_tree().create_timer(2.6).timeout.connect(_cena_chuva_fim)
	var herois: Array = d.get("herois", [])
	var pes: Array = d.get("pes", [])
	for i in pes.size():
		var p: Vector3 = pes[i]
		var id: String = herois[i] if i < herois.size() else ""
		_rachadura_ate(origem, p, 0.32)
		get_tree().create_timer(0.32).timeout.connect(_erupcao_cristais.bind(p, id, i == 0))

# ---- cutscene da Chuva de Cristais (a "ultimate" da Matriarca: mesmo peso das ultimates dos herois)
# faixas de cinema, cena roxa escurecida com a luz so nela, camera avancando devagar ate ela;
# no quadro 6 (pincas no alto) ela congela e um close do rosto dela atravessa a tela com a frase;
# a camera volta de uma vez para o plano aberto e ela crava as pincas no chao.
const FRASE_CHUVA := "— A Geoda não devolve o que engole."
var _cam_chuva := {}
func _cena_chuva_inicio(spr: AnimatedSprite3D) -> void:
	_faixas_cinema(true)
	_grade_vazio(1)
	var centro := spr.global_position
	_escurecer(true, centro)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# enquadra ela: a camera gira ate ela (o tremor da batalha usa h/v_offset, entao aqui e rotacao)
	var q0 := cam.quaternion
	var olhar := cam.global_transform.looking_at(centro + Vector3(0, 0.4, 0), Vector3.UP)
	var q1 := q0.slerp(olhar.basis.get_rotation_quaternion(), 0.85)
	_cam_chuva = {"fov": cam.fov, "q0": q0, "q1": q1}
	var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "fov", cam.fov * 0.72, 0.85)
	tw.tween_method(_girar_cam_chuva, 0.0, 1.0, 0.85)

func _girar_cam_chuva(v: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _cam_chuva.has("q0"):
		cam.quaternion = (_cam_chuva.q0 as Quaternion).slerp(_cam_chuva.q1, v)

func _cena_chuva_close(spr: AnimatedSprite3D) -> void:
	spr.pause()
	_grade_vazio(3)
	var hud = anim.hud
	var tam := get_viewport().get_visible_rect().size
	_camada_tela()
	_fechar_close()
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)
	close_no = Control.new()
	close_no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_no.size = tam
	camada.add_child(close_no)
	var alt := tam.y * 0.42
	var faixa := Control.new()
	faixa.clip_contents = true
	faixa.position = Vector2(0, tam.y * 0.5 - alt * 0.5)
	faixa.size = Vector2(tam.x, alt)
	close_no.add_child(faixa)
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.0, 0.09, 0.97)
	fundo.size = faixa.size
	faixa.add_child(fundo)
	var rosto := TextureRect.new()
	# rosto pintado (mesmo estilo dos closes dos herois), recortado da arte dela
	rosto.texture = load("res://assets/inimigos/matriarca_cristalina/corte_matriarca.png")
	rosto.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rosto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rosto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rosto.size = Vector2(tam.x * 1.15, alt * 1.15)
	rosto.position = Vector2(-tam.x * 0.075, -alt * 0.075)
	rosto.pivot_offset = rosto.size * 0.5
	rosto.modulate = Color(1.05, 0.95, 1.15)
	faixa.add_child(rosto)
	for y in [0.0, alt - 6.0]:
		var b := ColorRect.new()
		b.color = Color(0.78, 0.4, 1.0)
		b.position = Vector2(0, y)
		b.size = Vector2(tam.x, 6)
		faixa.add_child(b)
	var frase := Label.new()
	frase.text = FRASE_CHUVA
	frase.add_theme_font_override("font", hud.f_italico)
	frase.add_theme_font_size_override("font_size", 46)
	frase.add_theme_color_override("font_color", Color(0.96, 0.88, 1.0))
	frase.add_theme_color_override("font_outline_color", Color(0.06, 0.0, 0.1))
	frase.add_theme_constant_override("outline_size", 10)
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frase.size = Vector2(tam.x, 60)
	frase.position = Vector2(0, tam.y * 0.5 + alt * 0.5 + 24)
	frase.modulate.a = 0.0
	close_no.add_child(frase)
	# entra da esquerda (lado dela), aproxima devagar, a frase aparece, um brilho de cristal varre o rosto
	faixa.position.x = -tam.x
	var tw := close_no.create_tween()
	tw.tween_property(faixa, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rosto, "scale", Vector2(1.1, 1.1), 1.6)
	tw.parallel().tween_property(frase, "modulate:a", 1.0, 0.3).set_delay(0.25)
	var risco := ColorRect.new()
	risco.material = mat_add
	risco.color = Color(0.8, 0.45, 1.0, 0.75)
	risco.size = Vector2(tam.x * 0.08, alt)
	risco.position = Vector2(-tam.x * 0.1, 0)
	faixa.add_child(risco)
	tw.parallel().tween_property(risco, "position:x", tam.x * 1.05, 0.35).set_delay(1.0)
	anim.tremer(2, 30)
	await get_tree().create_timer(1.55).timeout
	# corte seco: o close some, a camera volta para o plano aberto e ela desce as pincas
	if close_no and is_instance_valid(close_no):
		var tf := close_no.create_tween()
		tf.tween_property(close_no, "modulate:a", 0.0, 0.12)
		tf.tween_callback(_fechar_close)
	_escurecer(false)
	_grade_vazio(1)
	var cam := get_viewport().get_camera_3d()
	if cam and not _cam_chuva.is_empty():
		var tw2 := cam.create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw2.tween_property(cam, "fov", _cam_chuva.fov, 0.22)
		tw2.tween_method(_girar_cam_chuva, 1.0, 0.0, 0.22)
	spr.play()

func _cena_chuva_fim() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _cam_chuva.has("q0"):
		cam.quaternion = _cam_chuva.q0
		cam.fov = _cam_chuva.fov
	_faixas_cinema(false)
	_grade(0)
	_foco_miniboss(false)
	_cam_chuva = {}

# Matriarca Cristalina · Fase 2 (furia, abaixo de 50% de HP): "a cristalizacao avanca; ela quebra os
# cristais da arena". Cutscene: HUD some, faixas de cinema, cena roxa, a caverna treme e solta poeira e
# pedrinhas do teto, a camera vai ate ela enquanto ela se transforma. No grito (quadro 8, boca em
# (195,88)) a camera volta de uma vez ao plano aberto: aneis de grito saindo da boca, linhas radiais,
# lampejo, tremor longo; os 2 cristais da arena (se ainda estiverem de pe) racham, piscam e explodem, e
# a energia deles voa em rastros lilas para dentro do corpo dela (ela pisca acesa); cristais caem do teto.
# Depois ela fica com uma aura de cristal (lascas lilas subindo do corpo) enquanto estiver furiosa.
const BOCA_FURIA := Vector2(195, 88)
const PEITO_FURIA := Vector2(190, 140)
var _auras_furia := {}

func _furia_inicio(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	_foco_miniboss(true)
	_faixas_cinema(true)
	_grade_vazio(1)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var q0 := cam.quaternion
		var olhar := cam.global_transform.looking_at(spr.global_position + Vector3(0, 0.4, 0), Vector3.UP)
		_cam_chuva = {"fov": cam.fov, "q0": q0, "q1": q0.slerp(olhar.basis.get_rotation_quaternion(), 0.85)}
		var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "fov", cam.fov * 0.75, 1.0)
		tw.tween_method(_girar_cam_chuva, 0.0, 1.0, 1.0)
	# a caverna treme cada vez mais e solta poeira e pedrinhas do teto
	for i in 6:
		get_tree().create_timer(0.15 * i).timeout.connect(anim.tremer.bind(1 + i / 2, 6))
	_poeira_teto(spr.global_position, 2.4)

func _poeira_teto(perto: Vector3, dur: float) -> void:
	var pt := CPUParticles3D.new()
	pt.emitting = false
	pt.amount = 40
	pt.lifetime = 1.4
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(9.0, 0.2, 3.0)
	pt.direction = Vector3(0, -1, 0)
	pt.spread = 5.0
	pt.initial_velocity_min = 1.0
	pt.initial_velocity_max = 2.5
	pt.gravity = Vector3(0, -9.0, 0)
	var bx := BoxMesh.new()
	bx.size = Vector3(0.06, 0.06, 0.06)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color("#6a5a6e")
	bx.material = mt
	pt.mesh = bx
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.8
	cena.add_child(pt)
	pt.global_position = Vector3(perto.x + 4.0, 7.5, perto.z + 1.0)
	pt.emitting = true
	get_tree().create_timer(dur).timeout.connect(pt.set.bind("emitting", false))
	get_tree().create_timer(dur + 1.6).timeout.connect(pt.queue_free)

func _furia_matriarca(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "furia" and spr.frame < 6:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	# quadro 6: as pincas cortam o ar dos dois lados
	_luz(anim._ponto_quadro(spr, Vector2(170, 120)) + Vector3(0, 0, 0.6), LILAS, 8.0, 6.0, 0.3)
	anim.tremer(4, 8)
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "furia" and spr.frame < 8:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	# o grito: corte seco para o plano aberto
	_escurecer(false)
	var cam := get_viewport().get_camera_3d()
	if cam and _cam_chuva.has("q0"):
		var tw2 := cam.create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw2.tween_property(cam, "fov", _cam_chuva.fov, 0.18)
		tw2.tween_method(_girar_cam_chuva, 1.0, 0.0, 0.18)
	var boca: Vector3 = anim._ponto_quadro(spr, BOCA_FURIA) + Vector3(0, 0, 0.3)
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	_grade_vazio(5)
	get_tree().create_timer(0.08).timeout.connect(_grade_vazio.bind(3))
	_clarao(Color(0.8, 0.5, 1.0), 0.3, 0.3)
	_linhas_radiais(boca, Color(1.0, 0.85, 1.0, 0.9), Color(0.7, 0.25, 1.0, 0.8))
	_tranco_camera(-1.0)
	anim.tremer(9, 45)
	_luz(boca, LILAS, 12.0, 9.0, 1.2)
	for i in 5:
		get_tree().create_timer(0.16 * i).timeout.connect(_anel_grito.bind(boca, ps, i))
	_poeira_teto(spr.global_position, 1.6)
	for k in 7:
		var p := Vector3(randf_range(-8.0, 2.0), 0, randf_range(-2.5, 2.5))
		get_tree().create_timer(0.3 + 0.18 * k).timeout.connect(_cristal_cai.bind(p, randf_range(0.7, 1.1)))
	# os cristais da arena que ainda estao de pe racham e explodem; a energia voa para ela
	var cristais: Array = []
	for slot in ["Slot2", "Slot3"]:
		var no := cena.get_node_or_null("Combate/Inimigos/%s/Cristal" % slot) as Node3D
		if no and no.is_visible_in_tree():
			cristais.append(no)
	for i in cristais.size():
		_cristal_arena_quebra(cristais[i], spr, 0.35 + 0.25 * i)
	# fim do grito: ela acende, ganha a aura de cristal, a cena volta
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "furia" and spr.frame < 15:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	_aura_furia(spr, true)
	await get_tree().create_timer(0.6).timeout
	_cena_chuva_fim()
	_escurecer(false)

func _anel_grito(c: Vector3, ps: float, i: int) -> void:
	var anel_tex := _textura_radial([[0.0, Color(1, 1, 1, 0)], [0.8, Color(1, 1, 1, 0)], [0.9, Color(1, 1, 1, 1)], [0.95, Color(1, 1, 1, 0.3)], [1.0, Color(1, 1, 1, 0)]])
	var a := MeshInstance3D.new()
	var qa := QuadMesh.new()
	qa.size = Vector2(1, 1) * 420 * ps
	qa.material = _mat_brilho(Color(1.4, 0.8, 2.2, 0.85) if i % 2 == 0 else Color(2.0, 1.8, 2.4, 0.6), anel_tex)
	a.mesh = qa
	cena.add_child(a)
	a.global_position = c
	a.scale = Vector3.ONE * 0.05
	var tw := a.create_tween()
	tw.tween_property(a, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(qa.material, "albedo_color:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(a.queue_free)

func _cristal_arena_quebra(no: Node3D, spr: AnimatedSprite3D, atraso: float) -> void:
	await get_tree().create_timer(atraso).timeout
	if not is_instance_valid(no):
		return
	var c := no.global_position + Vector3(0, 1.4, 0.3)
	# racha: treme e pisca lilas
	_tremer_no(no, 0.4, 0.05)
	for k in 3:
		get_tree().create_timer(0.12 * k).timeout.connect(_luz.bind(c, LILAS, 5.0, 4.0, 0.1))
		get_tree().create_timer(0.12 * k).timeout.connect(_faiscas.bind(c + Vector3(randf_range(-0.4, 0.4), randf_range(-0.6, 0.6), 0.2), Color(1.0, 0.8, 1.0), 6))
	await get_tree().create_timer(0.42).timeout
	if not is_instance_valid(no):
		return
	cristal_quebra(no.get_parent())
	# a energia do cristal voa para dentro dela
	var peito: Vector3 = anim._ponto_quadro(spr, PEITO_FURIA) + Vector3(0, 0, 0.3)
	for k in 12:
		get_tree().create_timer(0.05 * k).timeout.connect(_energia_voa.bind(c + Vector3(randf_range(-0.4, 0.4), randf_range(-0.8, 0.8), 0), peito, spr))

## Cristal da arena quebrando (pelos herois ou pela furia dela): explode em cacos, fica o toco quebrado,
## a luz apaga e a barra dele sai da luta.
func cristal_quebra(slot: Node3D) -> void:
	var no := slot.get_node_or_null("Cristal") as Node3D
	if no == null or not no.visible:
		return
	var c := no.global_position + Vector3(0, 1.4 * slot.scale.y, 0.3)
	_vidro_3d(c, 80, 9.0, Color(0.6, 0.4, 1.0, 0.85), Color(0.4, 0.15, 0.8))
	_vidro_3d(c + Vector3(0, -0.6, 0), 40, 5.0, Color(0.85, 0.7, 1.0, 0.9), Color(0.6, 0.3, 0.9))
	_faiscas(c, Color(1.0, 0.85, 1.0), 30)
	_poeira_terra(slot.global_position + Vector3(0, 0.05, 0.3), 14, 2.6)
	_luz(c, Color(0.75, 0.5, 1.0), 14.0, 8.0, 0.5)
	anim.tremer(10, 14)
	_hit_stop(0.06)
	no.visible = false
	var q := slot.get_node_or_null("Quebrado") as Node3D
	if q:
		q.visible = true
	var b := slot.get_node_or_null("Brilho") as Light3D
	if b:
		b.visible = false
	if anim.hud.has_method("ativar_inimigo"):
		anim.hud.ativar_inimigo(slot, false)

## Invocar na fase 1: a Matriarca faz renascer o cristal quebrado. A energia sai do peito dela em
## rastros lilas ate o toco, e o cristal cresce do chao de uma vez, com estalo, cacos e brilho.
func cristal_renasce(slot: Node3D, spr: AnimatedSprite3D) -> void:
	var no := slot.get_node_or_null("Cristal") as Node3D
	if no == null or no.visible:
		return
	var alvo := slot.global_position + Vector3(0, 0.8 * slot.scale.y, 0.2)
	var peito: Vector3 = anim._ponto_quadro(spr, PEITO_FURIA) + Vector3(0, 0, 0.3)
	for k in 10:
		get_tree().create_timer(0.04 * k).timeout.connect(_energia_voa.bind(peito, alvo + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.5), 0), null))
	await get_tree().create_timer(0.75).timeout
	if not is_instance_valid(no):
		return
	var q := slot.get_node_or_null("Quebrado") as Node3D
	if q:
		q.visible = false
	var b := slot.get_node_or_null("Brilho") as Light3D
	if b:
		b.visible = true
	var esc0 := no.scale
	no.scale = Vector3(esc0.x * 0.6, 0.02, esc0.z * 0.6)
	no.visible = true
	var tw := no.create_tween()
	tw.tween_property(no, "scale", Vector3(esc0.x * 1.08, esc0.y * 1.15, esc0.z * 1.08), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(no, "scale", esc0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_vidro_3d(slot.global_position + Vector3(0, 0.2, 0.2), 24, 5.0, Color(0.75, 0.5, 1.0, 0.8), Color(0.4, 0.12, 0.6))
	_faiscas(alvo, Color(1.0, 0.85, 1.0), 20)
	_poeira_terra(slot.global_position + Vector3(0, 0.05, 0.3), 8, 2.0)
	_luz(alvo + Vector3(0, 0.6, 0.4), LILAS, 10.0, 6.0, 0.6)
	anim.tremer(4, 8)
	if anim.hud.has_method("ativar_inimigo"):
		anim.hud.ativar_inimigo(slot, true)

func _energia_voa(de: Vector3, para: Vector3, spr: AnimatedSprite3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _quad_brilho(0.55)
	var mt := (m.mesh as QuadMesh).material as StandardMaterial3D
	mt.vertex_color_use_as_albedo = false
	mt.albedo_color = Color(1.6, 0.9, 2.4, 1.0)
	mt.no_depth_test = true
	cena.add_child(m)
	m.global_position = de
	var meio := (de + para) * 0.5 + Vector3(randf_range(-1.0, 1.0), randf_range(1.0, 2.5), 0)
	var tw := m.create_tween()
	tw.tween_method(_bezier_no.bind(m, de, meio, para), 0.0, 1.0, randf_range(0.45, 0.65)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_energia_chega.bind(m, para, spr))

func _bezier_no(t: float, m: Node3D, a: Vector3, b: Vector3, c: Vector3) -> void:
	if is_instance_valid(m):
		m.global_position = a.lerp(b, t).lerp(b.lerp(c, t), t)

func _energia_chega(m: Node3D, p: Vector3, spr: AnimatedSprite3D) -> void:
	m.queue_free()
	_faiscas(p, Color(1.0, 0.8, 1.0), 4)
	if spr != null and is_instance_valid(spr):
		spr.modulate = Color(1.8, 1.3, 2.2)
		spr.create_tween().tween_property(spr, "modulate", Color.WHITE, 0.25)

# aura da fase 2: lascas lilas subindo da metade de cristal enquanto ela estiver furiosa
func _aura_furia(spr: AnimatedSprite3D, ligar: bool) -> void:
	var id := spr.get_instance_id()
	if _auras_furia.has(id):
		var velho = _auras_furia[id]
		if is_instance_valid(velho):
			velho.emitting = false
			get_tree().create_timer(1.5).timeout.connect(velho.queue_free)
		_auras_furia.erase(id)
	if not ligar:
		return
	var pt := CPUParticles3D.new()
	pt.amount = 36
	pt.lifetime = 1.4
	pt.local_coords = false
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(1.6, 0.9, 0.4)
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 15.0
	pt.initial_velocity_min = 0.4
	pt.initial_velocity_max = 1.1
	pt.gravity = Vector3(0, 0.3, 0)
	pt.mesh = _quad_brilho(0.14)
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.2
	var gr := Gradient.new()
	gr.set_color(0, Color(0.9, 0.6, 1.0, 0.0))
	gr.add_point(0.25, Color(0.95, 0.7, 1.0, 0.9))
	gr.set_color(gr.get_point_count() - 1, Color(0.6, 0.3, 1.0, 0.0))
	pt.color_ramp = gr
	spr.get_parent().add_child(pt)
	pt.global_position = anim._ponto_quadro(spr, Vector2(150, 150)) + Vector3(0, 0, 0.2)
	pt.emitting = true
	_auras_furia[id] = pt
	_brilho_cristais(spr, pt)

# os cristais do corpo dela brilham e pulsam na furia: uma copia do quadro atual por cima do sprite,
# aditiva, que so deixa passar os pixels de cristal (roxo/lilas claro) e pulsa como um coracao, com
# piscadas rapidas de vez em quando
const SH_CRISTAL_PULSO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform vec4 regiao = vec4(0.0, 0.0, 1.0, 1.0);
uniform float pulso = 0.0;
uniform float flip = 0.0;
void fragment(){
	vec2 uv = UV;
	if (flip > 0.5) uv.x = 1.0 - uv.x;
	vec4 c = texture(tex, regiao.xy + uv * regiao.zw);
	// so o cristal: roxo saturado (azul e vermelho bem acima do verde), nao o brilho azulado da carapaca
	float roxo = step(0.25, c.b - c.g) * step(0.18, c.r - c.g) * step(0.5, c.b);
	float claro = smoothstep(0.45, 0.9, max(c.r, c.b));
	float m = roxo * claro * c.a;
	if (m < 0.01) discard;
	ALBEDO = vec3(0.75, 0.3, 1.0) * (0.1 + 3.4 * pulso) * m;
	ALPHA = m;
}
"""
var sh_cristal_pulso: Shader

func _brilho_cristais(spr: AnimatedSprite3D, dono: Node) -> void:
	if sh_cristal_pulso == null:
		sh_cristal_pulso = Shader.new()
		sh_cristal_pulso.code = SH_CRISTAL_PULSO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_cristal_pulso
	mt.render_priority = 3
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.get_parent().add_child(m)
	# a luz lilas que os cristais jogam no chao e no corpo dela pulsa junto
	var luz := OmniLight3D.new()
	luz.light_color = LILAS
	luz.omni_range = 5.0
	spr.get_parent().add_child(luz)
	luz.global_position = anim._ponto_quadro(spr, Vector2(150, 140)) + Vector3(0, 0, 0.8)
	var t := 0.0
	var pisca := 0.0
	# para sozinho se a cena sair (ex.: tecla 0 recarrega a luta)
	while is_inside_tree() and is_instance_valid(dono) and dono.is_inside_tree() and dono.emitting and is_instance_valid(spr) and spr.is_inside_tree():
		var dt := get_process_delta_time()
		t += dt
		var tx := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
		if tx:
			var at := tx as AtlasTexture
			var base: Texture2D = at.atlas if at else tx
			var reg := at.region if at else Rect2(Vector2.ZERO, tx.get_size())
			var tam_at := base.get_size()
			mt.set_shader_parameter("tex", base)
			mt.set_shader_parameter("regiao", Vector4(reg.position.x / tam_at.x, reg.position.y / tam_at.y, reg.size.x / tam_at.x, reg.size.y / tam_at.y))
			mt.set_shader_parameter("flip", 1.0 if spr.flip_h else 0.0)
			var ps: float = spr.pixel_size
			q.size = reg.size * ps
			m.global_transform = spr.global_transform
			m.position += Vector3(spr.offset.x * ps * spr.scale.x, spr.offset.y * ps * spr.scale.y, 0.02)
		# batimento (dois toques) + piscadas rapidas aleatorias
		var bat := pow(maxf(0.0, sin(t * 3.2)), 8.0) + 0.6 * pow(maxf(0.0, sin(t * 3.2 - 0.55)), 10.0)
		pisca = maxf(0.0, pisca - dt * 6.0)
		if randf() < dt * 0.6:
			pisca = 1.0
		_surto_pulso = maxf(0.0, _surto_pulso - dt * 2.0)
		var pu := clampf(0.1 + 0.9 * bat + 0.9 * pisca + _surto_pulso, 0.0, 2.6)
		mt.set_shader_parameter("pulso", pu)
		luz.light_energy = 0.4 + 3.0 * pu
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if is_instance_valid(m):
		m.queue_free()
	if is_instance_valid(luz):
		luz.queue_free()

# Matriarca Cristalina · BREAK (a barra de Break da metade cristalina zerou): a casca de cristal racha
# e estoura. Lampejo, congelada, quadro de impacto roxo, rachaduras brancas correndo pela metade de
# cristal, cacos 3D aos montes, "BREAK!" dourado batendo na tela, tranco de camera; a HUD dela pisca.
# Depois, enquanto estiver quebrada: tonta (estrelinhas girando sobre a cabeca), lascas de cristal se
# soltando do corpo e os cristais apagados (o pulso da furia para).
const CRISTAL_BREAK := Vector2(80, 118)
const CABECA_BREAK := Vector2(140, 62)
func _break_matriarca(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	_foco_miniboss(true)
	_aura_furia(spr, false)
	var c: Vector3 = anim._ponto_quadro(spr, CRISTAL_BREAK) + Vector3(0, 0, 0.3)
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	_grade_vazio(5)
	get_tree().create_timer(0.1).timeout.connect(_grade.bind(0))
	_quadro_impacto("matriarca_cristalina", c)
	_hit_stop(0.14)
	_tranco_camera(1.0)
	anim.tremer(12, 22)
	_clarao(Color(1.0, 0.9, 1.0), 0.45, 0.3)
	# rachaduras brancas correndo pela casca
	for i in 7:
		var ang := TAU * float(i) / 7.0 + randf_range(-0.25, 0.25)
		var pts: Array = [c]
		var p := c
		for _k in 4:
			p = p + Vector3(cos(ang), sin(ang) * 0.8, 0) * randf_range(10.0, 18.0) * ps + Vector3(randf_range(-4, 4), randf_range(-4, 4), 0) * ps
			pts.append(p)
		_desenhar_raio(pts, 0.9, 0.5, false, false)
	# a casca estoura
	_vidro_3d(c, 110, 10.0, Color(0.7, 0.45, 1.0, 0.85), Color(0.45, 0.15, 0.8))
	_vidro_3d(c + Vector3(0, 0.3, 0.2), 60, 6.0, Color(0.95, 0.85, 1.0, 0.9), Color(0.7, 0.4, 1.0))
	_faiscas(c, Color(1.0, 0.9, 1.0), 40)
	_luz(c + Vector3(0, 0.5, 0.8), Color(0.9, 0.7, 1.0), 16.0, 9.0, 0.6)
	_linhas_radiais(c, Color(1.0, 0.95, 0.8, 0.9), Color(0.75, 0.4, 1.0, 0.8))
	_texto_break(anim._ponto_quadro(spr, CABECA_BREAK) + Vector3(0, 0.9, 0.5))
	var hud = anim.hud
	if "painel_chefe" in hud and hud.painel_chefe and is_instance_valid(hud.painel_chefe):
		var pc: Control = hud.painel_chefe
		var tw := pc.create_tween()
		for k in 3:
			tw.tween_property(pc, "modulate", Color(2.2, 1.9, 1.2), 0.06)
			tw.tween_property(pc, "modulate", Color.WHITE, 0.1)
	get_tree().create_timer(1.5).timeout.connect(_foco_miniboss.bind(false))
	# quebrada: tonta e soltando lascas
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	var cab: Vector3 = anim._ponto_quadro(spr, CABECA_BREAK) + Vector3(0, 0.5, 0.3)
	var roda_pai := spr.get_parent() as Node3D
	var antes_esc: float = anim.escala
	anim.escala = antes_esc * 2.6   # estrelas maiores (chefe)
	_tonto(roda_pai, cab, 30.0)
	var roda := roda_pai.get_child(roda_pai.get_child_count() - 1)
	anim.escala = antes_esc
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation in ["break_inicio", "break"]:
		var q: Vector3 = anim._ponto_quadro(spr, CRISTAL_BREAK + Vector2(randf_range(-40, 40), randf_range(-30, 20))) + Vector3(0, 0, 0.3)
		_vidro_3d(q, 4, 1.5, Color(0.6, 0.45, 0.85, 0.7), Color(0.2, 0.08, 0.35))
		await get_tree().create_timer(randf_range(0.35, 0.7)).timeout
	if is_instance_valid(roda):
		roda.queue_free()

func _texto_break(pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = "BREAK!"
	l.font_size = 150
	l.outline_size = 34
	l.modulate = Color(1.0, 0.86, 0.35)
	l.outline_modulate = Color(0.18, 0.04, 0.28)
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 22
	var hud = anim.hud
	if "f_nome" in hud and hud.f_nome:
		l.font = hud.f_nome
	cena.add_child(l)
	l.global_position = pos
	l.scale = Vector3.ONE * 2.2
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 0.95, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.08)
	tw.tween_interval(0.9)
	tw.tween_property(l, "global_position", pos + Vector3(0, 0.4, 0), 0.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)

# Matriarca Cristalina · DERROTA (as duas metades zeraram). Roteiro: "os cristais do corpo dela acenderam
# todos de uma vez e se partiram num clarao lilas. Ela desabou no meio da arena e nao se levantou mais.
# Os filhotes recuaram para as frestas da caverna." Cutscene: HUD some, faixas de cinema, cena roxa,
# camera vai ate ela e o tempo desacelera enquanto os cristais do corpo acendem (cada vez mais forte).
# No quadro 7 eles se partem: clarao lilas que toma a tela, aneis, linhas radiais, cacos 3D aos montes,
# os cristais da arena estouram junto e as crias fogem para as frestas. Ela desaba (poeira, tremor), a
# luz morre devagar e fica so um po lilas caindo.
func _derrota_inicio(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	_aura_furia(spr, false)
	_foco_miniboss(true)
	_faixas_cinema(true)
	_grade_vazio(2)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var q0 := cam.quaternion
		var olhar := cam.global_transform.looking_at(spr.global_position + Vector3(0, 0.4, 0), Vector3.UP)
		_cam_chuva = {"fov": cam.fov, "q0": q0, "q1": q0.slerp(olhar.basis.get_rotation_quaternion(), 0.85)}
		var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "fov", cam.fov * 0.72, 1.1)
		tw.tween_method(_girar_cam_chuva, 0.0, 1.0, 1.1)
	Engine.time_scale = 0.65   # o instante antes de partir, mais lento
	_brilho_derrota(spr)

func _brilho_derrota(spr: AnimatedSprite3D) -> void:
	# os cristais do corpo acendem juntos ate o quadro 7 e apagam de uma vez quando partem
	if sh_cristal_pulso == null:
		sh_cristal_pulso = Shader.new()
		sh_cristal_pulso.code = SH_CRISTAL_PULSO
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_cristal_pulso
	mt.render_priority = 3
	m.material_override = mt
	spr.get_parent().add_child(m)
	var luz := OmniLight3D.new()
	luz.light_color = LILAS
	luz.omni_range = 7.0
	spr.get_parent().add_child(luz)
	luz.global_position = spr.global_position + Vector3(0, 0.4, 1.0)
	var t := 0.0
	for _i in 30:
		if spr.animation == "derrota":
			break
		await get_tree().process_frame
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "derrota" and spr.frame < 7:
		t += get_process_delta_time()
		var tx := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
		if tx:
			var at := tx as AtlasTexture
			var base: Texture2D = at.atlas if at else tx
			var reg := at.region if at else Rect2(Vector2.ZERO, tx.get_size())
			var tam_at := base.get_size()
			mt.set_shader_parameter("tex", base)
			mt.set_shader_parameter("regiao", Vector4(reg.position.x / tam_at.x, reg.position.y / tam_at.y, reg.size.x / tam_at.x, reg.size.y / tam_at.y))
			mt.set_shader_parameter("flip", 1.0 if spr.flip_h else 0.0)
			q.size = reg.size * spr.pixel_size
			m.global_transform = spr.global_transform
			m.position += Vector3(spr.offset.x * spr.pixel_size, spr.offset.y * spr.pixel_size, 0.02)
		var sobe := clampf(float(spr.frame) / 7.0, 0.0, 1.0)
		var tremula := 0.15 * sin(t * 40.0)
		mt.set_shader_parameter("pulso", 0.2 + 1.5 * sobe + tremula)
		luz.light_energy = 1.0 + 9.0 * sobe
		if spr.frame >= 2 and randf() < 0.15:
			anim.tremer(1 + int(sobe * 3), 3)
		await get_tree().process_frame
	if is_instance_valid(m):
		m.queue_free()
	if is_instance_valid(luz):
		var tw := luz.create_tween()
		tw.tween_property(luz, "light_energy", 0.0, 1.5)
		tw.tween_callback(luz.queue_free)

func _derrota_matriarca(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	Engine.time_scale = 1.0
	var c := spr.global_position + Vector3(0, 0.6, 0.4)
	# o clarao lilas
	_grade_vazio(5)
	get_tree().create_timer(0.12).timeout.connect(_grade_vazio.bind(1))
	_clarao(Color(0.88, 0.7, 1.0), 0.85, 1.1)
	_linhas_radiais(c, Color(1.0, 0.95, 1.0, 0.95), Color(0.75, 0.4, 1.0, 0.85))
	_hit_stop(0.18)
	anim.tremer(14, 30)
	_luz(c, Color(0.9, 0.7, 1.0), 22.0, 14.0, 1.6)
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	for i in 4:
		get_tree().create_timer(0.1 * i).timeout.connect(_anel_grito.bind(c, ps * 1.4, i))
	for k in 3:
		var p := c + Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.5), 0)
		get_tree().create_timer(0.08 * k).timeout.connect(_vidro_3d.bind(p, 70, 10.0, Color(0.75, 0.5, 1.0, 0.85), Color(0.5, 0.2, 0.85)))
	_faiscas(c, Color(1.0, 0.9, 1.0), 50)
	# a camera volta ao plano aberto
	var cam := get_viewport().get_camera_3d()
	if cam and _cam_chuva.has("q0"):
		var tw2 := cam.create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw2.tween_property(cam, "fov", _cam_chuva.fov, 0.3)
		tw2.tween_method(_girar_cam_chuva, 1.0, 0.0, 0.3)
	# os cristais da arena estouram junto e as crias fogem para as frestas
	for nome in ["Slot2", "Slot3"]:
		var slot := cena.get_node_or_null("Combate/Inimigos/" + nome) as Node3D
		if slot:
			get_tree().create_timer(0.25).timeout.connect(cristal_quebra.bind(slot))
	get_tree().create_timer(0.5).timeout.connect(_crias_fogem)
	# ela desaba
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "derrota" and spr.frame < 18:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var chao := spr.global_position
	chao.y = 0.05
	_poeira_terra(chao + Vector3(0, 0, 0.4), 22, 3.0)
	_poeira_terra(chao + Vector3(1.2, 0, 0.4), 12, 2.2)
	anim.tremer(10, 14)
	_po_lilas(chao, 4.0)
	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree():
		return
	_faixas_cinema(false)
	_grade(0)
	_foco_miniboss(false)
	_cam_chuva = {}

func _crias_fogem() -> void:
	for nome in ["Cria1", "Cria2"]:
		var slot := cena.get_node_or_null("Combate/Inimigos/" + nome) as Node3D
		if slot == null:
			continue
		var ocupada := false
		for f in slot.get_children():
			if f is Node3D and (f as Node3D).visible:
				_fugir(f, slot)
				ocupada = true
		for r in cena.find_children("AranhaReforco*", "", true, false):
			if r is Node3D and r.visible and (r as Node3D).global_position.distance_to(slot.global_position) < 0.6:
				_fugir(r, slot)
				ocupada = true
		if ocupada and anim.hud.has_method("ativar_inimigo"):
			anim.hud.ativar_inimigo(slot, false)

func _fugir(no: Node3D, slot: Node3D) -> void:
	# corre de costas para a fresta mais perto (borda esquerda da caverna), soltando poeira, e some
	var spr := no as SpriteBase3D
	if spr == null:
		for f in no.get_children():
			if f is SpriteBase3D:
				spr = f
	if spr:
		spr.flip_h = true
	var de := no.global_position
	var para := de + Vector3(-9.0, 0, randf_range(-1.5, 0.5))
	_poeira_terra(Vector3(de.x, 0.05, de.z + 0.3), 6, 1.6)
	var tw := no.create_tween()
	tw.tween_interval(randf_range(0.0, 0.25))
	tw.tween_property(no, "global_position", para, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if spr:
		tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.tween_callback(no.hide)

func _po_lilas(c: Vector3, dur: float) -> void:
	var pt := CPUParticles3D.new()
	pt.emitting = false
	pt.amount = 40
	pt.lifetime = 2.2
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(2.5, 1.5, 0.6)
	pt.direction = Vector3(0, -1, 0)
	pt.spread = 20.0
	pt.initial_velocity_min = 0.1
	pt.initial_velocity_max = 0.4
	pt.gravity = Vector3(0, -0.4, 0)
	pt.mesh = _quad_brilho(0.12)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.9, 0.7, 1.0, 0.0))
	gr.add_point(0.2, Color(0.95, 0.75, 1.0, 0.9))
	gr.set_color(gr.get_point_count() - 1, Color(0.6, 0.3, 1.0, 0.0))
	pt.color_ramp = gr
	cena.add_child(pt)
	pt.global_position = c + Vector3(0, 1.6, 0.3)
	pt.emitting = true
	get_tree().create_timer(dur).timeout.connect(pt.set.bind("emitting", false))
	get_tree().create_timer(dur + 2.5).timeout.connect(pt.queue_free)

# Matriarca Cristalina · ENTRADA. Roteiro: "Do fundo da camara saiu a criatura... A Matriarca guinchou, e
# os cristais da camara responderam com um brilho mais forte." Cutscene: HUD some, faixas de cinema, ela
# sai do escuro (silhueta preta que ganha cor), patas tilintando na pedra (faiscas de cristal), poeira
# caindo do teto; no GUINCHO (quadros 6-12, boca em (172,92)) aneis de grito, tremor e todos os cristais
# da camara pulsam mais forte; depois o titulo dela entra pintado na tela.
const BOCA_ENTRADA := Vector2(172, 92)
func _entrada_matriarca(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	_foco_miniboss(true)
	_faixas_cinema(true)
	_grade_vazio(1)
	var cor0 := spr.modulate
	spr.modulate = Color(0.02, 0.0, 0.04)
	spr.create_tween().tween_property(spr, "modulate", cor0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_poeira_teto(spr.global_position, 1.8)
	for i in 6:
		get_tree().create_timer(0.18 * i).timeout.connect(anim.tremer.bind(2, 5))
		var pe := spr.global_position + Vector3(randf_range(-2.0, 2.0), 0, randf_range(-0.3, 0.6))
		pe.y = 0.08
		get_tree().create_timer(0.18 * i + 0.05).timeout.connect(_faiscas.bind(pe, Color(0.85, 0.7, 1.0), 6))
	# o guincho (o aviso chega antes da animacao trocar: espera ela comecar)
	for _i in 30:
		if spr.animation == "entrada":
			break
		await get_tree().process_frame
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "entrada" and spr.frame < 6:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var boca: Vector3 = anim._ponto_quadro(spr, BOCA_ENTRADA) + Vector3(0, 0, 0.3)
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	for i in 6:
		get_tree().create_timer(0.13 * i).timeout.connect(_anel_grito.bind(boca, ps * 1.2, i))
	# rugido com peso: congelada curta, lampejo, linhas radiais, soco de zoom e a camera tremendo forte
	_hit_stop(0.08)
	_grade_vazio(5)
	get_tree().create_timer(0.08).timeout.connect(_grade_vazio.bind(2))
	_linhas_radiais(boca, Color(1.0, 0.9, 1.0, 0.9), Color(0.7, 0.3, 1.0, 0.8))
	anim.tremer(18, 70)
	_tranco_camera(-1.0)
	_soco_zoom(0.9, 0.6)
	_luz(boca, LILAS, 14.0, 10.0, 1.2)
	_cristais_camara_respondem()
	# o teto cede: estalactites de pedra e cristais caem pela arena inteira e cravam no chao
	_poeira_teto(spr.global_position, 2.2)
	for k in 14:
		var p := Vector3(randf_range(-9.0, 6.0), 0, randf_range(-4.0, 3.5))
		var atraso := 0.15 + 0.11 * k + randf_range(0.0, 0.08)
		if k % 2 == 0:
			get_tree().create_timer(atraso).timeout.connect(_estalactite_cai.bind(p, randf_range(1.0, 1.6)))
		else:
			get_tree().create_timer(atraso).timeout.connect(_cristal_cai.bind(p, randf_range(1.0, 1.5)))
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "entrada" and spr.frame < 18:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	_titulo_chefe("MATRIARCA CRISTALINA", "Senhora da Geoda", "res://assets/inimigos/matriarca_cristalina/matriarca_busto.png")
	await get_tree().create_timer(2.4).timeout
	if not is_inside_tree():
		return
	_faixas_cinema(false)
	_grade(0)
	_foco_miniboss(false)

# soco de zoom: a camera fecha de repente e volta (o rugido empurra a tela)
func _soco_zoom(f: float, dur: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fov0 := cam.fov
	var tw := cam.create_tween()
	tw.tween_property(cam, "fov", fov0 * f, 0.06).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "fov", fov0, dur).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# estalactite de pedra caindo do teto: cone de rocha (ponta para baixo), crava no chao e quebra em pedras
func _estalactite_cai(alvo: Vector3, tam: float) -> void:
	var esc: float = anim.escala
	var g := Node3D.new()
	cena.add_child(g)
	var cr := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	var alto := 1.1 * esc * tam
	cil.height = alto
	cil.top_radius = 0.0
	cil.bottom_radius = 0.2 * esc * tam
	cil.radial_segments = 6
	cil.rings = 1
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color("#4a3f52").lerp(Color("#6b5c70"), randf())
	mt.roughness = 1.0
	cil.material = mt
	cr.mesh = cil
	cr.rotation.x = PI
	cr.position.y = alto * 0.5
	g.add_child(cr)
	g.rotation.z = randf_range(-0.2, 0.2)
	g.global_position = alvo + Vector3(0, 9.0, 0)
	var tw := g.create_tween()
	tw.tween_property(g, "global_position", alvo, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_estalactite_crava.bind(g, alvo, tam))

func _estalactite_crava(g: Node3D, alvo: Vector3, tam: float) -> void:
	_pedras_3d(alvo + Vector3(0, 0.2, 0.1), int(8 * tam), 4.0, 50.0)
	_poeira_terra(alvo, 6, 2.0)
	anim.tremer(3, 5)
	var tw := g.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(g, "scale", Vector3(1, 0.02, 1), 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(g.queue_free)

# todos os cristais da camara pulsam mais forte: as luzes dos cristais da arena sobem em 3 batidas
func _cristais_camara_respondem() -> void:
	var luzes: Array = []
	for n in cena.find_children("*", "OmniLight3D", true, false):
		var nome := String(n.name)
		if nome.begins_with("Brilho") or String(n.get_parent().name).contains("Cristal") or String(n.get_parent().name).contains("Luzes"):
			luzes.append(n)
	for l in luzes:
		var e0: float = (l as OmniLight3D).light_energy
		var tw := (l as Node).create_tween()
		for k in 3:
			tw.tween_property(l, "light_energy", e0 * 4.0 + 1.5, 0.12)
			tw.tween_property(l, "light_energy", e0 * 1.6, 0.25)
		tw.tween_property(l, "light_energy", e0, 0.8)
	_clarao(Color(0.75, 0.45, 1.0), 0.18, 0.5)

# titulo do chefe pintado: faixa de pincel escura com sombra roxa, nome grande e subtitulo
func _titulo_chefe(nome: String, sub: String, busto := "") -> void:
	var hud = anim.hud
	var tam := get_viewport().get_visible_rect().size
	var camada := CanvasLayer.new()
	camada.layer = 19
	add_child(camada)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(c)
	c.position = Vector2(tam.x * 0.5, tam.y * 0.6)
	# o busto pintado dela (enquadramento aberto, diferente do close da ultimate) atras da faixa, a esquerda
	var b: TextureRect = null
	if busto != "" and ResourceLoader.exists(busto):
		b = TextureRect.new()
		b.texture = load(busto)
		b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		b.size = Vector2(760, 606)
		b.position = Vector2(-820, -600)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(b)
	if hud.has_method("_bloco"):
		hud._bloco(c, -690, -95, 1380, 190, 34, Color(0.62, 0.35, 0.95), 2)
		hud._bloco(c, -705, -108, 1380, 190, 34, Color(0.06, 0.05, 0.06, 0.94), 2)
	var l := Label.new()
	l.text = nome
	if "f_nome" in hud and hud.f_nome:
		l.add_theme_font_override("font", hud.f_nome)
	l.add_theme_font_size_override("font_size", 112)
	l.add_theme_color_override("font_color", Color(0.97, 0.9, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.28))
	l.add_theme_constant_override("outline_size", 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(1380, 130)
	l.position = Vector2(-705, -112)
	c.add_child(l)
	var s2 := Label.new()
	s2.text = sub
	if "f_italico" in hud and hud.f_italico:
		s2.add_theme_font_override("font", hud.f_italico)
	s2.add_theme_font_size_override("font_size", 46)
	s2.add_theme_color_override("font_color", Color(0.85, 0.7, 1.0))
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s2.size = Vector2(1380, 60)
	s2.position = Vector2(-705, 14)
	c.add_child(s2)
	c.modulate.a = 0.0
	c.scale = Vector2(1.25, 1.25)
	if b:
		var bx := b.position.x
		b.position.x = bx - 260
		b.modulate.a = 0.0
		var tb := b.create_tween()
		tb.tween_interval(0.05)
		tb.tween_property(b, "position:x", bx, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tb.parallel().tween_property(b, "modulate:a", 1.0, 0.25)
		tb.tween_property(b, "position:x", bx + 30, 2.4)   # desliza devagar enquanto o nome fica na tela
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2)
	tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_callback(camada.queue_free)

# ---- FURIA: extras em todos os golpes dela (menos chamar as crias) enquanto estiver furiosa
func _matriarca_furiosa() -> bool:
	var m := cena.find_child("MatriarcaCristalina", true, false)
	return m != null and m.get_meta("furioso", false)

var _surto_pulso := 0.0   # soma no brilho pulsante dos cristais do corpo (decai)
# antes de cada golpe: os cristais do corpo dao um estouro de luz, lascas sobem e o ar treme
func _surto_furia(d: Dictionary) -> void:
	if not _matriarca_furiosa():
		return
	var spr: AnimatedSprite3D = d.spr
	_surto_pulso = 1.6
	var c: Vector3 = anim._ponto_quadro(spr, Vector2(150, 140)) + Vector3(0, 0, 0.4)
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	_luz(c, LILAS, 12.0, 8.0, 0.6)
	_faiscas(c, Color(1.0, 0.8, 1.0), 26)
	_vidro_3d(c + Vector3(0, 0.4, 0), 18, 4.0, Color(0.8, 0.55, 1.0, 0.8), Color(0.45, 0.15, 0.75))
	_anel_grito(c, ps * 0.8, 0)
	anim.tremer(3, 10)
	_grade_vazio(4)
	get_tree().create_timer(0.12).timeout.connect(_grade.bind(0))

# eco do arco da furia: chega logo depois do primeiro, faz espinhos brotarem e estalam cacos
func _eco_furia(alvo: Vector3, heroi: String) -> void:
	_vidro_3d(alvo + Vector3(0, 0, 0.3), 30, 6.0, Color(0.85, 0.6, 1.0, 0.85), Color(0.55, 0.2, 0.85))
	_faiscas(alvo + Vector3(0, 0, 0.3), Color(1.0, 0.85, 1.0), 16)
	anim.tremer(5, 8)
	_espinhos_em_volta(heroi, alvo, 4)

# espinhos de cristal brotando em volta do heroi (furia)
func _espinhos_em_volta(heroi: String, alvo: Vector3, n: int) -> void:
	var esc: float = anim.escala
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	var pe: Vector3 = ((sh as Node3D).get_parent() as Node3D).global_position if sh else Vector3(alvo.x, 0, alvo.z - 0.4)
	for i in n:
		var ang := TAU * float(i) / float(n) + randf_range(-0.3, 0.3)
		var p := pe + Vector3(cos(ang) * 0.55, 0, sin(ang) * 0.35 + 0.15) * esc
		p.y = 0.03
		get_tree().create_timer(0.03 * i).timeout.connect(_espinho_caminho.bind(p))
	_luz(pe + Vector3(0, 0.5, 0.5), LILAS, 5.0, 3.0, 0.4)

# casulo de cristal (furia): a teia vira cristal, prismas crescem por cima do casulo e estouram junto
func _casulo_cristal(alvo: Vector3, esc: float) -> void:
	var g := Node3D.new()
	cena.add_child(g)
	g.global_position = Vector3(alvo.x, alvo.y - 0.12 * esc, alvo.z + 0.35)
	var claro := _mat_cristal(true)
	var escuro := _mat_cristal(false)
	for i in 11:
		var ang := TAU * float(i) / 11.0 + randf_range(-0.2, 0.2)
		var alto := randf_range(0.6, 1.0) * esc
		var cr := _prisma_cristal(g, alto, randf_range(0.12, 0.2) * esc, claro if i % 2 == 0 else escuro)
		var dirv := Vector3(cos(ang) * 0.4, sin(ang) * 0.75, 0.0) * esc
		cr.position = dirv
		cr.rotation = Vector3(randf_range(-0.3, 0.3), 0, ang - PI * 0.5)   # ponta para fora do casulo
		cr.scale = Vector3(1, 0.01, 1)
		var tw := cr.create_tween()
		tw.tween_interval(0.04 * i)
		tw.tween_property(cr, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_faiscas(g.global_position, Color(1.0, 0.85, 1.0), 14)
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(g):
		return
	_vidro_3d(g.global_position, 40, 6.0, Color(0.8, 0.55, 1.0, 0.85), Color(0.5, 0.2, 0.85))
	g.queue_free()

func _rachadura_ate(de: Vector3, para: Vector3, dur: float) -> void:
	# rachadura lilas acesa correndo pelo chao, com espinhos de cristal pipocando no caminho
	var pts: Array = [de]
	var n := 7
	for k in range(1, n + 1):
		var t := float(k) / float(n)
		var q := de.lerp(para, t)
		if k < n:
			q += Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
		q.y = 0.06
		pts.append(q)
	for k in range(1, pts.size()):
		get_tree().create_timer(dur * float(k - 1) / float(n)).timeout.connect(_desenhar_raio.bind(pts.slice(k - 1, k + 1), 0.9, 0.28, false, false))
		if k < pts.size() - 1:
			get_tree().create_timer(dur * float(k) / float(n)).timeout.connect(_espinho_caminho.bind(pts[k]))

func _espinho_caminho(p: Vector3) -> void:
	var esc: float = anim.escala
	var g := Node3D.new()
	cena.add_child(g)
	g.global_position = p
	var mt := _mat_cristal(randf() < 0.4)
	for j in randi_range(1, 3):
		var alto := randf_range(0.35, 0.7) * esc
		var cr := _prisma_cristal(g, alto, randf_range(0.08, 0.14) * esc, mt)
		cr.rotation = Vector3(randf_range(-0.4, 0.4), randf_range(0, TAU), randf_range(-0.5, 0.5))
		cr.position = Vector3(randf_range(-0.12, 0.12), alto * 0.4, randf_range(-0.1, 0.1))
	g.scale = Vector3(1, 0.01, 1)
	var tw := g.create_tween()
	tw.tween_property(g, "scale", Vector3.ONE, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(g, "scale", Vector3(1, 0.01, 1), 0.2).set_ease(Tween.EASE_IN)
	tw.tween_callback(g.queue_free)
	_poeira_terra(p, 3, 1.2)

func _erupcao_cristais(p: Vector3, id: String, principal: bool) -> void:
	var esc: float = anim.escala
	var centro := p + Vector3(0, 0.7 * esc, 0.3)
	if principal:
		_quadro_impacto("matriarca_cristalina", centro)
	var grupo := Node3D.new()
	cena.add_child(grupo)
	grupo.global_position = p + Vector3(0, 0, 0.25)
	var escuro := _mat_cristal(false)
	var claro := _mat_cristal(true)
	var n := 11
	for j in n:
		var t := (float(j) / float(n - 1)) * 2.0 - 1.0
		var alto := randf_range(1.4, 2.6) * esc * (1.0 - 0.35 * absf(t))
		var cr := _prisma_cristal(grupo, alto, randf_range(0.2, 0.38) * esc, claro if j % 3 == 0 else escuro)
		var inclina := t * 0.8 + randf_range(-0.15, 0.15)
		cr.rotation = Vector3(randf_range(-0.35, 0.35), randf_range(0, TAU), -inclina)
		cr.position = Vector3(t * 0.6 * esc, alto * 0.5 * cos(inclina) - 0.15, randf_range(-0.3, 0.3))
		cr.scale = Vector3(1, 0.01, 1)
		var tw := cr.create_tween()
		tw.tween_interval(absf(t) * 0.07)
		tw.tween_property(cr, "scale", Vector3(1.1, 1.12, 1.1), 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(cr, "scale", Vector3.ONE, 0.12)
	_vidro_3d(centro, 40, 7.0, Color(0.8, 0.5, 1.0, 0.85), Color(0.5, 0.15, 0.75))
	_faiscas(centro, Color(0.95, 0.75, 1.0), 22)
	_poeira_terra(p + Vector3(0, 0.05, 0.3), 10, 2.4)
	_luz(centro + Vector3(0, 0.4, 0.6), LILAS, 9.0, 5.0, 0.5)
	_recuo_heroi(id, 0.35)
	if principal:
		anim.tremer(12, 18)
	# segura, racha e estoura; os cacos voam e uma chuva de cristais cai do alto
	await get_tree().create_timer(0.55).timeout
	if not is_instance_valid(grupo):
		return
	for cr in grupo.get_children():
		_tremer_no(cr, 0.18, 0.03)
	await get_tree().create_timer(0.2).timeout
	_vidro_3d(centro, 60, 9.0, Color(0.85, 0.6, 1.0, 0.85), Color(0.5, 0.15, 0.75))
	_faiscas(centro + Vector3(0, 0.3, 0), Color(1.0, 0.85, 1.0), 26)
	_luz(centro, Color(0.9, 0.7, 1.0), 8.0, 5.0, 0.3)
	if principal:
		_clarao(Color(0.85, 0.6, 1.0), 0.25, 0.2)
		anim.tremer(6, 10)
	for c in grupo.get_children():
		var c3 := c as Node3D
		var lado := signf(c3.position.x) if absf(c3.position.x) > 0.05 else (1.0 if randf() > 0.5 else -1.0)
		var alvo := c3.position + Vector3(lado * randf_range(1.2, 2.8), randf_range(0.8, 2.0), randf_range(0.2, 1.0)) * esc
		var tw := c3.create_tween().set_parallel()
		tw.tween_property(c3, "position", alvo, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c3, "rotation", c3.rotation + Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), 0.7)
		tw.tween_property(c3, "scale", Vector3.ONE * randf_range(0.2, 0.5), 0.7)
		tw.chain().tween_property(c3, "position:y", alvo.y - 3.0 * esc, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	get_tree().create_timer(1.2).timeout.connect(grupo.queue_free)
	_chuva_cacos(p)
	if _matriarca_furiosa():
		# furia: uma segunda onda de chuva, mais pesada, e o chao estoura de novo sob o heroi
		get_tree().create_timer(0.55).timeout.connect(_chuva_cacos.bind(p))
		get_tree().create_timer(1.0).timeout.connect(_espinhos_em_volta.bind(id, p + Vector3(0, 0.7 * esc, 0.3), 5))

func _chuva_cacos(p: Vector3) -> void:
	# a "chuva": cristais pontudos de verdade caem do alto (de fora da tela) em cima do heroi, em ondas,
	# com ponta para baixo e rastro de luz; cada um crava no chao e estoura em cacos e faiscas
	var esc: float = anim.escala
	var n := 9
	for k in n:
		var atraso := 0.06 + 0.09 * float(k) + randf_range(0.0, 0.05)
		var alvo := p + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.2, 0.6)) * esc
		if k % 3 == 0:
			alvo = p + Vector3(randf_range(-0.15, 0.15), 0.0, 0.35)   # alguns caem bem em cima do heroi
		get_tree().create_timer(atraso).timeout.connect(_cristal_cai.bind(alvo, randf_range(0.8, 1.3)))

func _cristal_cai(alvo: Vector3, tam: float) -> void:
	var esc: float = anim.escala
	var g := Node3D.new()
	cena.add_child(g)
	var alto := 0.75 * esc * tam
	var cr := _prisma_cristal(g, alto, 0.13 * esc * tam, _mat_cristal(randf() < 0.5))
	cr.rotation.x = PI   # ponta para baixo
	cr.position.y = alto * 0.5
	# rastro de luz atras do cristal
	var lin := GradientTexture2D.new()
	lin.width = 16
	lin.height = 4
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	lin.gradient = gr
	var rastro := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.12 * esc * tam, 2.2)
	q.material = _mat_brilho(Color(1.2, 0.7, 1.8, 0.6), lin)
	rastro.mesh = q
	g.add_child(rastro)
	rastro.position.y = alto + 1.1
	var inclina := randf_range(-0.25, 0.25)
	g.rotation.z = inclina
	var topo := alvo + Vector3(-sin(inclina) * 8.0, 8.0, 0)
	g.global_position = topo
	var tw := g.create_tween()
	tw.tween_property(g, "global_position", alvo, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_cristal_crava.bind(g, alvo, tam))

func _cristal_crava(g: Node3D, alvo: Vector3, tam: float) -> void:
	var esc: float = anim.escala
	_vidro_3d(alvo + Vector3(0, 0.15, 0.1), int(10 * tam), 4.0, Color(0.85, 0.6, 1.0, 0.85), Color(0.5, 0.15, 0.75))
	_faiscas(alvo + Vector3(0, 0.2, 0.2), Color(1.0, 0.85, 1.0), 8)
	_poeira_terra(alvo, 3, 1.4)
	_luz(alvo + Vector3(0, 0.4, 0.4), LILAS, 3.0, 3.0, 0.2)
	anim.tremer(2, 4)
	# fica cravado um instante e estilhaca
	for c in g.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is QuadMesh:
			c.queue_free()
	var tw := g.create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(g, "scale", Vector3(1.3, 0.05, 1.3), 0.1).set_ease(Tween.EASE_IN)
	tw.tween_callback(_vidro_3d.bind(alvo + Vector3(0, 0.2, 0.1), 8, 3.0, Color(0.85, 0.6, 1.0, 0.85), Color(0.5, 0.15, 0.75)))
	tw.tween_callback(g.queue_free)

func _sombra_chao(a: Vector3, b: Vector3, largura: float) -> MeshInstance3D:
	if _tex_sombra == null:
		_tex_sombra = GradientTexture2D.new()
		_tex_sombra.fill = GradientTexture2D.FILL_RADIAL
		_tex_sombra.fill_from = Vector2(0.5, 0.5)
		_tex_sombra.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 1))
		g.set_color(1, Color(0, 0, 0, 0))
		_tex_sombra.gradient = g
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	m.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_texture = _tex_sombra
	mt.albedo_color = Color(0.08, 0.02, 0.12, 0.45)
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	_sombra_cresce(1.0, m, a, b, largura)
	return m

func _sombra_cresce(t: float, m: MeshInstance3D, a: Vector3, b: Vector3, largura := -1.0) -> void:
	if not is_instance_valid(m):
		return
	if largura > 0.0:
		m.set_meta("larg", largura)
	var l: float = m.get_meta("larg", 1.0)
	var fim := a.lerp(b, t)
	var d := fim - a
	m.global_position = a + d * 0.5
	m.rotation.y = -atan2(d.z, d.x)
	m.scale = Vector3(maxf(d.length(), 0.05) + l * 0.5, 1, l)

func _casulo(alvo: Vector3, esc: float) -> void:
	if sh_casulo == null:
		sh_casulo = Shader.new()
		sh_casulo.code = SH_CASULO
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 24
	sm.rings = 16
	m.mesh = sm
	var mt := ShaderMaterial.new()
	mt.shader = sh_casulo
	mt.set_shader_parameter("enrola", 0.0)
	mt.set_shader_parameter("opac", 0.95)
	mt.set_shader_parameter("rasga", 0.0)
	mt.render_priority = 16
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = Vector3(alvo.x - 0.02 * esc, alvo.y - 0.12 * esc, alvo.z + 0.1)
	m.scale = Vector3(0.8, 1.4, 0.6) * esc
	var sb := _sombra_chao(Vector3(alvo.x - 0.5 * esc, 0.02, alvo.z), Vector3(alvo.x + 0.5 * esc, 0.02, alvo.z), 0.7 * esc)
	sb.material_override.albedo_color.a = 0.0
	var tsb := sb.create_tween()
	tsb.tween_property(sb.material_override, "albedo_color:a", 0.45, 0.3)
	tsb.tween_interval(1.0)
	tsb.tween_property(sb.material_override, "albedo_color:a", 0.0, 0.3)
	tsb.tween_callback(sb.queue_free)
	var tw := m.create_tween()
	tw.tween_property(mt, "shader_parameter/enrola", 1.0, 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "scale", Vector3(0.72, 1.45, 0.55) * esc, 0.3)
	tw.tween_interval(1.0)
	# rasga e solta fiapos
	tw.tween_property(mt, "shader_parameter/rasga", 0.6, 0.15)
	tw.tween_callback(_teia_rasga.bind(alvo))
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 0.15)
	tw.parallel().tween_property(m, "scale", Vector3(1.0, 1.65, 0.8) * esc, 0.15)
	tw.tween_callback(m.queue_free)

# sem impacto: a rede so prende. O foco e o atraso: o heroi fica preso, lento, e a HUD continua na tela
# para a linha do tempo mostrar que ele atrasou.
func _teia_gruda(alvo: Vector3, heroi: String, _rede: Node3D) -> void:
	var esc: float = anim.escala
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		var s3: AnimatedSprite3D = sh
		s3.speed_scale = 0.25
		s3.modulate = Color(0.85, 0.82, 0.95)
		_tremer_no(s3, 1.1, 0.012 * esc)
		get_tree().create_timer(1.4).timeout.connect(_teia_solta.bind(s3))
		_texto_status(alvo + Vector3(0, 1.0 * esc, 0.5), "LENTO", Color(0.85, 0.75, 1.0))

func _teia_solta(s3: AnimatedSprite3D) -> void:
	if is_instance_valid(s3):
		s3.speed_scale = 1.0
		s3.modulate = Color.WHITE

# fiapos de teia caindo quando a rede rasga
func _teia_rasga(alvo: Vector3) -> void:
	var esc: float = anim.escala
	var pt := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.22) * esc
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(1.2, 1.15, 1.3, 0.85)
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.no_depth_test = true
	q.material = mt
	pt.mesh = q
	pt.one_shot = true
	pt.explosiveness = 0.9
	pt.amount = 24
	pt.lifetime = 0.9
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pt.emission_sphere_radius = 0.6 * esc
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 180.0
	pt.initial_velocity_min = 0.5
	pt.initial_velocity_max = 1.6
	pt.gravity = Vector3(0, -3.0, 0)
	pt.angular_velocity_min = -200.0
	pt.angular_velocity_max = 200.0
	cena.add_child(pt)
	pt.global_position = alvo
	pt.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pt.queue_free)

# texto de status curto subindo em cima do heroi (pixel art: fonte com contorno)
func _texto_status(pos: Vector3, txt: String, cor: Color) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font_size = 64
	l.outline_size = 16
	l.modulate = cor
	l.outline_modulate = Color(0.1, 0.05, 0.15)
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 20
	cena.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "global_position", pos + Vector3(0, 0.5, 0), 0.9).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tw.tween_callback(l.queue_free)

func _impacto_matriarca(alvo: Vector3, heroi: String) -> void:
	_quadro_impacto("matriarca_cristalina", alvo)
	# estilhacos de cristal roxo de verdade (3D, girando e brilhando) e faiscas
	_vidro_3d(alvo + Vector3(0, 0, 0.3), 70, 7.0, Color(0.8, 0.45, 1.0, 0.85), Color(0.5, 0.15, 0.75))
	_vidro_3d(alvo + Vector3(0, 0.2, 0.4), 30, 3.5, Color(0.95, 0.8, 1.0, 0.9), Color(0.6, 0.3, 0.9))
	_faiscas(alvo + Vector3(0, 0, 0.3), Color(0.9, 0.7, 1.0), 30)
	_clarao(Color(0.8, 0.5, 1.0), 0.35, 0.18)
	_luz(alvo + Vector3(0, 0, 0.8), Color(0.75, 0.45, 1.0), 10.0, 6.0, 0.3)
	anim.tremer(8, 12)
	_recuo_heroi(heroi, 0.45)
	get_tree().create_timer(1.1).timeout.connect(_foco_miniboss.bind(false))

func _madeira_3d(c: Vector3, qtd: int, vel: float) -> void:
	var esc: float = anim.escala
	var pt := CPUParticles3D.new()
	pt.emitting = false
	var bx := BoxMesh.new()
	bx.size = Vector3(0.14, 0.04, 0.04) * esc
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color("#8a5f3e")
	mt.roughness = 1.0
	bx.material = mt
	pt.mesh = bx
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.amount = qtd
	pt.lifetime = 0.8
	pt.direction = Vector3(-0.3, 1, 0)
	pt.spread = 60.0
	pt.initial_velocity_min = vel * 0.5 * esc
	pt.initial_velocity_max = vel * esc
	pt.gravity = Vector3(0, -14.0, 0)
	pt.angular_velocity_min = -720.0
	pt.angular_velocity_max = 720.0
	pt.particle_flag_rotate_y = true
	pt.scale_amount_min = 0.6
	pt.scale_amount_max = 1.3
	cena.add_child(pt)
	pt.global_position = c
	pt.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pt.queue_free)

func _tonto(heroi: Node3D, cabeca: Vector3, dur: float) -> void:
	# 3 estrelinhas em pixel art girando em elipse acima da cabeca (presas ao heroi)
	var esc: float = anim.escala
	var roda := Node3D.new()
	heroi.add_child(roda)
	roda.global_position = cabeca   # presa ao heroi: acompanha o recuo
	for i in 3:
		var e := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(7, 7) * 0.025 * esc * 2.0
		e.mesh = q
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mt.albedo_texture = _tex_estrelinha()
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mt.render_priority = 14
		e.material_override = mt
		roda.add_child(e)
		e.set_meta("fase", TAU * i / 3.0)
	var tw := roda.create_tween()
	tw.tween_method(_girar_tonto.bind(roda), 0.0, dur * 9.0, dur)
	tw.tween_callback(roda.queue_free)

func _girar_tonto(ang: float, roda: Node3D) -> void:
	var esc: float = anim.escala
	var passo: float = floorf(ang * 12.0 / 9.0)   # gira em passos (12 fps, como o sprite)
	var a: float = passo * 9.0 / 12.0
	for e in roda.get_children():
		var f: float = e.get_meta("fase")
		e.position = Vector3(cos(a + f) * 0.3 * esc, sin(a + f) * 0.07 * esc, sin(a + f) * 0.1)

func _impacto_agua(c: Vector3, heroi: String, forca: float, pausa := true) -> void:
	var esc: float = anim.escala
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	var pe: Vector3 = ((sh as Node3D).get_parent() as Node3D).global_position if sh else c - Vector3(0, 1.0, 0)
	# pixel art: esguicho de agua em leque (arcos de liquido que se quebram em gotas), um estouro menor
	# no ponto do golpe e as gotas
	_esguicho_agua(c + Vector3(0, 0, 0.35), 2.8 * forca, 0.6, 1.0)
	_respingo_agua(c, 0.2 * forca, 0.3, int(26 * forca), 6.5, 75.0)
	# 3D: clarao branco de entrada, gotas pesadas, nevoa de borrifo e anel de agua (origem no pe, golpe a 0,7 m)
	_fx3("agua_impacto", pe + Vector3(0, 0, 0.35), {"scale": 1.4 * forca})
	# a agua cai aos pes dele: jato e gotinhas subindo e voltando, nevoa baixa (sem aneis no chao)
	get_tree().create_timer(0.1).timeout.connect(_fx3.bind("agua_respingo_chao", pe + Vector3(0, 0.03, 0.4), {"scale": 1.8 * forca}))
	# o heroi fica escorrendo agua por um instante
	if sh:
		_escorrer_agua(sh as Node3D, 0.9)
	_luz(c + Vector3(0, 0, 0.6), Color(0.5, 0.8, 1.0), 6.0 * forca, 4.0, 0.2)
	if pausa:
		_hit_stop(0.05 * forca)
	anim.tremer(3 * forca, 6)
	_recuo_heroi(heroi, 0.25 * forca)

func _escorrer_agua(no: Node3D, dur: float) -> void:
	var esc: float = anim.escala
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("agua", "#e8fbff", "#5fb8f0", "#2f7fd0", "#1d4d8f")
	no.add_child(pt)
	pt.position = Vector3(0, 0.1 * esc, 0.15)
	pt.local_coords = false
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(0.35, 0.6, 0.05) * esc
	pt.amount = 22
	pt.lifetime = 0.55
	pt.explosiveness = 0.0
	pt.direction = Vector3(0, -1, 0)
	pt.spread = 8.0
	pt.initial_velocity_min = 0.2
	pt.initial_velocity_max = 0.6
	pt.gravity = Vector3(0, -9.0, 0)
	pt.scale_amount_min = 0.45
	pt.scale_amount_max = 0.75
	pt.emitting = true
	get_tree().create_timer(dur).timeout.connect(_parar_particulas.bind(pt))
	get_tree().create_timer(dur + 0.8).timeout.connect(pt.queue_free)

# o heroi atingido e empurrado para tras (para a direita) e volta
func _recuo_heroi(heroi: String, dist: float) -> void:
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh == null:
		return
	var no := (sh as Node3D).get_parent() as Node3D
	var base := no.global_position
	var tw := no.create_tween()
	tw.tween_property(no, "global_position", base + Vector3(dist * anim.escala, 0, 0), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(no, "global_position", base, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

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
