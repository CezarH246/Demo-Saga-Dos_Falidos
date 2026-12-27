extends StaticBody3D
## Parede com rachaduras: o Lucratis quebra (habilidade de exploracao) e abre o caminho oculto.

@export var liga_a := Vector2i(-1, -1)     # celulas do labirinto que a parede separa
@export var liga_b := Vector2i(-1, -1)
@export var salas: NodePath
@export var cor_po := Color(0.55, 0.42, 0.32)   # poeira: terra no porao, lilas na geoda
var quebrada := false

func _ready() -> void:
	add_to_group("parede_rachada")

func quebrar() -> void:
	if quebrada: return
	quebrada = true
	var forma := get_node_or_null("Forma") as CollisionShape3D
	if forma: forma.set_deferred("disabled", true)
	# poeira e pedrinhas
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.2, 1.6, 1.2)
	pm.direction = Vector3(0, 1, 0); pm.spread = 70.0
	pm.initial_velocity_min = 1.5; pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.5; pm.scale_max = 1.6
	pm.color = cor_po
	var q := QuadMesh.new(); q.size = Vector2(0.18, 0.18)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	p.process_material = pm; p.draw_pass_1 = q
	p.amount = 60; p.lifetime = 1.4; p.one_shot = true; p.explosiveness = 0.9
	p.position = Vector3(0, 1.6, 0)
	add_child(p); p.emitting = true
	var rocha := get_node_or_null("Rocha") as Node3D
	if rocha:
		var t := create_tween()
		t.tween_property(rocha, "scale", Vector3(1.05, 0.02, 1.05), 0.45).set_ease(Tween.EASE_IN)
		t.tween_callback(rocha.hide)
		var quebrado := get_node_or_null("Quebrado") as Node3D   # versao estilhacada (cristal da geoda)
		if quebrado: t.tween_callback(quebrado.show)
	var s := get_node_or_null(salas)
	if s and s.has_method("abrir_ligacao"): s.abrir_ligacao(liga_a, liga_b)
