class_name CameraExploracao
extends Camera3D
## Câmera HD-2D da exploração (estilo Octopath Traveler): baixa, inclinada,
## sempre na mesma direção, acompanhando o alvo com suavidade.
## O desfoque na frente e atrás (efeito miniatura) fica em "attributes".

## Quem a câmera segue (normalmente o Cezar).
@export var alvo: Node3D
## Onde a câmera fica em relação ao alvo (altura e distância).
@export var deslocamento: Vector3 = Vector3(0.0, 9.5, 12.0)
## Ponto do alvo para onde ela olha (um pouco acima dos pés).
@export var altura_do_olhar: float = 0.8
## Quanto maior, mais rápido ela alcança o alvo.
@export var suavidade: float = 5.0


func _ready() -> void:
	teleportar()


## Vai direto para a posição certa (início do mapa, volta da batalha).
func teleportar() -> void:
	if alvo == null:
		return
	var foco := alvo.global_position + Vector3(0.0, altura_do_olhar, 0.0)
	look_at_from_position(foco + deslocamento - Vector3(0.0, altura_do_olhar, 0.0), foco, Vector3.UP)


func _process(delta: float) -> void:
	if alvo == null:
		return
	# Só transladamos: a inclinação fica fixa, como nos jogos HD-2D.
	var destino := alvo.global_position + deslocamento
	global_position = global_position.lerp(destino, 1.0 - exp(-suavidade * delta))
