class_name Batalha
extends Node3D
## Cena de batalha HD-2D (scenes/batalha/batalha.tscn).
##
## Árvore da cena:
##   Batalha
##   ├─ Arena        (arena_docas.tscn: câmera, luz, chão, posições)
##   ├─ Atores
##   │  ├─ Herois    (Cezar, Guilherme, Lucas: cenas próprias, visíveis no editor)
##   │  └─ Inimigos  (entram aqui na hora, sorteados pelo encontro)
##   ├─ Efeitos      (golpes e magias que nascem durante a luta)
##   ├─ NumerosDano
##   └─ Interface    (interface_moderna.tscn: menu, log, HUDs)
##
## Toda a REGRA do combate fica no BattleManager, que resolve cada ação na hora.
## Aqui cada ação vira um EVENTO numa fila e é apresentada com calma: animação,
## efeito e, só no momento do golpe, a barra de HP desce e o número aparece.
## Enquanto a fila roda, o tempo do ATB e o menu ficam parados.

const Acao = BattleManager.Acao
const ACOES := [Acao.ATACAR, Acao.HABILIDADE_ESPECIAL, Acao.SEGUNDA_HABILIDADE, Acao.ULTIMATE, Acao.POCAO, Acao.DEFENDER]

## Cenas de personagens: data/enemies/nicanzil.tres -> PASTA_INIMIGOS/nicanzil.tscn
const PASTA_HEROIS := "res://scenes/personagens/herois/"
const PASTA_INIMIGOS := "res://scenes/personagens/inimigos/"
const CENA_HEROI_BASE := "res://scenes/personagens/herois/heroi_base.tscn"
const CENA_INIMIGO_BASE := "res://scenes/personagens/inimigos/inimigo_base.tscn"
const CENA_EFEITO := preload("res://scenes/efeitos/efeito.tscn")
const CENA_NUMERO := preload("res://scenes/efeitos/numero_dano.tscn")
const CAMINHO_EFEITOS := "res://data/sprites/efeitos.tres"
## Altura (no mundo) onde nascem efeitos, acima do chão.
const ALTURA_EFEITO := 0.7

## O ataque do inimigo é encenado: a arte dele só tem "idle", então o corpo
## se arma (recua, cresce e clareia) antes de dar o bote no grupo.
## Segundos da armação do golpe.
const CARGA_INIMIGO := 0.24
## Segundos do bote até o alvo.
const BOTE_INIMIGO := 0.16
## Quantos pixels de referência o inimigo recua ao se armar.
const RECUO_INIMIGO := 26.0
## Quantos pixels de referência ele avança ao dar o bote.
const AVANCO_INIMIGO := 60.0
## Cor da armação (um clarão frio, de quem puxa água/magia).
const COR_CARGA_INIMIGO := Color(1.5, 1.8, 2.1)

## Multiplica o tempo da barra ATB (2.0 = luta duas vezes mais rápida).
@export var velocidade_jogo: float = 1.0
## Multiplica a velocidade de todas as animações (2.0 = metade do tempo).
@export var velocidade_animacao: float = 1.0


## Uma ação já resolvida pela lógica, esperando a vez de ser mostrada.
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
var atores: Array[AtorBatalha] = []
## Ação escolhida que ainda espera o jogador clicar no alvo (-1 = nenhuma).
var acao_pendente: int = -1

var _efeitos: SpriteFrames
var _fila: Array[Evento] = []
var _apresentando: bool = false
var _geracao: int = 0
var _fase_pre: bool = false
var _buffer_pre: Array[String] = []
var _ultimo_evento: Evento
var _fim_pendente: int = -1  # -1 nada, 0 derrota, 1 vitória

@onready var arena: ArenaBatalha = $Arena
@onready var no_herois: Node3D = $Atores/Herois
@onready var no_inimigos: Node3D = $Atores/Inimigos
@onready var no_efeitos: Node3D = $Efeitos
@onready var no_numeros: Node3D = $NumerosDano
@onready var interface: InterfaceBatalha = $Interface


func _ready() -> void:
	regras = BattleFactory.carregar_regras()
	if ResourceLoader.exists(CAMINHO_EFEITOS):
		_efeitos = load(CAMINHO_EFEITOS) as SpriteFrames
	interface.acao_escolhida.connect(_ao_clicar_acao)
	interface.nova_batalha_pedida.connect(_ao_clicar_nova_batalha)
	interface.menu_pedido.connect(_ao_clicar_menu)
	# O grupo vem do PartyState: se já existe (vindo de outra cena), continua.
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
# Atores (heróis e inimigos no palco)
# ----------------------------------------------------------------------------

func _montar_atores() -> void:
	for a in atores:
		if a.hud != null and is_instance_valid(a.hud):
			a.hud.queue_free()
		a.hud = null
	atores.clear()
	for antigo in no_inimigos.get_children():
		no_inimigos.remove_child(antigo)
		antigo.queue_free()

	# Heróis: reaproveita os nós que já estão na cena (Atores/Herois).
	var livres: Array[AtorHeroi] = []
	for filho in no_herois.get_children():
		if filho is AtorHeroi:
			livres.append(filho)
	for i in herois.size():
		var h := herois[i]
		var ator := _ator_do_heroi(h, livres)
		livres.erase(ator)
		ator.position = arena.posicao_heroi(ator.name, i)
		_preparar_ator(ator, h)
	for sobra in livres:
		sobra.visible = false

	# Inimigos: cada um nasce da própria cena.
	var inimigos := batalha.inimigos
	for i in inimigos.size():
		var e := inimigos[i]
		var ator := _instanciar_inimigo(e)
		no_inimigos.add_child(ator)
		ator.position = arena.posicao_inimigo(i, inimigos.size())
		_preparar_ator(ator, e)


func _ator_do_heroi(h: Hero, livres: Array[AtorHeroi]) -> AtorHeroi:
	for a in livres:
		if a.ficha == h.dados or (a.ficha != null and h.nome.begins_with(a.ficha.nome)):
			return a
	# Herói sem nó na cena: cria a partir da cena dele (ou da base).
	var ator := _instanciar(PASTA_HEROIS, h.dados, CENA_HEROI_BASE) as AtorHeroi
	ator.ficha = h.dados
	no_herois.add_child(ator)
	return ator


func _instanciar_inimigo(e: Enemy) -> AtorInimigo:
	var ator := _instanciar(PASTA_INIMIGOS, e.dados, CENA_INIMIGO_BASE) as AtorInimigo
	ator.ficha = e.dados
	return ator


## Acha a cena pelo nome do arquivo da ficha; sem cena própria, usa a base.
func _instanciar(pasta: String, ficha: Resource, cena_base: String) -> AtorBatalha:
	var id := ficha.resource_path.get_file().get_basename()
	var caminho := pasta + id + ".tscn"
	if not ResourceLoader.exists(caminho):
		caminho = cena_base
	return (load(caminho) as PackedScene).instantiate() as AtorBatalha


func _preparar_ator(ator: AtorBatalha, combatente: Combatant) -> void:
	ator.configurar(combatente)
	ator.pos_base = ator.position
	atores.append(ator)
	ator.hud = interface.criar_hud(ator)
	if not ator.eh_heroi:
		ator.hud.alvo_clicado.connect(_ao_clicar_alvo.bind(combatente))


func _ator_de(combatente: Combatant) -> AtorBatalha:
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
	for n in no_efeitos.get_children():
		n.queue_free()
	for n in no_numeros.get_children():
		n.queue_free()
	var rng := CombatRng.new()
	if herois_novos:
		PartyState.resetar()
	herois = PartyState.obter_grupo(regras, rng)
	var nivel := 1
	for h in herois:
		nivel = maxi(nivel, h.nivel)
	var inimigos: Array[Enemy]
	if Encontro.ativo and Encontro.chefe:
		# Luta especial do mapa: o Rei Tritao enfrenta o grupo sozinho.
		inimigos = [BattleFactory.criar_rei_tritao(nivel, regras, rng)]
	elif Encontro.ativo:
		inimigos = BattleFactory.criar_cenario(nivel, regras, rng, Encontro.quantidade)
	else:
		inimigos = BattleFactory.criar_cenario(nivel, regras, rng)
	interface.definir_texto_continuar("Voltar ao mapa" if Encontro.ativo else "Nova batalha")
	batalha = BattleFactory.criar_batalha(herois, inimigos, regras, rng)
	batalha.mensagem.connect(_ao_mensagem)
	batalha.turno_heroi_iniciado.connect(_ao_turno_heroi)
	batalha.acao_iniciando.connect(_ao_acao_iniciando)
	batalha.acao_executada.connect(_ao_acao_executada)
	batalha.batalha_encerrada.connect(_ao_fim)
	acao_pendente = -1
	interface.limpar_log()
	interface.esconder_resultado()
	_montar_atores()
	# Música do momento: chefe (inimigo sozinho) ou batalha comum.
	if inimigos.size() == 1:
		AudioManager.tocar_musica_boss()
	else:
		AudioManager.tocar_musica_batalha()
	interface.definir_dica("Atalhos: 1 a 6. Esc cancela a escolha do alvo. M liga/desliga a música.")


func _ocupado() -> bool:
	return _apresentando or not _fila.is_empty()


func _ao_mensagem(texto: String) -> void:
	if _fase_pre:
		_buffer_pre.append(texto)
	elif _ultimo_evento != null and not _ultimo_evento.consumido:
		_ultimo_evento.msgs_depois.append(texto)
	else:
		interface.escrever_log(texto)


func _ao_acao_iniciando(_ator: Combatant) -> void:
	_fase_pre = true


func _ao_turno_heroi(_heroi: Hero) -> void:
	acao_pendente = -1
	interface.definir_dica("Escolha uma ação.")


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
		interface.definir_dica("")
	ev.msgs_antes = _buffer_pre.duplicate()
	_buffer_pre.clear()
	_fase_pre = false
	_ultimo_evento = ev
	_fila.append(ev)
	if ator is Hero:
		acao_pendente = -1


func _ao_fim(vitoria: bool) -> void:
	_fim_pendente = 1 if vitoria else 0
	# Vitória: o grupo (com XP e níveis novos) fica no PartyState.
	# Derrota: o PartyState zera e a próxima luta começa com heróis novos.
	PartyState.registrar_resultado(vitoria)


func _ao_clicar_menu() -> void:
	Encontro.cancelar()
	get_tree().change_scene_to_file(GameSettings.CENA_MENU)


## Fim da luta. Vinda do mapa: volta para ele (o inimigo some se o grupo venceu).
## Sem mapa: começa outra batalha.
func _ao_clicar_nova_batalha() -> void:
	if Encontro.ativo:
		Encontro.concluir(_fim_pendente == 1)
	else:
		_nova_batalha(false)


## Chamado quando a fila de apresentação esvazia: a tela passa a mostrar
## os valores reais e o jogo segue (menu, próxima barra ATB ou tela final).
func _ao_drenar() -> void:
	for a in atores:
		a.ocupado = false
		a.position = a.pos_base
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
		interface.mostrar_resultado(vitoria)
		if vitoria:
			AudioManager.tocar_musica_vitoria()
		else:
			AudioManager.tocar_musica_derrota()
		interface.definir_dica("Clique em %s para continuar." % ("Voltar ao mapa" if Encontro.ativo else "Nova batalha"))
	elif batalha.heroi_ativo != null:
		interface.definir_dica("Escolha uma ação.")


# ----------------------------------------------------------------------------
# Apresentação das ações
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
		interface.escrever_log(m)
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
		ator.position = ator.pos_base
	ev.consumido = true
	for m in ev.msgs_depois:
		interface.escrever_log(m)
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


func _apresentar_heroi(ev: Evento, ator: AtorBatalha, alvo: AtorBatalha, geracao: int) -> void:
	ator.pa_visual = ev.pa_ator_depois
	var heroi := ev.ator as Hero
	if ev.acao == "pocao":
		_numero(ator.position, "+%d PA" % regras.recuperacao_pocao_pa, Color(0.5, 1.0, 1.0))
		ator.piscar()
		await _esperar(0.7)
		ator.idle(velocidade_animacao)
		return
	if ev.acao == "defender":
		_numero(ator.position, "DEF +%d" % regras.bonus_defesa_ao_defender, Color(0.75, 0.85, 0.95))
		await _esperar(0.6)
		ator.idle(velocidade_animacao)
		return

	var hab := _habilidade(heroi, ev.acao)
	var animacao: StringName = hab.animacao if hab != null else &"ataque"
	var dur := ator.duracao(animacao)
	if dur <= 0.0:
		dur = 0.5

	# 1) Corrida até o alvo (só habilidades com dash).
	if hab != null and hab.usa_dash and alvo != null and ator.tem_anim(&"dash"):
		var lado := signf(alvo.position.x - ator.position.x)
		var recuo := (alvo.altura * 0.45 + 50.0) * AtorBatalha.ESCALA_LATERAL
		var destino := alvo.position + Vector3(-lado * recuo, 0.0, 0.0)
		ator.tocar(&"dash", velocidade_animacao)
		var ida := create_tween()
		ida.tween_property(ator, "position", destino, _t(regras.tempo_dash)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await ida.finished
		if geracao != _geracao:
			return

	# 2) Animação do herói (e efeito na origem, se houver).
	if not ator.tocar(animacao, velocidade_animacao):
		ator.piscar()
	if hab != null and hab.efeito_origem != &"":
		_efeito(hab.efeito_origem, ator.position)

	# 3) Até o momento do golpe.
	var momento := hab.momento_impacto if hab != null else 0.5
	await _esperar(dur * momento)
	if geracao != _geracao:
		return

	# 4) Projétil voando até o alvo.
	var voo := 0.0
	if hab != null and hab.projetil != &"" and alvo != null:
		voo = hab.tempo_projetil
		_projetil(hab.projetil, ator.position, alvo.position, voo)
		await _esperar(voo)
		if geracao != _geracao:
			return

	# 5) Impacto: efeito no alvo, e o dano aparece no ponto escolhido do efeito.
	var dur_efeito := 0.0
	if hab != null and hab.efeito_alvo != &"" and alvo != null:
		dur_efeito = _efeito(hab.efeito_alvo, alvo.position)
	var antes_dano := dur_efeito * (hab.momento_dano_no_efeito if hab != null else 0.0)
	await _esperar(antes_dano)
	if geracao != _geracao:
		return
	_aplicar_dano(ev, alvo)

	# 6) Espera o que falta do efeito e da animação do herói.
	var falta_efeito := dur_efeito - antes_dano
	var falta_heroi := maxf(0.0, dur - dur * momento - voo - antes_dano)
	await _esperar(maxf(falta_efeito, falta_heroi))
	if geracao != _geracao:
		return

	# 7) Volta para a posição.
	if ator.position.distance_to(ator.pos_base) > 0.01:
		if ator.tem_anim(&"dash"):
			ator.tocar(&"dash", velocidade_animacao)
		var volta := create_tween()
		volta.tween_property(ator, "position", ator.pos_base, _t(regras.tempo_volta)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		await volta.finished
		if geracao != _geracao:
			return
	ator.idle(velocidade_animacao)


func _apresentar_inimigo(ev: Evento, ator: AtorBatalha, alvo: AtorBatalha, geracao: int) -> void:
	if alvo == null:
		return
	var efeito: StringName = (ev.ator as Enemy).dados.efeito_ataque
	var lado := signf(alvo.position.x - ator.position.x)
	var corpo := ator.corpo
	var escala_corpo := corpo.scale
	# 1) Armação: o inimigo recua, cresce e clareia (é o "ataque" dele).
	var recuo := ator.pos_base + Vector3(-lado * RECUO_INIMIGO * AtorBatalha.ESCALA_LATERAL, 0.0, 0.0)
	var preparo := create_tween().set_parallel(true)
	preparo.tween_property(ator, "position", recuo, _t(CARGA_INIMIGO))
	preparo.tween_property(corpo, "scale", escala_corpo * 1.12, _t(CARGA_INIMIGO))
	preparo.tween_property(corpo, "modulate", COR_CARGA_INIMIGO, _t(CARGA_INIMIGO))
	await preparo.finished
	if geracao != _geracao:
		return
	# 2) O bote até a frente.
	var investida := create_tween().set_parallel(true)
	var avanco := Vector3(lado * AVANCO_INIMIGO * AtorBatalha.ESCALA_LATERAL, 0.0, 0.0)
	investida.tween_property(ator, "position", ator.pos_base + avanco, _t(BOTE_INIMIGO)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	investida.tween_property(corpo, "scale", escala_corpo, _t(BOTE_INIMIGO))
	investida.tween_property(corpo, "modulate", Color.WHITE, _t(BOTE_INIMIGO))
	await investida.finished
	if geracao != _geracao:
		return
	var dur_efeito := _efeito(efeito, alvo.position)
	var antes_dano := dur_efeito * 0.3
	await _esperar(antes_dano)
	if geracao != _geracao:
		return
	_aplicar_dano(ev, alvo)
	await _esperar(maxf(dur_efeito - antes_dano, 0.2))
	if geracao != _geracao:
		return
	var volta := create_tween()
	volta.tween_property(ator, "position", ator.pos_base, _t(0.2)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await volta.finished


## O golpe acertou: só agora o HP desce, o número aparece e a câmera treme.
func _aplicar_dano(ev: Evento, alvo: AtorBatalha) -> void:
	if alvo == null:
		return
	alvo.hp_visual = ev.hp_alvo_depois
	var cor := Color(1.0, 0.4, 0.35) if alvo.eh_heroi else Color(1.0, 0.95, 0.5)
	_numero(alvo.position, str(ev.dano), cor)
	alvo.piscar()
	if ev.alvo_morreu:
		alvo.morrer()
	var proporcao := float(ev.dano) / maxf(float(alvo.dados.hp_max), 1.0)
	arena.tremer(clampf(proporcao * 0.6, 0.05, 0.35))


## Toca um efeito de data/sprites/efeitos.tres e devolve a duração (sem acelerar).
func _efeito(nome: StringName, no_chao: Vector3) -> float:
	if _efeitos == null or not _efeitos.has_animation(nome):
		return 0.0
	var fx := _novo_efeito(nome, no_chao)
	var dur := AtorBatalha.duracao_anim(_efeitos, nome)
	if _efeitos.get_animation_loop(nome):
		get_tree().create_timer(_t(dur)).timeout.connect(fx.queue_free)
	else:
		fx.animation_finished.connect(fx.queue_free)
	fx.clarao(_t(dur))
	return dur


## Efeito que voa de um ponto a outro (com luz) e some ao chegar.
func _projetil(nome: StringName, de: Vector3, para: Vector3, tempo: float) -> void:
	if _efeitos == null or not _efeitos.has_animation(nome):
		return
	var fx := _novo_efeito(nome, de)
	fx.luz_fixa(2.0)
	var voo := create_tween()
	voo.tween_property(fx, "position", para + Vector3(0.0, ALTURA_EFEITO, 0.0), _t(tempo))
	voo.finished.connect(fx.queue_free)


func _novo_efeito(nome: StringName, no_chao: Vector3) -> Efeito3D:
	var fx := CENA_EFEITO.instantiate() as Efeito3D
	fx.position = no_chao + Vector3(0.0, ALTURA_EFEITO, 0.0)
	no_efeitos.add_child(fx)
	fx.sprite_frames = _efeitos
	fx.iniciar(nome, velocidade_animacao)
	return fx


func _numero(no_chao: Vector3, texto: String, cor: Color) -> void:
	var numero := CENA_NUMERO.instantiate() as NumeroDano
	numero.position = no_chao + Vector3(0.0, 1.55, 0.3)
	no_numeros.add_child(numero)
	numero.mostrar(texto, cor)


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
	interface.definir_dica("Clique no inimigo que será o alvo (Esc cancela).")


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
			interface.escrever_log(m)
		_buffer_pre.clear()
		interface.definir_dica("Essa ação não pode ser usada agora.")
	acao_pendente = -1


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if tecla.keycode == KEY_ESCAPE:
		acao_pendente = -1
		interface.definir_dica("Escolha uma ação.")
		return
	var indice: int = tecla.keycode - KEY_1
	if indice >= 0 and indice < ACOES.size():
		var b := interface.botao(ACOES[indice])
		if b != null and not b.disabled:
			_ao_clicar_acao(ACOES[indice])


# ----------------------------------------------------------------------------
# Atualização da tela
# ----------------------------------------------------------------------------

func _atualizar_menu() -> void:
	var heroi: Hero = batalha.heroi_ativo if batalha != null else null
	var ativo := heroi != null and batalha.estado == BattleManager.Estado.EM_ANDAMENTO and not _ocupado() and _fim_pendente < 0
	if ativo:
		interface.definir_turno("Turno de %s" % heroi.nome)
	elif _fim_pendente >= 0 or (batalha != null and batalha.estado != BattleManager.Estado.EM_ANDAMENTO):
		interface.definir_turno("Luta encerrada")
	elif _ocupado():
		interface.definir_turno("...")
	else:
		interface.definir_turno("Aguardando a barra de ação...")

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
	for acao in ACOES:
		interface.atualizar_botao(acao, textos[acao], ativo and acao_pendente < 0 and liberado[acao])


func _atualizar_atores() -> void:
	var parado := not _ocupado()
	for a in atores:
		var ativo: bool = parado and batalha.heroi_ativo == a.dados and _fim_pendente < 0
		var alvo_possivel: bool = parado and acao_pendente >= 0 and not a.eh_heroi and a.dados.esta_vivo()
		a.selecionado = ativo or alvo_possivel
		a.cor_selecao = AtorBatalha.COR_SELECAO_HEROI if ativo else AtorBatalha.COR_SELECAO_ALVO
		if a.hud != null:
			a.hud.atualizar(arena.camera, alvo_possivel)
		if not a.ocupado and a.vivo_visual:
			a.idle(velocidade_animacao)
