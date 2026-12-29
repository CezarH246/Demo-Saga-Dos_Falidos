extends Node3D
# Cena TesteEscala: decide ESCALA e ESTILO dos personagens dentro de uma luta de verdade.
# Abre uma arena de batalha real (cenario, camera de batalha e HUD) com os 3 herois nos lugares deles
# e 3 inimigos nas posicoes de luta: um comum, um mais forte e um chefe.
#   Tab = abre / fecha o menu      L = modo leve (autoload ModoLeve)
# No menu: arena e inimigos (listas) e a ALTURA (m) de cada personagem. A resolucao fica a da arte
# (decidido em 28/12): mudar a altura muda o pixel_size, e o rotulo mostra a nitidez que resulta (px/m).
# Predefinicoes para comparar, luz, rotulos, HUD e "Copiar valores" (vai para a area de transferencia).

const PS_PADRAO := 0.025
const PS_CENA := {   # pixel_size que cada um usa hoje nas cenas de batalha (o resto: 0.025) = opcao "Padrao"
	"matriarca_cristalina": 0.03, "tritao_rei": 0.03, "tritao_rei_sao": 0.03,
	"lobo_cinza": 0.016, "lobo_preto": 0.016,
}
# Escala Final Fantasy (Brave Exvius / War of the Visions, medida nas referencias): o heroi ocupa ~14% da
# altura da tela; inimigo comum ~1,4x o heroi, forte ~1,8x, chefe ~3,3x (na tela)
const FF_HEROI_TELA := 0.14
const FF_PS_HEROI := 0.0162   # ~62 px/m
const FF_RAZAO := {"Inimigo comum": 1.4, "Inimigo forte": 1.8, "Chefe": 3.3}
# invocacoes (jogo completo, nao entram na demo): cada heroi tem a sua, logo atras dele, solida
# (o personagem mesmo, nao aura), no mesmo pixel do heroi
const INVOCACOES := [["Nenhuma", []], ["Todas (cada herói com a sua)", ["caesar", "lucratis", "guinaven"]],
	["Caesar · Deusa Serpente", ["caesar"]], ["Lucratis · Rei do Gelo", ["lucratis"]], ["Guinaven · Nihil", ["guinaven"]]]
const INVOCACAO_DO := {"caesar": "deusa_serpente", "lucratis": "rei_do_gelo", "guinaven": "nihil"}
const COR_INVOCACAO := {"deusa_serpente": Color(0.45, 1.0, 0.45), "rei_do_gelo": Color(0.5, 0.75, 1.0), "nihil": Color(0.75, 0.45, 1.0)}
const OFFSET_INVOCACAO := Vector3(0.15, 0, -1.8)   # logo atras do portador
const AJUSTE_HEROI := {"caesar": Vector3(0, 0, 0.9)}   # formacao na escala FF: Caesar mais perto da tela (para baixo)
const OFFSET_DONO := {"lucratis": Vector3(-0.5, 0, 0)}   # na tela, mesmo lugar dos outros (atras e a esquerda do portador)
# arte reduzida para a densidade dos herois: corpo ~105 px (~1,6x o heroi), usa o mesmo pixel do heroi
# altura pedida no roteiro (m): tritoes "tres metros", Rei "tres metros e meio"
const ALTURA_ROTEIRO := {
	"tritao_rei": 3.5, "tritao_rei_sao": 3.5, "tritao_capitao": 3.0, "tritao_escaramucador": 3.0,
	"tritao_sentinela_coral": 3.0, "tritao_maga_profundezas": 3.0, "tritao_cantora_mares": 3.0,
	"tritao_bruxo_abissal": 3.0, "tritao_gigante_mares": 3.0,
}
const NOMES := {
	"caesar": "Caesar", "guinaven": "Guinaven", "lucratis": "Lucratis",
	"matriarca_cristalina": "Matriarca Cristalina", "tritao_rei": "Rei Tritão", "tritao_rei_sao": "Rei Tritão (são)",
	"tritao_capitao": "Tritão Capitão", "bandido_chefe": "Chefe dos Bandidos",
	"tritao_escaramucador": "Escaramuçador", "tritao_sentinela_coral": "Sentinela de Coral",
	"tritao_maga_profundezas": "Maga das Profundezas", "tritao_cantora_mares": "Cantora das Marés",
	"tritao_bruxo_abissal": "Bruxo Abissal", "tritao_gigante_mares": "Gigante das Marés",
	"bandido_lamina": "Bandido Lâmina", "bandido_arqueiro": "Bandido Arqueiro", "bandido_brutamontes": "Brutamontes",
	"encrenqueiro_barbudo": "Encrenqueiro Barbudo", "encrenqueiro_gordo": "Encrenqueiro Gordo",
	"encrenqueiro_magro": "Encrenqueiro Magro", "lobo_cinza": "Lobo Cinza", "lobo_preto": "Lobo Preto",
	"deusa_serpente": "Deusa Serpente", "rei_do_gelo": "Rei do Gelo", "nihil": "Nihil",
	"aranha": "Aranha", "aranha_cristal": "Aranha Cristalina", "escorpiao": "Escorpião", "escorpiao_cristal": "Escorpião Cristalino",
}
const ARENAS := [
	["Arena do Rei Tritão", "res://cenas/batalha/BatalhaArenaReiTritao.tscn"],
	["Geoda da Matriarca", "res://cenas/batalha/BatalhaGeodaMatriarca.tscn"],
	["Caverna Marítima", "res://cenas/batalha/BatalhaCavernaMaritima.tscn"],
	["Estrada dos Pinheiros", "res://cenas/batalha/BatalhaEstradaPinheiros.tscn"],
	["Vila dos Pinheiros", "res://cenas/batalha/BatalhaVilaPinheiros.tscn"],
	["Porão Escavado", "res://cenas/batalha/BatalhaPoraoEscavado.tscn"],
]
const COMUNS := ["tritao_escaramucador", "tritao_maga_profundezas", "tritao_cantora_mares", "tritao_bruxo_abissal",
	"bandido_lamina", "bandido_arqueiro", "encrenqueiro_barbudo", "encrenqueiro_gordo", "encrenqueiro_magro",
	"lobo_cinza", "lobo_preto", "aranha", "escorpiao"]
const FORTES := ["tritao_sentinela_coral", "tritao_gigante_mares", "bandido_brutamontes", "aranha_cristal",
	"escorpiao_cristal", "tritao_capitao", "bandido_chefe"]
const CHEFES := ["tritao_rei", "tritao_rei_sao", "matriarca_cristalina", "tritao_capitao", "bandido_chefe"]
# posicoes de luta dos inimigos (as mesmas das cenas de batalha): chefe atras, forte e comum na frente
const POS_NORMAL := [Vector3(-5.6, 0, -2.4), Vector3(-2.8, 0, -0.6), Vector3(-0.8, 0, 1.6)]   # luta normal: forte atras, comuns em diagonal ate a frente
const POS_INIMIGOS := [Vector3(-6.0, 0, -1.4), Vector3(-2.4, 0, -2.6), Vector3(0.0, 0, 1.0)]   # chefe, forte, comum: lado a lado, ninguem cobre ninguem

static var arena_i := 0
static var comum := "tritao_escaramucador"
static var forte := "tritao_gigante_mares"
static var chefe := "tritao_rei"
static var luta_normal := false   # N: luta normal (sem chefe: 1 forte + 2 comuns)
static var comum2 := "tritao_maga_profundezas"
static var ps_mudado := {}      # pasta -> pixel_size escolhido (define a altura; vale ao trocar arena e inimigos)
static var nit_mudada := {}     # pasta -> nitidez escolhida em pixels por metro (sem entrada: a da arte)

# sprite com nitidez ajustavel: bloco > 1 junta os pixels em blocos maiores (menos nitido)
const SH_NITIDEZ := """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;
uniform sampler2D texture_albedo : source_color, filter_nearest, repeat_disable;
uniform float bloco = 1.0;
uniform bool luz = true;
vec4 px(ivec2 p){ return texelFetch(texture_albedo, clamp(p, ivec2(0), textureSize(texture_albedo, 0) - 1), 0); }
void vertex(){
	// billboard so no eixo Y (como os sprites de batalha)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment(){
	vec2 ts = vec2(textureSize(texture_albedo, 0));
	vec2 t = UV * ts;
	vec4 c;
	if (bloco > 1.001) {
		// menos nitido: junta os pixels em blocos maiores
		c = px(ivec2((floor(t / bloco) + 0.5) * bloco));
	} else {
		c = px(ivec2(t));
	}
	if (luz) { ALBEDO = c.rgb; } else { ALBEDO = vec3(0.0); EMISSION = c.rgb; }
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
var sh_nitidez: Shader
var sh_fantasma: Shader
static var com_luz := true
static var mostrar_rotulos := true
static var mostrar_hud := true
static var menu_aberto := false
static var invocacao := 0
static var opcao := 1           # 0 hoje, 1 mesmo pixel dos herois, 2 altura do roteiro (teclas 1, 2, 3 ou V)
const OPCOES := ["1 · Padrão (como está hoje)", "2 · Escala Final Fantasy"]
var faixa: Label

var arena: Node3D
var hud
var fichas: Array = []          # {pasta, nome, papel, spr, slot, rotulo, corpo: Rect2i, tam: Vector2, slider, info}
var menu: PanelContainer
var resumo: Label

func _ready() -> void:
	EscalaBatalha.desligado = true   # esta cena compara escalas sozinha
	arena = (load(ARENAS[arena_i][1]) as PackedScene).instantiate()
	add_child(arena)
	hud = arena.get_node_or_null("HudBatalha")
	if hud:
		hud.demonstracao = false   # a HUD so liga a demonstracao um quadro depois: desliga antes
	_montar_inimigos()
	_juntar_herois()
	_invocacao()
	for f in fichas:
		_aplicar(f)
	_montar_menu()
	_faixa_opcao()
	_aplicar_opcao()
	_aplicar_visibilidade()

# ------------------------------------------------------------------ personagens
func _frames(pasta: String) -> SpriteFrames:
	for c in ["res://assets/invocacoes/%s/%s_frames.tres" % [pasta, pasta],"res://assets/herois/%s/batalha/%s_batalha.tres" % [pasta, pasta],
			"res://assets/inimigos/%s/%s_frames.tres" % [pasta, pasta]]:
		if ResourceLoader.exists(c):
			return load(c)
	return null

# corpo (pixels nao transparentes) no primeiro quadro do idle
func _medir(tx: Texture2D) -> Rect2i:
	var img: Image = null
	var reg := Rect2i(0, 0, int(tx.get_width()), int(tx.get_height()))
	if tx is AtlasTexture:
		img = (tx as AtlasTexture).atlas.get_image()
		reg = Rect2i((tx as AtlasTexture).region)
	else:
		img = tx.get_image()
	if img == null:
		return reg
	if img.is_compressed():   # folhas com compressao de VRAM: descomprime antes de recortar
		img.decompress()
	return img.get_region(reg).get_used_rect()

func _nome_no(pasta: String) -> String:
	var r := ""
	for q in pasta.split("_"):
		r += String(q).capitalize().replace(" ", "")
	return r

# tira os inimigos e objetos da arena e poe os 3 escolhidos nas posicoes de luta
func _montar_inimigos() -> void:
	var grupo := arena.get_node_or_null("Combate/Inimigos")
	if grupo == null:
		return
	var modelo: Node3D = null   # um slot da arena para copiar a sombra e as configuracoes do sprite
	for s in grupo.get_children():
		for c in s.get_children():
			if c is AnimatedSprite3D and modelo == null:
				modelo = s
	var sombra: Node3D = modelo.get_node_or_null("Sombra") if modelo else null
	var spr_mod: AnimatedSprite3D = null
	if modelo:
		for c in modelo.get_children():
			if c is AnimatedSprite3D:
				spr_mod = c
	var sombra_copia: Node3D = sombra.duplicate() if sombra else null
	var spr_copia: AnimatedSprite3D = spr_mod.duplicate() if spr_mod else null
	for s in grupo.get_children():
		grupo.remove_child(s)
		s.queue_free()
	var lista := [[chefe, "Chefe"], [forte, "Inimigo forte"], [comum, "Inimigo comum"]]
	var pos: Array = POS_INIMIGOS
	if luta_normal:
		lista = [[forte, "Inimigo forte"], [comum, "Inimigo comum"], [comum2, "Inimigo comum"]]
		pos = POS_NORMAL
	for i in lista.size():
		var pasta: String = lista[i][0]
		var fr := _frames(pasta)
		if fr == null:
			continue
		var slot := Marker3D.new()
		slot.name = "Slot%d" % (i + 1)
		grupo.add_child(slot)
		slot.position = pos[i]
		var spr: AnimatedSprite3D = spr_copia.duplicate() if spr_copia else AnimatedSprite3D.new()
		spr.name = _nome_no(pasta)
		spr.sprite_frames = fr
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.shaded = true
		spr.layers = 2
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.position = Vector3.ZERO
		slot.add_child(spr)
		spr.play("idle")
		if sombra_copia:
			var sb: Node3D = sombra_copia.duplicate()
			slot.add_child(sb)
			sb.name = "Sombra"
		_ficha(pasta, lista[i][1], spr, slot)

func _juntar_herois() -> void:
	var g := arena.get_node_or_null("Combate/Herois")
	if g == null:
		return
	for slot in g.get_children():
		for c in slot.get_children():
			if c is AnimatedSprite3D:
				var id := String(c.name).to_lower()
				(slot as Node3D).position += AJUSTE_HEROI.get(id, Vector3.ZERO)
				_ficha(id, "Herói", c, slot)

# invocacoes atras dos herois (escolhidas no menu ou com a tecla I)
func _invocacao() -> void:
	for dono in INVOCACOES[invocacao][1]:
		var pasta: String = INVOCACAO_DO[dono]
		var fr := _frames(pasta)
		var heroi: Dictionary = {}
		for f in fichas:
			if f.pasta == dono:
				heroi = f
		if fr == null or heroi.is_empty():
			continue
		var slot := Marker3D.new()
		slot.name = "Invocacao_" + dono
		arena.get_node("Combate").add_child(slot)
		slot.global_position = (heroi.slot as Node3D).global_position + OFFSET_INVOCACAO + OFFSET_DONO.get(dono, Vector3.ZERO)
		var spr := AnimatedSprite3D.new()
		spr.name = "Invocacao"
		spr.sprite_frames = fr
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.layers = 2
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.flip_h = true   # a arte olha para a direita: vira para os inimigos
		slot.add_child(spr)
		spr.play("idle")
		_ficha(pasta, "Invocação", spr, slot)
		var fi: Dictionary = fichas[fichas.size() - 1]
		fi.dono = dono
		fi.ps_cena = _ps(heroi)

func _ficha(pasta: String, papel: String, spr: AnimatedSprite3D, slot: Node3D) -> void:
	var tx := spr.sprite_frames.get_frame_texture("idle", 0) if spr.sprite_frames else null
	if tx == null:
		return
	var rot := Label3D.new()
	rot.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rot.font_size = 30
	rot.outline_size = 10
	rot.pixel_size = 0.005
	rot.no_depth_test = true
	rot.render_priority = 10
	rot.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	slot.add_child(rot)
	rot.position = Vector3(0, -0.05, 0.5)
	if sh_nitidez == null:
		sh_nitidez = Shader.new()
		sh_nitidez.code = SH_NITIDEZ
	var mt := ShaderMaterial.new()
	mt.shader = sh_nitidez
	spr.material_override = mt
	var f := {"pasta": pasta, "nome": NOMES.get(pasta, pasta.capitalize()), "papel": papel, "spr": spr,
		"slot": slot, "rotulo": rot, "corpo": _medir(tx), "tam": tx.get_size(), "mt": mt,
		"ps_cena": float(PS_CENA.get(pasta, PS_PADRAO))}
	fichas.append(f)
	# o shader precisa da folha (atlas) do quadro atual: troca quando muda a animacao ou o quadro
	spr.frame_changed.connect(_folha.bind(f))
	spr.animation_changed.connect(_folha.bind(f))
	_folha(f)

func _folha(f: Dictionary) -> void:
	var spr: AnimatedSprite3D = f.spr
	var tx := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	(f.mt as ShaderMaterial).set_shader_parameter("texture_albedo", (tx as AtlasTexture).atlas if tx is AtlasTexture else tx)

func _chave(f: Dictionary) -> String:
	return f.pasta

func _ps(f: Dictionary) -> float:
	return float(ps_mudado.get(_chave(f), f.ps_cena))

func _altura(f: Dictionary) -> float:
	return (f.corpo as Rect2i).size.y * _ps(f)

# nitidez da arte no tamanho atual (pixels por metro) e a escolhida
func _nit_arte(f: Dictionary) -> float:
	return 1.0 / _ps(f)

func _nit(f: Dictionary) -> float:
	return minf(float(nit_mudada.get(_chave(f), _nit_arte(f))), _nit_arte(f))

# o que o shader faz para chegar na nitidez escolhida; devolve a nitidez que aparece de fato
func _shader_nitidez(f: Dictionary) -> float:
	var mt: ShaderMaterial = f.mt
	var n := _nit_arte(f)
	var d := _nit(f)
	mt.set_shader_parameter("luz", com_luz)
	if d < n * 0.97:
		mt.set_shader_parameter("bloco", n / d)
		return d
	mt.set_shader_parameter("bloco", 1.0)
	return n

func _aplicar(f: Dictionary) -> void:
	var ps := _ps(f)
	var spr: AnimatedSprite3D = f.spr
	var r: Rect2i = f.corpo
	var tam: Vector2 = f.tam
	spr.pixel_size = ps
	spr.position.y = (float(r.end.y) - tam.y * 0.5) * ps
	var alt := r.size.y * ps
	var dens := int(round(_shader_nitidez(f)))
	var difere := absf(dens - 1.0 / PS_PADRAO) > 1.5
	var lbl: Label3D = f.rotulo
	lbl.text = "%s\n%.2f m · %d px/m" % [f.nome, alt, dens]
	lbl.modulate = Color(1, 0.6, 0.45) if difere else Color(0.92, 0.95, 1)
	if f.has("info"):
		(f.info_alt as Label).text = "%.2f m" % alt
		(f.info as Label).text = "%d px/m%s" % [dens, ("  (arte %d)" % int(round(_nit_arte(f)))) if absf(dens - _nit_arte(f)) > 1.5 else ""]
		(f.info as Label).modulate = Color(1, 0.7, 0.55) if difere else Color(0.85, 0.9, 1)
		(f.slider as HSlider).set_value_no_signal(alt)


# ------------------------------------------------------------------ menu
func _montar_menu() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 60
	add_child(camada)
	menu = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.07, 0.72)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	sb.border_color = Color(0.87, 0.7, 0.29, 0.8)
	sb.set_border_width_all(2)
	menu.add_theme_stylebox_override("panel", sb)
	menu.position = Vector2(24, 140)
	camada.add_child(menu)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	menu.add_child(col)
	_titulo(col, "ESCALA E ESTILO   [Tab] fecha")
	# arena e inimigos
	_lista(col, "Arena", ARENAS.map(func(a): return a[0]), arena_i, _set_arena)
	_lista(col, "Inimigo comum", COMUNS.map(func(p): return NOMES[p]), COMUNS.find(comum), _set_comum)
	_lista(col, "Inimigo forte", FORTES.map(func(p): return NOMES[p]), FORTES.find(forte), _set_forte)
	_lista(col, "Tipo de luta [N]", ["Chefe", "Normal (sem chefe)"], 1 if luta_normal else 0, _set_tipo)
	_lista(col, "Chefe", CHEFES.map(func(p): return NOMES[p]), CHEFES.find(chefe), _set_chefe)
	_lista(col, "2º inimigo comum", COMUNS.map(func(p): return NOMES[p]), COMUNS.find(comum2), _set_comum2)
	_lista(col, "Invocação [I]", INVOCACOES.map(func(a): return a[0]), invocacao, _set_invocacao)
	col.add_child(HSeparator.new())
	_titulo(col, "Altura de cada um (a arte fica a mesma; px/m = nitidez que resulta)")
	for f in fichas:
		var nome := Label.new()
		nome.text = "%s · %s" % [f.papel, f.nome]
		nome.add_theme_font_size_override("font_size", 16)
		nome.modulate = Color(0.95, 0.85, 0.6)
		col.add_child(nome)
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 8)
		col.add_child(linha)
		var la := Label.new()
		la.text = "Altura"
		la.add_theme_font_size_override("font_size", 15)
		linha.add_child(la)
		var sl := HSlider.new()
		sl.min_value = 0.8
		sl.max_value = 7.0
		sl.step = 0.05
		sl.custom_minimum_size = Vector2(170, 22)
		sl.value_changed.connect(_mudar_altura.bind(f))
		linha.add_child(sl)
		var ia := Label.new()
		ia.custom_minimum_size = Vector2(70, 0)
		ia.add_theme_font_size_override("font_size", 15)
		linha.add_child(ia)
		var info := Label.new()
		info.custom_minimum_size = Vector2(170, 0)
		info.add_theme_font_size_override("font_size", 15)
		linha.add_child(info)
		f.slider = sl
		f.info_alt = ia
		f.info = info
		_aplicar(f)
	col.add_child(HSeparator.new())
	_titulo(col, "Comparar")
	var pre := HBoxContainer.new()
	pre.add_theme_constant_override("separation", 8)
	col.add_child(pre)
	_botao(pre, "Padrão x Final Fantasy", _antes_agora)
	var tog := HBoxContainer.new()
	tog.add_theme_constant_override("separation", 8)
	col.add_child(tog)
	_alternar(tog, "Luz de batalha", com_luz, _luz)
	_alternar(tog, "Rótulos", mostrar_rotulos, _rotulos)
	_alternar(tog, "HUD", mostrar_hud, _ver_hud)
	_botao(tog, "Copiar valores", _copiar)
	resumo = Label.new()
	resumo.add_theme_font_size_override("font_size", 16)
	resumo.modulate = Color(0.85, 0.9, 1, 0.85)
	col.add_child(resumo)
	_atualizar_resumo()
	menu.visible = menu_aberto

func _set_arena(i: int) -> void:
	arena_i = i

func _set_comum(i: int) -> void:
	comum = COMUNS[i]

func _set_forte(i: int) -> void:
	forte = FORTES[i]

func _set_invocacao(i: int) -> void:
	invocacao = i

func _set_tipo(i: int) -> void:
	luta_normal = i == 1

func _set_comum2(i: int) -> void:
	comum2 = COMUNS[i]

func _set_chefe(i: int) -> void:
	chefe = CHEFES[i]

func _titulo(pai: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	pai.add_child(l)

func _lista(pai: Control, rotulo: String, itens: Array, atual: int, ao_mudar: Callable) -> void:
	var h := HBoxContainer.new()
	pai.add_child(h)
	var l := Label.new()
	l.text = rotulo
	l.custom_minimum_size = Vector2(150, 0)
	l.add_theme_font_size_override("font_size", 17)
	h.add_child(l)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(300, 0)
	for it in itens:
		ob.add_item(String(it))
	ob.selected = maxi(atual, 0)
	# trocar arena ou inimigo remonta a luta (a HUD refaz as barras com os nomes novos)
	ob.item_selected.connect(_escolher.bind(ao_mudar))
	h.add_child(ob)

func _botao(pai: Control, t: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = t
	b.pressed.connect(acao)
	pai.add_child(b)

func _alternar(pai: Control, t: String, valor: bool, acao: Callable) -> void:
	var c := CheckBox.new()
	c.text = t
	c.button_pressed = valor
	c.toggled.connect(acao)
	pai.add_child(c)

# altura nova = pixel_size novo (a mesma arte maior ou menor); a nitidez escolhida fica
func _mudar_altura(v: float, f: Dictionary) -> void:
	ps_mudado[_chave(f)] = v / float((f.corpo as Rect2i).size.y)
	_aplicar(f)
	_atualizar_resumo()

func _mudar_nitidez(v: float, f: Dictionary) -> void:
	nit_mudada[_chave(f)] = v
	_aplicar(f)

func _escolher(i: int, ao_mudar: Callable) -> void:
	ao_mudar.call(i)
	get_tree().call_deferred("reload_current_scene")

func _luz(v: bool) -> void:
	com_luz = v   # o shader usa a luz de batalha ou mostra a cor pura
	for f in fichas:
		_aplicar(f)

func _rotulos(v: bool) -> void:
	mostrar_rotulos = v
	_aplicar_visibilidade()

func _ver_hud(v: bool) -> void:
	mostrar_hud = v
	_aplicar_visibilidade()

func _aplicar_visibilidade() -> void:
	for f in fichas:
		(f.rotulo as Label3D).visible = mostrar_rotulos
	if hud:
		if hud is CanvasLayer or hud is CanvasItem:
			hud.visible = mostrar_hud
		for c in hud.get_children():
			if c is CanvasLayer or c is CanvasItem:
				c.visible = mostrar_hud

func _pre_hoje() -> void:
	ps_mudado.clear()
	nit_mudada.clear()
	for f in fichas:
		_aplicar(f)
	_atualizar_resumo()

# todos com o pixel dos herois (a arte de cada um no tamanho que ela tem nessa densidade)
# altura de cada um na tela (pixels), com o pixel_size atual
func _na_tela(f: Dictionary) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1.0
	var pe: Vector3 = (f.slot as Node3D).global_position
	var alt := _altura(f)
	return cam.unproject_position(pe).y - cam.unproject_position(pe + Vector3(0, alt, 0)).y

# Escala Final Fantasy: herois menores na tela (pixel menor, mais nitidos) e inimigos pela razao do FF
func _pre_ff() -> void:
	ps_mudado.clear()
	nit_mudada.clear()
	var alvo_heroi := get_viewport().get_visible_rect().size.y * FF_HEROI_TELA
	var caesar: Dictionary = {}
	for f in fichas:
		if f.pasta == "caesar":
			caesar = f
	if caesar.is_empty():
		return
	# pixel fixo dos herois na escala FF (medido com o Caesar na posicao original: 14% da tela)
	for f in fichas:
		if f.papel == "Herói":
			ps_mudado[_chave(f)] = FF_PS_HEROI
	for f in fichas:
		if f.papel == "Invocação":   # mesmo pixel do heroi dono
			for h in fichas:
				if h.pasta == f.get("dono", ""):
					ps_mudado[_chave(f)] = _ps(h)
	for f in fichas:
		if FF_RAZAO.has(f.papel):
			ps_mudado[_chave(f)] = _ps(f) * (alvo_heroi * float(FF_RAZAO[f.papel])) / _na_tela(f)
	for f in fichas:
		_aplicar(f)
	_atualizar_resumo()

# alterna entre as duas opcoes
func _antes_agora() -> void:
	opcao = 1 - opcao
	_aplicar_opcao()

func _pre_uniforme() -> void:
	for f in fichas:
		ps_mudado[_chave(f)] = PS_PADRAO
		nit_mudada.erase(_chave(f))
		_aplicar(f)
	_atualizar_resumo()

# mesma altura de agora, nitidez do Mikalel original para todos (simulada: ampliacao 2x)
func _pre_roteiro() -> void:
	for f in fichas:
		var r: Rect2i = f.corpo
		ps_mudado[_chave(f)] = float(ALTURA_ROTEIRO[f.pasta]) / r.size.y if ALTURA_ROTEIRO.has(f.pasta) else PS_PADRAO
		_aplicar(f)
	_atualizar_resumo()

func _atualizar_resumo() -> void:
	if resumo == null:
		return
	var h := 0.0
	for f in fichas:
		if f.papel == "Herói" and f.pasta == "caesar":
			h = (f.corpo as Rect2i).size.y * _ps(f)
	var partes := []
	for f in fichas:
		if f.papel != "Herói" and h > 0.0:
			partes.append("%s %.1fx" % [f.nome, (f.corpo as Rect2i).size.y * _ps(f) / h])
	resumo.text = "Em relação ao Caesar: " + "   ".join(partes)

func _copiar() -> void:
	var linhas := ["Escala e estilo (TesteEscala) — arena: %s" % ARENAS[arena_i][0]]
	for f in fichas:
		var ps := _ps(f)
		linhas.append("%s%s (%s): altura %.2f m · nitidez %d px/m (arte %d px/m) · pixel_size %.4f" % [f.nome, "", f.papel, (f.corpo as Rect2i).size.y * ps, int(round(_nit(f))), int(round(1.0 / ps)), ps])
	var txt := "\n".join(linhas)
	DisplayServer.clipboard_set(txt)
	print(txt)
	resumo.text = "Valores copiados para a área de transferência."

# faixa no alto: qual das 3 opcoes de escala esta na tela
func _faixa_opcao() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 61
	add_child(camada)
	faixa = Label.new()
	faixa.position = Vector2(560, 150)
	faixa.add_theme_font_size_override("font_size", 30)
	faixa.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	faixa.add_theme_color_override("font_outline_color", Color.BLACK)
	faixa.add_theme_constant_override("outline_size", 10)
	camada.add_child(faixa)
	# botao na tela (sem abrir o menu) para comparar com como era antes
	var bt := Button.new()
	bt.text = "  Padrão x Final Fantasy  "
	bt.add_theme_font_size_override("font_size", 24)
	bt.position = Vector2(560, 200)
	bt.focus_mode = Control.FOCUS_NONE
	bt.pressed.connect(_antes_agora)
	camada.add_child(bt)

func _aplicar_opcao() -> void:
	match opcao:
		0: _pre_hoje()
		1: _pre_ff()
	faixa.text = "%s · ESCALA %s   [N] chefe/normal   [1] [2] [V] escala   [I] invocação   [Tab] menu" % ["LUTA NORMAL" if luta_normal else "LUTA DE CHEFE", OPCOES[opcao]]

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match ev.keycode:
		KEY_TAB:
			menu_aberto = not menu_aberto
			menu.visible = menu_aberto
		KEY_N:
			luta_normal = not luta_normal
			get_viewport().set_input_as_handled()
			get_tree().call_deferred("reload_current_scene")
			return
		KEY_I:
			invocacao = (invocacao + 1) % INVOCACOES.size()
			get_viewport().set_input_as_handled()
			get_tree().call_deferred("reload_current_scene")
			return
		KEY_1, KEY_2:
			opcao = ev.keycode - KEY_1
			_aplicar_opcao()
		KEY_V:
			opcao = (opcao + 1) % OPCOES.size()
			_aplicar_opcao()
		_:
			return
	get_viewport().set_input_as_handled()
