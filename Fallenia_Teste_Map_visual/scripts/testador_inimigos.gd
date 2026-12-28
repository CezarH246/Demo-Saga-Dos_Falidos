extends Node
# Testador da cena TesteInimigos: um inimigo por vez na luta, atacando os herois.
#   Z / X      = inimigo anterior / proximo (recarrega a cena com ele)
#   1 ou Espaco = o inimigo ataca o heroi alvo
#   H          = troca o heroi alvo (Caesar, Guinaven, Lucratis)
#   (da HUD) D = o inimigo ataca e o heroi da vez defende; S = ataca e o heroi toma o golpe
#   L          = modo leve (PC sem placa de video)
# Este no precisa vir ANTES do HudBatalha na cena: troca o sprite antes de a HUD montar as barras.

# inimigos comuns, na ordem em que vamos fazer os ataques (os chefes entram depois:
# tritao_capitao, tritao_rei, bandido_chefe, matriarca_cristalina)
const INIMIGOS := [
	"tritao_escaramucador", "tritao_sentinela_coral", "tritao_maga_profundezas", "tritao_cantora_mares",
	"tritao_bruxo_abissal", "tritao_gigante_mares",
	"bandido_lamina", "bandido_arqueiro", "bandido_brutamontes",
	"encrenqueiro_barbudo", "encrenqueiro_gordo", "encrenqueiro_magro",
	"lobo_cinza", "lobo_preto", "aranha", "aranha_cristal", "escorpiao", "escorpiao_cristal",
	# miniboss (depois dos comuns)
	"bandido_chefe", "tritao_capitao",
]
const HEROIS := ["caesar", "guinaven", "lucratis"]

static var pagina := 0
static var heroi := 0
var rotulo: Label
var modo_leve := false

func _ready() -> void:
	_montar_pagina()
	var camada := CanvasLayer.new()
	camada.layer = 40
	add_child(camada)
	rotulo = Label.new()
	rotulo.position = Vector2(40, 1000)
	rotulo.add_theme_font_size_override("font_size", 30)
	rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
	rotulo.add_theme_constant_override("outline_size", 8)
	camada.add_child(rotulo)
	_atualizar_rotulo()

# coloca os inimigos da pagina nos slots: troca a folha de animacao, o nome (a HUD usa o nome do no)
# e a altura do sprite (pes no chao, pelo tamanho do quadro do idle)
func _montar_pagina() -> void:
	var grupo := get_parent().get_node("Combate/Inimigos")
	var slots: Array = []
	for sl in grupo.get_children():
		if sl is Node3D:
			slots.append(sl)
	# fica so o slot 1 (meio da tela, na frente); os outros saem da luta
	for i in range(1, slots.size()):
		grupo.remove_child(slots[i])
		slots[i].queue_free()
	var slot: Node3D = slots[0]
	slot.position = Vector3(-4.2, 0, 0.6)
	var pasta: String = INIMIGOS[pagina]
	var spr: AnimatedSprite3D = null
	for f in slot.get_children():
		if f is AnimatedSprite3D:
			spr = f
	var frames: SpriteFrames = load("res://assets/inimigos/%s/%s_frames.tres" % [pasta, pasta])
	if spr == null or frames == null:
		return
	spr.sprite_frames = frames
	spr.name = _nome_no(pasta)
	spr.play("idle")
	var tex := frames.get_frame_texture("idle", 0)
	if tex:
		spr.position.y = tex.get_height() * spr.pixel_size * 0.49

func _nome_no(pasta: String) -> String:
	# "tritao_sentinela_coral" -> "TritaoSentinelaCoral" (a HUD poe os acentos e espacos)
	var r := ""
	for p in pasta.split("_"):
		r += String(p).capitalize().replace(" ", "")
	return r

func _hud():
	return get_parent().get_node_or_null("HudBatalha")

func _atualizar_rotulo() -> void:
	var h = _hud()
	var nome := _nome_no(INIMIGOS[pagina])
	rotulo.text = ("LEVE  " if modo_leve else "") + "INIMIGO %d/%d: %s [Z/X]   ataque [1 ou Espaco]   alvo: %s [H]   [L] leve" % [
		pagina + 1, INIMIGOS.size(), h._nome_bonito(nome) if h else nome, String(HEROIS[heroi]).capitalize()]

# na cena de teste e sempre a vez do inimigo: os 3 cards dos herois ficam recolhidos
func _process(_d: float) -> void:
	var hud = _hud()
	if hud and not hud.animador.ocupado and hud.estado_painel != "inimigo":
		hud._mudar_estado_painel("inimigo")

func _atacar(k: int) -> void:
	var hud = _hud()
	if hud == null or hud.animador.ocupado:
		return
	if k >= hud.inimigos.size():
		return
	hud.animador.executar(HEROIS[heroi], "dano", k)

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match ev.keycode:
		KEY_Z, KEY_X:
			pagina = posmod(pagina + (1 if ev.keycode == KEY_X else -1), INIMIGOS.size())
			# marca a tecla antes de sair da arvore e recarrega no fim do quadro (senao o viewport some
			# no meio da funcao e o erro fechava a janela)
			get_viewport().set_input_as_handled()
			get_tree().call_deferred("reload_current_scene")
			return
		KEY_H:
			heroi = (heroi + 1) % HEROIS.size()
			_atualizar_rotulo()
		KEY_1, KEY_SPACE:
			_atacar(0)
		KEY_L:
			modo_leve = not modo_leve
			var vp := get_viewport()
			vp.scaling_3d_scale = 0.5 if modo_leve else 1.0
			vp.msaa_3d = Viewport.MSAA_DISABLED if modo_leve else Viewport.MSAA_2X
			var we := get_parent().find_child("WorldEnvironment", true, false) as WorldEnvironment
			if we and we.environment:
				we.environment.ssao_enabled = not modo_leve
				we.environment.volumetric_fog_enabled = not modo_leve
			_atualizar_rotulo()
		_:
			return
	get_viewport().set_input_as_handled()
