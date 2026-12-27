@tool
class_name MenuPrincipal
extends Control
## Menu inicial "A Saga dos Falidos" (scenes/menu/menu_principal.tscn).
## Todas as telas (Principal, Opções, Créditos) são nós da cena, visíveis no
## editor; este script só liga os botões às ações e mostra uma tela por vez.
## O visual dos botões vem do tema assets/temas/tema_menu.tres.

## Quem guarda o grupo e a música. Em jogo são os autoloads; os testes injetam outros.
var party: Node
var audio: Node

var tela_atual: String = "principal"
var mensagem: String = ""

var _telas: Dictionary = {}
var _rotulo_mensagem: Label
var _construido: bool = false


func _ready() -> void:
	# @tool só para os testes rodarem dentro do editor; ao editar a cena, nada roda.
	if Engine.is_editor_hint():
		return
	if party == null:
		party = PartyState
	if audio == null:
		audio = AudioManager
	if GameSettings.tela_cheia():
		GameSettings.aplicar_tela_cheia()
	if audio != null:
		audio.parar()  # o menu não tem trilha (como no Python)
	construir()
	mostrar("principal")


## Liga os botões da cena às ações. Funciona também fora da árvore (testes).
func construir() -> void:
	if _construido:
		return
	_construido = true
	_telas = {
		"principal": %TelaPrincipal,
		"opcoes": %TelaOpcoes,
		"creditos": %TelaCreditos,
	}
	_rotulo_mensagem = %Mensagem
	(%BotaoNovoJogo as Button).pressed.connect(novo_jogo)
	(%BotaoContinuar as Button).pressed.connect(continuar_jogo)
	(%BotaoOpcoes as Button).pressed.connect(mostrar.bind("opcoes"))
	(%BotaoCreditos as Button).pressed.connect(mostrar.bind("creditos"))
	(%BotaoSair as Button).pressed.connect(sair)
	(%BotaoMusica as Button).pressed.connect(_ao_alternar_musica)
	(%SliderVolume as HSlider).value_changed.connect(func(valor: float) -> void: audio.definir_volume(valor))
	(%BotaoTelaCheia as Button).pressed.connect(_ao_alternar_tela_cheia)
	(%BotaoVoltarOpcoes as Button).pressed.connect(mostrar.bind("principal"))
	(%BotaoVoltarCreditos as Button).pressed.connect(mostrar.bind("principal"))


# ----------------------------------------------------------------------------
# Telas
# ----------------------------------------------------------------------------

func tela(nome: String) -> Control:
	return _telas.get(nome)


## Mostra uma tela e esconde as outras.
func mostrar(nome: String) -> void:
	if not _telas.has(nome):
		nome = "principal"
	tela_atual = nome
	for chave in _telas:
		(_telas[chave] as Control).visible = chave == nome
	_rotulo_mensagem.text = mensagem
	mensagem = ""
	match nome:
		"principal":
			_atualizar_principal()
		"opcoes":
			_atualizar_opcoes()
	var botoes := _botoes_da_tela()
	if not botoes.is_empty() and is_inside_tree():
		botoes[0].grab_focus.call_deferred()


func _atualizar_principal() -> void:
	var continuar := %BotaoContinuar as Button
	continuar.disabled = not party.existe_save()
	continuar.tooltip_text = "nenhuma partida em andamento" if continuar.disabled else ""


func _atualizar_opcoes() -> void:
	(%BotaoMusica as Button).text = "Música: %s" % ("Ligada" if audio.musica_ligada() else "Desligada")
	(%SliderVolume as HSlider).set_value_no_signal(audio.volume)
	(%BotaoTelaCheia as Button).text = "Tela cheia: %s" % ("Sim" if GameSettings.tela_cheia() else "Não")


func _botoes_da_tela() -> Array[Button]:
	var botoes: Array[Button] = []
	for filho in tela(tela_atual).get_children():
		if filho is Button:
			botoes.append(filho)
	return botoes


## Textos dos botões da tela atual (usado nos testes).
func textos_dos_botoes() -> Array[String]:
	var textos: Array[String] = []
	for b in _botoes_da_tela():
		textos.append(b.text)
	return textos


func botao_por_texto(texto: String) -> Button:
	for b in _botoes_da_tela():
		if b.text == texto:
			return b
	return null


# ----------------------------------------------------------------------------
# Ações
# ----------------------------------------------------------------------------

## Começa uma partida do zero, direto no mapa de exploração (como no Final
## Fantasy: a aventura começa andando pelo mundo, não numa luta solta).
## O save antigo só é sobrescrito na primeira vitória.
func novo_jogo() -> void:
	party.resetar()
	party.autosave = true
	_entrar_na_exploracao()


## Carrega o grupo salvo e entra no mapa de exploração. Devolve false se não deu.
func continuar_jogo() -> bool:
	var regras := BattleFactory.carregar_regras()
	if not party.carregar(regras, CombatRng.new()):
		mensagem = "Não foi possível carregar o jogo salvo."
		mostrar("principal")
		return false
	party.autosave = true
	_entrar_na_exploracao()
	return true


## Vai para o mapa de exploração com todos os inimigos de volta (partida nova).
func _entrar_na_exploracao() -> void:
	if is_inside_tree():
		Encontro.reiniciar()  # mapa novo: todos os inimigos de volta
		get_tree().change_scene_to_file(GameSettings.CENA_EXPLORACAO)


func sair() -> void:
	if is_inside_tree():
		get_tree().quit()


func _ao_alternar_musica() -> void:
	audio.alternar_musica()
	mostrar("opcoes")


func _ao_alternar_tela_cheia() -> void:
	GameSettings.definir_tela_cheia(not GameSettings.tela_cheia())
	GameSettings.aplicar_tela_cheia()
	mostrar("opcoes")


func _unhandled_key_input(evento: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var tecla := evento as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE and tela_atual != "principal":
		mostrar("principal")
		get_viewport().set_input_as_handled()
