extends Node3D
## Tocha de parede de caverna escura. Comeca apagada; a Guinaven acende (habilidade
## de exploracao). Apagada so mostra o suporte; acesa liga chama, fagulhas e luz.

@export var acesa := false
var _energia := 2.4

func _ready() -> void:
	add_to_group("tocha")
	var l := get_node_or_null("Luz") as Light3D
	if l: _energia = l.light_energy
	_aplicar()

func _aplicar() -> void:
	for n in ["Chama", "Luz"]:
		var no := get_node_or_null(n) as Node3D
		if no: no.visible = acesa
	var f := get_node_or_null("Fagulhas") as GPUParticles3D
	if f: f.emitting = acesa; f.visible = acesa

func acender() -> void:
	if acesa: return
	acesa = true
	_aplicar()
	var ch := get_node_or_null("Chama") as Node3D
	var l := get_node_or_null("Luz") as Light3D
	var t := create_tween().set_parallel(true)
	if ch:
		ch.scale = Vector3.ONE * 0.1
		t.tween_property(ch, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if l:
		var alvo := l.light_energy if l.light_energy > 0.01 else _energia
		l.light_energy = 0.0
		t.tween_property(l, "light_energy", alvo * 1.6, 0.25)
		t.chain().tween_property(l, "light_energy", alvo, 0.5)
