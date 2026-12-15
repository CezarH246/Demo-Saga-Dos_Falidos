@tool
class_name BattleFactory
extends RefCounted
## Monta herois, inimigos e encontros a partir dos arquivos de res://data/
## (equivale a combate_core/criacao.py).

const PASTA_HEROIS := "res://data/heroes/"
const PASTA_INIMIGOS := "res://data/enemies/"
const ORDEM_HEROIS := ["lucas", "guilherme", "cezar"]

const INIMIGOS_POR_TIPO := {
	EnemyData.TipoInimigo.XAMA: ["cantor_dos_rios", "trita_das_nevoas", "biomante_bentico"],
	EnemyData.TipoInimigo.SOLDADO: ["seguidor_de_harkbal", "mestre_do_tridente_perolado", "elite_da_raiz_profunda"],
	EnemyData.TipoInimigo.BATEDOR: ["mergulhadora_da_caverna", "mergulhadora_celeste", "nicanzil"],
}
const ORDEM_TIPOS := [EnemyData.TipoInimigo.XAMA, EnemyData.TipoInimigo.SOLDADO, EnemyData.TipoInimigo.BATEDOR]


static func carregar_regras() -> CombatRules:
	return load("res://data/combat_rules.tres") as CombatRules


static func criar_herois(regras: CombatRules, rng: CombatRng) -> Array[Hero]:
	var herois: Array[Hero] = []
	for id in ORDEM_HEROIS:
		var dados := load(PASTA_HEROIS + id + ".tres") as HeroData
		herois.append(Hero.new(dados, regras, rng))
	return herois


static func criar_inimigo(id: String, nivel: int, categoria: CombatRules.Categoria, regras: CombatRules, rng: CombatRng) -> Enemy:
	var dados := load(PASTA_INIMIGOS + id + ".tres") as EnemyData
	return Enemy.new(dados, nivel, categoria, regras, rng)


## Sorteia o inimigo da mesma forma que o Python: primeiro o tipo, depois o nome.
static func criar_inimigo_aleatorio(nivel: int, categoria: CombatRules.Categoria, regras: CombatRules, rng: CombatRng) -> Enemy:
	var tipo: int = ORDEM_TIPOS[rng.escolher_indice(ORDEM_TIPOS.size())]
	var nomes: Array = INIMIGOS_POR_TIPO[tipo]
	var id: String = nomes[rng.escolher_indice(nomes.size())]
	return criar_inimigo(id, nivel, categoria, regras, rng)


static func sortear_categoria(regras: CombatRules, rng: CombatRng) -> CombatRules.Categoria:
	var total := regras.peso_normal + regras.peso_elite + regras.peso_boss
	var ponto := rng.randf() * total
	if ponto < regras.peso_normal:
		return CombatRules.Categoria.NORMAL
	if ponto < regras.peso_normal + regras.peso_elite:
		return CombatRules.Categoria.ELITE
	return CombatRules.Categoria.BOSS


## Encontro aleatorio: categorias 70/20/10 como no Python.
## quantidade < 1 usa regras.inimigos_por_encontro (o prototipo usa 3).
static func criar_cenario(nivel: int, regras: CombatRules, rng: CombatRng, quantidade: int = -1) -> Array[Enemy]:
	if quantidade < 1:
		quantidade = regras.inimigos_por_encontro
	var categorias: Array[CombatRules.Categoria] = []
	for i in quantidade:
		categorias.append(sortear_categoria(regras, rng))
	var inimigos: Array[Enemy] = []
	for categoria in categorias:
		inimigos.append(criar_inimigo_aleatorio(nivel, categoria, regras, rng))
	return inimigos


static func criar_rei_tritao(nivel: int, regras: CombatRules, rng: CombatRng) -> Enemy:
	return criar_inimigo("rei_tritao", nivel, CombatRules.Categoria.BOSS, regras, rng)


static func criar_batalha(herois: Array[Hero], inimigos: Array[Enemy], regras: CombatRules, rng: CombatRng) -> BattleManager:
	return BattleManager.new(herois, inimigos, regras, rng)
