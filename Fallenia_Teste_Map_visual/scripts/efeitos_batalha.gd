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
	# Rei Tritao: com o campo de cura ativo, todo comeco de turno dele cura 8% (ate a Balada da Perola cortar);
	# na propria Regeneracao a cura vem no pico do anel
	if k == "TritaoRei:inicio":
		# este turno dele esta com a cura bloqueada pela Balada?
		_turno_sem_cura = _bloqueio_cura > 0
		if d.get("acao", "") != "regeneracao":
			tique_cura_rei(int(d.get("k", 0)))
	elif k == "TritaoRei:fim_acao" and _turno_sem_cura:
		_passar_turno_bloqueio(int(d.get("k", 0)))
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
	elif k == "TritaoRei:inicio" and d.get("acao", "") == "ataque":
		_foco_miniboss(true)
		_carga_tridente(d)
	elif k == "TritaoRei:ataque": _tridente_rei(d)
	elif k == "TritaoRei:inicio" and d.get("acao", "") == "maremoto": _maremoto_carga(d)
	elif k == "TritaoRei:maremoto": _maremoto(d)
	elif k == "TritaoRei:inicio" and d.get("acao", "") == "regeneracao": _regen_rei(d)
	elif k == "TritaoRei:inicio" and d.get("acao", "") == "invocar": _invocar_rei_carga(d)
	elif k == "TritaoRei:invocar": _invocar_rei_ordem(d)
	elif k == "tritao_invocado:renasce": _renascer_espuma(d)
	elif k == "TritaoRei:inicio_fase2": _furia_rei(d)
	elif k == "TritaoRei:break": _break_rei(d)
	elif k == "TritaoRei:inicio_libertar": _libertar_rei(d)
	elif k == "TritaoRei:entrada": _entrada_rei(d)
	elif k == "tritao_invocado:some": _tritao_some(d)
	elif k == "mikalel:balada":
		_desfazer_campo_cura()
		bloquear_cura_rei(int(d.get("k", 0)), int(d.get("turnos", 2)))   # 3 com Encore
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
		_estouro_veneno(Vector3(c.x, 0.04, c.z + 0.3), 1.2, 4, 0.05)
		_bolhas_x(c)
	else:
		_px("fallenia/corte_x_veneno", c + Vector3(0, 0, 0.5), 2.0, false)
		_fx3("x_veneno", c + Vector3(0, 1.4, 0.6), {"scale": 1.6})
		_estouro_veneno(Vector3(c.x, 0.04, c.z + 0.3), 1.2, 4, 0.05)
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
var _qi_orig := -1.0   # tempo normal enquanto a camera lenta do quadro de impacto esta ativa
func _hit_stop_quando_quadro(n, dur: float) -> void:
	# o tempo normal de verdade (se ja houver uma congelada ou outra camera lenta, nao pega o tempo dela)
	var orig := _hs_base if _hs_n > 0 else (_qi_orig if _qi_orig > 0.0 else Engine.time_scale)
	_qi_orig = orig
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
					_qi_orig = -1.0
					if _hs_n == 0:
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
		if _hs_n == 0:
			Engine.time_scale = clampf(0.035 / passo, 0.05, orig) if orig > 0.1 else orig
	_qi_orig = -1.0
	if _hs_n == 0:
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
		# durante a camera lenta do quadro de impacto, o tempo normal e o de antes dela
		_hs_base = _qi_orig if _qi_orig > 0.0 else Engine.time_scale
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
	furacao_nuvem = _fumaca_veneno(Vector3(c.x, 0.1, c.z + 0.3), 1.3, true)
	_poca_veneno(Vector3(c.x, 0.04, c.z + 0.3), 1.6, 3.5)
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
		_estouro_veneno(Vector3(c.x, 0.04, c.z + 0.3), 1.4, 5, 0.0)
		if furacao_nuvem and is_instance_valid(furacao_nuvem):
			var nv := furacao_nuvem
			get_tree().create_timer(0.8).timeout.connect(func(): if is_instance_valid(nv): (nv as CPUParticles3D).emitting = false)
			get_tree().create_timer(3.5).timeout.connect(func(): if is_instance_valid(nv): nv.queue_free())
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
	# cacos de cristal 3D (padrao do casulo) sugados para o machado, girando, em ondas
	for onda in 6:
		get_tree().create_timer(0.05 + onda * 0.16).timeout.connect(_cacos_sugados.bind(topo, 6))
	# faiscas de gelo alongadas convergindo para o machado
	var fa := _faiscas_gelo_leque(esc)
	fa.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	fa.emission_sphere_radius = 1.8 * esc
	fa.direction = Vector3.ZERO
	fa.spread = 0.0
	fa.initial_velocity_min = 0.0
	fa.initial_velocity_max = 0.0
	fa.gravity = Vector3.ZERO
	fa.radial_accel_min = -26.0 * esc
	fa.radial_accel_max = -18.0 * esc
	fa.explosiveness = 0.0
	fa.lifetime = 0.4
	fa.amount = 36
	cena.add_child(fa)
	fa.global_position = topo
	fa.emitting = true
	carga_nos.append(fa)
	# aneis de gelo fechando no machado, cada vez mais rapidos
	for i in 4:
		get_tree().create_timer(0.1 + i * 0.28 - i * i * 0.03).timeout.connect(_anel_fechando.bind(topo, 3.2 * esc - i * 0.3 * esc))

func _cacos_sugados(topo: Vector3, qtd: int, ult := false, raio := 1.0) -> void:
	if (aval_nos if ult else carga_nos).is_empty():
		return
	var esc: float = anim.escala
	for k in qtd:
		var caco := MeshInstance3D.new()
		caco.mesh = _malha_caco(randf_range(0.05, 0.11) * esc)
		var mt := _mat_casulo()
		mt.set_shader_parameter("opac", 0.3)
		caco.material_override = mt
		caco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(caco)
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.8, 1), randf_range(-0.3, 1)).normalized()
		caco.global_position = topo + dir * randf_range(1.4, 2.1) * esc * raio
		caco.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var dur := randf_range(0.28, 0.42)
		var tw := caco.create_tween().set_parallel()
		tw.tween_property(caco, "global_position", topo, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(caco, "rotation", caco.rotation + Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)), dur)
		tw.tween_property(caco, "scale", Vector3.ONE * 0.2, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(caco.queue_free)

func _anel_fechando(c: Vector3, tam: float) -> void:
	if carga_nos.is_empty():
		return
	_luz(c + Vector3(0, 0, 0.5), GELO, 3.0, 3.0, 0.15)
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	var ma := ShaderMaterial.new()
	ma.shader = _sh("anel")
	ma.set_shader_parameter("vel", 1.6)
	ma.set_shader_parameter("forca", 1.3)
	ma.render_priority = 9
	q.material = ma
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c + Vector3(0, 0, 0.3)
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
	# a estrela no machado: o frio "trava" um instante e estoura em cristais transparentes
	var esc: float = anim.escala
	_luz(topo + Vector3(0, 0, 0.4), Color(0.85, 0.98, 1.0), 10.0, 4.0, 0.3)
	_estrela_cristal(topo + Vector3(0, 0, 0.3), esc)
	_anel_chao_gelo(pe + Vector3(0, 0.08, 0.3), 3.0 * esc)
	_clarao(Color(0.8, 0.95, 1.0), 0.15, 0.1)
	_hit_stop(0.1)
	anim.tremer(3, 8)

func _retaliacao_golpe(d: Dictionary) -> void:
	_fim_carga()
	var esc: float = anim.escala
	var chao: Vector3 = d.get("chao", d.pos)
	chao += Vector3(0, 0.05, 0.45)
	# o chao congela a partir do golpe e uma coroa de cristais transparentes irrompe sob o alvo
	# (padrao do gelo do Lucratis: mesmo cristal do casulo); logo estoura em cacos 3D que ficam no chao
	_chao_congelando(chao)
	_erupcao_gelo_lucratis(chao, esc)
	var fa := _faiscas_gelo_leque(esc)
	cena.add_child(fa)
	fa.global_position = chao + Vector3(0, 0.4 * esc, 0)
	fa.one_shot = true
	fa.amount = 26
	fa.explosiveness = 0.6
	fa.emission_sphere_radius = 0.9 * esc
	fa.emitting = true
	get_tree().create_timer(1.2).timeout.connect(fa.queue_free)
	_anel_chao_gelo(chao + Vector3(0, 0.1, 0), 4.5 * esc)
	_nevoa_gelo(chao + Vector3(0, 0.4 * esc, 0.2), esc)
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
			var spr_a = anim._spr_inimigo(k)
			if spr_a:
				var tws := (spr_a as Node).create_tween()
				tws.tween_property(spr_a, "modulate", Color(0.62, 0.86, 1.3), 0.06)
				tws.tween_interval(0.5)
				tws.tween_property(spr_a, "modulate", Color(1, 1, 1), 0.4)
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
	# cacos de cristal 3D (padrao do gelo) sugados para ele em ondas, e faiscas de gelo convergindo
	var fa := _faiscas_gelo_leque(esc)
	fa.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	fa.emission_sphere_radius = 2.6 * esc
	fa.direction = Vector3.ZERO
	fa.spread = 0.0
	fa.initial_velocity_min = 0.0
	fa.initial_velocity_max = 0.0
	fa.gravity = Vector3.ZERO
	fa.radial_accel_min = -24.0 * esc
	fa.radial_accel_max = -16.0 * esc
	fa.explosiveness = 0.0
	fa.lifetime = 0.55
	fa.amount = 50
	cena.add_child(fa)
	fa.global_position = corpo
	fa.emitting = true
	aval_nos.append(fa)
	var luz := OmniLight3D.new()
	luz.light_color = GELO
	luz.omni_range = 6.0
	luz.light_energy = 0.0
	cena.add_child(luz)
	luz.global_position = corpo + Vector3(0, 0, 0.8)
	var tl := luz.create_tween()
	tl.tween_property(luz, "light_energy", 3.5, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	aval_nos.append(luz)
	for onda in 11:
		get_tree().create_timer(0.05 + onda * 0.17).timeout.connect(_cacos_sugados.bind(corpo, 7, true, 1.4))
	# o chao congela embaixo dele e fica ate o salto
	_chao_congelando(pe + Vector3(0, 0, 0.3), 0.8, 1.6)
	# pulsos no chao no ritmo da aura do sprite (o loop da carga dura 1 s)
	for i in 2:
		get_tree().create_timer(0.05 + i * 1.0).timeout.connect(_pulso_carga_ult.bind(pe, corpo, i))

func _pulso_carga_ult(pe: Vector3, corpo: Vector3, i: int) -> void:
	if aval_nos.is_empty():
		return
	var esc: float = anim.escala
	_anel_chao_gelo(pe + Vector3(0, 0.1, 0.3), (4.0 + i * 1.6) * esc)
	_estrela_cristal(corpo + Vector3(0, 0, 0.4), esc * (0.7 + i * 0.3))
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
	# o gelo dos pes estoura em cacos 3D no impulso do salto
	var esc: float = anim.escala
	_cacos_estouro(pe + Vector3(0, 0.1, 0.4), 16, esc)
	_anel_chao_gelo(pe + Vector3(0, 0.08, 0.4), 3.4 * esc)
	_nevoa_gelo(pe + Vector3(0, 0.3 * esc, 0.4), esc)
	anim.tremer(5, 10)

func _avalanche_estrela(d: Dictionary) -> void:
	var topo: Vector3 = d.topo
	_luz(topo + Vector3(0, 0, 0.5), Color(0.85, 0.98, 1.0), 14.0, 6.0, 0.35)
	_estrela_cristal(topo + Vector3(0, 0, 0.3), anim.escala * 1.5)
	_clarao(Color(0.8, 0.95, 1.0), 0.2, 0.12)
	_hit_stop(0.12)

func _avalanche_impacto(d: Dictionary) -> void:
	var esc: float = anim.escala
	var chao: Vector3 = d.get("chao", d.pos)
	chao += Vector3(0, 0.05, 0.45)
	var centro: Vector3 = d.pos
	# o golpe principal: quadro de impacto
	_quadro_impacto("lucratis", chao + Vector3(0, 1.0, 0.1))
	# o chao congela grande, uma coroa de cristais transparentes irrompe no golpe e estoura em cacos 3D,
	# aneis de gelo abrindo bem largos (padrao do gelo do Lucratis)
	_chao_congelando(chao, 1.6, 2.6)
	_erupcao_gelo_lucratis(chao + Vector3(-0.6, 0, 0), esc, 14, 1.25, 0.65)
	_cacos_estouro(chao + Vector3(-0.3, 0.2, 0), 22, esc)
	_anel_chao_gelo(chao + Vector3(0, 0.12, 0), 9.0 * esc)
	get_tree().create_timer(0.1).timeout.connect(_anel_chao_gelo.bind(chao + Vector3(0, 0.12, 0), 14.0 * esc))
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
	var esc: float = anim.escala
	_chao_congelando(p, 0.55, 2.2)
	_erupcao_gelo_lucratis(p, esc, 5, 0.7, 0.45 + i * 0.04)
	_nevoa_gelo(p + Vector3(0, 0.3 * esc, 0.2), esc * 0.8)
	_luz(p + Vector3(0, 1.0, 0.8), GELO, 6.0, 5.0, 0.25)
	anim.tremer(4, 4)

# geada organica crescendo das bordas da tela (fica abaixo da HUD), como gelo de verdade no vidro
const SH_GEADA := """shader_type canvas_item;
// geada realista: contorno irregular avancando das bordas, veios de cristal ramificados (fbm cristado
// com dominio torcido), o fundo desfocado e distorcido por baixo, a tela inteira esfriando.
// quebra: rachaduras acendem e a geada se solta (os cacos 2D voam no codigo)
uniform float gelo = 0.0;
uniform float quebra = 0.0;
uniform float aspecto = 1.777;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
float h1(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p){ p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), u.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p){
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 5; k++) { v += a * ruido(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}
// veios: fbm "cristado" (1 - |ruido|) -> linhas finas e ramificadas como cristal de geada
float veios(vec2 p){
	float v = 0.0; float a = 0.6;
	for (int k = 0; k < 5; k++) {
		float n = 1.0 - abs(ruido(p) * 2.0 - 1.0);
		v += a * pow(n, 9.0);
		p = p * 2.17 + vec2(3.1, 1.3); a *= 0.62;
	}
	return v;
}
float borda_uv(vec2 uv){ return min(min(uv.x, 1.0 - uv.x) * aspecto, min(uv.y, 1.0 - uv.y)); }
void fragment(){
	vec2 q = UV * vec2(aspecto, 1.0);
	// distancia em forma de vinheta: fina no meio das bordas, mais grossa nos cantos (oval)
	float d_ret = borda_uv(UV);
	float d_oval = (1.0 - length((UV - 0.5) * vec2(aspecto, 1.0) / vec2(aspecto * 0.5, 0.5) * 0.72)) * 0.55;
	float d = min(d_ret, max(d_oval, 0.0) + d_ret * 0.35);
	// dominio torcido: os cristais crescem tortos, como samambaia de gelo
	vec2 w = q * 3.0 + vec2(fbm(q * 2.5 + TIME * 0.03), fbm(q * 2.5 + 7.3 - TIME * 0.02)) * 1.6;
	float nv = fbm(q * 4.0);
	// frente da geada: avanca com gelo, irregular e respirando devagar
	float alcance = gelo * 0.4;
	float frente = alcance * (0.55 + 0.75 * fbm(q * 2.2 + vec2(0.0, TIME * 0.04)));
	float cobre = 1.0 - smoothstep(frente - 0.05, frente + 0.01, d);
	float denso = 1.0 - smoothstep(0.0, max(frente, 0.001), d);   // mais grosso perto da borda
	float fios = veios(w);
	float fios_finos = veios(w * 2.6 + 4.0);
	// a geada ralinha fora da frente: so os veios mais fortes avancam um pouco alem dela
	float ponta = (1.0 - smoothstep(frente, frente + 0.08, d)) * smoothstep(0.55, 0.9, fios) * step(0.001, gelo);
	float m = clamp(cobre * (0.45 + 0.55 * denso) + ponta * 0.25, 0.0, 1.0);
	// fundo: desfocado e torto por baixo do gelo
	vec2 tort = (vec2(fbm(w + 2.0), fbm(w + 5.0)) - 0.5) * 0.03 * m;
	vec3 nitido = texture(tela, SCREEN_UV).rgb;
	vec3 fosco = textureLod(tela, SCREEN_UV + tort, 3.0 * m).rgb;
	float cinza = dot(nitido, vec3(0.3, 0.59, 0.11));
	// a tela toda esfria: menos cor, puxando para azul
	vec3 frio = mix(nitido, vec3(cinza) * vec3(0.82, 0.95, 1.12), 0.25 * gelo);
	// cor da geada: branco azulado, leitoso onde e grosso, com veios brilhantes
	vec3 cor_gelo = mix(vec3(0.55, 0.72, 0.85), vec3(0.88, 0.95, 1.0), clamp(nv * 0.8 + denso * 0.5, 0.0, 1.0));
	vec3 c = mix(fosco * vec3(0.75, 0.9, 1.05), cor_gelo, clamp(0.35 + denso * 0.45 + nv * 0.2, 0.0, 0.92) * m);
	// textura granulada de cristal (flocos e escamas finas, como o gelo do video)
	float grao = fbm(q * 38.0 + w * 0.5);
	float flocos = smoothstep(0.55, 0.8, fbm(q * 18.0 - w));
	c = mix(c, vec3(0.92, 0.97, 1.0), (grao * 0.35 + flocos * 0.35) * m * (0.4 + 0.6 * denso));
	c *= 0.9 + 0.2 * grao;
	c += vec3(0.85, 0.95, 1.0) * (fios * 0.18 + fios_finos * 0.1) * m * cobre;
	// rede fina de cristais nitidos (bordas de celulas pequenas, tortas pelo dominio): gelo de verdade
	vec2 pc = (q + (vec2(fbm(w * 0.7), fbm(w * 0.7 + 3.0)) - 0.5) * 0.08) * 26.0;
	vec2 ic = floor(pc);
	float c1 = 9.0; float c2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = ic + vec2(float(x), float(y));
		float dd = length(pc - g - h2(g));
		if (dd < c1) { c2 = c1; c1 = dd; } else if (dd < c2) { c2 = dd; }
	}
	float rede = 1.0 - smoothstep(0.0, 0.025, c2 - c1);
	float mancha = smoothstep(0.5, 0.75, fbm(q * 3.5 + 11.0));
	c += vec3(0.9, 0.97, 1.0) * rede * m * cobre * mancha * (0.08 + 0.2 * denso);
	// cintilas redondas e raras, piscando
	vec2 cp = q * 90.0;
	vec2 cc = floor(cp);
	float cint = step(0.975, h1(cc)) * (1.0 - smoothstep(0.0, 0.18, length(fract(cp) - 0.5))) * (0.5 + 0.5 * sin(TIME * 5.0 + h1(cc) * 30.0));
	c += vec3(1.0) * cint * m * cobre * 0.9;
	c = mix(frio, c, m);
	// quebra: rachaduras grandes acendem e a geada se solta
	vec2 pq = q * 7.0;
	vec2 ip = floor(pq);
	float f1 = 9.0; float f2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = ip + vec2(float(x), float(y));
		float dd = length(pq - g - h2(g));
		if (dd < f1) { f2 = f1; f1 = dd; } else if (dd < f2) { f2 = dd; }
	}
	float racha = 1.0 - smoothstep(0.0, 0.05, f2 - f1);
	c += vec3(0.9, 0.98, 1.0) * racha * cobre * m * smoothstep(0.0, 0.15, quebra) * (1.0 - quebra) * 1.8;
	float a = max(m * 0.95, 0.35 * gelo) * (1.0 - smoothstep(0.3, 1.0, quebra)) * step(0.001, gelo);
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
	# casulo de gelo (qualidade do video de referencia): chao congelando em celulas que brilham, cristais
	# facetados com refracao crescendo em volta do inimigo, aneis girando, faiscas em leque, domo e feixe de luz
	for ip in d.get("inimigos", []):
		prisoes.append(_casulo_gelo(ip))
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
		if is_instance_valid(m):
			_estilhacar_casulo(m)
	prisoes.clear()
	_clarao(Color(0.85, 0.97, 1.0), 0.3, 0.18)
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
		# coroa de cristais transparentes irrompendo sob o inimigo e estourando em cacos 3D (padrao do gelo)
		_chao_congelando(p + Vector3(0, 0.05, 0.3), 0.5 if ultimo else 0.4, 0.8)
		_erupcao_gelo_lucratis(p + Vector3(0, 0.05, 0.3), esc, 9 if ultimo else 7, 1.0 if ultimo else 0.8, 0.55, -40 if atras else 3)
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
const SH_MAREMOTO := """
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
	vec3 c = mix(vec3(0.06, 0.3, 0.55), vec3(0.0, 0.025, 0.08), smoothstep(0.0, 0.6, prof));
	c = mix(c, vec3(0.08, 0.36, 0.55), smoothstep(0.6, 0.95, q.x) * (1.0 - prof));   // verde-agua no labio
	// faixas de corrente subindo pela onda (em pixels)
	float caus = ruido(vec2(q.x * 7.0 - t * 2.2, q.y * 5.0)) * 0.6 + ruido(vec2(q.x * 15.0 - t * 3.0, q.y * 11.0)) * 0.4;
	float faixa = step(0.6, caus) - step(0.67, caus);
	c = mix(c, vec3(0.3, 0.65, 0.9), faixa * 0.8 * (1.0 - prof * 0.6));
	// veios dourados do poder do Rei correndo dentro da agua
	float veio = ruido(vec2(q.x * 11.0 + t * 1.5, q.y * 7.0 - t * 0.7));
	float ouro = (step(0.5, veio) - step(0.53, veio)) * smoothstep(0.15, 0.6, prof);
	c = mix(c, vec3(1.3, 0.9, 0.3), ouro * 0.9);
	// espuma: faixa branca na superficie, mais grossa na crista, quebrada em pixels
	float larg = mix(0.07, 0.42, smoothstep(0.4, 0.9, q.x));
	float n = h2(g + vec2(0.0, floor(TIME * 12.0) * 13.0));
	float espuma = step(prof, larg * (0.6 + 0.6 * n));
	float bolhas = step(0.93, n) * step(prof, larg * 2.2);   // bolinhas soltas abaixo da espuma
	vec3 branco = mix(vec3(0.62, 0.84, 0.95), vec3(0.9, 0.97, 1.0), step(prof, larg * 0.5));
	c = mix(c, branco, max(espuma, bolhas));
	// um pouco do fundo atras aparece pela agua
	vec3 atras = texture(tela, SCREEN_UV + vec2(sin(q.y * 30.0 + t * 6.0) * 0.004, 0.0)).rgb;
	c = mix(c, atras * vec3(0.5, 0.8, 1.0), 0.06 * (1.0 - max(espuma, bolhas)));
	// desfazendo: some em blocos de pixel, comecando pela crista (onde bateu) e correndo para a cauda
	vec2 gd = floor(vec2(s * 45.0, UV.y * 13.0));
	if (h2(gd * 1.7 + 5.0) < desfaz * 1.8 - (1.0 - q.x) * 0.8) discard;
	ALBEDO = c;
	ALPHA = opac;
}
"""
var sh_maremoto: Shader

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
	# teia no nivel do video de referencia: fitas de seda 3D disparadas do leque ate o heroi (algumas
	# ficam presas no chao), saia de fios presa no chao em volta dele e fitas enrolando ele em espiral de
	# baixo para cima num casulo translucido (o heroi aparece dentro); depois rasga em fiapos
	var spr: AnimatedSprite3D = d.spr
	var heroi: String = d.get("heroi", "")
	var esc: float = anim.escala
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, 0.6 * esc, 0.4))
	var boca: Vector3 = anim._ponto_quadro(spr, Vector2(238, 114)) + Vector3(0, 0, 0.3)   # ponta do leque de teia
	var pe := Vector3(alvo.x, 0.05, alvo.z)
	var cam0 := get_viewport().get_camera_3d()
	# 1) fitas disparadas: 3 no corpo, 5 cravando no chao em volta dele
	for k in 8:
		var no_corpo := k < 3
		var fim: Vector3
		if no_corpo:
			fim = alvo + Vector3(randf_range(-0.25, 0.25), randf_range(-0.3, 0.35), 0.0) * esc
		else:
			var a := randf_range(-PI * 0.9, PI * 0.9) + PI   # mais do lado de onde a teia vem
			fim = pe + Vector3(cos(a) * randf_range(0.6, 1.4), 0.0, sin(a) * randf_range(0.4, 0.9)) * esc
		# curva aberta: o meio sai para o lado da linha (no plano da tela) e para cima, cada fita para um lado
		var linha := (fim - boca).normalized()
		var para_cam := (cam0.global_position - boca.lerp(fim, 0.5)).normalized() if cam0 else Vector3.BACK
		var perp := linha.cross(para_cam).normalized()
		var lado_k := (1.0 if k % 2 == 0 else -1.0) * randf_range(0.5, 1.5)
		var meio := boca.lerp(fim, randf_range(0.35, 0.6)) + perp * lado_k * esc + Vector3(0, randf_range(0.2, 1.2) * esc, 0)
		var ini := boca + Vector3(randf_range(-0.25, 0.25), randf_range(-0.25, 0.25), 0) * esc
		var pts := _curva_bezier(ini, meio, fim, 30)
		var fita := _fita_teia(pts, randf_range(0.02, 0.045) * esc, randf_range(0.04, 0.07) * esc, "camera")
		var mt: ShaderMaterial = fita.material_override
		var tw := fita.create_tween()
		tw.tween_interval(k * 0.025)
		tw.tween_method(func(v): mt.set_shader_parameter("prog", v), 0.0, 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# o trecho no ar some da boca para o heroi; o pedaco preso no chao fica mais um pouco
		tw.tween_interval(0.35 if no_corpo else 0.9)
		tw.tween_method(func(v): mt.set_shader_parameter("cauda", v), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(fita.queue_free)
	# sombra no chao acompanhando a teia
	var sombra := _sombra_chao(Vector3(boca.x, 0.02, boca.z), Vector3(alvo.x, 0.02, alvo.z), 1.0 * esc)
	var ts := sombra.create_tween()
	ts.tween_method(_sombra_cresce.bind(sombra, Vector3(boca.x, 0.02, boca.z), Vector3(alvo.x, 0.02, alvo.z)), 0.0, 1.0, 0.24)
	ts.tween_interval(0.4)
	ts.tween_property(sombra.material_override, "albedo_color:a", 0.0, 0.2)
	ts.tween_callback(sombra.queue_free)
	# 2) quando chega: prende (lento), saia no chao e casulo enrolando
	var tg := get_tree().create_timer(0.24)
	tg.timeout.connect(_teia_gruda.bind(alvo, heroi, null))
	tg.timeout.connect(_saia_teia.bind(pe, esc))
	tg.timeout.connect(_casulo_fitas.bind(alvo, pe, esc))
	if _matriarca_furiosa():
		get_tree().create_timer(0.4).timeout.connect(_casulo_cristal.bind(alvo, esc))

# pontos de uma curva de bezier quadratica
func _curva_bezier(a: Vector3, c: Vector3, b: Vector3, n: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return pts

# fita de seda ao longo de pontos. "face": "camera" (de frente para a camera), "chao" (deitada) ou
# um Vector3 central para fitas de casulo (a fita fica virada para fora do eixo)
const SH_FITA_TEIA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float prog = 1.0;
uniform float cauda = 0.0;
uniform float opac = 1.0;
uniform float semente = 0.0;
uniform float brilho = 1.0;
void fragment(){
	float u = UV.x;
	if (u > prog || u < cauda) discard;
	float v = abs(UV.y * 2.0 - 1.0);
	// seda: miolo claro, bordas mais escuras, fibras finas ao longo, reflexo lilas correndo
	float fibra = 0.5 + 0.5 * sin(UV.y * 38.0 + sin(u * 23.0 + semente) * 2.0);
	float reflexo = pow(max(0.0, sin(u * 18.0 - TIME * 7.0 + semente)), 12.0);
	vec3 claro = vec3(0.66, 0.63, 0.72);
	vec3 escuro = vec3(0.30, 0.26, 0.40);
	vec3 c = mix(claro, escuro, smoothstep(0.25, 1.0, v));
	c *= 0.82 + 0.18 * fibra;
	c += vec3(0.45, 0.32, 0.65) * reflexo * (1.0 - v);
	float ponta = smoothstep(prog, prog - 0.04, u) * smoothstep(cauda, cauda + 0.04, u);
	ALBEDO = min(c * COLOR.rgb * brilho, vec3(0.9));
	ALPHA = opac * COLOR.a * (0.92 - 0.35 * v) * (0.75 + 0.25 * fibra) * ponta;
}
"""
var sh_fita_teia: Shader

func _fita_teia(pts: PackedVector3Array, larg0: float, larg1: float, face, pr := 15) -> MeshInstance3D:
	if sh_fita_teia == null:
		sh_fita_teia = Shader.new()
		sh_fita_teia.code = SH_FITA_TEIA
	var cam := get_viewport().get_camera_3d()
	var tot := 0.0
	var acum: Array = [0.0]
	for i in range(1, pts.size()):
		tot += pts[i].distance_to(pts[i - 1])
		acum.append(tot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var p := pts[i]
		var tg := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var f: Vector3
		if face is Vector3:
			f = Vector3(p.x - (face as Vector3).x, 0.0, p.z - (face as Vector3).z).normalized()
		elif face == "chao":
			f = Vector3.UP
		else:
			f = (cam.global_position - p).normalized() if cam else Vector3.BACK
		var lado := tg.cross(f).normalized()
		var t: float = float(acum[i]) / maxf(tot, 0.0001)
		var l := lerpf(larg0, larg1, t) * 0.5
		# o lado de tras do casulo fica mais fraco (ve-se o heroi pela frente)
		var cor := Color(1, 1, 1, 1)
		if face is Vector3 and cam:
			var para_cam := (cam.global_position - p)
			para_cam.y = 0.0
			cor.a = 0.45 + 0.55 * clampf(f.dot(para_cam.normalized()) * 0.5 + 0.5, 0.0, 1.0)
		st.set_color(cor)
		st.set_uv(Vector2(t, 0.0))
		st.add_vertex(p - lado * l)
		st.set_color(cor)
		st.set_uv(Vector2(t, 1.0))
		st.add_vertex(p + lado * l)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mt := ShaderMaterial.new()
	mt.shader = sh_fita_teia
	mt.set_shader_parameter("prog", 0.0)
	mt.set_shader_parameter("semente", randf() * 10.0)
	mt.render_priority = pr
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 8.0
	cena.add_child(m)
	m.global_transform = Transform3D.IDENTITY
	return m

# saia de fios presa no chao em volta do heroi: raios tortos + fios cruzados entre eles (nao e um anel)
func _saia_teia(pe: Vector3, esc: float) -> void:
	var n := 11
	var pontas: Array = []
	var meios: Array = []
	for i in n:
		var a := TAU * float(i) / float(n) + randf_range(-0.2, 0.2)
		var comp := randf_range(0.9, 1.9) * esc
		var dirv := Vector3(cos(a), 0, sin(a) * 0.75)
		var fim := pe + dirv * comp
		var meio := pe + dirv * comp * 0.5 + Vector3(randf_range(-0.08, 0.08), 0.0, randf_range(-0.08, 0.08)) * esc
		pontas.append(fim)
		meios.append(pe + dirv * comp * randf_range(0.45, 0.65))
		var pts := _curva_bezier(pe + dirv * 0.12 * esc + Vector3(0, 0.35 * esc, 0), meio + Vector3(0, 0.03, 0), fim, 16)
		var f := _fita_teia(pts, 0.16 * esc, 0.05 * esc, "camera", 12)
		(f.material_override as ShaderMaterial).set_shader_parameter("brilho", 1.25)
		_anima_fita(f, i * 0.015, 0.2, 1.25, 0.4)
	for i in n:
		if randf() < 0.35:
			continue
		var a2: Vector3 = (pontas[i] as Vector3).lerp(pe, 0.18)
		var b2: Vector3 = (pontas[(i + 1) % n] as Vector3).lerp(pe, 0.18)
		var f2 := _fita_teia(_curva_bezier(a2, a2.lerp(b2, 0.5).lerp(pe, 0.12), b2, 8), 0.05 * esc, 0.05 * esc, "camera", 12)
		(f2.material_override as ShaderMaterial).set_shader_parameter("brilho", 1.2)
		_anima_fita(f2, 0.2 + i * 0.01, 0.15, 1.1, 0.4)
	for i in n:
		if randf() < 0.3:
			continue
		var a: Vector3 = meios[i]
		var b: Vector3 = meios[(i + 1) % n]
		var c := a.lerp(b, 0.5).lerp(pe, 0.15)
		var f := _fita_teia(_curva_bezier(a, c, b, 8), 0.06 * esc, 0.06 * esc, "camera", 12)
		(f.material_override as ShaderMaterial).set_shader_parameter("brilho", 1.25)
		_anima_fita(f, 0.15 + i * 0.01, 0.15, 1.15, 0.4)

func _anima_fita(f: MeshInstance3D, atraso: float, cresce: float, fica: float, some: float) -> void:
	var mt: ShaderMaterial = f.material_override
	var tw := f.create_tween()
	tw.tween_interval(atraso)
	tw.tween_method(func(v): mt.set_shader_parameter("prog", v), 0.0, 1.0, cresce).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(fica)
	tw.tween_method(func(v): mt.set_shader_parameter("opac", v), 1.0, 0.0, some)
	tw.tween_callback(f.queue_free)

# casulo: fitas em espiral subindo em volta do heroi (sino: largo embaixo, fecha em cima) + veu de seda
func _casulo_fitas(alvo: Vector3, pe: Vector3, esc: float) -> void:
	var topo_y := alvo.y + (alvo.y - pe.y) * 0.95
	var eixo := Vector3(pe.x, 0.0, pe.z + 0.05)
	for h in 4:
		var pts := PackedVector3Array()
		var voltas := 3.2 + h * 0.3
		var fase := TAU * float(h) / 4.0 + randf_range(-0.3, 0.3)
		var n := 90
		for i in n + 1:
			var t := float(i) / float(n)
			var r := esc * (0.30 + 0.55 * pow(1.0 - t, 3.0)) * (1.0 - 0.55 * smoothstep(0.82, 1.0, t))
			var a := fase + t * voltas * TAU * (1.0 if h % 2 == 0 else -1.0)
			var y := lerpf(pe.y + 0.02, topo_y, t)
			pts.append(Vector3(eixo.x + cos(a) * r, y, eixo.z + sin(a) * r * 0.8))
		var f := _fita_teia(pts, 0.13 * esc, 0.07 * esc, eixo, 16)
		_anima_fita(f, 0.05 + h * 0.04, 0.38, 0.85, 0.25)
	# veu translucido por baixo das fitas (o heroi aparece)
	var veu := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	veu.mesh = sm
	var mv := StandardMaterial3D.new()
	mv.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mv.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mv.albedo_color = Color(0.78, 0.74, 0.86, 0.0)
	mv.rim_enabled = false
	mv.render_priority = 15
	veu.material_override = mv
	veu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(veu)
	veu.global_position = Vector3(eixo.x, (pe.y + topo_y) * 0.5, eixo.z)
	veu.scale = Vector3(0.75 * esc, 0.05, 0.6 * esc)
	var tv := veu.create_tween()
	tv.tween_interval(0.08)
	tv.tween_property(veu, "scale", Vector3(0.78 * esc, topo_y - pe.y, 0.62 * esc), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tv.parallel().tween_property(mv, "albedo_color:a", 0.22, 0.4)
	tv.tween_interval(0.7)
	# rasga: o heroi se solta, fiapos caem
	tv.tween_callback(_teia_rasga.bind(alvo))
	tv.tween_property(mv, "albedo_color:a", 0.0, 0.2)
	tv.parallel().tween_property(veu, "scale", Vector3(1.0 * esc, (topo_y - pe.y) * 1.1, 0.8 * esc), 0.2)
	tv.tween_callback(veu.queue_free)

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
# cores (opcional): {"borda", "texto", "contorno", "sub"}; sem cores = lilas da Matriarca
func _titulo_chefe(nome: String, sub: String, busto := "", cores := {}) -> void:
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
		hud._bloco(c, -690, -95, 1380, 190, 34, cores.get("borda", Color(0.62, 0.35, 0.95)), 2)
		hud._bloco(c, -705, -108, 1380, 190, 34, Color(0.06, 0.05, 0.06, 0.94), 2)
	var l := Label.new()
	l.text = nome
	if "f_nome" in hud and hud.f_nome:
		l.add_theme_font_override("font", hud.f_nome)
	l.add_theme_font_size_override("font_size", 112)
	l.add_theme_color_override("font_color", cores.get("texto", Color(0.97, 0.9, 1.0)))
	l.add_theme_color_override("font_outline_color", cores.get("contorno", Color(0.18, 0.04, 0.28)))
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
	s2.add_theme_color_override("font_color", cores.get("sub", Color(0.85, 0.7, 1.0)))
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

# ================================================================ REI TRITAO
# Chefe principal da historia: cada golpe dele em camadas (sprite, agua, ouro do pergaminho, camera).
# Cores dele: agua do mar (paleta de agua) + o dourado doentio do pergaminho preso no peito.
const OURO_REI := Color(1.0, 0.78, 0.25)
const PEITO_REI := Vector2(151, 118)
const PONTA_TRIDENTE := Vector2(300, 128)
# topo do tridente erguido (quadros 3 a 8 do ataque)
const TOPO_TRIDENTE := {3: Vector2(140, 10), 4: Vector2(120, 9), 5: Vector2(99, 9), 6: Vector2(94, 8), 7: Vector2(89, 8), 8: Vector2(85, 8)}

# Veias de ouro: copia o quadro atual do sprite e acende so os pixels dourados (veias, pergaminho,
# olhos e o tridente), somando luz por cima. "pulso" de 0 a ~3.
const SH_VEIAS_REI := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform vec4 regiao = vec4(0.0, 0.0, 1.0, 1.0);
uniform float pulso = 0.0;
uniform float flip = 0.0;
uniform float onda = 0.0;   // frente de luz que sobe do peito para as pontas das veias
void fragment(){
	vec2 uv = UV;
	if (flip > 0.5) uv.x = 1.0 - uv.x;
	vec4 c = texture(tex, regiao.xy + uv * regiao.zw);
	float ouro = step(0.28, c.r - c.b) * step(0.55, c.r) * step(0.4, c.g) * c.a;
	if (ouro < 0.01) discard;
	// as veias acendem do peito para fora, em ondas
	float d = distance(UV, vec2(0.466, 0.47));
	float frente = smoothstep(0.08, 0.0, abs(fract(d * 3.0 - onda) - 0.5) - 0.32);
	float k = pulso * (0.55 + 0.9 * frente);
	ALBEDO = vec3(1.0, 0.7, 0.2) * k;
	ALPHA = ouro;
}
"""
var sh_veias_rei: Shader

func _veias_rei(spr: AnimatedSprite3D) -> Dictionary:
	if sh_veias_rei == null:
		sh_veias_rei = Shader.new()
		sh_veias_rei.code = SH_VEIAS_REI
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_veias_rei
	mt.render_priority = 3
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.get_parent().add_child(m)
	return {"m": m, "q": q, "mt": mt}

func _veias_seguir(v: Dictionary, spr: AnimatedSprite3D, pulso: float, onda: float) -> void:
	var tx := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if tx == null:
		return
	var at := tx as AtlasTexture
	var base: Texture2D = at.atlas if at else tx
	var reg := at.region if at else Rect2(Vector2.ZERO, tx.get_size())
	var tam_at := base.get_size()
	var mt: ShaderMaterial = v.mt
	mt.set_shader_parameter("tex", base)
	mt.set_shader_parameter("regiao", Vector4(reg.position.x / tam_at.x, reg.position.y / tam_at.y, reg.size.x / tam_at.x, reg.size.y / tam_at.y))
	mt.set_shader_parameter("flip", 1.0 if spr.flip_h else 0.0)
	mt.set_shader_parameter("pulso", pulso)
	mt.set_shader_parameter("onda", onda)
	var ps: float = spr.pixel_size
	(v.q as QuadMesh).size = reg.size * ps
	var m: MeshInstance3D = v.m
	m.global_transform = spr.global_transform
	m.position += Vector3(spr.offset.x * ps * spr.scale.x, spr.offset.y * ps * spr.scale.y, 0.02)

# gota de agua solta (quad billboard em pixel art)
var _mat_gota_rei: StandardMaterial3D
func _gota_rei(tam: float) -> MeshInstance3D:
	if _mat_gota_rei == null:
		_mat_gota_rei = StandardMaterial3D.new()
		_mat_gota_rei.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_gota_rei.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_gota_rei.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_mat_gota_rei.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_mat_gota_rei.albedo_texture = _tex_gota("agua", "#e8fbff", "#5fb8f0", "#2f7fd0", "#1d4d8f")
		_mat_gota_rei.albedo_color = Color(1.3, 1.3, 1.4)
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam) * anim.escala
	q.material = _mat_gota_rei
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# Tridente (ataque basico do chefe principal; HUD some).
# CARGA (do "TritaoRei:inicio" ate o quadro 9), seguindo o roteiro ("o rei ergueu o tridente, e a agua
# da arena subiu com ele"):
#  - as veias de ouro do sprite (pergaminho, veias, olhos e o proprio tridente) acendem em ondas que
#    saem do peito, cada vez mais fortes e rapidas; halo e luz dourada no pergaminho, faiscas nas veias;
#  - a agua do chao da arena sobe: esguichos brotam no chao em volta dele e fios de gotas voam em curva
#    ate o topo do tridente erguido, onde uma esfera de agua com miolo dourado cresce;
#  - a cena escurece em volta dele e a camera fecha devagar;
#  - no quadro 8, um brilho em estrela nas pontas do tridente (o "ping" antes do golpe).
# ESTOCADA (quadro 9): congelada curta, linhas radiais douradas e azuis, soco de zoom e tranco; a
# esfera estoura e tres lancas de agua (uma por dente) com um fio dourado no meio voam ate o heroi,
# deixando agua caindo pelo caminho.
# IMPACTO: quadro de impacto dourado; a marca do tridente (tres riscos dourados) pisca no heroi; impacto
# de agua forte, um jorro atravessando o heroi para tras, faiscas douradas, a agua chove de volta sobre
# ele, tremor forte e recuo. As veias do rei apagam devagar.
var _rei_carga := {}
func _carga_tridente(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	for _i in 30:
		if spr.animation == "ataque":
			break
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	var veias := _veias_rei(spr)
	var raiz := Node3D.new()
	cena.add_child(raiz)
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.2, Color(1, 0.95, 0.7, 0.9)], [0.55, Color(1, 1, 1, 0.2)], [1.0, Color(1, 1, 1, 0)]])
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	q.size = Vector2(56, 56) * ps
	q.material = _mat_brilho(Color(OURO_REI, 0.0), tex)
	halo.mesh = q
	raiz.add_child(halo)
	var luz := OmniLight3D.new()
	luz.light_color = OURO_REI
	luz.omni_range = 5.0
	raiz.add_child(luz)
	# esfera de agua no topo do tridente
	var esfera := _criar_bola_fogo(anim._ponto_quadro(spr, TOPO_TRIDENTE[5]), 1.5)
	var mte: ShaderMaterial = esfera.get_node("Chama").material_override
	_paleta_agua(mte)
	mte.set_shader_parameter("raio", 0.24)
	mte.set_shader_parameter("comp_cauda", 0.15)
	mte.set_shader_parameter("vel", 1.6)
	(esfera.get_node("Luz") as OmniLight3D).light_color = Color(0.45, 0.8, 1.0)
	(esfera.get_node("Luz") as OmniLight3D).omni_range = 1.6   # sem clarear as estalactites do fundo
	(esfera.get_node("Fumaca") as CPUParticles3D).emitting = false
	(esfera.get_node("Brasas") as CPUParticles3D).emitting = false
	var miolo := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.8, 0.8) * esc
	qm.material = _mat_brilho(Color(2.0, 1.5, 0.5, 0.0), tex)
	miolo.mesh = qm
	esfera.add_child(miolo)
	miolo.position = Vector3(0, 0, 0.05)
	# casca de agua 3D (a mesma da bolha da Maga) envolvendo a esfera
	_casca_agua(esfera, 0.34 * esc)
	var pe := (spr.get_parent() as Node3D).global_position
	var pf := pe
	_escurecer(true, anim._ponto_quadro(spr, PEITO_REI))
	var cam := get_viewport().get_camera_3d()
	var fov0: float = cam.fov if cam else 0.0
	_rei_carga = {"veias": veias, "esfera": esfera, "fov0": fov0, "cam": cam}
	var imp: int = int(spr.sprite_frames.get_meta("impacto_ataque", 9))
	var t := 0.0
	var prox_gota := 0.0
	var prox_jorro := 0.0
	var pingou := false
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "ataque" and spr.frame < imp:
		var dt := get_process_delta_time()
		t += dt
		var c := clampf(float(spr.frame) / float(imp - 1), 0.0, 1.0)
		var bat := pow(maxf(0.0, sin(t * lerpf(5.0, 18.0, c))), 4.0)
		_veias_seguir(veias, spr, 0.3 + 1.7 * c + 0.9 * bat, t * lerpf(0.8, 2.6, c))
		raiz.global_position = anim._ponto_quadro(spr, PEITO_REI) + Vector3(0, 0, 0.25)
		(q.material as StandardMaterial3D).albedo_color.a = clampf(0.1 + 0.35 * c + 0.2 * bat, 0.0, 0.6)
		halo.scale = Vector3.ONE * (0.6 + 0.5 * c + 0.25 * bat)
		luz.light_energy = 0.6 + 3.0 * c * (0.6 + 0.4 * bat)
		if cam:
			cam.fov = lerpf(fov0, fov0 * 0.93, c)
		var topo: Vector3 = anim._ponto_quadro(spr, TOPO_TRIDENTE.get(spr.frame, TOPO_TRIDENTE[3])) + Vector3(0, 0, 0.2)
		esfera.global_position = topo + Vector3(0.05, -0.02, 0.05) * esc
		var r := lerpf(0.15, 1.0, c) + 0.08 * bat
		esfera.scale = Vector3.ONE * r
		(qm.material as StandardMaterial3D).albedo_color.a = clampf(c * 0.9 + 0.3 * bat, 0.0, 1.0)
		# fios de gotas subindo do chao ate o tridente
		prox_gota -= dt
		if prox_gota <= 0.0 and spr.frame >= 3:
			prox_gota = lerpf(0.05, 0.015, c)
			var ang := randf() * TAU
			var chao := pf + Vector3(cos(ang) * randf_range(1.0, 3.2), 0.06, sin(ang) * randf_range(0.5, 1.6) + 0.4) * esc
			var g := _gota_rei(randf_range(0.3, 0.46))
			cena.add_child(g)
			g.global_position = chao
			var meio := (chao + topo) * 0.5 + Vector3(randf_range(-1.2, 1.2), randf_range(-0.3, 0.9), 0.3) * esc
			var tw := g.create_tween()
			tw.tween_method(_bezier_no.bind(g, chao, meio, esfera.global_position), 0.0, 1.0, randf_range(0.35, 0.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(g.queue_free)
		# esguichos brotando do chao
		prox_jorro -= dt
		if prox_jorro <= 0.0 and spr.frame >= 3:
			prox_jorro = lerpf(0.3, 0.12, c)
			var a2 := randf() * TAU
			var jp := pf + Vector3(cos(a2) * randf_range(1.2, 3.0), 0.05, sin(a2) * 0.8 + 0.5) * esc
			_respingo_agua(jp, randf_range(0.2, 0.32), 0.4, 12, 5.5, 18.0)
		if randf() < dt * 12.0 * c:
			_faiscas(raiz.global_position + Vector3(randf_range(-0.6, 0.6), randf_range(-0.8, 0.6), 0.1), OURO_REI, 3)
		if spr.frame == imp - 1 and not pingou:
			pingou = true
			_ping_tridente(topo)
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if is_instance_valid(raiz):
		var tw2 := raiz.create_tween()
		tw2.tween_property(raiz, "scale", Vector3.ONE * 0.01, 0.2)
		tw2.tween_callback(raiz.queue_free)

# brilho em estrela nas pontas do tridente antes do golpe
func _ping_tridente(p: Vector3) -> void:
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.15, Color(1, 1, 1, 0.8)], [1.0, Color(1, 1, 1, 0)]])
	for k in 2:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.6, 0.09) * anim.escala
		q.material = _mat_brilho(Color(2.4, 2.0, 1.0, 1.0), tex)
		m.mesh = q
		cena.add_child(m)
		m.global_position = p + Vector3(0, 0, 0.1)
		m.rotation.z = PI * 0.5 * k + 0.2
		m.scale = Vector3(0.1, 1, 1)
		var tw := m.create_tween()
		tw.tween_property(m, "scale", Vector3(1, 1, 1), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "scale", Vector3(0.01, 1, 1), 0.2)
		tw.tween_callback(m.queue_free)
	_luz(p, OURO_REI, 6.0, 3.0, 0.2)

func _tridente_rei(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var heroi: String = d.get("heroi", "")
	var esc: float = anim.escala
	var ponta: Vector3 = anim._ponto_quadro(spr, PONTA_TRIDENTE) + Vector3(0, 0, 0.3)
	var alvo: Vector3 = _centro_heroi(heroi, d.alvo + Vector3(0, -0.2, 0.3))
	var carga: Dictionary = _rei_carga
	_rei_carga = {}
	# a esfera do topo estoura em gotas (o tridente ja desceu para a estocada)
	if carga.has("esfera") and is_instance_valid(carga.esfera):
		var e: Node3D = carga.esfera
		_respingo_agua(e.global_position, 0.3, 0.3, 18, 5.0, 180.0)
		e.queue_free()
	_hit_stop(0.07)
	_clarao(Color(1.0, 0.9, 0.6), 0.3, 0.15)
	var cam: Camera3D = carga.get("cam", null)
	if cam and is_instance_valid(cam):
		cam.fov = carga.fov0
	_soco_zoom(0.92, 0.45)
	_tranco_camera(1.0)
	_respingo_agua(ponta, 0.3, 0.35, 16, 5.0, 60.0)
	_luz(ponta, OURO_REI, 9.0, 5.0, 0.25)
	anim.tremer(6, 6)
	# tres lancas de agua, uma por dente do tridente, abrindo de leve e fechando no heroi
	for k in 3:
		var off := Vector3(0, (float(k) - 1.0) * 0.22 * esc, 0)
		_lanca_agua(ponta + off, alvo + off * 0.3, 0.17 + 0.02 * absf(float(k) - 1.0), k == 1, heroi)
	# o fio dourado (a forca do pergaminho) no meio das lancas
	_fio_dourado(ponta, alvo)
	# agua caindo pelo caminho
	for i in 5:
		var f := (float(i) + 0.5) / 5.0
		get_tree().create_timer(0.17 * f).timeout.connect(_respingo_agua.bind(ponta.lerp(alvo, f) + Vector3(0, -0.1, 0), 0.12, 0.3, 7, 2.0, 40.0))
	# as veias do rei apagam devagar depois do golpe
	if carga.has("veias"):
		_veias_apagar(carga.veias, spr)

func _veias_apagar(v: Dictionary, spr: AnimatedSprite3D) -> void:
	var t := 0.0
	while t < 0.9 and is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and is_instance_valid(v.m):
		t += get_process_delta_time()
		_veias_seguir(v, spr, lerpf(2.4, 0.0, t / 0.9), t * 2.0)
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if is_instance_valid(v.m):
		(v.m as Node).queue_free()

func _lanca_agua(de: Vector3, para: Vector3, dur: float, principal: bool, heroi: String) -> void:
	var jato := _criar_bola_fogo(de, 0.5)
	var mt: ShaderMaterial = jato.get_node("Chama").material_override
	_paleta_agua(mt)
	(jato.get_node("Luz") as OmniLight3D).light_color = Color(0.4, 0.75, 1.0)
	(jato.get_node("Fumaca") as CPUParticles3D).emitting = false
	var gotas := jato.get_node("Brasas") as CPUParticles3D
	gotas.mesh.material.albedo_texture = _tex_gota("agua", "#e8fbff", "#5fb8f0", "#2f7fd0", "#1d4d8f")
	gotas.emitting = true
	gotas.amount = 24
	var dir := Vector2(de.x - para.x, de.y - para.y).normalized()
	mt.set_shader_parameter("raio", 0.18)
	mt.set_shader_parameter("cauda", dir)
	mt.set_shader_parameter("comp_cauda", 1.1)
	mt.set_shader_parameter("vel", 2.8)
	gotas.direction = Vector3(dir.x, dir.y + 0.2, 0)
	var casca := _casca_agua(jato, 0.3 * anim.escala)
	casca.position = Vector3(dir.x, dir.y, 0) * 0.5 * anim.escala
	casca.rotation.z = atan2(-dir.y, -dir.x)
	casca.scale = Vector3(0.5, 0.28, 0.28)
	casca.create_tween().tween_property(casca, "scale", Vector3(3.4, 0.38, 0.38), 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := jato.create_tween()
	tw.tween_property(jato, "global_position", para, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_estourar_casca.bind(casca))
	tw.tween_callback(_bola_fogo_chegou.bind(jato))
	if principal:
		tw.tween_callback(_impacto_tridente.bind(para, heroi))

func _fio_dourado(de: Vector3, para: Vector3) -> void:
	var lin := GradientTexture2D.new()
	lin.width = 4
	lin.height = 32
	lin.fill_from = Vector2(0, 0)
	lin.fill_to = Vector2(0, 1)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	lin.gradient = g
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	var comp := de.distance_to(para)
	q.size = Vector2(comp, 0.14 * anim.escala)
	q.material = _mat_brilho(Color(2.2, 1.6, 0.5, 1.0), lin)
	m.mesh = q
	cena.add_child(m)
	m.global_position = (de + para) * 0.5
	m.rotation.z = atan2(para.y - de.y, para.x - de.x)
	m.scale = Vector3(0.05, 1, 1)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(1, 1, 1), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "scale", Vector3(1, 0.05, 1), 0.3).set_delay(0.1)
	tw.parallel().tween_property(q.material, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(m.queue_free)

# a marca do tridente: tres riscos dourados paralelos que piscam sobre o heroi
func _marca_tridente(c: Vector3) -> void:
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.3, Color(1, 1, 1, 0.7)], [1.0, Color(1, 1, 1, 0)]])
	for k in 3:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 0.08) * anim.escala
		q.material = _mat_brilho(Color(2.6, 1.9, 0.6, 1.0), tex)
		m.mesh = q
		cena.add_child(m)
		m.global_position = c + Vector3(0.1, (float(k) - 1.0) * 0.2 * anim.escala, 0.4)
		m.rotation.z = -0.12
		m.scale = Vector3(0.05, 1, 1)
		var tw := m.create_tween()
		tw.tween_interval(0.025 * k)
		tw.tween_property(m, "scale", Vector3(1, 1.4, 1), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "scale", Vector3(1.2, 0.05, 1), 0.35)
		tw.parallel().tween_property(q.material, "albedo_color:a", 0.0, 0.35)
		tw.tween_callback(m.queue_free)

# a agua que o golpe levantou chove de volta sobre o heroi
func _chuva_volta(c: Vector3) -> void:
	var pt := CPUParticles3D.new()
	var g := _gota_rei(0.1)
	pt.mesh = g.mesh
	g.queue_free()
	pt.amount = 46
	pt.lifetime = 0.9
	pt.one_shot = true
	pt.explosiveness = 0.3
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(1.4, 0.1, 0.5) * anim.escala
	pt.direction = Vector3(0, -1, 0)
	pt.spread = 5.0
	pt.initial_velocity_min = 0.5
	pt.initial_velocity_max = 1.5
	pt.gravity = Vector3(0, -12.0, 0)
	pt.scale_amount_min = 0.7
	pt.scale_amount_max = 1.4
	cena.add_child(pt)
	pt.global_position = c + Vector3(0.3, 2.2 * anim.escala, 0.2)
	pt.emitting = true
	get_tree().create_timer(2.0).timeout.connect(pt.queue_free)

func _impacto_tridente(alvo: Vector3, heroi: String) -> void:
	_quadro_impacto("tritao_rei", alvo)
	_marca_tridente(alvo)
	_impacto_agua(alvo, heroi, 1.8, false)
	# jorro atravessando o heroi para tras (para longe do rei)
	_esguicho_agua(alvo + Vector3(0.6, 0.1, 0.3), 4.2, 0.7, 1.0)
	_faiscas(alvo + Vector3(0, 0, 0.3), OURO_REI, 28)
	_luz(alvo + Vector3(0, 0, 0.7), OURO_REI, 9.0, 5.0, 0.35)
	anim.tremer(12, 16)
	_recuo_heroi(heroi, 0.35)
	get_tree().create_timer(0.35).timeout.connect(_chuva_volta.bind(alvo))
	get_tree().create_timer(0.6).timeout.connect(_escurecer.bind(false))
	get_tree().create_timer(1.3).timeout.connect(_foco_miniboss.bind(false))

# ================================================================ REI TRITAO · MAREMOTO (ultimate)
# A ultimate do chefe principal: cutscene com o mesmo peso das ultimates dos herois.
# CARGA (do "inicio" ate o quadro 9): faixas de cinema, cena em azul de mar fundo, a camera gira e fecha
# nele. A agua da arena sobe de verdade (um lencol de agua cobre o chao e os pes de todos), esguichos
# brotam pela arena inteira, gotas e fios de agua voam ate a ponta do tridente erguido, onde cresce uma
# esfera de agua com miolo dourado; as veias de ouro do sprite pulsam e a caverna treme cada vez mais.
# No quadro 6 (o corpo todo dourado) ele congela: close do rosto dele atravessa a tela com a frase.
# PANCADA (quadro 9, o tridente crava no chao): congelada, lampejo, linhas radiais douradas e azuis, a
# esfera estoura, um geiser sobe onde o tridente crava e dali nasce o MAREMOTO: uma parede de agua 3D
# da largura da arena que cresce, corre pelo chao e quebra sobre os herois um por um (quadro de
# impacto dourado no primeiro, impacto de agua pesado em cada um), segue e se desfaz em espuma; a agua
# chove de volta, o lencol da arena escoa e a cena volta ao normal.
const TOPO_MARE := {2: Vector2(292, 84), 3: Vector2(305, 57), 4: Vector2(305, 57), 5: Vector2(313, 52), 6: Vector2(313, 52), 7: Vector2(305, 57), 8: Vector2(305, 56)}
const CRAVA_MARE := Vector2(282, 248)
const FRASE_MARE := "— O mar não perdoa."

# cor da cena no maremoto: mar fundo (azul escuro), 3 = close, 5 = estouro claro
func _grade_mar(fase: int) -> void:
	if tinta == null:
		_grade(0)
	var tab := {
		1: [Color(0.0, 0.03, 0.07, 1), 0.88, 0.85, 1.1, 0.5],
		3: [Color(0.0, 0.03, 0.08, 1), 0.62, 0.55, 1.2, 0.3],
		5: [Color(0.35, 0.5, 0.65, 1), 1.9, 0.6, 1.1, 0.05],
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

# lencol de agua que sobe pela arena (os pes de todos ficam dentro d'agua)
const SH_MAR_SOBE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float opac = 0.0;
float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void fragment(){
	float t = floor(TIME * 12.0) / 12.0;
	vec2 g = floor(UV * vec2(640.0, 300.0));          // pixels do tamanho dos do sprite
	vec2 q = (g + 0.5) / vec2(640.0, 300.0);
	float borda = smoothstep(0.0, 0.18, q.x) * smoothstep(1.0, 0.82, q.x) * smoothstep(0.0, 0.25, q.y) * smoothstep(1.0, 0.75, q.y);
	float c1 = ruido(q * vec2(40.0, 18.0) + vec2(t * 0.8, t * 0.5));
	float c2 = ruido(q * vec2(70.0, 32.0) - vec2(t * 1.1, t * 0.3));
	float caus = c1 * 0.6 + c2 * 0.4;
	float linha = step(0.64, caus) - step(0.665, caus);
	vec3 c = mix(vec3(0.03, 0.14, 0.26), vec3(0.08, 0.32, 0.5), caus);
	c = mix(c, vec3(0.45, 0.78, 0.95), linha * 0.7);
	ALBEDO = c;
	ALPHA = opac * borda * (0.26 + 0.2 * linha);
}
"""
var sh_mar_sobe: Shader

func _mar_sobe(centro: Vector3) -> MeshInstance3D:
	if sh_mar_sobe == null:
		sh_mar_sobe = Shader.new()
		sh_mar_sobe.code = SH_MAR_SOBE
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(26.0, 12.0)
	m.mesh = pl
	var mt := ShaderMaterial.new()
	mt.shader = sh_mar_sobe
	mt.set_shader_parameter("opac", 0.0)
	mt.render_priority = 1
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = Vector3(centro.x, -0.02, centro.z)
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, "global_position:y", 0.13, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mt, "shader_parameter/opac", 1.0, 0.8)
	return m

func _mar_escoa(m: MeshInstance3D) -> void:
	if not is_instance_valid(m):
		return
	var mt := m.material_override as ShaderMaterial
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, "global_position:y", -0.03, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(mt, "shader_parameter/opac", 0.0, 1.4)
	tw.chain().tween_callback(m.queue_free)

var _mare := {}
func _maremoto_carga(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	_foco_miniboss(true)
	for _i in 30:
		if spr.animation == "maremoto":
			break
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	_cena_mare_inicio(spr)
	var pe := (spr.get_parent() as Node3D).global_position
	# a arena inteira entre ele e os herois
	var pes_h: Array = []
	for id in ["caesar", "guinaven", "lucratis", "mikalel"]:
		var sh = anim._spr_alvo(id)
		if sh:
			pes_h.append((sh.get_parent() as Node3D).global_position)
	var meio := pe
	for p in pes_h:
		meio += p
	meio /= float(pes_h.size() + 1)
	var mar := _mar_sobe(meio)
	var veias := _veias_rei(spr)
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.2, Color(1, 0.95, 0.7, 0.9)], [0.55, Color(1, 1, 1, 0.2)], [1.0, Color(1, 1, 1, 0)]])
	var esfera := _criar_bola_fogo(anim._ponto_quadro(spr, TOPO_MARE[3]), 1.8)
	var mte: ShaderMaterial = esfera.get_node("Chama").material_override
	_paleta_agua(mte)
	mte.set_shader_parameter("raio", 0.26)
	mte.set_shader_parameter("comp_cauda", 0.15)
	mte.set_shader_parameter("vel", 1.8)
	(esfera.get_node("Luz") as OmniLight3D).light_color = Color(0.45, 0.8, 1.0)
	(esfera.get_node("Luz") as OmniLight3D).omni_range = 2.0
	(esfera.get_node("Fumaca") as CPUParticles3D).emitting = false
	(esfera.get_node("Brasas") as CPUParticles3D).emitting = false
	var miolo := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.9, 0.9) * esc
	qm.material = _mat_brilho(Color(2.0, 1.5, 0.5, 0.0), tex)
	miolo.mesh = qm
	esfera.add_child(miolo)
	miolo.position = Vector3(0, 0, 0.05)
	_casca_agua(esfera, 0.36 * esc)
	esfera.scale = Vector3.ONE * 0.1
	var luz := OmniLight3D.new()
	luz.light_color = OURO_REI
	luz.omni_range = 4.5
	cena.add_child(luz)
	_mare = {"veias": veias, "esfera": esfera, "mar": mar, "luz": luz}
	var imp: int = int(spr.sprite_frames.get_meta("impacto_maremoto", 9))
	var t := 0.0
	var prox_gota := 0.0
	var prox_jorro := 0.0
	var ultimo_tremor := -1
	var close_feito := false
	var pingou := false
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "maremoto" and spr.frame < imp:
		var dt := get_process_delta_time()
		t += dt
		var c := clampf(float(spr.frame) / float(imp - 1), 0.0, 1.0)
		var bat := pow(maxf(0.0, sin(t * lerpf(4.0, 16.0, c))), 4.0)
		var dourado := spr.frame in [5, 6, 8]
		# nos quadros em que o sprite ja fica todo dourado, o brilho por cima recua (senao estoura em branco)
		_veias_seguir(veias, spr, (0.3 + 1.5 * c + 0.8 * bat) * (0.3 if dourado else 1.0), t * lerpf(0.8, 2.8, c))
		luz.global_position = anim._ponto_quadro(spr, Vector2(170, 130)) + Vector3(0, 0, 0.8)
		luz.light_energy = (0.5 + 2.6 * c * (0.6 + 0.4 * bat)) * (0.6 if dourado else 1.0)
		var topo: Vector3 = anim._ponto_quadro(spr, TOPO_MARE.get(spr.frame, TOPO_MARE[3])) + Vector3(0, 0, 0.25)
		esfera.global_position = topo + Vector3(0.1, 0.05, 0.0) * esc
		esfera.scale = Vector3.ONE * (lerpf(0.15, 1.25, c) + 0.1 * bat)
		(qm.material as StandardMaterial3D).albedo_color.a = clampf(c * 0.9 + 0.3 * bat, 0.0, 1.0)
		# gotas e fios de agua subindo da arena inteira ate o tridente
		prox_gota -= dt
		if prox_gota <= 0.0 and spr.frame >= 2:
			prox_gota = lerpf(0.035, 0.008, c)
			var de := Vector3(randf_range(pe.x - 1.5, meio.x + 4.0), 0.12, randf_range(pe.z - 1.0, meio.z + 2.0))
			var g := _gota_rei(randf_range(0.3, 0.5))
			cena.add_child(g)
			g.global_position = de
			var alvo_g: Vector3 = esfera.global_position
			var curva := (de + alvo_g) * 0.5 + Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 2.0), 0.4)
			var tw := g.create_tween()
			tw.tween_method(_bezier_no.bind(g, de, curva, alvo_g), 0.0, 1.0, randf_range(0.45, 0.8)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(g.queue_free)
		# esguichos brotando pela arena (perto dele e entre os herois)
		prox_jorro -= dt
		if prox_jorro <= 0.0 and spr.frame >= 2:
			prox_jorro = lerpf(0.22, 0.07, c)
			var jp := Vector3(randf_range(pe.x - 1.0, meio.x + 5.0), 0.14, randf_range(pe.z - 0.5, meio.z + 2.0))
			_respingo_agua(jp, randf_range(0.22, 0.38), 0.45, 12, randf_range(5.0, 7.5), 15.0)
		if spr.frame >= 2 and spr.frame != ultimo_tremor:
			ultimo_tremor = spr.frame
			anim.tremer(2 + int(c * 4), 6)
		if not close_feito and spr.frame >= 6:
			close_feito = true
			await _cena_mare_close(spr)
			if not is_inside_tree():
				return
		if spr.frame == imp - 1 and not pingou:
			pingou = true
			_ping_tridente(topo)
		await get_tree().process_frame

func _cena_mare_inicio(spr: AnimatedSprite3D) -> void:
	_faixas_cinema(true)
	_grade_mar(1)
	var centro := spr.global_position
	_escurecer(true, centro)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var q0 := cam.quaternion
	var olhar := cam.global_transform.looking_at(centro + Vector3(0, 0.6, 0), Vector3.UP)
	var q1 := q0.slerp(olhar.basis.get_rotation_quaternion(), 0.8)
	_cam_chuva = {"fov": cam.fov, "q0": q0, "q1": q1}
	var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "fov", cam.fov * 0.74, 0.8)
	tw.tween_method(_girar_cam_chuva, 0.0, 1.0, 0.8)

func _cena_mare_close(spr: AnimatedSprite3D) -> void:
	spr.pause()
	_grade_mar(3)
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
	fundo.color = Color(0.01, 0.04, 0.09, 0.97)
	fundo.size = faixa.size
	faixa.add_child(fundo)
	var rosto := TextureRect.new()
	# rosto pintado (arte de referencia do Rei), mesmo estilo do close da Matriarca
	rosto.texture = load("res://assets/inimigos/tritao_rei/corte_rei_tritao.png")
	rosto.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rosto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rosto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rosto.size = Vector2(tam.x * 1.15, alt * 1.15)
	rosto.position = Vector2(-tam.x * 0.075, -alt * 0.075)
	rosto.pivot_offset = rosto.size * 0.5
	faixa.add_child(rosto)
	# filetes de agua escorrendo pela faixa
	for y in [0.0, alt - 6.0]:
		var b := ColorRect.new()
		b.color = Color(1.0, 0.8, 0.3)
		b.position = Vector2(0, y)
		b.size = Vector2(tam.x, 6)
		faixa.add_child(b)
	var frase := Label.new()
	frase.text = FRASE_MARE
	frase.add_theme_font_override("font", hud.f_italico)
	frase.add_theme_font_size_override("font_size", 50)
	frase.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75))
	frase.add_theme_color_override("font_outline_color", Color(0.0, 0.04, 0.09))
	frase.add_theme_constant_override("outline_size", 10)
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frase.size = Vector2(tam.x, 64)
	frase.position = Vector2(0, tam.y * 0.5 + alt * 0.5 + 24)
	frase.modulate.a = 0.0
	close_no.add_child(frase)
	# entra da esquerda (o lado dele), aproxima devagar, os olhos acendem, uma onda de luz varre o rosto
	faixa.position.x = -tam.x
	var tw := close_no.create_tween()
	tw.tween_property(faixa, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rosto, "scale", Vector2(1.12, 1.12), 1.7)
	tw.parallel().tween_property(frase, "modulate:a", 1.0, 0.3).set_delay(0.25)
	rosto.modulate = Color(0.8, 0.85, 0.95)
	tw.parallel().tween_property(rosto, "modulate", Color(1.15, 1.05, 0.95), 0.5).set_delay(0.6)
	var risco := ColorRect.new()
	risco.material = mat_add
	risco.color = Color(0.4, 0.75, 1.0, 0.6)
	risco.size = Vector2(tam.x * 0.1, alt)
	risco.position = Vector2(-tam.x * 0.12, 0)
	faixa.add_child(risco)
	tw.parallel().tween_property(risco, "position:x", tam.x * 1.05, 0.4).set_delay(1.0)
	anim.tremer(2, 30)
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	if close_no and is_instance_valid(close_no):
		var tf := close_no.create_tween()
		tf.tween_property(close_no, "modulate:a", 0.0, 0.12)
		tf.tween_callback(_fechar_close)
	_escurecer(false)
	_grade_mar(1)
	var cam := get_viewport().get_camera_3d()
	if cam and not _cam_chuva.is_empty():
		var tw2 := cam.create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw2.tween_property(cam, "fov", _cam_chuva.fov, 0.22)
		tw2.tween_method(_girar_cam_chuva, 1.0, 0.0, 0.22)
	if is_instance_valid(spr):
		spr.play()

func _maremoto(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	var carga: Dictionary = _mare
	_mare = {}
	var crava: Vector3 = anim._ponto_quadro(spr, CRAVA_MARE)
	crava.y = 0.1
	if carga.has("esfera") and is_instance_valid(carga.esfera):
		var e: Node3D = carga.esfera
		_respingo_agua(e.global_position, 0.45, 0.4, 30, 7.0, 180.0)
		e.queue_free()
	if carga.has("luz") and is_instance_valid(carga.luz):
		(carga.luz as Node).queue_free()
	if carga.has("veias"):
		_veias_apagar(carga.veias, spr)
	# a pancada
	_hit_stop(0.12)
	_grade_mar(5)
	get_tree().create_timer(0.08).timeout.connect(_grade_mar.bind(1))
	_linhas_radiais(crava + Vector3(0, 0.6, 0), Color(1.0, 0.9, 0.6, 0.9), Color(0.3, 0.65, 1.0, 0.8))
	_clarao(Color(0.8, 0.9, 1.0), 0.35, 0.25)
	_tranco_camera(1.0)
	_soco_zoom(0.9, 0.6)
	anim.tremer(14, 22)
	# geiser onde o tridente crava
	_esguicho_agua(crava + Vector3(0.2, 0.9, 0.3), 4.5, 0.7, 1.0)
	_esguicho_agua(crava + Vector3(-0.2, 0.7, 0.3), 3.6, 0.6, -1.0)
	_respingo_agua(crava + Vector3(0, 0.3, 0.3), 0.5, 0.5, 40, 9.0, 40.0)
	_faiscas(crava + Vector3(0, 0.4, 0.3), OURO_REI, 30)
	_luz(crava + Vector3(0, 0.8, 0.8), OURO_REI, 10.0, 7.0, 0.4)
	# o MAREMOTO
	var herois: Array = d.get("herois", [])
	var pes: Array = d.get("pes", [])
	var zmin := crava.z
	var zmax := crava.z
	var xmax := crava.x + 6.0
	for p in pes:
		zmin = minf(zmin, (p as Vector3).z)
		zmax = maxf(zmax, (p as Vector3).z)
		xmax = maxf(xmax, (p as Vector3).x)
	var zc := (zmin + zmax) * 0.5
	var zs := ((zmax - zmin) * 0.5 + 1.8) / 0.45
	var ini := Vector3(crava.x + 0.4, 0.05, zc)
	var fim := Vector3(xmax + 3.0, 0.05, zc)
	var subir := 0.35
	var correr := 1.0
	# a MARE: cobre a tela inteira, da esquerda para a direita (a frente dela e a onda)
	var mare_ini := 0.25
	var mare_dur := 2.2
	_mare_3d(mare_ini, mare_dur)
	# borrifos deixados pelo caminho
	for i in 9:
		var f := float(i + 1) / 10.0
		var pp := ini.lerp(fim, f) + Vector3(-1.6, 0.3, zmax - zc + 1.2)
		get_tree().create_timer(subir + correr * f).timeout.connect(_respingo_agua.bind(pp, 0.4, 0.45, 18, 7.0, 50.0))
	# cada heroi e atingido quando a frente da mare passa por ele na tela
	var cam := get_viewport().get_camera_3d()
	var larg := get_viewport().get_visible_rect().size.x
	var primeiro := true
	var ordem: Array = []
	for i in pes.size():
		ordem.append(i)
	ordem.sort_custom(func(a, b): return (pes[a] as Vector3).x < (pes[b] as Vector3).x)
	for i in ordem:
		var p: Vector3 = pes[i]
		var id: String = herois[i] if i < herois.size() else ""
		var sx_h := 0.55
		if cam:
			sx_h = cam.unproject_position(p + Vector3(0, 1.0, 0)).x / larg
		var f := clampf((sx_h + MARE_DE - MARE_LIDER) / (MARE_ATE - MARE_DE), 0.0, 1.0)
		get_tree().create_timer(mare_ini + mare_dur * f).timeout.connect(_mare_atinge.bind(p, id, primeiro))
		primeiro = false
	var fim_t := mare_ini + mare_dur + 0.5
	for p in pes:
		get_tree().create_timer(fim_t - 0.2).timeout.connect(_chuva_volta.bind((p as Vector3) + Vector3(0, 1.0 * esc, 0.3)))
	if carga.has("mar"):
		get_tree().create_timer(fim_t + 1.4).timeout.connect(_mar_escoa.bind(carga.mar))
	get_tree().create_timer(fim_t + 2.4).timeout.connect(_cena_mare_fim)
	# ele fica cravado com o tridente no chao (pose de impacto) ate a mare baixar
	_segurar_pose_mare(spr, mare_ini + mare_dur + 1.4 + 1.0)

# A MARE na tela: uma parede de agua que cobre a tela inteira, da esquerda para a direita. A frente
# vem ondulada e enrolada (o alto adiantado, como a crista), com espuma branca grossa; atras dela tudo
# fica debaixo d'agua: a cena aparece distorcida e azulada, com faixas de luz, veios dourados e bolhas.
# Depois de um instante o nivel da agua baixa (de cima para baixo) e a cena volta.
const MARE_DE := -0.2      # frente comeca fora da tela, a esquerda
const MARE_ATE := 1.3      # e termina fora, a direita
const MARE_LIDER := 0.06   # quanto o alto da frente vai adiantado
# MARE 3D: a parede de agua 3D presa a camera, com a textura da bolha de agua (a mesma casca do jato do
# Escaramucador e da esfera da Maga: transparente, borda brilhante, reflexos correndo, o fundo refratado).
# A face da frente sobe do chao e enrola uma crista; ela recua em perspectiva ate o fundo da cena, entao
# se ve o volume da onda passando. A face virada para a camera e o "debaixo d'agua" (a cena distorcida
# atras). Espuma branca na frente, veios dourados do poder do Rei. A forma e feita em unidades de tela
# (altura da tela = 2) e o shader a coloca na profundidade certa, entao ela cobre a tela inteira.
const SH_MAREMOTO_3D := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform float tg = 0.4;        // tan(fov/2)
uniform float d0 = 3.0;
uniform float d1 = 40.0;
uniform float U = 0.0;          // deslocamento da onda, em unidades de tela
uniform float D = 0.0;          // quanto o nivel ja desceu (escoando)
uniform float lag = 1.8;        // o fundo da onda vem atrasado: a face da frente fica inclinada e mostra o volume
uniform float opac = 1.0;
uniform vec3 cor_borda = vec3(0.65, 0.9, 1.0);
uniform vec3 cor_agua = vec3(0.03, 0.18, 0.42);
varying float espuma_v;
varying float corpo_v;
float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void vertex(){
	float d = -VERTEX.z;
	float k = clamp((d - d0) / (d1 - d0), 0.0, 1.0);
	float sc = d * tg * mix(1.0, 0.6, k);
	VERTEX.x = (VERTEX.x + U - lag * k) * sc;
	VERTEX.y = (VERTEX.y - D) * sc;
	// balanca como gelatina (a mesma bolha), mais forte na crista
	float w = sin(TIME * 7.0 + VERTEX.y * 2.0) * 0.05 + sin(TIME * 5.0 + VERTEX.z * 0.8) * 0.05;
	VERTEX += NORMAL * w * (0.4 + COLOR.r);
	espuma_v = COLOR.r;
	corpo_v = COLOR.g;
}
void fragment(){
	// a face de dentro ganha ondulacao na normal (refracao de agua de verdade)
	vec2 uvs = UV * vec2(6.0, 3.0) * (1.0 + 3.0 * corpo_v) + vec2(-TIME * mix(0.6, 2.2, corpo_v), TIME * 0.25);
	vec3 nn = NORMAL + vec3(ruido(uvs * 2.0) - 0.5, ruido(uvs * 2.0 + 7.3) - 0.5, 0.0) * (0.25 - 0.13 * corpo_v);
	vec3 n = normalize(nn);
	float fres = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 2.2) * (1.0 - 0.75 * corpo_v);
	float caus = ruido(uvs * 3.0) * 0.6 + ruido(uvs * 7.0 + 3.1) * 0.4;
	float linhas = smoothstep(0.55, 0.62, caus) - smoothstep(0.62, 0.72, caus);
	vec2 desvio = n.xy * 0.045 * (0.5 + fres) + (vec2(ruido(uvs), ruido(uvs + 4.0)) - 0.5) * 0.02 * corpo_v;
	vec3 atras = texture(tela, SCREEN_UV - desvio).rgb;
	float mistura = mix(0.42, 0.76, corpo_v);
	vec3 c = mix(atras, cor_agua, mistura + fres * 0.3);
	c += cor_borda * (fres * 0.9 + linhas * mix(0.6, 0.3, corpo_v));
	// veios dourados do poder do Rei correndo dentro da agua
	float veio = ruido(UV * vec2(9.0, 5.0) + vec2(TIME * 0.9, -TIME * 0.4));
	c = mix(c, vec3(1.3, 0.9, 0.3), (smoothstep(0.49, 0.5, veio) - smoothstep(0.51, 0.52, veio)) * 0.85);
	float brilho = pow(max(dot(n, normalize(vec3(-0.4, 0.6, 0.7))), 0.0), 24.0);
	c += vec3(1.0) * brilho * 0.9 * (1.0 - corpo_v);
	// espuma: branca e quebrada na frente e na crista
	float ne = ruido(UV * vec2(60.0, 30.0) + vec2(TIME * 4.0, 0.0));
	float esp = smoothstep(0.62, 0.7, espuma_v * (0.35 + 0.75 * ne)) * 0.9;
	c = mix(c, vec3(0.92, 0.98, 1.0), esp);
	// correnteza: faixas finas de agua clara correndo para a direita (o sentido da mare)
	vec2 gc = vec2(UV.x * 90.0 - TIME * 55.0, floor(UV.y * 260.0));
	float corr = step(0.95, h2(vec2(floor(gc.x / 14.0), gc.y))) * step(0.35, fract(gc.x / 14.0)) * corpo_v;
	c = mix(c, vec3(0.7, 0.9, 1.0), corr * 0.18);
	ALBEDO = c;
	ALPHA = clamp(mix(0.7 + fres * 0.3, 0.92, corpo_v) + esp, 0.0, 1.0) * opac;
}
"""
var sh_maremoto_3d: Shader

# perfil da frente (unidades de tela, x para a direita, y para cima): sobe do chao e enrola a crista
const PERFIL_MARE := [Vector2(0.0, -1.4), Vector2(0.05, -0.95), Vector2(0.12, -0.5), Vector2(0.2, -0.1),
	Vector2(0.3, 0.25), Vector2(0.44, 0.52), Vector2(0.6, 0.7), Vector2(0.76, 0.76), Vector2(0.88, 0.68),
	Vector2(0.92, 0.55), Vector2(0.86, 0.45), Vector2(0.74, 0.44)]
const RABO_MARE := -6.0      # o corpo da agua vai ate bem atras (cobre a tela depois da frente)
const TOPO_MARE_Y := 1.6

func _malha_mare_3d(d0: float, d1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perfil: Array = PERFIL_MARE
	var np := perfil.size()
	var nd := 8
	var prof: Array = []
	for i in nd:
		prof.append(lerpf(d0, d1, pow(float(i) / float(nd - 1), 1.6)))
	# face da frente (a crista), ao longo da profundidade
	var pos := []
	var nor := []
	for i in nd:
		var linha := []
		for j in np:
			var pt: Vector2 = perfil[j]
			linha.append(Vector3(pt.x, pt.y, -prof[i]))
		pos.append(linha)
	for i in nd:
		var ln := []
		for j in np:
			var a: Vector2 = perfil[max(j - 1, 0)]
			var b: Vector2 = perfil[min(j + 1, np - 1)]
			var tg2 := (b - a).normalized()
			var n := Vector3(tg2.y, -tg2.x, 0.25).normalized()   # para a frente (+x) e um pouco para a camera
			ln.append(n)
		nor.append(ln)
	for i in nd - 1:
		for j in np - 1:
			var quad := [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]
			for t in [0, 1, 2, 0, 2, 3]:
				var ii: int = quad[t][0]
				var jj: int = quad[t][1]
				var crista := smoothstep(0.45, 0.8, float(jj) / float(np - 1))
				st.set_color(Color(0.1 + 0.85 * crista, 0.0, 0.0))
				st.set_normal(nor[ii][jj])
				st.set_uv(Vector2(float(jj) / float(np - 1), float(ii) / float(nd - 1)))
				st.add_vertex(pos[ii][jj])
	# face virada para a camera (o corpo da agua): o perfil fechado ate o rabo e o topo
	# so ate o alto da crista (o resto do perfil enrola para dentro e cruzaria o contorno)
	var poly := PackedVector2Array()
	for j in 8:
		poly.append(perfil[j])
	poly.append(Vector2(-0.9, TOPO_MARE_Y))   # atras da crista o corpo sobe ate passar do alto da tela
	poly.append(Vector2(RABO_MARE, TOPO_MARE_Y))
	poly.append(Vector2(RABO_MARE, -1.4))
	var tri := Geometry2D.triangulate_polygon(poly)
	for k in tri:
		var pt: Vector2 = poly[k]
		st.set_color(Color(0.0, 1.0, 0.0))   # corpo: sem espuma (ela fica so na crista)
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2((pt.x - RABO_MARE) / (1.0 - RABO_MARE), (pt.y + 1.4) / 3.0))
		st.add_vertex(Vector3(pt.x, pt.y, -d0))
	return st.commit()

func _mare_3d(atraso: float, dur: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if sh_maremoto_3d == null:
		sh_maremoto_3d = Shader.new()
		sh_maremoto_3d.code = SH_MAREMOTO_3D
	var tam := get_viewport().get_visible_rect().size
	var asp := tam.x / tam.y
	var d0 := 3.0
	var d1 := 40.0
	# o fov de verdade (o soco de zoom da pancada mexe nele por um instante)
	var fov: float = _cam_chuva.get("fov", cam.fov)
	var raiz := Node3D.new()
	cam.add_child(raiz)
	var m := MeshInstance3D.new()
	m.mesh = _malha_mare_3d(d0, d1)
	var mt := ShaderMaterial.new()
	mt.shader = sh_maremoto_3d
	mt.set_shader_parameter("tg", tan(deg_to_rad(fov) * 0.5))
	mt.set_shader_parameter("d0", d0)
	mt.set_shader_parameter("d1", d1)
	var u0 := (2.0 * MARE_DE - 1.0) * asp - 0.3
	var u1 := (2.0 * MARE_ATE - 1.0) * asp - 0.3
	mt.set_shader_parameter("U", u0)
	mt.set_shader_parameter("D", 0.0)
	mt.set_shader_parameter("opac", 1.0)
	mt.render_priority = 20
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 100.0
	raiz.add_child(m)
	# espuma e borrifos 3D saindo da crista, acompanhando a frente
	var espuma := _particulas_fogo("Brasas")
	espuma.mesh.material.albedo_texture = _tex_gota("espuma", "#ffffff", "#e8fbff", "#9fd6f5", "#4f9fdc")
	espuma.mesh.material.render_priority = 21
	espuma.mesh.material.no_depth_test = true
	raiz.add_child(espuma)
	espuma.local_coords = false
	espuma.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	espuma.amount = 260
	espuma.lifetime = 0.6
	espuma.direction = Vector3(1, 0.6, 0)
	espuma.spread = 35.0
	espuma.initial_velocity_min = 2.0
	espuma.initial_velocity_max = 6.0
	espuma.gravity = Vector3(0, -9.0, 0)
	espuma.scale_amount_min = 0.8
	espuma.scale_amount_max = 1.8
	espuma.emitting = false
	await get_tree().create_timer(atraso).timeout
	if not is_inside_tree() or not is_instance_valid(raiz):
		return
	espuma.emitting = true
	var t := 0.0
	var molhou := false
	var tg := tan(deg_to_rad(fov) * 0.5)
	while t < dur and is_inside_tree() and is_instance_valid(raiz):
		t += get_process_delta_time()
		var f := clampf(t / dur, 0.0, 1.0)
		var u := lerpf(u0, u1, f)
		mt.set_shader_parameter("U", u)
		mt.set_shader_parameter("tg", tan(deg_to_rad(cam.fov) * 0.5))
		# a espuma sai da crista, a uns 6 m da camera
		var dz := 6.0
		var sc := dz * tg * lerpf(1.0, 0.6, (dz - d0) / (d1 - d0))
		espuma.position = Vector3((u + 0.8 - 1.8 * (dz - d0) / (d1 - d0)) * sc, 0.72 * sc, -dz)
		espuma.emission_box_extents = Vector3(0.3, 0.6 * sc, 2.5)
		if randf() < get_process_delta_time() * 6.0:
			anim.tremer(4, 4)
		if not molhou and f > 0.45:
			molhou = true
			_gotas_na_tela()
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(raiz):
		return
	espuma.emitting = false
	# debaixo d'agua por um instante, depois o nivel desce e a agua escoa
	var tw := raiz.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(mt, "shader_parameter/D", 3.2, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mt, "shader_parameter/opac", 0.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(raiz.queue_free)
	# a agua pesando: tremor continuo enquanto eles estao debaixo d'agua
	for k in 12:
		get_tree().create_timer(0.12 * float(k)).timeout.connect(anim.tremer.bind(5, 6))

# uma onda do maremoto: nasce no tridente, cresce, corre ate passar dos herois e se desfaz
func _onda_mare(ini: Vector3, fim: Vector3, zs: float, sx: float, sy: float, subir: float, correr: float, atraso: float, grande: bool) -> Node3D:
	if sh_maremoto == null:
		sh_maremoto = Shader.new()
		sh_maremoto.code = SH_MAREMOTO
	var raiz := Node3D.new()
	cena.add_child(raiz)
	var onda := MeshInstance3D.new()
	onda.mesh = _malha_onda_3d()
	var mt := ShaderMaterial.new()
	mt.shader = sh_maremoto
	mt.set_shader_parameter("opac", 1.0)
	mt.set_shader_parameter("desfaz", 0.0)
	mt.render_priority = 5 if grande else 4
	onda.material_override = mt
	onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(onda)
	onda.scale = Vector3(sx, sy, zs)
	var espuma := _particulas_fogo("Brasas")
	espuma.mesh.material.albedo_texture = _tex_gota("espuma", "#ffffff", "#e8fbff", "#9fd6f5", "#4f9fdc")
	espuma.mesh.material.render_priority = 13
	raiz.add_child(espuma)
	espuma.position = Vector3(0.5 * sx, 1.5 * sy, 0.0)
	espuma.local_coords = false
	espuma.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	espuma.emission_box_extents = Vector3(0.4, 0.15, 0.45 * zs)
	espuma.amount = 500 if grande else 220
	espuma.lifetime = 0.8
	espuma.direction = Vector3(0.6, 1, 0)
	espuma.spread = 40.0
	espuma.initial_velocity_min = 3.0
	espuma.initial_velocity_max = 7.5
	espuma.gravity = Vector3(0, -11.0, 0)
	espuma.scale_amount_min = 1.0
	espuma.scale_amount_max = 2.2
	espuma.emitting = false
	if grande:
		var luz_o := OmniLight3D.new()
		luz_o.light_color = Color(0.4, 0.75, 1.0)
		luz_o.light_energy = 4.0
		luz_o.omni_range = 9.0
		raiz.add_child(luz_o)
		luz_o.position = Vector3(0.5 * sx, 1.0 * sy, 0.45 * zs + 0.8)
	raiz.global_position = ini
	raiz.scale = Vector3(0.6, 0.02, 1.0)
	raiz.visible = atraso <= 0.0
	var tw := raiz.create_tween()
	if atraso > 0.0:
		tw.tween_interval(atraso)
		tw.tween_callback(raiz.show)
	tw.tween_callback(espuma.set.bind("emitting", true))
	tw.tween_property(raiz, "scale", Vector3.ONE, subir).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(raiz, "global_position", fim, correr).set_trans(Tween.TRANS_LINEAR)
	tw.tween_property(raiz, "scale", Vector3(1.1, 0.35, 1.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mt, "shader_parameter/desfaz", 1.0, 0.55)
	tw.tween_callback(_parar_particulas.bind(espuma))
	tw.tween_interval(0.8)
	tw.tween_callback(raiz.queue_free)
	# esguichos estourando pela crista enquanto ela corre
	var n := 14 if grande else 6
	for k in n:
		var tt := atraso + subir + correr * float(k) / float(n)
		get_tree().create_timer(tt).timeout.connect(_crista_estoura.bind(raiz, Vector3(0.5 * sx, 1.45 * sy, randf_range(-0.4, 0.4) * zs), 1.4 if grande else 0.8))
	return raiz

func _crista_estoura(raiz: Node3D, local: Vector3, forca: float) -> void:
	if not is_instance_valid(raiz):
		return
	var p := raiz.global_position + Vector3(local.x * raiz.scale.x, local.y * raiz.scale.y, local.z)
	_esguicho_agua(p + Vector3(0, 0, 0.3), 3.0 * forca, 0.55, 1.0)
	_respingo_agua(p, 0.3 * forca, 0.4, int(14 * forca), 6.0 * forca, 60.0)

# a camera vira acompanhando a crista da onda ate os herois e volta
func _seguir_onda(onda: Node3D, dur: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var q0 := cam.quaternion
	var fov0 := cam.fov
	var t := 0.0
	while t < dur and is_inside_tree() and is_instance_valid(onda) and is_instance_valid(cam):
		t += get_process_delta_time()
		var alvo := onda.global_position + Vector3(0, 2.0, 0)
		var olhar := cam.global_transform.looking_at(alvo, Vector3.UP)
		var k := clampf(t / 0.3, 0.0, 1.0) * 0.35
		cam.quaternion = q0.slerp(olhar.basis.get_rotation_quaternion(), k)
		cam.fov = lerpf(fov0, fov0 * 1.06, clampf(t / dur, 0.0, 1.0))
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(cam):
		return
	var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "quaternion", q0, 0.5)
	tw.tween_property(cam, "fov", fov0, 0.5)

# gotas de agua escorrendo na tela (a onda molhou a camera)
func _gotas_na_tela() -> void:
	var tam := get_viewport().get_visible_rect().size
	var camada := CanvasLayer.new()
	camada.layer = 15
	add_child(camada)
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 0.9)], [0.35, Color(0.85, 0.95, 1.0, 0.5)], [0.8, Color(0.5, 0.75, 1.0, 0.25)], [1.0, Color(1, 1, 1, 0)]])
	for i in 34:
		var g := TextureRect.new()
		g.texture = tex
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var r := randf_range(18.0, 80.0)
		g.size = Vector2(r, r * randf_range(1.0, 1.5))
		g.position = Vector2(randf_range(0, tam.x), randf_range(-0.1, 0.8) * tam.y)
		g.modulate = Color(1, 1, 1, 0.0)
		camada.add_child(g)
		var tw := g.create_tween()
		tw.tween_interval(randf_range(0.0, 0.25))
		tw.tween_property(g, "modulate:a", randf_range(0.5, 0.9), 0.05)
		tw.tween_property(g, "position:y", g.position.y + randf_range(60.0, 220.0), randf_range(0.9, 1.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(g, "modulate:a", 0.0, randf_range(0.9, 1.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	get_tree().create_timer(2.2).timeout.connect(camada.queue_free)

# bolhas subindo do heroi engolido pela agua
func _bolhas_heroi(pe: Vector3) -> void:
	var pt := CPUParticles3D.new()
	var g := _gota_rei(0.16)
	pt.mesh = g.mesh
	g.queue_free()
	pt.amount = 24
	pt.lifetime = 1.0
	pt.one_shot = true
	pt.explosiveness = 0.5
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(0.4, 0.6, 0.3)
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 15.0
	pt.initial_velocity_min = 0.8
	pt.initial_velocity_max = 2.0
	pt.gravity = Vector3(0, 1.5, 0)
	cena.add_child(pt)
	pt.global_position = pe + Vector3(0, 0.8, 0.3)
	pt.emitting = true
	get_tree().create_timer(1.6).timeout.connect(pt.queue_free)

const POSE_MARE := 15   # quadro da pose cravada (tridente no chao)
const TRIDENTE_CRAVADO := [Vector2(250, 70), Vector2(272, 240)]   # topo da haste e dentes no chao, no quadro 15
func _segurar_pose_mare(spr: AnimatedSprite3D, ate: float) -> void:
	var passou := 0.0   # tempo de jogo (as congeladas contam como o resto do golpe)
	# espera chegar na pose cravada
	while is_inside_tree() and is_instance_valid(spr) and spr.animation == "maremoto" and spr.frame < POSE_MARE:
		passou += get_process_delta_time()
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr) or spr.animation != "maremoto":
		return
	spr.pause()
	# segurando: o tridente cravado brilha em dourado ate o fim da mare (haste acesa pulsando, halo e luz
	# onde os dentes cravam, faiscas subindo pela haste); o pergaminho pulsa e a agua gira nos pes dele
	var veias := _veias_rei(spr)
	var topo: Vector3 = anim._ponto_quadro(spr, TRIDENTE_CRAVADO[0]) + Vector3(0, 0, 0.2)
	var dentes: Vector3 = anim._ponto_quadro(spr, TRIDENTE_CRAVADO[1]) + Vector3(0, 0, 0.2)
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.25, Color(1, 0.95, 0.75, 0.8)], [0.6, Color(1, 1, 1, 0.2)], [1.0, Color(1, 1, 1, 0)]])
	var raiz := Node3D.new()
	cena.add_child(raiz)
	var haste := MeshInstance3D.new()
	var qh := QuadMesh.new()
	qh.size = Vector2(topo.distance_to(dentes) * 1.08, 0.45 * anim.escala)
	qh.material = _mat_brilho(Color(2.2, 1.6, 0.5, 0.0), tex)
	haste.mesh = qh
	raiz.add_child(haste)
	haste.global_position = (topo + dentes) * 0.5
	haste.rotation.z = atan2(topo.y - dentes.y, topo.x - dentes.x)
	var halo := MeshInstance3D.new()
	var qa := QuadMesh.new()
	qa.size = Vector2(2.2, 2.2) * anim.escala
	qa.material = _mat_brilho(Color(2.0, 1.5, 0.5, 0.0), tex)
	halo.mesh = qa
	raiz.add_child(halo)
	halo.global_position = dentes + Vector3(0, 0.05, 0.05)
	var luz := OmniLight3D.new()
	luz.light_color = OURO_REI
	luz.omni_range = 4.0
	raiz.add_child(luz)
	luz.global_position = dentes + Vector3(0, 0.4, 0.6)
	# o brilho aparece por cima da mare (a agua e desenhada sobre a cena inteira)
	for mm in [qh.material, qa.material]:
		(mm as StandardMaterial3D).no_depth_test = true
		(mm as StandardMaterial3D).render_priority = 25
	var t := 0.0
	var prox := 0.0
	var resta := ate - passou
	while t < resta and is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree():
		var dt := get_process_delta_time()
		t += dt
		var bat := pow(maxf(0.0, sin(t * 6.0)), 3.0)
		var some := clampf((resta - t) / 0.4, 0.0, 1.0)   # apaga junto com a mare
		_veias_seguir(veias, spr, (0.8 + 0.8 * bat) * some, t * 1.5)
		(qh.material as StandardMaterial3D).albedo_color.a = (0.55 + 0.4 * bat) * some
		(qa.material as StandardMaterial3D).albedo_color.a = (0.6 + 0.4 * bat) * some
		halo.scale = Vector3.ONE * (0.85 + 0.3 * bat)
		luz.light_energy = (2.5 + 3.0 * bat) * some
		prox -= dt
		if prox <= 0.0:
			prox = 0.25
			_respingo_agua(Vector3(dentes.x, 0.15, dentes.z + 0.3), 0.15, 0.35, 6, 3.0, 30.0)
			_faiscas(dentes.lerp(topo, randf()), OURO_REI, 3)
		await get_tree().process_frame
	if is_instance_valid(raiz):
		raiz.queue_free()
	if is_instance_valid(veias.m):
		_veias_apagar(veias, spr)
	if is_instance_valid(spr) and spr.animation == "maremoto":
		spr.play()

func _mare_atinge(pe: Vector3, heroi: String, primeiro: bool) -> void:
	var esc: float = anim.escala
	var c: Vector3 = _centro_heroi(heroi, pe + Vector3(0, 0.9 * esc, 0.35))
	if primeiro:
		# a onda quebra em cima deles: quadro de impacto dourado, clarao, gotas na tela
		_quadro_impacto("tritao_rei", c)   # ja congela sozinho
		_clarao(Color(0.75, 0.9, 1.0), 0.5, 0.5)
		anim.tremer(20, 40)
		_soco_zoom(0.9, 0.8)
	else:
		_hit_stop(0.12)
		anim.tremer(12, 20)
	_impacto_agua(c, heroi, 2.0, false)
	_esguicho_agua(pe + Vector3(0.2 * esc, 1.6 * esc, 0.45), 6.0, 0.8, 1.0)
	get_tree().create_timer(0.06).timeout.connect(_esguicho_agua.bind(pe + Vector3(-0.3 * esc, 1.0 * esc, 0.5), 4.5, 0.7, -1.0))
	_respingo_agua(pe + Vector3(0, 1.4 * esc, 0.4), 0.5, 0.55, 50, 10.0, 75.0)
	get_tree().create_timer(0.08).timeout.connect(_fx3.bind("agua_respingo_chao", pe + Vector3(0, 0.05, 0.4), {"scale": 3.2}))
	_bolhas_heroi(pe)
	_faiscas(c + Vector3(0, 0, 0.3), OURO_REI, 14)
	_recuo_heroi(heroi, 0.7)
	for k in 5:
		get_tree().create_timer(0.3 + 0.3 * float(k)).timeout.connect(_correnteza_heroi.bind(pe, heroi, 1.0 - 0.15 * float(k)))

# a correnteza segue batendo e arrastando o heroi debaixo d'agua
func _correnteza_heroi(pe: Vector3, heroi: String, forca: float) -> void:
	if not is_inside_tree():
		return
	var esc: float = anim.escala
	_recuo_heroi(heroi, 0.3 * forca)
	_respingo_agua(pe + Vector3(0.2, randf_range(0.5, 1.6) * esc, 0.4), 0.2 * forca, 0.35, int(10 * forca), 4.0, 40.0)
	_bolhas_heroi(pe)
	var sh = anim.hud._sprite_heroi(heroi) if heroi != "" else null
	if sh:
		_escorrer_agua(sh as Node3D, 0.4)

func _cena_mare_fim() -> void:
	# garantia: nenhuma camera lenta fica presa depois da cutscene
	if _hs_n == 0:
		_qi_orig = -1.0
		Engine.time_scale = 1.0
	var cam := get_viewport().get_camera_3d()
	if cam and _cam_chuva.has("q0"):
		cam.quaternion = _cam_chuva.q0
		cam.fov = _cam_chuva.fov
	_faixas_cinema(false)
	_escurecer(false)
	_grade(0)
	_foco_miniboss(false)
	_cam_chuva = {}

# ================================================================ REI TRITAO · REGENERACAO (todo turno na fase 1)
# O pergaminho preso no peito bombeia ouro pelas veias e o rei se refaz. Segue o sprite:
#  0-4   a mao vai ao peito: particulas de ouro se juntam ali, luz dourada nasce no pergaminho;
#  5-11  o corpo fica dourado e a agua do mar sobe do chao para dentro dele; o anel dourado que o sprite
#        abre ganha faiscas e luz; as gotas que ele solta pingam aos pes;
#  9     no auge do anel ele absorve o poder do pergaminho e SE CURA (+HP em verde, a barra sobe);
#  14-20 o pergaminho se esgotou e as veias ficam escuras e vazias: ele recarrega, o ouro volta por elas
#        do peito para fora, em batidas (como um coracao) (mascara das veias escuras, `SH_VEIAS_REGEN`);
#  21    o pergaminho se REATIVA: o peito estoura em luz (lampejo, faiscas);
#  24-28 no rugido as veias ficam acesas (mascara dourada) e apagam devagar.
const PEITO_REGEN := Vector2(125, 81)
var _pico_veias := 0.0   # brilho das veias logo depois da reativacao
const SH_VEIAS_REGEN := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform vec4 regiao = vec4(0.0, 0.0, 1.0, 1.0);
uniform float flip = 0.0;
uniform vec2 peito = vec2(0.54, 0.38);
uniform float frente = 0.0;    // quanto o ouro ja correu (0 = so o peito, 1 = o corpo todo)
uniform float pulso = 1.0;
void fragment(){
	vec2 uv = UV;
	if (flip > 0.5) uv.x = 1.0 - uv.x;
	vec4 c = texture(tex, regiao.xy + uv * regiao.zw);
	// veias escuras e vazias: vermelho escuro com verde e azul parecidos (o cobre da armadura tem verde > azul)
	float veia = step(0.16, c.r) * step(c.r, 0.47) * step(c.g, c.r * 0.6) * step(c.b, c.r * 0.62) * step(abs(c.g - c.b), 0.065) * c.a;
	if (veia < 0.01) discard;
	float d = distance(UV, peito) / 0.6;
	float cheio = step(d, frente);
	float cabeca = smoothstep(0.08, 0.0, abs(d - frente)) * step(0.02, frente);   // a ponta do ouro correndo
	float k = cheio * (0.25 + 0.2 * pulso) + cabeca * 0.8;
	if (k < 0.01) discard;
	ALBEDO = vec3(1.0, 0.72, 0.22) * k;
	ALPHA = veia;
}
"""
var sh_veias_regen: Shader

func _regen_rei(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var esc: float = anim.escala
	for _i in 30:
		if spr.animation == "regeneracao":
			break
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr) or spr.animation != "regeneracao":
		return
	var peito := func() -> Vector3: return anim._ponto_quadro(spr, PEITO_REGEN) + Vector3(0, 0, 0.25)
	var pe := (spr.get_parent() as Node3D).global_position
	# luz do pergaminho
	var luz := OmniLight3D.new()
	luz.light_color = OURO_REI
	luz.omni_range = 4.5
	luz.light_energy = 0.0
	cena.add_child(luz)
	# camada das veias escuras enchendo de ouro (mesma copia do quadro do sprite das veias do Rei)
	if sh_veias_regen == null:
		sh_veias_regen = Shader.new()
		sh_veias_regen.code = SH_VEIAS_REGEN
	var vr := _veias_rei(spr)
	var mt_r := ShaderMaterial.new()
	mt_r.shader = sh_veias_regen
	mt_r.render_priority = 3
	mt_r.set_shader_parameter("peito", Vector2(PEITO_REGEN.x / 230.0, PEITO_REGEN.y / 212.0))
	var m_ouro: ShaderMaterial = vr.mt
	var t := 0.0
	var prox := 0.0
	var ult := -1
	var estourou := false
	var curou := false
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "regeneracao":
		var dt := get_process_delta_time()
		t += dt
		var f := spr.frame
		var pc: Vector3 = peito.call()
		luz.global_position = pc + Vector3(0, 0, 0.6)
		prox -= dt
		if f <= 4:
			# particulas de ouro se juntando no peito
			luz.light_energy = lerpf(luz.light_energy, 0.6, dt * 3.0)
			if prox <= 0.0:
				prox = 0.018
				var a0 := randf() * TAU
				var de := pc + Vector3(cos(a0) * randf_range(1.4, 2.8), sin(a0) * randf_range(1.0, 2.2), 0.3) * esc
				_mote_ouro(de, pc)
			vr.m.material_override = m_ouro
			_veias_seguir(vr, spr, 0.12 + 0.04 * float(f), t)
		elif f <= 11:
			# o corpo dourado puxa a agua do mar do chao para dentro dele
			luz.light_energy = lerpf(luz.light_energy, 0.7, dt * 4.0)
			if randf() < dt * 30.0:
				var a1 := randf() * TAU
				_mote_ouro(pc + Vector3(cos(a1) * randf_range(1.4, 2.6), sin(a1) * randf_range(1.0, 2.0), 0.3) * esc, pc)
			if prox <= 0.0:
				prox = 0.03
				var a := randf() * TAU
				var chao := pe + Vector3(cos(a) * randf_range(0.8, 2.2), 0.08, sin(a) * 0.8 + 0.3) * esc
				var g := _gota_rei(randf_range(0.25, 0.4))
				cena.add_child(g)
				g.global_position = chao
				var meio := (chao + pc) * 0.5 + Vector3(randf_range(-0.6, 0.6), 0.6, 0.3)
				var tw := g.create_tween()
				tw.tween_method(_bezier_no.bind(g, chao, meio, pc), 0.0, 1.0, randf_range(0.35, 0.55)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(g.queue_free)
			if f >= 9 and not curou:
				# absorveu o poder do pergaminho: e aqui que ele se cura
				curou = true
				_cura_regen(d, pc)
			if f >= 8 and f != ult:
				# o anel dourado do sprite: faiscas na borda e um pulso de luz
				_faiscas(pc + Vector3(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8), 0.2) * esc, OURO_REI, 8)
				_luz(pc + Vector3(0, 0, 0.8), OURO_REI, 2.0, 3.0, 0.15)
			if f >= 11 and f != ult:
				_respingo_agua(Vector3(pc.x, 0.12, pe.z + 0.3), 0.18, 0.35, 10, 3.0, 40.0)
			vr.m.material_override = m_ouro
			# o sprite ja fica todo dourado nesses quadros: so um toque por cima
			_veias_seguir(vr, spr, 0.0, t)
		elif f <= 20:
			# veias vazias enchendo de ouro do peito para fora, em batidas
			luz.light_energy = lerpf(luz.light_energy, 0.4 + 0.6 * float(f - 14) / 6.0, dt * 4.0)
			vr.m.material_override = mt_r
			_veias_seguir(vr, spr, 0.0, 0.0)
			var fr := clampf((float(f - 14) + fposmod(t * 7.69, 1.0)) / 7.0, 0.0, 1.0)
			var bat := pow(maxf(0.0, sin(t * 7.0)), 6.0)
			mt_r.set_shader_parameter("frente", fr * 1.05)
			mt_r.set_shader_parameter("pulso", bat)
			if f != ult:
				anim.tremer(1, 4)
				_faiscas(pc, OURO_REI, 3)
		else:
			if not estourou and f >= 21:
				estourou = true
				_estouro_regen(d, pc)
			vr.m.material_override = m_ouro
			var fim := clampf(float(28 - f) / 5.0, 0.0, 1.0)
			_pico_veias = maxf(0.0, _pico_veias - dt * 1.4)
			_veias_seguir(vr, spr, (0.3 + 0.25 * pow(maxf(0.0, sin(t * 6.0)), 3.0)) * fim + 2.2 * _pico_veias, t * 2.0)
			luz.light_energy = lerpf(luz.light_energy, 1.0 * fim, dt * 5.0)
		# a copia do quadro do sprite vale para as duas mascaras
		if vr.m.material_override == mt_r:
			var tx := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
			var at := tx as AtlasTexture
			if at:
				var tam := at.atlas.get_size()
				mt_r.set_shader_parameter("tex", at.atlas)
				mt_r.set_shader_parameter("regiao", Vector4(at.region.position.x / tam.x, at.region.position.y / tam.y, at.region.size.x / tam.x, at.region.size.y / tam.y))
				mt_r.set_shader_parameter("flip", 1.0 if spr.flip_h else 0.0)
		ult = f
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if is_instance_valid(luz):
		var tw2 := luz.create_tween()
		tw2.tween_property(luz, "light_energy", 0.0, 0.4)
		tw2.tween_callback(luz.queue_free)
	if is_instance_valid(vr.m):
		(vr.m as Node).queue_free()

# particula de ouro voando em curva ate o peito
func _mote_ouro(de: Vector3, para: Vector3) -> void:
	var meio := (de + para) * 0.5 + Vector3(randf_range(-0.7, 0.7), randf_range(-0.4, 0.8), 0.2)
	var dur := randf_range(0.45, 0.75)
	# cabeca brilhante e um rastro de 3 pontos menores seguindo o mesmo caminho logo atras
	for k in 4:
		var m := MeshInstance3D.new()
		var tam: float = (0.26 if k == 0 else 0.2 - 0.04 * float(k)) * anim.escala
		m.mesh = _quad_brilho(tam)
		var mt := (m.mesh as QuadMesh).material as StandardMaterial3D
		mt.vertex_color_use_as_albedo = false
		mt.albedo_color = Color(2.6, 1.9, 0.6, 1.0 - 0.22 * float(k))
		m.visible = k == 0
		cena.add_child(m)
		m.global_position = de
		var tw := m.create_tween()
		if k > 0:
			tw.tween_interval(0.035 * float(k))
			tw.tween_callback(m.show)
		tw.tween_method(_bezier_no.bind(m, de, meio, para), 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if k == 0:
			tw.tween_callback(_mote_chega.bind(para))
		tw.tween_callback(m.queue_free)

# cada particula que chega faz o pergaminho piscar (ele esta sugando o ouro)
func _mote_chega(p: Vector3) -> void:
	_luz(p + Vector3(0, 0, 0.4), OURO_REI, 1.6, 2.2, 0.08)
	if randf() < 0.35:
		_faiscas(p, OURO_REI, 2)

# campo de cura (como a referencia): no chao, aos pes dele, um disco verde-agua brilhando suave com dois
# aneis concentricos (o de dentro pulsando), cruzes "+" verde-agua subindo devagar e estrelinhas de 4 pontas
# cintilando e subindo. Dura a cura e some suave.
const COR_CURA := Color(0.25, 1.0, 0.75)
const SH_CAMPO_CURA := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float forca = 0.0;
uniform vec3 cor = vec3(0.25, 1.0, 0.75);
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float disco = smoothstep(1.0, 0.1, r) * 0.32;
	float anel1 = smoothstep(0.035, 0.0, abs(r - 0.9));
	float r2 = 0.56 + 0.04 * sin(TIME * 3.0);
	float anel2 = smoothstep(0.03, 0.0, abs(r - r2));
	float k = (disco + anel1 * 1.1 + anel2 * 1.0) * forca;
	if (k < 0.005) discard;
	ALBEDO = cor * k;
	ALPHA = 1.0;
}
"""
var sh_campo_cura: Shader
var _tex_cruz_cura: ImageTexture
var _tex_estrela_cura: ImageTexture

func _texturas_cura() -> void:
	if _tex_cruz_cura == null:
		# cruz "+" em pixel art: miolo claro, borda verde-agua
		var im := Image.create(13, 13, false, Image.FORMAT_RGBA8)
		im.fill(Color(0, 0, 0, 0))
		for x in 13:
			for y in 13:
				var bx := absi(x - 6) <= 2 and y >= 1 and y <= 11
				var by := absi(y - 5) <= 2 and x >= 1 and x <= 11
				if bx or by:
					var dentro := (absi(x - 6) <= 1 and y >= 2 and y <= 10) or (absi(y - 5) <= 1 and x >= 2 and x <= 10)
					im.set_pixel(x, y, Color(0.85, 1.0, 0.95, 1.0) if dentro else Color(0.3, 0.95, 0.75, 0.9))
		_tex_cruz_cura = ImageTexture.create_from_image(im)
	if _tex_estrela_cura == null:
		# estrelinha de 4 pontas
		var im2 := Image.create(15, 15, false, Image.FORMAT_RGBA8)
		im2.fill(Color(0, 0, 0, 0))
		for i in 15:
			var d := absi(i - 7)
			var a := clampf(1.0 - float(d) / 7.5, 0.0, 1.0)
			im2.set_pixel(i, 7, Color(1, 1, 1, a))
			im2.set_pixel(7, i, Color(1, 1, 1, a))
		im2.set_pixel(6, 6, Color(1, 1, 1, 0.5)); im2.set_pixel(8, 8, Color(1, 1, 1, 0.5))
		im2.set_pixel(6, 8, Color(1, 1, 1, 0.5)); im2.set_pixel(8, 6, Color(1, 1, 1, 0.5))
		_tex_estrela_cura = ImageTexture.create_from_image(im2)

# O campo e um ESTADO do rei: depois da Regeneracao ele fica aceso aos pes dele (mais calmo: aneis pulsando,
# cruzes e estrelinhas subindo de vez em quando) ate a Balada da Perola do Mikalel bloquear a cura
# ("mikalel:balada" -> _desfazer_campo_cura). Uma nova Regeneracao com o campo ativo so da um pulso nele.
var _campo_rei := {}
func _campo_cura(spr: AnimatedSprite3D, dur: float) -> void:
	if sh_campo_cura == null:
		sh_campo_cura = Shader.new()
		sh_campo_cura.code = SH_CAMPO_CURA
	_texturas_cura()
	var pe := (spr.get_parent() as Node3D).global_position
	var tx := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	var alt: float = (tx.get_size().y if tx else 212.0) * spr.pixel_size * spr.global_transform.basis.get_scale().y
	var diam := alt * 1.25
	# ja ativo: so um pulso de reforco (forte por um instante, cruzes subindo, e volta ao calmo)
	if not _campo_rei.is_empty() and is_instance_valid(_campo_rei.get("chao")):
		_campo_rei.forte = dur
		for i in 9:
			get_tree().create_timer(randf_range(0.0, dur * 0.6)).timeout.connect(_cruz_cura.bind(pe, diam, alt))
		return
	# o disco no chao
	var chao := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(diam, diam)
	chao.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_campo_cura
	mt.set_shader_parameter("cor", Vector3(COR_CURA.r, COR_CURA.g, COR_CURA.b))
	mt.set_shader_parameter("forca", 0.0)
	mt.render_priority = 1
	chao.material_override = mt
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(chao)
	chao.global_position = Vector3(pe.x, pe.y + 0.04, pe.z + 0.1)
	chao.rotation.x = -PI * 0.5
	chao.scale = Vector3.ONE * 0.7
	chao.create_tween().tween_property(chao, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var luz := OmniLight3D.new()
	luz.light_color = COR_CURA
	luz.light_energy = 0.0
	luz.omni_range = diam * 0.7
	cena.add_child(luz)
	luz.global_position = pe + Vector3(0, 0.5, 0.4)
	# estrelinhas cintilando (sempre, mais fortes na hora da cura)
	var pt := CPUParticles3D.new()
	var qe := QuadMesh.new()
	qe.size = Vector2(0.22, 0.22) * anim.escala
	var me := StandardMaterial3D.new()
	me.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	me.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	me.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	me.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	me.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	me.albedo_texture = _tex_estrela_cura
	me.vertex_color_use_as_albedo = true
	qe.material = me
	pt.mesh = qe
	pt.amount = 24
	pt.lifetime = 1.4
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(diam * 0.45, alt * 0.4, diam * 0.25)
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 8.0
	pt.initial_velocity_min = 0.3
	pt.initial_velocity_max = 0.9
	pt.gravity = Vector3.ZERO
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.3
	var gr := Gradient.new()
	gr.set_color(0, Color(0.5, 1.4, 1.1, 0.0))
	gr.add_point(0.25, Color(0.6, 1.6, 1.2, 1.0))
	gr.add_point(0.5, Color(0.4, 1.0, 0.8, 0.3))
	gr.add_point(0.7, Color(0.6, 1.6, 1.2, 1.0))
	gr.set_color(gr.get_point_count() - 1, Color(0.4, 1.0, 0.8, 0.0))
	pt.color_ramp = gr
	cena.add_child(pt)
	pt.global_position = pe + Vector3(0, alt * 0.45, 0.2)
	pt.emitting = true
	_campo_rei = {"chao": chao, "mt": mt, "luz": luz, "pt": pt, "pe": pe, "diam": diam, "alt": alt, "forte": dur, "k": _k_rei(spr)}
	# icone de regeneracao na HUD enquanto a cura estiver ativa (sem numero: dura ate a Balada)
	var hud = anim.hud
	if hud and hud.has_method("status_inimigo"):
		hud.status_inimigo(_campo_rei.k, "regeneracao", 1)
	for i in 9:
		get_tree().create_timer(randf_range(0.0, dur * 0.6)).timeout.connect(_cruz_cura.bind(pe, diam, alt))
	_campo_vivo(_campo_rei)

# indice do inimigo na HUD a partir do sprite (o Rei)
func _k_rei(spr: AnimatedSprite3D) -> int:
	var hud = anim.hud
	for k in hud.inimigos.size():
		if spr.get_parent() == hud.inimigos[k].no3d or spr.get_parent().get_parent() == hud.inimigos[k].no3d:
			return k
	return 0

# mantem o campo aceso: forte logo depois da cura, depois calmo (aneis pulsando, uma cruz de vez em quando)
func _campo_vivo(c: Dictionary) -> void:
	var f := 0.0
	var prox := 0.0
	while is_inside_tree() and is_instance_valid(c.get("chao")) and not c.get("desfazendo", false):
		var dt := get_process_delta_time()
		c.forte = maxf(0.0, float(c.forte) - dt)
		var alvo := 1.0 if float(c.forte) > 0.0 else 0.45
		f = lerpf(f, alvo, dt * 4.0)
		(c.mt as ShaderMaterial).set_shader_parameter("forca", f * (0.92 + 0.08 * sin(Time.get_ticks_msec() / 400.0)))
		(c.luz as OmniLight3D).light_energy = 1.2 * f
		prox -= dt
		if prox <= 0.0 and float(c.forte) <= 0.0:
			prox = randf_range(0.6, 1.1)
			_cruz_cura(c.pe, c.diam, c.alt)
		await get_tree().process_frame

# comeco do turno do Rei com o campo ativo: o campo pulsa, cruzes sobem e ele cura 8% (numero verde).
# Publico: o sistema de batalha chama no comeco de cada turno dele (no testador, quando uma acao dele comeca).
const CURA_REI := 0.08
func tique_cura_rei(k: int) -> void:
	if _campo_rei.is_empty() or not is_instance_valid(_campo_rei.get("chao")):
		return
	var c := _campo_rei
	c.forte = 0.9
	for i in 5:
		get_tree().create_timer(randf_range(0.0, 0.5)).timeout.connect(_cruz_cura.bind(c.pe, c.diam, c.alt))
	var hud = anim.hud
	if hud and hud.has_method("cura_inimigo"):
		hud.cura_inimigo(k, int(400.0 * CURA_REI))

# Balada da Perola: corta a cura do Rei por 2 turnos dele (3 com Encore). Icone "cura bloqueada" com os turnos
# na HUD; o contador desce no fim de cada turno dele; ao zerar a cura volta e ele pode usar a Regeneracao de novo.
var _bloqueio_cura := 0
var _turno_sem_cura := false
func bloquear_cura_rei(k: int, turnos: int) -> void:
	_bloqueio_cura = maxi(_bloqueio_cura, turnos)
	_turno_sem_cura = false
	var hud = anim.hud
	if hud and hud.has_method("status_inimigo"):
		hud.status_inimigo(k, "cura_bloqueada", _bloqueio_cura)
	_texto_status(anim._pos_inimigo(k) + Vector3(0, 2.8, 0.3), "Cura bloqueada", Color(0.92, 0.9, 1.0))

func _passar_turno_bloqueio(k: int) -> void:
	_turno_sem_cura = false
	_bloqueio_cura = maxi(0, _bloqueio_cura - 1)
	var hud = anim.hud
	if hud and hud.has_method("status_inimigo"):
		hud.status_inimigo(k, "cura_bloqueada", _bloqueio_cura)
	if _bloqueio_cura == 0:
		_texto_status(anim._pos_inimigo(k) + Vector3(0, 2.8, 0.3), "Cura liberada", Color(0.55, 1.0, 0.75))

# a Balada da Perola bloqueia a cura: o campo se desfaz (os aneis abrem e apagam, cruzes se dissolvem)
func _desfazer_campo_cura() -> void:
	var c := _campo_rei
	_campo_rei = {}
	if c.is_empty() or not is_instance_valid(c.get("chao")):
		return
	c.desfazendo = true
	var hud = anim.hud
	if hud and hud.has_method("status_inimigo"):
		hud.status_inimigo(int(c.get("k", 0)), "regeneracao", 0)
	var chao: MeshInstance3D = c.chao
	var tw := chao.create_tween().set_parallel()
	tw.tween_property(chao, "scale", Vector3.ONE * 1.25, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c.mt, "shader_parameter/forca", 0.0, 0.6)
	tw.chain().tween_callback(chao.queue_free)
	if is_instance_valid(c.luz):
		var tl := (c.luz as Node).create_tween()
		tl.tween_property(c.luz, "light_energy", 0.0, 0.5)
		tl.tween_callback((c.luz as Node).queue_free)
	if is_instance_valid(c.pt):
		(c.pt as CPUParticles3D).emitting = false
		get_tree().create_timer(1.5).timeout.connect((c.pt as Node).queue_free)

func _cruz_cura(pe: Vector3, diam: float, alt: float) -> void:
	if not is_inside_tree():
		return
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	var t: float = randf_range(0.5, 0.8) * anim.escala
	q.size = Vector2(t, t)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mt.albedo_texture = _tex_cruz_cura
	mt.albedo_color = Color(0.45, 1.25, 1.0, 0.0)   # verde-agua
	q.material = mt
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	var a := randf() * TAU
	var p := pe + Vector3(cos(a) * diam * randf_range(0.25, 0.45), alt * randf_range(0.1, 0.5), sin(a) * diam * 0.2 + 0.3)
	m.global_position = p
	var tw := m.create_tween()
	tw.tween_property(mt, "albedo_color:a", 0.95, 0.2)
	tw.parallel().tween_property(m, "global_position:y", p.y + alt * 0.35, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mt, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(m.queue_free)

# quadro 9 (o anel dourado no auge): ele absorve o poder do pergaminho e se cura
func _cura_regen(d: Dictionary, pc: Vector3) -> void:
	if _turno_sem_cura:
		# a Balada esta segurando a cura: um brilho perolado corta o poder e nada cura
		_luz(pc + Vector3(0, 0, 0.8), Color(0.9, 0.88, 1.0), 4.0, 4.0, 0.3)
		_faiscas(pc, Color(0.95, 0.92, 1.0), 20)
		_onda_perola(pc)
		_texto_status(pc + Vector3(0, 1.6, 0.3), "Cura bloqueada", Color(0.92, 0.9, 1.0))
		return
	_campo_cura(d.spr, 1.8)
	_luz(pc + Vector3(0, 0, 0.8), Color(0.6, 1.0, 0.6), 1.8, 4.0, 0.4)
	_faiscas(pc, Color(0.7, 1.0, 0.6), 8)
	# numero verde e a barra sobe (so visual; a regra da cura fica no sistema de batalha)
	var hud = anim.hud
	if hud and hud.has_method("cura_inimigo"):
		hud.cura_inimigo(int(d.get("k", 0)), int(400.0 * CURA_REI))   # 8% da vida

# quadro 21: o pergaminho se reativa (estoura no peito e o ouro volta a correr pelas veias)
func _estouro_regen(d: Dictionary, pc: Vector3) -> void:
	_foco_miniboss(true)
	_quadro_impacto("tritao_rei", pc)   # quadro de impacto dourado (ja congela sozinho)
	_luz(pc + Vector3(0, 0, 0.8), OURO_REI, 12.0, 8.0, 0.45)
	_clarao(Color(1.0, 0.82, 0.4), 0.3, 0.4)
	_linhas_radiais(pc, Color(1.0, 0.95, 0.7, 0.85), Color(1.0, 0.68, 0.2, 0.75))
	_faiscas(pc, OURO_REI, 60)
	_soco_zoom(0.9, 0.6)
	_tranco_camera(-1.0)
	anim.tremer(14, 22)
	_onda_reativa(pc)
	_pico_veias = 1.0
	get_tree().create_timer(1.2).timeout.connect(_foco_miniboss.bind(false))

# anel perolado que corta a cura (a Balada segurando o poder do pergaminho)
func _onda_perola(pc: Vector3) -> void:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.8, 0.9, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	tex.gradient = g
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = _mat_brilho(Color(1.6, 1.55, 1.9, 1.0), tex)
	m.mesh = q
	cena.add_child(m)
	m.global_position = pc + Vector3(0, 0, 0.3)
	m.scale = Vector3.ONE * 2.6 * anim.escala
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 0.4, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(q.material, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(m.queue_free)

# onda de choque dourada saindo do peito: anel de luz que abre rapido e apaga
func _onda_reativa(pc: Vector3) -> void:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.78, 0.88, 0.95, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	tex.gradient = g
	for k in 2:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		q.material = _mat_brilho(Color(2.4, 1.7, 0.6, 1.0), tex)
		m.mesh = q
		cena.add_child(m)
		m.global_position = pc + Vector3(0, 0, 0.3)
		m.scale = Vector3.ONE * 0.3
		var tw := m.create_tween()
		tw.tween_interval(0.08 * k)
		tw.tween_property(m, "scale", Vector3.ONE * (6.0 - 1.5 * k) * anim.escala, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(q.material, "albedo_color:a", 0.0, 0.45)
		tw.tween_callback(m.queue_free)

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


# ================================================================ REI TRITAO: INVOCAR TRITOES
# Ele ruge e aponta: as veias de ouro do peito acendem, a luz junta na mao que aponta e, na ordem
# (quadro de impacto), um pulso dourado sai da mao e o chao treme. Particulas de ouro correm ate os 2
# lugares de invocacao; ali o chao borbulha com um anel dourado e sobe uma coluna de agua com a silhueta
# do tritao dentro. A coluna desaba em respingos e o tritao aparece molhado (escuro), clareando ate a cor
# normal, pingando. Quem chama as colunas e quem cria os tritoes e o testador/sistema de batalha
# (coluna_tritao), na ordem do Rei.
# mao que aponta (quadros 1 a 10 da animacao invocar, folha 230x212)
const MAO_INVOCAR := {1: Vector2(195, 75), 2: Vector2(222, 73), 3: Vector2(222, 73), 4: Vector2(220, 73), 5: Vector2(220, 74),
	6: Vector2(220, 75), 7: Vector2(222, 75), 8: Vector2(220, 75), 9: Vector2(220, 76), 10: Vector2(215, 85)}
var _mao_rei := Vector3.ZERO

func _invocar_rei_carga(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	while is_inside_tree() and is_instance_valid(spr) and spr.animation != "invocar":
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	var imp: int = int(spr.sprite_frames.get_meta("impacto_invocar", 3))
	var veias := _veias_rei(spr)
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.2, Color(1, 0.9, 0.6, 0.85)], [0.55, Color(1, 1, 1, 0.2)], [1.0, Color(1, 1, 1, 0)]])
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1) * anim.escala
	q.material = _mat_brilho(Color(2.2, 1.6, 0.5, 0.0), tex)
	(q.material as StandardMaterial3D).no_depth_test = true
	(q.material as StandardMaterial3D).render_priority = 21
	halo.mesh = q
	cena.add_child(halo)
	var luz := OmniLight3D.new()
	luz.light_color = OURO_REI
	luz.omni_range = 4.0
	cena.add_child(luz)
	var t := 0.0
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "invocar" and spr.frame <= 10:
		var dt := get_process_delta_time()
		t += dt
		var f := spr.frame
		var carga := clampf(float(f) / float(imp), 0.0, 1.0)
		var bat := pow(maxf(0.0, sin(t * TAU * 3.0)), 4.0)
		var pulso := lerpf(0.4, 1.6, carga) + 0.5 * bat if f < imp else 1.3 + 0.4 * bat
		_veias_seguir(veias, spr, pulso, t * 1.6)
		if MAO_INVOCAR.has(f):
			_mao_rei = anim._ponto_quadro(spr, MAO_INVOCAR[f]) + Vector3(0, 0, 0.3)
			halo.global_position = _mao_rei
			luz.global_position = _mao_rei + Vector3(0, 0, 0.4)
			var a := (0.35 + 0.5 * carga + 0.2 * bat) if f < imp else (0.75 + 0.25 * bat) * clampf(1.0 - float(f - 8) / 3.0, 0.0, 1.0)
			(q.material as StandardMaterial3D).albedo_color.a = a
			halo.scale = Vector3.ONE * (0.6 + 0.5 * a)
			luz.light_energy = 3.5 * a
		await get_tree().process_frame
	if is_instance_valid(halo):
		var tw := halo.create_tween()
		tw.tween_property(halo, "scale", Vector3.ONE * 0.01, 0.2)
		tw.tween_callback(halo.queue_free)
	if is_instance_valid(luz):
		luz.queue_free()
	if is_inside_tree() and is_instance_valid(spr):
		_veias_apagar(veias, spr)
	elif is_instance_valid(veias.m):
		(veias.m as Node).queue_free()

# a ordem: pulso dourado sai da mao (aneis de frente para a camera), faiscas, luz, tremor curto
func _invocar_rei_ordem(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var c: Vector3 = anim._ponto_quadro(spr, MAO_INVOCAR[3]) + Vector3(0, 0, 0.3)
	_mao_rei = c
	var anel_tex := _textura_radial([[0.0, Color(1, 1, 1, 0)], [0.74, Color(1, 1, 1, 0)], [0.86, Color(1, 1, 1, 1)], [0.93, Color(1, 1, 1, 0.3)], [1.0, Color(1, 1, 1, 0)]])
	for i in 3:
		var a := MeshInstance3D.new()
		var qa := QuadMesh.new()
		qa.size = Vector2(1, 1) * 1.9 * anim.escala
		qa.material = _mat_brilho(Color(2.4, 1.7, 0.5, 0.95) if i != 1 else Color(0.8, 1.6, 2.2, 0.7), anel_tex)
		(qa.material as StandardMaterial3D).no_depth_test = true
		(qa.material as StandardMaterial3D).render_priority = 21
		a.mesh = qa
		cena.add_child(a)
		a.global_position = c
		a.scale = Vector3.ONE * 0.08
		var tw := a.create_tween()
		tw.tween_interval(0.08 * i)
		tw.tween_property(a, "scale", Vector3.ONE * (1.0 - 0.22 * i), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(qa.material, "albedo_color:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(a.queue_free)
	_faiscas(c, OURO_REI, 22)
	_luz(c + Vector3(0, 0, 0.4), OURO_REI, 5.0, 4.5, 0.4)
	_clarao(Color(1.0, 0.8, 0.35), 0.08, 0.25)
	_soco_zoom(0.94, 0.3)
	anim.tremer(8, 14)

# --- coluna de agua (pixel art, de frente para a camera, so gira em volta do eixo vertical)
const SH_COLUNA_AGUA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float topo = 0.0;     // altura alcancada (0..1)
uniform float larg = 1.0;
uniform float queda = 0.0;    // 0..1 a coluna desaba
uniform float px_x = 64.0;
uniform float px_y = 128.0;
uniform float semente = 0.0;
uniform float brilho = 1.0;
uniform vec3 fundo = vec3(0.05, 0.16, 0.36);
uniform vec3 agua = vec3(0.13, 0.40, 0.72);
uniform vec3 claro = vec3(0.32, 0.65, 0.90);
uniform vec3 espuma = vec3(0.80, 0.94, 1.0);
uniform vec3 ouro = vec3(1.0, 0.78, 0.3);
float h(float x){ return fract(sin(x * 78.233 + semente) * 43758.5453); }
float h2(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233)) + semente) * 43758.5453); }
float ruido(float x){ float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(i), h(i + 1.0), f); }
void vertex(){
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
}
void fragment(){
	float tq = floor(TIME * 12.0) / 12.0;                       // 12 fps em degraus, como os sprites
	vec2 cel = floor(UV * vec2(px_x, px_y));
	vec2 c = (cel + 0.5) / vec2(px_x, px_y);
	float x = (c.x - 0.5) * 2.0;
	float y = 1.0 - c.y;                                        // 0 no chao, 1 no alto
	float alto = topo * (1.0 - queda * queda);
	float borda_topo = alto + 0.035 * (ruido(x * 7.0 + tq * 11.0) - 0.5) * 2.0;
	// corpo: pe largo, ondulando enquanto sobe; coroa de espuma no topo
	float w = 0.30 + 0.24 * smoothstep(0.16, 0.0, y) + 0.06 * (ruido(y * 10.0 - tq * 16.0) - 0.5) * 2.0;
	w += 0.2 * exp(-pow((y - alto + 0.03) / 0.045, 2.0)) * (1.0 - queda);
	w *= larg * (1.0 + queda * 0.8);
	float dentro = step(abs(x), w) * step(y, borda_topo);
	// desabando: o corpo se parte em fios que caem
	float fios = step(queda * 0.85, fract(y * 9.0 + h(floor(x * 8.0)) * 3.0 + tq * 5.0));
	dentro *= mix(1.0, fios, smoothstep(0.05, 0.4, queda));
	// spray acima do topo
	float spray = step(0.94, h2(cel + floor(tq * 12.0))) * step(alto, y) * step(y, alto + 0.12) * step(abs(x), w + 0.15) * (1.0 - queda);
	float a = max(dentro, spray);
	if (a < 0.5) discard;
	float bx = abs(x) / max(w, 0.001);
	vec3 col = agua;
	float faixa = step(fract(y * 5.0 - tq * 3.2 + ruido(x * 4.0 + 1.7) * 2.0), 0.26);
	col = mix(col, claro, faixa);
	col = mix(col, espuma, step(abs(x - 0.25 * sin(y * 7.0 - tq * 9.0)), 0.05));      // fio de espuma no meio
	col = mix(col, espuma, step(alto - 0.09, y));                                      // coroa
	col = mix(col, espuma, step(y, 0.05) * step(0.4, h2(cel + tq)));                   // espuma no pe
	col = mix(col, fundo, step(0.82, bx));                                             // borda funda
	col = mix(col, espuma, spray);
	float ouro_k = step(0.985, h2(cel * 0.5 + floor(tq * 6.0))) * dentro;              // brilhos de ouro do rei
	col = mix(col, ouro * 1.7, ouro_k);
	ALBEDO = col * brilho;
	// translucida por dentro (deixa ver a silhueta), solida na borda, espuma e ouro
	ALPHA = max(mix(0.62, 1.0, step(0.82, bx)), max(spray, max(ouro_k, step(alto - 0.09, y))));
}
"""
var sh_coluna_agua: Shader

# Chamado no impacto do invocar (pelo testador ou pelo sistema de batalha) para cada tritao que chega.
# slot: lugar no chao; spr: o tritao ja criado e escalado (invisivel); atraso: segundos depois da ordem.
func coluna_tritao(slot: Node3D, spr: AnimatedSprite3D, atraso: float, da_mao := true, mais_larga := 1.0) -> void:
	var pe := slot.global_position
	var py := spr.position.y
	var ps: float = spr.pixel_size
	var corpo := EscalaBatalha._corpo(spr)
	var alt_corpo := float(corpo.size.y) * ps if corpo.size.y > 0 else 1.6
	var larg_corpo := alt_corpo * 0.8   # _corpo guarda a altura do quadro em size.x: a largura sai da altura
	spr.visible = false
	# o ouro da ordem corre da mao do Rei ate o lugar
	if da_mao and _mao_rei != Vector3.ZERO:
		for i in 5:
			get_tree().create_timer(0.03 * i).timeout.connect(_mote_ouro.bind(_mao_rei, pe + Vector3(randf_range(-0.3, 0.3), 0.3, 0.2)))
	await get_tree().create_timer(atraso).timeout
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# 1) o chao borbulha e acende: anel dourado deitado no chao + bolhas
	var anel_tex := _textura_radial([[0.0, Color(1, 1, 1, 0)], [0.62, Color(1, 1, 1, 0.12)], [0.8, Color(1, 1, 1, 1)], [0.9, Color(1, 1, 1, 0.35)], [1.0, Color(1, 1, 1, 0)]])
	var anel := MeshInstance3D.new()
	var qa := QuadMesh.new()
	qa.size = Vector2(1.9, 1.9) * maxf(1.0, alt_corpo / 1.8)
	qa.material = _mat_brilho(Color(1.8, 1.3, 0.45, 0.0), anel_tex)
	anel.mesh = qa
	cena.add_child(anel)
	anel.global_position = pe + Vector3(0, 0.05, 0)
	anel.rotation.x = -PI / 2
	anel.scale = Vector3.ONE * 0.3
	var twa := anel.create_tween()
	twa.tween_property(anel, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	twa.parallel().tween_property(qa.material, "albedo_color:a", 0.75, 0.15)
	var borbulha := CPUParticles3D.new()
	var g := _gota_rei(0.14)
	borbulha.mesh = g.mesh
	g.queue_free()
	borbulha.amount = 26
	borbulha.lifetime = 0.45
	borbulha.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	borbulha.emission_sphere_radius = 0.7 * maxf(1.0, alt_corpo / 1.8)
	borbulha.direction = Vector3(0, 1, 0)
	borbulha.spread = 20.0
	borbulha.initial_velocity_min = 1.2
	borbulha.initial_velocity_max = 2.6
	borbulha.gravity = Vector3(0, -9.0, 0)
	cena.add_child(borbulha)
	borbulha.global_position = pe + Vector3(0, 0.1, 0.2)
	borbulha.emitting = true
	_luz(pe + Vector3(0, 0.4, 0.5), OURO_REI, 3.0, 3.5, 0.45)
	await get_tree().create_timer(0.42).timeout
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	borbulha.emitting = false
	get_tree().create_timer(0.6).timeout.connect(borbulha.queue_free)
	# 2) a coluna sobe
	if sh_coluna_agua == null:
		sh_coluna_agua = Shader.new()
		sh_coluna_agua.code = SH_COLUNA_AGUA
	var H := alt_corpo * 1.45 + 0.9
	var W := maxf(2.1, larg_corpo * 1.15) * mais_larga
	var col := MeshInstance3D.new()
	var qc := QuadMesh.new()
	qc.size = Vector2(W, H)
	col.mesh = qc
	var mt := ShaderMaterial.new()
	mt.shader = sh_coluna_agua
	mt.set_shader_parameter("px_x", W / 0.03)
	mt.set_shader_parameter("px_y", H / 0.03)
	mt.set_shader_parameter("semente", randf() * 40.0)
	mt.set_shader_parameter("topo", 0.0)
	mt.set_shader_parameter("larg", 0.5)
	mt.set_shader_parameter("queda", 0.0)
	mt.set_shader_parameter("brilho", 0.95)
	mt.render_priority = 11
	col.material_override = mt
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(col)
	col.global_position = pe + Vector3(0, H * 0.5, 0.35)
	var tw := col.create_tween()
	tw.tween_method(func(v): mt.set_shader_parameter("topo", v), 0.0, 1.0, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v): mt.set_shader_parameter("larg", v), 0.5, 1.0, 0.3)
	_respingo_agua(pe + Vector3(0, 0.3, 0.4), 0.9, 0.55, 30, 7.0, 40.0)
	_esguicho_agua(pe + Vector3(0, 0.4, 0.4), 2.2, 0.55, 1.0)
	_esguicho_agua(pe + Vector3(0, 0.4, 0.4), 2.2, 0.55, -1.0)
	_luz(pe + Vector3(0, H * 0.5, 0.8), Color(0.35, 0.7, 1.0), 3.5, 4.0, 1.2)
	anim.tremer(5, 10)
	get_tree().create_timer(0.28).timeout.connect(_respingo_agua.bind(pe + Vector3(0, H * 0.95, 0.4), 0.8, 0.5, 20, 5.0, 60.0))
	# a silhueta do tritao sobe dentro da coluna, escura
	spr.position.y = py - alt_corpo * 0.7
	spr.modulate = Color(0.12, 0.26, 0.5)
	spr.visible = true
	var tws := spr.create_tween()
	tws.tween_interval(0.08)
	tws.tween_property(spr, "position:y", py, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.95).timeout
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# 3) a coluna desaba: cai em fios, respingo grande no chao, o tritao aparece molhado e clareia
	var twq := col.create_tween()
	twq.tween_method(func(v): mt.set_shader_parameter("queda", v), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	twq.tween_callback(col.queue_free)
	get_tree().create_timer(0.3).timeout.connect(_respingo_agua.bind(pe + Vector3(0, 0.25, 0.45), 1.1, 0.6, 36, 6.0, 70.0))
	get_tree().create_timer(0.3).timeout.connect(_esguicho_agua.bind(pe + Vector3(0, 0.3, 0.45), 2.6, 0.6, 1.0))
	get_tree().create_timer(0.3).timeout.connect(_esguicho_agua.bind(pe + Vector3(0, 0.3, 0.45), 2.6, 0.6, -1.0))
	var twm := spr.create_tween()
	twm.tween_property(spr, "modulate", Color(0.45, 0.62, 0.85), 0.35)
	twm.tween_property(spr, "modulate", Color(1.5, 1.35, 1.0), 0.12)   # lampejo do ouro do rei
	twm.tween_property(spr, "modulate", Color.WHITE, 0.45)
	twa.kill()
	var twa2 := anel.create_tween()
	twa2.tween_property(qa.material, "albedo_color:a", 0.0, 0.6)
	twa2.tween_callback(anel.queue_free)
	# pingando: gotas escorrem do corpo e caem
	var pinga := CPUParticles3D.new()
	var g2 := _gota_rei(0.1)
	pinga.mesh = g2.mesh
	g2.queue_free()
	pinga.amount = 22
	pinga.lifetime = 0.55
	pinga.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pinga.emission_box_extents = Vector3(alt_corpo * 0.22, alt_corpo * 0.4, 0.1)
	pinga.direction = Vector3(0, -1, 0)
	pinga.spread = 8.0
	pinga.initial_velocity_min = 0.2
	pinga.initial_velocity_max = 0.6
	pinga.gravity = Vector3(0, -7.0, 0)
	cena.add_child(pinga)
	pinga.global_position = pe + Vector3(0, alt_corpo * 0.5, 0.3)
	pinga.emitting = true
	get_tree().create_timer(1.3).timeout.connect(func(): if is_instance_valid(pinga): pinga.emitting = false)
	get_tree().create_timer(2.0).timeout.connect(pinga.queue_free)
	await get_tree().create_timer(0.9).timeout


# Renascer da espuma (tritao invocado, uma vez, 30% do HP): o corpo caido afunda numa poca de espuma que
# borbulha; o ouro do Rei corre do peito dele ate a poca; o tritao volta subindo numa coluna de agua
# (a mesma da invocacao), aparece "Renasce!" e a barra volta a 30%.
func _poca_espuma(pe: Vector3, raio: float) -> Node3D:
	var raiz := Node3D.new()
	cena.add_child(raiz)
	raiz.global_position = pe + Vector3(0, 0.04, 0)
	for camada in [[1.0, Color(0.25, 0.55, 0.9, 0.75), [[0.0, Color(1, 1, 1, 0.9)], [0.6, Color(1, 1, 1, 0.75)], [0.85, Color(1, 1, 1, 0.3)], [1.0, Color(1, 1, 1, 0)]]],
			[0.72, Color(1.4, 1.6, 1.8, 0.95), [[0.0, Color(1, 1, 1, 1)], [0.45, Color(1, 1, 1, 0.85)], [0.7, Color(1, 1, 1, 0.2)], [1.0, Color(1, 1, 1, 0)]]]]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 1.0) * raio * 2.0 * camada[0]
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_texture = _textura_radial(camada[2])
		mt.albedo_color = camada[1]
		mt.render_priority = 2
		q.material = mt
		m.mesh = q
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation.x = -PI / 2
		raiz.add_child(m)
	# bolhas estourando na espuma
	var pt := CPUParticles3D.new()
	var g := _gota_rei(0.12)
	pt.mesh = g.mesh
	g.queue_free()
	pt.amount = 30
	pt.lifetime = 0.4
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(raio * 1.6, 0.02, raio * 0.6)
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 25.0
	pt.initial_velocity_min = 0.5
	pt.initial_velocity_max = 1.4
	pt.gravity = Vector3(0, -4.0, 0)
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.2
	raiz.add_child(pt)
	pt.position = Vector3(0, 0.05, 0.1)
	pt.emitting = true
	raiz.scale = Vector3.ONE * 0.1
	var tw := raiz.create_tween()
	tw.tween_property(raiz, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return raiz

func _renascer_espuma(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var slot: Node3D = d.slot
	var k: int = int(d.k)
	if not is_instance_valid(spr):
		return
	var pe := slot.global_position
	var corpo := EscalaBatalha._corpo(spr)
	var alt := float(corpo.size.y) * spr.pixel_size if corpo.size.y > 0 else 1.6
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# a espuma brota em volta do corpo caido
	var poca := _poca_espuma(pe, maxf(0.7, alt * 0.45))
	_respingo_agua(pe + Vector3(0, 0.2, 0.3), 0.6, 0.45, 14, 3.5, 50.0)
	_luz(pe + Vector3(0, 0.4, 0.5), Color(0.5, 0.85, 1.0), 2.5, 3.0, 1.4)
	# o ouro do Rei corre do peito dele ate a espuma
	var rei := cena.get_tree().current_scene.find_child("TritaoRei", true, false) as AnimatedSprite3D
	if rei:
		var peito: Vector3 = anim._ponto_quadro(rei, PEITO_REI)
		_luz(peito + Vector3(0, 0, 0.4), OURO_REI, 3.0, 3.0, 0.4)
		for i in 7:
			get_tree().create_timer(0.06 * i).timeout.connect(_mote_ouro.bind(peito, pe + Vector3(randf_range(-0.4, 0.4), 0.15, 0.2)))
	# o corpo afunda na espuma (o chao esconde o que desce)
	var y0 := spr.position.y
	var tw := spr.create_tween()
	tw.tween_property(spr, "modulate", Color(0.55, 0.75, 1.0), 0.4)
	tw.parallel().tween_property(spr, "position:y", y0 - alt * 0.9, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	_respingo_agua(pe + Vector3(0, 0.15, 0.3), 0.7, 0.5, 18, 4.0, 45.0)
	spr.visible = false
	spr.position.y = y0
	spr.modulate = Color.WHITE
	spr.play("idle")
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	var twp := poca.create_tween()
	twp.tween_interval(0.5)
	twp.tween_property(poca, "scale", Vector3.ONE * 0.01, 0.5)
	twp.tween_callback(poca.queue_free)
	# volta numa coluna de agua (a mesma da invocacao)
	await coluna_tritao(slot, spr, 0.0, false)
	if not is_instance_valid(spr):
		return
	var h = anim.hud
	if h and k < h.inimigos.size():
		var e: Dictionary = h.inimigos[k]
		e.morto = false
		e.hp = 0.0
		h.cura_inimigo(k, 120)   # 30% de 400
	_texto_status(pe + Vector3(0, alt + 0.6, 0.3), "Renasce!", Color(0.55, 0.9, 1.0))

# segunda queda: o tritao se desfaz em agua e a barra sai
func _tritao_some(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var slot: Node3D = d.slot
	var pe := slot.global_position
	_respingo_agua(pe + Vector3(0, 0.3, 0.3), 0.9, 0.55, 26, 5.0, 60.0)
	_esguicho_agua(pe + Vector3(0, 0.3, 0.4), 2.0, 0.5, 1.0)
	_esguicho_agua(pe + Vector3(0, 0.3, 0.4), 2.0, 0.5, -1.0)
	if is_instance_valid(spr):
		spr.visible = false
	for f in slot.get_children():
		if f is MeshInstance3D:
			(f as Node3D).visible = false
	var h = anim.hud
	if h:
		h.ativar_inimigo(slot, false)


# ================================================================ REI TRITAO: FURIA (fase 1 -> 2)
# Transicao (normal_para_furioso + furia 0-7): HUD some, cena escurece, camera fecha; as veias pulsam cada
# vez mais rapido, a agua do chao treme em respingos e o ouro sobe em volta dele. Rugido (furia 9): congelada,
# quadro de impacto dourado, linhas radiais, aneis de som saindo da boca, ondas de choque na agua do chao,
# tremor forte e longo. Raios (11-15): arcos dourados estalando no corpo. Quadros 16-17 (circulo amarelo
# chapado da folha): cobertos por um clarao dourado. Depois: aura dourada leve contornando a silhueta
# (brilho subindo como chama) e motas de ouro subindo, enquanto ele estiver furioso.
const BOCA_FURIA_REI := Vector2(125, 40)
const PEITO_FURIA_REI := Vector2(125, 72)

func _quadro_de(spr: AnimatedSprite3D, anim_nome: String, f: int) -> bool:
	# espera ate a animacao chegar no quadro f (false se trocou de animacao ou saiu da cena)
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree():
		if spr.animation == anim_nome and spr.frame >= f:
			return true
		if spr.animation != anim_nome and spr.animation != "normal_para_furioso" and spr.animation != "furia":
			return false
		await get_tree().process_frame
	return false

func _furia_rei(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	_foco_miniboss(true)
	_escurecer(true, spr.global_position + Vector3(0, 2.5, 0))
	var cam := get_viewport().get_camera_3d()
	var fov0 := cam.fov if cam else 0.0
	if cam:
		cam.create_tween().tween_property(cam, "fov", fov0 * 0.93, 1.4).set_trans(Tween.TRANS_SINE)
	var veias := _veias_rei(spr)
	var t := 0.0
	var pe: Vector3 = (spr.get_parent() as Node3D).global_position
	# carga: ate o quadro 8 da furia
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and not (spr.animation == "furia" and spr.frame >= 9):
		var dt := get_process_delta_time()
		t += dt
		var carga := clampf(t / 1.9, 0.0, 1.0)
		var bat := pow(maxf(0.0, sin(t * TAU * lerpf(1.2, 4.5, carga))), 4.0)
		_veias_seguir(veias, spr, 0.5 + 1.6 * carga + 0.9 * bat, t * 2.0)
		if randf() < dt * lerpf(3.0, 14.0, carga):
			_respingo_agua(pe + Vector3(randf_range(-2.4, 2.4), 0.1, randf_range(-1.2, 1.2)), 0.35, 0.35, 4, 2.5, 30.0)
		if randf() < dt * lerpf(4.0, 18.0, carga):
			var de: Vector3 = pe + Vector3(randf_range(-2.2, 2.2), randf_range(0.1, 0.6), randf_range(-0.8, 0.8))
			_mote_ouro(de, de + Vector3(randf_range(-0.3, 0.3), randf_range(1.6, 3.2), 0.2))
		if spr.animation == "furia" and spr.frame >= 4:
			anim.tremer(1.5 + 2.0 * carga, 1)
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# RUGIDO
	var boca: Vector3 = anim._ponto_quadro(spr, BOCA_FURIA_REI) + Vector3(0, 0, 0.35)
	var peito: Vector3 = anim._ponto_quadro(spr, PEITO_FURIA_REI) + Vector3(0, 0, 0.35)
	_quadro_impacto("tritao_rei", peito)   # ja congela sozinho
	_clarao(Color(1.0, 0.82, 0.35), 0.35, 0.3)
	_linhas_radiais(boca, Color(1.0, 0.95, 0.7, 0.9), Color(1.0, 0.7, 0.2, 0.8))
	_soco_zoom(0.9, 0.35)
	_tranco_camera(-1.0)
	anim.tremer(16, 60)
	_luz(peito, OURO_REI, 14.0, 10.0, 1.3)
	_faiscas(peito, OURO_REI, 50)
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	for i in 6:
		get_tree().create_timer(0.14 * i).timeout.connect(_anel_rugido.bind(boca, ps, i))
	for i in 3:
		get_tree().create_timer(0.1 + 0.22 * i).timeout.connect(_onda_chao_furia.bind(pe, i))
	# raios no corpo (quadros 11-15) e o ouro todo aceso
	var t2 := 0.0
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "furia" and spr.frame < 16:
		var dt := get_process_delta_time()
		t2 += dt
		_veias_seguir(veias, spr, 2.6 + 0.8 * sin(t2 * 30.0), t2 * 3.0)
		if spr.frame >= 11 and randf() < dt * 16.0:
			var c := peito + Vector3(randf_range(-1.3, 1.3), randf_range(-1.6, 1.2), 0.2)
			_faiscas(c, Color(1.0, 0.9, 0.5), 5)
			_luz(c, OURO_REI, 3.0, 2.5, 0.06)
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# quadros 16-17 (circulo amarelo da folha): clarao dourado por cima
	if spr.animation == "furia":
		_clarao(Color(1.0, 0.85, 0.45), 0.5, 0.3)
		_luz(peito, OURO_REI, 10.0, 9.0, 0.5)
		anim.tremer(8, 14)
	if cam:
		cam.create_tween().tween_property(cam, "fov", fov0, 0.6).set_trans(Tween.TRANS_SINE)
	_escurecer(false)
	_veias_apagar(veias, spr)
	_aura_furia_rei(spr)
	get_tree().create_timer(1.0).timeout.connect(_foco_miniboss.bind(false))

func _anel_rugido(c: Vector3, ps: float, i: int) -> void:
	var anel_tex := _textura_radial([[0.0, Color(1, 1, 1, 0)], [0.8, Color(1, 1, 1, 0)], [0.9, Color(1, 1, 1, 1)], [0.95, Color(1, 1, 1, 0.3)], [1.0, Color(1, 1, 1, 0)]])
	var a := MeshInstance3D.new()
	var qa := QuadMesh.new()
	qa.size = Vector2(1, 1) * 380 * ps
	qa.material = _mat_brilho(Color(2.2, 1.6, 0.5, 0.85) if i % 2 == 0 else Color(1.0, 1.7, 2.2, 0.55), anel_tex)
	(qa.material as StandardMaterial3D).no_depth_test = true
	(qa.material as StandardMaterial3D).render_priority = 21
	a.mesh = qa
	cena.add_child(a)
	a.global_position = c
	a.scale = Vector3.ONE * 0.05
	var tw := a.create_tween()
	tw.tween_property(a, "scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(qa.material, "albedo_color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(a.queue_free)

# onda de choque na agua do chao: anel deitado que corre para fora levantando respingos
func _onda_chao_furia(pe: Vector3, i: int) -> void:
	var anel_tex := _textura_radial([[0.0, Color(1, 1, 1, 0)], [0.7, Color(1, 1, 1, 0)], [0.86, Color(1, 1, 1, 0.9)], [0.94, Color(1, 1, 1, 0.3)], [1.0, Color(1, 1, 1, 0)]])
	var a := MeshInstance3D.new()
	var qa := QuadMesh.new()
	qa.size = Vector2(1, 1) * 18.0
	qa.material = _mat_brilho(Color(0.9, 1.5, 2.0, 0.8) if i != 1 else Color(2.0, 1.5, 0.5, 0.7), anel_tex)
	a.mesh = qa
	cena.add_child(a)
	a.global_position = pe + Vector3(0, 0.06, 0)
	a.rotation.x = -PI / 2
	a.scale = Vector3.ONE * 0.05
	var tw := a.create_tween()
	tw.tween_property(a, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(qa.material, "albedo_color:a", 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(a.queue_free)
	for k in 10:
		var ang := randf() * TAU
		var r := randf_range(2.0, 7.0)
		get_tree().create_timer(r / 9.0).timeout.connect(_respingo_agua.bind(pe + Vector3(cos(ang) * r, 0.1, sin(ang) * r * 0.5), 0.4, 0.4, 5, 3.0, 35.0))

# --- aura da furia: contorno dourado da silhueta (copia o quadro atual), brilho subindo como chama
const SH_AURA_FURIA := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform vec4 regiao = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 px = vec2(230.0, 212.0);   // tamanho do quadro em pixels
uniform float pad = 0.08;               // margem do quad em volta do quadro (fracao)
uniform float flip = 0.0;
uniform float forca = 1.0;
float a_em(vec2 f){
	if (f.x < 0.0 || f.y < 0.0 || f.x > 1.0 || f.y > 1.0) return 0.0;
	return texture(tex, regiao.xy + f * regiao.zw).a;
}
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	float tq = floor(TIME * 10.0) / 10.0;
	vec2 cel = floor(UV * px * (1.0 + 2.0 * pad));
	vec2 f = (cel + 0.5) / (px * (1.0 + 2.0 * pad)) * (1.0 + 2.0 * pad) - pad;
	if (flip > 0.5) f.x = 1.0 - f.x;
	float dentro = a_em(f);
	if (dentro > 0.5) discard;
	vec2 d = 1.0 / px;
	float g = 0.0;
	// contorno: vizinhos a 2-4 px; chama: amostra abaixo (o brilho sobe)
	for (int i = 0; i < 8; i++) {
		float ang = float(i) * 0.785398;
		vec2 dir = vec2(cos(ang), sin(ang));
		g = max(g, a_em(f + dir * d * 1.5) * 0.8);
		g = max(g, a_em(f + dir * d * 3.0) * 0.3);
	}
	// linguas de chama subindo (poucas, finas)
	float sobe = 3.0 + 7.0 * h(vec2(cel.x, floor(tq * 3.0)));
	g = max(g, a_em(f + vec2(0.0, d.y * sobe)) * 0.35 * step(0.7, h(vec2(cel.x * 0.5, floor(cel.y / 3.0) + tq * 7.0))));
	if (g < 0.05) discard;
	vec3 cor = mix(vec3(0.85, 0.45, 0.08), vec3(1.0, 0.8, 0.3), g);
	ALBEDO = cor * forca * g;
	ALPHA = 1.0;
}
"""
var sh_aura_furia: Shader
var _aura_rei := {}

func _aura_furia_rei(spr: AnimatedSprite3D) -> void:
	if not _aura_rei.is_empty() and is_instance_valid(_aura_rei.get("m")):
		return
	if sh_aura_furia == null:
		sh_aura_furia = Shader.new()
		sh_aura_furia.code = SH_AURA_FURIA
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	m.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = sh_aura_furia
	mt.render_priority = 2
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.get_parent().add_child(m)
	var luz := OmniLight3D.new()
	luz.light_color = OURO_REI
	luz.omni_range = 4.5
	spr.get_parent().add_child(luz)
	var motas := CPUParticles3D.new()
	motas.mesh = _quad_brilho(0.12)
	var mm := (motas.mesh as QuadMesh).material as StandardMaterial3D
	mm.vertex_color_use_as_albedo = false
	mm.albedo_color = Color(2.2, 1.6, 0.5, 0.9)
	motas.amount = 18
	motas.lifetime = 1.8
	motas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motas.emission_box_extents = Vector3(1.6, 1.8, 0.4)
	motas.direction = Vector3(0, 1, 0)
	motas.spread = 10.0
	motas.initial_velocity_min = 0.4
	motas.initial_velocity_max = 0.9
	motas.gravity = Vector3.ZERO
	motas.scale_amount_min = 0.5
	motas.scale_amount_max = 1.0
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0))
	gr.add_point(0.3, Color(1, 1, 1, 1))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0))
	motas.color_ramp = gr
	spr.get_parent().add_child(motas)
	motas.position = Vector3(0, 2.0, 0.3)
	motas.emitting = true
	_aura_rei = {"m": m, "q": q, "mt": mt, "luz": luz, "motas": motas, "spr": spr}
	var t := 0.0
	var forca := 0.0
	var pad := 0.08
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and is_instance_valid(m):
		var dt := get_process_delta_time()
		t += dt
		var ligado: bool = (spr.get_meta("furioso", false) or spr.animation == "furia") and not spr.get_meta("broken", false) and not spr.animation in ["break_inicio", "break", "purificacao", "transformacao", "confuso"]
		forca = move_toward(forca, 1.0 if ligado else 0.0, dt * (1.5 if ligado else 2.0))
		if forca <= 0.0 and not ligado:
			break
		var tx := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
		if tx:
			var at := tx as AtlasTexture
			var base: Texture2D = at.atlas if at else tx
			var reg := at.region if at else Rect2(Vector2.ZERO, tx.get_size())
			var tam := base.get_size()
			mt.set_shader_parameter("tex", base)
			mt.set_shader_parameter("regiao", Vector4(reg.position.x / tam.x, reg.position.y / tam.y, reg.size.x / tam.x, reg.size.y / tam.y))
			mt.set_shader_parameter("px", reg.size)
			mt.set_shader_parameter("pad", pad)
			mt.set_shader_parameter("flip", 1.0 if spr.flip_h else 0.0)
			var pulso := 0.45 + 0.15 * sin(t * 3.2) + 0.06 * sin(t * 11.0)
			mt.set_shader_parameter("forca", forca * pulso)
			var ps: float = spr.pixel_size
			q.size = reg.size * ps * (1.0 + 2.0 * pad)
			m.global_transform = spr.global_transform
			m.position += Vector3(spr.offset.x * ps * spr.scale.x, spr.offset.y * ps * spr.scale.y, -0.03)
		luz.position = spr.position + Vector3(0, 0, 0.6)
		luz.light_energy = 1.6 * forca * (0.8 + 0.2 * sin(t * 3.2))
		motas.emitting = forca > 0.3
		await get_tree().process_frame
	for n in [m, luz, motas]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_aura_rei = {}


# ================================================================ REI TRITAO: BREAK
# break_inicio 0-3: as veias de ouro sobrecarregam e falham (piscam, faiscas espirram do peito).
# Quadro 4 (cai de joelho, tridente cravado): quadro de impacto dourado, clarao, o poder do pergaminho se
# estilhaca em cacos de luz dourada, "BREAK!" e a moldura do painel pisca; a agua espirra no joelho e no pe
# do tridente, onda de choque no chao, tremor; as veias apagam. Ajoelhado (break): as veias falham de vez
# em quando, o ouro escorre do peito pingando ate o chao, o corpo goteja agua. A aura da furia some.
const PEITO_BREAK_REI := Vector2(138, 118)
const JOELHO_BREAK_REI := Vector2(100, 196)
const TRIDENTE_BREAK_REI := Vector2(182, 205)

func _break_rei(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	while is_inside_tree() and is_instance_valid(spr) and spr.animation != "break_inicio":
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	_foco_miniboss(true)
	var veias := _veias_rei(spr)
	var t := 0.0
	# sobrecarga e falha
	while is_inside_tree() and is_instance_valid(spr) and spr.animation == "break_inicio" and spr.frame < 4:
		var dt := get_process_delta_time()
		t += dt
		var pisca := 2.8 if randf() < 0.55 else 0.15
		_veias_seguir(veias, spr, pisca, t * 4.0)
		if randf() < dt * 14.0:
			var c: Vector3 = anim._ponto_quadro(spr, PEITO_REI) + Vector3(0, 0, 0.3)
			_faiscas(c, OURO_REI, 4)
			_luz(c, OURO_REI, 3.0, 2.5, 0.05)
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# JOELHO NO CHAO
	var peito: Vector3 = anim._ponto_quadro(spr, PEITO_BREAK_REI) + Vector3(0, 0, 0.35)
	var joelho: Vector3 = anim._ponto_quadro(spr, JOELHO_BREAK_REI)
	var ponta: Vector3 = anim._ponto_quadro(spr, TRIDENTE_BREAK_REI)
	var pe: Vector3 = (spr.get_parent() as Node3D).global_position
	_quadro_impacto("tritao_rei", peito)
	_tranco_camera(1.0)
	anim.tremer(14, 26)
	_clarao(Color(1.0, 0.92, 0.7), 0.4, 0.3)
	_linhas_radiais(peito, Color(1.0, 0.95, 0.75, 0.9), Color(1.0, 0.7, 0.2, 0.8))
	_vidro_3d(peito, 90, 9.0, Color(1.0, 0.85, 0.4, 0.85), Color(0.75, 0.45, 0.1))
	_vidro_3d(peito + Vector3(0, 0.2, 0.2), 40, 5.0, Color(1.0, 0.97, 0.8, 0.9), Color(1.0, 0.7, 0.2))
	_faiscas(peito, OURO_REI, 40)
	_luz(peito + Vector3(0, 0.3, 0.6), OURO_REI, 14.0, 9.0, 0.6)
	_respingo_agua(Vector3(joelho.x, pe.y + 0.2, joelho.z + 0.3), 1.2, 0.6, 36, 6.0, 55.0)
	_respingo_agua(Vector3(ponta.x, pe.y + 0.2, ponta.z + 0.3), 0.9, 0.55, 24, 7.0, 35.0)
	_esguicho_agua(Vector3(ponta.x, pe.y + 0.3, ponta.z + 0.4), 2.4, 0.55, 1.0)
	_esguicho_agua(Vector3(ponta.x, pe.y + 0.3, ponta.z + 0.4), 2.4, 0.55, -1.0)
	_onda_chao_furia(pe, 0)
	_texto_break(anim._ponto_quadro(spr, Vector2(125, 40)) + Vector3(0, 1.0, 0.5))
	var hud = anim.hud
	if "painel_chefe" in hud and hud.painel_chefe and is_instance_valid(hud.painel_chefe):
		var pc: Control = hud.painel_chefe
		var tw := pc.create_tween()
		for k in 3:
			tw.tween_property(pc, "modulate", Color(2.2, 1.9, 1.2), 0.06)
			tw.tween_property(pc, "modulate", Color.WHITE, 0.1)
	get_tree().create_timer(1.5).timeout.connect(_foco_miniboss.bind(false))
	# as veias apagam
	var t2 := 0.0
	while t2 < 0.7 and is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree():
		t2 += get_process_delta_time()
		_veias_seguir(veias, spr, lerpf(3.0, 0.0, t2 / 0.7), t2 * 2.0)
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		if is_instance_valid(veias.m):
			(veias.m as Node).queue_free()
		return
	# ajoelhado: falhas, ouro escorrendo, agua pingando
	var pinga := CPUParticles3D.new()
	var g := _gota_rei(0.1)
	pinga.mesh = g.mesh
	g.queue_free()
	pinga.amount = 16
	pinga.lifetime = 0.6
	pinga.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pinga.emission_box_extents = Vector3(1.3, 1.2, 0.2)
	pinga.direction = Vector3(0, -1, 0)
	pinga.spread = 5.0
	pinga.initial_velocity_min = 0.2
	pinga.initial_velocity_max = 0.5
	pinga.gravity = Vector3(0, -7.0, 0)
	cena.add_child(pinga)
	pinga.global_position = pe + Vector3(0, 1.8, 0.3)
	pinga.emitting = true
	var prox := 0.4
	var prox_ouro := 0.2
	var t3 := 0.0
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation in ["break_inicio", "break"]:
		var dt := get_process_delta_time()
		t3 += dt
		prox -= dt
		prox_ouro -= dt
		var c: Vector3 = anim._ponto_quadro(spr, PEITO_BREAK_REI) + Vector3(0, 0, 0.3)
		var falha := 0.0
		if prox <= 0.0:
			prox = randf_range(0.6, 1.4)
			_faiscas(c, OURO_REI, 3)
			_luz(c, OURO_REI, 1.5, 2.0, 0.08)
		if prox > 0.0 and prox < 0.12:
			falha = 1.1
		_veias_seguir(veias, spr, falha + 0.12 + 0.08 * sin(t3 * 2.0), t3)
		if prox_ouro <= 0.0:
			prox_ouro = randf_range(0.25, 0.5)
			_ouro_escorre(c + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.2), 0.05), pe.y)
		await get_tree().process_frame
	if is_instance_valid(pinga):
		if is_inside_tree():
			pinga.emitting = false
			get_tree().create_timer(0.8).timeout.connect(pinga.queue_free)
		else:
			pinga.queue_free()
	if is_instance_valid(veias.m):
		(veias.m as Node).queue_free()

# gota de ouro que escorre do peito e cai ate o chao, onde se apaga num brilho
func _ouro_escorre(de: Vector3, chao_y: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _quad_brilho(0.16 * anim.escala)
	var mt := (m.mesh as QuadMesh).material as StandardMaterial3D
	mt.vertex_color_use_as_albedo = false
	mt.albedo_color = Color(2.2, 1.6, 0.5, 0.95)
	cena.add_child(m)
	m.global_position = de
	var dur := randf_range(0.7, 1.1)
	var tw := m.create_tween()
	tw.tween_property(m, "global_position:y", de.y - 0.25, 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "global_position:y", chao_y + 0.05, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_luz.bind(Vector3(de.x, chao_y + 0.15, de.z + 0.2), OURO_REI, 1.2, 1.4, 0.12))
	tw.tween_property(mt, "albedo_color:a", 0.0, 0.2)
	tw.tween_callback(m.queue_free)


# ================================================================ REI TRITAO: LIBERTAR (cena final)
# 1) HUD some, faixas de cinema, camera fecha no Rei, cena escurece; raios roxos do Nihil estalam em volta
#    do pergaminho no peito (a corrupcao resistindo).
# 2) Purificacao 1-6 (a mao crava no peito e puxa): os raios ficam mais fortes e pulam do peito para os
#    bracos, fumaca roxa escapa, o ouro das veias briga com o roxo, o tremor cresce.
# 3) Quadro 7 (o pergaminho solta): quadro de impacto roxo, clarao branco, linhas radiais; o pergaminho voa
#    do peito e fica flutuando preso por raios roxos que se rompem, estala e se desfaz em po roxo; aneis
#    dourados e onda na agua do chao.
# 4) Purificacao 10-16 (sem as veias): a fumaca roxa que sobra sai do corpo e some.
# 5) Transformacao: no sol amarelo da folha (4-5) um clarao branco forte; um feixe de luz desce do alto
#    sobre ele, brilhos dourados sobem e a agua em volta fica dourada enquanto a cura desce pelo corpo.
# 6) Fim (Rei sao, confuso): a camera volta, as faixas saem e a HUD retorna.
const PEITO_LIBERTAR := Vector2(108, 70)
const NIHIL_ROXO := Color(0.6, 0.2, 1.0)

func _libertar_rei(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	_foco_miniboss(true)
	_faixas_cinema(true)
	_escurecer(true, spr.global_position + Vector3(0, 2.5, 0))
	var cam := get_viewport().get_camera_3d()
	if cam:
		var q0 := cam.quaternion
		var olhar := cam.global_transform.looking_at(spr.global_position + Vector3(0, 0.8, 0), Vector3.UP)
		_cam_chuva = {"fov": cam.fov, "q0": q0, "q1": q0.slerp(olhar.basis.get_rotation_quaternion(), 0.95)}
		var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "fov", cam.fov * 0.85, 1.4)
		tw.tween_method(_girar_cam_chuva, 0.0, 1.0, 1.4)
	var pe: Vector3 = (spr.get_parent() as Node3D).global_position
	var veias := _veias_rei(spr)
	var fumaca := _fumaca_nihil(spr)
	var t := 0.0
	var prox_raio := 0.0
	# --- 1-2: puxando o pergaminho
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and not (spr.animation == "purificacao" and spr.frame >= 7):
		var dt := get_process_delta_time()
		t += dt
		var f := spr.frame if spr.animation == "purificacao" else 0
		var forca := clampf(float(f) / 6.0, 0.15, 1.0)
		var peito: Vector3 = anim._ponto_quadro(spr, PEITO_LIBERTAR) + Vector3(0, 0, 0.3)
		# ouro x roxo: as veias pulsam forte e falham quando o roxo estala
		prox_raio -= dt
		var roxo := prox_raio > lerpf(0.12, 0.05, forca)
		_veias_seguir(veias, spr, (0.6 if roxo else 2.2) + 0.6 * sin(t * 18.0) * forca, t * 3.0)
		if prox_raio <= 0.0:
			prox_raio = lerpf(0.3, 0.09, forca) * randf_range(0.7, 1.3)
			_raio_nihil(peito, lerpf(1.2, 2.6, forca), 0.7 + 0.6 * forca)
			_luz(peito, NIHIL_ROXO, 3.0 + 5.0 * forca, 4.0, 0.08)
			_faiscas(peito, Color(0.85, 0.6, 1.0), int(3 + 6 * forca))
		anim.tremer(1.0 + 5.0 * forca * forca, 1)
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# --- 3: o pergaminho solta
	var peito: Vector3 = anim._ponto_quadro(spr, PEITO_LIBERTAR) + Vector3(0, 0, 0.35)
	_quadro_impacto("matriarca_cristalina", peito)   # quadro de impacto roxo (Nihil)
	_clarao(Color(1, 1, 1), 0.6, 0.35)
	_linhas_radiais(peito, Color(1.0, 0.95, 1.0, 0.9), Color(0.6, 0.2, 1.0, 0.8))
	_soco_zoom(0.9, 0.35)
	_tranco_camera(-1.0)
	anim.tremer(16, 40)
	_luz(peito, Color(1, 0.95, 1), 14.0, 10.0, 0.6)
	_faiscas(peito, Color(0.85, 0.6, 1.0), 50)
	for i in 4:
		get_tree().create_timer(0.12 * i).timeout.connect(_anel_rugido.bind(peito, spr.pixel_size * 0.45, i))
	_onda_chao_furia(pe, 1)
	_pergaminho_solta(peito, spr)
	# --- 4: sem as veias, a fumaca roxa que sobra sai do corpo
	_veias_apagar(veias, spr)
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "purificacao":
		await get_tree().process_frame
	if is_instance_valid(fumaca):
		(fumaca as CPUParticles3D).emitting = false
		get_tree().create_timer(2.0).timeout.connect(fumaca.queue_free)
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# --- 5: transformacao
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "transformacao" and spr.frame < 3:
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr) or spr.animation != "transformacao":
		_libertar_fim(spr)
		return
	var c: Vector3 = anim._ponto_quadro(spr, PEITO_LIBERTAR) + Vector3(0, 0, 0.35)
	_luz(c, Color(1, 1, 0.9), 6.0, 4.0, 0.3)
	_faiscas(c, Color(1, 1, 0.9), 12)
	while is_inside_tree() and is_instance_valid(spr) and spr.animation == "transformacao" and spr.frame < 4:
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	# o sol amarelo da folha: clarao branco forte por cima
	_clarao(Color(1, 1, 1), 0.95, 0.5)
	anim.tremer(10, 16)
	_luz(c, Color(1, 1, 0.95), 16.0, 12.0, 0.8)
	var feixe := _feixe_ceu(pe)
	var chao := _chao_dourado(pe)
	# brilhos dourados subindo enquanto a cura desce pelo corpo
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "transformacao":
		var dt := get_process_delta_time()
		if randf() < dt * 22.0:
			var de: Vector3 = pe + Vector3(randf_range(-1.8, 1.8), randf_range(0.0, 3.5), 0.3)
			_mote_ouro(de, de + Vector3(randf_range(-0.2, 0.2), randf_range(1.5, 3.0), 0.0))
		await get_tree().process_frame
	if not is_inside_tree():
		return
	for n in [feixe, chao]:
		if is_instance_valid(n):
			var tw2 := (n as Node3D).create_tween()
			tw2.tween_property(n, "scale:x", 0.01 if n == feixe else 1.3, 1.2).set_trans(Tween.TRANS_SINE)
			tw2.parallel().tween_property((n as MeshInstance3D).mesh.material, "albedo_color:a", 0.0, 1.2)
			tw2.tween_callback(n.queue_free)
	if is_instance_valid(spr):
		_anel_rugido(anim._ponto_quadro(spr, PEITO_LIBERTAR) + Vector3(0, 0, 0.35), spr.pixel_size * 0.45, 0)
	_libertar_fim(spr)

func _libertar_fim(spr: AnimatedSprite3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _cam_chuva.has("q0"):
		var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "fov", _cam_chuva.fov, 1.2)
		tw.tween_method(_girar_cam_chuva, 1.0, 0.0, 1.2)
	_escurecer(false)
	get_tree().create_timer(1.0).timeout.connect(_faixas_cinema.bind(false))
	get_tree().create_timer(1.6).timeout.connect(_foco_miniboss.bind(false))

# raio roxo do Nihil saindo do peito para um ponto em volta do corpo (galhos tortos)
func _raio_nihil(de: Vector3, alcance: float, largura: float) -> void:
	var ang := randf() * TAU
	var fim := de + Vector3(cos(ang) * alcance, sin(ang) * alcance * 0.8, 0.05)
	var pts: Array = [de]
	var n := 5
	for i in range(1, n):
		var k := float(i) / float(n)
		pts.append(de.lerp(fim, k) + Vector3(randf_range(-0.25, 0.25), randf_range(-0.25, 0.25), 0) * alcance * 0.4)
	pts.append(fim)
	_desenhar_raio(pts, 0.22, largura, true, true)

# fumaca roxa escapando do corpo (preso ao Rei, sobe e some)
func _fumaca_nihil(spr: AnimatedSprite3D) -> Node3D:
	var pt := CPUParticles3D.new()
	var tex := _textura_radial([[0.0, Color(1, 1, 1, 0.8)], [0.5, Color(1, 1, 1, 0.35)], [1.0, Color(1, 1, 1, 0)]])
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = tex
	q.material = mt
	pt.mesh = q
	pt.amount = 26
	pt.lifetime = 1.6
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(1.0, 1.4, 0.3)
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 20.0
	pt.initial_velocity_min = 0.4
	pt.initial_velocity_max = 1.0
	pt.gravity = Vector3(0, 0.6, 0)
	pt.scale_amount_min = 0.6
	pt.scale_amount_max = 1.6
	var gr := Gradient.new()
	gr.set_color(0, Color(0.6, 0.25, 0.95, 0.0))
	gr.add_point(0.25, Color(0.7, 0.3, 1.0, 0.45))
	gr.set_color(gr.get_point_count() - 1, Color(0.35, 0.1, 0.6, 0.0))
	pt.color_ramp = gr
	spr.get_parent().add_child(pt)
	pt.position = Vector3(0, 2.4, 0.4)
	pt.emitting = true
	return pt

# o pergaminho arrancado: voa do peito, fica flutuando preso por raios roxos que se rompem, estala e
# se desfaz em po roxo
func _pergaminho_solta(peito: Vector3, spr: AnimatedSprite3D) -> void:
	var tex: Texture2D = load("res://assets/floresta/cards/pergaminho_rolo.png")   # o mesmo do cristal da camara da Matriarca
	var p := Sprite3D.new()
	p.texture = tex
	p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	p.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	p.no_depth_test = true
	p.render_priority = 22
	p.pixel_size = 1.6 / float(tex.get_height()) if tex else 0.01   # ~1,1 m de altura (rolo em pe)
	p.shaded = false
	cena.add_child(p)
	p.global_position = peito
	p.scale = Vector3.ONE * 0.2
	var alto := peito + Vector3(0.6, 1.0, 1.0)
	var tw := p.create_tween()
	tw.tween_property(p, "global_position", alto, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(p, "scale", Vector3.ONE * 1.4, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(p, "rotation:z", TAU * 1.5, 0.45)
	var halo := MeshInstance3D.new()
	var qh := QuadMesh.new()
	qh.size = Vector2(2.6, 2.6)
	qh.material = _mat_brilho(Color(0.9, 0.4, 1.6, 0.7), _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.4, Color(1, 1, 1, 0.35)], [1.0, Color(1, 1, 1, 0)]]))
	(qh.material as StandardMaterial3D).no_depth_test = true
	(qh.material as StandardMaterial3D).render_priority = 21
	halo.mesh = qh
	p.add_child(halo)
	# flutua estalando: raios ate o peito (que se rompem) e em volta dele
	var t := 0.0
	while t < 1.6 and is_inside_tree() and is_instance_valid(p):
		var dt := get_process_delta_time()
		t += dt
		if t > 0.45:
			p.global_position = alto + Vector3(0, sin(t * 4.0) * 0.08, 0)
			p.rotation.z = sin(t * 9.0) * 0.15
		halo.scale = Vector3.ONE * (0.9 + 0.2 * sin(t * 20.0))
		if randf() < dt * 10.0:
			if t < 0.9 and is_instance_valid(spr):
				var c: Vector3 = anim._ponto_quadro(spr, PEITO_LIBERTAR) + Vector3(0, 0, 0.3)
				var pts: Array = [p.global_position]
				for i in range(1, 4):
					pts.append(p.global_position.lerp(c, float(i) / 4.0) + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), 0))
				pts.append(c)
				_desenhar_raio(pts, 0.18, 0.9, false, true)
			else:
				_raio_nihil(p.global_position, 1.0, 0.6)
			_luz(p.global_position, NIHIL_ROXO, 4.0, 3.5, 0.06)
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(p):
		return
	# se desfaz em po roxo
	var c2 := p.global_position
	_clarao(Color(0.75, 0.4, 1.0), 0.3, 0.3)
	_luz(c2, NIHIL_ROXO, 10.0, 8.0, 0.5)
	_faiscas(c2, Color(0.85, 0.6, 1.0), 40)
	_vidro_3d(c2, 50, 5.0, Color(0.55, 0.2, 0.9, 0.85), Color(0.35, 0.05, 0.6))
	_anel_grito(c2, 0.02, 0)
	anim.tremer(6, 12)
	var po := CPUParticles3D.new()
	po.mesh = _quad_brilho(0.1)
	var mp := (po.mesh as QuadMesh).material as StandardMaterial3D
	mp.vertex_color_use_as_albedo = false
	mp.albedo_color = Color(0.8, 0.45, 1.4, 0.9)
	po.amount = 60
	po.lifetime = 1.4
	po.one_shot = true
	po.explosiveness = 0.9
	po.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	po.emission_sphere_radius = 0.4
	po.direction = Vector3(0, 1, 0)
	po.spread = 180.0
	po.initial_velocity_min = 0.5
	po.initial_velocity_max = 2.2
	po.gravity = Vector3(0, -0.8, 0)
	po.damping_min = 1.0
	po.damping_max = 2.0
	cena.add_child(po)
	po.global_position = c2
	po.emitting = true
	get_tree().create_timer(2.0).timeout.connect(po.queue_free)
	p.queue_free()

# feixe de luz que desce do alto sobre ele (transformacao)
func _feixe_ceu(pe: Vector3) -> MeshInstance3D:
	var lin := GradientTexture2D.new()
	lin.width = 64
	lin.height = 4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	lin.gradient = g
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.0, 16.0)
	q.material = _mat_brilho(Color(1.6, 1.4, 0.9, 0.0), lin)
	m.mesh = q
	cena.add_child(m)
	m.global_position = pe + Vector3(0, 8.0, -0.6)   # atras dele: ele aparece dentro da luz
	m.scale = Vector3(0.1, 1, 1)
	var tw := m.create_tween()
	tw.tween_property(m, "scale:x", 1.0, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(q.material, "albedo_color:a", 0.4, 0.25)
	return m

# a agua em volta fica dourada (disco de luz deitado no chao)
func _chao_dourado(pe: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(9.0, 9.0)
	q.material = _mat_brilho(Color(1.6, 1.2, 0.4, 0.0), _textura_radial([[0.0, Color(1, 1, 1, 0.9)], [0.45, Color(1, 1, 1, 0.45)], [0.8, Color(1, 1, 1, 0.12)], [1.0, Color(1, 1, 1, 0)]]))
	m.mesh = q
	cena.add_child(m)
	m.global_position = pe + Vector3(0, 0.05, 0)
	m.rotation.x = -PI / 2
	m.scale = Vector3.ONE * 0.2
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(q.material, "albedo_color:a", 0.7, 0.6)
	return m


# ================================================================ REI TRITAO: ENTRADA
# A arena escurece (HUD some, faixas de cinema); a agua do chao treme em respingos e o ouro corre pelo chao
# ate o lugar dele; ali sobe uma coluna de agua gigante (a mesma da invocacao) com a silhueta dele dentro e,
# quando ela desaba, o Rei aparece molhado. Entao a animacao de entrada: ergue o tridente, gira e crava no
# chao (quadro 4: respingos, onda de choque na agua, tremor), o peito acende (8 e 12: estrela de ouro,
# anel, luz) e ele ruge (14: linhas radiais, aneis de som, ondas na agua, tremor forte) e o cartao
# "REI TRITAO - Senhor das Mares" entra com o busto pintado dele.
const TRIDENTE_ENTRADA_REI := Vector2(280, 232)
const PEITO_ENTRADA_REI := Vector2(172, 100)
const BOCA_ENTRADA_REI := Vector2(150, 48)

func _entrada_rei(d: Dictionary) -> void:
	var spr: AnimatedSprite3D = d.spr
	var slot := spr.get_parent() as Node3D
	var pe := slot.global_position
	_foco_miniboss(true)
	_faixas_cinema(true)
	_escurecer(true, pe + Vector3(0, 2.5, 0))
	# segura o Rei escondido no quadro 0 enquanto a coluna sobe
	for _i in 30:
		if spr.animation == "entrada":
			break
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	spr.pause()
	spr.frame = 0
	# ele surge da escuridao (sem coluna): comeca quase preto e clareia enquanto a agua treme
	var cor0 := spr.modulate
	spr.modulate = Color(0.02, 0.03, 0.06)
	spr.create_tween().tween_property(spr, "modulate", cor0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# a agua treme e o ouro corre pelo chao ate ele
	for i in 7:
		get_tree().create_timer(0.16 * i).timeout.connect(anim.tremer.bind(2 + i, 4))
	for i in 18:
		var de := pe + Vector3(randf_range(-7.0, 7.0), 0.1, randf_range(-3.5, 3.5))
		get_tree().create_timer(randf_range(0.0, 1.0)).timeout.connect(_respingo_agua.bind(de, 0.35, 0.35, 5, 2.5, 30.0))
	for i in 10:
		var de2 := pe + Vector3(randf_range(-6.0, 6.0), 0.15, randf_range(-3.0, 3.0))
		get_tree().create_timer(0.08 * i).timeout.connect(_mote_ouro.bind(de2, pe + Vector3(randf_range(-0.4, 0.4), 0.3, 0.3)))
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	_luz(pe + Vector3(0, 2.0, 0.6), OURO_REI, 4.0, 5.0, 0.6)
	spr.play("entrada")
	var feito := {}
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	while is_inside_tree() and is_instance_valid(spr) and spr.is_inside_tree() and spr.animation == "entrada":
		var f := spr.frame
		if f >= 4 and not feito.has(4):
			feito[4] = true
			var ponta: Vector3 = anim._ponto_quadro(spr, TRIDENTE_ENTRADA_REI)
			var chao := Vector3(ponta.x, pe.y + 0.15, ponta.z + 0.3)
			_respingo_agua(chao, 1.1, 0.6, 32, 7.0, 45.0)
			_esguicho_agua(chao + Vector3(0, 0.2, 0.1), 2.6, 0.6, 1.0)
			_esguicho_agua(chao + Vector3(0, 0.2, 0.1), 2.6, 0.6, -1.0)
			_faiscas(chao + Vector3(0, 0.3, 0), OURO_REI, 24)
			_luz(chao + Vector3(0, 0.5, 0.4), OURO_REI, 8.0, 6.0, 0.4)
			_onda_chao_furia(chao, 1)
			_tranco_camera(1.0)
			anim.tremer(10, 18)
		for fp in [8, 12]:
			if f >= fp and not feito.has(fp):
				feito[fp] = true
				var c: Vector3 = anim._ponto_quadro(spr, PEITO_ENTRADA_REI) + Vector3(0, 0, 0.35)
				_luz(c, OURO_REI, 10.0 if fp == 8 else 6.0, 7.0, 0.5)
				_faiscas(c, OURO_REI, 30 if fp == 8 else 14)
				_anel_rugido(c, ps * 0.4, 0)
				if fp == 8:
					_clarao(Color(1.0, 0.85, 0.45), 0.15, 0.25)
		if f >= 14 and not feito.has(14):
			feito[14] = true
			var boca: Vector3 = anim._ponto_quadro(spr, BOCA_ENTRADA_REI) + Vector3(0, 0, 0.35)
			_hit_stop(0.08)
			_linhas_radiais(boca, Color(1.0, 0.95, 0.75, 0.9), Color(1.0, 0.7, 0.2, 0.8))
			anim.tremer(16, 60)
			_tranco_camera(-1.0)
			_soco_zoom(0.9, 0.5)
			_luz(boca, OURO_REI, 12.0, 9.0, 1.0)
			for i in 5:
				get_tree().create_timer(0.14 * i).timeout.connect(_anel_rugido.bind(boca, ps * 0.45, i))
			for i in 2:
				get_tree().create_timer(0.1 + 0.25 * i).timeout.connect(_onda_chao_furia.bind(pe, i))
		if f >= 16 and not feito.has(16):
			feito[16] = true
			_titulo_chefe("REI TRITÃO", "Senhor das Marés", "res://assets/inimigos/tritao_rei/rei_busto.png",
				{"borda": Color(0.95, 0.72, 0.25), "texto": Color(1.0, 0.95, 0.8), "contorno": Color(0.03, 0.08, 0.2), "sub": Color(0.6, 0.85, 1.0)})
		await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	_escurecer(false)
	_faixas_cinema(false)
	_foco_miniboss(false)


# ================================================================ CASULO DE GELO (nivel do video de referencia)
const SH_CRISTAL_GELO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec3 cor_fundo = vec3(0.30, 0.62, 0.92);
uniform vec3 cor_borda = vec3(0.82, 0.96, 1.0);
uniform float opac = 0.16;
uniform float brilho = 1.0;
uniform float semente = 0.0;
varying vec3 pos_obj;
void vertex(){ pos_obj = VERTEX; }
void fragment(){
	vec3 n = NORMAL;
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.0);
	// cada faceta pega luz diferente (luz fixa de cima/esquerda): da o recorte do cristal
	float faceta = clamp(dot(n, normalize(vec3(-0.45, 0.75, 0.5))), 0.0, 1.0);
	// rachaduras internas finas
	float r1 = abs(sin(dot(pos_obj, vec3(8.0, 3.0, 6.0)) + semente + sin(pos_obj.y * 11.0) * 0.9));
	float r2 = abs(sin(dot(pos_obj, vec3(-5.0, 7.0, 4.0)) + semente * 1.7));
	float linhas = smoothstep(0.985, 1.0, r1) + smoothstep(0.99, 1.0, r2) * 0.7;
	// arestas das facetas (baricentrica da malha): linha fina e clara, como gelo lapidado
	float e = COLOR.a > 0.5 ? min(min(COLOR.r, COLOR.g), COLOR.b) : min(COLOR.r, COLOR.b);
	float aresta = 1.0 - smoothstep(0.0, 0.03, e);
	float aresta_mole = 1.0 - smoothstep(0.0, 0.12, e);
	// gelo transparente: so um veu azul por faceta; o brilho fica nas arestas, no angulo e no reflexo
	float reflexo = pow(faceta, 12.0);
	float faixa = smoothstep(0.55, 0.6, fract(pos_obj.y * 0.9 + pos_obj.x * 0.6 + semente)) * smoothstep(0.75, 0.7, fract(pos_obj.y * 0.9 + pos_obj.x * 0.6 + semente));
	vec3 c = cor_fundo * (0.6 + 0.6 * faceta);
	c += cor_borda * (fr * 0.8 + reflexo * 0.9 + linhas * 0.5 + aresta * 1.2 + aresta_mole * 0.25 + faixa * 0.25 * faceta);
	ALBEDO = min(c * brilho, vec3(1.0));
	ALPHA = clamp((opac + faceta * 0.08 + fr * 0.4 + reflexo * 0.3 + aresta * 0.75 + aresta_mole * 0.15 + linhas * 0.3 + faixa * 0.12) * brilho, 0.0, 0.95);
}
"""
const SH_GELO_CHAO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float raio = 0.0;
uniform float forca = 1.0;
uniform float semente = 0.0;
uniform float celulas = 7.0;
vec2 h2(vec2 p){ p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p + semente) * 43758.5453); }
void fragment(){
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	vec2 p = UV * celulas;
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 rr = g + h2(ip + g) - fp;
			float d = dot(rr, rr);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	float borda = sqrt(d2) - sqrt(d1);
	float linha = 1.0 - smoothstep(0.0, 0.07, borda);
	float dentro = 1.0 - smoothstep(raio - 0.12, raio, r);
	float aro = exp(-pow((r - raio) / 0.06, 2.0)) * step(r, raio + 0.1);
	float queda = 1.0 - smoothstep(0.55, 1.0, r);
	float miolo = 1.0 - smoothstep(0.0, 0.6, r);
	vec3 c = vec3(0.35, 0.78, 1.0) * linha * (1.1 + miolo * 1.2) + vec3(0.12, 0.32, 0.6) * (0.25 + miolo * 0.6);
	c += vec3(0.85, 0.97, 1.0) * aro * (0.4 + linha * 1.6);
	ALBEDO = c * (dentro + aro * 0.6) * queda * forca;
}
"""
const SH_ANEL_GIRA := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float forca = 1.0;
uniform float vel = 1.0;
uniform float raio = 0.86;
uniform float gros = 0.035;
void fragment(){
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x) / 6.2831853 + 0.5;
	float arco = step(0.32, fract(ang * 3.0 + TIME * vel));
	float fino = exp(-pow((r - raio) / gros, 2.0));
	float brilho = exp(-pow((r - raio) / (gros * 4.0), 2.0)) * 0.35;
	float cauda = fract(ang * 3.0 + TIME * vel);
	float borda_quad = 1.0 - smoothstep(0.93, 1.0, r);
	ALBEDO = vec3(0.55, 0.9, 1.0) * (fino * 1.8 + brilho) * arco * (0.4 + 0.6 * cauda) * forca * borda_quad;
}
"""
var sh_cristal_gelo: Shader
var sh_gelo_chao: Shader
var sh_anel_gira: Shader

func _sh(qual: String) -> Shader:
	match qual:
		"cristal":
			if sh_cristal_gelo == null:
				sh_cristal_gelo = Shader.new()
				sh_cristal_gelo.code = SH_CRISTAL_GELO
			return sh_cristal_gelo
		"chao":
			if sh_gelo_chao == null:
				sh_gelo_chao = Shader.new()
				sh_gelo_chao.code = SH_GELO_CHAO
			return sh_gelo_chao
		_:
			if sh_anel_gira == null:
				sh_anel_gira = Shader.new()
				sh_anel_gira.code = SH_ANEL_GIRA
			return sh_anel_gira

# prisma de gelo facetado com ponta (faces planas: cada faceta pega uma luz)
func _malha_casulo(alt: float, r: float, lados := 6, ponta := 0.32, afina := 0.86) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hc := alt * (1.0 - ponta)
	var b: Array = []
	var t: Array = []
	var giro := randf() * TAU
	for i in lados:
		var a := giro + TAU * float(i) / float(lados) + randf_range(-0.2, 0.2)
		var rr := r * randf_range(0.8, 1.15)
		b.append(Vector3(cos(a) * rr, -0.05, sin(a) * rr))
		t.append(Vector3(cos(a) * rr * afina, hc * randf_range(0.88, 1.06), sin(a) * rr * afina))
	var topo := Vector3(randf_range(-0.12, 0.12) * r, alt, randf_range(-0.12, 0.12) * r)
	if ponta < 0.12:
		# bloco cortado: o topo e uma tampa quase plana e inclinada (como o bloco do video)
		topo = Vector3(randf_range(-0.08, 0.08) * r, hc * 1.04, randf_range(-0.08, 0.08) * r)
	# cor por vertice = coordenada baricentrica: o shader desenha as arestas finas. Nos lados (dois
	# triangulos) a diagonal fica sempre oposta ao canal verde e e ignorada (alfa 0); na ponta (alfa 1)
	# as tres arestas contam.
	var R := Color(1, 0, 0, 0)
	var G := Color(0, 1, 0, 0)
	var B := Color(0, 0, 1, 0)
	for i in lados:
		var j := (i + 1) % lados
		var vs: Array = [b[i], t[i], t[j], b[i], t[j], b[j], t[i], topo, t[j]]
		var cs: Array = [R, G, B, R, B, G, Color(1, 0, 0, 1), Color(0, 1, 0, 1), Color(0, 0, 1, 1)]
		for k in 9:
			st.set_color(cs[k])
			st.add_vertex(vs[k])
	st.generate_normals()
	return st.commit()

func _mat_casulo() -> ShaderMaterial:
	var mt := ShaderMaterial.new()
	mt.shader = _sh("cristal")
	mt.set_shader_parameter("semente", randf() * 20.0)
	mt.render_priority = 3
	return mt

func _casulo_gelo(p: Vector3) -> Node3D:
	var esc: float = anim.escala
	var grupo := Node3D.new()
	cena.add_child(grupo)
	grupo.global_position = p
	var cristais: Array = []
	# 1) o chao congela: celulas brilhando que se espalham a partir do pe
	var chao := MeshInstance3D.new()
	var qc := QuadMesh.new()
	qc.size = Vector2(4.6, 4.6) * esc
	var mc := ShaderMaterial.new()
	mc.shader = _sh("chao")
	mc.set_shader_parameter("semente", randf() * 50.0)
	mc.set_shader_parameter("raio", 0.0)
	mc.render_priority = 1
	qc.material = mc
	chao.mesh = qc
	chao.rotation.x = -PI / 2
	chao.position = Vector3(0, 0.04, 0.2)
	grupo.add_child(chao)
	var twc := chao.create_tween()
	twc.tween_method(func(v): mc.set_shader_parameter("raio", v), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	# 2) o inimigo congela por dentro (azul e parado) e o bloco cresce do chao em volta dele
	var k_ini := _inimigo_em(p)
	var spr: AnimatedSprite3D = anim._spr_inimigo(k_ini) if k_ini >= 0 else null
	var alt_corpo := 2.4 * esc
	if spr and spr.sprite_frames:
		var tx = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
		if tx:
			alt_corpo = tx.get_height() * spr.pixel_size * spr.scale.y
	if spr:
		grupo.set_meta("spr", spr)
		grupo.set_meta("spr_vel", spr.speed_scale)
		var tws := spr.create_tween()
		tws.tween_interval(0.12)
		tws.tween_property(spr, "modulate", Color(0.62, 0.86, 1.25), 0.25)
		tws.tween_callback(func(): spr.speed_scale = 0.0)
	# os cristais: o bloco grande que prende o inimigo e pontas pequenas na base, inclinadas para fora
	var n := 12
	for j in n:
		var central := j == 0
		var ang := TAU * float(j) / float(n - 1) + randf_range(-0.25, 0.25)
		var dist := 0.0 if central else randf_range(0.75, 1.05) * esc
		var alt := (alt_corpo * 1.18 if central else randf_range(0.6, 1.4) * esc)
		var cr := MeshInstance3D.new()
		cr.mesh = _malha_casulo(alt, (1.15 if central else randf_range(0.2, 0.34)) * esc, 5 if central else randi_range(4, 5), 0.06 if central else 0.4, 0.55 if central else 0.86)
		cr.material_override = _mat_casulo()
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grupo.add_child(cr)
		cr.position = Vector3(cos(ang) * dist, 0, sin(ang) * dist * 0.6 + (0.15 if central else 0.35))
		var incl := 0.0 if central else randf_range(0.45, 0.9)
		cr.rotation = Vector3(sin(ang) * incl, randf() * TAU, -cos(ang) * incl)
		cr.scale = Vector3(0.6, 0.01, 0.6)
		var tw := cr.create_tween()
		tw.tween_interval(0.05 + (0.0 if central else randf_range(0.05, 0.22)))
		tw.tween_property(cr, "scale", Vector3.ONE, 0.32 if central else 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		cristais.append(cr)
		if not central:
			get_tree().create_timer(0.1).timeout.connect(_lascas_gelo.bind(p + Vector3(cos(ang) * dist, 0.2, 0.5), 3, 3.0, 50.0))
	grupo.set_meta("cristais", cristais)
	grupo.set_meta("chao", chao)
	# 3) aneis de gelo girando (no chao e na altura do corpo)
	var aneis: Array = []
	for k in 2:
		var an := MeshInstance3D.new()
		var qa := QuadMesh.new()
		qa.size = Vector2(3.4, 3.4) * esc * (1.0 if k == 0 else 0.75)
		var ma := ShaderMaterial.new()
		ma.shader = _sh("anel")
		ma.set_shader_parameter("vel", 0.6 if k == 0 else -0.9)
		ma.set_shader_parameter("forca", 0.0)
		ma.render_priority = 4
		qa.material = ma
		an.mesh = qa
		an.rotation.x = -PI / 2 + (0.0 if k == 0 else 0.12)
		an.position = Vector3(0, 0.12 if k == 0 else 1.1 * esc, 0.3)
		grupo.add_child(an)
		an.scale = Vector3.ONE * 0.4
		var twa := an.create_tween()
		twa.tween_interval(0.1 + 0.08 * k)
		twa.tween_property(an, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		twa.parallel().tween_method(func(v): ma.set_shader_parameter("forca", v), 0.0, 1.0, 0.2)
		aneis.append(an)
	grupo.set_meta("aneis", aneis)
	# 4) faiscas de gelo saindo em leque (alongadas na direcao do voo)
	var fa := _faiscas_gelo_leque(esc)
	grupo.add_child(fa)
	fa.position = Vector3(0, 0.9 * esc, 0.35)
	fa.emitting = true
	# 5) domo de luz pulsando e o feixe de cima
	var domo := MeshInstance3D.new()
	var qd := QuadMesh.new()
	qd.size = Vector2(3.6, 3.6) * esc
	qd.material = _mat_brilho(Color(0.55, 0.85, 1.4, 0.0), _textura_radial([[0.0, Color(1, 1, 1, 0.85)], [0.55, Color(1, 1, 1, 0.45)], [0.8, Color(1, 1, 1, 0.12)], [1.0, Color(1, 1, 1, 0)]]))
	domo.mesh = qd
	grupo.add_child(domo)
	domo.position = Vector3(0, 1.2 * esc, -0.6)
	var twd := domo.create_tween()
	twd.tween_property(qd.material, "albedo_color:a", 0.22, 0.15)
	twd.tween_property(qd.material, "albedo_color:a", 0.04, 0.5)
	twd.tween_property(qd.material, "albedo_color:a", 0.08, 0.4)
	twd.tween_property(qd.material, "albedo_color:a", 0.04, 0.4)
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.55, 0.85, 1.0)
	luz.light_energy = 1.6
	luz.omni_range = 4.0 * esc
	grupo.add_child(luz)
	luz.position = Vector3(0, 1.0 * esc, 0.8)
	grupo.set_meta("brilhos", [domo, luz])
	_lascas_gelo(p + Vector3(0, 0.4, 0.5), 10, 4.5, 70.0)
	_po_gelo(p + Vector3(0, 1.0 * esc, 0.3), 20)
	return grupo

func _faiscas_gelo_leque(esc: float) -> CPUParticles3D:
	var pt := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.32) * esc
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.vertex_color_use_as_albedo = true
	mt.albedo_color = Color(0.75, 0.95, 1.4)
	q.material = mt
	pt.mesh = q
	pt.amount = 40
	pt.lifetime = 0.7
	pt.explosiveness = 0.55
	pt.particle_flag_align_y = true
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pt.emission_sphere_radius = 0.4 * esc
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 75.0
	pt.initial_velocity_min = 3.0 * esc
	pt.initial_velocity_max = 6.5 * esc
	pt.gravity = Vector3(0, -5.0, 0)
	pt.damping_min = 1.0
	pt.damping_max = 3.0
	pt.scale_amount_min = 0.6
	pt.scale_amount_max = 1.3
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(gr.get_point_count() - 1, Color(0.5, 0.85, 1.0, 0))
	pt.color_ramp = gr
	return pt

func _feixe_gelo(esc: float) -> MeshInstance3D:
	var lin := GradientTexture2D.new()
	lin.width = 64
	lin.height = 4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 1), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	lin.gradient = g
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.8, 9.0) * esc
	q.material = _mat_brilho(Color(0.6, 0.85, 1.3, 0.0), lin)
	m.mesh = q
	var tw := m.create_tween()
	tw.tween_property(q.material, "albedo_color:a", 0.12, 0.3)
	return m

# caco de gelo: poliedro irregular (octaedro deformado), todas as arestas desenhadas
func _malha_caco(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ach := Vector3(randf_range(0.7, 1.4), randf_range(0.5, 1.2), randf_range(0.35, 0.8))
	var v: Array = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	for i in v.size():
		v[i] = (v[i] + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))) * ach * r
	var faces := [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [4, 3, 0], [1, 3, 4], [5, 3, 1], [0, 3, 5]]
	var cs := [Color(1, 0, 0, 1), Color(0, 1, 0, 1), Color(0, 0, 1, 1)]
	for f in faces:
		for k in 3:
			st.set_color(cs[k])
			st.add_vertex(v[f[k]])
	st.generate_normals()
	return st.commit()

func _caco_voa(caco: Node3D, chao_y: float, vel: Vector3, giro: Vector3, fica: float) -> void:
	# balistica simples com um quique; depois fica no chao e afunda/derrete
	var g: float = -16.0 * anim.escala
	var t := 0.0
	var quicou := false
	while is_instance_valid(caco) and caco.is_inside_tree():
		var dt := get_process_delta_time()
		t += dt
		vel.y += g * dt
		caco.global_position += vel * dt
		caco.rotation += giro * dt
		if caco.global_position.y <= chao_y and vel.y < 0.0:
			caco.global_position.y = chao_y
			if quicou:
				break
			quicou = true
			vel = Vector3(vel.x * 0.35, -vel.y * 0.28, vel.z * 0.35)
			giro *= 0.3
		await get_tree().process_frame
	if not is_instance_valid(caco):
		return
	var tw := caco.create_tween()
	tw.tween_interval(fica)
	tw.tween_property(caco, "scale", Vector3.ONE * 0.01, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(caco.queue_free)

func _estilhacar_casulo(m: Node3D) -> void:
	var esc: float = anim.escala
	var p := m.global_position
	var c := p + Vector3(0, 1.1 * esc, 0.4)
	# o inimigo volta a cor e a se mexer
	var spr = m.get_meta("spr", null)
	if is_instance_valid(spr):
		(spr as AnimatedSprite3D).speed_scale = m.get_meta("spr_vel", 1.0)
		var tws := (spr as Node).create_tween()
		(spr as AnimatedSprite3D).modulate = Color(1.8, 2.0, 2.2)
		tws.tween_property(spr, "modulate", Color(1, 1, 1), 0.4)
	# estrela de luz curta
	var bolha := MeshInstance3D.new()
	var qb := QuadMesh.new()
	qb.size = Vector2(3.0, 3.0) * esc
	qb.material = _mat_brilho(Color(1.2, 1.5, 1.9, 0.9), _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.2, Color(1, 1, 1, 0.5)], [1.0, Color(1, 1, 1, 0)]]))
	(qb.material as StandardMaterial3D).no_depth_test = true
	(qb.material as StandardMaterial3D).render_priority = 20
	bolha.mesh = qb
	cena.add_child(bolha)
	bolha.global_position = c
	bolha.scale = Vector3.ONE * 0.3
	var twb := bolha.create_tween()
	twb.tween_property(bolha, "scale", Vector3.ONE * 1.2, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	twb.parallel().tween_property(qb.material, "albedo_color:a", 0.0, 0.22)
	twb.tween_callback(bolha.queue_free)
	_luz(c, Color(0.8, 0.95, 1.0), 8.0, 7.0, 0.35)
	# o bloco se parte: muitos cacos facetados, de tamanhos variados, voando para fora, quicando e ficando no chao
	var chao_y := p.y + 0.06
	var cristais: Array = m.get_meta("cristais", [])
	for idx in cristais.size():
		var cr = cristais[idx]
		if not is_instance_valid(cr):
			continue
		var base: Vector3 = (cr as Node3D).global_position
		var central: bool = idx == 0
		var qtd := 34 if central else 3
		for k in qtd:
			var grande := k % 6 == 0
			var tam := (randf_range(0.2, 0.32) if grande else randf_range(0.07, 0.15)) * esc
			var caco := MeshInstance3D.new()
			caco.mesh = _malha_caco(tam)
			var mt := _mat_casulo()
			mt.set_shader_parameter("opac", 0.3)
			caco.material_override = mt
			caco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cena.add_child(caco)
			var alt := randf_range(0.1, 2.6 if central else 0.8) * esc
			var ang := randf() * TAU
			var raio_b := randf_range(0.2, 0.8) * esc if central else 0.1
			caco.global_position = base + Vector3(cos(ang) * raio_b, alt, sin(ang) * raio_b * 0.6)
			caco.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
			var fora := Vector3(cos(ang), 0, sin(ang) * 0.7 + 0.35).normalized()
			var forca := randf_range(1.5, 5.5) * esc * (0.7 if grande else 1.0)
			var vel := fora * forca + Vector3(0, randf_range(1.5, 6.0) * esc, 0)
			var giro := Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12)) * (0.5 if grande else 1.0)
			_caco_voa(caco, chao_y + tam * 0.4, vel, giro, randf_range(0.5, 1.2))
		(cr as Node3D).queue_free()
	# os aneis abrem e somem, o chao da um ultimo brilho e apaga devagar
	for an in m.get_meta("aneis", []):
		if is_instance_valid(an):
			var mta: ShaderMaterial = (an as MeshInstance3D).mesh.material
			var twa := (an as Node3D).create_tween().set_parallel()
			twa.tween_property(an, "scale", Vector3.ONE * 2.0, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			twa.tween_method(func(v): mta.set_shader_parameter("forca", v), 1.4, 0.0, 0.4)
	var chao = m.get_meta("chao", null)
	if is_instance_valid(chao):
		var mc: ShaderMaterial = (chao as MeshInstance3D).mesh.material
		var twc := (chao as Node3D).create_tween()
		twc.tween_method(func(v): mc.set_shader_parameter("forca", v), 2.0, 1.0, 0.2)
		twc.tween_interval(0.8)
		twc.tween_method(func(v): mc.set_shader_parameter("forca", v), 1.0, 0.0, 0.9)
	for b in m.get_meta("brilhos", []):
		if is_instance_valid(b):
			(b as Node).queue_free()
	_po_gelo(c, 40)
	_nevoa_gelo(p + Vector3(0, 0.5 * esc, 0.4), esc)
	var tf := m.create_tween()
	tf.tween_interval(2.2)
	tf.tween_callback(m.queue_free)

# nevoa branca baixa que se abre no estouro
func _nevoa_gelo(c: Vector3, esc: float) -> void:
	for i in 3:
		var n := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 1.6) * esc
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mt.albedo_texture = _textura_radial([[0.0, Color(1, 1, 1, 0.7)], [0.5, Color(1, 1, 1, 0.25)], [1.0, Color(1, 1, 1, 0)]])
		mt.albedo_color = Color(0.85, 0.95, 1.0, 0.6)
		q.material = mt
		n.mesh = q
		cena.add_child(n)
		n.global_position = c + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.3), 0.1 * i) * esc
		var tw := n.create_tween().set_parallel()
		tw.tween_property(n, "scale", Vector3.ONE * randf_range(1.8, 2.6), 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(mt, "albedo_color:a", 0.0, 1.2)
		tw.chain().tween_callback(n.queue_free)


# ---------------------------------------------------------------- Chao congelando (padrao do gelo do Lucratis)
# celulas grandes de gelo fosco com bordas brilhando se espalham do ponto do golpe; cacos 3D surgem pelo chao
# quando a frente passa; flocos sobem devagar; tudo derrete no fim
const SH_CHAO_CONGELA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float raio = 0.0;
uniform float forca = 1.0;
uniform float semente = 0.0;
uniform float celulas = 5.0;
float h1(vec2 p){ return fract(sin(dot(p + semente, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p){ p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p + semente) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), u.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p){
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * ruido(p); p = p * 2.07 + 3.1; a *= 0.5; }
	return v;
}
void fragment(){
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	// frente irregular avancando do centro
	float borda_ruido = (fbm(uv * 3.0) - 0.5) * 0.25;
	float frente = raio + borda_ruido;
	float dentro = 1.0 - smoothstep(frente - 0.08, frente, r);
	float aro = exp(-pow((r - frente) / 0.035, 2.0)) * step(0.02, raio) * (1.0 - smoothstep(0.85, 1.0, raio));
	float queda = 1.0 - smoothstep(0.6, 1.0, r + borda_ruido);
	// celulas de gelo (voronoi torto)
	vec2 p = UV * celulas + (vec2(fbm(UV * 4.0), fbm(UV * 4.0 + 5.0)) - 0.5) * 0.5;
	vec2 ip = floor(p);
	float f1 = 9.0; float f2 = 9.0; vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = ip + vec2(float(x), float(y));
		float dd = length(p - g - h2(g));
		if (dd < f1) { f2 = f1; f1 = dd; id = g; } else if (dd < f2) { f2 = dd; }
	}
	float b = f2 - f1;
	float linha = 1.0 - smoothstep(0.0, 0.035, b);
	float halo = 1.0 - smoothstep(0.0, 0.22, b);
	// gelo fosco dentro das celulas: cada celula com um tom, textura de geada, rachaduras finas
	float tom = h1(id);
	float n = fbm(UV * 14.0 + tom * 7.0);
	float fino = 1.0 - abs(ruido(UV * 22.0 + tom * 3.0) * 2.0 - 1.0);
	fino = pow(fino, 14.0);
	vec3 fundo = mix(vec3(0.10, 0.24, 0.42), vec3(0.45, 0.68, 0.88), n * 0.8 + tom * 0.3);
	vec3 c = fundo + vec3(0.6, 0.85, 1.0) * halo * 0.35 + vec3(0.82, 0.96, 1.0) * (linha * 1.1 + fino * 0.35);
	c += vec3(0.9, 0.98, 1.0) * aro * 1.2;
	float centro = 1.0 - smoothstep(0.0, 0.45, r);
	c += vec3(0.35, 0.65, 1.0) * centro * 0.35;
	ALBEDO = min(c, vec3(1.0));
	ALPHA = clamp((dentro * (0.32 + n * 0.25 + halo * 0.25 + linha * 0.6 + centro * 0.15) + aro * 0.8) * queda * forca, 0.0, 0.95);
}
"""
var sh_chao_congela: Shader

func _chao_congelando(c: Vector3, k := 1.0, fica := 1.5) -> void:
	var esc: float = anim.escala
	if sh_chao_congela == null:
		sh_chao_congela = Shader.new()
		sh_chao_congela.code = SH_CHAO_CONGELA
	var tam := 8.5 * esc * k
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam * 0.8)
	var mt := ShaderMaterial.new()
	mt.shader = sh_chao_congela
	mt.set_shader_parameter("semente", randf() * 40.0)
	mt.set_shader_parameter("raio", 0.0)
	mt.render_priority = 1
	q.material = mt
	m.mesh = q
	m.rotation.x = -PI / 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = Vector3(c.x, maxf(c.y, 0.0) + 0.06, c.z - 0.3)
	var tw := m.create_tween()
	tw.tween_method(func(v): mt.set_shader_parameter("raio", v), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_interval(fica)
	tw.tween_method(func(v): mt.set_shader_parameter("forca", v), 1.0, 0.0, 0.9)
	tw.tween_callback(m.queue_free)
	# cacos de gelo 3D surgindo pelo chao quando a frente passa, e derretendo no fim
	for kc in 14:
		var ang := randf() * TAU
		var dist := sqrt(randf()) * 0.42 * tam
		var pos := m.global_position + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist * 0.8)
		var tamc := randf_range(0.07, 0.16) * esc * (1.8 if kc % 5 == 0 else 1.0)
		var caco := MeshInstance3D.new()
		caco.mesh = _malha_caco(tamc)
		var mc := _mat_casulo()
		mc.set_shader_parameter("opac", 0.3)
		caco.material_override = mc
		caco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(caco)
		caco.global_position = pos + Vector3(0, tamc * 0.3, 0)
		caco.rotation = Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))
		caco.scale = Vector3.ONE * 0.01
		var chega := 0.55 * pow(dist / (0.42 * tam), 0.7)
		var twc := caco.create_tween()
		twc.tween_interval(chega)
		twc.tween_property(caco, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		twc.tween_interval(fica + 0.1 - chega + randf_range(0.0, 0.4))
		twc.tween_property(caco, "scale", Vector3.ONE * 0.01, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		twc.tween_callback(caco.queue_free)
	# flocos subindo devagar sobre o gelo
	var pt := _particulas_fogo("Brasas")
	pt.mesh.material.albedo_texture = _tex_gota("neve", "#ffffff", "#e8fbff", "#bff4ff", "#8fd8ea")
	cena.add_child(pt)
	pt.global_position = m.global_position + Vector3(0, 0.15, 0)
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(0.35 * tam, 0.1, 0.25 * tam)
	pt.one_shot = false
	pt.explosiveness = 0.0
	pt.amount = 36
	pt.lifetime = 1.6
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 20.0
	pt.initial_velocity_min = 0.5 * esc
	pt.initial_velocity_max = 1.4 * esc
	pt.gravity = Vector3(0, 0.3, 0)
	pt.damping_min = 0.2
	pt.damping_max = 0.6
	pt.scale_amount_min = 0.35
	pt.scale_amount_max = 0.75
	pt.emitting = true
	get_tree().create_timer(fica + 0.5).timeout.connect(func(): if is_instance_valid(pt): pt.emitting = false)
	get_tree().create_timer(fica + 2.3).timeout.connect(pt.queue_free)


# coroa de cristais transparentes irrompendo do chao (Retaliacao), estoura em cacos 3D
func _erupcao_gelo_lucratis(c: Vector3, esc: float, n := 11, k := 1.0, quebra := 0.75, pr := 3) -> void:
	esc *= k
	var cristais: Array = []
	for j in n:
		var central := j < 2
		var ang := TAU * float(j) / float(n) + randf_range(-0.3, 0.3)
		var dist := randf_range(0.0, 0.3) * esc if central else randf_range(0.6, 1.4) * esc
		var alt := randf_range(2.8, 3.4) * esc if central else randf_range(1.3, 2.4) * esc
		var cr := MeshInstance3D.new()
		cr.mesh = _malha_casulo(alt, (0.45 if central else randf_range(0.2, 0.34)) * esc, randi_range(4, 6), 0.35)
		var mcr := _mat_casulo()
		mcr.render_priority = pr
		if pr < 0:
			cr.sorting_offset = -50.0
		cr.material_override = mcr
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(cr)
		cr.global_position = c + Vector3(cos(ang) * dist, -0.05, sin(ang) * dist * 0.6 + 0.2)
		var incl := randf_range(0.1, 0.3) if central else randf_range(0.4, 0.85)
		cr.rotation = Vector3(sin(ang) * incl, randf() * TAU, -cos(ang) * incl)
		cr.scale = Vector3(0.5, 0.01, 0.5)
		var tw := cr.create_tween()
		tw.tween_interval(randf_range(0.0, 0.08) + dist * 0.06)
		tw.tween_property(cr, "scale", Vector3.ONE, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		cristais.append(cr)
	var t := get_tree().create_timer(quebra)
	t.timeout.connect(_quebrar_cristais.bind(cristais, c.y + 0.06))

func _quebrar_cristais(cristais: Array, chao_y: float) -> void:
	var esc: float = anim.escala
	for cr in cristais:
		if not is_instance_valid(cr):
			continue
		var base: Vector3 = (cr as Node3D).global_position
		for k in 5:
			var grande := k == 0
			var tam := (randf_range(0.16, 0.24) if grande else randf_range(0.06, 0.12)) * esc
			var caco := MeshInstance3D.new()
			caco.mesh = _malha_caco(tam)
			var mt := _mat_casulo()
			mt.set_shader_parameter("opac", 0.3)
			caco.material_override = mt
			caco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cena.add_child(caco)
			caco.global_position = base + Vector3(0, randf_range(0.2, 1.4) * esc, 0)
			caco.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
			var ang := randf() * TAU
			var vel := Vector3(cos(ang), 0, sin(ang) * 0.7 + 0.3).normalized() * randf_range(1.2, 4.0) * esc + Vector3(0, randf_range(1.5, 4.5) * esc, 0)
			var giro := Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
			_caco_voa(caco, chao_y + tam * 0.4, vel, giro, randf_range(0.4, 1.0))
		(cr as Node3D).queue_free()

# estrela de cristais finos saindo do machado (curta)
func _estrela_cristal(c: Vector3, esc: float) -> void:
	for i in 8:
		var cr := MeshInstance3D.new()
		cr.mesh = _malha_casulo(randf_range(0.7, 1.1) * esc, 0.06 * esc, 4, 0.4)
		cr.material_override = _mat_casulo()
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(cr)
		cr.global_position = c
		var a := TAU * float(i) / 8.0 + randf_range(-0.15, 0.15)
		cr.rotation = Vector3(0, 0, a - PI / 2)
		cr.scale = Vector3(1, 0.05, 1)
		var tw := cr.create_tween()
		tw.tween_property(cr, "scale", Vector3.ONE, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.12)
		tw.tween_property(cr, "scale", Vector3(0.01, 1.2, 0.01), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(cr.queue_free)

# anel de gelo deitado no chao abrindo (shader do casulo)
func _anel_chao_gelo(c: Vector3, tam: float) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	var ma := ShaderMaterial.new()
	ma.shader = _sh("anel")
	ma.set_shader_parameter("vel", 1.2)
	ma.set_shader_parameter("forca", 1.6)
	ma.render_priority = 4
	q.material = ma
	m.mesh = q
	m.rotation.x = -PI / 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = c
	m.scale = Vector3.ONE * 0.3
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): ma.set_shader_parameter("forca", v), 1.6, 0.0, 0.5)
	tw.chain().tween_callback(m.queue_free)


# cacos 3D estourando de um ponto (salto, impacto)
func _cacos_estouro(c: Vector3, qtd: int, esc: float) -> void:
	var chao_y := c.y - 0.05
	for k in qtd:
		var grande := k % 5 == 0
		var tam := (randf_range(0.16, 0.26) if grande else randf_range(0.06, 0.13)) * esc
		var caco := MeshInstance3D.new()
		caco.mesh = _malha_caco(tam)
		var mt := _mat_casulo()
		mt.set_shader_parameter("opac", 0.3)
		caco.material_override = mt
		caco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(caco)
		caco.global_position = c + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.4), randf_range(-0.2, 0.2)) * esc
		caco.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var ang := randf() * TAU
		var vel := Vector3(cos(ang), 0, sin(ang) * 0.7 + 0.3).normalized() * randf_range(1.5, 5.0) * esc + Vector3(0, randf_range(2.5, 6.0) * esc, 0)
		var giro := Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		_caco_voa(caco, chao_y + tam * 0.4, vel, giro, randf_range(0.4, 1.0))


# ---------------------------------------------------------------- Estouro de veneno (padrao do video, verde do Caesar)
# bulbos venenosos brotam do chao em volta do ponto, incham pulsando e estouram: nuvem densa de fumaca
# verde, pocas de veneno espirradas no chao, brilhos subindo, cascas voando
const SH_BULBO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
uniform float pulso = 0.0;
uniform float semente = 0.0;
varying vec3 pl;
vec2 h2(vec2 p){ p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p + semente) * 43758.5453); }
void vertex(){
	pl = VERTEX;
	// a casca ondula enquanto incha
	VERTEX += NORMAL * (sin(VERTEX.y * 14.0 + TIME * 9.0 + semente) * 0.015 + pulso * 0.04);
}
void fragment(){
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float luz = clamp(dot(NORMAL, normalize(vec3(-0.4, 0.8, 0.5))), 0.0, 1.0);
	// veias: bordas de celulas na casca
	vec2 p = vec2(atan(pl.x, pl.z) * 1.6, pl.y * 5.0);
	vec2 ip = floor(p); float f1 = 9.0; float f2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = ip + vec2(float(x), float(y));
		float dd = length(p - g - h2(g));
		if (dd < f1) { f2 = f1; f1 = dd; } else if (dd < f2) { f2 = dd; }
	}
	float veia = 1.0 - smoothstep(0.0, 0.09, f2 - f1);
	vec3 escuro = vec3(0.05, 0.16, 0.06);
	vec3 meio = vec3(0.22, 0.55, 0.14);
	vec3 c = mix(escuro, meio, luz * 0.8 + 0.2);
	// miolo brilhando por dentro, mais forte perto de estourar
	c += vec3(0.45, 0.95, 0.25) * (veia * (0.5 + pulso * 1.2) + fr * 0.6 + pulso * 0.25);
	c += vec3(0.85, 1.0, 0.7) * pow(luz, 18.0) * 0.6;
	ALBEDO = min(c, vec3(1.0));
	ALPHA = 0.92;
}
"""
const SH_POCA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float abre = 0.0;
uniform float some = 0.0;
uniform float semente = 0.0;
float h1(vec2 p){ return fract(sin(dot(p + semente, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), u.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), u.x), u.y);
}
void fragment(){
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	// mancha central torta + raios de respingo + gotas soltas
	float borda = 0.34 + 0.12 * ruido(vec2(a * 3.0, semente)) + 0.06 * ruido(vec2(a * 9.0, 2.0));
	float mancha = 1.0 - smoothstep(borda * abre - 0.02, borda * abre, r);
	float raio_a = pow(ruido(vec2(a * 7.0, 5.0 + semente)), 3.0);
	float raios = (1.0 - smoothstep(0.0, 0.07 * (1.0 - r), abs(fract(a * 2.2 + semente) - 0.5) * r)) * step(r, (0.45 + raio_a * 0.5) * abre) * step(borda * abre * 0.8, r);
	vec2 cel = floor(uv * 9.0);
	vec2 fc = fract(uv * 9.0) - 0.5;
	float gota = step(0.88, h1(cel)) * (1.0 - smoothstep(0.12, 0.22, length(fc))) * step(r, 0.95 * abre) * step(0.35 * abre, r);
	float forma = clamp(mancha + raios + gota, 0.0, 1.0);
	// liquido: escuro por dentro, borda viva, reflexo
	float dentro = smoothstep(0.0, 0.25, borda * abre - r);
	vec3 c = mix(vec3(0.42, 1.0, 0.22), vec3(0.12, 0.48, 0.08), dentro * 0.75);
	// borda viva da mancha, brilho de liquido
	float aro = smoothstep(0.08, 0.0, abs(r - borda * abre)) * mancha;
	c += vec3(0.6, 1.0, 0.4) * aro * 0.5;
	c += vec3(0.85, 1.0, 0.7) * smoothstep(0.7, 0.95, ruido(uv * 6.0 + 3.0)) * 0.45 * mancha;
	ALBEDO = c;
	ALPHA = forma * 0.88 * (1.0 - some);
}
"""
var sh_bulbo: Shader
var sh_poca: Shader
var _tex_fumaca_v: ImageTexture

func _tex_fumaca_veneno() -> ImageTexture:
	if _tex_fumaca_v:
		return _tex_fumaca_v
	var tam := 160
	var img := Image.create(tam, tam, false, Image.FORMAT_RGBA8)
	var ns := FastNoiseLite.new()
	ns.frequency = 0.06
	ns.fractal_octaves = 5
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var bolas: Array = []
	for b in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 0.42)
		bolas.append(Vector3(cos(a) * d, sin(a) * d * 0.8, rng.randf_range(0.28, 0.45)))
	for y in tam:
		for x in tam:
			var u := (x - tam * 0.5) / (tam * 0.5)
			var v := (y - tam * 0.5) / (tam * 0.5)
			var dens := 0.0
			var topo := 0.0
			for bb in bolas:
				var bv: Vector3 = bb
				var dd := Vector2(u - bv.x, v - bv.y).length() / bv.z
				if dd < 1.0:
					var k := 1.0 - dd * dd
					dens = maxf(dens, k)
					# luz de cima em cada volume
					topo = maxf(topo, k * clampf(0.5 - (v - bv.y) / bv.z * 0.5, 0.0, 1.0))
			var n := ns.get_noise_2d(x, y) * 0.5 + 0.5
			dens = clampf(dens * (0.65 + 0.7 * n) - 0.05, 0.0, 1.0)
			var a := smoothstep(0.0, 0.55, dens)
			var l := clampf(0.35 + 0.45 * topo + 0.3 * n, 0.0, 1.0)
			img.set_pixel(x, y, Color(l, l, l, a))
	_tex_fumaca_v = ImageTexture.create_from_image(img)
	return _tex_fumaca_v

# nuvem densa de fumaca verde (alpha, nao aditiva) com um miolo brilhando; fica=true continua soltando
func _fumaca_veneno(c: Vector3, k := 1.0, fica := false) -> CPUParticles3D:
	var esc: float = anim.escala * k
	var pt := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7) * esc
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _tex_fumaca_veneno()
	mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mt.render_priority = 6
	q.material = mt
	pt.mesh = q
	pt.amount = 40 if fica else 60
	pt.lifetime = 2.2
	pt.one_shot = not fica
	pt.explosiveness = 0.0 if fica else 0.85
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(0.7, 0.15, 0.4) * esc
	pt.direction = Vector3(0, 0.6, 0.1).normalized()
	pt.spread = 70.0
	pt.initial_velocity_min = 0.6 * esc
	pt.initial_velocity_max = (1.4 if fica else 3.0) * esc
	pt.gravity = Vector3(0, 0.3, 0)
	pt.damping_min = 1.6
	pt.damping_max = 2.8
	pt.angle_min = -180.0
	pt.angle_max = 180.0
	pt.angular_velocity_min = -30.0
	pt.angular_velocity_max = 30.0
	pt.scale_amount_min = 0.7
	pt.scale_amount_max = 1.5
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1.0, 1.6))
	pt.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
	gr.colors = PackedColorArray([Color(0.6, 1.0, 0.32, 0.0), Color(0.3, 0.78, 0.12, 0.95), Color(0.1, 0.36, 0.06, 0.85), Color(0.03, 0.12, 0.03, 0.0)])
	pt.color_ramp = gr
	cena.add_child(pt)
	pt.global_position = c + Vector3(0, 0.75 * esc, 0)
	pt.emitting = true
	# miolo brilhando dentro da nuvem (aditivo, menor, some antes)
	var gl := pt.duplicate() as CPUParticles3D
	var mg := mt.duplicate() as StandardMaterial3D
	mg.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mg.render_priority = 7
	var qg := q.duplicate() as QuadMesh
	qg.material = mg
	qg.size = Vector2(1.2, 1.2) * esc
	gl.mesh = qg
	gl.amount = 18 if fica else 22
	gl.lifetime = 1.3
	gl.emission_box_extents = Vector3(0.4, 0.1, 0.25) * esc
	var gg := Gradient.new()
	gg.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	gg.colors = PackedColorArray([Color(0.5, 1.1, 0.25, 0.0), Color(0.35, 0.9, 0.15, 0.28), Color(0.15, 0.4, 0.06, 0.0)])
	gl.color_ramp = gg
	pt.add_child(gl)
	gl.position = Vector3.ZERO
	gl.emitting = true
	if not fica:
		get_tree().create_timer(3.0).timeout.connect(pt.queue_free)
	return pt

# poca de veneno espirrada no chao, abre rapido e some devagar
func _poca_veneno(c: Vector3, k := 1.0, fica := 2.5) -> void:
	var esc: float = anim.escala * k
	if sh_poca == null:
		sh_poca = Shader.new()
		sh_poca.code = SH_POCA
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.4, 2.6) * esc
	var mt := ShaderMaterial.new()
	mt.shader = sh_poca
	mt.set_shader_parameter("semente", randf() * 30.0)
	mt.render_priority = 1
	q.material = mt
	m.mesh = q
	m.rotation.x = -PI / 2
	m.rotation.y = randf() * TAU
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cena.add_child(m)
	m.global_position = Vector3(c.x, maxf(c.y, 0.0) + 0.045, c.z)
	var tw := m.create_tween()
	tw.tween_method(func(v): mt.set_shader_parameter("abre", v), 0.0, 1.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_interval(fica)
	tw.tween_method(func(v): mt.set_shader_parameter("some", v), 0.0, 1.0, 1.0)
	tw.tween_callback(m.queue_free)

# brilhos verdes subindo devagar, balancando
func _brilhos_veneno(c: Vector3, k := 1.0) -> void:
	var esc: float = anim.escala * k
	var pt := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11) * esc
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _textura_radial([[0.0, Color(1, 1, 1, 1)], [0.35, Color(1, 1, 1, 0.6)], [1.0, Color(1, 1, 1, 0)]])
	q.material = mt
	pt.mesh = q
	pt.amount = 55
	pt.lifetime = 2.4
	pt.one_shot = true
	pt.explosiveness = 0.7
	mt.render_priority = 8
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pt.emission_sphere_radius = 1.4 * esc
	pt.direction = Vector3(0, 1, 0)
	pt.spread = 70.0
	pt.initial_velocity_min = 0.8 * esc
	pt.initial_velocity_max = 3.2 * esc
	pt.gravity = Vector3(0, 0.4, 0)
	pt.damping_min = 0.6
	pt.damping_max = 1.4
	pt.tangential_accel_min = -1.0
	pt.tangential_accel_max = 1.0
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.6
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	gr.colors = PackedColorArray([Color(1.2, 1.8, 0.8, 1.0), Color(0.6, 1.6, 0.3, 1.0), Color(0.3, 0.9, 0.15, 0.0)])
	pt.color_ramp = gr
	cena.add_child(pt)
	pt.global_position = c + Vector3(0, 0.5 * esc, 0)
	pt.emitting = true
	get_tree().create_timer(2.8).timeout.connect(pt.queue_free)

func _estouro_veneno(c: Vector3, k := 1.0, n := 3, atraso := 0.0) -> void:
	# sem bulbos: o veneno estoura direto do chao em alguns pontos em volta, um logo apos o outro
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	if not is_inside_tree():
		return
	var esc: float = anim.escala * k
	for i in n:
		var a := TAU * float(i) / float(n) + randf_range(-0.4, 0.4)
		var d := (0.0 if i == 0 else randf_range(0.3, 0.6)) * esc
		var p := c + Vector3(cos(a) * d, 0.0, sin(a) * d * 0.4)
		get_tree().create_timer(0.001 + i * 0.07).timeout.connect(_veneno_estoura.bind(p, esc * (1.0 if i == 0 else randf_range(0.6, 0.85)), i == 0))

func _veneno_estoura(p: Vector3, esc: float, principal := true) -> void:
	if not is_inside_tree():
		return
	var k := esc / maxf(anim.escala, 0.001)
	if principal:
		_fumaca_veneno(p, k * 1.1)
	_poca_veneno(p, k * 0.75, 2.2)
	_brilhos_veneno(p, k * 0.7)
	_bolhas_veneno(p, k * 0.8)
	_arcos_liquido(p, esc)
	_luz(p + Vector3(0, 0.6 * esc, 0.5), VERDE, 6.0, 4.0, 0.25)
	# gotas de veneno voando em arco; onde caem espirra uma poca pequena
	for j in 10:
		var gota := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var rg := randf_range(0.03, 0.07) * esc
		sm.radius = rg
		sm.height = rg * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		gota.mesh = sm
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(0.4, 0.95, 0.22)
		gm.emission_enabled = true
		gm.emission = Color(0.25, 0.7, 0.1)
		gota.material_override = gm
		cena.add_child(gota)
		gota.global_position = p + Vector3(0, 0.25 * esc, 0)
		var ang := randf() * TAU
		var vel := Vector3(cos(ang), 0, sin(ang) * 0.7 + 0.15).normalized() * randf_range(1.2, 3.6) * esc + Vector3(0, randf_range(2.0, 5.0) * esc, 0)
		_gota_voa(gota, p.y + 0.03, vel)
	anim.tremer(3, 6)

func _gota_voa(g: MeshInstance3D, chao_y: float, vel: Vector3) -> void:
	var grav: float = -14.0 * anim.escala
	while is_instance_valid(g) and g.is_inside_tree():
		var dt := get_process_delta_time()
		vel.y += grav * dt
		g.global_position += vel * dt
		# estica na direcao do voo
		g.scale = Vector3(1.0, 1.0 + clampf(vel.length() * 0.12, 0.0, 1.2), 1.0)
		if vel.length() > 0.01:
			g.look_at(g.global_position + vel, Vector3.FORWARD if absf(vel.normalized().y) > 0.99 else Vector3.UP)
			g.rotate_object_local(Vector3.RIGHT, PI / 2)
		if g.global_position.y <= chao_y and vel.y < 0.0:
			var pos := g.global_position
			g.queue_free()
			_poca_veneno(Vector3(pos.x, 0.0, pos.z), 0.18, 1.6)
			return
		await get_tree().process_frame

# bolhas de veneno subindo da poca e estourando (anel e pinguinhos)
func _bolhas_veneno(c: Vector3, k := 1.0) -> void:
	var esc: float = anim.escala * k
	for j in 7:
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var rb := randf_range(0.05, 0.12) * esc
		sm.radius = rb
		sm.height = rb * 2.0
		b.mesh = sm
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(0.45, 0.95, 0.3, 0.45)
		bm.rim_enabled = false
		b.material_override = bm
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cena.add_child(b)
		var ang := randf() * TAU
		var d := randf_range(0.0, 0.6) * esc
		b.global_position = c + Vector3(cos(ang) * d, 0.05, sin(ang) * d * 0.7)
		b.scale = Vector3.ONE * 0.1
		var sobe := randf_range(0.4, 1.4) * esc
		var tw := b.create_tween()
		tw.tween_interval(randf_range(0.05, 0.9))
		tw.tween_property(b, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b, "global_position:y", c.y + sobe, randf_range(0.5, 0.9)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector3.ONE * 1.5, 0.05)
		tw.tween_callback(func():
			if is_instance_valid(b):
				_faiscas(b.global_position, VERDE, 4)
				b.queue_free())



# lencois de liquido de veneno espirrando em arco para fora (brilho molhado), estilo do video
const SH_FITA_LIQ := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float prog = 1.0;
uniform float cauda = 0.0;
uniform float opac = 1.0;
uniform float semente = 0.0;
uniform float brilho = 1.0;
void fragment(){
	float u = UV.x;
	if (u > prog || u < cauda) discard;
	float v = abs(UV.y * 2.0 - 1.0);
	// liquido: borda saturada, miolo mais claro, risco de reflexo correndo ao longo
	vec3 c = mix(vec3(0.5, 1.0, 0.28), vec3(0.12, 0.5, 0.08), smoothstep(0.1, 1.0, v));
	float risco = smoothstep(0.18, 0.0, abs(UV.y - 0.35)) * (0.6 + 0.4 * sin(u * 20.0 + semente));
	c += vec3(0.9, 1.0, 0.8) * risco * 0.55;
	float bordas = smoothstep(0.7, 1.0, v);
	float ponta = smoothstep(prog, prog - 0.06, u) * smoothstep(cauda, cauda + 0.08, u);
	// a lamina se rasga em gotas nas pontas
	float rasga = step(0.35, fract(sin(floor(u * 30.0) * 12.9898 + semente) * 43758.5)) ;
	ALBEDO = min(c * brilho, vec3(1.0));
	ALPHA = opac * ponta * (0.82 - 0.35 * bordas) * mix(1.0, rasga, smoothstep(0.75, 1.0, u));
}
"""
var sh_fita_liq: Shader

func _arcos_liquido(p: Vector3, esc: float) -> void:
	if sh_fita_liq == null:
		sh_fita_liq = Shader.new()
		sh_fita_liq.code = SH_FITA_LIQ
	for j in 6:
		var ang := TAU * float(j) / 6.0 + randf_range(-0.4, 0.4)
		var dirh := Vector3(cos(ang), 0, sin(ang) * 0.7)
		var ini := p + Vector3(0, 0.15 * esc, 0)
		var alc := randf_range(0.9, 1.8) * esc
		var alto := randf_range(0.7, 1.6) * esc
		var fim := p + dirh * alc
		var meio := p + dirh * alc * 0.45 + Vector3(0, alto, 0)
		var f := _fita_teia(_curva_bezier(ini, meio, fim, 22), 0.05 * esc, randf_range(0.14, 0.26) * esc, "camera", 9)
		var mt: ShaderMaterial = f.material_override
		mt.shader = sh_fita_liq
		mt.set_shader_parameter("prog", 0.0)
		mt.set_shader_parameter("semente", randf() * 10.0)
		var tw := f.create_tween()
		tw.tween_method(func(v): mt.set_shader_parameter("prog", v), 0.0, 1.0, randf_range(0.22, 0.34)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(func(v): mt.set_shader_parameter("cauda", v), 0.0, 0.85, 0.45).set_delay(0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_method(func(v): mt.set_shader_parameter("opac", v), 1.0, 0.0, 0.15)
		tw.tween_callback(f.queue_free)
		# onde o arco cai, espirra
		get_tree().create_timer(0.3).timeout.connect(_poca_veneno.bind(Vector3(fim.x, 0.0, fim.z), 0.35, 1.8))
