@tool
class_name SkillData
extends Resource
## Uma ação de combate de um herói (ataque, habilidade ou ultimate).
## dano = ataque x multiplicador_ataque + contador x fator_contador + sorteio(min, max)

enum Tipo { ATAQUE_BASICO, HABILIDADE_ESPECIAL, SEGUNDA_HABILIDADE, ULTIMATE }
## Números que o herói acumula durante a luta.
enum Contador { NENHUM, PA_GASTO, DANO_RECEBIDO, ACOES_REALIZADAS, PA_ATUAL }

@export var nome: String = ""
@export var tipo: Tipo = Tipo.ATAQUE_BASICO
@export_multiline var descricao: String = ""

@export_group("Custo e desbloqueio")
@export var custo_pa: int = 0
@export_range(1, 10) var nivel_minimo: int = 1
## Desligue quando o herói ainda não tem esse golpe (ex.: ultimate do Lucas).
@export var implementada: bool = true

@export_group("Dano")
@export var multiplicador_ataque: float = 1.0
@export var dano_aleatorio_min: int = 0
@export var dano_aleatorio_max: int = 0
## Contador somado ao dano (ex.: Mago soma o PA gasto).
@export var contador_bonus: Contador = Contador.NENHUM
@export var fator_contador: float = 1.0

@export_group("Requisito para usar")
@export var contador_requisito: Contador = Contador.NENHUM
@export var valor_requisito: int = 0

@export_group("Efeitos ao usar")
@export var zera_pa: bool = false
@export var zera_contadores: bool = false

@export_group("Apresentação (animação)")
## Animação do herói (nome dentro do SpriteFrames dele) tocada nesta ação.
@export var animacao: StringName = &"ataque"
## O herói corre até o alvo, golpeia e volta (usa a animação "dash").
@export var usa_dash: bool = false
## Efeito que aparece no herói ao conjurar (nome em data/sprites/efeitos.tres).
@export var efeito_origem: StringName = &""
## Efeito que voa do herói até o alvo.
@export var projetil: StringName = &""
## Quanto tempo o projétil leva para chegar (segundos).
@export var tempo_projetil: float = 0.4
## Efeito que toca sobre o alvo no impacto.
@export var efeito_alvo: StringName = &""
## Em que ponto da animação do herói o golpe sai (0 = início, 1 = fim).
@export_range(0.0, 1.0) var momento_impacto: float = 0.5
## Em que ponto do efeito no alvo o dano aparece (0 = quando o efeito começa).
@export_range(0.0, 1.0) var momento_dano_no_efeito: float = 0.0


func dano_minimo(ataque: int, valor_contador: int = 0) -> int:
	return int(ataque * multiplicador_ataque + valor_contador * fator_contador) + dano_aleatorio_min


func dano_maximo(ataque: int, valor_contador: int = 0) -> int:
	return int(ataque * multiplicador_ataque + valor_contador * fator_contador) + dano_aleatorio_max
