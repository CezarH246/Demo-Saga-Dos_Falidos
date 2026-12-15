class_name ArenaBatalha
extends Node3D
## Palco HD-2D de uma batalha: câmera, luz, chão, fundo, partículas e as
## POSIÇÕES onde heróis e inimigos ficam (Marker3D dentro de "Posicoes").
## Para criar uma arena nova (caverna, castelo...), duplique arena_docas.tscn,
## troque o fundo/cores e arraste os marcadores no editor.

@export_group("Câmera")
## A câmera olha para (0, alvo_y, 0) a partir de (0, altura, distancia).
@export var camera_altura: float = 4.3
@export var camera_distancia: float = 11.8
@export var camera_alvo_y: float = 0.55
## Balanço lento da câmera (0 desliga).
@export_range(0.0, 1.0) var camera_balanco: float = 0.35

var _tremor: float = 0.0
var _tempo: float = 0.0

@onready var camera: Camera3D = $Camera
@onready var _pos_herois: Node3D = $Posicoes/Herois
@onready var _pos_inimigos: Node3D = $Posicoes/Inimigos


func _ready() -> void:
	_posicionar_camera()


func _process(delta: float) -> void:
	_tempo += delta
	_tremor = maxf(_tremor - delta * 0.6, 0.0)
	_posicionar_camera()


## Treme a câmera (golpes fortes). Força de 0 a ~0.35.
func tremer(forca: float) -> void:
	_tremor = maxf(_tremor, forca)


## Posição de um herói: o marcador com o mesmo nome do nó (Cezar, Lucas...)
## ou, se não houver, o marcador na ordem do grupo.
func posicao_heroi(nome: String, indice: int) -> Vector3:
	var marcador := _pos_herois.get_node_or_null(nome) as Node3D
	if marcador == null:
		var lista := _pos_herois.get_children()
		marcador = lista[mini(indice, lista.size() - 1)]
	return marcador.global_position


## Posição de um inimigo. Um inimigo sozinho fica no marcador "Chefe".
func posicao_inimigo(indice: int, total: int) -> Vector3:
	if total == 1 and _pos_inimigos.has_node("Chefe"):
		return (_pos_inimigos.get_node("Chefe") as Node3D).global_position
	var marcador := _pos_inimigos.get_node_or_null("Inimigo%d" % (indice + 1)) as Node3D
	if marcador == null:
		marcador = _pos_inimigos.get_child(mini(indice, _pos_inimigos.get_child_count() - 1))
	return marcador.global_position


func _posicionar_camera() -> void:
	if camera == null:
		return
	var balanco := Vector3(sin(_tempo * 0.31) * 0.5, sin(_tempo * 0.23) * 0.12, 0.0) * camera_balanco
	var tremor := Vector3.ZERO
	if _tremor > 0.0:
		tremor = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _tremor * 0.3
	var posicao := Vector3(0.0, camera_altura, camera_distancia) + balanco + tremor
	camera.look_at_from_position(posicao, Vector3(balanco.x * 0.4, camera_alvo_y, 0.0), Vector3.UP)
