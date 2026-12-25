extends Node3D
## Cria a colisao exata a partir das malhas filhas (paredes organicas, chao, ponte do Ludo),
## para o heroi encostar no que ele ve, sem quinas invisiveis. Procura em toda a arvore abaixo.

func _ready() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh: mi.create_trimesh_collision()
