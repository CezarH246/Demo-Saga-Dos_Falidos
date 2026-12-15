class_name InterfaceBatalha
extends CanvasLayer
## Interface da batalha: menu de ações, log, botão de menu, tela de
## VITÓRIA/DERROTA e os HUDs que flutuam sobre cada combatente.
##
## Este script é o "contrato" que a Batalha usa. O VISUAL fica na cena:
##   scenes/ui/batalha/interface_moderna.tscn  (estilo atual)
## Para criar o estilo clássico: duplique a cena, redesenhe à vontade,
## mantenha os nós marcados com % (BotaoAtacar, Log, TelaResultado...) e
## troque a instância "Interface" dentro de batalha.tscn.

signal acao_escolhida(acao: int)
signal nova_batalha_pedida
signal menu_pedido

const Acao = BattleManager.Acao

## Cena do HUD que flutua sobre cada combatente (troque junto com o estilo).
@export var cena_hud_ator: PackedScene

@onready var _huds: Control = %HUDsAtores
@onready var _rotulo_turno: Label = %RotuloTurno
@onready var _rotulo_dica: Label = %RotuloDica
@onready var _log: RichTextLabel = %Log
@onready var _tela_resultado: Control = %TelaResultado
@onready var _texto_resultado: Label = %TextoResultado
@onready var _botoes: Dictionary = {
	Acao.ATACAR: %BotaoAtacar,
	Acao.HABILIDADE_ESPECIAL: %BotaoHabilidade,
	Acao.SEGUNDA_HABILIDADE: %BotaoHabilidade2,
	Acao.ULTIMATE: %BotaoUltimate,
	Acao.POCAO: %BotaoPocao,
	Acao.DEFENDER: %BotaoDefender,
}


func _ready() -> void:
	for acao in _botoes:
		(_botoes[acao] as Button).pressed.connect(acao_escolhida.emit.bind(acao))
	(%BotaoNovaBatalha as Button).pressed.connect(nova_batalha_pedida.emit)
	(%BotaoMenuPrincipal as Button).pressed.connect(menu_pedido.emit)
	(%BotaoMenu as Button).pressed.connect(menu_pedido.emit)
	esconder_resultado()


# --- Menu de ações -------------------------------------------------------------

func definir_turno(texto: String) -> void:
	_rotulo_turno.text = texto


func definir_dica(texto: String) -> void:
	_rotulo_dica.text = texto


func botao(acao: int) -> Button:
	return _botoes.get(acao)


func atualizar_botao(acao: int, texto: String, habilitado: bool) -> void:
	var b := botao(acao)
	if b == null:
		return
	b.text = texto
	b.disabled = not habilitado


# --- Log ----------------------------------------------------------------------

func escrever_log(texto: String) -> void:
	_log.append_text(texto + "\n")


func limpar_log() -> void:
	_log.clear()


# --- Fim de luta --------------------------------------------------------------

func mostrar_resultado(vitoria: bool) -> void:
	_texto_resultado.text = "VITÓRIA!" if vitoria else "DERROTA"
	_texto_resultado.modulate = Color(0.5, 1.0, 0.55) if vitoria else Color(1.0, 0.4, 0.4)
	_tela_resultado.visible = true


## Texto do botão principal da tela final ("Nova batalha" ou "Voltar ao mapa").
func definir_texto_continuar(texto: String) -> void:
	(%BotaoNovaBatalha as Button).text = texto


func esconder_resultado() -> void:
	_tela_resultado.visible = false


# --- HUDs dos combatentes -----------------------------------------------------

func criar_hud(ator: AtorBatalha) -> HudAtor:
	var hud := cena_hud_ator.instantiate() as HudAtor
	_huds.add_child(hud)
	hud.vincular(ator)
	return hud
