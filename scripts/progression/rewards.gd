@tool
class_name Rewards
extends RefCounted
## Recompensas de exploracao (equivale a abrir_bau de combate_core/recompensas.py).
## XP e drop de pocao continuam no BattleManager, que ja resolve isso por luta.

const PERGAMINHOS: Array[String] = [
	"Pergaminho de Fogo",
	"Pergaminho de Gelo",
	"Pergaminho de Cura",
	"Pergaminho de Trovão",
	"Pergaminho das Sombras",
]

## Chance de o bau ter um pergaminho (50% no Python).
const CHANCE_PERGAMINHO := 0.50


## Abre o bau para um heroi. Devolve o nome do pergaminho, ou "" se veio vazio.
## A ordem dos sorteios e a mesma do Python: primeiro a chance, depois qual.
static func abrir_bau(heroi: Hero, rng: CombatRng) -> String:
	if rng.randf() <= CHANCE_PERGAMINHO:
		var pergaminho := PERGAMINHOS[rng.escolher_indice(PERGAMINHOS.size())]
		heroi.mensagem.emit("📜 %s abriu o baú e encontrou: %s" % [heroi.nome, pergaminho])
		return pergaminho
	heroi.mensagem.emit("📦 %s abriu o baú, mas não encontrou um pergaminho." % heroi.nome)
	return ""
