class_name GameSettings
extends RefCounted
## Opcoes do jogador, gravadas em user://opcoes.cfg (ConfigFile).
## Tudo e estatico: qualquer script pode ler/escrever sem precisar de um no.
## Os testes trocam `caminho` para nao mexer nas opcoes reais.

const CENA_MENU := "res://scenes/menu/main_menu.tscn"
const CENA_BATALHA_2D := "res://scenes/battle/battle.tscn"
const CENA_BATALHA_3D := "res://scenes/battle/battle_3d.tscn"

static var caminho: String = "user://opcoes.cfg"


static func ler(secao: String, chave: String, padrao: Variant) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return padrao
	return cfg.get_value(secao, chave, padrao)


static func escrever(secao: String, chave: String, valor: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(caminho)  # se nao existir ainda, comeca vazio
	cfg.set_value(secao, chave, valor)
	if cfg.save(caminho) != OK:
		push_warning("GameSettings: nao foi possivel gravar %s" % caminho)


# --- Musica -----------------------------------------------------------------

static func musica_ligada() -> bool:
	return bool(ler("audio", "musica_ligada", true))


static func definir_musica_ligada(ligada: bool) -> void:
	escrever("audio", "musica_ligada", ligada)


## Volume da musica de 0.0 a 1.0.
static func volume_musica() -> float:
	return clampf(float(ler("audio", "volume", 0.8)), 0.0, 1.0)


static func definir_volume_musica(volume: float) -> void:
	escrever("audio", "volume", clampf(volume, 0.0, 1.0))


# --- Video ------------------------------------------------------------------

static func tela_cheia() -> bool:
	return bool(ler("video", "tela_cheia", false))


static func definir_tela_cheia(ligada: bool) -> void:
	escrever("video", "tela_cheia", ligada)


## Aplica a opcao de tela cheia na janela.
static func aplicar_tela_cheia() -> void:
	var modo := DisplayServer.WINDOW_MODE_FULLSCREEN if tela_cheia() else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(modo)


# --- Visual da batalha ------------------------------------------------------

## true = HD-2D (3D com sprites), false = 2D simples.
static func batalha_3d() -> bool:
	return bool(ler("batalha", "visual_3d", true))


static func definir_batalha_3d(ligada: bool) -> void:
	escrever("batalha", "visual_3d", ligada)


static func cena_batalha() -> String:
	return CENA_BATALHA_3D if batalha_3d() else CENA_BATALHA_2D
