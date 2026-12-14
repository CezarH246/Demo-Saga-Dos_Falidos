extends AnimatedSprite2D

const BASE_FRAME_RATE := 10.0
const DEFAULT_ANIMATION := "default"

func load_manifest(manifest_path: String) -> bool:
	var file := FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		push_error("Não foi possível abrir o manifesto de animação: %s" % manifest_path)
		return false

	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Manifesto de animação inválido: %s" % manifest_path)
		return false
	var frame_list: Variant = data.get("frames", null)
	if typeof(frame_list) != TYPE_ARRAY:
		push_error("Lista de quadros inválida no manifesto: %s" % manifest_path)
		return false

	var sprite_frames := SpriteFrames.new()
	if not sprite_frames.has_animation(DEFAULT_ANIMATION):
		sprite_frames.add_animation(DEFAULT_ANIMATION)
	sprite_frames.set_animation_loop(DEFAULT_ANIMATION, true)
	sprite_frames.set_animation_speed(DEFAULT_ANIMATION, BASE_FRAME_RATE)

	for frame_data: Variant in frame_list:
		if typeof(frame_data) != TYPE_DICTIONARY:
			push_error("Quadro inválido no manifesto: %s" % manifest_path)
			return false

		var resource_path: String = str(frame_data.get("path", ""))
		if not resource_path.begins_with("res://"):
			resource_path = "res://" + resource_path
		var texture := load(resource_path) as Texture2D
		if texture == null:
			push_error("Não foi possível carregar o quadro: %s" % resource_path)
			return false

		var duration_ms := maxf(10.0, float(frame_data.get("duration_ms", 100)))
		sprite_frames.add_frame(
			DEFAULT_ANIMATION,
			texture,
			duration_ms * BASE_FRAME_RATE / 1000.0
		)

	if sprite_frames.get_frame_count(DEFAULT_ANIMATION) == 0:
		push_error("A animação não contém quadros: %s" % manifest_path)
		return false

	self.sprite_frames = sprite_frames
	animation = DEFAULT_ANIMATION
	play()
	return true
