extends Control
## Etapa 3: cena de batalha minima. Retangulos coloridos no lugar da arte,
## barras de HP/ATB/PA, menu de acoes, numeros de dano e log.
## Toda a regra de combate fica no BattleManager; aqui so desenhamos e
## repassamos os cliques do jogador.

const Acao = BattleManager.Acao

## Multiplica o tempo da barra ATB (2.0 = luta duas vezes mais rapida).
@export var velocidade_jogo: float = 1.0

const COR_FUNDO := Color(0.09, 0.10, 0.14)
const CARTA_LARGURA := 330.0
const CARTA_ALTURA := 100.0
const COR_SELECAO_HEROI := Color(1.0, 0.9, 0.3)
const COR_SELECAO_ALVO := Color(1.0, 0.35, 0.25)


## Barra simples (fundo escuro + preenchimento), com tamanho exato.
class Barra:
	extends Control
	var cor: Color = Color.WHITE
	var max_value: float = 1.0:
		set(valor):
			max_value = valor
			queue_redraw()
	var value: float = 0.0:
		set(valor):
			value = valor
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.07))
		var proporcao := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * proporcao, size.y)), cor)


## Tudo que a cena precisa de um combatente na tela.
class VistaCombatente:
	extends RefCounted
	var dados: Combatant
	var raiz: Control
	var selecao: ColorRect
	var retangulo: ColorRect
	var nome: Label
	var hp_barra: Barra
	var hp_texto: Label
	var atb_barra: Barra
	var pa_barra: Barra
	var extra: Label
	var botao_alvo: Button


var regras: CombatRules
var herois: Array[Hero] = []
var batalha: BattleManager
var vistas: Array[VistaCombatente] = []
## Acao escolhida que ainda espera o jogador clicar no alvo (-1 = nenhuma).
var acao_pendente: int = -1

var _camada_cartas: Control
var _camada_numeros: Control
var _rotulo_turno: Label
var _rotulo_dica: Label
var _log: RichTextLabel
var _botoes: Dictionary = {}
var _overlay: Control
var _overlay_texto: Label


func _ready() -> void:
	regras = BattleFactory.carregar_regras()
	_construir_interface()
	_nova_batalha(true)


func _process(delta: float) -> void:
	if batalha == null:
		return
	batalha.avancar(delta * velocidade_jogo)
	_atualizar_vistas()


# ----------------------------------------------------------------------------
# Interface
# ----------------------------------------------------------------------------

func _construir_interface() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var fundo := ColorRect.new()
	fundo.color = COR_FUNDO
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)

	_camada_cartas = Control.new()
	_camada_cartas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camada_cartas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_camada_cartas)

	_camada_numeros = Control.new()
	_camada_numeros.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camada_numeros.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_camada_numeros)

	# Painel de baixo: menu de acoes (esquerda) e log (direita).
	var painel := PanelContainer.new()
	painel.anchor_left = 0.0
	painel.anchor_right = 1.0
	painel.anchor_top = 1.0
	painel.anchor_bottom = 1.0
	painel.offset_left = 10.0
	painel.offset_right = -10.0
	painel.offset_top = -200.0
	painel.offset_bottom = -10.0
	add_child(painel)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 16)
	painel.add_child(linha)

	var menu := VBoxContainer.new()
	menu.custom_minimum_size = Vector2(440, 0)
	linha.add_child(menu)

	_rotulo_turno = Label.new()
	_rotulo_turno.add_theme_font_size_override("font_size", 18)
	menu.add_child(_rotulo_turno)

	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 6)
	grade.add_theme_constant_override("v_separation", 6)
	menu.add_child(grade)
	for acao in [Acao.ATACAR, Acao.HABILIDADE_ESPECIAL, Acao.SEGUNDA_HABILIDADE, Acao.ULTIMATE, Acao.POCAO, Acao.DEFENDER]:
		var botao := Button.new()
		botao.custom_minimum_size = Vector2(140, 48)
		botao.pressed.connect(_ao_clicar_acao.bind(acao))
		grade.add_child(botao)
		_botoes[acao] = botao

	_rotulo_dica = Label.new()
	_rotulo_dica.add_theme_font_size_override("font_size", 13)
	_rotulo_dica.modulate = Color(1, 1, 1, 0.7)
	menu.add_child(_rotulo_dica)

	_log = RichTextLabel.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 14)
	linha.add_child(_log)

	# Tela de fim de luta.
	_overlay = ColorRect.new()
	(_overlay as ColorRect).color = Color(0, 0, 0, 0.65)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(centro)
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 16)
	centro.add_child(caixa)
	_overlay_texto = Label.new()
	_overlay_texto.add_theme_font_size_override("font_size", 56)
	_overlay_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(_overlay_texto)
	var nova := Button.new()
	nova.text = "Nova batalha"
	nova.custom_minimum_size = Vector2(220, 52)
	nova.pressed.connect(_ao_clicar_nova_batalha)
	caixa.add_child(nova)


func _nova_barra(raiz: Control, pos: Vector2, tamanho: Vector2, cor: Color) -> Barra:
	var barra := Barra.new()
	barra.position = pos
	barra.size = tamanho
	barra.cor = cor
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(barra)
	return barra


func _nova_etiqueta(raiz: Control, pos: Vector2, tamanho_fonte: int) -> Label:
	var rotulo := Label.new()
	rotulo.position = pos
	rotulo.add_theme_font_size_override("font_size", tamanho_fonte)
	raiz.add_child(rotulo)
	return rotulo


func _criar_vista(combatente: Combatant, pos: Vector2, cor: Color) -> VistaCombatente:
	var v := VistaCombatente.new()
	v.dados = combatente
	var eh_heroi := combatente is Hero

	v.raiz = Control.new()
	v.raiz.position = pos
	v.raiz.size = Vector2(CARTA_LARGURA, CARTA_ALTURA)
	_camada_cartas.add_child(v.raiz)

	v.selecao = ColorRect.new()
	v.selecao.position = Vector2(-4, -4)
	v.selecao.size = Vector2(80, 80)
	v.selecao.visible = false
	v.raiz.add_child(v.selecao)

	v.retangulo = ColorRect.new()
	v.retangulo.size = Vector2(72, 72)
	v.retangulo.color = cor
	v.raiz.add_child(v.retangulo)

	v.nome = _nova_etiqueta(v.raiz, Vector2(82, -4), 16)
	v.hp_barra = _nova_barra(v.raiz, Vector2(82, 22), Vector2(180, 18), Color(0.8, 0.2, 0.2))
	v.hp_texto = _nova_etiqueta(v.raiz, Vector2(88, 21), 12)
	v.atb_barra = _nova_barra(v.raiz, Vector2(82, 46), Vector2(180, 10), Color(0.95, 0.8, 0.2))
	if eh_heroi:
		v.pa_barra = _nova_barra(v.raiz, Vector2(82, 62), Vector2(180, 10), Color(0.25, 0.5, 0.95))
		v.extra = _nova_etiqueta(v.raiz, Vector2(82, 76), 12)
	else:
		v.extra = _nova_etiqueta(v.raiz, Vector2(82, 62), 12)

	if not eh_heroi:
		v.botao_alvo = Button.new()
		v.botao_alvo.flat = true
		v.botao_alvo.size = Vector2(CARTA_LARGURA, CARTA_ALTURA)
		v.botao_alvo.disabled = true
		v.botao_alvo.pressed.connect(_ao_clicar_alvo.bind(combatente))
		v.raiz.add_child(v.botao_alvo)
	return v


func _montar_vistas() -> void:
	for v in vistas:
		v.raiz.queue_free()
	vistas.clear()
	var tela := get_viewport_rect().size
	for i in herois.size():
		var h := herois[i]
		vistas.append(_criar_vista(h, Vector2(60, 50 + i * 120), h.dados.cor_placeholder))
	for i in batalha.inimigos.size():
		var e := batalha.inimigos[i]
		vistas.append(_criar_vista(e, Vector2(tela.x - CARTA_LARGURA - 40, 50 + i * 120), e.dados.cor_placeholder))


# ----------------------------------------------------------------------------
# Ciclo da luta
# ----------------------------------------------------------------------------

func _nova_batalha(herois_novos: bool) -> void:
	if batalha != null:
		batalha.encerrar()
	var rng := CombatRng.new()
	if herois_novos or herois.is_empty():
		herois = BattleFactory.criar_herois(regras, rng)
	else:
		for h in herois:
			h.rng = rng
	var nivel := 1
	for h in herois:
		nivel = maxi(nivel, h.nivel)
	var inimigos := BattleFactory.criar_cenario(nivel, regras, rng)
	batalha = BattleFactory.criar_batalha(herois, inimigos, regras, rng)
	batalha.mensagem.connect(_ao_mensagem)
	batalha.turno_heroi_iniciado.connect(_ao_turno_heroi)
	batalha.acao_executada.connect(_ao_acao_executada)
	batalha.batalha_encerrada.connect(_ao_fim)
	acao_pendente = -1
	_log.clear()
	_overlay.visible = false
	_montar_vistas()
	_rotulo_dica.text = "Atalhos: 1 a 6. Esc cancela a escolha do alvo."
	_atualizar_menu()


func _ao_mensagem(texto: String) -> void:
	_log.append_text(texto + "\n")


func _ao_turno_heroi(_heroi: Hero) -> void:
	acao_pendente = -1
	_rotulo_dica.text = "Escolha uma ação."
	_atualizar_menu()


func _ao_acao_executada(ator: Combatant, acao: String, alvo: Combatant, dano: int) -> void:
	if alvo != null:
		var cor := Color(1.0, 0.4, 0.35) if alvo is Hero else Color(1.0, 0.95, 0.5)
		_numero(alvo, str(dano), cor)
		_piscar(alvo)
	elif acao == "pocao":
		_numero(ator, "+%d PA" % regras.recuperacao_pocao_pa, Color(0.5, 0.75, 1.0))
	elif acao == "defender":
		_numero(ator, "DEF +%d" % regras.bonus_defesa_ao_defender, Color(0.75, 0.85, 0.95))
	if ator is Hero:
		acao_pendente = -1
	_atualizar_menu()


func _ao_fim(vitoria: bool) -> void:
	_overlay_texto.text = "VITÓRIA!" if vitoria else "DERROTA"
	_overlay_texto.modulate = Color(0.5, 1.0, 0.55) if vitoria else Color(1.0, 0.4, 0.4)
	_overlay.visible = true
	_rotulo_dica.text = "Clique em Nova batalha para continuar."
	_atualizar_menu()


func _ao_clicar_nova_batalha() -> void:
	# Depois de uma vitoria o grupo segue com os mesmos herois (e niveis).
	_nova_batalha(batalha.estado != BattleManager.Estado.VITORIA)


# ----------------------------------------------------------------------------
# Entrada do jogador
# ----------------------------------------------------------------------------

func _ao_clicar_acao(acao: int) -> void:
	if batalha == null or batalha.heroi_ativo == null:
		return
	var precisa_alvo := acao in [Acao.ATACAR, Acao.HABILIDADE_ESPECIAL, Acao.SEGUNDA_HABILIDADE, Acao.ULTIMATE]
	if not precisa_alvo:
		_executar(acao, null)
		return
	var vivos := batalha.inimigos_vivos()
	if vivos.size() == 1:
		_executar(acao, vivos[0])
		return
	acao_pendente = acao
	_rotulo_dica.text = "Clique no inimigo que será o alvo (Esc cancela)."
	_atualizar_menu()


func _ao_clicar_alvo(alvo: Combatant) -> void:
	if acao_pendente < 0 or not alvo.esta_vivo():
		return
	var acao := acao_pendente
	acao_pendente = -1
	_executar(acao, alvo)


func _executar(acao: int, alvo: Combatant) -> void:
	if not batalha.executar_acao(acao as Acao, alvo):
		_rotulo_dica.text = "Essa ação não pode ser usada agora."
	acao_pendente = -1
	_atualizar_menu()


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if tecla.keycode == KEY_ESCAPE:
		acao_pendente = -1
		_rotulo_dica.text = "Escolha uma ação."
		_atualizar_menu()
		return
	var acoes := [Acao.ATACAR, Acao.HABILIDADE_ESPECIAL, Acao.SEGUNDA_HABILIDADE, Acao.ULTIMATE, Acao.POCAO, Acao.DEFENDER]
	var indice: int = tecla.keycode - KEY_1
	if indice >= 0 and indice < acoes.size():
		var botao: Button = _botoes[acoes[indice]]
		if not botao.disabled:
			_ao_clicar_acao(acoes[indice])


# ----------------------------------------------------------------------------
# Atualizacao da tela
# ----------------------------------------------------------------------------

func _atualizar_menu() -> void:
	var heroi: Hero = batalha.heroi_ativo if batalha != null else null
	var ativo := heroi != null and batalha.estado == BattleManager.Estado.EM_ANDAMENTO
	if ativo:
		_rotulo_turno.text = "Turno de %s" % heroi.nome
	elif batalha != null and batalha.estado != BattleManager.Estado.EM_ANDAMENTO:
		_rotulo_turno.text = "Luta encerrada"
	else:
		_rotulo_turno.text = "Aguardando a barra de ação..."

	var textos := {
		Acao.ATACAR: "1 Atacar",
		Acao.HABILIDADE_ESPECIAL: "2 Habilidade",
		Acao.SEGUNDA_HABILIDADE: "3 Habilidade 2",
		Acao.ULTIMATE: "4 Ultimate",
		Acao.POCAO: "5 Poção de PA",
		Acao.DEFENDER: "6 Defender",
	}
	var liberado := {
		Acao.ATACAR: true, Acao.HABILIDADE_ESPECIAL: true, Acao.SEGUNDA_HABILIDADE: true,
		Acao.ULTIMATE: true, Acao.POCAO: true, Acao.DEFENDER: true,
	}
	if ativo:
		var d := heroi.dados
		textos[Acao.HABILIDADE_ESPECIAL] = "2 %s\n%d PA" % [d.habilidade_especial.nome, d.habilidade_especial.custo_pa]
		textos[Acao.SEGUNDA_HABILIDADE] = "3 %s\n%d PA" % [d.segunda_habilidade.nome, d.segunda_habilidade.custo_pa]
		textos[Acao.ULTIMATE] = "4 Ultimate\n%s" % d.ultimate.nome
		textos[Acao.POCAO] = "5 Poção de PA\n(x%d)" % heroi.pocoes
		liberado[Acao.HABILIDADE_ESPECIAL] = heroi.pa >= d.habilidade_especial.custo_pa
		liberado[Acao.SEGUNDA_HABILIDADE] = heroi.nivel >= d.segunda_habilidade.nivel_minimo and heroi.pa >= d.segunda_habilidade.custo_pa
		liberado[Acao.ULTIMATE] = heroi.ultimate_disponivel()
		liberado[Acao.POCAO] = heroi.pocoes > 0 and heroi.pa < heroi.pa_max
	for acao in _botoes:
		var botao: Button = _botoes[acao]
		botao.text = textos[acao]
		botao.disabled = not (ativo and acao_pendente < 0 and liberado[acao])


func _atualizar_vistas() -> void:
	for v in vistas:
		var c := v.dados
		v.hp_barra.max_value = c.hp_max
		v.hp_barra.value = c.hp
		v.hp_texto.text = "HP %d/%d" % [c.hp, c.hp_max]
		v.atb_barra.max_value = c.atb_max
		v.atb_barra.value = c.atb
		var nome := c.nome
		var vivo := c.esta_vivo()
		if c is Hero:
			var h := c as Hero
			nome = "%s Lv.%d" % [h.nome, h.nivel]
			v.pa_barra.max_value = h.pa_max
			v.pa_barra.value = h.pa
			v.extra.text = "PA %d/%d   Poções %d" % [h.pa, h.pa_max, h.pocoes]
		else:
			v.extra.text = "ATQ %d  DEF %d" % [c.ataque, c.defesa_total()]
		if c.defesa_bonus > 0:
			nome += " [DEF]"
		v.nome.text = nome
		v.raiz.modulate = Color(1, 1, 1, 1) if vivo else Color(1, 1, 1, 0.3)
		var ativo := batalha.heroi_ativo == c
		var alvo_possivel := acao_pendente >= 0 and c is Enemy and vivo
		v.selecao.visible = ativo or alvo_possivel
		v.selecao.color = COR_SELECAO_HEROI if ativo else COR_SELECAO_ALVO
		if v.botao_alvo != null:
			v.botao_alvo.disabled = not alvo_possivel


func _vista_de(combatente: Combatant) -> VistaCombatente:
	for v in vistas:
		if v.dados == combatente:
			return v
	return null


func _numero(combatente: Combatant, texto: String, cor: Color) -> void:
	var v := _vista_de(combatente)
	if v == null:
		return
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.add_theme_font_size_override("font_size", 30)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
	rotulo.add_theme_constant_override("outline_size", 6)
	rotulo.position = v.raiz.global_position + Vector2(14, -6)
	_camada_numeros.add_child(rotulo)
	var tween := rotulo.create_tween()
	tween.set_parallel(true)
	tween.tween_property(rotulo, "position:y", rotulo.position.y - 54.0, 0.9)
	tween.tween_property(rotulo, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tween.finished.connect(rotulo.queue_free)


func _piscar(combatente: Combatant) -> void:
	var v := _vista_de(combatente)
	if v == null:
		return
	v.retangulo.modulate = Color(3, 3, 3)
	var tween := v.retangulo.create_tween()
	tween.tween_property(v.retangulo, "modulate", Color(1, 1, 1), 0.3)
