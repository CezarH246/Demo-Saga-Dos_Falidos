class_name HudAtor
extends Control
## HUD que flutua sobre um combatente: nome, barras de HP/ATB/PA, contorno de
## seleção e (nos inimigos) a área de clique para escolher o alvo.
## A cena (scenes/ui/batalha/hud_ator.tscn) define o visual; este script só
## preenche os valores e acompanha o ator na tela, a partir da câmera 3D.
## Para um estilo diferente (ex.: clássico), crie outra cena com os mesmos
## nós marcados com % e aponte a interface para ela.

signal alvo_clicado

const LARGURA := 112.0

var ator: AtorBatalha
var _estilo_contorno: StyleBoxFlat

@onready var contorno: Panel = %Contorno
@onready var botao_alvo: Button = %BotaoAlvo
@onready var info: VBoxContainer = %Info
@onready var nome: Label = %Nome
@onready var barra_hp: ProgressBar = %BarraHP
@onready var texto_hp: Label = %TextoHP
@onready var barra_atb: ProgressBar = %BarraATB
@onready var barra_pa: ProgressBar = %BarraPA
@onready var extra: Label = %Extra


func _ready() -> void:
	botao_alvo.pressed.connect(alvo_clicado.emit)
	# Cada HUD precisa do próprio contorno (a cor muda por ator).
	var base := contorno.get_theme_stylebox(&"panel") as StyleBoxFlat
	_estilo_contorno = base.duplicate() if base != null else StyleBoxFlat.new()
	contorno.add_theme_stylebox_override(&"panel", _estilo_contorno)


## Liga este HUD a um ator e ajusta as partes ao tamanho do corpo.
func vincular(p_ator: AtorBatalha) -> void:
	ator = p_ator
	barra_pa.visible = ator.eh_heroi
	botao_alvo.visible = not ator.eh_heroi
	botao_alvo.disabled = true
	var h := ator.altura
	contorno.position = Vector2(-LARGURA / 2.0 - 4.0, -h / 2.0 - 4.0)
	contorno.size = Vector2(LARGURA + 8.0, h + 8.0)
	botao_alvo.position = Vector2(-75.0, -h / 2.0 - 5.0)
	botao_alvo.size = Vector2(150.0, h + 10.0)


## Chamado todo quadro pela batalha: posiciona na tela e atualiza os valores.
func atualizar(camera: Camera3D, alvo_possivel: bool) -> void:
	if ator == null or not is_instance_valid(ator) or camera == null:
		return
	var centro := ator.centro_no_mundo()
	if not ator.visible or camera.is_position_behind(centro):
		visible = false
		return
	visible = true
	position = camera.unproject_position(centro)
	var acima := camera.unproject_position(centro + Vector3.UP)
	var fator := clampf(AtorBatalha.ESCALA_MUNDO * absf(position.y - acima.y), 0.7, 1.3)
	scale = Vector2(fator, fator)
	modulate.a = 1.0 if ator.vivo_visual else 0.3

	contorno.visible = ator.selecionado
	_estilo_contorno.border_color = ator.cor_selecao
	botao_alvo.disabled = not alvo_possivel

	var c := ator.dados
	if c == null:
		return
	barra_hp.max_value = c.hp_max
	barra_hp.value = ator.hp_visual
	texto_hp.text = "%d/%d" % [ator.hp_visual, c.hp_max]
	barra_atb.max_value = c.atb_max
	barra_atb.value = c.atb
	var texto_nome := c.nome
	if ator.eh_heroi:
		var h := c as Hero
		texto_nome = "%s Lv.%d" % [h.nome, ator.nivel_visual]
		barra_pa.max_value = h.pa_max
		barra_pa.value = ator.pa_visual
		extra.text = "PA %d   Poções %d" % [ator.pa_visual, h.pocoes]
	else:
		extra.text = "ATQ %d  DEF %d" % [c.ataque, c.defesa_total()]
	if c.defesa_bonus > 0:
		texto_nome += " [DEF]"
	nome.text = texto_nome
	# O bloco de informações fica logo acima da cabeça.
	info.position = Vector2(-LARGURA / 2.0, -ator.altura / 2.0 - info.get_combined_minimum_size().y - 4.0)
