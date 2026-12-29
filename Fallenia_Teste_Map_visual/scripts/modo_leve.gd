extends Node
# Modo leve (autoload "ModoLeve"): para PC sem placa de video. Vale em TODAS as cenas do jogo.
#   L = liga / desliga (em qualquer cena; continua ligado ao trocar de cena e ao reabrir o jogo)
# O que muda: 3D em meia resolucao, sem MSAA, e no WorldEnvironment sem SSAO, SSIL, SDFGI,
# nevoa volumetrica e reflexos de tela. Ao desligar, tudo volta como estava na cena.

signal mudou(ligado: bool)

const ARQUIVO := "user://config.cfg"

var ligado := false
var _msaa_original := -1
var _aviso: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) == OK:
		ligado = bool(cfg.get_value("grafico", "modo_leve", false))
	# cada WorldEnvironment que entra (cena nova, recarga) recebe o modo atual
	get_tree().node_added.connect(_no_novo)
	var camada := CanvasLayer.new()
	camada.layer = 100
	add_child(camada)
	_aviso = Label.new()
	_aviso.text = "MODO LEVE [L]"
	_aviso.position = Vector2(16, 8)
	_aviso.add_theme_font_size_override("font_size", 20)
	_aviso.add_theme_color_override("font_color", Color(0.75, 1.0, 0.6))
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso.add_theme_constant_override("outline_size", 6)
	camada.add_child(_aviso)
	_aplicar.call_deferred()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_L:
		alternar()
		get_viewport().set_input_as_handled()

func alternar() -> void:
	ligado = not ligado
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO)
	cfg.set_value("grafico", "modo_leve", ligado)
	cfg.save(ARQUIVO)
	_aplicar()
	mudou.emit(ligado)

func _aplicar() -> void:
	var vp := get_viewport()
	if _msaa_original < 0:
		_msaa_original = vp.msaa_3d
	vp.scaling_3d_scale = 0.5 if ligado else 1.0
	vp.msaa_3d = Viewport.MSAA_DISABLED if ligado else _msaa_original
	for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_ambiente(we as WorldEnvironment)
	_aviso.visible = ligado

func _no_novo(n: Node) -> void:
	if n is WorldEnvironment:
		_ambiente.call_deferred(n)

func _ambiente(we: WorldEnvironment) -> void:
	if we == null or not is_instance_valid(we) or we.environment == null:
		return
	var env := we.environment
	# guarda como a cena era, uma vez, para poder voltar
	if not env.has_meta("leve_orig"):
		env.set_meta("leve_orig", {
			"ssao": env.ssao_enabled, "ssil": env.ssil_enabled, "sdfgi": env.sdfgi_enabled,
			"nevoa": env.volumetric_fog_enabled, "ssr": env.ssr_enabled})
	var o: Dictionary = env.get_meta("leve_orig")
	env.ssao_enabled = false if ligado else o.ssao
	env.ssil_enabled = false if ligado else o.ssil
	env.sdfgi_enabled = false if ligado else o.sdfgi
	env.volumetric_fog_enabled = false if ligado else o.nevoa
	env.ssr_enabled = false if ligado else o.ssr
