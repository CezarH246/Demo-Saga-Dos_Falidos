@tool
class_name Combatant
extends RefCounted
## Base de quem luta (equivale a Personagem do Python): vida, defesa e barra ATB.

## Texto de log da luta (a cena de batalha mostra, o console imprime).
signal mensagem(texto: String)

var nome: String = ""
var nivel: int = 1
var escala: float = 1.0

var hp_max: int = 10
var hp: int = 10
var ataque: int = 2
var velocidade: float = 1.0
var defesa: int = 0
## Defesa temporaria de "Defender". Vale ate o proximo turno deste combatente.
var defesa_bonus: int = 0

var atb: float = 0.0
var atb_max: float = 100.0
var ultimo_dano_recebido: int = 0

var regras: CombatRules
var rng: CombatRng


func _dizer(texto: String) -> void:
	mensagem.emit(texto)


func defesa_total() -> int:
	return defesa + defesa_bonus


func esta_vivo() -> bool:
	return hp > 0


## Aplica o dano reduzido pela defesa (minimo definido nas regras) e devolve o dano real.
func receber_dano(dano: int) -> int:
	var dano_final := maxi(regras.dano_minimo, dano - defesa_total())
	hp = maxi(0, hp - dano_final)
	ultimo_dano_recebido = dano_final
	return dano_final


## So combatentes vivos carregam a barra, limitada ao maximo.
func carregar_atb(multiplicador_tempo: float) -> void:
	if esta_vivo():
		atb = minf(atb_max, atb + velocidade * multiplicador_tempo)


func resetar_atb() -> void:
	atb = 0.0


func atb_pronto() -> bool:
	return esta_vivo() and atb >= atb_max


## Chamado quando o turno deste combatente comeca: encerra a defesa temporaria.
func iniciar_turno() -> void:
	defesa_bonus = 0
