@tool
class_name BattleManager
extends RefCounted
## Controla uma luta inteira, sem nenhum grafico: barra ATB, turnos, acoes,
## vitoria, derrota, XP e drop de pocao. Quem desenha (console, cena) so escuta
## os sinais e chama executar_acao() quando for a vez de um heroi.

signal mensagem(texto: String)
## Um heroi esta com a barra cheia e espera uma acao do jogador.
signal turno_heroi_iniciado(heroi: Hero)
## Uma acao vai comecar (heroi ou inimigo). Serve para a cena separar as linhas de
## log que vem antes e depois de cada acao.
signal acao_iniciando(ator: Combatant)
## Qualquer acao concluida (heroi ou inimigo). acao e o nome curto, ex.: "atacar".
signal acao_executada(ator: Combatant, acao: String, alvo: Combatant, dano: int)
signal combatente_derrotado(combatente: Combatant)
signal batalha_encerrada(vitoria: bool)

enum Estado { EM_ANDAMENTO, VITORIA, DERROTA }
enum Acao { ATACAR, HABILIDADE_ESPECIAL, SEGUNDA_HABILIDADE, ULTIMATE, POCAO, DEFENDER }

const NOMES_ACAO := {
	Acao.ATACAR: "atacar",
	Acao.HABILIDADE_ESPECIAL: "especial",
	Acao.SEGUNDA_HABILIDADE: "segunda",
	Acao.ULTIMATE: "ultimate",
	Acao.POCAO: "pocao",
	Acao.DEFENDER: "defender",
}

var herois: Array[Hero] = []
var inimigos: Array[Enemy] = []
var regras: CombatRules
var rng: CombatRng

var estado: Estado = Estado.EM_ANDAMENTO
## Heroi que esta escolhendo a acao agora (null se ninguem).
var heroi_ativo: Hero = null
## Uma linha por acao, usada para comparar com o Python.
var rastro: Array[String] = []

## Desligue para o piloto automatico nao usar ultimates (testes).
var usar_ultimate_no_automatico: bool = true

var _contador_acoes: int = 0


func _init(p_herois: Array[Hero], p_inimigos: Array[Enemy], p_regras: CombatRules, p_rng: CombatRng) -> void:
	herois = p_herois
	inimigos = p_inimigos
	regras = p_regras
	rng = p_rng
	for combatente in todos():
		combatente.mensagem.connect(_repassar_mensagem)


## Solta os heroes e inimigos desta luta (use antes de descartar o manager,
## principalmente quando os herois continuam na proxima luta).
func encerrar() -> void:
	for combatente in todos():
		if combatente.mensagem.is_connected(_repassar_mensagem):
			combatente.mensagem.disconnect(_repassar_mensagem)


func todos() -> Array[Combatant]:
	var lista: Array[Combatant] = []
	for heroi in herois:
		lista.append(heroi)
	for inimigo in inimigos:
		lista.append(inimigo)
	return lista


func herois_vivos() -> Array[Hero]:
	var vivos: Array[Hero] = []
	for heroi in herois:
		if heroi.esta_vivo():
			vivos.append(heroi)
	return vivos


func inimigos_vivos() -> Array[Enemy]:
	var vivos: Array[Enemy] = []
	for inimigo in inimigos:
		if inimigo.esta_vivo():
			vivos.append(inimigo)
	return vivos


func _repassar_mensagem(texto: String) -> void:
	mensagem.emit(texto)


# ----------------------------------------------------------------------------
# ATB
# ----------------------------------------------------------------------------

## Faz o tempo andar. Com um heroi esperando ordem, o tempo fica parado.
func avancar(delta: float) -> void:
	if estado != Estado.EM_ANDAMENTO or heroi_ativo != null:
		return
	var ganho := delta * regras.ganho_atb_por_segundo
	for heroi in herois:
		heroi.carregar_atb(ganho * regras.ritmo_atb_herois)
	for inimigo in inimigos:
		inimigo.carregar_atb(ganho * regras.ritmo_atb_inimigos)
	_processar_prontos()


## O primeiro pronto (herois antes dos inimigos) age. Heroi espera o jogador;
## inimigo age na hora e a fila continua.
func _processar_prontos() -> void:
	while estado == Estado.EM_ANDAMENTO and heroi_ativo == null:
		var pronto: Combatant = null
		for combatente in todos():
			if combatente.atb_pronto():
				pronto = combatente
				break
		if pronto == null:
			return
		if pronto is Hero:
			heroi_ativo = pronto
			heroi_ativo.iniciar_turno()
			mensagem.emit("▶ Turno de %s." % heroi_ativo.nome)
			turno_heroi_iniciado.emit(heroi_ativo)
			return
		_turno_inimigo(pronto as Enemy)


func _turno_inimigo(inimigo: Enemy) -> void:
	acao_iniciando.emit(inimigo)
	inimigo.iniciar_turno()
	var vivos := herois_vivos()
	var alvo: Hero = vivos[rng.escolher_indice(vivos.size())]
	var hp_antes := alvo.hp
	inimigo.atacar(alvo)
	_registrar(inimigo, "atacar", alvo, alvo.ultimo_dano_recebido)
	inimigo.resetar_atb()
	acao_executada.emit(inimigo, "atacar", alvo, alvo.ultimo_dano_recebido)
	if hp_antes > 0 and not alvo.esta_vivo():
		mensagem.emit("☠ %s foi derrotado." % alvo.nome)
		combatente_derrotado.emit(alvo)
	_verificar_resultado()


# ----------------------------------------------------------------------------
# Acoes do heroi
# ----------------------------------------------------------------------------

## Tenta executar a acao do heroi ativo. Acao invalida (sem PA, nivel baixo,
## sem alvo...) devolve false e NAO gasta o turno.
func executar_acao(acao: Acao, alvo: Combatant = null) -> bool:
	if estado != Estado.EM_ANDAMENTO or heroi_ativo == null:
		return false
	var heroi := heroi_ativo
	acao_iniciando.emit(heroi)
	var alvo_vivo_antes := alvo != null and alvo.esta_vivo()
	var ok := false
	match acao:
		Acao.ATACAR:
			ok = heroi.atacar(alvo)
		Acao.HABILIDADE_ESPECIAL:
			ok = heroi.habilidade_especial(alvo)
		Acao.SEGUNDA_HABILIDADE:
			ok = heroi.segunda_habilidade(alvo)
		Acao.ULTIMATE:
			ok = heroi.ultimate(alvo)
		Acao.POCAO:
			ok = heroi.usar_pocao_pa()
		Acao.DEFENDER:
			ok = heroi.defender()
	if not ok:
		return false

	var usa_alvo := acao in [Acao.ATACAR, Acao.HABILIDADE_ESPECIAL, Acao.SEGUNDA_HABILIDADE, Acao.ULTIMATE]
	var alvo_final: Combatant = alvo if usa_alvo else null
	var dano := alvo.ultimo_dano_recebido if usa_alvo else 0
	_registrar(heroi, NOMES_ACAO[acao], alvo_final, dano)
	heroi.resetar_atb()
	heroi_ativo = null
	acao_executada.emit(heroi, NOMES_ACAO[acao], alvo_final, dano)
	if usa_alvo and alvo_vivo_antes and not alvo.esta_vivo():
		mensagem.emit("☠ %s foi derrotado." % alvo.nome)
		combatente_derrotado.emit(alvo)
	_verificar_resultado()
	_processar_prontos()
	return true


func _registrar(ator: Combatant, acao: String, alvo: Combatant, dano: int) -> void:
	_contador_acoes += 1
	var pa := -1
	if ator is Hero:
		pa = (ator as Hero).pa
	var alvo_nome := "-"
	var alvo_hp := 0
	if alvo != null:
		alvo_nome = alvo.nome
		alvo_hp = alvo.hp
	rastro.append("%03d|%s|%s|%s|dano=%d|hp=%d|pa=%d" % [_contador_acoes, ator.nome, acao, alvo_nome, dano, alvo_hp, pa])


# ----------------------------------------------------------------------------
# Resultado, XP e drops
# ----------------------------------------------------------------------------

func _verificar_resultado() -> void:
	if estado != Estado.EM_ANDAMENTO:
		return
	if inimigos_vivos().is_empty():
		estado = Estado.VITORIA
		heroi_ativo = null
		_aplicar_recompensas()
		_restaurar_grupo()
		mensagem.emit("Vitória!")
		batalha_encerrada.emit(true)
	elif herois_vivos().is_empty():
		estado = Estado.DERROTA
		heroi_ativo = null
		mensagem.emit("Derrota...")
		batalha_encerrada.emit(false)


func _aplicar_recompensas() -> void:
	for inimigo in inimigos:
		_dar_xp(inimigo)
		_verificar_drop_pocao(inimigo)


@warning_ignore("integer_division")  # divisao inteira de proposito, como o // do Python
func _dar_xp(inimigo: Enemy) -> void:
	var vivos := herois_vivos()
	if vivos.is_empty():
		return
	@warning_ignore("integer_division")
	var xp_por_heroi: int = inimigo.xp_drop / vivos.size()
	mensagem.emit("⭐ O grupo derrotou um %s! XP total: %d" % [inimigo.categoria_nome(), inimigo.xp_drop])
	for heroi in vivos:
		heroi.ganhar_xp(xp_por_heroi)


func _verificar_drop_pocao(inimigo: Enemy) -> void:
	var sorteio := rng.randf()
	if sorteio <= regras.chance_drop_pocao:
		var vivos := herois_vivos()
		if not vivos.is_empty():
			var heroi: Hero = vivos[rng.escolher_indice(vivos.size())]
			heroi.pocoes += 1
			mensagem.emit("🧪 %s deixou uma Poção de PA! Ela foi para %s (agora %d)." % [inimigo.nome, heroi.nome, heroi.pocoes])
			return
	mensagem.emit("%s não deixou nenhuma poção." % inimigo.nome)


## Como no Python: o grupo revive com HP e PA cheios e todas as ATB zeram.
func _restaurar_grupo() -> void:
	for heroi in herois:
		heroi.restaurar_apos_vitoria()
	for combatente in todos():
		combatente.resetar_atb()


# ----------------------------------------------------------------------------
# Piloto automatico (testes e console)
# ----------------------------------------------------------------------------

## Escolhe a acao do heroi ativo: ultimate > defender (vida abaixo de 60% a cada
## 3 acoes) > segunda > especial > pocao (PA baixo) > atacar.
## Alvo: inimigo vivo com menos HP (empate: o primeiro da lista).
func escolher_acao_automatica() -> Dictionary:
	var heroi := heroi_ativo
	var alvo: Enemy = null
	for inimigo in inimigos_vivos():
		if alvo == null or inimigo.hp < alvo.hp:
			alvo = inimigo
	var acao := Acao.ATACAR
	if usar_ultimate_no_automatico and heroi.ultimate_disponivel():
		acao = Acao.ULTIMATE
	elif heroi.hp * 10 < heroi.hp_max * 6 and heroi.acoes_realizadas % 3 == 0:
		acao = Acao.DEFENDER
	elif heroi.nivel >= heroi.dados.segunda_habilidade.nivel_minimo and heroi.pa >= heroi.dados.segunda_habilidade.custo_pa:
		acao = Acao.SEGUNDA_HABILIDADE
	elif heroi.pa >= heroi.dados.habilidade_especial.custo_pa:
		acao = Acao.HABILIDADE_ESPECIAL
	elif heroi.pocoes > 0 and heroi.pa < heroi.dados.habilidade_especial.custo_pa:
		acao = Acao.POCAO
	return {"acao": acao, "alvo": alvo}


## Roda a luta inteira sozinha. Devolve o estado final.
func simular_automatico(delta: float = 0.05, max_passos: int = 200000) -> Estado:
	var passos := 0
	while estado == Estado.EM_ANDAMENTO and passos < max_passos:
		passos += 1
		if heroi_ativo != null:
			var escolha := escolher_acao_automatica()
			if not executar_acao(escolha["acao"], escolha["alvo"]):
				# Rede de seguranca: se a acao escolhida falhar, ataca.
				executar_acao(Acao.ATACAR, escolha["alvo"])
		else:
			avancar(delta)
	return estado
