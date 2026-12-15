@tool
class_name Enemy
extends Combatant
## Inimigo (equivale a Inimigo do Python). Os atributos saem do EnemyData,
## do nivel e da categoria (Normal, Elite ou Boss).

var dados: EnemyData
var categoria: CombatRules.Categoria = CombatRules.Categoria.NORMAL
var xp_drop: int = 0


func _init(p_dados: EnemyData, p_nivel: int, p_categoria: CombatRules.Categoria, p_regras: CombatRules, p_rng: CombatRng) -> void:
	dados = p_dados
	regras = p_regras
	rng = p_rng
	categoria = p_categoria
	nivel = clampi(p_nivel, 1, regras.nivel_maximo)
	escala = dados.escala
	atb_max = regras.atb_maximo
	nome = "%s Lv.%d" % [dados.nome, nivel] if dados.mostrar_nivel_no_nome else dados.nome
	hp_max = dados.vida_max(nivel, categoria, regras)
	hp = hp_max
	ataque = dados.ataque(nivel, categoria, regras)
	defesa = dados.defesa(nivel, categoria, regras)
	velocidade = dados.velocidade(nivel, regras)
	xp_drop = dados.xp_drop(nivel, categoria, regras)


func categoria_nome() -> String:
	match categoria:
		CombatRules.Categoria.ELITE:
			return "Elite"
		CombatRules.Categoria.BOSS:
			return "Boss"
	return "Normal"


func atacar(alvo: Combatant) -> bool:
	if alvo == null or not alvo.esta_vivo():
		return false
	var dano := ataque + rng.randi_range(0, regras.inimigo_dano_aleatorio_max)
	var causado := alvo.receber_dano(dano)
	_dizer("%s ataca %s e causa %d de dano." % [nome, alvo.nome, causado])
	return true
