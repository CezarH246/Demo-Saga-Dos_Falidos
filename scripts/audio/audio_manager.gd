extends Node
## Autoload "AudioManager": trilha sonora do jogo (equivale ao Musicas.py).
## Toda musica passa por tocar(): assim da para ligar/desligar a trilha
## (opcao do menu ou tecla M) e, ao religar, volta a musica do momento.
## Nao tem class_name de proposito: o nome global ja e o do autoload.

signal musica_alterada(ligada: bool)
signal faixa_alterada(faixa: StringName)

## Pasta e nome-base de cada faixa (a extensao e procurada na ordem de EXTENSOES).
## No Godot os .mpeg do Python viraram .ogg: veja assets/audio/music/.
const PASTA := "res://assets/audio/music/"
const EXTENSOES := ["ogg", "mp3", "wav"]
const FAIXAS := {
	&"batalha": "tema_batalha",
	&"exploracao": "tema_exploracao_mapa1",
	&"boss": "tema_final_boss",
	&"vitoria": "tema_vitoria",
	&"derrota": "tema_derrota",
	&"deepcave": "musica_exploracao_deep_cave",
}
## Tecla que liga/desliga a musica em qualquer tela.
const TECLA_ALTERNAR := KEY_M

## Musica que DEVERIA estar tocando agora (mesmo com o som desligado).
var faixa_atual: StringName = &""
var ligada: bool = true
var volume: float = 0.8

var _player: AudioStreamPlayer


func _init() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "Musica"


func _ready() -> void:
	add_child(_player)
	ligada = GameSettings.musica_ligada()
	volume = GameSettings.volume_musica()
	_aplicar_volume()


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo and tecla.keycode == TECLA_ALTERNAR:
		alternar_musica()
		get_viewport().set_input_as_handled()


# --- API (nomes iguais aos do Musicas.py) -----------------------------------

func musica_ligada() -> bool:
	return ligada


## Liga/desliga a trilha e devolve se ela ficou ligada.
func alternar_musica() -> bool:
	definir_ligada(not ligada)
	return ligada


func definir_ligada(valor: bool) -> void:
	if valor == ligada:
		return
	ligada = valor
	GameSettings.definir_musica_ligada(ligada)
	if ligada:
		if faixa_atual != &"":
			_iniciar(faixa_atual)
	else:
		_player.stop()
	musica_alterada.emit(ligada)


## Volume de 0.0 a 1.0 (a mudanca e salva nas opcoes).
func definir_volume(valor: float) -> void:
	volume = clampf(valor, 0.0, 1.0)
	GameSettings.definir_volume_musica(volume)
	_aplicar_volume()


func tocar_musica_batalha() -> void:
	tocar(&"batalha")


func tocar_musica_exploracao() -> void:
	tocar(&"exploracao")


func tocar_musica_boss() -> void:
	tocar(&"boss")


func tocar_musica_vitoria() -> void:
	tocar(&"vitoria")


func tocar_musica_derrota() -> void:
	tocar(&"derrota")


func tocar_musica_deepcave() -> void:
	tocar(&"deepcave")


## Define a musica do momento e toca (se estiver ligada). Pedir a faixa que ja
## esta tocando nao reinicia a musica.
func tocar(faixa: StringName) -> void:
	var mudou := faixa != faixa_atual
	faixa_atual = faixa
	if mudou:
		faixa_alterada.emit(faixa)
	if not ligada:
		return
	if not mudou and _player.playing:
		return
	_iniciar(faixa)


## Para a musica e esquece a faixa (ao voltar para um menu sem trilha).
func parar() -> void:
	faixa_atual = &""
	_player.stop()


func tocando() -> bool:
	return _player.playing


## Procura o arquivo da faixa. Devolve "" se nao existir.
static func caminho_da_faixa(faixa: StringName) -> String:
	if not FAIXAS.has(faixa):
		return ""
	for extensao in EXTENSOES:
		var caminho: String = "%s%s.%s" % [PASTA, FAIXAS[faixa], extensao]
		if ResourceLoader.exists(caminho):
			return caminho
	return ""


# --- Interno ----------------------------------------------------------------

func _iniciar(faixa: StringName) -> void:
	var caminho := caminho_da_faixa(faixa)
	if caminho == "":
		push_warning("AudioManager: sem arquivo para a faixa '%s' em %s" % [faixa, PASTA])
		_player.stop()
		return
	var stream := load(caminho) as AudioStream
	if stream == null:
		_player.stop()
		return
	_definir_repeticao(stream, true)
	_player.stream = stream
	if _player.is_inside_tree():
		_player.play()


func _definir_repeticao(stream: AudioStream, repetir: bool) -> void:
	# Como no Python (play(-1)), toda faixa repete ate trocar de musica.
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = repetir
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = repetir
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if repetir else AudioStreamWAV.LOOP_DISABLED


func _aplicar_volume() -> void:
	_player.volume_db = linear_to_db(maxf(volume, 0.0001))
