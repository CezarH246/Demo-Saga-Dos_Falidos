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

# Luta da Matriarca: 6 alvos. A metade cristalina (A, o sprite) e a organica (B, SlotOrganica no mesmo
# corpo), os 2 cristais da arena (Slot2 e Slot3, um de cada lado dela) e as 2 crias que ela invoca
# (Cria1 atras, Cria2 na frente). Invocar: na fase 1 chama as 2 crias e faz renascer os cristais que
# os herois quebraram; na fase 2 so chama as crias. Na furia, se nao houver cristal de pe para ela
# quebrar, ela chama as crias (animacao de invocar).
var marcadores_reforco: Array = []
var cristais_slots: Array = []
func _marcadores_reforco() -> void:
	for nome in ["Cria1", "Cria2"]:
		var slot := get_parent().get_node_or_null("Combate/Inimigos/" + nome) as Node3D
		if slot:
			marcadores_reforco.append(slot)
	for nome in ["Slot2", "Slot3"]:
		var slot := get_parent().get_node_or_null("Combate/Inimigos/" + nome) as Node3D
		if slot:
			cristais_slots.append(slot)

func _cristal_de_pe(slot: Node3D) -> bool:
	var cr := slot.get_node_or_null("Cristal") as Node3D
	return cr != null and cr.visible

func _cristais_de_pe() -> int:
	var n := 0
	for s in cristais_slots:
		if _cristal_de_pe(s):
			n += 1
	return n

# [Q] simula os herois quebrando os cristais (para testar o renascer no Invocar e a furia sem cristais)
func _quebrar_cristais() -> void:
	var fx := get_parent().get_node_or_null("EfeitosBatalha")
	var k := 0
	for s in cristais_slots:
		if _cristal_de_pe(s) and fx:
			get_tree().create_timer(0.35 * k).timeout.connect(fx.cristal_quebra.bind(s))
			k += 1

func _barras_slots(ver: bool) -> void:
	var h = _hud()
	if h:
		for s in marcadores_reforco:
			h.ativar_inimigo(s, ver)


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
	rotulo.text = "%s%s   [Tab] troca a luta   [0] recomeça   alvo: %s [H]   [Q] quebra os cristais   [K] derruba tritão   [L] modo leve\n%s" % [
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
			elif a[2] == "invocar":
				_invocar_tritoes()
			an.chefe_acao(0, a[2], ALVOS[alvo])
		"estado":
			if a[2] == "fase2" and luta == "matriarca":
				_furia_sem_cristais(an)
			an.chefe_estado(0, a[2])
		"balada":
			_balada()

func _invocar_filhotes() -> void:
	var c := _chefe()
	if c == null:
		return
	var imp: int = int(c.sprite_frames.get_meta("impacto_invocar", 13))
	while c.animation != "invocar":
		await get_tree().process_frame
	while c.animation == "invocar" and c.frame < imp:
		await c.frame_changed
	_chamar_crias(c)

func _chamar_crias(c: AnimatedSprite3D) -> void:
	var fx := get_parent().get_node_or_null("EfeitosBatalha")
	# fase 1: os cristais quebrados renascem
	if not c.get_meta("furioso", false) and fx:
		for s in cristais_slots:
			if not _cristal_de_pe(s):
				fx.cristal_renasce(s, c)
	# as crias da luta anterior saem (no jogo, o sistema de batalha so preenche slots vazios)
	for s in marcadores_reforco:
		for f in (s as Node).get_children():
			f.queue_free()
	for r in get_parent().find_children("AranhaReforco*", "", true, false):
		(r as Node3D).visible = false
		r.remove_meta("fx_invocar")
	_barras_slots(false)
	# 2 crias, cada uma sorteada: aranhas descem do teto, escorpioes saem do chao (animacao emergir)
	var aranhas := get_parent().find_children("AranhaReforco*", "", true, false)
	var ia := 0
	var sorteio: Array = []
	for k in marcadores_reforco.size():
		sorteio.append(FILHOTES[randi() % FILHOTES.size()])
	# como na luta normal: o forte (de cristal) fica no slot de tras, o comum na frente
	sorteio.sort_custom(func(a, b): return (a in EscalaBatalha.FORTES) and not (b in EscalaBatalha.FORTES))
	for k in marcadores_reforco.size():
		var tipo: String = sorteio[k]
		var slot: Node3D = marcadores_reforco[k]
		if tipo.begins_with("aranha") and ia < aranhas.size():
			var r = aranhas[ia]
			ia += 1
			r.set_meta("slot", slot)
			_sortear_filhote(r, tipo)
			r.altura_teto = 11.0   # vem de fora da tela, pendurada no fio, que fica visivel a descida toda
			r.duracao = 1.9
			r.descer(slot)
			r.chegou.connect(_cria_chegou.bind(slot, r.get_node("Aranha"), tipo), CONNECT_ONE_SHOT)
		else:
			if tipo.begins_with("aranha"):
				tipo = "escorpiao"
			_emergir_escorpiao(tipo, slot, aranhas[0].get_node("Aranha") if aranhas.size() > 0 else null)

# furia sem cristal de pe para quebrar: no fim do grito ela chama as crias (animacao de invocar)
func _furia_sem_cristais(an) -> void:
	if _cristais_de_pe() > 0:
		return
	await get_tree().process_frame
	while an.ocupado:
		await get_tree().process_frame
	var c := _chefe()
	if c:
		_invocar_filhotes()
		an.chefe_acao(0, "invocar", ALVOS[alvo])

func _cria_chegou(_s, slot: Node3D, spr: AnimatedSprite3D, tipo: String) -> void:
	var h = _hud()
	if h:
		h.ativar_inimigo(slot, true, spr, tipo)

# cada aliado invocado e sorteado entre aranha, aranha de cristal, escorpiao e escorpiao de cristal
const FILHOTES := ["aranha", "aranha_cristal", "escorpiao", "escorpiao_cristal"]
func _sortear_filhote(r: Node, tipo: String) -> void:
	var spr := r.get_node_or_null("Aranha") as AnimatedSprite3D
	if spr == null:
		return
	var fr := load("res://assets/inimigos/%s/%s_frames.tres" % [tipo, tipo]) as SpriteFrames
	if fr == null:
		return
	spr.sprite_frames = fr
	spr.play("idle")
	var sl: Node3D = r.get_meta("slot") if r.has_meta("slot") else r
	var ps := EscalaBatalha.ps_na_tela(tipo, spr, sl, maxi(0, marcadores_reforco.find(sl)))
	spr.pixel_size = ps
	spr.scale = Vector3.ONE
	# pes no chao: o reforco apoia a base do quadro no chao; desce o desenho o vazio abaixo dos pes
	var corpo := EscalaBatalha._corpo(spr)
	if corpo.size.y > 0:
		spr.offset.y = -(float(corpo.size.x) - float(corpo.end.y))
	r.set_meta("tipo", tipo)

# tamanho na tela dos invocados: tabela EscalaBatalha.ESCALA_TELA (EscalaBatalha.ps_na_tela)

# altura do corpo (pixels opacos) de um quadro: Rect2i com end.y = base dos pes; size.x guarda a altura do quadro
func _corpo_quadro(fr: SpriteFrames, anim_nome: String, i: int) -> Rect2i:
	var tx := fr.get_frame_texture(anim_nome, i)
	var at := tx as AtlasTexture
	var img: Image = at.atlas.get_image() if at else tx.get_image()
	if img.is_compressed():
		img.decompress()
	var reg := Rect2i(at.region) if at else Rect2i(0, 0, tx.get_width(), tx.get_height())
	var r := img.get_region(reg).get_used_rect()
	r.size.x = reg.size.y
	return r

var filhotes_chao: Array = []
func _emergir_escorpiao(tipo: String, slot: Node3D, modelo: AnimatedSprite3D) -> void:
	var fr_idle := load("res://assets/inimigos/%s/%s_frames.tres" % [tipo, tipo]) as SpriteFrames
	var fr_em := load("res://assets/inimigos/%s/%s_emergir.tres" % [tipo, tipo]) as SpriteFrames
	if fr_idle == null or fr_em == null:
		return
	var idle: AnimatedSprite3D = modelo.duplicate() if modelo else AnimatedSprite3D.new()
	idle.sprite_frames = fr_idle
	idle.offset = Vector2.ZERO
	idle.modulate = Color.WHITE
	slot.add_child(idle)
	filhotes_chao.append(idle)
	idle.play("idle")
	var ps := EscalaBatalha.ps_na_tela(tipo, idle, slot, maxi(0, marcadores_reforco.find(slot)))
	EscalaBatalha.ajustar_sprite(idle, ps)
	idle.visible = false
	# a animacao emergir tem quadro maior: escala para o corpo do ultimo quadro casar com o idle
	var ci := _corpo_quadro(fr_idle, "idle", 0)
	var n := fr_em.get_frame_count("emergir")
	var ce := _corpo_quadro(fr_em, "emergir", n - 1)
	var ps_e := ps * float(ci.size.y) / float(maxi(ce.size.y, 1))
	var em: AnimatedSprite3D = idle.duplicate()
	em.sprite_frames = fr_em
	em.pixel_size = ps_e
	em.position.y = (float(ce.end.y) - float(ce.size.x) * 0.5) * ps_e
	em.visible = true
	slot.add_child(em)
	em.play("emergir")
	var fx := get_parent().get_node_or_null("EfeitosBatalha")
	if fx and fx.has_method("filhote_emerge"):
		fx.filhote_emerge(slot.global_position, em)
	await em.animation_finished
	idle.visible = true
	em.queue_free()
	_cria_chegou(null, slot, idle, tipo)

# Luta do Rei: ele invoca 2 tritoes (qualquer um, menos o Capitao, que e minichefe) nos lugares Cria1
# (atras) e Cria2 (frente). Na ordem dele, cada um sobe numa coluna de agua (efeito coluna_tritao).
const TRITOES := ["tritao_escaramucador", "tritao_maga_profundezas", "tritao_cantora_mares",
	"tritao_bruxo_abissal", "tritao_sentinela_coral", "tritao_gigante_mares"]
var sorteio_fixo: Array = []
func _invocar_tritoes() -> void:
	var c := _chefe()
	if c == null:
		return
	var imp: int = int(c.sprite_frames.get_meta("impacto_invocar", 3))
	while c.animation != "invocar":
		await get_tree().process_frame
	while c.animation == "invocar" and c.frame < imp:
		await c.frame_changed
	# os da invocacao anterior saem (no jogo, o sistema de batalha so preenche slots vazios)
	for s in marcadores_reforco:
		for f in (s as Node).get_children():
			f.queue_free()
	_barras_slots(false)
	var sorteio: Array = []
	for k in marcadores_reforco.size():
		sorteio.append(TRITOES[randi() % TRITOES.size()])
	if sorteio_fixo.size() == marcadores_reforco.size():   # para testes: escolhe quem vem
		sorteio = sorteio_fixo.duplicate()
	# o forte fica no lugar de tras, o comum na frente
	sorteio.sort_custom(func(a, b): return (a in EscalaBatalha.FORTES) and not (b in EscalaBatalha.FORTES))
	var fx := get_parent().get_node_or_null("EfeitosBatalha")
	for k in marcadores_reforco.size():
		var tipo: String = sorteio[k]
		var slot: Node3D = marcadores_reforco[k]
		var fr := load("res://assets/inimigos/%s/%s_frames.tres" % [tipo, tipo]) as SpriteFrames
		if fr == null:
			continue
		var spr := AnimatedSprite3D.new()
		spr.name = tipo.to_pascal_case()
		spr.sprite_frames = fr
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.shaded = true
		spr.layers = 2
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.visible = false
		slot.add_child(spr)
		slot.set_meta("renasce", true)   # renasce da espuma uma vez (30% do HP)
		var heroi := get_parent().find_child("Caesar", true, false)
		if heroi and heroi.get_parent().get_node_or_null("Sombra"):
			var sombra: Node3D = heroi.get_parent().get_node("Sombra").duplicate()
			sombra.visible = false
			slot.add_child(sombra)
		spr.play("idle")
		EscalaBatalha.ajustar_sprite(spr, EscalaBatalha.ps_na_tela(tipo, spr, slot, k))
		if fx and fx.has_method("coluna_tritao"):
			_tritao_chega(fx, slot, spr, tipo, 0.15 + 0.3 * k)
		else:
			spr.visible = true
			_cria_chegou(null, slot, spr, tipo)

func _tritao_chega(fx, slot: Node3D, spr: AnimatedSprite3D, tipo: String, atraso: float) -> void:
	await fx.coluna_tritao(slot, spr, atraso)
	for f in slot.get_children():
		if f is MeshInstance3D:
			(f as Node3D).visible = true
	if is_instance_valid(spr):
		_cria_chegou(null, slot, spr, tipo)

# [K] derruba um tritao invocado (o primeiro de pe): na primeira queda ele renasce da espuma com 30%,
# na segunda some
func _derrubar_tritao() -> void:
	var h = _hud()
	var an = _anim()
	if h == null or an == null:
		return
	for k in h.inimigos.size():
		var e: Dictionary = h.inimigos[k]
		var slot: Node3D = e.no3d
		if marcadores_reforco.has(slot) and not e.get("vazio", false) and not e.get("morto", false):
			an._golpear(k, int(ceil(e.hp * 400.0)) + 1, true)
			an._queda_final(0.3)
			return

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
			EscalaBatalha.trocar_cena.call_deferred(get_tree(), CENAS["rei" if luta == "matriarca" else "matriarca"])
			return
		KEY_0:
			get_viewport().set_input_as_handled()
			# se recarregar no meio de uma congelada (hit-stop), o tempo do jogo nao pode ficar parado
			Engine.time_scale = 1.0
			EscalaBatalha.trocar_cena.call_deferred(get_tree(), get_tree().current_scene.scene_file_path)
			return
		KEY_H:
			alvo = (alvo + 1) % ALVOS.size()
		KEY_Q:
			if luta == "matriarca":
				_quebrar_cristais()
		KEY_K:
			_derrubar_tritao()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_fazer(ev.keycode - KEY_1)
		_:
			return
	_atualizar_rotulo()
	get_viewport().set_input_as_handled()
