class_name MapaExploracao
extends Node3D
## Base de um mapa de exploração HD-2D (scenes/mapas/exploracao/mapa_base.tscn).
## Equivale à parte de mapa do protótipo (mapa_jogo.py + mapa_cenas.py).
##
## Árvore:
##   MapaBase
##   ├─ Ambiente / Sol    (luz, névoa, brilho: o "clima" do mapa)
##   ├─ Camera            (CameraExploracao: segue o Cezar, desfoque miniatura)
##   ├─ Cenario
##   │  ├─ Chao, PanoDeFundo, Poeira
##   │  ├─ Arvores  (pinheiro/arvore_redonda: cenas em scenes/mapas/props)
##   │  └─ Detalhes (pedras e arbustos)
##   ├─ Limites           (paredes invisíveis nas bordas)
##   ├─ Objetos
##   │  ├─ Cezar
##   │  └─ Inimigos       (Peixe1..4 e o ReiTritao, cada um uma cena)
##   ├─ PontosDeEntrada   (Marker3D: onde o grupo aparece)
##   ├─ ZonasDeEncontro   (reservado para encontros aleatórios)
##   └─ Interface         (vinheta, avisos e a cortina das transições)
##
## Regras (iguais ao protótipo):
## - encostar num inimigo abre a batalha (3 inimigos sorteados);
## - vitória remove o inimigo do mapa; derrota/fuga o deixa ignorado até
##   o grupo se afastar dele;
## - limpos os inimigos comuns, surge o chefe (Rei Tritão).
##
## Para um mapa novo: Cena > Nova Cena Herdada a partir desta.

## Nome do Marker3D em PontosDeEntrada onde o jogador começa.
@export var ponto_inicial: String = "Inicio"
## Toca a música de exploração ao entrar.
@export var tocar_musica: bool = true

const DICA := "WASD/setas: mover  |  Encoste no inimigo para lutar  |  Esc: menu"

var _em_transicao: bool = false
var _chefe_revelado: bool = false

@onready var jogador: PersonagemExploracao = $Objetos/Cezar
@onready var no_inimigos: Node3D = $Objetos/Inimigos
@onready var camera: CameraExploracao = $Camera
@onready var _aviso: Label = %Aviso
@onready var _cortina: ColorRect = %Cortina


func _ready() -> void:
	(%Dica as Label).text = DICA
	var voltando := Encontro.voltando and Encontro.cena_retorno == scene_file_path
	if voltando:
		_restaurar_depois_da_batalha()
	else:
		var ponto := get_node_or_null("PontosDeEntrada/" + ponto_inicial) as Marker3D
		if ponto != null:
			jogador.global_position = ponto.global_position
		_avisar("")
	camera.alvo = jogador
	camera.teleportar()

	# Inimigos já vencidos não voltam; os outros avisam quando o grupo encosta.
	for inimigo in _inimigos():
		if Encontro.foi_derrotado(scene_file_path, inimigo.name):
			inimigo.queue_free()
			continue
		inimigo.jogador_encostou.connect(_ao_encostar)
		inimigo.jogador_saiu.connect(_ao_sair_de_perto)
		if inimigo.aparece_quando_mapa_limpo:
			inimigo.ativar(false)
	_verificar_chefe.call_deferred(false)

	if tocar_musica:
		AudioManager.tocar_musica_exploracao()
	# Cortina abrindo (transição de volta ao mapa).
	_cortina.color.a = 1.0 if voltando else 0.0
	if voltando:
		create_tween().tween_property(_cortina, "color:a", 0.0, 0.5)


func _restaurar_depois_da_batalha() -> void:
	Encontro.voltando = false
	jogador.position = Encontro.posicao_jogador
	jogador.direcao = Encontro.direcao_jogador
	for inimigo in _inimigos():
		if Encontro.estados_inimigos.has(inimigo.name):
			inimigo.importar_estado(Encontro.estados_inimigos[inimigo.name])
	_avisar(Encontro.mensagem)
	Encontro.mensagem = ""


## Inimigos ainda presentes no mapa.
func _inimigos() -> Array[InimigoMapa]:
	var lista: Array[InimigoMapa] = []
	for filho in no_inimigos.get_children():
		if filho is InimigoMapa and not filho.is_queued_for_deletion():
			lista.append(filho)
	return lista


## Limpos os inimigos comuns, o chefe aparece (no protótipo, a passagem
## para o Covil do Rei Tritão se abria nesse momento).
func _verificar_chefe(avisar: bool = true) -> void:
	if _chefe_revelado:
		return
	var comuns := 0
	var escondidos: Array[InimigoMapa] = []
	for inimigo in _inimigos():
		if inimigo.aparece_quando_mapa_limpo:
			escondidos.append(inimigo)
		else:
			comuns += 1
	if comuns > 0 or escondidos.is_empty():
		return
	_chefe_revelado = true
	for chefe in escondidos:
		chefe.ativar(true)
	if avisar or _aviso.text == "" or _aviso.text.begins_with("Vitória"):
		_avisar("A água estremece... O Rei Tritão surgiu!")


func _ao_encostar(inimigo: InimigoMapa) -> void:
	if _em_transicao or inimigo.name == Encontro.ignorado:
		return
	_em_transicao = true
	jogador.controlavel = false
	Encontro.iniciar(scene_file_path, inimigo, jogador, _inimigos())
	# Cortina fechando e, depois, a batalha.
	var tween := create_tween()
	tween.tween_property(_cortina, "color:a", 1.0, 0.4)
	tween.finished.connect(func() -> void:
		get_tree().change_scene_to_file(GameSettings.cena_batalha()))


## O grupo se afastou do inimigo ignorado: ele volta a poder lutar.
func _ao_sair_de_perto(inimigo: InimigoMapa) -> void:
	if inimigo.name == Encontro.ignorado:
		Encontro.ignorado = ""


func _avisar(texto: String) -> void:
	_aviso.text = texto
	_aviso.visible = texto != ""


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file(GameSettings.CENA_MENU)
