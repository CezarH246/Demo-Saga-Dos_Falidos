@tool
class_name SuiteTeste
extends Node
## Base das suítes de teste do projeto.
##
## Equivale ao McpTestSuite do addon godot_ai (que é RefCounted), mas estende
## Node, porque é assim que o runner de testes da Ziva cria cada suíte. As
## suítes em res://tests/ só fazem `extends SuiteTeste` e escrevem métodos
## `test_*`, usando as mesmas assertivas de antes.
##
## Resumo das assertivas (iguais às do addon):
##   assert_true / assert_false / assert_eq / assert_ne / assert_gt
##   assert_has_key / assert_contains


func suite_name() -> String:
	return "unnamed"


# ----- estado das assertivas (reiniciado a cada teste) -----

var _failed: bool = false
var _message: String = ""
var _assertion_count: int = 0
var _skipped: bool = false
var _skip_reason: String = ""
var _tracked_objects: Array[Object] = []


func _reset() -> void:
	_failed = false
	_message = ""
	_assertion_count = 0
	_skipped = false
	_skip_reason = ""


## Registra um objeto criado à mão para o runner liberar depois do teste.
func track(objeto: Object) -> Object:
	if objeto != null and not objeto is RefCounted:
		_tracked_objects.append(objeto)
	return objeto


func _free_tracked() -> void:
	for objeto in _tracked_objects:
		if not is_instance_valid(objeto) or (objeto is Node and objeto.is_queued_for_deletion()):
			continue
		if objeto is Node:
			var pai := (objeto as Node).get_parent()
			if pai != null:
				pai.remove_child(objeto)
		objeto.free()
	_tracked_objects.clear()


## Marca o teste como pulado quando uma precondição não existe.
func skip(motivo: String = "") -> void:
	_skipped = true
	_skip_reason = motivo


# ----- assertivas -----

func assert_true(condicao: bool, msg: String = "") -> void:
	_assertion_count += 1
	if _failed:
		return
	if not condicao:
		_failed = true
		_message = msg if msg else "Expected true"


func assert_false(condicao: bool, msg: String = "") -> void:
	_assertion_count += 1
	if _failed:
		return
	if condicao:
		_failed = true
		_message = msg if msg else "Expected false"


func assert_eq(atual: Variant, esperado: Variant, msg: String = "") -> void:
	_assertion_count += 1
	if _failed:
		return
	if atual != esperado:
		_failed = true
		_message = msg if msg else "Expected %s, got %s" % [str(esperado), str(atual)]


func assert_ne(atual: Variant, nao_esperado: Variant, msg: String = "") -> void:
	_assertion_count += 1
	if _failed:
		return
	if atual == nao_esperado:
		_failed = true
		_message = msg if msg else "Expected value != %s" % str(nao_esperado)


func assert_gt(atual: Variant, limite: Variant, msg: String = "") -> void:
	_assertion_count += 1
	if _failed:
		return
	if not (atual > limite):
		_failed = true
		_message = msg if msg else "Expected %s > %s" % [str(atual), str(limite)]


func assert_has_key(dicionario: Variant, chave: String, msg: String = "") -> void:
	_assertion_count += 1
	if _failed:
		return
	if not dicionario is Dictionary:
		_failed = true
		_message = msg if msg else "Expected Dictionary, got %s" % type_string(typeof(dicionario))
		return
	if not dicionario.has(chave):
		_failed = true
		_message = msg if msg else "Missing key: %s (keys: %s)" % [chave, str(dicionario.keys())]


func assert_contains(palheiro: Variant, agulha: Variant, msg: String = "") -> void:
	_assertion_count += 1
	if _failed:
		return
	if palheiro is String:
		if palheiro.find(str(agulha)) == -1:
			_failed = true
			_message = msg if msg else "'%s' not found in '%s'" % [str(agulha), palheiro]
	elif palheiro is Array:
		if not palheiro.has(agulha):
			_failed = true
			_message = msg if msg else "%s not found in array" % str(agulha)
	else:
		_failed = true
		_message = msg if msg else "assert_contains requires String or Array"
