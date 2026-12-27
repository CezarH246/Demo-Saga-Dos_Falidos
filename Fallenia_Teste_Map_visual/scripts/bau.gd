@tool
extends Node3D
## Baú do mundo. A raridade do item define o visual: Normal = ferragens de
## ferro; Lendário e Ancestral = ferragens de ouro. Ao abrir, troca o modelo
## fechado pelo aberto.

signal foi_aberto(item: String)

const TEX_OURO := {
	"Fechado": preload("res://assets/floresta/modelos/bau_fechado_ouro.png"),
	"Aberto": preload("res://assets/floresta/modelos/bau_aberto_ouro.png"),
}

enum Raridade { NORMAL, LENDARIO, ANCESTRAL }

@export var raridade: Raridade = Raridade.NORMAL:
	set(v):
		raridade = v
		if is_node_ready(): _aplicar_visual()
@export var aberto := false:
	set(v):
		aberto = v
		if is_node_ready(): _aplicar_visual()
@export var item := ""   # id do item que o baú entrega (preenchido depois)

func dourado() -> bool:
	return raridade != Raridade.NORMAL

func _ready() -> void:
	if not Engine.is_editor_hint(): add_to_group("bau")
	_aplicar_visual()

func _aplicar_visual() -> void:
	$Fechado.visible = not aberto
	$Aberto.visible = aberto
	for parte in TEX_OURO:
		for mi in get_node(parte).find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for i in m.mesh.get_surface_count():
				var base := m.mesh.surface_get_material(i) as StandardMaterial3D
				if dourado() and base:
					var ouro := base.duplicate() as StandardMaterial3D
					ouro.albedo_texture = TEX_OURO[parte]
					# ouro com metal total fica escuro sem reflexo do ceu: metade metal, mais liso
					ouro.metallic = 0.45
					ouro.roughness = 0.55
					m.set_surface_override_material(i, ouro)
				else:
					m.set_surface_override_material(i, null)
	$Brilho.light_color = Color(1.0, 0.8, 0.35) if dourado() else Color(0.75, 0.85, 1.0)

## Chamado pela interação (botão E). Abre uma vez só.
func abrir() -> void:
	if aberto:
		return
	aberto = true
	$Fagulhas.emitting = true
	var t := create_tween()
	$Brilho.light_energy = 0.0
	t.tween_property($Brilho, "light_energy", {Raridade.NORMAL: 2.0, Raridade.LENDARIO: 3.0, Raridade.ANCESTRAL: 4.0}[raridade], 0.15)
	t.tween_property($Brilho, "light_energy", 0.0, 1.2)
	foi_aberto.emit(item)
