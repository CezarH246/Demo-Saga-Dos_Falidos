extends Node
## Animador visual da batalha (sem regras): toca as sequencias de cada heroi do
## "Guia de aplicacao na engine" -- deslocamentos, marcadores de impacto, reacao dos
## inimigos (flash, recuo, anim de dano), tremor e numeros de dano na HUD.
## Os efeitos 3D (virote, bola de fogo, raio, buraco negro, gelo) entram na parte 2.

const PX := 0.025            # 1 px do sprite em metros (pixel_size das cenas)
const QUADRO := 1.0 / 30.0
const AFUNDA_ULT_LUCRATIS := 0.9   # metros que o Lucratis desce durante a ultimate (lago de gelo)
const ALTURA_ULT_LUCRATIS := 0.4   # metros acima do pouso em que ele fica parado no ar antes da queda

var hud                      # HudBatalha
var ocupado := false
var escala := 1.0          # teste de escala dos personagens (tecla E na HUD)
var casa := {}               # id do heroi -> posicao original do slot
var cam_base := Vector2.ZERO
var tremor_tw: Tween
var totais := {}             # inimigo -> [dano somado, golpes] da acao atual

## Momentos de efeito (quadros de impacto do documento efeitos_3d_pendentes.md). Quem desenha os efeitos
## escuta este sinal (efeitos_batalha.gd); sem ninguem ouvindo, nada muda na batalha.
signal momento(id: String, acao: String, nome: String, dados: Dictionary)
var acao_atual := ""
var id_atual := ""
func _m(id: String, nome: String, dados := {}) -> void:
	momento.emit(id, acao_atual, nome, dados)

# ---------------------------------------------------------------- acesso aos nos
func _slot_heroi(id: String) -> Node3D:
	var spr := _spr_heroi(id)
	return spr.get_parent() as Node3D if spr else null

func _spr_heroi(id: String) -> AnimatedSprite3D:
	return hud._sprite_heroi(id)

func _spr_inimigo(k: int) -> AnimatedSprite3D:
	if k < 0 or k >= hud.inimigos.size():
		return null
	for f in (hud.inimigos[k].no3d as Node3D).get_children():
		if f is AnimatedSprite3D:
			return f
	return null

func _pos_inimigo(k: int) -> Vector3:
	return (hud.inimigos[k].no3d as Node3D).global_position

func _vivos() -> Array:
	var r := []
	for k in hud.inimigos.size():
		if _spr_inimigo(k) and not hud.inimigos[k].get("morto", false):
			r.append(k)
	return r

func _centro_grupo() -> Vector3:
	var v := _vivos()
	if v.is_empty():
		return Vector3(-4, 0, 0)
	var s := Vector3.ZERO
	for k in v:
		s += _pos_inimigo(k)
	return s / v.size()

# ---------------------------------------------------------------- tocar animacoes
func _tem(spr: AnimatedSprite3D, anim: String) -> bool:
	return spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(anim)

func _tocar(spr: AnimatedSprite3D, anim: String, velocidade := 1.0) -> bool:
	if not _tem(spr, anim):
		return false
	spr.speed_scale = velocidade
	spr.play(anim)
	spr.frame = 0
	# chefes: as folhas tem alturas diferentes (idle 212, ataque 248...) com os pes na borda de baixo;
	# sobe o centro para os pes ficarem no chao (meta "h_base" = altura do quadro do idle)
	if spr.has_meta("h_base"):
		var tx := spr.sprite_frames.get_frame_texture(anim, 0)
		if tx:
			spr.offset.y = (tx.get_height() - float(spr.get_meta("h_base"))) * 0.5
	return true

func _ate_frame(spr: AnimatedSprite3D, anim: String, f: int) -> void:
	while is_instance_valid(spr) and spr.animation == anim and spr.frame < f and spr.is_playing():
		await spr.frame_changed

func _ate_fim(spr: AnimatedSprite3D, anim: String) -> void:
	if not _tem(spr, anim) or spr.sprite_frames.get_animation_loop(anim):
		return
	# uma animacao pausada no meio (um efeito segurando a pose, ex.: o Rei cravado no Maremoto) ainda nao acabou
	var ultimo := spr.sprite_frames.get_frame_count(anim) - 1
	# is_inside_tree: ao recomecar a cena (tecla 0) o animador sai da arvore no meio da espera
	while is_inside_tree() and is_instance_valid(spr) and spr.animation == anim and (spr.is_playing() or spr.frame < ultimo):
		await get_tree().process_frame

# toca inteira e espera acabar
func _anim(spr: AnimatedSprite3D, anim: String, velocidade := 1.0) -> void:
	if _tocar(spr, anim, velocidade):
		await _ate_fim(spr, anim)

# loop por um tempo (carga, raio, barreira, item...)
func _loop(spr: AnimatedSprite3D, anim: String, segundos: float) -> void:
	if _tocar(spr, anim):
		await get_tree().create_timer(segundos).timeout

# duracao (s) dos frames a..b de uma animacao
func _dur_frames(spr: AnimatedSprite3D, anim: String, a: int, b: int) -> float:
	var sf := spr.sprite_frames
	var fps := sf.get_animation_speed(anim)
	var t := 0.0
	for f in range(a, b + 1):
		t += sf.get_frame_duration(anim, f) / fps
	return t / maxf(spr.speed_scale, 0.01)

# trecho "ar": move o slot da origem ao destino durante os frames a..b (linha reta + arco opcional)
func _no_ar(spr: AnimatedSprite3D, anim: String, a: int, b: int, destino: Vector3, arco := 0.0) -> void:
	await _ate_frame(spr, anim, a)
	var slot := spr.get_parent() as Node3D
	var origem := slot.global_position
	var dur := _dur_frames(spr, anim, a, b)
	var tw := create_tween()
	tw.tween_method(_mover_arco.bind(slot, origem, destino, arco), 0.0, 1.0, dur)

func _mover_arco(t: float, slot: Node3D, origem: Vector3, destino: Vector3, arco: float) -> void:
	if not is_instance_valid(slot):
		return
	var p := origem.lerp(destino, t)
	p.y += sin(t * PI) * arco
	slot.global_position = p

# ---------------------------------------------------------------- reacao dos inimigos
func _flash(spr: AnimatedSprite3D, cor := Color(2.2, 2.2, 2.2)) -> void:
	if spr == null:
		return
	spr.modulate = cor
	await get_tree().create_timer(4 * QUADRO).timeout
	if is_instance_valid(spr):
		spr.modulate = Color.WHITE

func _recuo(spr: AnimatedSprite3D) -> void:
	if spr == null:
		return
	var base_x := 0.0
	for px in [-6, -8, -7, -5, -3, -2, -1]:
		spr.position.x = base_x + px * PX
		await get_tree().create_timer(2 * QUADRO).timeout
		if not is_instance_valid(spr):
			return
	spr.position.x = base_x

# golpe num inimigo: numero na HUD + flash + recuo + anim de dano (ou derrota)
func _golpear(k: int, valor: int, critico := false, cor_flash := Color(2.2, 2.2, 2.2), leve := false) -> void:
	var spr := _spr_inimigo(k)
	if spr == null or hud.inimigos[k].get("morto", false):
		return
	var t: Array = totais.get(k, [0, 0])
	totais[k] = [t[0] + valor, t[1] + 1]
	hud.dano_inimigo(k, valor, critico)
	_flash(spr, cor_flash)
	if leve:
		# dano continuo: so tremidinha de 2 px
		spr.position.x = (2.0 if randf() < 0.5 else -2.0) * PX
		await get_tree().create_timer(2 * QUADRO).timeout
		if is_instance_valid(spr):
			spr.position.x = 0.0
		return
	_recuo(spr)
	if float(hud.inimigos[k].hp) <= 0.001:
		_marcar_queda(k)
	if String(spr.animation) != "dano" and _tem(spr, "dano"):
		_tocar(spr, "dano")
		await _ate_fim(spr, "dano")
		if is_instance_valid(spr) and not hud.inimigos[k].get("morto", false) and String(spr.animation) == "dano":
			_tocar(spr, _idle_chefe(spr))   # chefe volta ao loop certo (furioso / Rei sao confuso)

# ---------------------------------------------------------------- queda no ultimo hit
# Sem HP, o inimigo fica de pe ate o ULTIMO hit da habilidade; ai todos os que morreram caem
# juntos (_queda_final, chamado logo depois do ultimo golpe de cada acao). Na ult do Caesar
# isso acontece na pose final logo apos o X (quadro 17 de ult_x).

func _marcar_queda(k: int) -> void:
	hud.inimigos[k].cair = true

func _queda_final(atraso := 0.2) -> void:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	for k in hud.inimigos.size():
		if hud.inimigos[k].get("cair", false):
			hud.inimigos[k].cair = false
			_derrubar(k)

# inimigo cai; para o teste ele volta depois de alguns segundos com a vida cheia
func _derrubar(k: int) -> void:
	var e: Dictionary = hud.inimigos[k]
	if e.get("morto", false):
		return
	e.morto = true
	var spr := _spr_inimigo(k)
	await _anim(spr, "derrota")
	if not is_inside_tree() or not is_instance_valid(spr):
		return
	_tocar(spr, "caido")
	# tritao invocado pelo Rei Tritao: renasce da espuma uma unica vez (30% do HP); na segunda queda some
	var slot := e.no3d as Node3D
	if slot.has_meta("renasce"):
		if slot.get_meta("renasce"):
			slot.set_meta("renasce", false)
			_m("tritao_invocado", "renasce", {"k": k, "spr": spr, "slot": slot})
		else:
			await get_tree().create_timer(0.6).timeout
			if is_instance_valid(spr):
				var tw2 := create_tween()
				tw2.tween_property(spr, "modulate", Color(0.4, 0.6, 0.9, 1.0), 0.5)
				await tw2.finished
			_m("tritao_invocado", "some", {"k": k, "spr": spr, "slot": slot})
		return
	await get_tree().create_timer(2.5).timeout
	if not is_instance_valid(spr):
		return
	var tw := create_tween()
	tw.tween_property(spr, "modulate:a", 0.0, 0.3)
	await tw.finished
	_tocar(spr, _idle_chefe(spr))
	e.hp = 1.0
	(e.m as ShaderMaterial).set_shader_parameter("preenchido", 1.0)
	e.morto = false
	create_tween().tween_property(spr, "modulate:a", 1.0, 0.4)

# dano total logo depois do ultimo golpe (so em quem levou mais de um)
func _mostrar_totais(atraso := 0.45) -> void:
	var copia := totais.duplicate()
	totais = {}
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	for k in copia:
		if copia[k][1] > 1:
			hud.mostrar_total(k, copia[k][0])

# ---------------------------------------------------------------- cenario que tampa a luta (corpo a corpo)
## Nos ataques corpo a corpo, objetos do cenario entre a camera e a luta (rochas do primeiro plano)
## ficam invisiveis enquanto estiverem na frente do heroi ou do alvo.
var checar_oclusao := false
var oclusores: Array = []          # GeometryInstance3D do cenario mais perto da camera que a luta
var apagados := {}                 # no -> true enquanto estiver sumido

func _juntar_oclusores() -> void:
	oclusores = []
	var raiz := get_tree().current_scene
	if raiz == null:
		return
	var combate := raiz.get_node_or_null("Combate")
	var z_luta := -INF
	if combate:
		for g in combate.get_children():
			for slot in g.get_children():
				if slot is Node3D:
					z_luta = maxf(z_luta, (slot as Node3D).global_position.z)
	_coletar(raiz, combate, z_luta + 1.0)

func _coletar(no: Node, combate: Node, z_min: float) -> void:
	if no == combate or no is CanvasLayer:
		return
	if no is GeometryInstance3D and (no as Node3D).visible:
		var gi := no as GeometryInstance3D
		var c := gi.global_transform * gi.get_aabb().get_center()
		if c.z > z_min:
			oclusores.append(gi)
	for f in no.get_children():
		_coletar(f, combate, z_min)

func _ret_tela(cam: Camera3D, gi: GeometryInstance3D) -> Rect2:
	var a := gi.get_aabb()
	var r := Rect2()
	var primeiro := true
	for i in 8:
		var p := gi.global_transform * a.get_endpoint(i)
		if cam.is_position_behind(p):
			continue
		var t := cam.unproject_position(p)
		if primeiro:
			r = Rect2(t, Vector2.ZERO)
			primeiro = false
		else:
			r = r.expand(t)
	return r

func _ret_sprite(cam: Camera3D, spr: AnimatedSprite3D) -> Rect2:
	var tam := Vector2(1, 2)
	if spr.sprite_frames:
		var t := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
		if t:
			tam = t.get_size() * spr.pixel_size * Vector2(spr.scale.x, spr.scale.y)
	var c := spr.global_position
	var a := cam.unproject_position(c + Vector3(-tam.x * 0.35, tam.y * 0.4, 0))
	var b := cam.unproject_position(c + Vector3(tam.x * 0.35, -tam.y * 0.45, 0))
	return Rect2(a, Vector2.ZERO).expand(b)

func _process(_delta: float) -> void:
	if not checar_oclusao and apagados.is_empty() and inimigos_sumidos.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var areas: Array[Rect2] = []
	var z_acao := INF   # profundidade da acao: quem estiver mais perto da camera que isso esta "na frente"
	if checar_oclusao:
		if heroi_atual and heroi_atual.visible:
			areas.append(_ret_sprite(cam, heroi_atual))
			z_acao = heroi_atual.global_position.z
		for k in participantes:
			var e := _spr_inimigo(k)
			if e:
				areas.append(_ret_sprite(cam, e))
				z_acao = minf(z_acao, e.global_position.z)
	# inimigos que nao participam da acao e ficam na frente dela somem
	for k in hud.inimigos.size():
		var e := _spr_inimigo(k)
		if e == null:
			continue
		var tampa_e := false
		if checar_oclusao and not participantes.has(k) and e.global_position.z > z_acao:
			var r := _ret_sprite(cam, e)
			for a in areas:
				if r.intersects(a):
					tampa_e = true
					break
		var barra: Control = hud.inimigos[k].barra
		if tampa_e and not inimigos_sumidos.has(e):
			inimigos_sumidos[e] = true
			create_tween().tween_property(e, "modulate:a", 0.0, 0.2)
			create_tween().tween_property(barra, "modulate:a", 0.0, 0.2)
		elif not checar_oclusao and inimigos_sumidos.has(e):   # so volta quando a acao termina
			inimigos_sumidos.erase(e)
			create_tween().tween_property(e, "modulate:a", 1.0, 0.35)
			create_tween().tween_property(barra, "modulate:a", 1.0, 0.35)
	for gi in oclusores:
		if not is_instance_valid(gi):
			continue
		var tampa := false
		if not areas.is_empty():
			var r := _ret_tela(cam, gi)
			for a in areas:
				if r.intersects(a):
					tampa = true
					break
		if tampa and not apagados.has(gi):
			apagados[gi] = true
			# esmaece e depois esconde (as algas usam shader proprio, que ignora a transparencia)
			var tw := create_tween()
			tw.tween_property(gi, "transparency", 1.0, 0.2)
			tw.tween_callback(func(): if apagados.has(gi): gi.visible = false)
		elif not checar_oclusao and apagados.has(gi):   # so volta quando a acao termina
			apagados.erase(gi)
			gi.visible = true
			create_tween().tween_property(gi, "transparency", 0.0, 0.35)

var heroi_atual: AnimatedSprite3D
var participantes: Array = []     # inimigos que fazem parte da acao atual
var inimigos_sumidos := {}

# ---------------------------------------------------------------- zoom de camera nos golpes fortes
var zoom_ativo := false
var zoom_pendente = null      # foco guardado ate o Caesar sair de casa
var cam_pos0 := Vector3.ZERO
var cam_fov0 := 0.0
var cam_rot0 := Quaternion.IDENTITY
var zoom_tw: Tween

## aproxima a camera do ponto de impacto (Hab. 2 e ultimates): fecha o angulo (fov) e mira no alvo,
## sem andar com a camera (andar traz as rochas do primeiro plano para a frente da luta)
func _zoom(foco: Vector3, forca := 0.8, dur := 0.5) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not zoom_ativo:
		cam_pos0 = cam.global_position
		cam_fov0 = cam.fov
		cam_rot0 = cam.global_transform.basis.get_rotation_quaternion()
	zoom_ativo = true
	var pos := cam_pos0 + Vector3((foco.x - cam_pos0.x) * 0.3, 0, 0)
	var mira := foco + Vector3(0, 0.7 * escala, 0)   # mira baixa: a luta fica acima dos cards
	var rot := Basis.looking_at(mira - pos, Vector3.UP).get_rotation_quaternion()
	if zoom_tw:
		zoom_tw.kill()
	zoom_tw = create_tween().set_parallel()
	zoom_tw.tween_property(cam, "global_position", pos, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	zoom_tw.tween_property(cam, "quaternion", rot, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	zoom_tw.tween_property(cam, "fov", cam_fov0 * forca, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _zoom_se_pendente() -> void:
	if zoom_pendente != null:
		_zoom(zoom_pendente)
		zoom_pendente = null

func _zoom_volta(dur := 0.35) -> void:
	if not zoom_ativo:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	zoom_ativo = false
	if zoom_tw:
		zoom_tw.kill()
	zoom_tw = create_tween().set_parallel()
	zoom_tw.tween_property(cam, "global_position", cam_pos0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	zoom_tw.tween_property(cam, "quaternion", cam_rot0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	zoom_tw.tween_property(cam, "fov", cam_fov0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await zoom_tw.finished

## "soco" de camera no impacto forte: aperta o zoom por um instante
var sem_soco := false   # a ult do Caesar faz o proprio soco de camera no X
func _soco() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not zoom_ativo or sem_soco:
		return
	var f := cam.fov
	var tw := create_tween()
	tw.tween_property(cam, "fov", f * 0.9, 0.05)
	tw.tween_property(cam, "fov", f, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- tremor de tela
func tremer(px: float, quadros: int) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if px >= 4:
		_soco()
	if tremor_tw:
		tremor_tw.kill()
	var forca := px * 0.018
	tremor_tw = create_tween()
	for q in quadros:
		var f := forca * (1.0 - float(q) / quadros)
		tremor_tw.tween_property(cam, "h_offset", randf_range(-f, f), QUADRO)
		tremor_tw.parallel().tween_property(cam, "v_offset", randf_range(-f, f), QUADRO)
	tremor_tw.tween_property(cam, "h_offset", 0.0, QUADRO)
	tremor_tw.parallel().tween_property(cam, "v_offset", 0.0, QUADRO)

func _dano_aleatorio(base: int) -> int:
	return int(base * randf_range(0.85, 1.15))

# ---------------------------------------------------------------- entrada principal
## acao: "ataque", "hab1", "hab2", "ult", "item", "defesa", "dano"
func executar(id: String, acao: String, alvo: int) -> void:
	if ocupado:
		return
	var spr := _spr_heroi(id)
	if spr == null:
		return
	ocupado = true
	acao_atual = acao
	id_atual = id
	var slot := spr.get_parent() as Node3D
	if not casa.has(id):
		casa[id] = slot.global_position
	var vivos := _vivos()
	if not vivos.has(alvo) and not vivos.is_empty():
		alvo = vivos[0]
	if acao == "dano":
		# o inimigo ataca e o heroi toma o golpe; nao e a vez do heroi: os 3 cards ficam recolhidos
		hud._mudar_estado_painel("inimigo")
		await _inimigo_ataca(alvo, id)
		hud.dano_heroi(hud.indice_heroi(id), _dano_aleatorio(60))
		tremer(3, 10)
		await _anim(spr, "dano")
	totais = {}
	# corpo a corpo (Caesar e Lucratis indo ate o inimigo): some com o cenario que tampar a luta
	heroi_atual = spr
	# golpes em area envolvem todos os inimigos; os outros so o alvo
	var area := (id == "caesar" and acao == "hab2") or (id == "lucratis" and acao == "ult")
	participantes = vivos.duplicate() if area else [alvo]
	if id in ["caesar", "lucratis"] and acao in ["ataque", "hab2", "ult"]:
		if oclusores.is_empty():
			_juntar_oclusores()
		checar_oclusao = true
	# cutscene com os olhos do heroi antes dos golpes fortes (ultimate completa, Hab. 2 menor)
	if acao in ["hab2", "ult"] and hud.has_method("cutscene"):
		await hud.cutscene(id, acao)
	# golpes fortes (Hab. 2 e ultimate) ganham zoom; a ultimate da Guinaven fica no angulo normal (pega o mapa todo)
	# (a Tempestade da Guinaven tambem fica no angulo normal: ela tem a animacao segurando o raio)
	if acao in ["hab2", "ult"] and id != "guinaven" and not vivos.is_empty():
		var foco := _pos_inimigo(alvo)
		if acao == "ult" and id == "lucratis" or acao == "hab2" and id == "caesar":
			foco = _centro_grupo()
		elif id == "lucratis":
			foco = (casa[id] as Vector3).lerp(foco, 0.7)
		if id == "caesar":
			zoom_pendente = foco   # o Caesar primeiro some (dash_saida) em casa; o zoom vem depois
		else:
			_zoom(foco)
	match id:
		"caesar":
			await _caesar(spr, acao, alvo)
		"guinaven":
			await _guinaven(spr, acao, alvo)
		"lucratis":
			await _lucratis(spr, acao, alvo)
	_mostrar_totais(0.0)   # caso alguma sequencia nao tenha mostrado
	checar_oclusao = false   # o cenario volta aos poucos no _process
	zoom_pendente = null
	await _zoom_volta()
	# seguranca: quem ainda ficou sem HP cai agora
	for k in hud.inimigos.size():
		if hud.inimigos[k].get("cair", false):
			hud.inimigos[k].cair = false
			_derrubar(k)
	if is_instance_valid(slot):
		slot.global_position = casa[id]
		spr.sorting_offset = 0.0
		spr.speed_scale = 1.0
		spr.visible = true
		_tocar(spr, "idle")
	_m(id, "fim")
	ocupado = false
	hud.fim_da_acao(id)

# --------------------------------------------------------------- CAESAR (ladino, teleporte)
func _teleporte(spr: AnimatedSprite3D, destino: Vector3) -> void:
	await _anim(spr, "dash_saida")
	_zoom_se_pendente()
	_m("caesar", "teleporte", {"de": (spr.get_parent() as Node3D).global_position, "para": destino})
	spr.visible = false                       # rastro de velocidade
	await get_tree().create_timer(2 * QUADRO).timeout
	(spr.get_parent() as Node3D).global_position = destino
	spr.visible = true
	await _anim(spr, "dash_chegada")

func _caesar(spr: AnimatedSprite3D, acao: String, alvo: int) -> void:
	var casa_pos: Vector3 = casa["caesar"]
	var frente := _pos_inimigo(alvo) + Vector3(1.5 * escala, 0, 0.35)
	match acao:
		"ataque":
			await _teleporte(spr, frente)
			_tocar(spr, "ataque")
			await _ate_frame(spr, "ataque", 4)
			_m("caesar", "golpe", {"pos": _pos_inimigo(alvo), "alvo": alvo})
			_golpear(alvo, _dano_aleatorio(120))
			tremer(3, 10)
			_queda_final()
			await _ate_fim(spr, "ataque")
			await _teleporte(spr, casa_pos)
			await _anim(spr, "levantar_retorno")
		"hab1":   # besta de pulso, de casa
			_tocar(spr, "besta")
			await _ate_frame(spr, "besta", 32)
			_m("caesar", "disparo", {"de": _boca_besta(spr), "para": _pos_inimigo(alvo) + Vector3(0, 1.1 * escala, 0.3), "dur": 0.2})
			await get_tree().create_timer(0.2).timeout   # virote voando
			_m("caesar", "virote", {"pos": _pos_inimigo(alvo), "alvo": alvo})
			_golpear(alvo, _dano_aleatorio(180))
			tremer(3, 10)
			_queda_final()
			await _ate_fim(spr, "besta")
		"hab2":   # furacao no centro do grupo
			await _teleporte(spr, _centro_grupo() + Vector3(1.8, 0, 0.6))
			_tocar(spr, "furacao")
			# o furacao nasce quando ele comeca a girar (quadro 6) e fica centralizado nele
			var pe_caesar: Vector3 = (spr.get_parent() as Node3D).global_position
			await _ate_frame(spr, "furacao", 6)
			_m("caesar", "furacao", {"pos": pe_caesar, "heroi": pe_caesar})
			var n := spr.sprite_frames.get_frame_count("furacao")
			var f := 6
			while f < n:
				await _ate_frame(spr, "furacao", f)
				var alvos_pos: Array = []
				for k in _vivos():
					alvos_pos.append(_pos_inimigo(k))
				_m("caesar", "giro", {"pos": pe_caesar, "alvos_pos": alvos_pos, "n": f / 6, "ultimo": f + 6 >= n})
				for k in _vivos():
					_golpear(k, _dano_aleatorio(55), false, Color(1.6, 2.2, 1.4))
				tremer(2, 6)
				f += 6
			_queda_final()
			_mostrar_totais()
			_zoom_volta()   # ultimo golpe: a camera ja volta e pega o retorno dele
			await _ate_fim(spr, "furacao")
			await _teleporte(spr, casa_pos)
			await _anim(spr, "levantar_retorno")
		"ult":
			await _caesar_ult(spr, alvo)
		"item":
			await _item(spr, 1)
		"defesa":
			await _caesar_aparar(spr, alvo)

# ultimate: 40 passagens alternando os lados + corte em X (receita ultimate_v2)
const PAUSA_ULT_CAESAR := 1.7
# inclinacao de cada passagem (rad): + sobe no sentido do corte, - desce do alto
const ANGULOS_ULT_CAESAR := [0.0, -0.55, 0.4, -0.3, 0.0, 0.6, -0.45, 0.25, -0.6, 0.0, 0.5, -0.35]

# ---------------------------------------------------------------- camera da ult do Caesar
# 1) aproxima devagar ao longo das passagens; 2) na fase rapida, um tranco (giro curto) a cada corte
# no sentido dele; 3) no X, um soco de zoom e depois abre. A volta fica com _zoom_volta.
const ULT_TOTAL_PASSAGENS := 40
var cam_rot_ult: Quaternion
var cam_tw_ult: Tween
func _cam_passagem(i: int, ang: float, na_esq: bool, rep: int) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not zoom_ativo:
		return
	if i < 4:
		return   # o zoom de entrada ainda esta acontecendo
	if i == 4 or cam_rot_ult == Quaternion():
		cam_rot_ult = cam.quaternion
	var t := float(i) / ULT_TOTAL_PASSAGENS
	if cam_tw_ult:
		cam_tw_ult.kill()
	cam_tw_ult = create_tween().set_parallel()
	# aproxima: o campo de visao vai fechando ate ~25% a mais de zoom no fim
	cam_tw_ult.tween_property(cam, "fov", cam_fov0 * 0.8 * (1.0 - 0.25 * t), 0.25)
	if rep == 1:
		# tranco: gira um pouco no sentido do corte e volta
		var lado := -1.0 if na_esq else 1.0
		var giro := deg_to_rad(2.5 + 2.0 * t) * lado * (1.0 if ang >= 0.0 else -1.0)
		# (tween de "quaternion" nao anda na camera; o giro vai pelo rotation:z)
		var z0 := cam_rot_ult.get_euler().z
		var tw2 := create_tween()
		tw2.tween_property(cam, "rotation:z", z0 + giro, QUADRO).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw2.tween_property(cam, "rotation:z", z0, 3 * QUADRO).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _cam_x() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not zoom_ativo:
		return
	if cam_tw_ult:
		cam_tw_ult.kill()
	if cam_rot_ult != Quaternion():
		cam.quaternion = cam_rot_ult
	var f := cam.fov
	cam_tw_ult = create_tween()
	cam_tw_ult.tween_property(cam, "fov", f * 0.78, 0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	cam_tw_ult.tween_interval(0.12)
	cam_tw_ult.tween_property(cam, "fov", f * 1.12, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	cam_rot_ult = Quaternion()

# billboard ignora rotacao: durante a ult o sprite vira de frente para a camera na mao e inclina
var _sprite_base := {}
func _inclinar_sprite(spr: AnimatedSprite3D, ang: float) -> void:
	if not _sprite_base.has(spr):
		_sprite_base[spr] = [spr.billboard, spr.transform]
	if absf(ang) < 0.001:
		spr.billboard = _sprite_base[spr][0]
		spr.transform = _sprite_base[spr][1]
		_sprite_base.erase(spr)
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var esc: Vector3 = (_sprite_base[spr][1] as Transform3D).basis.get_scale() * (spr.get_parent() as Node3D).global_basis.get_scale()
	spr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	var b := cam.global_basis.orthonormalized() * Basis(Vector3(0, 0, 1), ang)
	spr.global_basis = b * Basis.from_scale(esc)

func _caesar_ult(spr: AnimatedSprite3D, alvo: int) -> void:
	var slot := spr.get_parent() as Node3D
	await _anim(spr, "dash_saida")
	_zoom_se_pendente()
	spr.visible = false
	var centro := _pos_inimigo(alvo)
	var fases := [
		[[9, 9, 9, 8, 8, 8, 8, 7, 7, 7], 2],
		[[6, 6, 6, 5, 5, 5, 5, 4, 4, 4], 1],
		[[3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2], 1],
	]
	var esq := ["corte_esq_a", "corte_esq_d"]
	var dir := ["corte_dir_1", "corte_dir_2", "corte_dir_3", "corte_dir_4", "corte_dir_5"]
	var i := 0
	spr.sorting_offset = 50.0
	for fase in fases:
		var rep: int = fase[1]
		for n in fase[0]:
			var na_esq := i % 2 == 0
			var anim: String = esq[(i / 2) % esq.size()] if na_esq else dir[(i / 2) % dir.size()]
			# rastro verde atravessando o alvo (efeito 3D na parte 2): some por 2 quadros (1 nas rapidas)
			spr.visible = false
			await get_tree().create_timer((2 if rep == 2 else 1) * QUADRO).timeout
			# cada passagem num angulo: horizontal, descendo do alto ou subindo (termina no ar)
			var ang: float = ANGULOS_ULT_CAESAR[i % ANGULOS_ULT_CAESAR.size()]
			slot.global_position = centro + Vector3(-1.4 if na_esq else 1.4, maxf(0.0, 1.6 * sin(ang)) * escala, 0.4)
			_m("caesar", "passagem", {"pos": centro, "esq": na_esq, "i": i, "ang": ang})
			_cam_passagem(i, ang, na_esq, rep)
			spr.visible = true
			if _tem(spr, anim):
				var total := spr.sprite_frames.get_frame_count(anim)
				spr.speed_scale = (1.0 / (rep * QUADRO)) / spr.sprite_frames.get_animation_speed(anim)
				spr.play(anim)
				spr.frame = maxi(0, total - n)
			_golpear(alvo, _dano_aleatorio(28), false, Color(1.6, 2.4, 1.4), i % 3 != 0)
			await get_tree().create_timer(n * rep * QUADRO).timeout
			i += 1
	spr.speed_scale = 1.0
	# pausa dramatica: a teia fica no ar, close nos olhos do Caesar e a frase dele
	spr.visible = false
	_m("caesar", "pausa", {"pos": centro})
	await get_tree().create_timer(PAUSA_ULT_CAESAR).timeout
	# chega no centro do alvo, na frente dele, e explode o X
	await get_tree().create_timer(2 * QUADRO).timeout
	slot.global_position = centro + Vector3(0, 0, 0.6)
	spr.visible = true
	await _anim(spr, "dash_chegada")
	_tocar(spr, "ult_x")
	await _ate_frame(spr, "ult_x", 5)
	_m("caesar", "x", {"pos": centro, "alvo": alvo})
	sem_soco = true
	_cam_x()
	_golpear(alvo, _dano_aleatorio(620), true, Color(1.6, 2.6, 1.4))
	tremer(6, 24)
	_mostrar_totais()
	await _ate_frame(spr, "ult_x", 17)
	# pose final logo apos o X (quadro 17): quem morreu cai aqui
	_queda_final(0.0)
	sem_soco = false
	if cam_tw_ult:
		cam_tw_ult.kill()
	_m("caesar", "x_fim")   # fim do X: a tela clareia junto com a camera
	_zoom_volta()   # reacao do alvo: a camera ja volta
	await _ate_fim(spr, "ult_x")
	spr.sorting_offset = 0.0
	await _teleporte(spr, casa["caesar"])
	await _anim(spr, "levantar_retorno")

# ponta da besta de pulso no braco do Caesar (ele olha para a esquerda)
func _boca_besta(spr: AnimatedSprite3D) -> Vector3:
	return (spr.get_parent() as Node3D).global_position + Vector3(-34 * PX * escala, 44 * PX * escala, 0.15)

func _caesar_aparar(spr: AnimatedSprite3D, atacante: int) -> void:
	await _inimigo_ataca(atacante, "caesar")
	_tocar(spr, "aparar")
	await _ate_frame(spr, "aparar", 2)
	_m("caesar", "aparar", {"pos": (spr.get_parent() as Node3D).global_position + Vector3(-0.6 * escala, 1.1 * escala, 0.3)})
	tremer(2, 6)
	await _ate_fim(spr, "aparar")
	_tocar(spr, "contra_besta")
	await _ate_frame(spr, "contra_besta", 10)
	_m("caesar", "disparo", {"de": _boca_besta(spr), "para": _pos_inimigo(atacante) + Vector3(0, 1.1 * escala, 0.3), "dur": 0.15})
	await get_tree().create_timer(0.15).timeout
	_m("caesar", "virote", {"pos": _pos_inimigo(atacante), "alvo": atacante})
	_golpear(atacante, _dano_aleatorio(90))
	_queda_final()
	await _ate_fim(spr, "contra_besta")
	await _anim(spr, "aparar_fim")

# --------------------------------------------------------------- GUINAVEN (maga, nunca sai de casa)
const ROXO := Color(2.0, 1.5, 2.4)

func _guinaven(spr: AnimatedSprite3D, acao: String, alvo: int) -> void:
	match acao:
		"ataque":   # Chama das Trevas
			_tocar(spr, "ataque")
			await _ate_frame(spr, "ataque", 12)   # quadro em que a chama negra do sprite ja saiu da mao
			_m("guinaven", "lancar", {"escala": escala, "de": _ponto_guinaven(spr, Vector2(-35, -29)), "para": _pos_inimigo(alvo) + Vector3(0, 1.1 * escala, 0.3), "dur": 0.35})
			await get_tree().create_timer(0.35).timeout   # chama roxa voando
			_m("guinaven", "impacto", {"pos": _pos_inimigo(alvo), "alvo": alvo})
			_golpear(alvo, _dano_aleatorio(110), false, ROXO)
			tremer(3, 10)
			_queda_final()
			await _ate_fim(spr, "ataque")
		"hab1":     # Chamas de Laucaris: inicio -> carga (loop) -> lancar
			await _anim(spr, "hab1_inicio")
			_m("guinaven", "carga", {"pos": _ponto_guinaven(spr, Vector2(15, -70)), "dur": 1.6, "escala": escala})
			await _loop(spr, "hab1_carga", 1.6)
			_tocar(spr, "hab1_lancar")
			await _ate_frame(spr, "hab1_lancar", 5)   # quadro em que a chama do sprite esta deitada, pronta para sair
			_m("guinaven", "bola_fogo", {"escala": escala, "de": _ponto_guinaven(spr, Vector2(-22, -55)), "para": _pos_inimigo(alvo) + Vector3(0, 1.1 * escala, 0.3), "dur": 0.4})
			await get_tree().create_timer(0.4).timeout    # bola de fogo voando
			var viz_pos: Array = []
			var viz_k: Array = []
			for k in _vivos():
				if k != alvo:
					viz_pos.append(_pos_inimigo(k))
					viz_k.append(k)
			_m("guinaven", "explosao_fogo", {"pos": _pos_inimigo(alvo), "alvo": alvo, "vizinhos_pos": viz_pos, "vizinhos": viz_k})
			_golpear(alvo, _dano_aleatorio(260), false, Color(2.4, 1.6, 1.0))
			for k in _vivos():
				if k != alvo:
					_golpear(k, _dano_aleatorio(70), false, Color(2.2, 1.6, 1.1))
			tremer(4, 12)
			_queda_final()
			await _ate_fim(spr, "hab1_lancar")
		"hab2":     # Tempestade Impetuosa: raio em cadeia, ticks a cada ~5 quadros
			_tocar(spr, "hab2_inicio")
			await _ate_frame(spr, "hab2_inicio", 14)
			var cadeia := [alvo]
			for k in _vivos():
				if cadeia.size() < 3 and not cadeia.has(k):
					cadeia.append(k)
			await _ate_fim(spr, "hab2_inicio")
			var cadeia_pos: Array = []
			for k in cadeia:
				cadeia_pos.append(_pos_inimigo(k))
			_m("guinaven", "raio_inicio", {"escala": escala, "de": _ponto_guinaven(spr, Vector2(-35, -26)), "cadeia": cadeia, "cadeia_pos": cadeia_pos})
			_tocar(spr, "hab2_raio")
			var t := 0.0
			while t < 2.0:
				_m("guinaven", "raio_tick", {"cadeia": cadeia})
				for k in cadeia:
					_golpear(k, _dano_aleatorio(18), false, Color(1.8, 1.6, 2.6), true)
				await get_tree().create_timer(5 * QUADRO).timeout
				t += 5 * QUADRO
			_tocar(spr, "hab2_fim")
			await _ate_frame(spr, "hab2_fim", 1)
			_m("guinaven", "raio_fim", {"cadeia": cadeia})
			for k in cadeia:
				_golpear(k, _dano_aleatorio(90), false, Color(1.8, 1.6, 2.6))
			tremer(3, 10)
			_queda_final()
			_mostrar_totais()
			_zoom_volta()
			await _ate_fim(spr, "hab2_fim")
		"ult":      # Sussurro do Vazio
			_m("guinaven", "inicio", {})   # cutscene: cor some, HUD sai, silhueta do Nihil ao fundo
			_tocar(spr, "ult_inicio")
			await _ate_frame(spr, "ult_inicio", 14)
			await _ate_fim(spr, "ult_inicio")
			_m("guinaven", "abrir", {"pos": _centro_grupo(), "alvos": _vivos()})
			for pulso in 2:
				_tocar(spr, "ult_pulso")
				await _ate_frame(spr, "ult_pulso", 21)
				_m("guinaven", "pulso", {"pos": _centro_grupo(), "n": pulso})
				for k in _vivos():
					_golpear(k, _dano_aleatorio(150), false, ROXO)
				tremer(4, 14)
				await _ate_fim(spr, "ult_pulso")
				await _loop(spr, "ult_vazio", 0.8)
			_tocar(spr, "ult_final")
			await _ate_frame(spr, "ult_final", 15)
			var alvos_f := _vivos()
			var pos_f := []
			for k in alvos_f:
				pos_f.append(_pos_inimigo(k))
			_m("guinaven", "final", {"pos": _centro_grupo(), "alvos_pos": pos_f})
			for k in _vivos():
				_golpear(k, _dano_aleatorio(420), true, ROXO)
			tremer(6, 24)
			_queda_final()
			_mostrar_totais()
			await _ate_frame(spr, "ult_final", 22)
			await _ate_fim(spr, "ult_final")
			await get_tree().create_timer(3.1).timeout   # espera o close da Guinaven com a frase
		"item":
			await _item(spr, 2)
		"defesa":   # Barreira Arcana
			await _inimigo_ataca(alvo, "guinaven")
			_tocar(spr, "barreira")
			await _ate_frame(spr, "barreira", 6)
			_m("guinaven", "barreira", {"pos": _ponto_guinaven(spr, Vector2(-30, -50)) + Vector3(0, 0, 0.2)})   # centro do escudo do sprite
			await _ate_fim(spr, "barreira")
			await _loop(spr, "barreira_segura", 0.6)
			await _anim(spr, "barreira_fim")

# ponto do sprite da Guinaven em pixels do jogo (documento: centro da celula, pes na base; y negativo = para cima)
# ponto do sprite pelas coordenadas do pixel no quadro da folha (0,0 = canto de cima a esquerda)
func _ponto_quadro(spr: AnimatedSprite3D, px: Vector2) -> Vector3:
	var tex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	var tam := tex.get_size() if tex else Vector2(205, 205)
	var ps: float = spr.pixel_size * spr.global_transform.basis.get_scale().x
	# o offset do sprite (chefes: pes alinhados em folhas de alturas diferentes) desloca o desenho
	return spr.global_position + Vector3((px.x - tam.x * 0.5 + spr.offset.x) * ps, (tam.y * 0.5 - px.y + spr.offset.y) * ps, 0.12)

func _ponto_guinaven(spr: AnimatedSprite3D, px: Vector2) -> Vector3:
	return (spr.get_parent() as Node3D).global_position + Vector3(px.x * PX * escala, -px.y * PX * escala, 0.12)

# --------------------------------------------------------------- LUCRATIS (berserker, salta/corre)
func _lucratis(spr: AnimatedSprite3D, acao: String, alvo: int) -> void:
	var casa_pos: Vector3 = casa["lucratis"]
	var chegada := _pos_inimigo(alvo) + Vector3(70 * PX * escala, 0, 0.35)   # lamina cai no centro do alvo
	match acao:
		"ataque":   # Machadada: salto (ar 6-19, impacto 20) -> salto_volta (ar 3-19)
			_tocar(spr, "salto")
			_no_ar(spr, "salto", 6, 19, chegada, 0.6)
			await _ate_frame(spr, "salto", 20)
			_m("lucratis", "machadada", {"pos": _pos_inimigo(alvo), "alvo": alvo})
			_golpear(alvo, _dano_aleatorio(170))
			tremer(3, 10)
			_queda_final()
			await _ate_fim(spr, "salto")
			_tocar(spr, "salto_volta")
			_no_ar(spr, "salto_volta", 3, 19, casa_pos, 0.6)
			await _ate_fim(spr, "salto_volta")
		"hab1":     # Provocar: batidas no peito que aceleram, depois o grito com as runas acesas
			_tocar(spr, "hab1")
			var batida := 0
			for f_b in [4, 7, 10, 13, 16, 19, 22, 25]:
				await _ate_frame(spr, "hab1", f_b)
				_m("lucratis", "batida", {"pos": _ponto_quadro(spr, Vector2(112, 140)), "pe": (spr.get_parent() as Node3D).global_position, "n": batida})
				batida += 1
			await _ate_frame(spr, "hab1", 33)
			var vivos_pos: Array = []
			for k in _vivos():
				vivos_pos.append(_pos_inimigo(k))
			_m("lucratis", "grito", {"pos": _ponto_quadro(spr, Vector2(115, 142)), "pe": (spr.get_parent() as Node3D).global_position, "inimigos": vivos_pos})
			tremer(3, 12)
			for k in _vivos():
				_flash(_spr_inimigo(k), Color(1.6, 2.0, 2.6))
			await _ate_fim(spr, "hab1")
		"hab2":     # Retaliacao do Inverno: corre ate o alvo, ergue, golpeia, salta de volta
			await _anim(spr, "corrida_inicio")
			_tocar(spr, "corrida")
			var slot := spr.get_parent() as Node3D
			var tw := create_tween()
			tw.tween_property(slot, "global_position", chegada, 1.2)
			await tw.finished
			# carga: a camera fecha nele, a tela escurece e o frio se junta no machado
			var foco_golpe := (casa["lucratis"] as Vector3).lerp(_pos_inimigo(alvo), 0.7)
			_zoom(slot.global_position + Vector3(0, 0.55 * escala, 0), 0.55, 0.6)
			_tocar(spr, "hab2_erguer")
			await _ate_frame(spr, "hab2_erguer", 3)
			_m("lucratis", "carga", {"pos": slot.global_position, "topo": _ponto_quadro(spr, Vector2(140, 78))})
			await _ate_frame(spr, "hab2_erguer", 6)
			_m("lucratis", "erguer", {"pos": slot.global_position, "topo": _ponto_quadro(spr, Vector2(138, 78))})
			await _ate_fim(spr, "hab2_erguer")
			await get_tree().create_timer(0.35).timeout   # segura no alto: o golpe se anuncia
			_zoom(foco_golpe, 0.8, 0.12)                   # a camera abre de uma vez com o golpe
			_tocar(spr, "hab2_golpe")
			await _ate_frame(spr, "hab2_golpe", 3)
			_m("lucratis", "golpe", {"pos": _pos_inimigo(alvo), "alvo": alvo, "chao": _ponto_quadro(spr, Vector2(45, 203))})
			_golpear(alvo, _dano_aleatorio(240), false, Color(1.6, 2.2, 2.8))
			tremer(4, 12)
			_queda_final()
			_zoom_volta()
			await _ate_fim(spr, "hab2_golpe")
			_tocar(spr, "salto_volta")
			_no_ar(spr, "salto_volta", 3, 19, casa_pos, 0.6)
			await _ate_fim(spr, "salto_volta")
		"ult":      # Avalanche da Fortaleza
			# carga com a camera fechada nele; no salto ela vai para o grupo
			var slot_c := spr.get_parent() as Node3D
			_zoom(slot_c.global_position + Vector3(0, 0.55 * escala, 0), 0.66, 0.5)
			await _anim(spr, "ult_inicio")
			_m("lucratis", "ult_carga", {"pe": slot_c.global_position, "corpo": _ponto_quadro(spr, Vector2(103, 150))})
			await _loop(spr, "ult_carga", 2.0)
			# pousa na frente do grupo e mais perto da camera (mais baixo na tela), apoiado no chao
			var frente_grupo := _centro_grupo() + Vector3(2.4, 0, 0)
			var z_frente := frente_grupo.z
			for k in _vivos():
				z_frente = maxf(z_frente, _pos_inimigo(k).z)
			frente_grupo.z = z_frente - 0.6
			frente_grupo.y = (casa["lucratis"] as Vector3).y
			# salta alto ate ficar parado no ar sobre o grupo; na queda desce e aterrissa (afundado no lago)
			var slot_u := spr.get_parent() as Node3D
			var pouso := frente_grupo - Vector3(0, AFUNDA_ULT_LUCRATIS * escala, 0)
			var no_ar := frente_grupo + Vector3(0, ALTURA_ULT_LUCRATIS * escala, 0)
			_tocar(spr, "ult_salto")
			_m("lucratis", "ult_salto", {"pe": slot_u.global_position})
			_zoom(_centro_grupo(), 0.9, 0.7)
			_no_ar(spr, "ult_salto", 0, spr.sprite_frames.get_frame_count("ult_salto") - 1, no_ar, 0.2)
			await _ate_frame(spr, "ult_salto", 7)
			_m("lucratis", "ult_estrela", {"topo": _ponto_quadro(spr, Vector2(79, 29))})
			await _ate_fim(spr, "ult_salto")
			# no alto: um instante parado no ar antes de despencar
			_tocar(spr, "ult_ar")
			_m("lucratis", "ult_apice", {"pos": no_ar})
			await get_tree().create_timer(0.45).timeout
			_tocar(spr, "ult_queda")
			_m("lucratis", "ult_queda", {"no": slot_u})
			var tw_q := create_tween()
			tw_q.tween_property(slot_u, "global_position", pouso, _dur_frames(spr, "ult_queda", 0, 12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await _ate_frame(spr, "ult_queda", 13)
			_m("lucratis", "cravar", {"pos": _centro_grupo(), "chao": _ponto_quadro(spr, Vector2(68, 200)), "inimigos": _vivos().map(func(k): return _pos_inimigo(k))})
			# ele fica afundado para o lago parecer deitado; sem isto o chao 3D corta o lago em linha reta.
			# A ordem de desenho segue a distancia da camera: os inimigos (e os espinhos deles) que estao
			# atras dele ficam atras; os da frente continuam na frente do lago.
			spr.no_depth_test = true
			for k in _vivos():
				_golpear(k, _dano_aleatorio(120), false, Color(1.6, 2.2, 2.8))
			tremer(6, 24)
			await _ate_fim(spr, "ult_queda")
			await _anim(spr, "ult_grito_inicio")
			for ciclo in 4:   # espinhos sob cada inimigo a cada ciclo
				_tocar(spr, "ult_cravado")
				_m("lucratis", "espinhos", {"n": ciclo, "atraso": _dur_frames(spr, "ult_cravado", 0, 6), "inimigos": _vivos().map(func(k): return _pos_inimigo(k))})
				await get_tree().create_timer(_dur_frames(spr, "ult_cravado", 0, spr.sprite_frames.get_frame_count("ult_cravado") - 1)).timeout
				for k in _vivos():
					_golpear(k, _dano_aleatorio(90), false, Color(1.6, 2.2, 2.8))
				tremer(3, 8)
				if ciclo == 3:
					_m("lucratis", "congelar", {"inimigos": _vivos().map(func(k): return _pos_inimigo(k))})
			_queda_final()
			_mostrar_totais()
			await get_tree().create_timer(0.5).timeout   # os inimigos ficam presos no gelo um instante
			# ultimo golpe: a cena para, close no rosto dele com a frase; no estouro a borda de gelo se quebra
			_m("lucratis", "close_final", {})
			await get_tree().create_timer(2.2).timeout
			_m("lucratis", "estilhacar", {})
			await _anim(spr, "ult_grito_fim")
			_tocar(spr, "ult_fim")
			await _ate_frame(spr, "ult_fim", 8)
			_m("lucratis", "ult_fim", {})
			var herois_pos := []
			for idh in ["caesar", "guinaven", "lucratis"]:
				var sh := _spr_heroi(idh)
				if sh:
					herois_pos.append((sh.get_parent() as Node3D).global_position)
			_m("lucratis", "protecao", {"herois": herois_pos})
			_zoom_volta()
			await _ate_fim(spr, "ult_fim")
			spr.sorting_offset = 0.0
			spr.no_depth_test = false
			slot_u.global_position.y += AFUNDA_ULT_LUCRATIS * escala
			_tocar(spr, "ult_volta")
			_no_ar(spr, "ult_volta", 0, 6, casa_pos, 0.8)
			await _ate_fim(spr, "ult_volta")
		"item":
			await _item(spr, 0)
		"defesa":   # Bloqueio de Ferro -> contra-ataque
			await _inimigo_ataca(alvo, "lucratis")
			_tocar(spr, "bloqueio")
			await _ate_frame(spr, "bloqueio", 4)
			var slot_b := spr.get_parent() as Node3D
			_m("lucratis", "bloqueio", {"pos": _ponto_quadro(spr, Vector2(90, 125)), "pe": slot_b.global_position, "no": slot_b, "alvo": alvo})
			tremer(2, 6)
			await _ate_fim(spr, "bloqueio")
			_m("lucratis", "segura", {"pos": _ponto_quadro(spr, Vector2(90, 125)), "pe": slot_b.global_position})
			await _loop(spr, "bloqueio_segura", 0.4)
			_tocar(spr, "contra_ataque")
			await _ate_frame(spr, "contra_ataque", 4)
			_m("lucratis", "contra", {"pos": _pos_inimigo(alvo), "alvo": alvo})
			_golpear(alvo, _dano_aleatorio(100))
			_queda_final()
			await _ate_fim(spr, "contra_ataque")

# --------------------------------------------------------------- comuns
func _item(spr: AnimatedSprite3D, indice_heroi: int) -> void:
	await _anim(spr, "item_inicio")
	await _loop(spr, "item_beber", 1.2)
	_m(id_atual, "cura", {"pos": (spr.get_parent() as Node3D).global_position})
	hud.cura_heroi(indice_heroi, 150)
	await _anim(spr, "item_fim")

# o inimigo avanca uns 18 px, toca o ataque e volta; espera o frame de impacto
func _inimigo_ataca(k: int, _id_heroi: String) -> void:
	var spr := _spr_inimigo(k)
	if spr == null:
		return
	var slot := spr.get_parent() as Node3D
	var base := slot.global_position
	# inicio do ataque do inimigo (miniboss/chefe usam para tirar a HUD antes do golpe)
	_m(String(spr.name), "inicio", {"k": k, "spr": spr, "heroi": _id_heroi})
	var tw := create_tween()
	tw.tween_property(slot, "global_position", base + Vector3(18 * PX, 0, 0), 0.15)
	_tocar(spr, "ataque")
	var imp: int = int(spr.sprite_frames.get_meta("impacto_ataque", 4))
	await _ate_frame(spr, "ataque", imp)
	# efeito do ataque de cada inimigo: chave "<NomeDoNo>:ataque" em efeitos_batalha.gd
	var sh := _spr_heroi(_id_heroi)
	_m(String(spr.name), "ataque", {"k": k, "spr": spr, "heroi": _id_heroi,
		"alvo": sh.global_position if sh else spr.global_position + Vector3(6, 0, 0)})
	# o resto do ataque do inimigo termina sozinho e ele volta para o lugar
	_volta_inimigo(spr, slot, base)

# --------------------------------------------------------------- CHEFES (Matriarca, Rei Tritao)
# Acao de chefe: toca a animacao, avisa os efeitos no quadro de impacto (meta "impacto_<acao>" da
# folha) e aplica o resultado. Chaves em efeitos_batalha.gd: "<NomeDoNo>:inicio" e "<NomeDoNo>:<acao>".
#   alvo_unico: ataque, ferroada, teia, ...   area: chuva_cristais, maremoto   sem dano: invocar, regeneracao
const CHEFE_AREA := ["chuva_cristais", "maremoto"]
const CHEFE_ATRASO_DANO := {"maremoto": 1.1}
const CHEFE_HITS := {"maremoto": 6}   # dano em varios hits (a correnteza arrastando)
const CHEFE_HIT_INTERVALO := 0.28
const CHEFE_SEM_DANO := ["invocar", "regeneracao", "furia", "entrada"]

# o alvo pode ser um heroi da HUD ou um extra da cena (ex.: Mikalel no teste, sem card)
func _spr_alvo(id: String) -> AnimatedSprite3D:
	var s := _spr_heroi(id)
	if s:
		return s
	var raiz := get_tree().current_scene
	var n := raiz.find_child(id.capitalize().replace(" ", ""), true, false) if raiz else null
	return n as AnimatedSprite3D

func _idle_chefe(spr: AnimatedSprite3D) -> String:
	# Rei Tritao sao (depois da Libertacao): o loop e ele olhando confuso de um lado para o outro
	if _tem(spr, "confuso"):
		return "confuso"
	return "idle_furioso" if spr.get_meta("furioso", false) and _tem(spr, "idle_furioso") else "idle"

func chefe_acao(k: int, acao: String, id_heroi: String) -> void:
	if ocupado:
		return
	var spr := _spr_inimigo(k)
	if spr == null or not _tem(spr, acao):
		return
	ocupado = true
	var nome := String(spr.name)
	acao_atual = acao
	id_atual = nome
	hud._mudar_estado_painel("inimigo")
	var alvos: Array = []
	if acao in CHEFE_AREA:
		for id in ["caesar", "guinaven", "lucratis", "mikalel"]:
			if _spr_alvo(id):
				alvos.append(id)
	elif not acao in CHEFE_SEM_DANO:
		alvos = [id_heroi]
	var pes := []
	for id in alvos:
		var sa := _spr_alvo(id)
		pes.append((sa.get_parent() as Node3D).global_position if sa else Vector3(4, 0, 1))
	_m(nome, "inicio", {"k": k, "spr": spr, "heroi": id_heroi, "acao": acao})
	_tocar(spr, acao)
	var imp: int = int(spr.sprite_frames.get_meta("impacto_" + acao, spr.sprite_frames.get_frame_count(acao) / 2))
	await _ate_frame(spr, acao, imp)
	var sh := _spr_alvo(id_heroi)
	_m(nome, acao, {"k": k, "spr": spr, "heroi": id_heroi, "herois": alvos, "pes": pes,
		"alvo": (sh.get_parent() as Node3D).global_position if sh else spr.global_position + Vector3(6, 0, 0)})
	# golpes que viajam ate os herois (ex.: a onda do Maremoto): o dano espera o efeito chegar
	var atraso: float = CHEFE_ATRASO_DANO.get(acao, 0.0)
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	var hits: int = CHEFE_HITS.get(acao, 1)
	if hits > 1:
		# varios hits: a correnteza segue batendo; quem esta mais longe do chefe e pego um pouco depois
		var xmin := INF
		for p in pes:
			xmin = minf(xmin, (p as Vector3).x)
		for n in alvos.size():
			_hits_heroi(alvos[n], ((pes[n] as Vector3).x - xmin) * 0.1, hits, 90 if acao in CHEFE_AREA else 120)
	else:
		for id in alvos:
			var i: int = hud.indice_heroi(id)
			if i >= 0:
				hud.dano_heroi(i, _dano_aleatorio(90 if acao in CHEFE_AREA else 120))
			var sa := _spr_alvo(id)
			if sa and _tem(sa, "dano"):
				_dano_e_volta(sa)
	if not alvos.is_empty():
		tremer(4, 12)
	await _ate_fim(spr, acao)
	if acao == "furia":
		spr.set_meta("furioso", true)
	_tocar(spr, _idle_chefe(spr))
	_m(nome, "fim_acao", {"k": k, "spr": spr, "acao": acao})
	ocupado = false

# dano em varios hits num heroi (o total fica perto do de um golpe so)
func _hits_heroi(id: String, atraso: float, hits: int, base: int) -> void:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	var total := 0
	for h in hits:
		var i: int = hud.indice_heroi(id)
		if i >= 0:
			var v := maxi(1, _dano_aleatorio(base) / hits)
			total += v
			hud.dano_heroi(i, v)
		if h == 0:
			var sa := _spr_alvo(id)
			if sa and _tem(sa, "dano"):
				_dano_e_volta(sa)
		if h < hits - 1:
			await get_tree().create_timer(CHEFE_HIT_INTERVALO).timeout
	# o dano total sai no final, depois do ultimo hit
	await get_tree().create_timer(0.35).timeout
	var j: int = hud.indice_heroi(id)
	if j >= 0 and total > 0 and hud.has_method("mostrar_total_heroi"):
		hud.mostrar_total_heroi(j, total)

func _dano_e_volta(sa: AnimatedSprite3D) -> void:
	await _anim(sa, "dano")
	if is_instance_valid(sa):
		_tocar(sa, "idle")

# estados de chefe que nao sao golpe: fase (normal <-> furioso), break, derrota, entrada
func chefe_estado(k: int, estado: String) -> void:
	if ocupado:
		return
	var spr := _spr_inimigo(k)
	if spr == null:
		return
	ocupado = true
	var nome := String(spr.name)
	acao_atual = estado
	id_atual = nome
	_m(nome, "inicio_" + estado, {"k": k, "spr": spr})
	match estado:
		"fase2":   # passa para a fase 2: transicao, rugido de furia e idle furioso
			if _tem(spr, "normal_para_furioso"):
				await _anim(spr, "normal_para_furioso")
			if _tem(spr, "furia"):
				_tocar(spr, "furia")
				_m(nome, "furia", {"k": k, "spr": spr})
				await _ate_fim(spr, "furia")
			spr.set_meta("furioso", true)
		"fase1":
			if spr.get_meta("furioso", false) and _tem(spr, "furioso_para_normal"):
				await _anim(spr, "furioso_para_normal")
			spr.set_meta("furioso", false)
		"break":
			if _tem(spr, "break_inicio"):
				_m(nome, "break", {"k": k, "spr": spr})
				await _anim(spr, "break_inicio")
			_tocar(spr, "break")
			spr.set_meta("broken", true)
			_m(nome, "fim_" + estado, {"k": k, "spr": spr})
			ocupado = false
			return
		"derrota":
			if _tem(spr, "derrota"):
				_tocar(spr, "derrota")
				var imp: int = int(spr.sprite_frames.get_meta("impacto_derrota", 7))
				await _ate_frame(spr, "derrota", imp)
				_m(nome, "derrota", {"k": k, "spr": spr})
				await _ate_fim(spr, "derrota")
			if _tem(spr, "caido"):
				_tocar(spr, "caido")
			_m(nome, "fim_" + estado, {"k": k, "spr": spr})
			ocupado = false
			return
		"libertar":   # Rei Tritao: o pergaminho sai do peito, ele se purifica e volta ao normal (sao)
			for a in ["purificacao", "transformacao"]:
				if _tem(spr, a):
					_tocar(spr, a)
					_m(nome, a, {"k": k, "spr": spr})
					await _ate_fim(spr, a)
			var sao: SpriteFrames = load("res://assets/inimigos/tritao_rei_sao/tritao_rei_sao_frames.tres")
			if sao:
				spr.sprite_frames = sao
				var tx := sao.get_frame_texture("idle", 0)
				if tx and spr.has_meta("h_base"):
					spr.set_meta("h_base", tx.get_height())
				_m(nome, "sao", {"k": k, "spr": spr})
				# primeiro a animacao parada uma vez inteira, depois o loop olhando confuso (_idle_chefe)
				if _tocar(spr, "idle"):
					await get_tree().create_timer(_dur_frames(spr, "idle", 0, sao.get_frame_count("idle") - 1)).timeout
				if is_instance_valid(spr):
					_tocar(spr, "confuso")
			spr.set_meta("furioso", false)
		"entrada":
			if _tem(spr, "entrada"):
				_m(nome, "entrada", {"k": k, "spr": spr})
				await _anim(spr, "entrada")
	spr.set_meta("broken", false)
	_tocar(spr, _idle_chefe(spr))
	_m(nome, "fim_" + estado, {"k": k, "spr": spr})
	ocupado = false

func _volta_inimigo(spr: AnimatedSprite3D, slot: Node3D, base: Vector3) -> void:
	await _ate_fim(spr, "ataque")
	if is_instance_valid(slot):
		create_tween().tween_property(slot, "global_position", base, 0.15)
		_tocar(spr, "idle")
