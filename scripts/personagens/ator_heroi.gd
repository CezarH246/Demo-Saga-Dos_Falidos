@tool
class_name AtorHeroi
extends AtorBatalha
## Herói no palco de batalha.
## Cada herói tem sua própria cena herdada de heroi_base.tscn
## (cezar.tscn, guilherme.tscn, lucas.tscn) com a ficha preenchida no Inspetor.

## Ficha do herói (data/heroes/*.tres): sprites, tamanho, atributos e habilidades.
@export var ficha: HeroData:
	set(valor):
		ficha = valor
		aplicar_ficha()


func ficha_visual() -> Resource:
	return ficha


## Com a ultimate liberada, o herói fica na pose "ultimate_pronta".
func anim_parado() -> StringName:
	if dados != null and (dados as Hero).ultimate_disponivel() and tem_anim(&"ultimate_pronta"):
		return &"ultimate_pronta"
	return &"idle"
