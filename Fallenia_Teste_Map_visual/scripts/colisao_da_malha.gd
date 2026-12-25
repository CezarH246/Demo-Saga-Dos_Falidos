extends Node3D
## Cria a colisao exata a partir das malhas filhas (paredes organicas do labirinto),
## para o heroi encostar na parede que ele ve, sem quinas invisiveis.

func _ready() -> void:
	for c in get_children():
		var m := c as MeshInstance3D
		if m and m.mesh:
			m.create_trimesh_collision()
