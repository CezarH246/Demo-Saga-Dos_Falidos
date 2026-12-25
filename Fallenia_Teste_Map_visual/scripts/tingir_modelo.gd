@tool
extends Node3D
## Variacao de cor por copia: multiplica a cor de todos os materiais do modelo
## por `tom`, sem mexer no arquivo original. Serve para casas repetidas nao
## parecerem a mesma casa. Anexe na raiz do modelo instanciado.

@export var tom := Color(1, 1, 1):
	set(v):
		tom = v
		if is_inside_tree(): _aplicar()

func _ready() -> void:
	_aplicar()

func _aplicar() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if base == null:
				continue
			var mat := base.duplicate() as BaseMaterial3D
			mat.albedo_color = base.albedo_color * tom
			mi.set_surface_override_material(i, mat)
