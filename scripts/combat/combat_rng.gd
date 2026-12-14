@tool
class_name CombatRng
extends RefCounted
## Gerador de sorteios do combate.
## Sem semente (-1): sorteio normal do Godot.
## Com semente (>= 0): gerador congruencial simples e previsivel. O mesmo gerador
## foi escrito em Python para rodar o codigo original com os mesmos sorteios, o
## que permite comparar as duas versoes golpe a golpe.

var _lcg: int = 0
var _usa_lcg: bool = false
var _rng := RandomNumberGenerator.new()


func _init(semente: int = -1) -> void:
	if semente >= 0:
		_usa_lcg = true
		_lcg = semente & 0x7fffffff
	else:
		_rng.randomize()


func _proximo() -> int:
	_lcg = (_lcg * 1103515245 + 12345) & 0x7fffffff
	return _lcg >> 8


## Equivale a random.randint(minimo, maximo) do Python (extremos incluidos).
func randi_range(minimo: int, maximo: int) -> int:
	if _usa_lcg:
		return minimo + _proximo() % (maximo - minimo + 1)
	return _rng.randi_range(minimo, maximo)


## Equivale a random.random(): numero entre 0 e 1.
func randf() -> float:
	if _usa_lcg:
		return _proximo() / 8388608.0
	return _rng.randf()


## Equivale a random.choice: devolve um indice de 0 a tamanho - 1.
func escolher_indice(tamanho: int) -> int:
	if _usa_lcg:
		return _proximo() % tamanho
	return _rng.randi_range(0, tamanho - 1)
