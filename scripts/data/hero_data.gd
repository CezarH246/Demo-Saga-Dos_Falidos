@tool
class_name HeroData
extends Resource
## Ficha de um herói jogável. Atributo no nível N = base + N x ganho por nível
## (mesmas fórmulas de Heroi.CalcularAtributosPorLevel, no protótipo Python).

enum Classe { BERSERK, MAGO, ARQUEIRO, LADINO, PALADINO }

@export var nome: String = ""
@export var classe: Classe = Classe.LADINO
@export_range(1, 10) var nivel_inicial: int = 5
## Tamanho do sprite na batalha (o Lucas é 1.1 no protótipo).
@export var escala: float = 1.0

@export_group("Atributos (base + nível x ganho)")
@export var vida_base: int = 0
@export var vida_por_nivel: int = 0
@export var ataque_base: int = 0
@export var ataque_por_nivel: int = 0
@export var velocidade_base: int = 0
@export var velocidade_por_nivel: int = 0
@export var defesa_base: int = 0

@export_group("Recursos")
@export var pa_maximo: int = 100
@export var pocoes_iniciais: int = 3
@export var xp_necessario_inicial: int = 100

@export_group("Habilidades")
@export var ataque_basico: SkillData
@export var habilidade_especial: SkillData
@export var segunda_habilidade: SkillData
@export var ultimate: SkillData

@export_group("Sprites de batalha")
## Animações do herói: idle, ultimate_pronta, ataque, dash, etc.
@export var sprite_frames: SpriteFrames
## Altura do corpo parado, em pixels da arte (usada para ajustar o tamanho na tela).
@export var altura_corpo_sprite: float = 60.0
## Distância dos pés até o centro do quadro, em pixels da arte.
@export var deslocamento_pes: float = 31.0

@export_group("Visual")
@export_dir var pasta_sprites_exploracao: String = ""
@export_dir var pasta_sprites_combate: String = ""
## Cor do retângulo usado como placeholder na cena de batalha mínima.
@export var cor_placeholder: Color = Color.WHITE


func vida_max(nivel: int) -> int:
	return vida_base + nivel * vida_por_nivel


func ataque(nivel: int) -> int:
	return ataque_base + nivel * ataque_por_nivel


func velocidade(nivel: int) -> int:
	return velocidade_base + nivel * velocidade_por_nivel
