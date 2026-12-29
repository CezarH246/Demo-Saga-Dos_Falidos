extends Node
# Testador das lutas de chefe (cenas TesteChefeMatriarca e TesteChefeRei, herdadas das arenas reais).
#   Tab        = troca a luta (Matriarca Cristalina <-> Rei Tritao)
#   1..9       = acoes do chefe (lista no rodape)
#   0          = recomeca a luta (recarrega a cena)
#   H          = troca o heroi alvo (Caesar, Guinaven, Lucratis, Mikalel)
#   L          = modo leve (autoload ModoLeve)
# Os herois atacam pelo menu da HUD normalmente (para testar fraquezas, Break, cristais...).
# Mikalel ainda nao tem animacoes de combate: entra com a sprite de exploracao, sem card na HUD,
# so para simular (idle, alvo dos golpes e a Balada da Perola na luta do Rei).

const CENAS := {
	"matriarca": "res://cenas/batalha/TesteChefeMatriarca.tscn",
	"rei": "res://cenas/batalha/TesteChefeRei.tscn",
}
const ACOES := {
	"matriarca": [
		["Pinças", "acao", "ataque"],
		["Ferroada", "acao", "ferroada"],
		["Teia", "acao", "teia"],
		["Invocar filhotes", "acao", "invocar"],
		["Chuva de Cristais", "acao", "chuva_cristais"],
		["Fase 2 (fúria)", "estado", "fase2"],
		["Break", "estado", "break"],
		["Derrota", "estado", "derrota"],
		["Entrada", "estado", "entrada"],
	],
	"rei": [
		["Tridente", "acao", "ataque"],
		["Maremoto", "acao", "maremoto"],
		["Regeneração", "acao", "regeneracao"],
		["Invocar tritões", "acao", "invocar"],
		["Fase 2 (fúria)", "estado", "fase2"],
		["Balada da Pérola", "balada", ""],
		["Break", "estado", "break"],
		["Libertar (cena final)", "estado", "libertar"],
		["Entrada", "estado", "entrada"],
	],
}
const ALVOS := ["caesar", "guinaven", "lucratis", "mikalel"]
const MIKALEL_FRAMES := "res://assets/herois/mikalel/batalha_teste/mikalel_teste_frames.tres"
const MIKALEL_PS := EscalaBatalha.PS_HEROI   # mesmo pixel dos outros herois (folha ja reduzida para a mesma densidade)
const MIKALEL_PE_PX := 65.0     # linha dos pes no quadro de 76 px

static var alvo := 0
var luta := "matriarca"
var rotulo: Label
var mikalel: AnimatedSprite3D

func _ready() -> void:
	# a HUD so comeca a demonstracao um quadro depois do _ready dela: desliga antes
	var h0 = _hud()
	if h0:
		h0.demonstracao = false
	luta = "rei" if get_parent().find_child("TritaoRei", true, false) else "matriarca"
	_criar_mikalel()
	_preparar_chefe()
	if luta == "matriarca":
		_marcadores_reforco()
	var camada := CanvasLayer.new()
	camada.layer = 40
	add_child(camada)
	rotulo = Label.new()
	rotulo.position = Vector2(30, 960)
	rotulo.add_theme_font_size_override("font_size", 24)
	rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
	rotulo.add_theme_constant_override("outline_size", 8)
	camada.add_child(rotulo)
	_atualizar_rotulo()

func _hud():
	return get_parent().get_node_or_null("HudBatalha")

func _anim():
	var h = _hud()
	return h.animador if h else null

# o chefe e o inimigo 0 (Slot1). As folhas tem alturas diferentes: guarda a do idle para alinhar os pes.
func _chefe() -> AnimatedSprite3D:
	var slot := get_parent().get_node_or_null("Combate/Inimigos/Slot1")
	if slot == null:
		return null
	for f in slot.get_children():
		if f is AnimatedSprite3D:
			return f
	return null

func _preparar_chefe() -> void:
	var c := _chefe()
	if c and c.sprite_frames:
		var tx := c.sprite_frames.get_frame_texture("idle", 0)
		if tx:
			c.set_meta("h_base", tx.get_height())

# Mikalel: fora de Combate/Herois (a HUD so monta os 3 cards), na frente a direita do grupo
func _criar_mikalel() -> void:
	var frames: SpriteFrames = load(MIKALEL_FRAMES)
	if frames == null:
		return
	var slot := Marker3D.new()
	slot.name = "SlotMikalel"
	get_parent().get_node("Combate").add_child(slot)
	slot.position = Vector3(5.5, 0, 3.4)
	mikalel = AnimatedSprite3D.new()
	mikalel.name = "Mikalel"
	mikalel.sprite_frames = frames
	mikalel.pixel_size = MIKALEL_PS
	mikalel.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	mikalel.shaded = true
	mikalel.layers = 2
	mikalel.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	mikalel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mikalel.position.y = (MIKALEL_PE_PX - 38.0) * MIKALEL_PS
	slot.add_child(mikalel)
	mikalel.play("idle")
	# sombra simples nos pes
	var heroi := get_parent().find_child("Caesar", true, false)
	if heroi:
		var sombra := heroi.get_parent().get_node_or_null("Sombra")
		if sombra:
			var s2: Node3D = sombra.duplicate()
			s2.scale = Vector3(0.8, 0.8, 0.8)
			slot.add_child(s2)

# filhotes da Matriarca descem do teto (AranhaReforco da arena) em pontos livres perto dela
var marcadores_reforco: Array = []
func _marcadores_reforco() -> void:
	for p in [Vector3(-3.6, 0, 0.9), Vector3(-8.6, 0, 0.6)]:
		var m := Marker3D.new()
		get_parent().get_node("Combate").add_child(m)
		m.position = p
		marcadores_reforco.append(m)

func _atualizar_rotulo() -> void:
	if rotulo == null:
		return
	var nomes := []
	var i := 1
	for a in ACOES[luta]:
		nomes.append("%d %s" % [i, a[0]])
		i += 1
	var c := _chefe()
	var fase := " · FASE 2" if c and c.get_meta("furioso", false) else ""
	rotulo.text = "%s%s   [Tab] troca a luta   [0] recomeça   alvo: %s [H]   [L] modo leve\n%s" % [
		"MATRIARCA CRISTALINA" if luta == "matriarca" else "REI TRITÃO", fase,
		String(ALVOS[alvo]).capitalize(), "   ".join(nomes)]

func _process(_d: float) -> void:
	# a fase aparece no rodape assim que muda
	if Engine.get_process_frames() % 20 == 0:
		_atualizar_rotulo()

func _fazer(i: int) -> void:
	var lista: Array = ACOES[luta]
	if i >= lista.size():
		return
	var an = _anim()
	if an == null or an.ocupado:
		return
	var a: Array = lista[i]
	match a[1]:
		"acao":
			if a[2] == "invocar" and luta == "matriarca":
				_invocar_filhotes()
			an.chefe_acao(0, a[2], ALVOS[alvo])
		"estado":
			an.chefe_estado(0, a[2])
		"balada":
			_balada()

func _invocar_filhotes() -> void:
	# no quadro da invocacao, as duas aranhas de reforco descem do teto
	var c := _chefe()
	if c == null:
		return
	var imp: int = int(c.sprite_frames.get_meta("impacto_invocar", 13))
	while c.animation != "invocar":
		await get_tree().process_frame
	while c.animation == "invocar" and c.frame < imp:
		await c.frame_changed
	var k := 0
	for r in get_parent().find_children("AranhaReforco*", "", true, false):
		if r.has_method("descer") and k < marcadores_reforco.size():
			r.descer(marcadores_reforco[k])
			k += 1

# Balada da Perola: Mikalel tira o alaude das costas e toca; a regeneracao do Rei para por alguns turnos
func _balada() -> void:
	if mikalel == null:
		return
	var an = _anim()
	an.ocupado = true
	an.acao_atual = "balada"
	an.id_atual = "mikalel"
	an._m("mikalel", "inicio", {"spr": mikalel})
	mikalel.play("balada")
	var imp: int = int(mikalel.sprite_frames.get_meta("impacto_balada", 16))
	while mikalel.animation == "balada" and mikalel.frame < imp:
		await mikalel.frame_changed
	an._m("mikalel", "balada", {"spr": mikalel, "rei": _chefe(), "k": 0})
	await mikalel.animation_finished
	mikalel.play("idle")
	an._m("mikalel", "fim_balada", {"spr": mikalel})
	an.ocupado = false

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match ev.keycode:
		KEY_TAB:
			get_viewport().set_input_as_handled()
			get_tree().call_deferred("change_scene_to_file", CENAS["rei" if luta == "matriarca" else "matriarca"])
			return
		KEY_0:
			get_viewport().set_input_as_handled()
			get_tree().call_deferred("reload_current_scene")
			return
		KEY_H:
			alvo = (alvo + 1) % ALVOS.size()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_fazer(ev.keycode - KEY_1)
		_:
			return
	_atualizar_rotulo()
	get_viewport().set_input_as_handled()
