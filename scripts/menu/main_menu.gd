class_name MainMenu
extends Control
## Etapa 7: menu inicial "A Saga dos Falidos" (equivale ao menu_inicial.py).
## Telas: principal (Novo jogo, Continuar, Opcoes, Creditos, Sair), opcoes e creditos.
## Os botoes sao criados por codigo; setas/Tab + Enter e o mouse funcionam, Esc volta.

const CAMINHOS_FUNDO := ["res://assets/menu/fundo_menu.jpg", "res://assets/menu/fundo_menu.png"]
const TITULO := "A Saga dos Falidos"
const SUBTITULO := "Crônicas de Eldoria"
const CREDITOS := [
	["Equipe", ["Antonio Cezar", "Guilherme Machado", "Diego", "Lucas Soares"]],
	["Projeto", ["Projeto de Extensão — APS 2"]],
]

const COR_OURO := Color(0.91, 0.73, 0.36)
const COR_OURO_CLARO := Color(1.0, 0.93, 0.67)
const COR_CONTORNO := Color(0.11, 0.05, 0.02)
const COR_TEXTO := Color(0.93, 0.89, 0.81)

## Quem guarda o grupo e a musica. Em jogo sao os autoloads; os testes injetam outros.
var party: Node
var audio: Node

var tela_atual: String = "principal"
var mensagem: String = ""

var _caixa: VBoxContainer
var _rotulo_mensagem: Label
var _botoes: Array[Button] = []


func _ready() -> void:
	if party == null:
		party = PartyState
	if audio == null:
		audio = AudioManager
	if GameSettings.tela_cheia():
		GameSettings.aplicar_tela_cheia()
	if audio != null:
		audio.parar()  # o menu nao tem trilha (como no Python)
	construir()
	mostrar("principal")


## Monta fundo, titulo e a caixa onde os botoes de cada tela entram.
func construir() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_montar_fundo()

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	centro.add_child(coluna)

	coluna.add_child(_rotulo(TITULO, 64, COR_OURO_CLARO, 12))
	coluna.add_child(_rotulo(SUBTITULO, 24, COR_OURO, 6))
	var espaco := Control.new()
	espaco.custom_minimum_size = Vector2(0, 36)
	coluna.add_child(espaco)

	_caixa = VBoxContainer.new()
	_caixa.add_theme_constant_override("separation", 10)
	_caixa.custom_minimum_size = Vector2(400, 0)
	coluna.add_child(_caixa)

	_rotulo_mensagem = _rotulo("", 16, Color(1.0, 0.6, 0.5), 4)
	coluna.add_child(_rotulo_mensagem)


func _montar_fundo() -> void:
	var textura: Texture2D = null
	for caminho in CAMINHOS_FUNDO:
		if ResourceLoader.exists(caminho):
			textura = load(caminho) as Texture2D
			break
	if textura != null:
		var imagem := TextureRect.new()
		imagem.texture = textura
		imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		imagem.set_anchors_preset(Control.PRESET_FULL_RECT)
		imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(imagem)
	else:
		var cor := ColorRect.new()
		cor.color = Color(0.05, 0.06, 0.10)
		cor.set_anchors_preset(Control.PRESET_FULL_RECT)
		cor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cor)
	# Escurece para o texto ficar legivel sobre a arte.
	var sombra := ColorRect.new()
	sombra.color = Color(0, 0, 0, 0.5 if textura != null else 0.0)
	sombra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sombra)


# ----------------------------------------------------------------------------
# Telas
# ----------------------------------------------------------------------------

func mostrar(tela: String) -> void:
	tela_atual = tela
	for filho in _caixa.get_children():
		_caixa.remove_child(filho)
		filho.queue_free()
	_botoes.clear()
	_rotulo_mensagem.text = mensagem
	mensagem = ""
	match tela:
		"opcoes":
			_montar_opcoes()
		"creditos":
			_montar_creditos()
		_:
			tela_atual = "principal"
			_montar_principal()
	if not _botoes.is_empty() and is_inside_tree():
		_botoes[0].grab_focus.call_deferred()


func _montar_principal() -> void:
	_botao("NOVO JOGO", novo_jogo)
	var continuar := _botao("CONTINUAR", continuar_jogo)
	if not party.existe_save():
		continuar.disabled = true
		continuar.tooltip_text = "nenhuma partida em andamento"
	_botao("OPÇÕES", mostrar.bind("opcoes"))
	_botao("CRÉDITOS", mostrar.bind("creditos"))
	_botao("SAIR", sair)


func _montar_opcoes() -> void:
	var musica := _botao("Música: %s" % ("Ligada" if audio.musica_ligada() else "Desligada"), _ao_alternar_musica)
	musica.name = "BotaoMusica"

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	_caixa.add_child(linha)
	linha.add_child(_rotulo("Volume", 18, COR_TEXTO, 3))
	var slider := HSlider.new()
	slider.name = "SliderVolume"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = audio.volume
	slider.custom_minimum_size = Vector2(260, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(audio.definir_volume)
	linha.add_child(slider)

	var cheia := _botao("Tela cheia: %s" % ("Sim" if GameSettings.tela_cheia() else "Não"), _ao_alternar_tela_cheia)
	cheia.name = "BotaoTelaCheia"
	var visual := _botao("Visual da batalha: %s" % ("HD-2D" if GameSettings.batalha_3d() else "2D"), _ao_alternar_visual)
	visual.name = "BotaoVisual"
	_botao("VOLTAR", mostrar.bind("principal"))


func _montar_creditos() -> void:
	for bloco in CREDITOS:
		_caixa.add_child(_rotulo(bloco[0], 22, COR_OURO, 4))
		for nome in bloco[1]:
			_caixa.add_child(_rotulo(nome, 18, COR_TEXTO, 3))
	_botao("VOLTAR", mostrar.bind("principal"))


## Textos dos botoes da tela atual (usado nos testes).
func textos_dos_botoes() -> Array[String]:
	var textos: Array[String] = []
	for b in _botoes:
		textos.append(b.text)
	return textos


func botao_por_texto(texto: String) -> Button:
	for b in _botoes:
		if b.text == texto:
			return b
	return null


# ----------------------------------------------------------------------------
# Acoes
# ----------------------------------------------------------------------------

## Comeca uma partida do zero. O save antigo so e sobrescrito na primeira vitoria.
func novo_jogo() -> void:
	party.resetar()
	party.autosave = true
	_entrar_na_batalha()


## Carrega o grupo salvo e entra na batalha. Devolve false se nao deu.
func continuar_jogo() -> bool:
	var regras := BattleFactory.carregar_regras()
	if not party.carregar(regras, CombatRng.new()):
		mensagem = "Não foi possível carregar o jogo salvo."
		mostrar("principal")
		return false
	party.autosave = true
	_entrar_na_batalha()
	return true


func sair() -> void:
	if is_inside_tree():
		get_tree().quit()


func _entrar_na_batalha() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(GameSettings.cena_batalha())


func _ao_alternar_musica() -> void:
	audio.alternar_musica()
	mostrar("opcoes")


func _ao_alternar_tela_cheia() -> void:
	GameSettings.definir_tela_cheia(not GameSettings.tela_cheia())
	GameSettings.aplicar_tela_cheia()
	mostrar("opcoes")


func _ao_alternar_visual() -> void:
	GameSettings.definir_batalha_3d(not GameSettings.batalha_3d())
	mostrar("opcoes")


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE and tela_atual != "principal":
		mostrar("principal")
		get_viewport().set_input_as_handled()


# ----------------------------------------------------------------------------
# Visual
# ----------------------------------------------------------------------------

func _rotulo(texto: String, tamanho: int, cor: Color, contorno: int) -> Label:
	var r := Label.new()
	r.text = texto
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_theme_font_size_override("font_size", tamanho)
	r.add_theme_color_override("font_color", cor)
	r.add_theme_color_override("font_outline_color", COR_CONTORNO)
	r.add_theme_constant_override("outline_size", contorno)
	return r


func _botao(texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(400, 52)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", COR_TEXTO)
	b.add_theme_color_override("font_hover_color", COR_OURO_CLARO)
	b.add_theme_color_override("font_focus_color", COR_OURO_CLARO)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.49, 0.46))
	b.add_theme_stylebox_override("normal", _estilo(Color(0.10, 0.07, 0.04, 0.85), COR_OURO.darkened(0.45)))
	b.add_theme_stylebox_override("hover", _estilo(Color(0.22, 0.14, 0.05, 0.92), COR_OURO))
	b.add_theme_stylebox_override("focus", _estilo(Color(0.22, 0.14, 0.05, 0.92), COR_OURO_CLARO))
	b.add_theme_stylebox_override("pressed", _estilo(Color(0.30, 0.19, 0.06, 0.95), COR_OURO_CLARO))
	b.add_theme_stylebox_override("disabled", _estilo(Color(0.08, 0.07, 0.06, 0.7), Color(0.25, 0.24, 0.22)))
	b.pressed.connect(acao)
	_caixa.add_child(b)
	_botoes.append(b)
	return b


func _estilo(fundo: Color, borda: Color) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = fundo
	e.border_color = borda
	e.set_border_width_all(2)
	e.set_corner_radius_all(6)
	return e
