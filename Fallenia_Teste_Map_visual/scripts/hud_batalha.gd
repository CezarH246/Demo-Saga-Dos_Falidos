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
var pincel_menu: TextureRect
var cursor: TextureRect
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
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)
	_montar_linha_tempo()
	_montar_menu()
	_montar_cartoes()
	_montar_reserva()
	_montar_velocidade()
	await get_tree().process_frame
	_montar_inimigos()
	_abrir_menu()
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
	var x := 46.0
	var y := 14.0
	var w := 1110.0
	var h := 118.0
	_papel(_img(raiz, _tex("tira_timeline"), Vector2(x, y), Vector2(w, h)))
	for c in [["canto_ss", Vector2(x + 150, y + 14)], ["canto_is", Vector2(x + 150, y + h - 54)], ["canto_sd", Vector2(x + w - 118, y + 14)], ["canto_id", Vector2(x + w - 118, y + h - 54)]]:
		_papel(_img(raiz, _tex(c[0]), c[1], Vector2(40, 40)), 0.85)
	tl_x0 = x + 190
	tl_x1 = x + w - 140
	tl_y = y + h * 0.5
	var linha := Line2D.new()
	linha.width = 2.5
	linha.default_color = TINTA
	for i in 41:
		linha.add_point(Vector2(lerp(tl_x0, tl_x1, i / 40.0), tl_y + sin(i * 1.7) * 0.9))
	raiz.add_child(linha)
	for k in range(1, 10):
		var tick := Line2D.new()
		var tx: float = lerp(tl_x0, tl_x1, k / 10.0)
		tick.points = PackedVector2Array([Vector2(tx, tl_y - 6), Vector2(tx + 0.5, tl_y + 6)])
		tick.width = 1.6
		tick.default_color = SEPIA
		raiz.add_child(tick)
	# quem age: retrato grande na ponta esquerda
	retrato_vez = _retrato(raiz, _rosto(herois[ativo].id), Vector2(x + 92, tl_y), 46)
	# fichas: herois em cima, inimigos embaixo (sobre mancha vermelha, com letra)
	var fila := [["guinaven", "h", 0.15], ["B", "e", 0.22], ["A", "e", 0.36], ["lucratis", "h", 0.55], ["C", "e", 0.72], ["D", "e", 0.88]]
	for f in fila:
		var ficha := Control.new()
		ficha.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(ficha)
		if f[1] == "h":
			_retrato(ficha, _rosto(f[0]), Vector2(0, -24), 19)
		else:
			_img(ficha, _tex("mancha_tinta_1"), Vector2(-24, 2), Vector2(48, 48)).modulate = Color(1, 1, 1, 0.9)
			var r := _retrato(ficha, null, Vector2(0, 25), 16)
			r.set_meta("letra", f[0])
			ficha.set_meta("retrato", r)
			_texto(ficha, f[0], Vector2(12, 22), f_negrito, 17, Color(0.55, 0.06, 0.05), false)
		ficha.set_meta("t", f[2])
		ficha.set_meta("vel", randf_range(0.03, 0.06))
		ficha.position = Vector2(lerp(tl_x0, tl_x1, f[2]), tl_y)
		linha_tempo.append(ficha)

# ---------------------------------------------------------------- menu de acoes
func _montar_menu() -> void:
	var x := get_viewport().get_visible_rect().size.x - 442.0
	var y := 62.0
	var w := 400.0
	var h := 430.0
	menu_no = Control.new()
	menu_no.position = Vector2(x, y)
	menu_no.size = Vector2(w, h)
	menu_no.pivot_offset = Vector2(w / 2, 0)
	menu_no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(menu_no)
	_papel_menu(_img(menu_no, _tex("folha_menu"), Vector2(0, 10), Vector2(w, h - 20)))
	_papel_menu(_img(menu_no, _tex("rolo_horizontal"), Vector2(-22, -6), Vector2(w + 44, 30)))
	_papel_menu(_img(menu_no, _tex("rolo_horizontal"), Vector2(-22, h - 24), Vector2(w + 44, 30)))
	_papel_menu(_img(menu_no, _tex("canto_ss"), Vector2(14, 24), Vector2(46, 46)))
	_papel_menu(_img(menu_no, _tex("canto_sd"), Vector2(w - 60, 24), Vector2(46, 46)))
	_papel_menu(_img(menu_no, _tex("canto_is"), Vector2(14, h - 80), Vector2(46, 46)))
	_papel_menu(_img(menu_no, _tex("canto_id"), Vector2(w - 60, h - 80), Vector2(46, 46)))
	var hroi: Dictionary = herois[ativo]
	_retrato(menu_no, _rosto(hroi.id), Vector2(66, 72), 32)
	# capitular iluminada
	_img(menu_no, _tex("moldura_capitular"), Vector2(108, 40), Vector2(60, 64))
	var cap := _texto(menu_no, hroi.nome.substr(0, 1), Vector2(118, 30), f_negrito, 54, Color(0.5, 0.3, 0.05), false, HORIZONTAL_ALIGNMENT_CENTER, 40)
	cap.add_theme_color_override("font_outline_color", Color(0.95, 0.8, 0.4))
	cap.add_theme_constant_override("outline_size", 3)
	_texto(menu_no, hroi.nome.substr(1), Vector2(170, 38), f_nome, 38, TINTA)
	sub_menu = _texto(menu_no, classes.get(hroi.id, ""), Vector2(172, 80), f_italico, 19, SEPIA)
	pincel_menu = _img(menu_no, _tex("barra_dourada"), Vector2(30, 0), Vector2(w - 60, 40))
	pincel_menu.modulate = Color(1, 1, 1, 0.85)
	var ym := 128.0
	for i in mini(4, acoes.size()):   # sempre 4 linhas visiveis; o resto rola
		var a: Array = acoes[i]
		var cor := TINTA
		var fonte := f_texto
		if a[3] == 1:
			cor = Color(0.5, 0.43, 0.36)
			fonte = f_italico
		elif a[3] == 2:
			cor = ROXO
			fonte = f_nome
		var l := _texto(menu_no, a[0], Vector2(46, ym), fonte, 25, cor)
		custos_menu.append(_texto(menu_no, a[1], Vector2(w - 160, ym + 4), f_texto, 19, AZUL_PA if a[3] != 1 else cor, false, HORIZONTAL_ALIGNMENT_RIGHT, 124))
		itens_menu.append(l)
		ym += 46
	# setas de rolagem (aparecem quando ha mais de 4 opcoes)
	seta_cima = _texto(menu_no, "▲", Vector2(w * 0.5 - 8, 108), f_negrito, 16, SEPIA)
	seta_baixo = _texto(menu_no, "▼", Vector2(w * 0.5 - 8, ym - 12), f_negrito, 16, SEPIA)
	seta_cima.visible = false
	seta_baixo.visible = false
	var div := Line2D.new()
	div.points = PackedVector2Array([Vector2(30, ym + 10), Vector2(w - 30, ym + 12)])
	div.width = 1.5
	div.default_color = SEPIA
	menu_no.add_child(div)
	var xs := 40.0
	for n in ["Pergaminhos", "Item", "Fugir", "Auto"]:
		itens_sec.append(_texto(menu_no, n, Vector2(xs, ym + 20), f_italico, 19, SEPIA))
		xs += 92.0 if n != "Pergaminhos" else 112.0
	desc_menu = _texto(menu_no, "", Vector2(40, ym + 56), f_italico, 18, Color(0.3, 0.22, 0.15))
	desc_menu.size.x = w - 80
	desc_menu.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cursor = _img(menu_no, _tex("cursor_mao"), Vector2(-26, 0), Vector2(48, 50))
	cursor.flip_h = true
	_selecionar(0, false)

func _abrir_menu() -> void:
	# o pergaminho desenrola de cima para baixo e os nomes surgem como tinta
	menu_no.scale = Vector2(1, 0.05)
	menu_no.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(menu_no, "scale:y", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(menu_no, "modulate:a", 1.0, 0.2)
	for i in itens_menu.size():
		var l: Label = itens_menu[i]
		l.visible_ratio = 0.0
		var tl := create_tween()
		tl.tween_interval(0.35 + i * 0.12)
		tl.tween_property(l, "visible_ratio", 1.0, 0.35)

func _selecionar(i: int, animar := true) -> void:
	var lista := _lista_atual()
	var n := lista.size()
	var linhas := itens_menu.size()
	var extra := itens_sec.size() if modo == "acoes" else 0
	sel = clampi(i, 0, n + extra - 1)
	var l: Label
	var largura: float
	var x_pincel: float
	if sel < n:
		# rola a lista para manter a selecao entre as 4 linhas visiveis
		var antes := rolagem
		rolagem = clampi(rolagem, sel - linhas + 1, sel)
		rolagem = clampi(rolagem, 0, maxi(0, n - linhas))
		if rolagem != antes:
			_desenhar_linhas(false)
		l = itens_menu[sel - rolagem]
		largura = menu_no.size.x - 60
		x_pincel = 30.0
		desc_menu.text = lista[sel][2]
	else:
		l = itens_sec[sel - n]
		largura = l.get_minimum_size().x + 24
		x_pincel = l.position.x - 12
		desc_menu.text = desc_sec[sel - n]
	for k in itens_sec.size():
		(itens_sec[k] as Label).add_theme_color_override("font_color", TINTA if sel == n + k else SEPIA)
	var yy := l.position.y - (2 if sel < n else 6)
	pincel_menu.position = Vector2(x_pincel, yy)
	pincel_menu.size = Vector2(largura, 40 if sel < n else 34)
	if animar:
		pincel_menu.scale.x = 0.05
		create_tween().tween_property(pincel_menu, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	cursor_x0 = -26.0   # a mao fica sempre na margem esquerda do pergaminho
	cursor.position = Vector2(cursor_x0, yy - 4)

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
		var cor := TINTA
		var fonte := f_texto
		var cor_custo := SEPIA if modo == "itens" else AZUL_PA   # pergaminhos custam PA, itens mostram quantidade
		if modo == "acoes":
			cor_custo = AZUL_PA
			if linha[3] == 1:
				cor = Color(0.5, 0.43, 0.36)
				fonte = f_italico
				cor_custo = cor
			elif linha[3] == 2:
				cor = ROXO
				fonte = f_nome
		if String(linha[1]).ends_with("HP"):
			cor_custo = VERMELHO_HP   # pergaminho que custa vida em vez de PA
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
	create_tween().tween_property(menu_no, "modulate:a", 0.25, 0.2)
	animador.executar(herois[ativo].id, acao, alvo)

func indice_heroi(id: String) -> int:
	for i in herois.size():
		if herois[i].id == id:
			return i
	return 0

# chamado pelo animador ao terminar: volta o idle certo e passa a vez para o proximo heroi
func fim_da_acao(id: String) -> void:
	_estado_vida(indice_heroi(id), true)
	var prox: String = ordem_turno[(ordem_turno.find(id) + 1) % ordem_turno.size()]
	ativo = indice_heroi(prox)
	acoes = acoes_por_heroi.get(prox, [])
	for i in cartoes.size():
		var no: Control = cartoes[i].no
		create_tween().tween_property(no, "position:y", cartoes_y - (14.0 if i == ativo else 0.0), 0.25)
	if retrato_vez:
		retrato_vez.texture = _rosto(prox)
	# monta de novo o menu com as habilidades do proximo heroi
	menu_no.queue_free()
	itens_menu = []
	custos_menu = []
	itens_sec = []
	modo = "acoes"
	rolagem = 0
	sel = 0
	_montar_menu()
	_abrir_menu()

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
	var l: Label = itens_menu[sel - rolagem] if sel < n else itens_sec[sel - n]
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

func _montar_reserva() -> void:
	var c := Control.new()
	var tela := get_viewport().get_visible_rect().size
	c.position = Vector2(tela.x - 3 * 424.0 - 6 - 236, tela.y - 128)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(c)
	c.modulate.a = opacidade_reserva   # card inteiro da reserva apagado: papel, retrato, alaude e notas
	_img(c, _tex("painel_card_pequeno"), Vector2.ZERO, Vector2(220, 112))
	var r := _retrato(c, _rosto(reserva.id), Vector2(58, 58), 40)
	r.modulate = Color(1, 1, 1, 0.8)
	var ic := _img_aspecto(c, _tex("alaude_cheio"), Vector2(112, 10), 84)
	ic.modulate = Color(1, 1, 1, 0.85)
	for k in 3:
		_texto(c, "♪", Vector2(118 + k * 22, -10), f_negrito, 26, ROXO if k < reserva.notas else Color(0.5, 0.45, 0.4, 0.6))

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
		var fundo := _img(b, _tex("barra_vermelha"), Vector2(-70, 0), Vector2(140, 16))
		fundo.modulate = Color(0.15, 0.08, 0.06, 0.55)
		var bar := _img(b, _tex("barra_vermelha"), Vector2(-70, 0), Vector2(140, 16))
		var hp := randf_range(0.4, 1.0)
		var m := _revelar(bar, hp)
		_img(b, _tex("mancha_tinta_2"), Vector2(-108, -12), Vector2(38, 38))
		var letra: String = letras[k] if k < letras.size() else "?"
		_texto(b, letra, Vector2(-98, -10), f_negrito, 20, Color(1, 0.95, 0.88), true)
		var m_br: ShaderMaterial = null
		if k == 0:   # quem tem Break: tira dourada fina
			var br := _img(b, _tex("barra_dourada"), Vector2(-70, 18), Vector2(140, 9))
			m_br = _revelar(br, 0.6)
		var nome := "Inimigo"
		if slot.get_child_count() > 0:
			nome = String(slot.get_child(0).name)
		inimigos.append({"no3d": slot, "barra": b, "m": m, "m_br": m_br, "hp": hp, "letra": letra, "nome": _nome_bonito(nome)})
		# retrato do inimigo na linha do tempo: primeiro quadro do idle
		var spr: AnimatedSprite3D = null
		if slot.get_child_count() > 0:
			spr = slot.get_child(0) as AnimatedSprite3D
		if spr and spr.sprite_frames:
			var t := spr.sprite_frames.get_frame_texture("idle", 0)
			if t:
				var at := AtlasTexture.new()
				var base := Vector2.ZERO
				var s := t.get_size()
				if t is AtlasTexture:
					at.atlas = (t as AtlasTexture).atlas
					base = (t as AtlasTexture).region.position
				else:
					at.atlas = t
				var rc := _recorte_cabeca(t)
				at.region = Rect2(base + rc.position, rc.size)
				for f in linha_tempo:
					if f.has_meta("retrato") and f.get_meta("retrato").get_meta("letra") == letra:
						# o shader do retrato usa UV de 0 a 1: copia o recorte para uma textura propria
						var rr: TextureRect = f.get_meta("retrato")
						rr.material = null       # o shader circular nao lida com UV de atlas
						rr.texture = at
						rr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		k += 1
	# linha do tempo: so ficam as fichas dos inimigos que existem nesta batalha
	var usadas := []
	for e in inimigos:
		usadas.append(e.letra)
	for f in linha_tempo:
		if f.has_meta("retrato"):
			var r: TextureRect = f.get_meta("retrato")
			f.visible = usadas.has(String(r.get_meta("letra")))
	nome_alvo = _criar_info()
	if info_todos:
		for e in inimigos:
			e.info = _criar_info_compacta(e.barra, e.nome)
		nome_alvo.visible = false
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
func _criar_info_compacta(barra: Control, nome: String) -> Control:
	var info := Control.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(info)
	_contorno(_texto(info, nome, Vector2(-72, -30), f_nome, 22, Color(0.98, 0.94, 0.86), true, HORIZONTAL_ALIGNMENT_LEFT, 320), 7)
	_img(info, _tex("barra_dourada"), Vector2(78, -3), Vector2(22, 19))
	for j in 2:
		_contorno(_texto(info, "?", Vector2(106 + j * 20, -10), f_negrito, 22, Color(0.97, 0.92, 0.82), true), 6)
	return info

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
		"profundezas": "das Profundezas", "mares": "das Marés", "coral": "de Coral"}
	var palavras := []
	for w in r.split(" ", false):
		var lw := String(w).to_lower()
		palavras.append(acentos[lw] if acentos.has(lw) else String(w).capitalize())
	var nome := " ".join(palavras)
	if nome == "Tritão Rei":
		nome = "Rei Tritão"
	return nome

func _mudar_alvo(d: int) -> void:
	if inimigos.is_empty():
		return
	alvo = posmod(alvo + d, inimigos.size())
	(nome_alvo.get_child(0) as Label).text = inimigos[alvo].nome

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		for e in inimigos:
			var p: Vector3 = e.no3d.global_position
			e.barra.position = cam.unproject_position(p + Vector3(0, -0.15, 0.6))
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
	if cursor:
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
	(c.lbl_hp as Label).add_theme_color_override("font_color", VERMELHO_HP if ferido else VERDE_HP)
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
	var cam_ferido := "res://assets/herois/%s/retratos/%s_ferido.png" % [hd.id, hd.id]
	if ferido and ResourceLoader.exists(cam_ferido):
		(c.retrato as TextureRect).texture = load(cam_ferido)
	else:
		(c.retrato as TextureRect).texture = _rosto(hd.id)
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
				(p.get_meta("sb") as StyleBoxFlat).bg_color = Color(0.45, 0.85, 0.2) if k < int(hc.especial) else Color(0.25, 0.2, 0.15, 0.35)
				k += 1
		hc.limite = fmod(float(hc.limite) + 0.12, 1.05)
		c.m_lim.set_shader_parameter("preenchido", minf(hc.limite, 1.0))
		c.m_lim.set_shader_parameter("brilho", 0.45 if hc.limite >= 1.0 else 0.0)
		c.m_rolo.set_shader_parameter("preenchido", minf(hc.limite, 1.0))
		c.m_rolo.set_shader_parameter("brilho", 0.35 if hc.limite >= 1.0 else 0.0)
		(c.n_ult as Label).text = "MÁX" if hc.limite >= 1.0 else "%d%%" % int(hc.limite * 100)
		passo += 1
