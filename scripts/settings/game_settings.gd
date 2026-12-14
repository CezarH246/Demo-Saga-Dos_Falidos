class_name GameSettings
extends RefCounted
## Opções do jogador, gravadas em user://opcoes.cfg (ConfigFile).
## Tudo é estático: qualquer script pode ler/escrever sem precisar de um nó.
## Os testes trocam `caminho` para não mexer nas opções reais.

const CENA_MENU := "res://scenes/menu/menu_principal.tscn"
const CENA_BATALHA := "res://scenes/batalha/batalha.tscn"
const CENA_EXPLORACAO := "res://scenes/mapas/exploracao/mapa_base.tscn"

static var caminho: String = "user://opcoes.cfg"


static func ler(secao: String, chave: String, padrao: Variant) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return padrao
	return cfg.get_value(secao, chave, padrao)


static func escrever(secao: String, chave: String, valor: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(caminho)  # se não existir ainda, começa vazio
	cfg.set_value(secao, chave, valor)
	if cfg.save(caminho) != OK:
		push_warning("GameSettings: não foi possível gravar %s" % caminho)


# --- Música -----------------------------------------------------------------

static func musica_ligada() -> bool:
	return bool(ler("audio", "musica_ligada", true))


static func definir_musica_ligada(ligada: bool) -> void:
	escrever("audio", "musica_ligada", ligada)


## Volume da música de 0.0 a 1.0.
static func volume_musica() -> float:
	return clampf(float(ler("audio", "volume", 0.8)), 0.0, 1.0)


static func definir_volume_musica(volume: float) -> void:
	escrever("audio", "volume", clampf(volume, 0.0, 1.0))


# --- Vídeo ------------------------------------------------------------------

static func tela_cheia() -> bool:
	return bool(ler("video", "tela_cheia", false))


static func definir_tela_cheia(ligada: bool) -> void:
	escrever("video", "tela_cheia", ligada)


## Aplica a opção de tela cheia na janela.
static func aplicar_tela_cheia() -> void:
	var modo := DisplayServer.WINDOW_MODE_FULLSCREEN if tela_cheia() else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(modo)


# --- Cenas ------------------------------------------------------------------

## Cena de batalha (HD-2D).
static func cena_batalha() -> String:
	return CENA_BATALHA
