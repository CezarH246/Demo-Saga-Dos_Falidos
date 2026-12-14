class_name NumeroDano
extends Label3D
## Número que sobe e some (dano, cura, bônus). Cena: scenes/efeitos/numero_dano.tscn.

## Sobe por 1 s e some a partir de 0,6 s.
func mostrar(texto: String, cor: Color) -> void:
	text = texto
	modulate = cor
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y + 0.9, 1.0)
	tween.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tween.finished.connect(queue_free)
