@tool
class_name AtorInimigo
extends AtorBatalha
## Inimigo no palco de batalha.
## Cada inimigo tem sua própria cena herdada de inimigo_base.tscn
## (rei_tritao.tscn, nicanzil.tscn, ...) com a ficha preenchida no Inspetor.
## A Batalha acha a cena pelo nome do arquivo da ficha:
##   data/enemies/nicanzil.tres -> scenes/personagens/inimigos/nicanzil.tscn

## Ficha do inimigo (data/enemies/*.tres): sprites, tamanho e multiplicadores.
@export var ficha: EnemyData:
	set(valor):
		ficha = valor
		aplicar_ficha()


func ficha_visual() -> Resource:
	return ficha
