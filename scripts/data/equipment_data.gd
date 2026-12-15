@tool
class_name EquipmentData
extends Resource
## Um equipamento (equivale a Equipamento de Inventarios_Equipamentos.py).
## Arma: soma o dano ao ataque do heroi. Anel: so ocupa o slot.
## "agilidade" soma na velocidade do heroi (o campo existia no Python, mas
## nunca era usado - aqui passa a valer).

enum Tipo { ARMA, ANEL }

@export var nome: String = ""
@export var tipo: Tipo = Tipo.ARMA
@export var dano: int = 0
@export var agilidade: int = 0
@export var valor: int = 0
@export_multiline var descricao: String = ""
