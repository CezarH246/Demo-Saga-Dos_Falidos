class_name MapaExploracao
extends Node3D
## Base de um mapa de exploração HD-2D (scenes/mapas/exploracao/mapa_base.tscn).
## O mapa base é o COVIL DO REI TRITÃO: lajes de pedra com um anel de runas
## aceso, pilares, estalagmites, cristais, corais e tochas de chama azul —
## a mesma linguagem visual da arte em assets/mapas_animados/mapa_covil_tritão.
## Para um cenário novo (floresta, docas...), troque o chão, o pano de fundo e
## as cenas de props em Cenario, mantendo o resto.
##
## Equivale à parte de mapa do protótipo (mapa_jogo.py + mapa_cenas.py).
##
## Árvore:
##   MapaBase
##   ├─ Ambiente / Sol / LuzDasRunas  (o "clima" do covil)
##   ├─ Camera            (CameraExploracao: segue o Cezar, desfoque miniatura)
##   ├─ Cenario
##   │  ├─ Chao, PanoDeFundo, Poeira
##   │  ├─ Pilares  (pilar_de_pedra/estalagmite/cristal: as paredes do covil)
##   │  ├─ Detalhes (pedras, corais e cristais soltos)
##   │  └─ Tochas   (tochas de chama azul, com luz própria)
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
## Cor do clarão da transição para a batalha (o "swirl" de Final Fantasy).
const COR_TRANSICAO := Color(0.45, 0.95, 0.98)
## Campo de visão da câmera andando pelo mapa.
const FOV_EXPLORACAO := 30.0
## Campo de visão no auge do zoom, ao entrar na batalha.
const FOV_BATALHA := 15.0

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
	# Cortina abrindo (transição de volta ao mapa) e a câmera retomando o zoom.
	_cortina.color = Color(0.0, 0.0, 0.0, 1.0) if voltando else Color(0.0, 0.0, 0.0, 0.0)
	if voltando:
		create_tween().tween_property(_cortina, "color:a", 0.0, 0.5)
		camera.fov = FOV_BATALHA
		create_tween().tween_property(camera, "fov", FOV_EXPLORACAO, 0.55) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	_transicao_para_batalha()


## Transição exploração -> batalha no estilo Final Fantasy: a câmera dá um zoom,
## um clarão azul toma a conta e só então a cena da luta entra. Assim as duas
## partes do jogo (exploração e batalha) ficam ligadas por uma passagem visível.
func _transicao_para_batalha() -> void:
	var zoom := create_tween()
	zoom.tween_property(camera, "fov", FOV_BATALHA, 0.44) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var clarao := create_tween()
	clarao.tween_property(_cortina, "color", COR_TRANSICAO, 0.12)
	clarao.tween_property(_cortina, "color", Color(0.0, 0.0, 0.0, 1.0), 0.32)
	clarao.finished.connect(_ir_para_batalha)


func _ir_para_batalha() -> void:
	get_tree().change_scene_to_file(GameSettings.cena_batalha())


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
