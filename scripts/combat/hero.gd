@tool
class_name Hero
extends Combatant
## Heroi jogavel (equivale a Heroi + HeroiHabilidades do Python).
## Os numeros vem do HeroData e das SkillData; aqui ficam so as regras.

var dados: HeroData

var xp: int = 0
var xp_max: int = 100

var pa: int = 100
var pa_max: int = 100
var pocoes: int = 3

# Contadores usados pelas ultimates (zeram quando a ultimate e usada).
var pa_gasto_ultimate: int = 0
var dano_recebido_ultimate: int = 0
var acoes_realizadas: int = 0

# Inventario e slots (equivale a personagem de Inventarios_Equipamentos.py).
var inventario: Array[EquipmentData] = []
var arma: EquipmentData = null
var anel: EquipmentData = null


func _init(p_dados: HeroData, p_regras: CombatRules, p_rng: CombatRng) -> void:
	dados = p_dados
	regras = p_regras
	rng = p_rng
	nome = dados.nome
	escala = dados.escala
	nivel = clampi(dados.nivel_inicial, 1, regras.nivel_maximo)
	atb_max = regras.atb_maximo
	defesa = dados.defesa_base
	pa_max = dados.pa_maximo
	pa = pa_max
	pocoes = dados.pocoes_iniciais
	xp_max = dados.xp_necessario_inicial
	calcular_atributos_por_nivel()


## Recalcula tudo pelo nivel (e cura, como no Python). Os equipamentos
## continuam valendo: o bonus e somado de novo a cada recalculo.
func calcular_atributos_por_nivel() -> void:
	hp_max = dados.vida_max(nivel)
	hp = hp_max
	_recalcular_ataque_e_velocidade()


## Ataque e velocidade = valor do nivel + bonus dos equipamentos. Nao mexe no HP.
func _recalcular_ataque_e_velocidade() -> void:
	ataque = dados.ataque(nivel)
	velocidade = float(dados.velocidade(nivel))
	for item in equipados():
		ataque += item.dano
		velocidade += float(item.agilidade)


func equipados() -> Array[EquipmentData]:
	var lista: Array[EquipmentData] = []
	if arma != null:
		lista.append(arma)
	if anel != null:
		lista.append(anel)
	return lista


func adicionar_item(item: EquipmentData) -> void:
	inventario.append(item)
	_dizer("🎒 %s foi adicionado ao inventário de %s." % [item.nome, nome])


## So equipa o que esta no inventario. Trocar de arma/anel devolve o antigo ao
## inventario (ele nunca saiu de la). Equivale a personagem.equipar do Python.
func equipar(item: EquipmentData) -> bool:
	if item == null or not inventario.has(item):
		_dizer("%s não está disponível." % (item.nome if item != null else "Item"))
		return false
	match item.tipo:
		EquipmentData.Tipo.ARMA:
			if arma != null:
				_dizer("%s desequipou %s." % [nome, arma.nome])
			arma = item
		EquipmentData.Tipo.ANEL:
			if anel != null:
				_dizer("%s desequipou %s." % [nome, anel.nome])
			anel = item
		_:
			_dizer("%s não pode ser equipado." % item.nome)
			return false
	_recalcular_ataque_e_velocidade()
	_dizer("⚔ %s equipou %s (ATQ %d, VEL %d)." % [nome, item.nome, ataque, int(velocidade)])
	return true


func desequipar(tipo: EquipmentData.Tipo) -> bool:
	var item := arma if tipo == EquipmentData.Tipo.ARMA else anel
	if item == null:
		return false
	if tipo == EquipmentData.Tipo.ARMA:
		arma = null
	else:
		anel = null
	_recalcular_ataque_e_velocidade()
	_dizer("%s desequipou %s." % [nome, item.nome])
	return true


## Estado que precisa sobreviver entre batalhas e entre sessoes (para o save).
func exportar() -> Dictionary:
	var caminhos: Array[String] = []
	for item in inventario:
		caminhos.append(item.resource_path)
	return {
		"nome": nome,
		"nivel": nivel,
		"xp": xp,
		"xp_max": xp_max,
		"pocoes": pocoes,
		"inventario": caminhos,
		"arma": arma.resource_path if arma != null else "",
		"anel": anel.resource_path if anel != null else "",
	}


func importar(estado: Dictionary) -> void:
	nivel = clampi(int(estado.get("nivel", nivel)), 1, regras.nivel_maximo)
	xp = int(estado.get("xp", xp))
	xp_max = int(estado.get("xp_max", xp_max))
	pocoes = int(estado.get("pocoes", pocoes))
	inventario.clear()
	for caminho in estado.get("inventario", []):
		if ResourceLoader.exists(caminho):
			inventario.append(load(caminho) as EquipmentData)
	arma = _item_salvo(estado.get("arma", ""))
	anel = _item_salvo(estado.get("anel", ""))
	calcular_atributos_por_nivel()
	pa = pa_max


## Procura no inventario o item com esse caminho (mantem a mesma instancia).
func _item_salvo(caminho: String) -> EquipmentData:
	for item in inventario:
		if caminho != "" and item.resource_path == caminho:
			return item
	return null


## Alem do dano normal, soma o HP realmente perdido para a ultimate do Berserk.
func receber_dano(dano: int) -> int:
	var hp_antes := hp
	var dano_real := super.receber_dano(dano)
	dano_recebido_ultimate += hp_antes - hp
	return dano_real


func _valor_contador(contador: SkillData.Contador) -> int:
	match contador:
		SkillData.Contador.PA_GASTO:
			return pa_gasto_ultimate
		SkillData.Contador.DANO_RECEBIDO:
			return dano_recebido_ultimate
		SkillData.Contador.ACOES_REALIZADAS:
			return acoes_realizadas
		SkillData.Contador.PA_ATUAL:
			return pa
	return 0


func _alvo_valido(alvo: Combatant) -> bool:
	return alvo != null and alvo.esta_vivo()


func _dano_da_skill(skill: SkillData) -> int:
	var contador := _valor_contador(skill.contador_bonus)
	var base := int(ataque * skill.multiplicador_ataque + contador * skill.fator_contador)
	return base + rng.randi_range(skill.dano_aleatorio_min, skill.dano_aleatorio_max)


func atacar(alvo: Combatant) -> bool:
	if not _alvo_valido(alvo):
		return false
	var dano := _dano_da_skill(dados.ataque_basico)
	var causado := alvo.receber_dano(dano)
	acoes_realizadas += 1
	_dizer("%s ataca %s e causa %d de dano." % [nome, alvo.nome, causado])
	return true


func habilidade_especial(alvo: Combatant) -> bool:
	return _usar_habilidade(dados.habilidade_especial, alvo)


func segunda_habilidade(alvo: Combatant) -> bool:
	return _usar_habilidade(dados.segunda_habilidade, alvo)


## Especial e segunda habilidade: mesma regra, so mudam os numeros da SkillData.
func _usar_habilidade(skill: SkillData, alvo: Combatant) -> bool:
	if nivel < skill.nivel_minimo:
		_dizer("%s ainda não desbloqueou essa habilidade." % nome)
		return false
	if not _alvo_valido(alvo):
		return false
	if pa < skill.custo_pa:
		_dizer("%s não possui PA suficiente!" % nome)
		return false
	var dano := _dano_da_skill(skill)
	pa -= skill.custo_pa
	pa_gasto_ultimate += skill.custo_pa
	acoes_realizadas += 1
	var causado := alvo.receber_dano(dano)
	_dizer("%s usa %s em %s e causa %d de dano!" % [nome, skill.nome, alvo.nome, causado])
	return true


func _requisito_ultimate_ok() -> bool:
	var skill := dados.ultimate
	if skill.contador_requisito == SkillData.Contador.NENHUM:
		return true
	return _valor_contador(skill.contador_requisito) >= skill.valor_requisito


## Equivale a utilitarios.ultimate_disponivel do Python.
func ultimate_disponivel() -> bool:
	if dados.ultimate == null:
		return false
	if regras.ultimates_sem_restricao:
		return true
	if not dados.ultimate.implementada:
		return false
	return _requisito_ultimate_ok()


func ultimate(alvo: Combatant) -> bool:
	var skill := dados.ultimate
	if skill == null:
		return false
	if not regras.ultimates_sem_restricao and not skill.implementada:
		_dizer("%s ainda não desbloqueou a Ultimate." % nome)
		return false
	if not _alvo_valido(alvo):
		return false
	if not regras.ultimates_sem_restricao and not _requisito_ultimate_ok():
		_dizer("🔥 %s ainda não cumpriu o requisito da Ultimate (%d)." % [nome, _valor_contador(skill.contador_requisito)])
		return false
	var dano := _dano_da_skill(skill)
	if skill.zera_pa:
		pa = 0
	var causado := alvo.receber_dano(dano)
	_dizer("🔥 %s usa a ULTIMATE %s!" % [nome, skill.nome])
	_dizer("💥 Causa %d de dano!" % causado)
	if skill.zera_contadores:
		pa_gasto_ultimate = 0
		dano_recebido_ultimate = 0
		acoes_realizadas = 0
	return true


func usar_pocao_pa() -> bool:
	if pocoes <= 0:
		_dizer("%s não possui poções de PA." % nome)
		return false
	if pa >= pa_max:
		_dizer("%s já está com o PA cheio." % nome)
		return false
	pa = mini(pa_max, pa + regras.recuperacao_pocao_pa)
	pocoes -= 1
	acoes_realizadas += 1
	_dizer("🧪 %s usou uma Poção de PA! PA: %d/%d | Poções restantes: %d" % [nome, pa, pa_max, pocoes])
	return true


## CORRECAO em relacao ao Python: o bonus de defesa nao acumula e termina no
## inicio do proximo turno deste heroi (ver Combatant.iniciar_turno).
func defender() -> bool:
	defesa_bonus = regras.bonus_defesa_ao_defender
	acoes_realizadas += 1
	_dizer("%s se prepara para defender." % nome)
	return true


## Soma XP e sobe de nivel enquanto der (equivale a dar_xp do Python, por heroi).
func ganhar_xp(quantidade: int) -> void:
	xp += quantidade
	_dizer("⭐ %s recebeu %d XP." % [nome, quantidade])
	while xp >= xp_max and nivel < regras.nivel_maximo:
		xp -= xp_max
		nivel += 1
		xp_max = int(xp_max * regras.crescimento_xp_necessario)
		calcular_atributos_por_nivel()
		_dizer("🎉 %s subiu para o nível %d!" % [nome, nivel])


func restaurar_apos_vitoria() -> void:
	hp = hp_max
	pa = pa_max
	defesa_bonus = 0
