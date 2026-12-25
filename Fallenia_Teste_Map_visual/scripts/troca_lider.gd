extends Button
## Botao (e atalho Tab) para trocar o heroi lider na exploracao.
## Troca as animacoes do sprite do lider mantendo a direcao/estado atual.

@export var lider: NodePath
@export var nomes: PackedStringArray = ["Caesar", "Guinaven", "Lucratis", "Mikalel"]
@export var animacoes: Array[SpriteFrames] = []
@export var alturas: PackedInt32Array = [80, 80, 112, 80]    # altura do quadro de cada heroi (px)
@export var atalho := KEY_TAB

var _atual := 0

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(trocar)
	var l := get_node_or_null(lider)
	if l: l.set_meta("heroi", nomes[_atual])
	_texto()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == atalho:
		trocar()
		get_viewport().set_input_as_handled()

func trocar() -> void:
	if animacoes.is_empty(): return
	var l := get_node_or_null(lider)
	if l == null: return
	var s := l.get_node("Sprite") as AnimatedSprite3D
	var anim := s.animation
	_atual = (_atual + 1) % animacoes.size()
	s.sprite_frames = animacoes[_atual]
	s.offset = Vector2(0, alturas[_atual] / 2.0 - 4.0)
	if s.sprite_frames.has_animation(anim): s.play(anim)
	else: s.play(&"idle_0")
	# efeito curto de troca
	l.set_meta("heroi", nomes[_atual])
	s.modulate = Color(2.2, 2.0, 1.6)
	var t := create_tween()
	t.tween_property(s, "modulate", Color.WHITE, 0.35)
	_texto()

func _texto() -> void:
	text = "Líder: %s   [Tab]" % nomes[_atual]
