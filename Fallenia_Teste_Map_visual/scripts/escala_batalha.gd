class_name EscalaBatalha
extends RefCounted
# Escala e posicionamento das batalhas (decidido em 28/12: escala estilo Final Fantasy Brave Exvius /
# War of the Visions). Aplicado pela HUD em toda cena de batalha (arenas e cenas de teste), antes de
# montar as barras dos inimigos.
#   Herois: pixel 0.0162 (~62 px/m, mais nitidos e menores na tela); o animador usa escala = HEROI
#   (os efeitos dos herois ja crescem/encolhem com ela).
#   Inimigos: altura no mundo por tipo (tabela ALTURA); o pixel sai da altura do corpo na arte.
#   Sempre 3 inimigos por luta: slots com sprite alem do 3o saem da luta.
# Cena de comparacao: cenas/batalha/TesteEscala.tscn (desliga esta aplicacao).

const PX := 0.025
const PS_HEROI := 0.0162
const HEROI := PS_HEROI / PX          # ~0.65: escala do animador e dos efeitos dos herois

static var desligado := false          # TesteEscala mexe na escala sozinha

# formacao dos herois (Caesar mais perto da tela)
const POS_HEROIS := {"caesar": Vector3(4.0, 0, 3.4), "guinaven": Vector3(6.8, 0, 0.4), "lucratis": Vector3(3.0, 0, 0.2)}
# luta de chefe: chefe atras a esquerda (os outros slots da arena, como os cristais da Geoda, ficam onde estao)
const POS_CHEFE := Vector3(-6.0, 0, -1.4)
# luta normal: forte atras, comuns em diagonal ate a frente; ninguem cobre ninguem
const POS_NORMAL := [Vector3(-5.6, 0, -2.4), Vector3(-2.8, 0, -0.6), Vector3(-0.8, 0, 1.6)]

# altura do corpo (m) na escala FF. Heroi (Caesar) ~1,05 m.
const ALTURA := {
	# chefes e minichefes
	"tritao_rei": 4.6, "tritao_rei_sao": 4.6, "matriarca_cristalina": 4.6,
	"tritao_capitao": 3.4, "bandido_chefe": 3.0,
	# fortes
	"tritao_sentinela_coral": 2.75, "tritao_gigante_mares": 2.75, "bandido_brutamontes": 2.75,
	"aranha_cristal": 1.7, "escorpiao_cristal": 2.0,
	# comuns
	"tritao_escaramucador": 1.6, "tritao_maga_profundezas": 1.6, "tritao_cantora_mares": 1.6,
	"tritao_bruxo_abissal": 1.6, "bandido_lamina": 1.6, "bandido_arqueiro": 1.6,
	"encrenqueiro_barbudo": 1.6, "encrenqueiro_gordo": 1.6, "encrenqueiro_magro": 1.6,
	"lobo_cinza": 1.2, "lobo_preto": 1.2, "aranha": 1.1, "escorpiao": 1.3,
}
const CHEFES := ["tritao_rei", "tritao_rei_sao", "matriarca_cristalina"]
const FORTES := ["tritao_capitao", "bandido_chefe", "tritao_sentinela_coral", "tritao_gigante_mares",
	"bandido_brutamontes", "aranha_cristal", "escorpiao_cristal"]

# "TritaoEscaramucador" / "Bandido_arqueiro" -> "tritao_escaramucador" / "bandido_arqueiro"
static func pasta(nome_no: String) -> String:
	var chave := nome_no.to_lower().replace("_", "")
	for p in ALTURA.keys():
		if String(p).replace("_", "") == chave:
			return p
	return ""

static func _corpo(spr: AnimatedSprite3D) -> Rect2i:
	var tx := spr.sprite_frames.get_frame_texture("idle", 0) if spr.sprite_frames and spr.sprite_frames.has_animation("idle") else null
	if tx == null:
		return Rect2i()
	var img: Image = null
	var reg := Rect2i(0, 0, int(tx.get_width()), int(tx.get_height()))
	if tx is AtlasTexture:
		img = (tx as AtlasTexture).atlas.get_image()
		reg = Rect2i((tx as AtlasTexture).region)
	else:
		img = tx.get_image()
	if img == null:
		return reg
	if img.is_compressed():
		img.decompress()
	var r := img.get_region(reg).get_used_rect()
	r.size.x = int(tx.get_height())   # guarda a altura do quadro junto (x nao e usado)
	return r

# pixel_size e pes no chao: a linha de baixo do corpo fica no y do slot
static func ajustar_sprite(spr: AnimatedSprite3D, ps: float) -> void:
	var r := _corpo(spr)
	spr.pixel_size = ps
	spr.scale = Vector3.ONE
	if r.size.y > 0:
		var h := float(r.size.x)
		spr.position.y = (float(r.end.y) - h * 0.5) * ps
	for irmao in spr.get_parent().get_children():
		if irmao is MeshInstance3D and String(irmao.name).begins_with("Sombra"):
			if not irmao.has_meta("esc_sombra"):
				irmao.set_meta("esc_sombra", (irmao as Node3D).scale)
			(irmao as Node3D).scale = (irmao.get_meta("esc_sombra") as Vector3) * (ps / PX)

static func ps_inimigo(p: String, spr: AnimatedSprite3D) -> float:
	var r := _corpo(spr)
	if not ALTURA.has(p) or r.size.y <= 0:
		return PX
	return float(ALTURA[p]) / float(r.size.y)

static func _sprite(slot: Node) -> AnimatedSprite3D:
	for c in slot.get_children():
		if c is AnimatedSprite3D:
			return c
	return null

static func aplicar(cena: Node, animador = null) -> void:
	if desligado or cena == null:
		return
	if animador:
		animador.escala = HEROI
	var herois := cena.get_node_or_null("Combate/Herois")
	if herois:
		for slot in herois.get_children():
			var s := _sprite(slot)
			if s == null:
				continue
			var id := String(s.name).to_lower()
			if POS_HEROIS.has(id):
				(slot as Node3D).position = POS_HEROIS[id]
			ajustar_sprite(s, PS_HEROI)
	var grupo := cena.get_node_or_null("Combate/Inimigos")
	if grupo == null:
		return
	var com_sprite: Array = []
	for slot in grupo.get_children():
		var s := _sprite(slot)
		if s:
			com_sprite.append(slot)
	# sempre 3 inimigos
	while com_sprite.size() > 3:
		var sobra: Node = com_sprite.pop_back()
		grupo.remove_child(sobra)
		sobra.queue_free()
	var chefe: Node3D = null
	for slot in com_sprite:
		if pasta(String(_sprite(slot).name)) in CHEFES:
			chefe = slot
	if chefe:
		chefe.position = POS_CHEFE
	else:
		# forte(s) atras, comuns na frente; um inimigo sozinho (teste) fica no meio
		com_sprite.sort_custom(func(a, b): return (pasta(String(_sprite(a).name)) in FORTES) and not (pasta(String(_sprite(b).name)) in FORTES))
		if com_sprite.size() == 1:
			(com_sprite[0] as Node3D).position = POS_NORMAL[1]
		else:
			for i in com_sprite.size():
				(com_sprite[i] as Node3D).position = POS_NORMAL[i]
	for slot in com_sprite:
		var s := _sprite(slot)
		ajustar_sprite(s, ps_inimigo(pasta(String(s.name)), s))
