extends CharacterBody3D
## Heroi controlado na exploracao: anda em 8 direcoes relativas a camera,
## troca a animacao (andar_N / idle_N) pela direcao, com N na ordem da folha
## do PixelLab: 0 S, 1 SW, 2 W, 3 NW, 4 N, 5 NE, 6 E, 7 SE.
## Controles: W A S D (ou setas) para andar, Shift para correr (animacao correr_N).

@export var velocidade := 4.2
@export var velocidade_correr := 7.0
@export var aceleracao := 18.0
@export var gravidade := 20.0
@export var espera_assinatura := 20.0  # segundos sem input ate tocar a animacao de assinatura
## parede invisivel em toda beirada: nao deixa o heroi andar para onde o chao some ou cai mais que isto
@export var queda_maxima := 0.75
@export var olhar_a_frente := 0.45

@onready var _sprite: AnimatedSprite3D = $Sprite
var _direcao := 0
var _correndo := false
var _parado_ha := 0.0
var _em_assinatura := false
var _ultimo_seguro := Vector3.ZERO

func _ready() -> void:
	_sprite.animation_finished.connect(_fim_animacao)
	_ultimo_seguro = global_position

func _input(evento: InputEvent) -> void:
	# qualquer tecla, clique ou botao zera a contagem da assinatura e interrompe a pose
	if evento is InputEventKey or evento is InputEventMouseButton or evento is InputEventJoypadButton:
		_parado_ha = 0.0
		_em_assinatura = false

func _physics_process(delta: float) -> void:
	var entrada := _ler_entrada()
	var cam := get_viewport().get_camera_3d()
	var mov := Vector3(entrada.x, 0.0, entrada.y)
	if cam and mov.length() > 0.0:
		# alinha o "para cima" do controle com a frente da camera
		var giro := cam.global_rotation.y
		mov = mov.rotated(Vector3.UP, giro)
	_correndo = Input.is_physical_key_pressed(KEY_SHIFT)
	var alvo_vel: float = velocidade_correr if _correndo else velocidade
	var alvo: Vector3 = mov.normalized() * alvo_vel * minf(entrada.length(), 1.0)
	velocity.x = move_toward(velocity.x, alvo.x, aceleracao * delta)
	velocity.z = move_toward(velocity.z, alvo.z, aceleracao * delta)
	if not is_on_floor():
		velocity.y -= gravidade * delta
	else:
		velocity.y = -0.1
		_segurar_na_beirada()
	move_and_slide()
	if is_on_floor():
		_ultimo_seguro = global_position
	elif global_position.y < _ultimo_seguro.y - 2.5:
		# rede de seguranca: se mesmo assim cair, volta ao ultimo ponto firme
		global_position = _ultimo_seguro
		velocity = Vector3.ZERO
	# a vegetacao (shader card_vento) le esta posicao para se curvar quando o heroi passa
	RenderingServer.global_shader_parameter_set("posicao_jogador", global_position)
	# assinatura: depois de um tempo sem nenhum input, o heroi faz a pose dele
	if entrada.length() > 0.05 or _correndo:
		_parado_ha = 0.0
		_em_assinatura = false
	else:
		_parado_ha += delta
		if not _em_assinatura and _parado_ha >= espera_assinatura and _sprite.sprite_frames.has_animation("assinatura"):
			_em_assinatura = true
			_sprite.speed_scale = 1.0
			_sprite.play("assinatura")
	if not _em_assinatura:
		_animar(entrada, cam)

# corta o passo (por eixo, para deslizar ao longo da beirada) quando a frente nao tem chao firme
func _segurar_na_beirada() -> void:
	var vx := Vector3(velocity.x, 0, 0)
	var vz := Vector3(0, 0, velocity.z)
	if vx.length() > 0.01 and not _tem_chao(global_position + vx.normalized() * olhar_a_frente):
		velocity.x = 0.0
	if vz.length() > 0.01 and not _tem_chao(global_position + vz.normalized() * olhar_a_frente):
		velocity.z = 0.0
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() > 0.01 and not _tem_chao(global_position + v.normalized() * olhar_a_frente):
		velocity.x = 0.0
		velocity.z = 0.0

func _tem_chao(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.DOWN * queda_maxima, collision_mask, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _animar(entrada: Vector2, cam: Camera3D) -> void:
	var plano := Vector2(velocity.x, velocity.z)
	if plano.length() > 0.3:
		# direcao na tela: desfaz o giro da camera
		var v := Vector3(velocity.x, 0, velocity.z)
		if cam:
			v = v.rotated(Vector3.UP, -cam.global_rotation.y)
		var ang := atan2(-v.x, v.z)  # 0 = para baixo na tela (S), PI/2 = esquerda (W)
		_direcao = int(round(ang / (PI / 4.0))) % 8
		if _direcao < 0:
			_direcao += 8
		if _correndo and plano.length() > velocidade + 0.3:
			_tocar("correr_%d" % _direcao, plano.length() / velocidade_correr)
		else:
			_tocar("andar_%d" % _direcao, plano.length() / velocidade)
	else:
		_tocar("idle_%d" % _direcao, 1.0)

func _tocar(anim: String, escala: float) -> void:
	if _sprite.animation != anim:
		_sprite.play(anim)
	_sprite.speed_scale = clamp(escala, 0.6, 1.8)

func _ler_entrada() -> Vector2:
	var e := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): e.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): e.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): e.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): e.y += 1.0
	# controle (analogico esquerdo) tambem funciona
	var j := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if j.length() > 0.25: e = j
	return e.limit_length(1.0)

func _fim_animacao() -> void:
	if _em_assinatura:
		# volta ao idle olhando para onde a assinatura terminou (sudoeste) e recomeca a contagem
		_em_assinatura = false
		_parado_ha = 0.0
		_direcao = 1
		_tocar("idle_1", 1.0)
