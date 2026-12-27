extends Node2D

const MAP_WIDTH := 1280
const MAP_HEIGHT := 720
const MAP_FPS := {
	"mapa_tritao": 12.0,
	"mapa_covil_tritão": 24.0,
	"mapa_tritao_posboss": 12.0,
}
const PLAYER_SPEED := 120.0
const FOLLOW_SPEED := 110.0
const FOLLOW_DELAY := 24
const ANIMATION_INTERVAL := 0.12
const COLLISION_DATA_PATH := "res://assets/mapas_animados/colisao_covil.json"
## Pastas de caminhada do Guilherme (o exportador gerou nomes com sufixo).
const PASTAS_GUILHERME := {
	"east": "east-e39e0c32",
	"north": "north",
	"south": "south",
	"west": "west-cdc3a2ce",
}
## Pastas de caminhada do Lucas. O exportador gerou três versões de "oeste";
## "west-9c02d4b6" é a que corresponde ao espelho do quadro leste.
const PASTAS_LUCAS := {
	"east": "east",
	"north": "north",
	"south": "south",
	"west": "west-9c02d4b6",
}

var map_sprite: Sprite2D
var actors_root: Node2D
var boss_sprite: AnimatedSprite2D
var player: Dictionary
var party: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var frame_index := 0
var frame_time := 0.0
var current_map := "mapa_tritao"
var map_frame_count := 84
var collision_blocks: Array[Rect2] = []
var floor_polygons: Array[PackedVector2Array] = []
var post_boss_floor: Array[PackedVector2Array] = []
var occluders: Array[PackedVector2Array] = []
var boss_defeated := false
var status_label: Label

func _ready() -> void:
	map_sprite = Sprite2D.new()
	map_sprite.position = Vector2(MAP_WIDTH / 2.0, MAP_HEIGHT / 2.0)
	add_child(map_sprite)

	actors_root = Node2D.new()
	actors_root.y_sort_enabled = true
	add_child(actors_root)

	_load_collision_data()
	_create_party()
	_create_roaming_enemies()
	_load_map(current_map, 84)
	_create_status_ui()
	_play_exploration_music()

	var camera := Camera2D.new()
	camera.enabled = true
	camera.position = Vector2(MAP_WIDTH / 2.0, MAP_HEIGHT / 2.0)
	add_child(camera)

func _process(delta: float) -> void:
	frame_time += delta
	var frame_interval: float = 1.0 / float(MAP_FPS.get(current_map, 12.0))
	while frame_time >= frame_interval:
		frame_time -= frame_interval
		frame_index = (frame_index + 1) % map_frame_count
		_load_map_frame()

	_update_actor_animations(delta)
	_update_occlusion()

func _physics_process(delta: float) -> void:
	var input_direction := Input.get_vector(
		"ui_left", "ui_right", "ui_up", "ui_down"
	)
	if Input.is_key_pressed(KEY_A):
		input_direction.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_direction.x += 1.0
	if Input.is_key_pressed(KEY_W):
		input_direction.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		input_direction.y += 1.0
	input_direction = input_direction.normalized()

	_move_party_member(player, input_direction * PLAYER_SPEED * delta)
	_update_followers(delta)
	_update_roaming_enemies(delta)
	_update_status()

func _load_collision_data() -> void:
	var file := FileAccess.open(COLLISION_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Não foi possível abrir os dados de colisão: %s" % COLLISION_DATA_PATH)
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Formato inválido em %s" % COLLISION_DATA_PATH)
		return

	collision_blocks.clear()
	for item: Variant in parsed.get("bloqueios", []):
		if typeof(item) != TYPE_ARRAY or item.size() != 4:
			push_error("Retângulo de bloqueio inválido em %s" % COLLISION_DATA_PATH)
			continue
		collision_blocks.append(Rect2(
			Vector2(float(item[0]), float(item[1])),
			Vector2(float(item[2]), float(item[3]))
		))

	floor_polygons = _parse_polygons(parsed.get("chao", []), "chao")
	post_boss_floor = _parse_polygons(parsed.get("chao_posboss", []), "chao_posboss")
	occluders = _parse_polygons(parsed.get("oclusores", []), "oclusores")

func _parse_polygons(raw_polygons: Variant, field_name: String) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if typeof(raw_polygons) != TYPE_ARRAY:
		push_error("O campo '%s' deve ser uma lista de polígonos." % field_name)
		return result

	for raw_polygon: Variant in raw_polygons:
		if typeof(raw_polygon) != TYPE_ARRAY or raw_polygon.size() < 3:
			push_error("Polígono inválido no campo '%s'." % field_name)
			continue
		var polygon := PackedVector2Array()
		var valid := true
		for raw_point: Variant in raw_polygon:
			if typeof(raw_point) != TYPE_ARRAY or raw_point.size() != 2:
				valid = false
				break
			polygon.append(Vector2(float(raw_point[0]), float(raw_point[1])))
		if valid:
			result.append(polygon)
		else:
			push_error("Ponto inválido em um polígono do campo '%s'." % field_name)
	return result

func _create_party() -> void:
	var start := Vector2(1172.0, 190.0)
	player = _create_actor(
		"Cezar",
		"res://personagens/Cezar_O_Ladino",
		start,
		1.0,
		"cezar"
	)
	var lucas := _create_actor(
		"Lucas",
		"res://personagens/Lucas_O_Barbaro",
		start + Vector2(24.0, 8.0),
		1.2,
		"lucas"
	)
	var guilherme := _create_actor(
		"Guilherme",
		"res://personagens/Guilherme_O_Mago",
		start + Vector2(48.0, 16.0),
		1.0,
		"guilherme"
	)
	lucas["follow_target"] = player
	guilherme["follow_target"] = lucas
	party = [player, lucas, guilherme]

func _create_actor(
	actor_name: String,
	character_root: String,
	foot_position: Vector2,
	sprite_scale: float,
	animation_set: String
) -> Dictionary:
	var body := CharacterBody2D.new()
	body.name = actor_name
	body.position = foot_position
	actors_root.add_child(body)

	var sprite := Sprite2D.new()
	sprite.position = Vector2(0.0, -32.0 * sprite_scale)
	sprite.scale = Vector2.ONE * sprite_scale
	body.add_child(sprite)

	var idle_frames: Dictionary = {}
	var walk_frames: Dictionary = {}
	for direction in ["south", "north", "east", "west"]:
		var idle_path := "%s/Idle/rotations/%s.png" % [character_root, direction]
		var idle_texture := load(idle_path) as Texture2D
		if idle_texture == null:
			push_error("Sprite parado não encontrado: %s" % idle_path)
		else:
			idle_frames[direction] = idle_texture
		walk_frames[direction] = _load_walk_frames(character_root, animation_set, direction)

	var actor := {
		"name": actor_name,
		"body": body,
		"sprite": sprite,
		"idle_frames": idle_frames,
		"walk_frames": walk_frames,
		"direction": "south",
		"frame": 0,
		"frame_time": 0.0,
		"moving": false,
		"speed": FOLLOW_SPEED if actor_name != "Cezar" else PLAYER_SPEED,
		"history": [foot_position],
		"follow_target": {},
	}
	_set_actor_frame(actor, false)
	return actor

func _load_walk_frames(
	character_root: String,
	animation_set: String,
	direction: String
) -> Array[Texture2D]:
	var animation_dir := ""
	match animation_set:
		"cezar":
			animation_dir = "Idle/animations/Walking/%s" % direction
		"lucas":
			var direction_folder: String = PASTAS_LUCAS.get(direction, direction)
			animation_dir = "Idle/animations/Walking/%s" % direction_folder
		"guilherme":
			var direction_folder: String = PASTAS_GUILHERME.get(direction, direction)
			animation_dir = "Idle/animations/Walk/%s" % direction_folder
		"fish":
			animation_dir = "Idle/animations/Walk/%s" % direction

	var frames: Array[Texture2D] = []
	for index in range(100):
		var path := "%s/%s/frame_%03d.png" % [character_root, animation_dir, index]
		if not FileAccess.file_exists(path):
			break
		var texture := load(path) as Texture2D
		if texture == null:
			push_error("Quadro de caminhada inválido: %s" % path)
			break
		frames.append(texture)
	if frames.is_empty():
		push_error("Animação de caminhada não encontrada: %s/%s" % [character_root, animation_dir])
	return frames

func _create_roaming_enemies() -> void:
	var enemy_root := "res://inimigos/Inimgo_Peixei"
	for patrol in [
		{"position": Vector2(780.0, 368.0), "axis": Vector2.RIGHT, "distance": 90.0},
		{"position": Vector2(520.0, 505.0), "axis": Vector2.RIGHT, "distance": 75.0},
	]:
		var enemy := _create_actor(
			"Guarda",
			enemy_root,
			patrol["position"],
			1.0,
			"fish"
		)
		enemy["axis"] = patrol["axis"]
		enemy["origin"] = patrol["position"]
		enemy["patrol_distance"] = patrol["distance"]
		enemy["speed"] = 45.0
		enemies.append(enemy)

func _move_party_member(actor: Dictionary, movement: Vector2) -> void:
	var body: CharacterBody2D = actor["body"]
	var moved := false
	if movement.length_squared() > 0.0:
		var direction := _direction_name(movement)
		actor["direction"] = direction
		var current_position := body.position
		var x_candidate := current_position + Vector2(movement.x, 0.0)
		if _can_stand_at(x_candidate):
			body.position.x = x_candidate.x
			moved = true
		var y_candidate := body.position + Vector2(0.0, movement.y)
		if _can_stand_at(y_candidate):
			body.position.y = y_candidate.y
			moved = true
	actor["moving"] = moved
	if moved:
		_append_history(actor, body.position)

func _update_followers(delta: float) -> void:
	for index in range(1, party.size()):
		var follower: Dictionary = party[index]
		var target: Dictionary = follower["follow_target"]
		var target_history: Array = target["history"]
		var target_position: Vector2 = target["body"].position
		if target_history.size() >= FOLLOW_DELAY:
			target_position = target_history[target_history.size() - FOLLOW_DELAY]

		var body: CharacterBody2D = follower["body"]
		var difference := target_position - body.position
		if difference.length() <= 28.0:
			follower["moving"] = false
			follower["direction"] = target["direction"]
			continue
		var movement := difference.normalized() * minf(
			difference.length(),
			float(follower["speed"]) * delta
		)
		_move_party_member(follower, movement)

func _update_roaming_enemies(delta: float) -> void:
	if current_map != "mapa_tritao":
		return
	for enemy: Dictionary in enemies:
		var body: CharacterBody2D = enemy["body"]
		var origin: Vector2 = enemy["origin"]
		var axis: Vector2 = enemy["axis"]
		var offset := (body.position - origin).dot(axis)
		if absf(offset) >= float(enemy["patrol_distance"]):
			enemy["axis"] = -axis
			axis = -axis
		var before_move := body.position
		_move_party_member(enemy, axis * float(enemy["speed"]) * delta)
		if body.position.is_equal_approx(before_move):
			enemy["axis"] = -axis

func _can_stand_at(foot_position: Vector2) -> bool:
	if foot_position.x < 8.0 or foot_position.x >= MAP_WIDTH - 8.0:
		return false
	if foot_position.y < 8.0 or foot_position.y >= MAP_HEIGHT - 8.0:
		return false

	if current_map == "mapa_tritao" or current_map == "mapa_tritao_posboss":
		var test_rect := Rect2(foot_position + Vector2(-12.0, -8.0), Vector2(24.0, 8.0))
		for block in collision_blocks:
			if test_rect.intersects(block):
				return false

		var allowed_polygons := floor_polygons.duplicate()
		if current_map == "mapa_tritao_posboss" or boss_defeated:
			allowed_polygons.append_array(post_boss_floor)
		for polygon in allowed_polygons:
			if Geometry2D.is_point_in_polygon(foot_position, polygon):
				return true
		return false
	return true

func _append_history(actor: Dictionary, posicao: Vector2) -> void:
	var history: Array = actor["history"]
	history.append(posicao)
	while history.size() > 80:
		history.pop_front()

func _update_actor_animations(delta: float) -> void:
	for actor: Dictionary in party + enemies:
		if actor["moving"]:
			actor["frame_time"] += delta
			var frames: Array = actor["walk_frames"][actor["direction"]]
			if not frames.is_empty() and actor["frame_time"] >= ANIMATION_INTERVAL:
				actor["frame_time"] -= ANIMATION_INTERVAL
				actor["frame"] = (int(actor["frame"]) + 1) % frames.size()
			_set_actor_frame(actor, true)
		else:
			actor["frame"] = 0
			actor["frame_time"] = 0.0
			_set_actor_frame(actor, false)

func _set_actor_frame(actor: Dictionary, walking: bool) -> void:
	var direction: String = actor["direction"]
	var sprite: Sprite2D = actor["sprite"]
	if walking:
		var frames: Array = actor["walk_frames"][direction]
		if not frames.is_empty():
			sprite.texture = frames[int(actor["frame"])]
			return
	var idle_frames: Dictionary = actor["idle_frames"]
	if idle_frames.has(direction):
		sprite.texture = idle_frames[direction]

func _update_occlusion() -> void:
	for actor: Dictionary in party + enemies:
		var sprite: Sprite2D = actor["sprite"]
		var feet: Vector2 = actor["body"].position
		var behind_object := false
		for polygon in occluders:
			if Geometry2D.is_point_in_polygon(feet, polygon):
				behind_object = true
				break
		sprite.modulate.a = 0.48 if behind_object else 1.0

func _direction_name(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "east" if direction.x > 0.0 else "west"
	return "south" if direction.y > 0.0 else "north"

func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	match key_event.keycode:
		KEY_1:
			_load_map("mapa_tritao", 84)
		KEY_2:
			_load_map("mapa_covil_tritão", 216)
		KEY_3:
			boss_defeated = true
			_load_map("mapa_tritao_posboss", 84)

func _load_map(map_name: String, frame_count: int) -> void:
	if current_map == map_name and map_sprite.texture != null:
		return
	current_map = map_name
	map_frame_count = frame_count
	frame_index = 0
	frame_time = 0.0
	_place_party_for_map(map_name)
	for enemy: Dictionary in enemies:
		enemy["body"].visible = map_name == "mapa_tritao"
	_load_map_frame()
	_sync_boss_sprite()

func _place_party_for_map(map_name: String) -> void:
	var leader_position := Vector2(1172.0, 190.0)
	if map_name == "mapa_covil_tritão":
		leader_position = Vector2(640.0, 620.0)
	elif map_name == "mapa_tritao_posboss":
		leader_position = Vector2(380.0, 420.0)

	for index in range(party.size()):
		var actor: Dictionary = party[index]
		var body: CharacterBody2D = actor["body"]
		body.position = leader_position + Vector2(index * 24.0, index * 8.0)
		actor["history"] = [body.position]
		actor["moving"] = false

func _sync_boss_sprite() -> void:
	if current_map != "mapa_covil_tritão":
		if is_instance_valid(boss_sprite):
			boss_sprite.queue_free()
		boss_sprite = null
		return
	if is_instance_valid(boss_sprite):
		return

	boss_sprite = AnimatedSprite2D.new()
	boss_sprite.name = "ReiTritao"
	boss_sprite.position = Vector2(640.0, 400.0)
	boss_sprite.set_script(load("res://scripts/gif_animation.gd"))
	actors_root.add_child(boss_sprite)
	var manifest_path := (
		"res://assets/animacoes_convertidas/assets/inimigos/Rei_Tritao/"
		+ "rei_tritao_idle/animation.json"
	)
	if not bool(boss_sprite.call("load_manifest", manifest_path)):
		boss_sprite.queue_free()
		boss_sprite = null

func _load_map_frame() -> void:
	var path := "res://assets/mapas_animados/%s/quadro_%03d.jpg" % [current_map, frame_index]
	var texture := load(path) as Texture2D
	if texture == null:
		push_error("Quadro do mapa não encontrado: %s" % path)
		return
	map_sprite.texture = texture

func _create_status_ui() -> void:
	status_label = Label.new()
	status_label.position = Vector2(18.0, 16.0)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
	status_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	status_label.add_theme_constant_override("shadow_offset_x", 2)
	status_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(status_label)
	_update_status()

func _update_status() -> void:
	if status_label == null:
		return
	status_label.text = (
		"WASD/setas: mover grupo | 1: covil  2: arena  3: pós-chefe"
		+ "\nCezar, Lucas e Guilherme"
	)

func _play_exploration_music() -> void:
	var music_path := "res://Trilha Sonora/Musica Exploracao Deep Cave.ogg"
	var stream := load(music_path) as AudioStream
	if stream == null:
		push_error("Música de exploração não encontrada: %s" % music_path)
		return
	var music := AudioStreamPlayer.new()
	music.stream = stream
	music.volume_db = -10.0
	add_child(music)
	music.play()
