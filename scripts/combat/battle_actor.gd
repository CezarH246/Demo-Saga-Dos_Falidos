class_name BattleActor
extends Node2D
## Um combatente na tela de batalha: sprite animado (ou retangulo colorido se
## ainda nao ha arte), HUD compacto acima da cabeca e contorno de selecao.
## A origem do no e o CENTRO DO CORPO; os pes ficam altura/2 abaixo dela.
## So desenha: quem decide quando tocar cada animacao e a cena de batalha.

const COR_SELECAO_HEROI := Color(1.0, 0.9, 0.3)
const COR_SELECAO_ALVO := Color(1.0, 0.35, 0.25)
const LARGURA_HUD := 112.0


## Barra simples (fundo escuro + preenchimento), com tamanho exato.
class Barra:
	extends Control
	var cor: Color = Color.WHITE
	var max_value: float = 1.0
	var value: float = 0.0

	func ajustar(valor: float, maximo: float) -> void:
		if valor != value or maximo != max_value:
			value = valor
			max_value = maximo
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.07, 0.9))
		var proporcao := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * proporcao, size.y)), cor)


var dados: Combatant
var eh_heroi: bool = false
## Altura do corpo na tela (pixels do campo 1280x720).
var altura: float = 125.0
var escala_sprite: float = 1.0
var pos_base: Vector2 = Vector2.ZERO
## Valores mostrados na barra: so mudam quando a animacao "acerta".
var hp_visual: int = 0
var pa_visual: int = 0
## O nivel so muda na tela quando a animacao do golpe final termina.
var nivel_visual: int = 1
var vivo_visual: bool = true
## True enquanto uma animacao de acao esta rodando (o idle fica quieto).
var ocupado: bool = false
var selecionado: bool = false:
	set(valor):
		if valor != selecionado:
			selecionado = valor
			queue_redraw()
var cor_selecao: Color = COR_SELECAO_HEROI:
	set(valor):
		if valor != cor_selecao:
			cor_selecao = valor
			queue_redraw()
var botao_alvo: Button
var sprite: AnimatedSprite2D

var _frames: SpriteFrames
var _desl_pes: float = 30.0
var _placeholder: ColorRect
var _nome: Label
var _hp_barra: Barra
var _hp_texto: Label
var _atb_barra: Barra
var _pa_barra: Barra
var _extra: Label
var _anim_atual: StringName = &""
var _tween_modulo: Tween


func configurar(p_dados: Combatant, altura_corpo: float, frames: SpriteFrames, altura_arte: float, deslocamento_pes: float, cor: Color) -> void:
	dados = p_dados
	eh_heroi = p_dados is Hero
	altura = altura_corpo
	_frames = frames
	_desl_pes = deslocamento_pes
	hp_visual = p_dados.hp
	if eh_heroi:
		pa_visual = (p_dados as Hero).pa
		nivel_visual = (p_dados as Hero).nivel

	_criar_visual(frames, altura_arte, cor)
	_construir_hud()
	if not eh_heroi:
		botao_alvo = Button.new()
		botao_alvo.flat = true
		botao_alvo.focus_mode = Control.FOCUS_NONE
		botao_alvo.size = Vector2(150.0, altura + 10.0)
		botao_alvo.position = Vector2(-75.0, -altura / 2.0 - 5.0)
		botao_alvo.disabled = true
		add_child(botao_alvo)


## Cria o corpo visual. A versao 3D (BattleActor3D) troca so esta parte.
func _criar_visual(frames: SpriteFrames, altura_arte: float, cor: Color) -> void:
	if frames != null and frames.has_animation(&"idle") and altura_arte > 0.0:
		escala_sprite = altura / altura_arte
		sprite = AnimatedSprite2D.new()
		sprite.sprite_frames = frames
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
		tocar(&"idle")
	else:
		_placeholder = ColorRect.new()
		_placeholder.color = cor
		_placeholder.size = Vector2(altura * 0.6, altura)
		_placeholder.position = -_placeholder.size / 2.0
		_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_placeholder)


## Posicao no campo de batalha, em pixels do campo 1280x720 (centro do corpo).
## A cena so fala nesta posicao; quem desenha decide onde isso cai na tela.
var pos: Vector2 = Vector2.ZERO:
	set(valor):
		pos = valor
		_aplicar_pos()


func _aplicar_pos() -> void:
	position = pos


func _esta_tocando() -> bool:
	return sprite != null and sprite.is_playing()


func _construir_hud() -> void:
	var topo := -altura / 2.0 - (50.0 if eh_heroi else 40.0)
	var x := -LARGURA_HUD / 2.0
	_nome = _nova_etiqueta(Vector2(x, topo), 14)
	_hp_barra = _nova_barra(Vector2(x, topo + 20.0), Vector2(LARGURA_HUD, 11.0), Color(0.82, 0.2, 0.2))
	_hp_texto = _nova_etiqueta(Vector2(x + 3.0, topo + 17.0), 10)
	_atb_barra = _nova_barra(Vector2(x, topo + 33.0), Vector2(LARGURA_HUD, 6.0), Color(0.95, 0.8, 0.2))
	if eh_heroi:
		_pa_barra = _nova_barra(Vector2(x, topo + 41.0), Vector2(LARGURA_HUD, 6.0), Color(0.25, 0.5, 0.95))
		_extra = _nova_etiqueta(Vector2(x, topo + 46.0), 10)
	else:
		_extra = _nova_etiqueta(Vector2(x, topo + 38.0), 10)


func _nova_barra(posicao: Vector2, tamanho: Vector2, cor: Color) -> Barra:
	var barra := Barra.new()
	barra.position = posicao
	barra.size = tamanho
	barra.cor = cor
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(barra)
	return barra


func _nova_etiqueta(posicao: Vector2, tamanho_fonte: int) -> Label:
	var rotulo := Label.new()
	rotulo.position = posicao
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rotulo.add_theme_font_size_override("font_size", tamanho_fonte)
	rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
	rotulo.add_theme_constant_override("outline_size", 4)
	add_child(rotulo)
	return rotulo


func _draw() -> void:
	if selecionado:
		var retangulo := Rect2(Vector2(-LARGURA_HUD / 2.0 - 4.0, -altura / 2.0 - 4.0), Vector2(LARGURA_HUD + 8.0, altura + 8.0))
		draw_rect(retangulo, cor_selecao, false, 3.0)


# ----------------------------------------------------------------------------
# Animacao
# ----------------------------------------------------------------------------

## Duracao (em segundos de animacao, sem acelerar) de uma animacao do SpriteFrames.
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
	return _frames != null and _frames.has_animation(anim)


func duracao(anim: StringName) -> float:
	return duracao_anim(_frames, anim)


## Toca uma animacao. Animacoes "_px" ja vem no tamanho final (escala 1, centradas
## no corpo); as demais usam a escala do personagem e ficam com os pes no chao.
func tocar(anim: StringName, velocidade: float = 1.0) -> bool:
	if sprite == null or not tem_anim(anim):
		return false
	if String(anim).ends_with("_px"):
		sprite.scale = Vector2.ONE
		sprite.position = Vector2.ZERO
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		sprite.scale = Vector2(escala_sprite, escala_sprite)
		sprite.position = Vector2(0.0, altura / 2.0 - _desl_pes * escala_sprite)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.speed_scale = velocidade
	_anim_atual = anim
	sprite.play(anim)
	return true


## Volta para a pose parada (ou a pose de ultimate pronta, se o heroi tiver).
func idle(velocidade: float = 1.0) -> void:
	var anim := &"idle"
	if eh_heroi and (dados as Hero).ultimate_disponivel() and tem_anim(&"ultimate_pronta"):
		anim = &"ultimate_pronta"
	if _anim_atual != anim or not _esta_tocando():
		tocar(anim, velocidade)


func piscar() -> void:
	var alvo: CanvasItem = _placeholder
	if sprite != null:
		alvo = sprite
	if alvo == null:
		return
	if _tween_modulo != null and _tween_modulo.is_valid():
		_tween_modulo.kill()
	alvo.modulate = Color(3.0, 3.0, 3.0)
	_tween_modulo = create_tween()
	_tween_modulo.tween_property(alvo, "modulate", Color.WHITE, 0.3)


func morrer(instantaneo: bool = false) -> void:
	vivo_visual = false
	if instantaneo:
		modulate = Color(1, 1, 1, 0.3)
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1, 1, 1, 0.3), 0.5)


func reviver() -> void:
	vivo_visual = true
	modulate = Color.WHITE


# ----------------------------------------------------------------------------
# HUD
# ----------------------------------------------------------------------------

func atualizar_hud() -> void:
	var c := dados
	_hp_barra.ajustar(hp_visual, c.hp_max)
	_hp_texto.text = "%d/%d" % [hp_visual, c.hp_max]
	_atb_barra.ajustar(c.atb, c.atb_max)
	var nome := c.nome
	if eh_heroi:
		var h := dados as Hero
		nome = "%s Lv.%d" % [h.nome, nivel_visual]
		_pa_barra.ajustar(pa_visual, h.pa_max)
		_extra.text = "PA %d   Poções %d" % [pa_visual, h.pocoes]
	else:
		_extra.text = "ATQ %d  DEF %d" % [c.ataque, c.defesa_total()]
	if c.defesa_bonus > 0:
		nome += " [DEF]"
	_nome.text = nome
