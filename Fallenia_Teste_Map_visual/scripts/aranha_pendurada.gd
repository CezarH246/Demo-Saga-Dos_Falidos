extends Node3D
## Aranhinha descendo e subindo pelo fio de teia. O no fica no teto; os filhos
## "Fio" (MeshInstance3D com BoxMesh de 1 m de altura) e "Aranha" (sprite) sao
## ajustados a cada quadro.

@export var descida_min := 1.0     # metros abaixo do teto
@export var descida_max := 3.5
@export var velocidade := 0.35     # ciclos por segundo (aprox.)
@export var fase := 0.0
@export var pausa := 0.35          # fracao do ciclo parada embaixo

var _t := 0.0

func _process(delta: float) -> void:
	_t += delta * velocidade
	var c := fmod(_t + fase, 1.0)
	# sobe e desce com uma parada no ponto mais baixo (balancando um pouco)
	var k: float
	if c < 0.5 - pausa * 0.5:
		k = smoothstep(0.0, 1.0, c / (0.5 - pausa * 0.5))
	elif c < 0.5 + pausa * 0.5:
		k = 1.0 + sin(_t * 9.0) * 0.015
	else:
		k = 1.0 - smoothstep(0.0, 1.0, (c - 0.5 - pausa * 0.5) / (0.5 - pausa * 0.5))
	var d := lerpf(descida_min, descida_max, k)
	var a := $Aranha as Node3D
	a.position = Vector3(sin(_t * 2.3) * 0.04, -d, 0)
	var f := $Fio as Node3D
	f.scale = Vector3(1, d, 1)
	f.position = Vector3(0, -d * 0.5, 0)
