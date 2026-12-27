extends Node
# Testador da cena TesteEfeitos: percorre os efeitos prontos dos dois plugins.
#   X = proximo   Z = anterior   R = repetir   C = trocar alvo (inimigo / heroi)
#   V = troca a versao dos efeitos das habilidades (PADRAO / 3D / pixel / mescla)
#   1-5 = Laminas Gemeas, Ruptura Venenosa, Chama das Trevas, Sussurro do Vazio, Retaliacao do Inverno
#   G = toca todos em sequencia e salva um print de cada em res://_galeria/
# pixel:<id> = folha do pixelfx (pixel art)   3d:<id> = efeito do godot-3d-vfx

var efeitos: Array[String] = []
var atual := 0
var no_heroi := false
var rotulo: Label

func _ready() -> void:
	msaa_original = get_viewport().msaa_3d
	var raiz0: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	var we0 := raiz0.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we0 and we0.environment:
		ssao_original = we0.environment.ssao_enabled
		nevoa_original = we0.environment.volumetric_fog_enabled
	for id in EfeitoPixel.lista():
		efeitos.append("pixel:" + String(id))
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://addons/godot_3d_vfx/library/catalog.json"))
	if cat is Dictionary:
		var ids: Array = cat.keys()
		ids.sort()
		for eid in ids:
			if not String(eid).begins_with("environment/"):
				efeitos.append("3d:" + String(eid))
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

func _alvo() -> Vector3:
	var cena := get_tree().current_scene
	var no: Node3D = cena.get_node("Combate/Herois/Slot2" if no_heroi else "Combate/Inimigos/Slot3")
	return no.global_position

var modo_leve := false
var msaa_original := Viewport.MSAA_DISABLED
var ssao_original := false
var nevoa_original := false

func _atualizar_rotulo() -> void:
	var id := efeitos[atual]
	var tipo := "pixel art" if id.begins_with("pixel:") else "3D"
	var ef := get_tree().current_scene.get_node_or_null("EfeitosBatalha")
	var v: String = String(ef.modo).to_upper() if ef else "-"
	rotulo.text = ("LEVE  " if modo_leve else "") + "HABILIDADES (1-5)  versao: %s  [V troca]  [L modo leve]      efeito avulso %d/%d: %s (%s)  [Z/X R C]" % [v, atual + 1, efeitos.size(), id.split(":")[1], tipo]

func tocar() -> void:
	var id := efeitos[atual]
	var cena := get_tree().current_scene
	var pos := _alvo()
	if id.begins_with("pixel:"):
		EfeitoPixel.tocar(cena, id.substr(6), pos + Vector3(0, 0, 0.3), 1.0, not no_heroi)
	else:
		var p = VFX.spawn(id.substr(3), pos + Vector3(0, 1.2, 0.3))
		if p is Node:
			get_tree().create_timer(4.0).timeout.connect(func(): if is_instance_valid(p): p.queue_free())

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match ev.keycode:
		KEY_X:
			atual = (atual + 1) % efeitos.size()
		KEY_Z:
			atual = posmod(atual - 1, efeitos.size())
		KEY_R:
			pass
		KEY_C:
			no_heroi = not no_heroi
		KEY_G:
			galeria()
			return
		KEY_V:
			var ef := get_tree().current_scene.get_node_or_null("EfeitosBatalha")
			if ef:
				ef.trocar_versao()
			_atualizar_rotulo()
			return
		KEY_L:
			# modo leve para PC sem placa de video: 3D em meia resolucao e menos brilho
			modo_leve = not modo_leve
			var vp := get_viewport()
			vp.scaling_3d_scale = 0.5 if modo_leve else 1.0
			vp.msaa_3d = Viewport.MSAA_DISABLED if modo_leve else msaa_original
			var we := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
			if we and we.environment:
				we.environment.ssao_enabled = false if modo_leve else ssao_original
				we.environment.volumetric_fog_enabled = false if modo_leve else nevoa_original
			_atualizar_rotulo()
			return
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			var hab: Array = [["caesar", "ataque"], ["caesar", "ult"], ["guinaven", "ataque"], ["guinaven", "ult"], ["lucratis", "hab2"]][ev.keycode - KEY_1]
			var hud = get_tree().current_scene.get_node("HudBatalha")
			if not hud.animador.ocupado:
				hud.demonstracao = false
				hud.animador.executar(hab[0], hab[1], hud.alvo)
			return
		_:
			return
	_atualizar_rotulo()
	tocar()

# toca todos os efeitos em sequencia e salva um print de cada um no pico
func galeria() -> void:
	var hud := get_tree().current_scene.get_node_or_null("HudBatalha")
	if hud and "demonstracao" in hud:
		hud.demonstracao = false
	DirAccess.make_dir_recursive_absolute("res://_galeria")
	var cena := get_tree().current_scene
	var pos := _alvo()
	for i in efeitos.size():
		atual = i
		_atualizar_rotulo()
		var id := efeitos[i]
		var pico := 0.5
		var no: Node = null
		if id.begins_with("pixel:"):
			var nome := id.substr(6)
			var d: Dictionary = EfeitoPixel._dados[nome]
			var dur: float = 2.5 if d.loop else float(d.quadros) / float(d.fps)
			pico = 0.8 if d.loop else minf(dur * 0.33, 1.0)
			no = EfeitoPixel.tocar(cena, nome, pos + Vector3(0, 0, 0.3), 1.0, not no_heroi)
		else:
			var p = VFX.spawn(id.substr(3), pos + Vector3(0, 1.2, 0.3))
			if p is Node:
				no = p
		await get_tree().create_timer(pico).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(1024, 540)
		img.save_png("res://_galeria/%02d.png" % i)
		if no and is_instance_valid(no):
			no.queue_free()
		await get_tree().create_timer(0.3).timeout
	print("GALERIA_PRONTA")

# usado nos testes: roda a habilidade idx (0-4) na versao pedida e salva quadros em res://_galeria/
func teste_hab(idx: int, ver: String, quadros: int, intervalo: float, atraso := 0.0) -> void:
	var ef := get_tree().current_scene.get_node_or_null("EfeitosBatalha")
	if ef:
		ef.modo = ver
	_atualizar_rotulo()
	var hab: Array = [["caesar", "ataque"], ["caesar", "ult"], ["guinaven", "ataque"], ["guinaven", "ult"], ["lucratis", "hab2"]][idx]
	var hud = get_tree().current_scene.get_node("HudBatalha")
	hud.demonstracao = false
	DirAccess.make_dir_recursive_absolute("res://_galeria/hab")
	hud.animador.executar(hab[0], hab[1], hud.alvo)
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	for q in quadros:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(960, 506)
		img.save_png("res://_galeria/hab/%d_%s_%02d.png" % [idx, ver, q])
		await get_tree().create_timer(intervalo).timeout
	print("TESTE_PRONTO ", idx, " ", ver)

# teste: salva 3 quadros logo depois de cada momento de efeito
var gravando := ""
var n_grav := 0
func gravar_momentos(prefixo: String) -> void:
	gravando = prefixo
	n_grav = 0
	var hud = get_tree().current_scene.get_node("HudBatalha")
	if not hud.animador.momento.is_connected(_ao_momento):
		hud.animador.momento.connect(_ao_momento)

func _ao_momento(_id: String, _acao: String, nome: String, d: Dictionary) -> void:
	if gravando == "" or nome == "fim":
		return
	if nome == "passagem" and int(d.get("i", 0)) % 12 != 5:
		return
	var tag := "%s_%02d_%s" % [gravando, n_grav, nome]
	n_grav += 1
	DirAccess.make_dir_recursive_absolute("res://_galeria/hab")
	for k in 3:
		await get_tree().create_timer([0.04, 0.12, 0.25][k]).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(960, 506)
		img.save_png("res://_galeria/hab/%s_%d.png" % [tag, k])

# teste: roda as 5 habilidades em sequencia numa versao, gravando os momentos
func rodar_todas(ver: String) -> void:
	var hud = get_tree().current_scene.get_node("HudBatalha")
	gravar_momentos(ver)
	var ef := get_tree().current_scene.get_node_or_null("EfeitosBatalha")
	if ef:
		ef.modo = ver
	_atualizar_rotulo()
	hud.demonstracao = false
	for hab in [["caesar", "ataque"], ["caesar", "ult"], ["guinaven", "ataque"], ["guinaven", "ult"], ["lucratis", "hab2"]]:
		while hud.animador.ocupado:
			await get_tree().create_timer(0.2).timeout
		await get_tree().create_timer(0.6).timeout
		hud.animador.executar(hab[0], hab[1], hud.alvo)
		await get_tree().create_timer(0.3).timeout
	while hud.animador.ocupado:
		await get_tree().create_timer(0.2).timeout
	print("TODAS_PRONTAS ", ver)
