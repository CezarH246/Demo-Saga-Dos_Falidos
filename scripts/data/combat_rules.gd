@tool
class_name CombatRules
extends Resource
## Regras gerais do combate: valores que no protótipo Python estavam soltos em
## Combate.py, combate_core/ e batalha_core/. Edite no Inspetor.

enum Categoria { NORMAL, ELITE, BOSS }

@export_group("Barra de ação (ATB)")
@export var atb_maximo: float = 100.0
## Ganho por segundo = velocidade x este valor x ritmo (batalha_core/fluxo.py usa 3.0).
@export var ganho_atb_por_segundo: float = 3.0
@export var ritmo_atb_herois: float = 1.0
@export var ritmo_atb_inimigos: float = 0.6

@export_group("Dano e defesa")
@export var dano_minimo: int = 1
@export var bonus_defesa_ao_defender: int = 5

@export_group("Poção de PA")
@export var recuperacao_pocao_pa: int = 50
@export_range(0.0, 1.0, 0.01) var chance_drop_pocao: float = 0.30

@export_group("Progressão")
@export_range(1, 10) var nivel_maximo: int = 10
@export var crescimento_xp_necessario: float = 1.5

@export_group("Inimigos: atributos (base + nível x ganho)")
@export var inimigo_vida_base: int = 60
@export var inimigo_vida_por_nivel: int = 18
@export var inimigo_ataque_base: int = 8
@export var inimigo_ataque_por_nivel: int = 3
@export var inimigo_velocidade_base: int = 2
@export var inimigo_velocidade_por_nivel: int = 1
@export var inimigo_defesa_base: int = 1
@export var inimigo_defesa_por_nivel: int = 1
## O ataque do inimigo soma um sorteio de 0 até este valor.
@export var inimigo_dano_aleatorio_max: int = 5

@export_group("Inimigos: categoria")
@export var mult_atributos_elite: float = 1.5
@export var mult_atributos_boss: float = 2.0
@export var xp_por_nivel: int = 50
@export var mult_xp_normal: int = 1
@export var mult_xp_elite: int = 2
@export var mult_xp_boss: int = 5

@export_group("Encontros aleatórios")
@export var inimigos_por_encontro: int = 3
@export var peso_normal: int = 70
@export var peso_elite: int = 20
@export var peso_boss: int = 10

@export_group("Apresentação")
## Altura de um combatente de escala 1.0 na tela de batalha (pixels de um campo 1280x720).
@export var altura_corpo_base: float = 125.0
## Tempo do dash até o alvo e da volta (segundos).
@export var tempo_dash: float = 0.28
@export var tempo_volta: float = 0.22
## Pausa depois de cada ação, antes da próxima (segundos).
@export var pausa_entre_acoes: float = 0.35

@export_group("Testes")
## Quando ligado, a ultimate fica liberada sem cumprir requisitos (igual ao Python hoje).
@export var ultimates_sem_restricao: bool = true


func mult_atributos(categoria: Categoria) -> float:
	match categoria:
		Categoria.ELITE:
			return mult_atributos_elite
		Categoria.BOSS:
			return mult_atributos_boss
	return 1.0


func mult_xp(categoria: Categoria) -> int:
	match categoria:
		Categoria.ELITE:
			return mult_xp_elite
		Categoria.BOSS:
			return mult_xp_boss
	return mult_xp_normal
