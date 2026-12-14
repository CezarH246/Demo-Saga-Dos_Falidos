class_name BattleActor3D
extends BattleActor
## Versao HD-2D de um combatente: o sprite 2D vira um billboard (AnimatedSprite3D)
## de pe no chao de um mundo 3D. Este no (Node2D) continua sendo o HUD: a cena
## projeta a posicao do corpo na tela e este no desenha nome, barras e selecao
## ali. Toda a API (tocar, idle, piscar, morrer, pos...) e a do BattleActor 2D,
## entao a fila de apresentacao da cena nao percebe a diferenca.

## Quantas unidades do mundo vale 1 pixel do campo 1280x720.
const ESCALA_MUNDO := 0.0105
## Idem para a posicao lateral (eixo X) e para a profundidade (eixo Z): pixels
## de "x" e "y" do campo viram distancia no chao.
const ESCALA_LATERAL := 0.0082
const ESCALA_PROFUNDIDADE := 0.014
const CENTRO_X := 640.0
const CENTRO_Y := 330.0

## O corpo no mundo 3D (AnimatedSprite3D, ou um quadrado colorido sem arte).
var corpo: Node3D
var sprite3d: AnimatedSprite3D
var sombra: MeshInstance3D

var _y_corpo: float = 0.0
var _tween_corpo: Tween


## Ponto do chao que corresponde a uma posicao do campo 2D.
static func ponto_no_chao(p: Vector2) -> Vector3:
	return Vector3((p.x - CENTRO_X) * ESCALA_LATERAL, 0.0, (p.y - CENTRO_Y) * ESCALA_PROFUNDIDADE)


## Centro do corpo no mundo (onde nascem os efeitos).
func centro_no_mundo() -> Vector3:
	return ponto_no_chao(pos) + Vector3(0.0, altura * ESCALA_MUNDO * 0.5, 0.0)


func _criar_visual(frames: SpriteFrames, altura_arte: float, cor: Color) -> void:
	if frames != null and frames.has_animation(&"idle") and altura_arte > 0.0:
		escala_sprite = altura / altura_arte
		sprite3d = AnimatedSprite3D.new()
		sprite3d.sprite_frames = frames
		sprite3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite3d.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sprite3d.shaded = true
		sprite3d.double_sided = true
		sprite3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		corpo = sprite3d
		tocar(&"idle")
	else:
		# Sem arte: um quadrado colorido em pe, como na Etapa 3.
		var malha := MeshInstance3D.new()
		var quadro := QuadMesh.new()
		quadro.size = Vector2(altura * 0.6, altura) * ESCALA_MUNDO
		malha.mesh = quadro
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cor
		malha.material_override = mat
		malha.position.y = altura * ESCALA_MUNDO * 0.5
		corpo = malha
		_y_corpo = malha.position.y
	_criar_sombra()


func _criar_sombra() -> void:
	sombra = MeshInstance3D.new()
	var plano := QuadMesh.new()
	plano.orientation = PlaneMesh.FACE_Y
	plano.size = Vector2(1.0, 0.6) * maxf(altura * ESCALA_MUNDO * 0.8, 0.6)
	sombra.mesh = plano
	var degrade := Gradient.new()
	degrade.set_color(0, Color(0, 0, 0, 0.75))
	degrade.set_color(1, Color(0, 0, 0, 0.0))
	var textura := GradientTexture2D.new()
	textura.gradient = degrade
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 64
	textura.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = textura
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sombra.material_override = mat
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _aplicar_pos() -> void:
	if corpo == null:
		return
	var chao := ponto_no_chao(pos)
	corpo.position = Vector3(chao.x, _y_corpo, chao.z)
	if sombra != null:
		sombra.position = Vector3(chao.x, 0.02, chao.z)


func _esta_tocando() -> bool:
	return sprite3d != null and sprite3d.is_playing()


## Animacoes "_px" ja vem no tamanho final e centradas no corpo; as outras usam
## a escala do personagem e ficam com os pes no chao.
func tocar(anim: StringName, velocidade: float = 1.0) -> bool:
	if sprite3d == null or not tem_anim(anim):
		return false
	if String(anim).ends_with("_px"):
		sprite3d.pixel_size = ESCALA_MUNDO
		_y_corpo = altura * ESCALA_MUNDO * 0.5
	else:
		sprite3d.pixel_size = ESCALA_MUNDO * escala_sprite
		_y_corpo = _desl_pes * escala_sprite * ESCALA_MUNDO
	sprite3d.speed_scale = velocidade
	_anim_atual = anim
	sprite3d.play(anim)
	_aplicar_pos()
	return true


func piscar() -> void:
	if corpo == null:
		return
	if sprite3d == null:
		return
	if _tween_corpo != null and _tween_corpo.is_valid():
		_tween_corpo.kill()
	sprite3d.modulate = Color(3.0, 3.0, 3.0)
	_tween_corpo = create_tween()
	_tween_corpo.tween_property(sprite3d, "modulate", Color.WHITE, 0.3)


func morrer(instantaneo: bool = false) -> void:
	super.morrer(instantaneo)
	if sprite3d == null:
		return
	if instantaneo:
		sprite3d.modulate = Color(1, 1, 1, 0.3)
		sombra.visible = false
		return
	var tween := create_tween()
	tween.tween_property(sprite3d, "modulate", Color(1, 1, 1, 0.3), 0.5)
	tween.finished.connect(func() -> void: sombra.visible = false)


func reviver() -> void:
	super.reviver()
	if sprite3d != null:
		sprite3d.modulate = Color.WHITE
	if sombra != null:
		sombra.visible = true


## Poe o HUD (este no 2D) no lugar certo da tela, com o tamanho que o corpo tem
## la, de acordo com a camera.
func projetar_hud(camera: Camera3D) -> void:
	var centro := centro_no_mundo()
	if camera.is_position_behind(centro):
		visible = false
		return
	visible = true
	var tela := camera.unproject_position(centro)
	var acima := camera.unproject_position(centro + Vector3.UP)
	var pixels_por_unidade := absf(tela.y - acima.y)
	position = tela
	var fator := clampf(ESCALA_MUNDO * pixels_por_unidade, 0.7, 1.3)
	scale = Vector2(fator, fator)


func _exit_tree() -> void:
	if corpo != null and is_instance_valid(corpo):
		corpo.queue_free()
	if sombra != null and is_instance_valid(sombra):
		sombra.queue_free()
