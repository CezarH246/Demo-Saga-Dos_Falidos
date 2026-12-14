class_name BattleScene
extends Control
## Etapa 4: cena de batalha com sprites, animacoes e efeitos.
## Esta e a versao 2D e tambem a CLASSE BASE da versao 3D (battle_scene_3d.gd):
## a logica, o menu e a fila de apresentacao ficam aqui; a versao 3D so troca
## os metodos de "palco" (_construir_cenario, _novo_ator, _adicionar_ator,
## _efeito, _projetil, _numero, _ajustar_campo, _atualizar_atores).
## Toda a regra de combate fica no BattleManager, que resolve cada acao na hora.
## Aqui cada acao vira um EVENTO numa fila e e apresentada com calma: animacao
## do heroi, efeito, e so no momento do golpe a barra de HP desce e o numero
## de dano aparece. Enquanto a fila roda, o tempo do ATB e o menu ficam parados.

const Acao = BattleManager.Acao

## Multiplica o tempo da barra ATB (2.0 = luta duas vezes mais rapida).
@export var velocidade_jogo: float = 1.0
## Multiplica a velocidade de todas as animacoes (2.0 = metade do tempo).
@export var velocidade_animacao: float = 1.0

const CAMPO := Vector2(1280.0, 720.0)
const CAMINHO_FUNDO := "res://assets/battle/fundo/docas_batalha.jpg"
const CAMINHO_EFEITOS := "res://data/sprites/efeitos.tres"
const COR_FUNDO := Color(0.09, 0.10, 0.14)
## Posicoes (centro do corpo) herdadas do prototipo.
const POS_HEROIS := {"Guilherme": Vector2(135, 420), "Cezar": Vector2(350, 320), "Lucas": Vector2(565, 405)}
const POS_HEROIS_ORDEM := [Vector2(135, 420), Vector2(350, 320), Vector2(565, 405)]
const POS_INIMIGOS := [Vector2(810, 430), Vector2(990, 225), Vector2(1170, 430)]
const POS_CHEFE := Vector2(930, 330)


## Uma acao ja resolvida pela logica, esperando a vez de ser mostrada.
class Evento:
	extends RefCounted
	var ator: Combatant
	var acao: String = ""
	var alvo: Combatant
	var dano: int = 0
	var hp_alvo_depois: int = 0
	var alvo_morreu: bool = false
	var pa_ator_depois: int = 0
	var msgs_antes: Array[String] = []
	var msgs_depois: Array[String] = []
	var consumido: bool = false


var regras: CombatRules
var herois: Array[Hero] = []
var batalha: BattleManager
var atores: Array[BattleActor] = []
## Acao escolhida que ainda espera o jogador clicar no alvo (-1 = nenhuma).
var acao_pendente: int = -1

var _campo: Node2D
var _camada_fundo: Node2D
var _camada_atores: Node2D
var _camada_fx: Node
var _camada_numeros: Node
var _efeitos: SpriteFrames
var _rotulo_turno: Label
var _rotulo_dica: Label
var _log: RichTextLabel
var _botoes: Dictionary = {}
var _overlay: Control
var _overlay_texto: Label

var _fila: Array[Evento] = []
var _apresentando: bool = false
var _geracao: int = 0
var _fase_pre: bool = false
var _buffer_pre: Array[String] = []
var _ultimo_evento: Evento
var _fim_pendente: int = -1  # -1 nada, 0 derrota, 1 vitoria


func _ready() -> void:
	regras = BattleFactory.carregar_regras()
	if ResourceLoader.exists(CAMINHO_EFEITOS):
		_efeitos = load(CAMINHO_EFEITOS) as SpriteFrames
	_construir_interface()
	resized.connect(_ajustar_campo)
	_ajustar_campo()
	# O grupo vem do PartyState: se ja existe (vindo de outra cena), continua.
	_nova_batalha(false)


func _process(delta: float) -> void:
	if batalha == null:
		return
	if not _apresentando:
		if not _fila.is_empty():
			_processar_fila()
		elif batalha.estado == BattleManager.Estado.EM_ANDAMENTO and _fim_pendente < 0:
			batalha.avancar(delta * velocidade_jogo)
	_atualizar_atores()
	_atualizar_menu()


# ----------------------------------------------------------------------------
# Interface
# ----------------------------------------------------------------------------

func _construir_interface() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_construir_cenario()
	_construir_painel()


## O "palco": onde os combatentes, efeitos e numeros aparecem (2D aqui).
func _construir_cenario() -> void:
	var moldura := ColorRect.new()
	moldura.color = Color.BLACK
	moldura.set_anchors_preset(Control.PRESET_FULL_RECT)
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moldura)

	_campo = Node2D.new()
	add_child(_campo)
	_camada_fundo = Node2D.new()
	_campo.add_child(_camada_fundo)
	_camada_atores = Node2D.new()
	_campo.add_child(_camada_atores)
	_camada_fx = Node2D.new()
	_campo.add_child(_camada_fx)
	_camada_numeros = Node2D.new()
	_campo.add_child(_camada_numeros)

	_montar_fundo()


## Menu de acoes, log e tela de fim de luta (iguais nas versoes 2D e 3D).
func _construir_painel() -> void:
	# Painel de baixo: menu de acoes (esquerda) e log (direita).
	var painel := PanelContainer.new()
	painel.anchor_left = 0.0
	painel.anchor_right = 1.0
	painel.anchor_top = 1.0
	painel.anchor_bottom = 1.0
	painel.offset_left = 10.0
	painel.offset_right = -10.0
	painel.offset_top = -168.0
	painel.offset_bottom = -8.0
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.04, 0.05, 0.09, 0.86)
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(8.0)
	painel.add_theme_stylebox_override("panel", estilo)
	add_child(painel)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 16)
	painel.add_child(linha)

	var menu := VBoxContainer.new()
	menu.custom_minimum_size = Vector2(440, 0)
	linha.add_child(menu)

	_rotulo_turno = Label.new()
	_rotulo_turno.add_theme_font_size_override("font_size", 16)
	menu.add_child(_rotulo_turno)

	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 6)
	grade.add_theme_constant_override("v_separation", 6)
	menu.add_child(grade)
	for acao in [Acao.ATACAR, Acao.HABILIDADE_ESPECIAL, Acao.SEGUNDA_HABILIDADE, Acao.ULTIMATE, Acao.POCAO, Acao.DEFENDER]:
		var botao := Button.new()
		botao.custom_minimum_size = Vector2(140, 42)
		botao.pressed.connect(_ao_clicar_acao.bind(acao))
		grade.add_child(botao)
		_botoes[acao] = botao

	_rotulo_dica = Label.new()
	_rotulo_dica.add_theme_font_size_override("font_size", 12)
	_rotulo_dica.modulate = Color(1, 1, 1, 0.7)
	menu.add_child(_rotulo_dica)

	_log = RichTextLabel.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 13)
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
	var ao_menu := Button.new()
	ao_menu.text = "Menu principal"
	ao_menu.custom_minimum_size = Vector2(220, 44)
	ao_menu.pressed.connect(_ao_clicar_menu)
	caixa.add_child(ao_menu)

	# Botao pequeno no canto para sair da luta a qualquer momento.
	var canto := Button.new()
	canto.text = "Menu"
	canto.focus_mode = Control.FOCUS_NONE
	canto.anchor_left = 1.0
	canto.anchor_right = 1.0
	canto.offset_left = -84.0
	canto.offset_right = -10.0
	canto.offset_top = 10.0
	canto.offset_bottom = 42.0
	canto.pressed.connect(_ao_clicar_menu)
	add_child(canto)


func _montar_fundo() -> void:
	if ResourceLoader.exists(CAMINHO_FUNDO):
		var textura := load(CAMINHO_FUNDO) as Texture2D
		if textura != null:
			var fundo := Sprite2D.new()
			fundo.texture = textura
			fundo.position = CAMPO / 2.0
			var escala := maxf(CAMPO.x / textura.get_width(), CAMPO.y / textura.get_height())
			fundo.scale = Vector2(escala, escala)
			_camada_fundo.add_child(fundo)
			return
	var cor := ColorRect.new()
	cor.color = COR_FUNDO
	cor.size = CAMPO
	_camada_fundo.add_child(cor)


## O campo de batalha e desenhado em 1280x720 e escalado para caber na janela.
func _ajustar_campo() -> void:
	if _campo == null:
		return
	var s := minf(size.x / CAMPO.x, size.y / CAMPO.y)
	_campo.scale = Vector2(s, s)
	_campo.position = (size - CAMPO * s) / 2.0


func _montar_atores() -> void:
	for a in atores:
		a.queue_free()
	atores.clear()
	var inimigos := batalha.inimigos
	for i in herois.size():
		var h := herois[i]
		var pos: Vector2 = POS_HEROIS_ORDEM[mini(i, POS_HEROIS_ORDEM.size() - 1)]
		for nome in POS_HEROIS:
			if h.nome.begins_with(nome):
				pos = POS_HEROIS[nome]
		_criar_ator(h, pos, h.dados.escala, h.dados.sprite_frames, h.dados.altura_corpo_sprite, h.dados.deslocamento_pes, h.dados.cor_placeholder)
	for i in inimigos.size():
		var e := inimigos[i]
		var pos: Vector2 = POS_CHEFE if inimigos.size() == 1 else POS_INIMIGOS[mini(i, POS_INIMIGOS.size() - 1)]
		_criar_ator(e, pos, e.dados.escala, e.dados.sprite_frames, e.dados.altura_corpo_sprite, e.dados.deslocamento_pes, e.dados.cor_placeholder)


func _criar_ator(c: Combatant, pos: Vector2, escala: float, frames: SpriteFrames, altura_arte: float, desl_pes: float, cor: Color) -> void:
	var ator := _novo_ator()
	ator.configurar(c, regras.altura_corpo_base * escala, frames, altura_arte, desl_pes, cor)
	ator.pos = pos
	ator.pos_base = pos
	_adicionar_ator(ator)
	atores.append(ator)
	if ator.botao_alvo != null:
		ator.botao_alvo.pressed.connect(_ao_clicar_alvo.bind(c))


## Gancho do palco: que tipo de ator criar (a versao 3D devolve um BattleActor3D).
func _novo_ator() -> BattleActor:
	return BattleActor.new()


## Gancho do palco: coloca o ator na cena.
func _adicionar_ator(ator: BattleActor) -> void:
	_camada_atores.add_child(ator)


func _ator_de(combatente: Combatant) -> BattleActor:
	if combatente == null:
		return null
	for a in atores:
		if a.dados == combatente:
			return a
	return null


# ----------------------------------------------------------------------------
# Ciclo da luta
# ----------------------------------------------------------------------------

func _nova_batalha(herois_novos: bool) -> void:
	_geracao += 1
	if batalha != null:
		batalha.encerrar()
	_fila.clear()
	_apresentando = false
	_fase_pre = false
	_buffer_pre.clear()
	_ultimo_evento = null
	_fim_pendente = -1
	for n in _camada_fx.get_children():
		n.queue_free()
	for n in _camada_numeros.get_children():
		n.queue_free()
	var rng := CombatRng.new()
	if herois_novos:
		PartyState.resetar()
	herois = PartyState.obter_grupo(regras, rng)
	var nivel := 1
	for h in herois:
		nivel = maxi(nivel, h.nivel)
	var inimigos := BattleFactory.criar_cenario(nivel, regras, rng)
	batalha = BattleFactory.criar_batalha(herois, inimigos, regras, rng)
	batalha.mensagem.connect(_ao_mensagem)
	batalha.turno_heroi_iniciado.connect(_ao_turno_heroi)
	batalha.acao_iniciando.connect(_ao_acao_iniciando)
	batalha.acao_executada.connect(_ao_acao_executada)
	batalha.batalha_encerrada.connect(_ao_fim)
	acao_pendente = -1
	_log.clear()
	_overlay.visible = false
	_montar_atores()
	# Musica do momento: chefe (inimigo sozinho) ou batalha comum.
	if inimigos.size() == 1:
		AudioManager.tocar_musica_boss()
	else:
		AudioManager.tocar_musica_batalha()
	_rotulo_dica.text = "Atalhos: 1 a 6. Esc cancela a escolha do alvo. M liga/desliga a música."


func _ocupado() -> bool:
	return _apresentando or not _fila.is_empty()


func _log_linha(texto: String) -> void:
	_log.append_text(texto + "\n")


func _ao_mensagem(texto: String) -> void:
	if _fase_pre:
		_buffer_pre.append(texto)
	elif _ultimo_evento != null and not _ultimo_evento.consumido:
		_ultimo_evento.msgs_depois.append(texto)
	else:
		_log_linha(texto)


func _ao_acao_iniciando(_ator: Combatant) -> void:
	_fase_pre = true


func _ao_turno_heroi(_heroi: Hero) -> void:
	acao_pendente = -1
	_rotulo_dica.text = "Escolha uma ação."


func _ao_acao_executada(ator: Combatant, acao: String, alvo: Combatant, dano: int) -> void:
	var ev := Evento.new()
	ev.ator = ator
	ev.acao = acao
	ev.alvo = alvo
	ev.dano = dano
	if alvo != null:
		ev.hp_alvo_depois = alvo.hp
		ev.alvo_morreu = not alvo.esta_vivo()
	if ator is Hero:
		ev.pa_ator_depois = (ator as Hero).pa
		_rotulo_dica.text = ""
	ev.msgs_antes = _buffer_pre.duplicate()
	_buffer_pre.clear()
	_fase_pre = false
	_ultimo_evento = ev
	_fila.append(ev)
	if ator is Hero:
		acao_pendente = -1


func _ao_fim(vitoria: bool) -> void:
	_fim_pendente = 1 if vitoria else 0
	# Vitoria: o grupo (com XP e niveis novos) fica no PartyState.
	# Derrota: o PartyState zera e a proxima luta comeca com herois novos.
	PartyState.registrar_resultado(vitoria)
	# A musica de fim de luta so toca quando a tela de VITORIA/DERROTA aparece
	# (em _ao_drenar), depois das ultimas animacoes.


func _ao_clicar_menu() -> void:
	get_tree().change_scene_to_file(GameSettings.CENA_MENU)


func _ao_clicar_nova_batalha() -> void:
	# Depois de uma vitoria o grupo segue com os mesmos herois (e niveis);
	# depois de uma derrota o PartyState ja zerou e cria herois novos.
	_nova_batalha(false)


## Chamado quando a fila de apresentacao esvazia: a tela passa a mostrar
## os valores reais e o jogo segue (menu, proxima barra ATB ou tela final).
func _ao_drenar() -> void:
	for a in atores:
		a.ocupado = false
		a.pos = a.pos_base
		a.hp_visual = a.dados.hp
		if a.eh_heroi:
			a.pa_visual = (a.dados as Hero).pa
			a.nivel_visual = (a.dados as Hero).nivel
		if a.dados.esta_vivo():
			if not a.vivo_visual:
				a.reviver()
		elif a.vivo_visual:
			a.morrer(true)
	if _fim_pendente >= 0:
		var vitoria := _fim_pendente == 1
		_overlay_texto.text = "VITÓRIA!" if vitoria else "DERROTA"
		_overlay_texto.modulate = Color(0.5, 1.0, 0.55) if vitoria else Color(1.0, 0.4, 0.4)
		_overlay.visible = true
		if vitoria:
			AudioManager.tocar_musica_vitoria()
		else:
			AudioManager.tocar_musica_derrota()
		_rotulo_dica.text = "Clique em Nova batalha para continuar."
	elif batalha.heroi_ativo != null:
		_rotulo_dica.text = "Escolha uma ação."


# ----------------------------------------------------------------------------
# Apresentacao das acoes
# ----------------------------------------------------------------------------

func _t(segundos: float) -> float:
	return segundos / maxf(velocidade_animacao, 0.01)


func _esperar(segundos: float) -> void:
	if segundos > 0.0:
		await get_tree().create_timer(_t(segundos)).timeout


func _processar_fila() -> void:
	_apresentando = true
	var geracao := _geracao
	while not _fila.is_empty():
		var ev: Evento = _fila.pop_front()
		await _apresentar(ev, geracao)
		if geracao != _geracao:
			return
	_apresentando = false
	_ao_drenar()


func _apresentar(ev: Evento, geracao: int) -> void:
	for m in ev.msgs_antes:
		_log_linha(m)
	var ator := _ator_de(ev.ator)
	var alvo := _ator_de(ev.alvo)
	if ator != null:
		ator.ocupado = true
		if ator.eh_heroi:
			await _apresentar_heroi(ev, ator, alvo, geracao)
		else:
			await _apresentar_inimigo(ev, ator, alvo, geracao)
		if geracao != _geracao:
			return
		ator.ocupado = false
		ator.pos = ator.pos_base
	ev.consumido = true
	for m in ev.msgs_depois:
		_log_linha(m)
	await _esperar(regras.pausa_entre_acoes)


func _habilidade(heroi: Hero, acao: String) -> SkillData:
	match acao:
		"atacar":
			return heroi.dados.ataque_basico
		"especial":
			return heroi.dados.habilidade_especial
		"segunda":
			return heroi.dados.segunda_habilidade
		"ultimate":
			return heroi.dados.ultimate
	return null


func _apresentar_heroi(ev: Evento, ator: BattleActor, alvo: BattleActor, geracao: int) -> void:
	ator.pa_visual = ev.pa_ator_depois
	var heroi := ev.ator as Hero
	if ev.acao == "pocao":
		_numero(ator.pos, "+%d PA" % regras.recuperacao_pocao_pa, Color(0.5, 1.0, 1.0))
		ator.piscar()
		await _esperar(0.7)
		ator.idle(velocidade_animacao)
		return
	if ev.acao == "defender":
		_numero(ator.pos, "DEF +%d" % regras.bonus_defesa_ao_defender, Color(0.75, 0.85, 0.95))
		await _esperar(0.6)
		ator.idle(velocidade_animacao)
		return

	var hab := _habilidade(heroi, ev.acao)
	var animacao: StringName = hab.animacao if hab != null else &"ataque"
	var dur := ator.duracao(animacao)
	if dur <= 0.0:
		dur = 0.5

	# 1) Corrida ate o alvo (so habilidades com dash).
	if hab != null and hab.usa_dash and alvo != null and ator.tem_anim(&"dash"):
		var lado := signf(alvo.pos.x - ator.pos.x)
		var destino := alvo.pos + Vector2(-lado * (alvo.altura * 0.45 + 50.0), 0.0)
		ator.tocar(&"dash", velocidade_animacao)
		var ida := create_tween()
		ida.tween_property(ator, "pos", destino, _t(regras.tempo_dash)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await ida.finished
		if geracao != _geracao:
			return

	# 2) Animacao do heroi (e efeito na origem, se houver).
	if not ator.tocar(animacao, velocidade_animacao):
		ator.piscar()
	if hab != null and hab.efeito_origem != &"":
		_efeito(hab.efeito_origem, ator.pos)

	# 3) Ate o momento do golpe.
	var momento := hab.momento_impacto if hab != null else 0.5
	await _esperar(dur * momento)
	if geracao != _geracao:
		return

	# 4) Projetil voando ate o alvo.
	var voo := 0.0
	if hab != null and hab.projetil != &"" and alvo != null:
		voo = hab.tempo_projetil
		_projetil(hab.projetil, ator.pos, alvo.pos, voo)
		await _esperar(voo)
		if geracao != _geracao:
			return

	# 5) Impacto: efeito no alvo, e o dano aparece no ponto escolhido do efeito.
	var dur_efeito := 0.0
	if hab != null and hab.efeito_alvo != &"" and alvo != null:
		dur_efeito = _efeito(hab.efeito_alvo, alvo.pos)
	var antes_dano := dur_efeito * (hab.momento_dano_no_efeito if hab != null else 0.0)
	await _esperar(antes_dano)
	if geracao != _geracao:
		return
	_aplicar_dano(ev, alvo)

	# 6) Espera o que falta do efeito e da animacao do heroi.
	var falta_efeito := dur_efeito - antes_dano
	var falta_heroi := maxf(0.0, dur - dur * momento - voo - antes_dano)
	await _esperar(maxf(falta_efeito, falta_heroi))
	if geracao != _geracao:
		return

	# 7) Volta para a posicao.
	if ator.pos.distance_to(ator.pos_base) > 1.0:
		if ator.tem_anim(&"dash"):
			ator.tocar(&"dash", velocidade_animacao)
		var volta := create_tween()
		volta.tween_property(ator, "pos", ator.pos_base, _t(regras.tempo_volta)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		await volta.finished
		if geracao != _geracao:
			return
	ator.idle(velocidade_animacao)


func _apresentar_inimigo(ev: Evento, ator: BattleActor, alvo: BattleActor, geracao: int) -> void:
	if alvo == null:
		return
	var efeito: StringName = (ev.ator as Enemy).dados.efeito_ataque
	var lado := signf(alvo.pos.x - ator.pos.x)
	var investida := create_tween()
	investida.tween_property(ator, "pos", ator.pos_base + Vector2(lado * 60.0, 0.0), _t(0.18)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await investida.finished
	if geracao != _geracao:
		return
	var dur_efeito := _efeito(efeito, alvo.pos)
	var antes_dano := dur_efeito * 0.3
	await _esperar(antes_dano)
	if geracao != _geracao:
		return
	_aplicar_dano(ev, alvo)
	await _esperar(maxf(dur_efeito - antes_dano, 0.2))
	if geracao != _geracao:
		return
	var volta := create_tween()
	volta.tween_property(ator, "pos", ator.pos_base, _t(0.2)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await volta.finished


## O golpe acertou: so agora o HP desce e o numero de dano aparece.
func _aplicar_dano(ev: Evento, alvo: BattleActor) -> void:
	if alvo == null:
		return
	alvo.hp_visual = ev.hp_alvo_depois
	var cor := Color(1.0, 0.4, 0.35) if alvo.eh_heroi else Color(1.0, 0.95, 0.5)
	_numero(alvo.pos, str(ev.dano), cor)
	alvo.piscar()
	if ev.alvo_morreu:
		alvo.morrer()


## Toca um efeito de data/sprites/efeitos.tres e devolve a duracao (sem acelerar).
func _efeito(nome: StringName, pos: Vector2) -> float:
	if _efeitos == null or not _efeitos.has_animation(nome):
		return 0.0
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = _efeitos
	fx.position = pos
	fx.speed_scale = velocidade_animacao
	_camada_fx.add_child(fx)
	fx.play(nome)
	var dur := BattleActor.duracao_anim(_efeitos, nome)
	if _efeitos.get_animation_loop(nome):
		get_tree().create_timer(_t(dur)).timeout.connect(fx.queue_free)
	else:
		fx.animation_finished.connect(fx.queue_free)
	return dur


## Efeito que voa de um ponto a outro e some ao chegar.
func _projetil(nome: StringName, de: Vector2, para: Vector2, tempo: float) -> void:
	if _efeitos == null or not _efeitos.has_animation(nome):
		return
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = _efeitos
	fx.position = de
	fx.speed_scale = velocidade_animacao
	_camada_fx.add_child(fx)
	fx.play(nome)
	var voo := create_tween()
	voo.tween_property(fx, "position", para, _t(tempo))
	voo.finished.connect(fx.queue_free)


func _numero(pos: Vector2, texto: String, cor: Color) -> void:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.add_theme_font_size_override("font_size", 34)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
	rotulo.add_theme_constant_override("outline_size", 7)
	rotulo.position = pos + Vector2(-20.0, -70.0)
	_camada_numeros.add_child(rotulo)
	var tween := rotulo.create_tween()
	tween.set_parallel(true)
	tween.tween_property(rotulo, "position:y", rotulo.position.y - 54.0, 1.0)
	tween.tween_property(rotulo, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tween.finished.connect(rotulo.queue_free)


# ----------------------------------------------------------------------------
# Entrada do jogador
# ----------------------------------------------------------------------------

func _ao_clicar_acao(acao: int) -> void:
	if batalha == null or batalha.heroi_ativo == null or _ocupado():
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


func _ao_clicar_alvo(alvo: Combatant) -> void:
	if acao_pendente < 0 or not alvo.esta_vivo() or _ocupado():
		return
	var acao := acao_pendente
	acao_pendente = -1
	_executar(acao, alvo)


func _executar(acao: int, alvo: Combatant) -> void:
	if not batalha.executar_acao(acao as Acao, alvo):
		_fase_pre = false
		for m in _buffer_pre:
			_log_linha(m)
		_buffer_pre.clear()
		_rotulo_dica.text = "Essa ação não pode ser usada agora."
	acao_pendente = -1


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if tecla.keycode == KEY_ESCAPE:
		acao_pendente = -1
		_rotulo_dica.text = "Escolha uma ação."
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
	var ativo := heroi != null and batalha.estado == BattleManager.Estado.EM_ANDAMENTO and not _ocupado() and _fim_pendente < 0
	if ativo:
		_rotulo_turno.text = "Turno de %s" % heroi.nome
	elif _fim_pendente >= 0 or (batalha != null and batalha.estado != BattleManager.Estado.EM_ANDAMENTO):
		_rotulo_turno.text = "Luta encerrada"
	elif _ocupado():
		_rotulo_turno.text = "..."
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
	if heroi != null:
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


func _atualizar_atores() -> void:
	var parado := not _ocupado()
	for a in atores:
		a.atualizar_hud()
		var ativo: bool = parado and batalha.heroi_ativo == a.dados and _fim_pendente < 0
		var alvo_possivel: bool = parado and acao_pendente >= 0 and not a.eh_heroi and a.dados.esta_vivo()
		a.selecionado = ativo or alvo_possivel
		a.cor_selecao = BattleActor.COR_SELECAO_HEROI if ativo else BattleActor.COR_SELECAO_ALVO
		if a.botao_alvo != null:
			a.botao_alvo.disabled = not alvo_possivel
		if not a.ocupado and a.vivo_visual:
			a.idle(velocidade_animacao)
