@tool
class_name AtorBatalha
extends Node3D
## Classe BASE de todo combatente no palco HD-2D (heróis e inimigos).
##
## A origem deste nó é o PONTO NO CHÃO onde o personagem pisa.
## Filhos (vêm de scenes/personagens/base/ator_base.tscn):
##   Corpo  (AnimatedSprite3D) - o sprite em pé, sempre virado para a câmera
##   Sombra (MeshInstance3D)   - a sombra redonda no chão
##
## Este script só DESENHA e ANIMA. Quem decide quando tocar cada animação é a
## Batalha (scripts/batalha/batalha.gd). As subclasses AtorHeroi e AtorInimigo
## dizem de onde vem a ficha (HeroData ou EnemyData).

## Quantas unidades do mundo 3D vale 1 pixel de referência (campo 1280x720).
const ESCALA_MUNDO := 0.0105
## Idem, para distâncias laterais (eixo X) no chão.
const ESCALA_LATERAL := 0.0082
const COR_SELECAO_HEROI := Color(1.0, 0.9, 0.3)
const COR_SELECAO_ALVO := Color(1.0, 0.35, 0.25)

## O combatente da lógica (Hero ou Enemy) que este ator mostra. Só existe em jogo.
var dados: Combatant
var eh_heroi: bool = false
## Altura do corpo em pixels de referência (125 = escala 1.0).
var altura: float = 125.0
var escala_sprite: float = 1.0
## Onde o ator fica parado (volta para cá depois de cada ação).
var pos_base: Vector3 = Vector3.ZERO
## Valores mostrados no HUD: só mudam quando a animação "acerta".
var hp_visual: int = 0
var pa_visual: int = 0
var nivel_visual: int = 1
var vivo_visual: bool = true
## True enquanto uma animação de ação está rodando (o idle fica quieto).
var ocupado: bool = false
var selecionado: bool = false
var cor_selecao: Color = COR_SELECAO_HEROI
## HUD que flutua sobre este ator (criado pela interface da batalha).
var hud: HudAtor

var _desl_pes: float = 30.0
var _anim_atual: StringName = &""
var _tween_corpo: Tween

@onready var corpo: AnimatedSprite3D = $Corpo
@onready var sombra: MeshInstance3D = $Sombra


func _ready() -> void:
	aplicar_ficha()


func _exit_tree() -> void:
	if hud != null and is_instance_valid(hud):
		hud.queue_free()


# ----------------------------------------------------------------------------
# Ficha (dados visuais)
# ----------------------------------------------------------------------------

## Ficha com sprites e tamanho (HeroData ou EnemyData). Cada subclasse devolve a sua.
func ficha_visual() -> Resource:
	return null


## Lê a ficha e ajusta sprite, tamanho e sombra. Roda no editor também.
func aplicar_ficha() -> void:
	var ficha := ficha_visual()
	if ficha == null or corpo == null:
		return
	var regras := BattleFactory.carregar_regras()
	var altura_base := regras.altura_corpo_base if regras != null else 125.0
	altura = altura_base * float(ficha.get("escala"))
	_desl_pes = float(ficha.get("deslocamento_pes"))
	var altura_arte := float(ficha.get("altura_corpo_sprite"))
	escala_sprite = altura / altura_arte if altura_arte > 0.0 else 1.0
	corpo.sprite_frames = ficha.get("sprite_frames")
	var tamanho_sombra := maxf(altura_mundo() * 0.8, 0.6)
	sombra.scale = Vector3(tamanho_sombra, 1.0, tamanho_sombra)
	_anim_atual = &""
	tocar(&"idle")


## Liga este ator a um combatente da lógica e zera o estado visual.
func configurar(combatente: Combatant) -> void:
	dados = combatente
	eh_heroi = combatente is Hero
	hp_visual = combatente.hp
	if eh_heroi:
		pa_visual = (combatente as Hero).pa
		nivel_visual = (combatente as Hero).nivel
	ocupado = false
	selecionado = false
	visible = true
	reviver()
	idle()


## Altura do corpo em unidades do mundo 3D.
func altura_mundo() -> float:
	return altura * ESCALA_MUNDO


## Centro do corpo no mundo (onde nascem efeitos e o HUD).
func centro_no_mundo() -> Vector3:
	return global_position + Vector3(0.0, altura_mundo() * 0.5, 0.0)


# ----------------------------------------------------------------------------
# Animação
# ----------------------------------------------------------------------------

## Duração (em segundos, sem acelerar) de uma animação de um SpriteFrames.
static func duracao_anim(frames: SpriteFrames, anim: StringName) -> float:
	if frames == null or not frames.has_animation(anim):
		return 0.0
	var velocidade := frames.get_animation_speed(anim)
	if velocidade <= 0.0:
		return 0.0
	var total := 0.0
	for i in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / velocidade


func tem_anim(anim: StringName) -> bool:
	return corpo != null and corpo.sprite_frames != null and corpo.sprite_frames.has_animation(anim)


func duracao(anim: StringName) -> float:
	return duracao_anim(corpo.sprite_frames if corpo != null else null, anim)


## Toca uma animação. As "_px" já vêm no tamanho final (centradas no corpo);
## as demais usam a escala do personagem e ficam com os pés no chão.
func tocar(anim: StringName, velocidade: float = 1.0) -> bool:
	if not tem_anim(anim):
		return false
	if String(anim).ends_with("_px"):
		corpo.pixel_size = ESCALA_MUNDO
		corpo.position = Vector3(0.0, altura_mundo() * 0.5, 0.0)
	else:
		corpo.pixel_size = ESCALA_MUNDO * escala_sprite
		corpo.position = Vector3(0.0, _desl_pes * escala_sprite * ESCALA_MUNDO, 0.0)
	corpo.speed_scale = velocidade
	_anim_atual = anim
	corpo.play(anim)
	return true


## Animação de "parado". O herói troca pela pose de ultimate pronta.
func anim_parado() -> StringName:
	return &"idle"


## Volta para a pose parada (só troca se precisar).
func idle(velocidade: float = 1.0) -> void:
	var anim := anim_parado()
	if _anim_atual != anim or not corpo.is_playing():
		tocar(anim, velocidade)


## Clarão branco rápido (levou golpe / usou item).
func piscar() -> void:
	if _tween_corpo != null and _tween_corpo.is_valid():
		_tween_corpo.kill()
	corpo.modulate = Color(3.0, 3.0, 3.0)
	_tween_corpo = create_tween()
	_tween_corpo.tween_property(corpo, "modulate", Color.WHITE, 0.3)


func morrer(instantaneo: bool = false) -> void:
	vivo_visual = false
	if instantaneo:
		corpo.modulate = Color(1, 1, 1, 0.3)
		sombra.visible = false
		return
	var tween := create_tween()
	tween.tween_property(corpo, "modulate", Color(1, 1, 1, 0.3), 0.5)
	tween.finished.connect(func() -> void: sombra.visible = false)


func reviver() -> void:
	vivo_visual = true
	corpo.modulate = Color.WHITE
	sombra.visible = true
