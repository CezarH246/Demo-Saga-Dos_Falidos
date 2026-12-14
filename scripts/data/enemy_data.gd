@tool
class_name EnemyData
extends Resource
## Modelo de um inimigo. Nível e categoria (Normal/Elite/Boss) são definidos
## quando o inimigo aparece na luta; os cálculos usam as CombatRules.

enum TipoInimigo { XAMA, SOLDADO, BATEDOR }

@export var nome: String = ""
@export var tipo_inimigo: TipoInimigo = TipoInimigo.SOLDADO
@export var escala: float = 1.0
## Liga: o nome vira "Cantor dos Rios Lv.5". Desligue para chefes únicos (Rei Tritão).
@export var mostrar_nivel_no_nome: bool = true

@export_group("Multiplicadores do tipo")
## Xamã 0.8 / Soldado 1.0 / Batedor 0.85
@export var mult_vida_tipo: float = 1.0
## Xamã 1.3 / Soldado 1.0 / Batedor 0.9
@export var mult_ataque_tipo: float = 1.0
## Xamã 3 / Soldado 2 / Batedor 4
@export var mult_velocidade_tipo: float = 2.0

@export_group("Ajustes especiais (chefes únicos, como o Rei Tritão)")
@export var mult_vida_extra: float = 1.0
@export var mult_ataque_extra: float = 1.0
@export var mult_defesa_extra: float = 1.0
@export var mult_velocidade_extra: float = 1.0
@export var mult_xp_extra: float = 1.0

@export_group("Sprites de batalha")
## Animações do inimigo (por enquanto só "idle").
@export var sprite_frames: SpriteFrames
## Altura do corpo parado, em pixels da arte.
@export var altura_corpo_sprite: float = 60.0
## Distância dos pés até o centro do quadro, em pixels da arte.
@export var deslocamento_pes: float = 30.0
## Efeito que toca sobre o herói quando este inimigo ataca (data/sprites/efeitos.tres).
@export var efeito_ataque: StringName = &"inimigo_ataque_px"

@export_group("Visual")
@export_dir var pasta_sprites_batalha: String = ""
@export var cor_placeholder: Color = Color(0.8, 0.2, 0.2)


func vida_max(nivel: int, categoria: CombatRules.Categoria, regras: CombatRules) -> int:
	var base := regras.inimigo_vida_base + nivel * regras.inimigo_vida_por_nivel
	var vida := int(base * regras.mult_atributos(categoria) * mult_vida_tipo)
	return int(vida * mult_vida_extra)


func ataque(nivel: int, categoria: CombatRules.Categoria, regras: CombatRules) -> int:
	var base := regras.inimigo_ataque_base + nivel * regras.inimigo_ataque_por_nivel
	var valor := int(base * regras.mult_atributos(categoria) * mult_ataque_tipo)
	return int(valor * mult_ataque_extra)


func defesa(nivel: int, categoria: CombatRules.Categoria, regras: CombatRules) -> int:
	var base := regras.inimigo_defesa_base + nivel * regras.inimigo_defesa_por_nivel
	var valor := int(base * regras.mult_atributos(categoria))
	return int(valor * mult_defesa_extra)


func velocidade(nivel: int, regras: CombatRules) -> float:
	var base := regras.inimigo_velocidade_base + nivel * regras.inimigo_velocidade_por_nivel
	return base * mult_velocidade_tipo * mult_velocidade_extra


func xp_drop(nivel: int, categoria: CombatRules.Categoria, regras: CombatRules) -> int:
	var xp := regras.xp_por_nivel * nivel * regras.mult_xp(categoria)
	return int(xp * mult_xp_extra)
