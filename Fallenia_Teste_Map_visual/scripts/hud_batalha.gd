extends CanvasLayer
## HUD de batalha de Fallenia: pergaminho, tinta e aquarela.
## So cuida do visual. Os valores entram por set_heroi / set_inimigo / dano_heroi / dano_inimigo,
## que o sistema de combate (outro chat) vai chamar. Com "demonstracao" ligado, ela se mexe sozinha.
##
## Grupos: linha do tempo (topo esquerdo), menu de acoes (topo direito), cartoes dos herois (embaixo),
## reserva, barras dos inimigos (seguem o sprite 3D) e numeros de dano pintados.

@export var demonstracao := true
## transparencia do papel dos pergaminhos (textos, barras e retratos continuam opacos)
@export_range(0.0, 1.0) var opacidade_papel := 0.7
## heroi na reserva fica bem apagado (retrato, alaude e notas inclusive)
@export_range(0.0, 1.0) var opacidade_reserva := 0.3
## menu de acoes fica mais opaco para leitura
@export_range(0.0, 1.0) var opacidade_menu := 0.9
## teste: nome e fraquezas em cima de todos os inimigos (o alvo fica mais forte)
@export var info_todos := true
## abaixo desta fracao de HP o heroi fica ferido: barra vermelha pulsando e idle ofegante
@export_range(0.0, 1.0) var limiar_ferido := 0.25
@export var caminho_inimigos := NodePath("../Combate/Inimigos")
@export var caminho_herois := NodePath("../Combate/Herois")

const H := "res://assets/interface/hud/"
const F := "res://assets/interface/fontes/"
const TINTA := Color(0.18, 0.12, 0.08)
const SEPIA := Color(0.36, 0.25, 0.16)
const ROXO := Color(0.45, 0.15, 0.42)
const AZUL_PA := Color(0.16, 0.27, 0.47)

var sh_revelar: Shader = preload("res://shaders/hud_revelar.gdshader")
var sh_retrato: Shader = preload("res://shaders/hud_retrato.gdshader")
var f_nome: FontFile
var f_texto: FontFile
var f_italico: FontFile
var f_negrito: FontFile

var raiz: Control
var herois := [
	{"id": "lucratis", "nome": "Lucratis", "hp": 600, "hp_max": 600, "pa": 100, "limite": 0.9, "icone": "machado", "especial": 0.0},
	{"id": "caesar", "nome": "Caesar", "hp": 312, "hp_max": 380, "pa": 60, "limite": 0.6, "icone": "adaga", "especial": 3.0},
	{"id": "guinaven", "nome": "Guinaven", "hp": 210, "hp_max": 300, "pa": 85, "limite": 1.0, "icone": "cajado", "especial": 0.17},
]
var reserva := {"id": "mikalel", "nome": "Mikalel", "icone": "alaude", "notas": 2}
var cartoes := []          # nos de cada cartao de heroi
var ativo := 1             # heroi da vez (Caesar)
# habilidades de cada heroi: nome, custo, descricao, estilo (0 normal, 2 ultimate), acao do animador
var acoes_por_heroi := {
	"caesar": [
		["Lâminas Gêmeas", "0 PA", "Teleporta até o alvo; aplica 1 acúmulo de Veneno e recupera 10 PA.", 0, "ataque"],
		["Disparo da Mini-Besta", "20 PA", "2 acúmulos de Veneno à distância e Lentidão.", 0, "hab1"],
		["Furacão de Cortes Tóxicos", "40 PA", "Giro de lâminas em todo o grupo inimigo.", 0, "hab2"],
		["Ruptura Venenosa", "ULT", "Tempestade de 40 cortes e corte em X.", 2, "ult"],
	],
	"guinaven": [
		["Chama das Trevas", "0 PA", "Chama roxa lançada da palma até o alvo.", 0, "ataque"],
		["Chamas de Laucaris", "25 PA", "Carrega e lança uma bola de fogo; causa Queimadura.", 0, "hab1"],
		["Tempestade Impetuosa", "35 PA", "Raio em cadeia em até 3 alvos; causa Paralisia.", 0, "hab2"],
		["Sussurro do Vazio", "ULT", "Buraco negro que pulsa três vezes sobre os inimigos.", 2, "ult"],
	],
	"lucratis": [
		["Machadada", "0 PA", "Salta sobre o alvo e crava o machado.", 0, "ataque"],
		["Provocar", "15 PA", "Atrai os golpes dos inimigos e ganha Proteção.", 0, "hab1"],
		["Retaliação do Inverno", "30 PA", "Corre até o alvo e explode espinhos de gelo.", 0, "hab2"],
		["Avalanche da Fortaleza", "ULT", "Salta sobre o grupo e congela o campo.", 2, "ult"],
	],
}
var classes := {"caesar": "Ladino", "guinaven": "Maga", "lucratis": "Berserker"}
var ordem_turno := ["caesar", "guinaven", "lucratis"]
var acoes: Array = []
var animador: Node
var retrato_vez: TextureRect
var tl_sombra: Control
var tl_borda: Control
var tl_inimigo: TextureRect
var cartoes_y := 0.0
var sel := 0
var itens_menu := []
var itens_sec := []        # opcoes de baixo: Pergaminhos, Item, Fugir, Auto
var custos_menu := []
var sub_menu: Label
var modo := "acoes"        # "acoes", "pergaminhos" ou "itens" (lista mostrada no mesmo pergaminho)
var sel_antes := 0
var rolagem := 0           # primeira linha visivel quando a lista passa de 4
var seta_cima: Label
var seta_baixo: Label
# pergaminhos: habilidades extras aprendidas, custam PA (nao sao consumiveis)
var pergaminhos := [
	["Vento Cortante", "25 PA", "Lâmina de vento que atinge todos os inimigos."],
	["Maré Curativa", "30 PA", "Cura 120 HP de todo o grupo."],
	["Brasa Rúnica", "20 PA", "Dano de fogo e Queimadura por 3 turnos."],
	["Selo de Pedra", "35 PA", "Petrifica um inimigo por 1 turno."],
	["Névoa do Abismo", "15 PA", "Reduz a precisão de todos os inimigos."],
	["Raiz Antiga", "25 PA", "Prende um inimigo e drena 40 HP por turno."],
	["Clarão Sagrado", "40 PA", "Cega os inimigos e remove buffs."],
	["Pacto de Sangue", "60 HP", "Sacrifica vida para dobrar o dano do próximo ataque."],
	["Lâmina Carmesim", "40 HP", "Golpe sombrio que ignora a defesa do alvo."],
]
var bolsa := [
	["Poção de Vida", "×4", "Recupera 150 HP de um aliado."],
	["Poção de Mana", "×3", "Recupera 40 PA de um aliado."],
	["Antídoto", "×2", "Remove Veneno e Lentidão."],
	["Pena de Fênix", "×1", "Revive um aliado caído com 25% do HP."],
	["Elixir Menor", "×2", "Recupera 80 HP e 20 PA de um aliado."],
	["Bomba de Tinta", "×5", "Mancha um inimigo: -20% de defesa."],
]
var desc_sec := [
	"Abre os pergaminhos de magia aprendidos.",
	"Usa um item da bolsa.",
	"Tenta escapar do combate.",
	"A equipe luta sozinha até você retomar o controle.",
]
var pincel_menu: Control
var cursor: Control
var cursor_x0 := -26.0
var desc_menu: Label
var menu_no: Control
var linha_tempo := []      # fichas da linha do tempo
var tl_x0 := 0.0
var tl_x1 := 0.0
var tl_y := 0.0
var inimigos := []         # {no3d, barra, letra, hp, nome}
var alvo := 0
var nome_alvo: Control

func _ready() -> void:
	layer = 10
	f_nome = load(F + "CrimsonText-SemiBoldItalic.ttf")
	f_texto = load(F + "CrimsonText-SemiBold.ttf")
	f_italico = load(F + "CrimsonText-Italic.ttf")
	f_negrito = load(F + "CrimsonText-Bold.ttf")
	acoes = acoes_por_heroi.get(herois[ativo].id, [])
	animador = load("res://scripts/animador_batalha.gd").new()
	animador.hud = self
	add_child(animador)
	# escala e posicionamento das batalhas (estilo Final Fantasy): herois, 3 inimigos, formacoes
	EscalaBatalha.aplicar(get_parent(), animador)
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)
	_montar_linha_tempo()
	_montar_painel(false)
	_montar_reserva()
	_montar_velocidade()
	_montar_modo_teste()
	await get_tree().process_frame
	_montar_inimigos()
	if demonstracao:
		_demo()

# ---------------------------------------------------------------- velocidade da batalha (1x / 2x / 3x)
var velocidades := [1.0, 2.0, 3.0]
var vel_idx := 0
var botao_vel: Button

func _montar_velocidade() -> void:
	# botao discreto no cantinho superior direito; acelera tudo (animacoes, tweens, timers)
	var tela := get_viewport().get_visible_rect().size
	var fundo := _img(raiz, _tex("mancha_tinta_2"), Vector2(tela.x - 74, 4), Vector2(62, 44))
	fundo.modulate = Color(0.1, 0.06, 0.04, 0.45)
	botao_vel = Button.new()
	botao_vel.flat = true
	botao_vel.focus_mode = Control.FOCUS_NONE
	botao_vel.position = Vector2(tela.x - 72, 6)
	botao_vel.size = Vector2(58, 40)
	botao_vel.add_theme_font_override("font", f_negrito)
	botao_vel.add_theme_font_size_override("font_size", 24)
	for estado in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		botao_vel.add_theme_color_override(estado, Color(0.97, 0.92, 0.82, 0.75) if estado == "font_color" else Color(1, 0.86, 0.45))
	botao_vel.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.9))
	botao_vel.add_theme_constant_override("outline_size", 6)
	botao_vel.tooltip_text = "Velocidade da batalha"
	botao_vel.pressed.connect(_trocar_velocidade)
	raiz.add_child(botao_vel)
	_aplicar_velocidade()

# ---------------------------------------------------------------- modo teste (T): o heroi da vez nao passa
# ligado, o card da vez fica no mesmo heroi depois de cada acao, para testar habilidades em sequencia.
# o botao "Heroi" (ou Tab) troca o heroi testado. Tirar antes da versao final da demo.
var modo_teste := false
var botao_teste: Button
var botao_heroi: Button
var botao_defesa: Button
var legenda_teste: Label

func _botao_dev(texto: String, pos: Vector2, larg: float) -> Button:
	var fundo := _img(raiz, _tex("mancha_tinta_2"), pos - Vector2(2, 2), Vector2(larg + 4, 44))
	fundo.modulate = Color(0.1, 0.06, 0.04, 0.45)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.size = Vector2(larg, 40)
	b.text = texto
	b.add_theme_font_override("font", f_negrito)
	b.add_theme_font_size_override("font_size", 20)
	for estado in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(estado, Color(0.97, 0.92, 0.82, 0.75) if estado == "font_color" else Color(1, 0.86, 0.45))
	b.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.9))
	b.add_theme_constant_override("outline_size", 6)
	raiz.add_child(b)
	return b

func _montar_modo_teste() -> void:
	var tela := get_viewport().get_visible_rect().size
	botao_teste = _botao_dev("", Vector2(tela.x - 250, 6), 160)
	botao_teste.tooltip_text = "Modo teste (T): o heroi da vez nao passa"
	botao_teste.pressed.connect(_trocar_modo_teste)
	botao_heroi = _botao_dev("Herói ▸", Vector2(tela.x - 360, 6), 100)
	botao_heroi.tooltip_text = "Troca o heroi testado (Tab)"
	botao_heroi.pressed.connect(_proximo_heroi_teste)
	botao_defesa = _botao_dev("Defesa ▸", Vector2(tela.x - 470, 6), 100)
	botao_defesa.tooltip_text = "Um inimigo ataca o heroi da vez e ele usa a defesa (D)"
	botao_defesa.pressed.connect(_testar_defesa)
	# legenda para a equipe entender os atalhos
	legenda_teste = _texto(raiz, "", Vector2(tela.x - 620, 46), f_negrito, 17, Color(0.97, 0.92, 0.82, 0.85), true, HORIZONTAL_ALIGNMENT_RIGHT, 600)
	_contorno(legenda_teste, 5)
	_atualizar_modo_teste()

func _trocar_modo_teste() -> void:
	modo_teste = not modo_teste
	_atualizar_modo_teste()

func _atualizar_modo_teste() -> void:
	botao_teste.text = "TESTE: " + ("ON" if modo_teste else "OFF")
	botao_teste.modulate = Color(0.6, 1.0, 0.5) if modo_teste else Color.WHITE
	botao_heroi.visible = modo_teste
	botao_defesa.visible = modo_teste
	(botao_defesa.get_parent().get_child(botao_defesa.get_index() - 1) as CanvasItem).visible = modo_teste
	if modo_teste:
		legenda_teste.text = "MODO TESTE ligado: o herói continua na vez  ·  T desliga  ·  Tab troca o herói  ·  D testa a defesa"
	else:
		legenda_teste.text = "T = modo teste (o herói não passa a vez, para testar habilidades em sequência)"
	(botao_heroi.get_parent().get_child(botao_heroi.get_index() - 1) as CanvasItem).visible = modo_teste

# um inimigo ataca o heroi da vez e ele responde com a defesa dele (Caesar apara, Guinaven barreira, Lucratis bloqueio)
func _testar_defesa() -> void:
	if animador == null or animador.ocupado:
		return
	_agir("defesa")

func _proximo_heroi_teste() -> void:
	if animador and animador.ocupado:
		return
	var prox: String = ordem_turno[(ordem_turno.find(herois[ativo].id) + 1) % ordem_turno.size()]
	_por_na_vez(prox)

func _por_na_vez(id: String) -> void:
	ativo = indice_heroi(id)
	acoes = acoes_por_heroi.get(id, [])
	modo = "acoes"
	rolagem = 0
	sel = 0
	estado_painel = "heroi"
	_montar_painel()

# ---------------------------------------------------------------- foco da ultimate
# esconde a HUD toda, menos a barra de vida do alvo; numeros de dano criados depois continuam aparecendo
var foco_escondidos := {}   # no -> alpha original
func foco_ult(ligar: bool, alvo_k := -1, dur := 0.3) -> void:
	var tw := create_tween().set_parallel()
	if ligar:
		foco_escondidos.clear()
		var manter: Control = null
		if alvo_k >= 0 and alvo_k < inimigos.size():
			manter = inimigos[alvo_k].barra
		for f in raiz.get_children():
			if f == manter or not (f is CanvasItem):
				continue
			foco_escondidos[f] = (f as CanvasItem).modulate.a
			tw.tween_property(f, "modulate:a", 0.0, dur)
	else:
		for f in foco_escondidos:
			if is_instance_valid(f):
				tw.tween_property(f, "modulate:a", foco_escondidos[f], dur)
		foco_escondidos.clear()

func _trocar_velocidade() -> void:
	vel_idx = (vel_idx + 1) % velocidades.size()
	_aplicar_velocidade()
	# pequeno "carimbo" no botao
	botao_vel.pivot_offset = botao_vel.size * 0.5
	botao_vel.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(botao_vel, "scale", Vector2.ONE, 0.15)

func _aplicar_velocidade() -> void:
	Engine.time_scale = velocidades[vel_idx]
	botao_vel.text = "%d×" % int(velocidades[vel_idx])

func _exit_tree() -> void:
	Engine.time_scale = 1.0   # nao deixa o jogo acelerado ao sair da batalha

# ---------------------------------------------------------------- utilitarios
func _tex(nome: String) -> Texture2D:
	return load(H + nome + ".png")

func _img(pai: Control, tex: Texture2D, pos: Vector2, tam: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.position = pos
	t.size = tam
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(t)
	return t

# papel do pergaminho fica meio transparente; o resto continua opaco
const VERDE_HP := Color(0.24, 0.42, 0.18)
const VERMELHO_HP := Color(0.72, 0.12, 0.08)

func _papel(t: TextureRect, fator := 1.0) -> TextureRect:
	t.self_modulate.a = opacidade_papel * fator
	return t

func _papel_menu(t: TextureRect) -> TextureRect:
	t.self_modulate.a = opacidade_menu
	return t

func _img_aspecto(pai: Control, tex: Texture2D, pos: Vector2, altura: float) -> TextureRect:
	var s := tex.get_size()
	return _img(pai, tex, pos, Vector2(altura * s.x / s.y, altura))

func _revelar(t: TextureRect, valor: float, vertical := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh_revelar
	m.set_shader_parameter("preenchido", valor)
	m.set_shader_parameter("vertical", vertical)
	t.material = m
	return m

func _texto(pai: Control, txt: String, pos: Vector2, fonte: Font, tam: int, cor: Color, sombra := false, alin := HORIZONTAL_ALIGNMENT_LEFT, largura := 0.0) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.add_theme_font_override("font", fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	if sombra:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("shadow_offset_x", 2)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 4)
	l.horizontal_alignment = alin
	if largura > 0.0:
		l.size.x = largura
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(l)
	return l

func _retrato(pai: Control, tex: Texture2D, centro: Vector2, raio: float, moldura := true) -> TextureRect:
	var r := _img(pai, tex, centro - Vector2(raio, raio), Vector2(raio, raio) * 2)
	var m := ShaderMaterial.new()
	m.shader = sh_retrato
	r.material = m
	if moldura:
		_img(pai, _tex("moldura_retrato"), centro - Vector2(raio, raio) * 1.08, Vector2(raio, raio) * 2.16)
	return r

func _rosto(id: String) -> Texture2D:
	return load("res://assets/herois/%s/retratos/%s_normal.png" % [id, id])

# ---------------------------------------------------------------- linha do tempo
func _montar_linha_tempo() -> void:
	# faixa preta inclinada com sombra na cor de quem age (vermelha no turno do inimigo);
	# os olhos de quem age ficam na ponta esquerda
	var x := 40.0
	var y := 26.0
	var w := 1120.0
	var h := 62.0
	tl_sombra = _bloco(raiz, x + 10, y + 8, w, h, 22, Color.WHITE)
	_bloco(raiz, x, y, w, h, 22, Color(PRETO_HUD, 0.9))
	tl_x0 = x + 230
	tl_x1 = x + w - 30
	tl_y = y + h * 0.5
	var linha := Line2D.new()
	linha.width = 3
	linha.default_color = Color(CREME, 0.8)
	linha.points = PackedVector2Array([Vector2(x + 200, tl_y), Vector2(x + w - 10, tl_y)])
	raiz.add_child(linha)
	for k in range(1, 10):
		var tick := Line2D.new()
		var tx: float = lerp(tl_x0, tl_x1, k / 10.0)
		tick.points = PackedVector2Array([Vector2(tx + 2, tl_y - 6), Vector2(tx - 2, tl_y + 6)])
		tick.width = 2
		tick.default_color = Color(CREME, 0.45)
		raiz.add_child(tick)
	# quem age: faixa de olhos na ponta esquerda, com borda na cor de quem age
	tl_borda = Control.new()
	tl_borda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(tl_borda)
	_bloco(tl_borda, x + 8, y + 0, 186, 62, 14, Color.WHITE, 8)
	_para(raiz, x + 16, y + 8, 170, 46, 14, PRETO_HUD)
	retrato_vez = _faixa_olhos(raiz, _olhos(herois[ativo].id), x + 16, y + 8, 170, 46, 14)
	tl_inimigo = _img(raiz, null, Vector2(x + 30, y + 2), Vector2(150, 58))
	tl_inimigo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tl_inimigo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixel art nitida
	tl_inimigo.visible = false
	tl_inimigo.clip_contents = true
	# fichas: herois em cima da faixa, inimigos embaixo (com letra)
	var fila := [["guinaven", "h", 0.15], ["B", "e", 0.22], ["A", "e", 0.36], ["E", "e", 0.46], ["lucratis", "h", 0.55], ["C", "e", 0.72], ["F", "e", 0.8], ["D", "e", 0.88]]
	for f in fila:
		var ficha := Control.new()
		ficha.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(ficha)
		if f[1] == "h":
			_bloco(ficha, -27, -56, 54, 50, 10, _cor(f[0]), 8)   # moldura de pincel
			var rt := _img(ficha, _rosto(f[0]), Vector2(-17, -52), Vector2(42, 42))
			rt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		else:
			_bloco(ficha, -27, 14, 54, 50, 10, VERM_HUD, 8)
			var r := _img(ficha, null, Vector2(-17, 18), Vector2(42, 42))
			r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			r.set_meta("letra", f[0])
			ficha.set_meta("retrato", r)
			_rotulo(ficha, f[0], Vector2(26, 26), f_negrito, 22, CREME, 4)
		ficha.set_meta("t", f[2])
		ficha.set_meta("vel", randf_range(0.03, 0.06))
		ficha.position = Vector2(lerp(tl_x0, tl_x1, f[2]), tl_y)
		linha_tempo.append(ficha)
	_atualizar_linha_tempo()

# cor e olhos de quem age: heroi da vez, ou o inimigo atacante (vermelho)
func _atualizar_linha_tempo() -> void:
	if tl_sombra == null:
		return
	var heroi := estado_painel == "heroi"
	var cor := _cor(herois[ativo].id) if heroi else VERM_HUD
	tl_sombra.modulate = cor
	tl_borda.modulate = cor
	retrato_vez.visible = heroi
	tl_inimigo.visible = not heroi
	if heroi:
		retrato_vez.texture = _olhos(herois[ativo].id)
	elif alvo < inimigos.size():
		tl_inimigo.texture = inimigos[alvo].get("cabeca")

# ---------------------------------------------------------------- menu de acoes
# escreve nas 4 linhas as opcoes a partir de "rolagem"
func _unhandled_input(e: InputEvent) -> void:
	if animador and animador.ocupado:
		return
	var n_acoes := _lista_atual().size()
	# testes extras: D = o alvo ataca e o heroi da vez defende; S = o alvo ataca e o heroi toma o golpe
	if e is InputEventKey and e.pressed and not e.echo and modo == "acoes":
		if e.keycode == KEY_D:
			_agir("defesa")
			return
		if e.keycode == KEY_S:
			_agir("dano")
			return
		if e.keycode == KEY_T:
			_trocar_modo_teste()
			return
		if e.keycode == KEY_TAB and modo_teste:
			_proximo_heroi_teste()
			return
		if e.keycode == KEY_D and modo_teste:
			_testar_defesa()
			return
		if e.keycode == KEY_E:
			escala_idx = (escala_idx + 1) % escalas.size()
			_aplicar_escala(escalas[escala_idx])
			return
	if modo != "acoes":
		# dentro de Pergaminhos / Bolsa: so as linhas da lista (rolando); Esc volta
		if e.is_action_pressed("ui_down"):
			_selecionar(mini(sel + 1, n_acoes - 1))
		elif e.is_action_pressed("ui_up"):
			_selecionar(maxi(sel - 1, 0))
		elif e.is_action_pressed("ui_cancel"):
			_trocar_modo("acoes")
		elif e.is_action_pressed("ui_accept"):
			_carimbo_linha()
			if modo == "itens":
				_trocar_modo("acoes")
				_agir("item")
		return
	var embaixo := sel >= n_acoes
	if e.is_action_pressed("ui_accept"):
		if sel == n_acoes:
			_trocar_modo("pergaminhos")
		elif sel == n_acoes + 1:
			_trocar_modo("itens")
		elif sel < n_acoes:
			_carimbo_linha()
			_agir(String(acoes[sel][4]))
		else:
			_carimbo_linha()
	elif e.is_action_pressed("ui_down"):
		if not embaixo:
			_selecionar(sel + 1)       # da ultima acao desce para "Pergaminhos"
	elif e.is_action_pressed("ui_up"):
		if embaixo:
			_selecionar(n_acoes - 1)   # volta para a ultima acao
		else:
			_selecionar(sel - 1)
	elif e.is_action_pressed("ui_right"):
		if embaixo:
			_selecionar(mini(sel + 1, n_acoes + itens_sec.size() - 1))
		else:
			_mudar_alvo(1)
	elif e.is_action_pressed("ui_left"):
		if embaixo:
			_selecionar(maxi(sel - 1, n_acoes))
		else:
			_mudar_alvo(-1)

# o heroi da vez executa a acao (so o visual); o menu se recolhe enquanto ele age
func _agir(acao: String) -> void:
	if animador == null or animador.ocupado:
		return
	if acao == "dano":
		_mudar_estado_painel("inimigo")   # turno do inimigo: os 3 herois em cards iguais
	elif menu_no:
		# as acoes se recolhem enquanto o heroi age (defesa inclusive); fica so a faixa dele
		var tw := create_tween().set_parallel()
		tw.tween_property(menu_no, "modulate:a", 0.0, 0.2)
		tw.tween_property(menu_no, "position:x", menu_no.position.x + 60, 0.2)
		cards_em_acao([herois[ativo].id])
	animador.executar(herois[ativo].id, acao, alvo)

## Regra dos cards durante uma animacao: so ficam os cards dos herois que estao agindo/defendendo.
## Ataque em area de inimigo com os 3 defendendo ao mesmo tempo: passe os 3 ids e todos aparecem.
## Os cards voltam ao normal quando o painel remonta (fim_da_acao).
func cards_em_acao(ids: Array) -> void:
	var tw := create_tween().set_parallel()
	for i in cartoes.size():
		if not (cartoes[i] is Dictionary and cartoes[i].has("no")):
			continue
		var no: Control = cartoes[i].no
		if herois[i].id in ids:
			tw.tween_property(no, "modulate:a", 1.0, 0.2)
		else:
			tw.tween_property(no, "modulate:a", 0.0, 0.2)

func indice_heroi(id: String) -> int:
	for i in herois.size():
		if herois[i].id == id:
			return i
	return 0

# chamado pelo animador ao terminar: volta o idle certo e passa a vez para o proximo heroi
func fim_da_acao(id: String) -> void:
	_estado_vida(indice_heroi(id), true)
	var prox: String = ordem_turno[(ordem_turno.find(id) + 1) % ordem_turno.size()]
	if modo_teste:
		prox = id   # modo teste: o mesmo heroi continua na vez
	_por_na_vez(prox)

# ---------------------------------------------------------------- teste de escala (tecla E)
var escalas := [1.0, 0.8, 0.65]
var escala_idx := 0
var escala_atual := 1.0
var aviso_escala: Label

## encolhe os sprites (e sombras) e aproxima as formacoes do centro, como no FF Resonance
func _aplicar_escala(f: float) -> void:
	escala_atual = f
	var centro_x := 0.0
	for grupo_path in [caminho_herois, caminho_inimigos]:
		var g := get_node_or_null(grupo_path)
		if g == null:
			continue
		for slot in g.get_children():
			if not slot is Node3D:
				continue
			if not slot.has_meta("pos0"):
				slot.set_meta("pos0", slot.position)
			var p0: Vector3 = slot.get_meta("pos0")
			# formacao: quanto menor o sprite, mais perto do centro (os dois lados se aproximam)
			slot.position = Vector3(centro_x + (p0.x - centro_x) * (0.55 + 0.45 * f), p0.y, p0.z)
			for filho in slot.get_children():
				if not filho is Node3D:
					continue
				if not filho.has_meta("esc0"):
					filho.set_meta("esc0", filho.scale)
					filho.set_meta("y0", filho.position.y)
				filho.scale = (filho.get_meta("esc0") as Vector3) * f
				filho.position.y = float(filho.get_meta("y0")) * f
	if animador:
		animador.casa = {}
		animador.escala = f
	if aviso_escala == null:
		aviso_escala = _texto(raiz, "", Vector2(get_viewport().get_visible_rect().size.x - 260, 8), f_negrito, 22, Color(1, 0.95, 0.8), true)
		_contorno(aviso_escala, 6)
	aviso_escala.text = "Escala %d%%  (E)" % int(round(f * 100))
	aviso_escala.modulate.a = 1.0

func _lista_atual() -> Array:
	match modo:
		"pergaminhos":
			return pergaminhos
		"itens":
			return bolsa
	return acoes

# troca o conteudo do mesmo pergaminho: a tinta antiga some e a nova e escrita de novo
func _trocar_modo(novo: String) -> void:
	if novo != "acoes":
		sel_antes = sel
	modo = novo
	rolagem = 0
	_desenhar_linhas(true)
	match modo:
		"pergaminhos":
			sub_menu.text = "Pergaminhos  ·  Esc volta"
		"itens":
			sub_menu.text = "Bolsa  ·  Esc volta"
		_:
			sub_menu.text = classes.get(herois[ativo].id, "")
	for k in itens_sec.size():
		(itens_sec[k] as Label).modulate.a = 0.35 if modo != "acoes" else 1.0
	_selecionar(0 if modo != "acoes" else sel_antes)

# confirmar: so um carimbo visual na linha (as regras ficam no sistema de batalha)
func _carimbo_linha() -> void:
	var n := _lista_atual().size()
	# menu recolhido (turno do inimigo) ou ainda montando: nada para carimbar
	var i := sel - rolagem if sel < n else sel - n
	var lista: Array = itens_menu if sel < n else itens_sec
	if i < 0 or i >= lista.size():
		return
	var l: Label = lista[i]
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(1.12, 1.12)
	create_tween().tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)

# ---------------------------------------------------------------- cartoes dos herois
func _montar_cartoes() -> void:
	var w := 410.0
	var h := 166.0
	var gap := 14.0
	var tela := get_viewport().get_visible_rect().size
	var x0 := tela.x - 3 * (w + gap) - 6
	var y0 := tela.y - h - 12
	for i in herois.size():
		var hd: Dictionary = herois[i]
		var c := Control.new()
		cartoes_y = y0
		c.position = Vector2(x0 + i * (w + gap), y0 - (14 if i == ativo else 0))
		c.size = Vector2(w, h)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(c)
		_papel(_img(c, _tex("painel_card"), Vector2.ZERO, Vector2(w, h)))
		var ret := _retrato(c, _rosto(hd.id), Vector2(74, 78), 52)
		_texto(c, hd.nome, Vector2(140, 6), f_nome, 34, TINTA)
		var lbl_hp := _texto(c, "HP", Vector2(142, 46), f_negrito, 19, VERDE_HP)
		_texto(c, "PA", Vector2(142, 74), f_negrito, 19, AZUL_PA)
		var bw := w - 290
		var fundo_hp := _img(c, _tex("barra_verde"), Vector2(178, 50), Vector2(bw, 20))
		fundo_hp.modulate = Color(0.2, 0.16, 0.12, 0.25)
		var lavado := _img(c, _tex("barra_vermelha"), Vector2(178, 50), Vector2(bw, 20))
		var m_lav := _revelar(lavado, float(hd.hp) / hd.hp_max)
		m_lav.set_shader_parameter("lavado", Color(1, 1, 1, 0.0))
		var hp := _img(c, _tex("barra_verde"), Vector2(178, 50), Vector2(bw, 20))
		var m_hp := _revelar(hp, float(hd.hp) / hd.hp_max)
		var fundo_pa := _img(c, _tex("barra_azul"), Vector2(178, 78), Vector2(bw, 20))
		fundo_pa.modulate = Color(0.2, 0.16, 0.12, 0.25)
		var pa := _img(c, _tex("barra_azul"), Vector2(178, 78), Vector2(bw, 20))
		var m_pa := _revelar(pa, hd.pa / 100.0)
		var n_hp := _num_barra(_texto(c, str(hd.hp), Vector2(178, 46), f_negrito, 19, Color(1, 0.98, 0.92), false, HORIZONTAL_ALIGNMENT_RIGHT, bw - 6))
		var n_pa := _num_barra(_texto(c, str(hd.pa), Vector2(178, 74), f_negrito, 19, Color(1, 0.98, 0.92), false, HORIZONTAL_ALIGNMENT_RIGHT, bw - 6))
		# terceira barra: ultimate (limite) em amarelo; brilha quando cheia
		_texto(c, "ULT", Vector2(140, 102), f_negrito, 17, Color(0.62, 0.45, 0.05))
		var fundo_ult := _img(c, _tex("barra_dourada"), Vector2(178, 106), Vector2(bw, 20))
		fundo_ult.modulate = Color(0.2, 0.16, 0.12, 0.25)
		var ult := _img(c, _tex("barra_dourada"), Vector2(178, 106), Vector2(bw, 20))
		ult.modulate = Color(1.15, 1.05, 0.55)
		var m_lim := _revelar(ult, hd.limite)
		var n_ult := _num_barra(_texto(c, "%d%%" % int(hd.limite * 100), Vector2(178, 102), f_negrito, 19, Color(1, 0.98, 0.92), false, HORIZONTAL_ALIGNMENT_RIGHT, bw - 6))
		if hd.limite >= 1.0:
			m_lim.set_shader_parameter("brilho", 0.45)
			n_ult.text = "MÁX"
		# rolo dourado atras dos marcadores especiais (sangue, veneno, surto), enche junto com a ULT
		_img(c, _tex("limite_vazio"), Vector2(140, 126), Vector2(w - 210, 30)).modulate = Color(1, 1, 1, 0.95)
		var rolo := _img(c, _tex("limite_cheio"), Vector2(140, 126), Vector2(w - 210, 30))
		var m_rolo := _revelar(rolo, hd.limite)
		if hd.limite >= 1.0:
			m_rolo.set_shader_parameter("brilho", 0.35)
		# icone exclusivo: vazio por baixo, cheio revelado de baixo para cima
		var ic := Control.new()
		ic.position = Vector2(w - 78, -30)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ic)
		var vazio_tex := _tex(hd.icone + ("_vazia" if hd.icone == "adaga" else "_vazio"))
		var cheio_tex := _tex(hd.icone + ("_cheia" if hd.icone == "adaga" else "_cheio"))
		var v := _img_aspecto(ic, vazio_tex, Vector2.ZERO, 120)
		v.modulate = Color(0.93, 0.87, 0.74, 0.95)
		var ch := _img_aspecto(ic, cheio_tex, Vector2.ZERO, 120)
		# icones mais largos (cajado) nao podem passar da borda do card / da tela
		var sobra := ic.position.x + v.size.x - (w - 4)
		if sobra > 0.0:
			ic.position.x -= sobra
		var faixa := _faixa_opaca(cheio_tex)
		var m_ic := _revelar(ch, _carga_no_icone(_carga(hd), faixa), true)
		if _carga(hd) >= 1.0:
			m_ic.set_shader_parameter("brilho", 0.35)
		var extra: Control = _marcador_especial(c, hd, w)
		cartoes.append({"no": c, "faixa": faixa, "m_hp": m_hp, "m_lav": m_lav, "m_pa": m_pa, "m_lim": m_lim, "m_rolo": m_rolo, "hp_rect": hp, "lbl_hp": lbl_hp, "ferido": false, "pulso": null, "n_ult": n_ult, "m_ic": m_ic, "n_hp": n_hp, "n_pa": n_pa, "retrato": ret, "icone": ic, "extra": extra})
		_estado_vida(i, true)

# carga 0..1 da habilidade exclusiva (independente do Limite)
func _carga(hd: Dictionary) -> float:
	if hd.icone == "adaga":
		return clampf(float(hd.especial) / 5.0, 0.0, 1.0)   # acumulos de veneno de 5
	return clampf(float(hd.especial), 0.0, 1.0)

# linhas onde a pintura do icone comeca e termina (ignora a margem transparente)
func _faixa_opaca(tex: Texture2D) -> Vector2:
	var img := tex.get_image()
	if img == null:
		return Vector2(0.0, 1.0)
	if img.is_compressed():
		img.decompress()
	var h := img.get_height()
	var wi := img.get_width()
	var topo := 0
	var base := h - 1
	var achou := false
	for y in h:
		for x in range(0, wi, 2):
			if img.get_pixel(x, y).a > 0.15:
				if not achou:
					topo = y
					achou = true
				base = y
				break
	return Vector2(float(topo) / h, float(base + 1) / h)

# converte a carga para o valor do shader (vertical, de baixo para cima)
func _carga_no_icone(v: float, faixa: Vector2) -> float:
	if v <= 0.001:
		return 0.0
	if v >= 0.999:
		return 1.0
	return (1.0 - faixa.y) + v * (faixa.y - faixa.x)

func _marcador_especial(c: Control, hd: Dictionary, w: float) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(box)
	match hd.icone:
		"adaga":
			# 5 bolinhas de veneno: acesas = acumulos no alvo
			for k in 5:
				var p := Panel.new()
				var sb := StyleBoxFlat.new()
				sb.set_corner_radius_all(8)
				sb.bg_color = Color(0.45, 0.85, 0.2) if k < int(hd.especial) else Color(0.25, 0.2, 0.15, 0.35)
				sb.border_color = TINTA
				sb.set_border_width_all(1)
				p.add_theme_stylebox_override("panel", sb)
				p.set_meta("sb", sb)
				p.position = Vector2(w - 150 + k * 16, 138)
				p.size = Vector2(12, 12)
				p.mouse_filter = Control.MOUSE_FILTER_IGNORE
				box.add_child(p)
		"cajado":
			_texto(box, "Surto %d%%" % int(hd.especial * 100), Vector2(w - 198, 132), f_negrito, 16, Color(0.45, 0.2, 0.62), false, HORIZONTAL_ALIGNMENT_RIGHT, 120)
		"machado":
			_texto(box, "Sangue +%d%%" % int(hd.especial * 100), Vector2(w - 198, 132), f_negrito, 16, Color(0.62, 0.15, 0.12), false, HORIZONTAL_ALIGNMENT_RIGHT, 120)
	return box

# ---------------------------------------------------------------- inimigos (seguem o 3D)
func _montar_inimigos() -> void:
	var grupo := get_node_or_null(caminho_inimigos)
	if grupo == null:
		return
	var letras := ["A", "B", "C", "D", "E", "F"]
	var k := 0
	for slot in grupo.get_children():
		if not slot is Node3D:
			continue
		var b := Control.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(b)
		# trilho escuro inclinado + barra pintada; letra numa etiqueta inclinada (vermelha; dourada no alvo)
		_para(b, -70, 1, 140, 14, 6, Color(PRETO_HUD, 0.7))
		var bar := _img(b, _tex("barra_vermelha"), Vector2(-68, 1), Vector2(140, 14))
		var hp := randf_range(0.4, 1.0)
		var m := _revelar(bar, hp)
		var etiqueta := _para(b, -108, -9, 30, 30, 8, VERM_HUD)
		var letra: String = letras[k] if k < letras.size() else "?"
		var l_letra := _rotulo(b, letra, Vector2(-103, -12), f_negrito, 24, CREME, 0, HORIZONTAL_ALIGNMENT_CENTER, 28)
		var m_br: ShaderMaterial = null
		if k == 0:   # quem tem Break: tira dourada fina
			var br := _img(b, _tex("barra_dourada"), Vector2(-70, 18), Vector2(140, 9))
			m_br = _revelar(br, 0.6)
		var nome := "Inimigo"
		if slot.get_child_count() > 0:
			nome = String(slot.get_child(0).name)
		inimigos.append({"no3d": slot, "barra": b, "m": m, "m_br": m_br, "hp": hp, "letra": letra, "nome": _nome_bonito(nome), "etiqueta": etiqueta, "l_letra": l_letra})
		inimigos[inimigos.size() - 1]["cabeca"] = _tex("cristal_ficha")   # sem sprite (cristais da Geoda): icone de cristal
		# retrato do inimigo na linha do tempo: primeiro quadro do idle
		var spr: AnimatedSprite3D = null
		if slot.get_child_count() > 0:
			spr = slot.get_child(0) as AnimatedSprite3D
		_por_retrato(inimigos[inimigos.size() - 1], spr)
		# Matriarca: a metade organica e um alvo proprio no mesmo corpo (mesmo retrato, sem ficha propria
		# na linha do tempo); slot sem ninguem (crias que ainda nao chegaram): barra escondida
		if slot.get_child_count() > 0 and String(slot.get_child(0).name).begins_with("Metade") and inimigos.size() > 1:
			inimigos[inimigos.size() - 1]["parte"] = true
			inimigos[inimigos.size() - 1]["cabeca"] = inimigos[0].cabeca
		if slot.get_child_count() == 0:
			b.visible = false
			inimigos[inimigos.size() - 1]["vazio"] = true
		k += 1
	# linha do tempo: so ficam as fichas dos inimigos que existem nesta batalha
	var usadas := []
	for e in inimigos:
		if not e.get("parte", false) and not e.get("vazio", false):
			usadas.append(e.letra)
	for f in linha_tempo:
		if f.has_meta("retrato"):
			var r: TextureRect = f.get_meta("retrato")
			f.visible = usadas.has(String(r.get_meta("letra")))
			if f.visible and r.texture == null:
				r.texture = _tex("cristal_ficha")
				r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	nome_alvo = _criar_info()
	if info_todos:
		for e in inimigos:
			e.info = _criar_info_compacta(e.barra, e.nome, e)
		nome_alvo.visible = false
	_painel_chefe()
	_painel_rei()
	_mudar_alvo(0)

# nome + marcas de fraqueza flutuando sobre um inimigo
func _criar_info() -> Control:
	var info := Control.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(info)
	_contorno(_texto(info, "", Vector2(-220, -82), f_nome, 36, Color(0.98, 0.94, 0.86), true, HORIZONTAL_ALIGNMENT_CENTER, 440))
	for j in 3:   # fraquezas: 1 descoberta (mancha dourada) e 2 "?"
		if j == 0:
			_img(info, _tex("barra_dourada"), Vector2(-66, -30), Vector2(36, 30))
		else:
			_contorno(_texto(info, "?", Vector2(-62 + j * 44, -40), f_negrito, 34, Color(0.97, 0.92, 0.82), true))
	return info

# versao compacta presa na barra de vida: nome em cima, fraquezas a direita
func _criar_info_compacta(barra: Control, nome: String, e := {}) -> Control:
	var info := Control.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(info)
	_contorno(_texto(info, nome, Vector2(-72, -30), f_nome, 22, Color(0.98, 0.94, 0.86), true, HORIZONTAL_ALIGNMENT_LEFT, 320), 7)
	# classe (escudo) e fraquezas (losangos): icone quando descoberto, "?" enquanto nao
	var slots := Control.new()
	slots.name = "slots"
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(slots)
	_montar_slots(slots, e)
	return info

# ---------------------------------------------------------------- classe, fraquezas e status dos inimigos
# icones em res://assets/interface/hud/status|elemento|classe/<id>.png (provisorios; trocar pelos pintados
# com o mesmo nome). Classe e fraqueza: "?" ate serem descobertas (manual de combate, 26/12).
const TAM_SLOT := 30.0
const TAM_STATUS := 38.0
# status que duram ate algo tirar (nao tem contagem de turnos): so o icone
const STATUS_SEM_NUMERO := ["regeneracao"]
func _icone(pasta: String, id: String) -> Texture2D:
	var cam := H + pasta + "/" + id + ".png"
	return load(cam) if ResourceLoader.exists(cam) else null

func _slot(pai: Control, x: float, pasta: String, id: String) -> void:
	var tex: Texture2D = _icone(pasta, id) if id != "?" else null
	if tex:
		_img(pai, tex, Vector2(x, -9), Vector2(TAM_SLOT, TAM_SLOT))
	else:
		_contorno(_texto(pai, "?", Vector2(x + 6, -10), f_negrito, 22, Color(0.97, 0.92, 0.82), true), 6)

func _montar_slots(slots: Control, e: Dictionary) -> void:
	for f in slots.get_children():
		f.queue_free()
	var x := 78.0
	_slot(slots, x, "classe", String(e.get("classe", "?")))
	x += TAM_SLOT + 4
	for fz in e.get("fraquezas", ["?", "?"]):
		_slot(slots, x, "elemento", String(fz))
		x += TAM_SLOT + 2

func _atualizar_slots(k: int) -> void:
	var e: Dictionary = inimigos[k]
	if e.has("info") and is_instance_valid(e.info):
		var sl = e.info.get_node_or_null("slots")
		if sl:
			_montar_slots(sl, e)

## revela a classe do inimigo (ex.: "ladino"); "?" volta a esconder
func revelar_classe(k: int, classe: String) -> void:
	if k < 0 or k >= inimigos.size():
		return
	inimigos[k].classe = classe
	_atualizar_slots(k)

## define as fraquezas de elemento: lista com o id de cada descoberta ou "?" (ex.: ["fogo", "?"])
func definir_fraquezas(k: int, lista: Array) -> void:
	if k < 0 or k >= inimigos.size():
		return
	inimigos[k].fraquezas = lista
	_atualizar_slots(k)

## status no inimigo: id = veneno, queimadura, congelamento, paralisia, silencio, hipnose, lentidao,
## protecao, aceleracao. valor = acumulos (Veneno) ou turnos restantes (os outros). 0 tira o status.
func status_inimigo(k: int, id: String, valor: int) -> void:
	if k < 0 or k >= inimigos.size():
		return
	var e: Dictionary = inimigos[k]
	if not e.has("status"):
		e.status = {}
	var novo: bool = not e.status.has(id) and valor > 0
	if valor <= 0:
		e.status.erase(id)
	else:
		e.status[id] = valor
	_montar_status(k, id if novo else "")

func _montar_status(k: int, destaque := "") -> void:
	var e: Dictionary = inimigos[k]
	var linha = e.barra.get_node_or_null("status")
	if linha == null:
		linha = Control.new()
		linha.name = "status"
		linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
		e.barra.add_child(linha)
	for f in linha.get_children():
		f.queue_free()
	# logo abaixo da barra (e da tira de Break, quando tem)
	linha.position = Vector2(-70, 30 if e.get("m_br") != null else 18)
	var x := 0.0
	for id in e.status:
		var tex := _icone("status", id)
		var ic := _img(linha, tex if tex else _tex("barra_dourada"), Vector2(x, 0), Vector2(TAM_STATUS, TAM_STATUS))
		var n: int = e.status[id]
		var cor := Color(0.62, 1.0, 0.4) if id == "veneno" else Color(0.98, 0.94, 0.86)
		if not id in STATUS_SEM_NUMERO:
			_rotulo(linha, str(n), Vector2(x + TAM_STATUS - 12, TAM_STATUS - 20), f_negrito, 20, cor, 5)
		if id == destaque:
			# status novo: entra grande e assenta
			ic.pivot_offset = Vector2(TAM_STATUS, TAM_STATUS) * 0.5
			ic.scale = Vector2(1.8, 1.8)
			var tw := ic.create_tween()
			tw.tween_property(ic, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		x += TAM_STATUS + 6.0

# acha a cabeca do sprite e devolve um recorte quadrado centrado no rosto.
# A cabeca e a primeira faixa larga de pintura (ignora pontas finas de cajado, lanca, coral);
# o centro e a mediana do maior trecho opaco de cada linha dessa faixa.
func _recorte_cabeca(t: Texture2D) -> Rect2:
	var s := t.get_size()
	var padrao := Rect2(s.x * 0.22, s.y * 0.14, s.x * 0.56, s.x * 0.56)
	var img: Image = null
	if t is AtlasTexture:
		# a folha pode estar comprimida: descomprime a folha inteira e recorta o quadro
		var at := t as AtlasTexture
		var folha := at.atlas.get_image()
		if folha == null:
			return padrao
		if folha.is_compressed():
			folha.decompress()
		img = folha.get_region(Rect2i(at.region))
	else:
		img = t.get_image()
		if img and img.is_compressed():
			img.decompress()
	if img == null:
		return padrao
	var w := img.get_width()
	var h := img.get_height()
	var topo := -1
	var base_y := 0
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.3:
				if topo < 0:
					topo = y
				base_y = y
				break
	if topo < 0:
		return padrao
	var alt := float(base_y - topo + 1)
	var min_trecho := maxi(3, int(w * 0.12))
	var cab := -1
	var centros: Array[float] = []
	for y in range(topo, base_y):
		var melhor_ini := -1
		var melhor_fim := -1
		var ini := -1
		for x in w + 1:
			var opaco: bool = x < w and img.get_pixel(x, y).a > 0.3
			if opaco and ini < 0:
				ini = x
			elif not opaco and ini >= 0:
				if x - ini > melhor_fim - melhor_ini:
					melhor_ini = ini
					melhor_fim = x
				ini = -1
		if melhor_ini < 0 or melhor_fim - melhor_ini < min_trecho:
			continue
		if cab < 0:
			cab = y
		if y > cab + alt * 0.12:
			break
		centros.append((melhor_ini + melhor_fim - 1) * 0.5)
	if cab < 0 or centros.is_empty():
		return padrao
	centros.sort()
	var cx: float = centros[centros.size() / 2]
	var lado := clampf(alt * 0.38, 12.0, float(mini(w, h)))
	var x0 := clampf(cx - lado * 0.5, 0.0, w - lado)
	var y0 := clampf(cab - lado * 0.12, 0.0, h - lado)
	return Rect2(x0, y0, lado, lado)

# Chefe de duas partes (Matriarca: metade cristalina + metade organica): HUD especial no topo, embaixo
# da linha do tempo. Moldura com o nome dela e as duas barras lado a lado: A, a cristalina (roxa, com a
# tira dourada de Break), e B, a organica (cor de carne). Para derrotar ela, as duas tem que zerar.
var painel_chefe: Control
func _painel_chefe() -> void:
	var ka := -1
	var kb := -1
	for i in inimigos.size():
		if inimigos[i].get("parte", false):
			kb = i
	if kb < 0:
		return
	ka = 0
	var ea: Dictionary = inimigos[ka]
	var eb: Dictionary = inimigos[kb]
	painel_chefe = Control.new()
	painel_chefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(painel_chefe)
	var cx := 640.0
	painel_chefe.position = Vector2(cx, 172)
	painel_chefe.scale = Vector2(0.6, 0.6)   # compacta: nao pode competir com a cena
	# moldura escura inclinada com fio roxo, como as faixas da HUD
	# moldura pintada a pincel, como a linha do tempo: sombra roxa deslocada + bloco escuro
	painel_sombra = _bloco(painel_chefe, -410, -70, 820, 104, 22, Color(0.62, 0.35, 0.95), 1)
	_bloco(painel_chefe, -420, -78, 820, 104, 22, Color(PRETO_HUD, 0.92), 1)
	_contorno(_texto(painel_chefe, "MATRIARCA CRISTALINA", Vector2(-400, -74), f_nome, 30, Color(0.95, 0.88, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER, 810), 7)
	# divisor entre as metades
	_para(painel_chefe, 40, -32, 5, 58, 8, Color(0.62, 0.35, 0.95, 0.9))
	for par in [[ea, Vector2(-215, 0), "Metade Cristalina", Color(0.72, 0.5, 1.25)], [eb, Vector2(240, 0), "Metade Orgânica", Color(1.05, 0.62, 0.55)]]:
		var e: Dictionary = par[0]
		var b: Control = e.barra
		b.get_parent().remove_child(b)
		painel_chefe.add_child(b)
		b.position = par[1]
		b.scale = Vector2(1.35, 1.35)
		b.visible = true
		e["fixa"] = true
		# a tinta da barra na cor da metade
		for f in b.get_children():
			if f is TextureRect and (f as TextureRect).size.x >= 139.0 and (f as TextureRect).position.y < 10.0:   # a vida, nao a tira de Break
				(f as TextureRect).modulate = par[3]
		e.nome = par[2]
		if e.get("info") and is_instance_valid(e.info):
			e.info.queue_free()
		e.info = _criar_info_compacta(b, e.nome, e)
	# a marca no chao embaixo dela nao precisa mais de barra solta

# FURIA (fase 2) nos paineis de chefe (Matriarca e Rei): a sombra pintada da moldura fica mais agressiva,
# pulsa forte e "respira" maior, puxando para a cor quente da furia; volta ao normal fora da furia.
var painel_sombra: Control
var _furia_t := 0.0
func _furia_painel(delta: float) -> void:
	if painel_sombra == null or not is_instance_valid(painel_sombra) or inimigos.is_empty():
		return
	var spr: AnimatedSprite3D = null
	for f in (inimigos[painel_k].no3d as Node3D).get_children():
		if f is AnimatedSprite3D:
			spr = f
	var furioso: bool = spr != null and spr.get_meta("furioso", false)
	if furioso:
		_furia_t += delta
		var b := pow(maxf(0.0, sin(_furia_t * 5.0)), 2.0)
		painel_sombra.modulate = Color(1.2 + 0.8 * b, 0.9 + 0.2 * b, 0.85, 1.0)
		painel_sombra.scale = Vector2.ONE * (1.0 + 0.025 * b)
		painel_sombra.pivot_offset = Vector2(0, -20)
	else:
		_furia_t = 0.0
		painel_sombra.modulate = painel_sombra.modulate.lerp(Color.WHITE, delta * 5.0)
		painel_sombra.scale = painel_sombra.scale.lerp(Vector2.ONE, delta * 5.0)

# Rei Tritao: HUD especial de chefe no topo, centralizada com ele (como a da Matriarca), pintada em dourado e
# azul-mar. A coroa (da arte dele) sobre o nome, o subtitulo, o emblema do pergaminho cravado no peito (da
# arte dele: pulsa com a cura ativa, apaga com a cura bloqueada), a barra de vida larga e a de Break embaixo
# com CORRENTES e um CADEADO dourados por cima: o Break so desce enquanto a Balada da Perola bloqueia a cura;
# com a Balada as correntes quebram e a barra fica livre; quando a cura volta, elas se fecham de novo.
var painel_k := 0
var rei_ui := {}
func _painel_rei() -> void:
	var k := -1
	for i in inimigos.size():
		if String(inimigos[i].nome) == "Rei Tritão":
			k = i
	if k < 0 or (painel_chefe and is_instance_valid(painel_chefe)):
		return
	var e: Dictionary = inimigos[k]
	painel_k = k
	painel_chefe = Control.new()
	painel_chefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(painel_chefe)
	painel_chefe.position = Vector2(640, 190)
	painel_chefe.scale = Vector2(0.6, 0.6)
	# moldura pintada a pincel: sombra dourada deslocada, fio azul-mar e o bloco escuro
	painel_sombra = _bloco(painel_chefe, -410, -70, 820, 150, 22, Color(0.95, 0.72, 0.25), 1)
	_bloco(painel_chefe, -416, -75, 820, 150, 22, Color(0.2, 0.55, 0.8, 0.9), 1)
	_bloco(painel_chefe, -420, -78, 820, 150, 22, Color(PRETO_HUD, 0.93), 1)
	# a coroa dele sobre o nome
	var coroa := _img(painel_chefe, _tex("rei_coroa"), Vector2(-62, -132), Vector2(124, 74))
	_contorno(_texto(painel_chefe, "REI TRITÃO", Vector2(-380, -70), f_nome, 32, Color(1.0, 0.9, 0.62), true, HORIZONTAL_ALIGNMENT_CENTER, 810), 7)
	_contorno(_texto(painel_chefe, "Senhor das Marés", Vector2(-380, -36), f_italico, 20, Color(0.62, 0.86, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER, 810), 5)
	# emblema: o pergaminho cravado no peito, a esquerda
	var emb := _img(painel_chefe, _tex("rei_pergaminho"), Vector2(-418, -86), Vector2(132, 132))
	emb.pivot_offset = Vector2(66, 66)
	# a barra dele vai para o painel, maior
	var b: Control = e.barra
	b.get_parent().remove_child(b)
	painel_chefe.add_child(b)
	b.position = Vector2(40, 14)
	b.scale = Vector2(2.3, 2.3)
	b.visible = true
	e["fixa"] = true
	if e.get("info") and is_instance_valid(e.info):
		e.info.queue_free()
		e.erase("info")
	# correntes e cadeado por cima da tira de Break (na barra: Break em (-70,18) 140x9)
	var corr := Control.new()
	corr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(corr)
	# a corrente inteira atravessando a tira de Break, o cadeado no meio (artes pintadas)
	var cadeia := _img(corr, _tex("rei_corrente"), Vector2(-78, 15), Vector2(156, 15))
	cadeia.pivot_offset = Vector2(78, 7.5)
	var cad := _img(corr, _tex("rei_cadeado"), Vector2(-9, 7), Vector2(18, 25))
	cad.pivot_offset = Vector2(9, 12.5)
	rei_ui = {"k": k, "emb": emb, "corr": corr, "cadeia": cadeia, "cad": cad, "travado": true, "t": 0.0}

func _atualizar_painel_rei(delta: float) -> void:
	var u := rei_ui
	var e: Dictionary = inimigos[u.k]
	u.t = float(u.t) + delta
	var st: Dictionary = e.get("status", {})
	var bloqueada := st.has("cura_bloqueada")
	var curando := st.has("regeneracao")
	var emb: TextureRect = u.emb
	if bloqueada:
		emb.modulate = emb.modulate.lerp(Color(0.42, 0.42, 0.5, 0.9), delta * 6.0)
		emb.scale = Vector2.ONE
	elif curando:
		var p := 0.5 + 0.5 * sin(float(u.t) * 4.0)
		emb.modulate = Color(1.0 + 0.35 * p, 1.0 + 0.22 * p, 0.9 + 0.1 * p)
		emb.scale = Vector2.ONE * (1.0 + 0.04 * p)
	else:
		emb.modulate = emb.modulate.lerp(Color.WHITE, delta * 6.0)
		emb.scale = Vector2.ONE
	var deve_travar := not bloqueada
	if deve_travar != bool(u.travado):
		u.travado = deve_travar
		if deve_travar:
			_correntes_fecham()
		else:
			_correntes_quebram()

func _correntes_quebram() -> void:
	var u := rei_ui
	var corr: Control = u.corr
	var cadeia: TextureRect = u.cadeia
	var cad: TextureRect = u.cad
	# a corrente some num estalo e no lugar dela os elos quebrados voam para os lados, girando
	var tw := create_tween().set_parallel()
	tw.tween_property(cadeia, "scale", Vector2(1.08, 1.3), 0.06)
	tw.tween_property(cadeia, "modulate:a", 0.0, 0.12).set_delay(0.04)
	for i in 4:
		var e := _img(corr, _tex("rei_elo_quebrado_%d" % (i + 1)), Vector2(-66 + i * 36.0, 12), Vector2(22, 19))
		e.pivot_offset = Vector2(11, 9.5)
		var lado := -1.0 if i < 2 else 1.0
		var alvo := e.position + Vector2(lado * randf_range(10, 26), randf_range(-18, 10))
		tw.tween_property(e, "position", alvo, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(e, "rotation", lado * randf_range(0.8, 2.2), 0.5)
		tw.tween_property(e, "modulate:a", 0.0, 0.35).set_delay(0.25)
		tw.chain().tween_callback(e.queue_free)
	tw.tween_property(cad, "scale", Vector2(1.7, 1.7), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cad, "rotation", 0.4, 0.3)
	tw.tween_property(cad, "modulate:a", 0.0, 0.3).set_delay(0.12)
	var b: Control = inimigos[u.k].barra
	_numero(b.get_global_transform_with_canvas() * Vector2(0, -12), "Break liberado", Color(1.0, 0.85, 0.4), false, 26)

func _correntes_fecham() -> void:
	var u := rei_ui
	var cadeia: TextureRect = u.cadeia
	var cad: TextureRect = u.cad
	cadeia.scale = Vector2(0.6, 1.0)
	cadeia.modulate.a = 0.0
	cad.modulate.a = 0.0
	cad.rotation = 0.0
	cad.scale = Vector2(1.8, 1.8)
	var tw := create_tween().set_parallel()
	tw.tween_property(cadeia, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cadeia, "modulate:a", 1.0, 0.2)
	tw.tween_property(cad, "modulate:a", 1.0, 0.2).set_delay(0.22)
	tw.tween_property(cad, "scale", Vector2.ONE, 0.3).set_delay(0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# retrato da linha do tempo a partir do primeiro quadro do idle do sprite
func _por_retrato(e: Dictionary, spr: AnimatedSprite3D) -> void:
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation("idle"):
		return
	var t := spr.sprite_frames.get_frame_texture("idle", 0)
	if t == null:
		return
	var at := AtlasTexture.new()
	var base := Vector2.ZERO
	if t is AtlasTexture:
		at.atlas = (t as AtlasTexture).atlas
		base = (t as AtlasTexture).region.position
	else:
		at.atlas = t
	var rc := _recorte_cabeca(t)
	at.region = Rect2(base + rc.position, rc.size)
	for f in linha_tempo:
		if f.has_meta("retrato") and f.get_meta("retrato").get_meta("letra") == e.letra:
			var rr: TextureRect = f.get_meta("retrato")
			rr.texture = at
	e["cabeca"] = at

## Liga/desliga um alvo que entra ou sai da luta no meio dela (crias da Matriarca chegando, cristal
## quebrado ou renascendo): barra, ficha na linha do tempo e, se vier, o nome e o retrato novos.
func ativar_inimigo(no3d: Node3D, ativo: bool, spr: AnimatedSprite3D = null, nome := "") -> void:
	for e in inimigos:
		if e.no3d != no3d:
			continue
		(e.barra as Control).visible = ativo
		e["vazio"] = not ativo
		if nome != "":
			e.nome = _nome_bonito(nome)
			if e.get("info") and is_instance_valid(e.info):
				e.info.queue_free()
				e.info = _criar_info_compacta(e.barra, e.nome, e)
		if spr:
			_por_retrato(e, spr)
		for f in linha_tempo:
			if f.has_meta("retrato") and String(f.get_meta("retrato").get_meta("letra")) == e.letra and not e.get("parte", false):
				f.visible = ativo
				var r: TextureRect = f.get_meta("retrato")
				if ativo and r.texture == null:
					r.texture = _tex("cristal_ficha")

func _nome_bonito(n: String) -> String:
	# "TritaoMagaProfundezas" / "Bandido_lamina" -> nome legivel com acentos
	var t := n.replace("_", " ")
	var r := ""
	for k in t.length():
		var ch := t[k]
		if k > 0 and ch == ch.to_upper() and ch != ch.to_lower() and t[k - 1] != " ":
			r += " "
		r += ch
	var acentos := {"tritao": "Tritão", "escaramucador": "Escaramuçador", "escorpiao": "Escorpião", "lamina": "Lâmina",
		"profundezas": "das Profundezas", "mares": "das Marés", "coral": "de Coral", "organica": "Orgânica"}
	var palavras := []
	for w in r.split(" ", false):
		var lw := String(w).to_lower()
		palavras.append(acentos[lw] if acentos.has(lw) else String(w).capitalize())
	var nome := " ".join(palavras)
	if nome == "Tritão Rei":
		nome = "Rei Tritão"
	if nome.ends_with(" Cristal") and (nome.begins_with("Aranha") or nome.begins_with("Escorpião")):
		nome = nome.replace(" Cristal", " de Cristal")
	return nome

func _mudar_alvo(d: int) -> void:
	if inimigos.is_empty():
		return
	alvo = posmod(alvo + d, inimigos.size())
	# pula quem nao esta na luta (cria que ainda nao chegou, cristal quebrado)
	for _i in inimigos.size():
		if (inimigos[alvo].barra as Control).visible or inimigos[alvo].get("fixa", false):
			break
		alvo = posmod(alvo + (d if d != 0 else 1), inimigos.size())
	(nome_alvo.get_child(0) as Label).text = inimigos[alvo].nome
	for i in inimigos.size():
		var e: Dictionary = inimigos[i]
		(e.etiqueta as Polygon2D).color = OURO_HUD if i == alvo else VERM_HUD
		(e.l_letra as Label).add_theme_color_override("font_color", PRETO_HUD if i == alvo else CREME)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		# HUD do chefe de duas partes centralizada com o sprite dele (sem sair da tela)
		if painel_chefe and is_instance_valid(painel_chefe) and not inimigos.is_empty():
			var px := cam.unproject_position((inimigos[painel_k].no3d as Node3D).global_position).x
			var meia := 425.0 * painel_chefe.scale.x
			painel_chefe.position.x = clampf(px, meia + 10.0, get_viewport().get_visible_rect().size.x - meia - 10.0)
			_furia_painel(delta)
			if not rei_ui.is_empty():
				_atualizar_painel_rei(delta)
		for e in inimigos:
			if e.get("fixa", false):
				continue
			var p: Vector3 = e.no3d.global_position
			e.barra.position = cam.unproject_position(p + Vector3(0, -0.15, 0.6))
			# alvo encostado na borda da tela (cristal da Matriarca): a barra nao sai da tela
			e.barra.position.x = maxf(e.barra.position.x, 118.0)
		if not inimigos.is_empty():
			var pa: Vector3 = inimigos[alvo].no3d.global_position
			nome_alvo.position = cam.unproject_position(pa + Vector3(0, 3.2, 0))
		if info_todos:
			for i in inimigos.size():
				var e2: Dictionary = inimigos[i]
				if e2.has("info"):
					(e2.info as Control).modulate = Color(1, 0.9, 0.55, 1.0) if i == alvo else Color(1, 1, 1, 0.75)
	# fichas andam pela linha do tempo (ATB); ao chegar, carimbo e voltam
	for f in linha_tempo:
		var t: float = f.get_meta("t") + f.get_meta("vel") * delta
		if t >= 1.0:
			t = 0.0
			_carimbo(f)
		f.set_meta("t", t)
		f.position.x = lerp(tl_x0, tl_x1, t)
	# cursor balanca de leve
	if is_instance_valid(cursor):
		cursor.position.x = cursor_x0 + 18 + sin(Time.get_ticks_msec() / 220.0) * 4

func _carimbo(f: Control) -> void:
	f.scale = Vector2(1.6, 1.6)
	create_tween().tween_property(f, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- reacoes (chamadas pelo combate)
func dano_heroi(i: int, valor: int, imune := false) -> void:
	var hd: Dictionary = herois[i]
	var c: Dictionary = cartoes[i]
	if imune or valor <= 0:
		_imune(_sobre_personagem(caminho_herois, hd.id, c.no.global_position + Vector2(90, -20)))
		return
	var antes: float = float(hd.hp) / hd.hp_max
	hd.hp = clampi(hd.hp - valor, 0, hd.hp_max)
	var depois: float = float(hd.hp) / hd.hp_max
	# a tinta verde some na hora; fica uma mancha vermelha lavada que escorre devagar
	c.m_hp.set_shader_parameter("preenchido", depois)
	c.m_lav.set_shader_parameter("preenchido", antes)
	c.m_lav.set_shader_parameter("lavado", Color(1, 1, 1, 0.8))
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_method(func(v): c.m_lav.set_shader_parameter("preenchido", v), antes, depois, 0.9).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(v): c.m_lav.set_shader_parameter("lavado", Color(1, 1, 1, v)), 0.8, 0.0, 1.2)
	c.n_hp.text = str(hd.hp)
	_tremer(c.no)
	_numero(_sobre_personagem(caminho_herois, hd.id, c.no.global_position + Vector2(90, -20)), str(valor), Color(0.85, 0.12, 0.08), false)
	(c.retrato.material as ShaderMaterial).set_shader_parameter("caido", 1.0 if hd.hp <= 0 else 0.0)
	_estado_vida(i)

func cura_heroi(i: int, valor: int) -> void:
	var hd: Dictionary = herois[i]
	var c: Dictionary = cartoes[i]
	var antes: float = float(hd.hp) / hd.hp_max
	hd.hp = clampi(hd.hp + valor, 0, hd.hp_max)
	create_tween().tween_method(func(v): c.m_hp.set_shader_parameter("preenchido", v), antes, float(hd.hp) / hd.hp_max, 0.8).set_trans(Tween.TRANS_SINE)
	c.n_hp.text = str(hd.hp)
	_numero(_sobre_personagem(caminho_herois, hd.id, c.no.global_position + Vector2(90, -20)), "+" + str(valor), Color(0.45, 0.85, 0.3), false)
	_estado_vida(i)

# ---------------------------------------------------------------- heroi ferido (HP baixo)
func _estado_vida(i: int, inicial := false) -> void:
	var hd: Dictionary = herois[i]
	var c: Dictionary = cartoes[i]
	var fracao: float = float(hd.hp) / float(hd.hp_max)
	var ferido: bool = int(hd.hp) > 0 and fracao <= limiar_ferido
	if ferido == c.ferido and not inicial:
		return
	c.ferido = ferido
	# barra de HP: verde normal, vermelha pulsando quando ferido
	var rect: TextureRect = c.hp_rect
	rect.texture = _tex("barra_vermelha" if ferido else "barra_verde")
	(c.lbl_hp as Label).add_theme_color_override("font_color", NUM_FERIDO if ferido else CREME)
	if c.pulso:
		(c.pulso as Tween).kill()
		c.pulso = null
	rect.self_modulate = Color.WHITE
	if ferido:
		var tw := create_tween().set_loops()
		tw.tween_property(rect, "self_modulate", Color(1.35, 0.85, 0.8), 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(rect, "self_modulate", Color(0.85, 0.7, 0.7), 0.45).set_trans(Tween.TRANS_SINE)
		c.pulso = tw
	# retrato: expressao de ferido quando existir (por enquanto so o Caesar tem)
	(c.retrato.material as ShaderMaterial).set_shader_parameter("ferido", 1.0 if ferido else 0.0)
	# sprite 3D: entra na idle ofegante (ferido_inicio -> ferido) ou volta para a idle
	var spr: AnimatedSprite3D = _sprite_heroi(hd.id)
	if spr == null or spr.sprite_frames == null or hd.hp <= 0:
		return
	if animador and animador.ocupado:
		return   # o animador devolve o idle certo quando a acao termina
	var sf: SpriteFrames = spr.sprite_frames
	if ferido and sf.has_animation("ferido"):
		if not inicial and sf.has_animation("ferido_inicio"):
			spr.play("ferido_inicio")
			await spr.animation_finished
			if c.ferido and spr.animation == "ferido_inicio":
				spr.play("ferido")
		else:
			spr.play("ferido")
	elif not ferido and sf.has_animation("idle") and String(spr.animation).begins_with("ferido"):
		spr.play("idle")

func _sprite_heroi(id: String) -> AnimatedSprite3D:
	var g := get_node_or_null(caminho_herois)
	if g == null:
		return null
	for slot in g.get_children():
		for filho in slot.get_children():
			if filho is AnimatedSprite3D and String(filho.name).to_lower().contains(id.to_lower()):
				return filho
	return null

func dano_inimigo(k: int, valor: int, critico := false, fraco := false, imune := false) -> void:
	if k >= inimigos.size():
		return
	var e: Dictionary = inimigos[k]
	var cam := get_viewport().get_camera_3d()
	var p := Vector2(400, 400)
	if cam:
		p = cam.unproject_position(e.no3d.global_position + Vector3(0, 2.0, 0))
	for filho in e.no3d.get_children():
		if filho is AnimatedSprite3D:
			p = _sobre_personagem(caminho_inimigos, String(filho.name), p)
			break
	if imune or valor <= 0:
		_imune(p)   # dano zero (ou imunidade): aparece "Imune" e a barra nao mexe
		return
	var antes: float = e.hp
	e.hp = maxf(0.0, e.hp - valor / 400.0)
	create_tween().tween_method(func(v): e.m.set_shader_parameter("preenchido", v), antes, e.hp, 0.6)
	_numero(p, str(valor), Color(0.95, 0.92, 0.85), critico)
	if critico:
		_respingos(p, Color(0.75, 0.08, 0.06, 0.9))
		_tremer_tela()
	if fraco:
		_numero(p + Vector2(0, -52), "Fraco!", Color(0.95, 0.75, 0.25), false, 30)

# inimigo se cura (ex.: a Regeneracao do Rei Tritao): numero verde "+" e a barra sobe
func cura_inimigo(k: int, valor: int) -> void:
	if k >= inimigos.size() or valor <= 0:
		return
	var e: Dictionary = inimigos[k]
	var cam := get_viewport().get_camera_3d()
	var p := Vector2(400, 400)
	if cam:
		p = cam.unproject_position(e.no3d.global_position + Vector3(0, 2.0, 0))
	for filho in e.no3d.get_children():
		if filho is AnimatedSprite3D:
			p = _sobre_personagem(caminho_inimigos, String(filho.name), p)
			break
	var antes: float = e.hp
	e.hp = minf(1.0, e.hp + valor / 400.0)
	create_tween().tween_method(func(v): e.m.set_shader_parameter("preenchido", v), antes, e.hp, 0.8).set_trans(Tween.TRANS_SINE)
	_numero(p, "+" + str(valor), Color(0.45, 0.85, 0.3), false)

# golpe sem efeito: "Imune" em tinta azul-acinzentada e um anel que "rebate" o golpe
func _imune(p: Vector2) -> void:
	var anel := Line2D.new()
	var pts := PackedVector2Array()
	for k in 33:
		var a := TAU * k / 32.0
		pts.append(Vector2(cos(a), sin(a) * 0.8) * 46.0)
	anel.points = pts
	anel.width = 4.0
	anel.default_color = Color(0.78, 0.88, 1.0, 0.9)
	anel.position = p
	anel.scale = Vector2(0.4, 0.4)
	raiz.add_child(anel)
	var tw := create_tween().set_parallel()
	tw.tween_property(anel, "scale", Vector2(1.5, 1.5), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(anel, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(anel.queue_free)
	_numero(p, "Imune", Color(0.74, 0.84, 0.96), false, 36)

func _sobre_personagem(grupo: NodePath, chave: String, padrao: Vector2) -> Vector2:
	# posicao na tela logo acima da cabeca do sprite 3D (pelo topo do retangulo do sprite)
	var g := get_node_or_null(grupo)
	var cam := get_viewport().get_camera_3d()
	if g == null or cam == null:
		return padrao
	for slot in g.get_children():
		for filho in slot.get_children():
			if filho is AnimatedSprite3D and String(filho.name).to_lower().contains(chave.to_lower()):
				var spr := filho as AnimatedSprite3D
				var alt := 2.0
				var t: Texture2D = null
				if spr.sprite_frames:
					t = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
				if t:
					alt = t.get_size().y * spr.pixel_size * 0.5 * spr.scale.y
				return cam.unproject_position(spr.global_position + Vector3(0, -alt * 0.2, 0))
	return padrao

# numero escrito por cima da propria barra (contorno escuro para ler sobre a tinta)
func _num_barra(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.05, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l

func _contorno(l: Label, tam := 9) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.95))
	l.add_theme_constant_override("outline_size", tam)
	return l

# tremor de tela no critico (desloca a camera 3D)
func _tremer_tela(forca := 0.12, dur := 0.28) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var tw := create_tween()
	var passos := 7
	for k in passos:
		var f := forca * (1.0 - float(k) / passos)
		tw.tween_property(cam, "h_offset", randf_range(-f, f), dur / passos)
		tw.parallel().tween_property(cam, "v_offset", randf_range(-f, f) * 0.7, dur / passos)
	tw.tween_property(cam, "h_offset", 0.0, 0.05)
	tw.parallel().tween_property(cam, "v_offset", 0.0, 0.05)

# respingos de tinta que voam do numero critico
func _respingos(pos: Vector2, cor: Color) -> void:
	for k in 9:
		var r := _img(raiz, _tex("mancha_tinta_1" if k % 2 == 0 else "mancha_tinta_2"), pos, Vector2.ONE * randf_range(14, 34))
		r.pivot_offset = r.size * 0.5
		r.position -= r.size * 0.5
		r.modulate = cor
		r.rotation = randf() * TAU
		var ang := randf() * TAU
		var dist := randf_range(70, 150)
		var alvo_p := r.position + Vector2(cos(ang), sin(ang) * 0.75) * dist + Vector2(0, 25)
		var tw := create_tween()
		tw.tween_property(r, "position", alvo_p, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(r, "scale", Vector2.ONE * 0.6, 0.45)
		tw.tween_property(r, "modulate:a", 0.0, 0.5)
		tw.tween_callback(r.queue_free)

func _tremer(no: Control) -> void:
	var base := no.position
	var tw := create_tween()
	for k in 4:
		tw.tween_property(no, "position", base + Vector2(randf_range(-5, 5), randf_range(-3, 3)), 0.04)
	tw.tween_property(no, "position", base, 0.05)

func _numero(pos: Vector2, txt: String, cor: Color, critico: bool, tam := 46) -> void:
	# numero pintado: mancha de tinta atras, sobe e se dissolve
	var n := Control.new()
	n.position = pos
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(n)
	var sz := tam * (1.5 if critico else 1.0)
	var mancha := _img(n, _tex("mancha_tinta_1" if critico else "mancha_tinta_2"), Vector2(-sz * 0.8, -sz * 0.55), Vector2(sz * 1.6, sz * 1.4))
	mancha.modulate = Color(0.1, 0.05, 0.04, 0.55) if not critico else Color(1, 1, 1, 0.9)
	var l := _texto(n, txt, Vector2(-120, -sz * 0.6), f_nome, int(sz), cor, true, HORIZONTAL_ALIGNMENT_CENTER, 240)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.04))
	l.add_theme_constant_override("outline_size", 8)
	n.scale = Vector2(0.4, 0.4)
	n.rotation = randf_range(-0.12, 0.12) + (-0.18 if critico else 0.0)
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position:y", pos.y - 45, 1.6)
	tw.parallel().tween_property(n, "modulate:a", 0.0, 0.7).set_delay(1.0)
	tw.tween_callback(n.queue_free)

# dano total de uma habilidade, mostrado sobre o inimigo depois que a animacao termina
func mostrar_total(k: int, total: int) -> void:
	if k >= inimigos.size():
		return
	var e: Dictionary = inimigos[k]
	var p := Vector2(400, 400)
	for filho in (e.no3d as Node3D).get_children():
		if filho is AnimatedSprite3D:
			p = _sobre_personagem(caminho_inimigos, String(filho.name), p)
			break
	p.y -= 40
	var n := Control.new()
	n.position = p
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(n)
	var mancha := _img(n, _tex("barra_dourada"), Vector2(-120, -40), Vector2(240, 82))
	mancha.modulate = Color(1, 1, 1, 0.85)
	var rot := _texto(n, "TOTAL", Vector2(-120, -62), f_negrito, 22, Color(1, 0.93, 0.7), true, HORIZONTAL_ALIGNMENT_CENTER, 240)
	rot.add_theme_color_override("font_outline_color", Color(0.25, 0.14, 0.03))
	rot.add_theme_constant_override("outline_size", 6)
	var l := _texto(n, _milhar(total), Vector2(-160, -44), f_nome, 64, Color(1, 0.97, 0.88), true, HORIZONTAL_ALIGNMENT_CENTER, 320)
	l.add_theme_color_override("font_outline_color", Color(0.3, 0.16, 0.02))
	l.add_theme_constant_override("outline_size", 10)
	n.scale = Vector2(0.3, 0.3)
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector2(1.1, 1.1), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(1.4)
	tw.tween_property(n, "position:y", p.y - 30, 0.6)
	tw.parallel().tween_property(n, "modulate:a", 0.0, 0.6)
	tw.tween_callback(n.queue_free)

# dano total que um heroi levou de um golpe em varios hits (ex.: o Maremoto), sobre ele, depois do ultimo hit
func mostrar_total_heroi(i: int, total: int) -> void:
	if i < 0 or i >= herois.size():
		return
	var hd: Dictionary = herois[i]
	var c: Dictionary = cartoes[i]
	var p := _sobre_personagem(caminho_herois, hd.id, c.no.global_position + Vector2(90, -20))
	p.y -= 70
	var n := Control.new()
	n.position = p
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(n)
	var mancha := _img(n, _tex("mancha_tinta_1"), Vector2(-110, -50), Vector2(220, 96))
	mancha.modulate = Color(0.55, 0.06, 0.04, 0.9)
	var rot := _texto(n, "TOTAL", Vector2(-120, -62), f_negrito, 22, Color(1, 0.85, 0.8), true, HORIZONTAL_ALIGNMENT_CENTER, 240)
	rot.add_theme_color_override("font_outline_color", Color(0.25, 0.03, 0.02))
	rot.add_theme_constant_override("outline_size", 6)
	var l := _texto(n, _milhar(total), Vector2(-160, -44), f_nome, 60, Color(1, 0.9, 0.86), true, HORIZONTAL_ALIGNMENT_CENTER, 320)
	l.add_theme_color_override("font_outline_color", Color(0.35, 0.03, 0.02))
	l.add_theme_constant_override("outline_size", 10)
	n.scale = Vector2(0.3, 0.3)
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector2(1.1, 1.1), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(1.4)
	tw.tween_property(n, "position:y", p.y - 30, 0.6)
	tw.parallel().tween_property(n, "modulate:a", 0.0, 0.6)
	tw.tween_callback(n.queue_free)

func _milhar(v: int) -> String:
	var t := str(v)
	var r := ""
	for i in t.length():
		if i > 0 and (t.length() - i) % 3 == 0:
			r += "."
		r += t[i]
	return r

# ---------------------------------------------------------------- demonstracao
func _demo() -> void:
	var passo := 0
	while is_inside_tree():
		await get_tree().create_timer(1.6 if passo == 0 else 2.2).timeout
		if animador and animador.ocupado:
			continue
		match passo % 5:
			0: dano_heroi(1, 58)
			1:
				dano_inimigo(0, 142, false, true)
				if passo == 1:
					dano_heroi(2, 140)   # Guinaven cai para 70/300 (23%): fica ferida
			2: dano_inimigo(2, 233, true)
			3: cura_heroi(1, 40)
			4: dano_inimigo(1, 0)   # dano zero: aparece "Imune"
		# a adaga do Caesar enche com os acumulos de veneno (0 a 5); o limite sobe a parte
		var c: Dictionary = cartoes[1]
		var hc: Dictionary = herois[1]
		hc.especial = fmod(float(hc.especial) + 1.0, 6.0)
		c.m_ic.set_shader_parameter("preenchido", _carga_no_icone(_carga(hc), c.faixa))
		c.m_ic.set_shader_parameter("brilho", 0.35 if hc.especial >= 5.0 else 0.0)
		var k := 0
		for p in (c.extra as Control).get_children():
			if p.has_meta("sb"):
				(p.get_meta("sb") as StyleBoxFlat).bg_color = Color(0.45, 0.85, 0.2) if k < int(hc.especial) else Color(1, 1, 1, 0.12)
				k += 1
		hc.limite = fmod(float(hc.limite) + 0.12, 1.05)
		c.m_lim.set_shader_parameter("preenchido", minf(hc.limite, 1.0))
		c.m_lim.set_shader_parameter("brilho", 0.45 if hc.limite >= 1.0 else 0.0)
		c.m_rolo.set_shader_parameter("preenchido", minf(hc.limite, 1.0))
		c.m_rolo.set_shader_parameter("brilho", 0.35 if hc.limite >= 1.0 else 0.0)
		(c.n_ult as Label).text = "MÁX" if hc.limite >= 1.0 else "%d%%" % int(hc.limite * 100)
		passo += 1

# ================================================================ painel estilo Metaphor (Ideia 2)
# Vez do heroi: faixa grande do heroi da vez no alto a direita, acoes abrindo logo abaixo em degraus,
# os outros dois herois em faixas reduzidas e meio transparentes. Turno do inimigo: os 3 em cards iguais.
const PRETO_HUD := Color(0.063, 0.051, 0.059)
const CREME := Color(0.933, 0.894, 0.808)
const OURO_HUD := Color(0.87, 0.70, 0.29)
const VERM_HUD := Color(0.77, 0.15, 0.16)
const NUM_FERIDO := Color(0.94, 0.43, 0.39)
const NUM_PA := Color(0.63, 0.80, 1.0)
const COR_HEROI := {
	"caesar": Color(0.588, 0.839, 0.141),
	"guinaven": Color(0.62, 0.376, 0.91),
	"lucratis": Color(0.408, 0.753, 0.965),
	"mikalel": Color(0.91, 0.635, 0.204),
}
var sh_olhos: Shader = preload("res://shaders/hud_olhos.gdshader")
var painel: Control
var estado_painel := "heroi"   # "heroi" (vez de um heroi) ou "inimigo" (inimigo agindo)
var fundos_menu := []

func _cor(id: String) -> Color:
	return COR_HEROI.get(id, CREME)

func _dx() -> float:
	# o layout foi desenhado em 1920 de largura; tudo fica ancorado na direita da tela
	return get_viewport().get_visible_rect().size.x - 1920.0

func _para(pai: Node, x: float, y: float, w: float, h: float, inc: float, cor: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2(x + inc, y), Vector2(x + w + inc, y), Vector2(x + w, y + h), Vector2(x, y + h)])
	p.color = cor
	pai.add_child(p)
	return p

func _contorno_para(pai: Node, x: float, y: float, w: float, h: float, inc: float, cor: Color, largura: float) -> Line2D:
	var l := Line2D.new()
	l.points = PackedVector2Array([Vector2(x + inc, y), Vector2(x + w + inc, y), Vector2(x + w, y + h), Vector2(x, y + h)])
	l.closed = true
	l.width = largura
	l.default_color = cor
	l.joint_mode = Line2D.LINE_JOINT_SHARP
	pai.add_child(l)
	return l

# bloco de tinta: nucleo solido (garante a leitura) + pincelada por cima, maior, com as bordas secas
func _bloco(pai: Control, x: float, y: float, w: float, h: float, inc: float, cor: Color, idx := 0) -> Control:
	var b := Control.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(b)
	_para(b, x + w * 0.03, y + h * 0.09, w * 0.94, h * 0.82, inc * 0.82, cor)
	if idx == 0:
		var k := int(absf(x + y)) % 3
		idx = [1, 2, 4][k] if w / maxf(h, 1.0) > 3.0 else [5, 6, 3][k]
	var ew := (w + inc) * 1.12
	var eh := h * 1.45
	var t := _img(b, _tex("pincel_%d" % idx), Vector2(x - (ew - w - inc) * 0.5, y - (eh - h) * 0.5), Vector2(ew, eh))
	t.modulate = cor
	return b

func _olhos(id: String) -> Texture2D:
	return _tex("olhos_" + id)

func _faixa_olhos(pai: Control, tex: Texture2D, x: float, y: float, w: float, h: float, inc: float) -> TextureRect:
	var t := _img(pai, tex, Vector2(x, y), Vector2(w + inc, h))
	var m := ShaderMaterial.new()
	m.shader = sh_olhos
	m.set_shader_parameter("inclinacao", inc / (w + inc))
	t.material = m
	return t

func _barra_hud(pai: Control, nome_tex: String, x: float, y: float, w: float, h: float, frac: float, trilho := Color(1, 1, 1, 0.15)) -> Array:
	_para(pai, x, y, w, h, 0.0, trilho)
	var r := _img(pai, _tex(nome_tex), Vector2(x, y), Vector2(w, h))
	return [r, _revelar(r, frac)]

func _rotulo(pai: Control, txt: String, pos: Vector2, fonte: Font, tam: int, cor: Color, contorno := 0, alin := HORIZONTAL_ALIGNMENT_LEFT, largura := 0.0) -> Label:
	var l := _texto(pai, txt, pos, fonte, tam, cor, false, alin, largura)
	if contorno > 0:
		l.add_theme_color_override("font_outline_color", PRETO_HUD)
		l.add_theme_constant_override("outline_size", contorno)
	return l

# uma faixa de heroi. tipo: "grande" (heroi da vez), "card" (turno do inimigo), "reduzida" (os outros)
func _linha_heroi(i: int, tipo: String, x: float, y: float) -> Dictionary:
	var hd: Dictionary = herois[i]
	var id: String = hd.id
	var cor := _cor(id)
	var g := tipo == "grande"
	var r := tipo == "reduzida"
	var w := 620.0 if g else (440.0 if r else 560.0)
	var h := 96.0 if g else (50.0 if r else 86.0)
	var no := Control.new()
	no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	no.position = Vector2(x, y)
	no.size = Vector2(w, h)
	painel.add_child(no)
	var fx := 60.0 if g else (40.0 if r else 50.0)
	_bloco(no, fx, 0.0, w - fx, h, 14.0 if r else 18.0, Color(PRETO_HUD, 0.9))
	# olhos com realce forte na cor do heroi: pincelada por tras + contorno solido por cima
	var ow := 250.0 if g else (130.0 if r else 200.0)
	var oi := 18.0 if g else (12.0 if r else 16.0)
	var ox := w - ow - (6.0 if g else 10.0)
	var oy := 3.0 if r else 4.0
	var oh := h - (6.0 if r else 8.0)
	if not r:
		_bloco(no, ox - 16, -8.0 if g else -6.0, ow + 28, h + (16.0 if g else 12.0), oi + 2, cor)
	var ret := _faixa_olhos(no, _olhos(id), ox, oy, ow, oh, oi)
	(ret.material as ShaderMaterial).set_shader_parameter("caido", 1.0 if int(hd.hp) <= 0 else 0.0)
	# contorno solido por cima (na faixa reduzida nao ha tinta por tras: ela e meio transparente
	# e a cor do heroi vazaria pelos olhos como um filtro)
	_contorno_para(no, ox, oy, ow, oh, oi, cor, 5.0 if g else (3.0 if r else 4.0))
	if g:
		# linha na cor do heroi passando por baixo do card inteiro
		_para(no, 60, h - 2, w - 40, 8, 6, cor)
		var ln := Line2D.new()
		ln.points = PackedVector2Array([Vector2(64, h + 2), Vector2(w + 14, h + 2)])
		ln.width = 4
		ln.default_color = cor
		no.add_child(ln)
	# medalhao pintado
	var er := h * (0.5 if g else 0.48) * 2.3
	var ex := 46.0 if g else (30.0 if r else 38.0)
	# icone da habilidade exclusiva (o mesmo de antes): vazio por baixo, cheio revelado de baixo para cima
	# circulo pintado em volta: disco escuro + anel na cor do heroi (como na referencia)
	var raio := h * (0.49 if not r else 0.46)
	var centro := Vector2(ex, h * 0.5)
	var disco := Polygon2D.new()
	var anel := PackedVector2Array()
	for a in 40:
		var ang := TAU * a / 40.0
		anel.append(centro + Vector2(cos(ang), sin(ang)) * raio)
	disco.polygon = anel
	disco.color = Color(PRETO_HUD, 0.95)
	no.add_child(disco)
	var aro := Line2D.new()
	aro.points = anel
	aro.closed = true
	aro.width = 4.0 if not r else 2.5
	aro.default_color = cor
	no.add_child(aro)
	var aro2 := Line2D.new()
	var anel2 := PackedVector2Array()
	for p2 in anel:
		anel2.append(centro + (p2 - centro) * 0.86)
	aro2.points = anel2
	aro2.closed = true
	aro2.width = 1.5 if not r else 1.0
	aro2.default_color = Color(cor, 0.45)
	no.add_child(aro2)
	er = raio * 2.0 * 0.8
	var alt := er
	var vazio_tex := _tex(hd.icone + ("_vazia" if hd.icone == "adaga" else "_vazio"))
	var cheio_tex := _tex(hd.icone + ("_cheia" if hd.icone == "adaga" else "_cheio"))
	var proporcao := vazio_tex.get_size().x / vazio_tex.get_size().y
	var iw := minf(alt * proporcao, er)
	var ih := iw / proporcao
	var emb := Control.new()
	emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emb.position = Vector2(ex - iw * 0.5, h * 0.5 - ih * 0.5)
	no.add_child(emb)
	_img(emb, vazio_tex, Vector2.ZERO, Vector2(iw, ih)).modulate = Color(0.93, 0.87, 0.74, 0.9)
	var ic_cheio := _img(emb, cheio_tex, Vector2.ZERO, Vector2(iw, ih))
	var faixa := _faixa_opaca(cheio_tex)
	var m_ic := _revelar(ic_cheio, _carga_no_icone(_carga(hd), faixa), true)
	if _carga(hd) >= 1.0:
		m_ic.set_shader_parameter("brilho", 0.35)
	# nome e classe
	var tx := 96.0 if g else (66.0 if r else 86.0)
	var nome := _rotulo(no, String(hd.nome).to_upper(), Vector2(tx, -6.0 if not r else -4.0), f_negrito, 30 if g else (21 if r else 24), CREME)
	var cls: Label = null
	if not r:
		cls = _rotulo(no, String(classes.get(id, "")).to_upper(), Vector2(tx + nome.get_minimum_size().x + 10, 6.0 if g else 4.0), f_negrito, 15 if g else 14, cor)
	# numeros grandes de HP e PA
	var tam_n := 36 if g else (26 if r else 28)
	var ny := 22.0 if g else (0.0 if r else 14.0)
	var hp_dir := 190.0 if g else (236.0 if r else 196.0)
	var pa_dir := 300.0 if g else (288.0 if r else 286.0)
	var n_hp := _rotulo(no, str(hd.hp), Vector2(hp_dir - 140, ny), f_negrito, tam_n, CREME, 3, HORIZONTAL_ALIGNMENT_RIGHT, 140)
	var n_pa := _rotulo(no, str(hd.pa), Vector2(pa_dir - 140, ny), f_negrito, tam_n, NUM_PA, 3, HORIZONTAL_ALIGNMENT_RIGHT, 140)
	# barras de HP (com a mancha lavada por baixo) e PA
	var by := 71.0 if g else (38.0 if r else 52.0)
	var bh := 6.0 if r else 7.0
	var hx := tx
	var hw := 100.0 if g else (170.0 if r else 112.0)
	var px := 206.0 if g else (246.0 if r else 206.0)
	var pw := 100.0 if g else (44.0 if r else 84.0)
	_para(no, hx, by, hw, bh, 0.0, Color(1, 1, 1, 0.15))
	var lav := _img(no, _tex("barra_vermelha"), Vector2(hx, by), Vector2(hw, bh))
	var m_lav := _revelar(lav, float(hd.hp) / hd.hp_max)
	m_lav.set_shader_parameter("lavado", Color(1, 1, 1, 0.0))
	var hp := _img(no, _tex("barra_verde"), Vector2(hx, by), Vector2(hw, bh))
	var m_hp := _revelar(hp, float(hd.hp) / hd.hp_max)
	var bpa: Array = _barra_hud(no, "barra_azul", px, by, pw, bh, hd.pa / 100.0)
	# ULT: barra propria, grossa, com trilho escuro e rotulo; brilha quando cheia
	var m_lim: ShaderMaterial
	var n_ult: Label
	if r:
		var bu: Array = _barra_hud(no, "barra_dourada", hx, by + 8, hw + 10 + pw, 3, hd.limite, Color(0.27, 0.21, 0.08, 0.9))
		m_lim = bu[1]
		n_ult = _rotulo(no, "ULT", Vector2(px + pw - 60, by - 18), f_negrito, 13, OURO_HUD, 3, HORIZONTAL_ALIGNMENT_RIGHT, 60)
		n_ult.visible = hd.limite >= 1.0
	else:
		var ux := 132.0 if g else 120.0
		var uy := 83.0 if g else 66.0
		var uh := 11.0 if g else 12.0
		_para(no, ux, uy, 176, uh, 8, Color(0.275, 0.216, 0.078, 0.92))
		var bu: Array = _barra_hud(no, "barra_dourada", ux + 4, uy, 168, uh, hd.limite, Color(0, 0, 0, 0))
		m_lim = bu[1]
		(bu[0] as TextureRect).modulate = Color(1.15, 1.05, 0.55)
		_rotulo(no, "ULT", Vector2(tx, uy - 7), f_negrito, 16 if g else 17, OURO_HUD, 3)
		n_ult = _rotulo(no, "%d%%" % int(hd.limite * 100), Vector2(ux + 180, uy - 7), f_negrito, 16 if g else 17, CREME, 3)
	if hd.limite >= 1.0:
		m_lim.set_shader_parameter("brilho", 0.45)
		n_ult.text = "MÁX" if not r else "ULT"
		n_ult.add_theme_color_override("font_color", Color(1, 0.93, 0.63))
	# marcador da habilidade exclusiva na linha do nome: bolinhas de veneno (Caesar), Surto (Guinaven), Sangue (Lucratis)
	var extra := Control.new()
	extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	no.add_child(extra)
	var mw := _marcador_hud(extra, hd, 0.8 if r else 1.0)
	if r:
		extra.position = Vector2(tx + nome.get_minimum_size().x + 8, 4)
	else:
		# na linha do nome, depois da classe; se encostar nos olhos, desce para a linha dos numeros (depois do PA)
		var limite_olhos := ox + oi * 0.7 - 8
		var x1 := cls.position.x + cls.get_minimum_size().x + 12
		if x1 + mw <= limite_olhos:
			extra.position = Vector2(x1, 8.0 if g else 6.0)
		else:
			extra.position = Vector2(limite_olhos - mw, ny + (22.0 if g else 16.0))
	if r:
		no.modulate.a = 0.4   # nao e a vez deles: bem transparentes
	return {"no": no, "faixa": faixa, "m_hp": m_hp, "m_lav": m_lav, "m_pa": bpa[1], "m_lim": m_lim,
		"m_rolo": ShaderMaterial.new(), "hp_rect": hp, "lbl_hp": n_hp, "ferido": false, "pulso": null, "n_ult": n_ult,
		"m_ic": m_ic, "n_hp": n_hp, "n_pa": n_pa, "retrato": ret, "icone": emb, "extra": extra, "classe": cls}

# monta (ou remonta) o painel inteiro conforme o estado
func _montar_painel(animar := true) -> void:
	for c in cartoes:
		if c is Dictionary and c.get("pulso") != null:
			(c.pulso as Tween).kill()
	if painel:
		painel.queue_free()
	menu_no = null
	itens_menu = []
	custos_menu = []
	itens_sec = []
	fundos_menu = []
	painel = Control.new()
	painel.set_anchors_preset(Control.PRESET_FULL_RECT)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(painel)
	cartoes = []
	for i in herois.size():
		cartoes.append({})
	var dx := _dx()
	if estado_painel == "heroi":
		cartoes[ativo] = _linha_heroi(ativo, "grande", 1230 + dx, 104)
		_montar_menu()
		var ry := 468.0
		var vez := ordem_turno.find(herois[ativo].id)
		for j in range(1, ordem_turno.size()):
			var i := indice_heroi(ordem_turno[(vez + j) % ordem_turno.size()])
			cartoes[i] = _linha_heroi(i, "reduzida", 1920 - 440 - 60 - (j - 1) * 14 + dx, ry)
			ry += 56.0
	else:
		for j in ordem_turno.size():
			var i := indice_heroi(ordem_turno[j])
			cartoes[i] = _linha_heroi(i, "card", 1920 - 560 - 40 - j * 18 + dx, 104 + j * 94)
	for i in herois.size():
		_estado_vida(i, true)
	if animar:
		# entra deslizando da direita, cada faixa com um pequeno atraso
		var k := 0
		for c in cartoes:
			var no: Control = c.no
			var x0 := no.position.x
			no.position.x = x0 + 80
			var a0 := no.modulate.a
			no.modulate.a = 0.0
			var tw := create_tween().set_parallel()
			tw.tween_property(no, "position:x", x0, 0.28).set_delay(k * 0.06).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
			tw.tween_property(no, "modulate:a", a0, 0.2).set_delay(k * 0.06)
			k += 1
	if menu_no:
		_abrir_menu()
	_atualizar_linha_tempo()

func _mudar_estado_painel(novo: String) -> void:
	if novo == estado_painel:
		return
	estado_painel = novo
	_montar_painel()

func _montar_menu() -> void:
	var dx := _dx()
	var cor := _cor(herois[ativo].id)
	menu_no = Control.new()
	menu_no.position = Vector2(1380 + dx, 206)
	menu_no.size = Vector2(500, 270)
	menu_no.pivot_offset = Vector2(250, 0)
	menu_no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(menu_no)
	# 4 linhas em degraus na diagonal (a lista rola quando passa de 4)
	for k in 4:
		fundos_menu.append(_bloco(menu_no, 60 - k * 12, 4 + k * 46, 360, 40, 12, Color(PRETO_HUD, 0.86)))
	# pincelada da selecao: sombra preta + tinta na cor do heroi
	pincel_menu = Control.new()
	pincel_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_no.add_child(pincel_menu)
	_para(pincel_menu, 6, 5, 380, 44, 14, Color(0, 0, 0, 0.9))
	_bloco(pincel_menu, 0, 0, 380, 44, 14, cor)
	for k in 4:
		var ax := 60.0 - k * 12
		var ay := 4.0 + k * 46
		itens_menu.append(_rotulo(menu_no, "", Vector2(ax + 24, ay - 1), f_negrito, 24, CREME))
		custos_menu.append(_rotulo(menu_no, "", Vector2(ax + 360 - 150, ay + 4), f_negrito, 19, NUM_PA, 0, HORIZONTAL_ALIGNMENT_RIGHT, 136))
	seta_cima = _rotulo(menu_no, "▲", Vector2(250, -16), f_negrito, 15, CREME, 3)
	seta_baixo = _rotulo(menu_no, "▼", Vector2(214, 178), f_negrito, 15, CREME, 3)
	seta_cima.visible = false
	seta_baixo.visible = false
	# opcoes de baixo e descricao
	var ay2 := 4.0 + 4 * 46
	var faixa_sec := _bloco(menu_no, 84, ay2 + 2, 380, 32, 10, Color(PRETO_HUD, 0.72))
	# o pincel de selecao fica por cima da faixa escura (senao a opcao marcada some, texto preto no preto)
	# (a faixa vai para tras do pincel; os textos, criados depois do pincel, continuam por cima de tudo)
	if pincel_menu.get_parent() == menu_no:
		menu_no.move_child(faixa_sec, pincel_menu.get_index())
	var xs := 108.0
	for n in ["Pergaminhos", "Item", "Fugir", "Auto"]:
		var l := _rotulo(menu_no, n, Vector2(xs, ay2 + 1), f_nome, 19, CREME)
		l.set_meta("cor", CREME)
		itens_sec.append(l)
		xs += l.get_minimum_size().x + 22
	# descricao numa linha so (as faixas reduzidas ficam logo abaixo, grudadas)
	desc_menu = _rotulo(menu_no, "", Vector2(40, ay2 + 36), f_italico, 18, CREME, 4, HORIZONTAL_ALIGNMENT_RIGHT, 484)
	desc_menu.clip_text = true
	desc_menu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# seta de selecao (triangulo creme que balanca)
	cursor = Control.new()
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_no.add_child(cursor)
	var tri := Polygon2D.new()
	tri.polygon = PackedVector2Array([Vector2(0, 10), Vector2(24, 22), Vector2(0, 34)])
	tri.color = CREME
	cursor.add_child(tri)
	var cls: Variant = cartoes[ativo].get("classe")
	if cls is Label:
		sub_menu = cls
	_desenhar_linhas(false)
	_selecionar(0, false)

func _abrir_menu() -> void:
	# as acoes caem em degraus logo abaixo da faixa do heroi
	menu_no.modulate.a = 1.0
	menu_no.scale = Vector2.ONE
	var filhos := fundos_menu.size()
	for k in filhos:
		var b: Control = fundos_menu[k]
		var l: Label = itens_menu[k]
		var c: Label = custos_menu[k]
		for n in [b, l, c]:
			(n as CanvasItem).modulate.a = 0.0
			var tw := create_tween()
			tw.tween_interval(0.12 + k * 0.05)
			tw.tween_property(n, "modulate:a", 1.0, 0.15)
		b.position.x = 40
		create_tween().tween_property(b, "position:x", 0.0, 0.22).set_delay(0.12 + k * 0.05).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	pincel_menu.scale.x = 0.05
	create_tween().tween_property(pincel_menu, "scale:x", 1.0, 0.25).set_delay(0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _selecionar(i: int, animar := true) -> void:
	if menu_no == null:
		return
	var lista := _lista_atual()
	var n := lista.size()
	var linhas := itens_menu.size()
	var extra := itens_sec.size() if modo == "acoes" else 0
	sel = clampi(i, 0, n + extra - 1)
	var slot := -1
	if sel < n:
		var antes := rolagem
		rolagem = clampi(rolagem, sel - linhas + 1, sel)
		rolagem = clampi(rolagem, 0, maxi(0, n - linhas))
		if rolagem != antes:
			_desenhar_linhas(false)
		slot = sel - rolagem
		pincel_menu.position = Vector2(60 - slot * 12 - 10, 4 + slot * 46 - 2)
		pincel_menu.scale.y = 1.0
		desc_menu.text = lista[sel][2]
	else:
		var ls: Label = itens_sec[sel - n]
		pincel_menu.position = Vector2(ls.position.x - 16, ls.position.y)
		pincel_menu.scale.y = 0.72
		desc_menu.text = desc_sec[sel - n]
	var alvo_x := 1.0 if sel < n else (itens_sec[sel - n] as Label).get_minimum_size().x / 360.0 + 0.06
	for k in itens_menu.size():
		var l: Label = itens_menu[k]
		var c: Label = custos_menu[k]
		var marcado := k == slot
		l.add_theme_color_override("font_color", PRETO_HUD if marcado else l.get_meta("cor", CREME))
		c.add_theme_color_override("font_color", PRETO_HUD if marcado else c.get_meta("cor", NUM_PA))
		l.add_theme_font_size_override("font_size", 26 if marcado else 23)
	for k in itens_sec.size():
		(itens_sec[k] as Label).add_theme_color_override("font_color", PRETO_HUD if sel == n + k else CREME)
	if animar:
		pincel_menu.scale.x = 0.05
		create_tween().tween_property(pincel_menu, "scale:x", alvo_x, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		pincel_menu.scale.x = alvo_x
	cursor_x0 = pincel_menu.position.x - 48
	cursor.position = Vector2(cursor_x0 + 18, pincel_menu.position.y + (0.0 if sel < n else -6.0))
	# na linha de baixo as opcoes sao coladas: a seta tamparia a vizinha, o pincel ja marca
	cursor.visible = sel < n

# escreve nas 4 linhas as opcoes a partir de "rolagem"
func _desenhar_linhas(tinta: bool) -> void:
	var lista := _lista_atual()
	for k in itens_menu.size():
		var l: Label = itens_menu[k]
		var cl: Label = custos_menu[k]
		var idx := rolagem + k
		var tem := idx < lista.size()
		l.visible = tem
		cl.visible = tem
		if not tem:
			continue
		var linha: Array = lista[idx]
		l.text = linha[0]
		cl.text = linha[1]
		var cor := CREME
		var fonte := f_texto
		var cor_custo := CREME if modo == "itens" else NUM_PA
		if modo == "acoes":
			if linha[3] == 1:
				cor = Color(0.6, 0.56, 0.5)
				fonte = f_italico
				cor_custo = cor
			elif linha[3] == 2:
				cor = Color(0.80, 0.62, 1.0)
				fonte = f_negrito
				cor_custo = OURO_HUD
		if String(linha[1]).ends_with("HP"):
			cor_custo = NUM_FERIDO   # pergaminho que custa vida em vez de PA
		l.set_meta("cor", cor)
		cl.set_meta("cor", cor_custo)
		l.add_theme_color_override("font_color", cor)
		l.add_theme_font_override("font", fonte)
		cl.add_theme_color_override("font_color", cor_custo)
		if tinta:
			l.visible_ratio = 0.0
			var tl := create_tween()
			tl.tween_interval(0.05 + k * 0.08)
			tl.tween_property(l, "visible_ratio", 1.0, 0.25)
	seta_cima.visible = rolagem > 0
	seta_baixo.visible = rolagem + itens_menu.size() < lista.size()

# reserva: so a imagem do heroi, apagada, no canto inferior direito
func _montar_reserva() -> void:
	var tela := get_viewport().get_visible_rect().size
	var c := Control.new()
	c.position = Vector2(tela.x - 150, tela.y - 140)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(c)
	c.modulate.a = 0.45
	_para(c, -4, -4, 112, 112, 18, _cor(reserva.id))
	_faixa_olhos(c, _rosto(reserva.id), 0, 0, 104, 104, 18)

func _marcador_hud(box: Control, hd: Dictionary, f: float) -> float:
	match hd.icone:
		"adaga":
			# 5 bolinhas de veneno: acesas = acumulos no alvo
			for k in 5:
				var p := Panel.new()
				var sb := StyleBoxFlat.new()
				sb.set_corner_radius_all(8)
				sb.bg_color = Color(0.45, 0.85, 0.2) if k < int(hd.especial) else Color(1, 1, 1, 0.12)
				sb.border_color = Color(0.45, 0.85, 0.2, 0.8)
				sb.set_border_width_all(1)
				p.add_theme_stylebox_override("panel", sb)
				p.set_meta("sb", sb)
				p.position = Vector2(k * 15 * f, 2)
				p.size = Vector2(11, 11) * f
				p.mouse_filter = Control.MOUSE_FILTER_IGNORE
				box.add_child(p)
			return 5 * 15 * f
		"cajado":
			return _rotulo(box, "SURTO %d%%" % int(hd.especial * 100), Vector2(0, -4), f_negrito, int(13 * f), Color(0.78, 0.6, 1.0), 3).get_minimum_size().x
		"machado":
			# gota de sangue desenhada + o bonus
			var gota := Polygon2D.new()
			var pts := PackedVector2Array([Vector2(5, 0)])
			for a in range(0, 181, 20):
				pts.append(Vector2(5 + cos(deg_to_rad(a)) * 5, 10 + sin(deg_to_rad(a)) * 5) * f)
			gota.polygon = pts
			gota.color = Color(0.85, 0.15, 0.12)
			box.add_child(gota)
			var l := _rotulo(box, "+%d%%" % int(hd.especial * 100), Vector2(13 * f, -4), f_negrito, int(14 * f), Color(0.95, 0.42, 0.38), 3)
			return 13 * f + l.get_minimum_size().x
	return 0.0

# ================================================================ cutscene da ultimate (e versao menor da Hab. 2)
# A tela escurece, uma faixa diagonal preta com bordas na cor do heroi atravessa com os olhos dele
# e o nome da habilidade entra carimbado. Ultimate ~1 s; Hab. 2 mais curta e menor.
func _nome_acao(id: String, acao: String) -> String:
	for a in acoes_por_heroi.get(id, []):
		if String(a[4]) == acao:
			return String(a[0])
	return ""

func cutscene(id: String, acao: String) -> void:
	var ult := acao == "ult"
	var tela := get_viewport().get_visible_rect().size
	var cor := _cor(id)
	var camada := CanvasLayer.new()
	camada.layer = 30
	add_child(camada)
	var base := Control.new()
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(base)
	var escuro := ColorRect.new()
	escuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	escuro.color = Color(0, 0, 0, 0)
	escuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(escuro)
	# faixa diagonal
	var bh := 340.0 if ult else 200.0
	var cy := tela.y * (0.47 if ult else 0.34)
	var lw := tela.x * 1.5
	var faixa := Control.new()
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faixa.position = Vector2(tela.x * 1.6, cy)
	faixa.rotation = deg_to_rad(-3.0)
	base.add_child(faixa)
	var fundo := ColorRect.new()
	fundo.color = Color(PRETO_HUD, 0.97)
	fundo.position = Vector2(-lw * 0.5, -bh * 0.5)
	fundo.size = Vector2(lw, bh)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faixa.add_child(fundo)
	# os olhos do heroi (desliza um pouco mais devagar que a faixa: parallax)
	# recorte bem fechado (testa ate o nariz), igual a referencia: ocupa a altura toda da faixa
	var ih := bh - 10.0
	var iw := ih * 1265.0 / 330.0
	var olhos_x := -tela.x * 0.035 - iw * 0.5
	var corte := _img(faixa, _tex("corte_" + id), Vector2(olhos_x + 320, -ih * 0.5), Vector2(iw, ih))
	# bordas de tinta na cor do heroi, em cima e embaixo
	var e := 52.0 if ult else 34.0
	for lado in [-1.0, 1.0]:
		var y_borda: float = lado * bh * 0.5
		var solido := ColorRect.new()
		solido.color = cor
		solido.position = Vector2(-lw * 0.5, y_borda - e * 0.18)
		solido.size = Vector2(lw, e * 0.36)
		solido.mouse_filter = Control.MOUSE_FILTER_IGNORE
		faixa.add_child(solido)
		var pinc := _img(faixa, _tex("pincel_1" if lado < 0 else "pincel_2"), Vector2(-lw * 0.5, y_borda - e * 0.5), Vector2(lw, e))
		pinc.modulate = cor
	# nome da habilidade (carimbado) + subtitulo
	var tam_nome := 88 if ult else 54
	var y_nome := cy + bh * 0.5 + (34.0 if ult else 22.0)
	var nome := _rotulo(base, _nome_acao(id, acao).to_upper(), Vector2(tela.x - 90 - 1500, y_nome), f_negrito, tam_nome, CREME, 12 if ult else 8, HORIZONTAL_ALIGNMENT_RIGHT, 1500)
	var hd: Dictionary = herois[indice_heroi(id)]
	var sub := _rotulo(base, ("ULTIMATE" if ult else "HABILIDADE") + "  ·  " + String(hd.nome).to_upper(), Vector2(tela.x - 94 - 1500, y_nome + tam_nome * 1.15), f_negrito, 30 if ult else 22, cor, 6, HORIZONTAL_ALIGNMENT_RIGHT, 1500)
	nome.pivot_offset = Vector2(1500 - nome.get_minimum_size().x * 0.5, nome.get_minimum_size().y * 0.5)
	nome.modulate.a = 0.0
	nome.scale = Vector2(1.8, 1.8)
	sub.modulate.a = 0.0
	# clarao na cor do heroi (so na ultimate)
	var clarao := ColorRect.new()
	clarao.set_anchors_preset(Control.PRESET_FULL_RECT)
	clarao.color = Color(cor, 0.0)
	clarao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(clarao)
	base.move_child(clarao, 1)
	# ---- entrada
	var segura := 0.75 if ult else 0.42
	var tw := create_tween().set_parallel()
	tw.tween_property(escuro, "color:a", 0.62 if ult else 0.38, 0.14)
	if ult:
		tw.tween_property(clarao, "color:a", 0.35, 0.06)
		tw.tween_property(clarao, "color:a", 0.0, 0.3).set_delay(0.06)
	tw.tween_property(faixa, "position:x", tela.x * 0.5, 0.17).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(corte, "position:x", olhos_x + 40, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(corte, "position:x", olhos_x - 30, segura).set_delay(0.3)
	tw.tween_property(nome, "modulate:a", 1.0, 0.08).set_delay(0.18)
	tw.tween_property(nome, "scale", Vector2.ONE, 0.16).set_delay(0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sub, "modulate:a", 1.0, 0.15).set_delay(0.3)
	if ult and animador:
		tw.tween_callback(animador.tremer.bind(3, 6)).set_delay(0.3)   # o carimbo do nome treme a tela de leve
	await tw.finished
	# ---- saida
	var ts := create_tween().set_parallel()
	ts.tween_property(faixa, "position:x", -tela.x * 0.8, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	ts.tween_property(nome, "modulate:a", 0.0, 0.14)
	ts.tween_property(sub, "modulate:a", 0.0, 0.14)
	ts.tween_property(escuro, "color:a", 0.0, 0.18)
	await ts.finished
	camada.queue_free()
