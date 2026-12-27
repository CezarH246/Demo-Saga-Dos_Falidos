@tool
extends SuiteTeste
## Etapa 7: opções, AudioManager (equivale ao Musicas.py) e menu inicial.

const REGRAS := "res://data/combat_rules.tres"
const PARTY_STATE := "res://scripts/progression/party_state.gd"
const AUDIO_MANAGER := "res://scripts/audio/audio_manager.gd"
const CENA_MENU := "res://scenes/menu/menu_principal.tscn"
const SAVE_TESTE := "user://teste_menu_grupo.json"
const OPCOES_TESTE := "user://teste_opcoes.cfg"

var _caminho_opcoes_original: String = ""
var _contagem_faixas: int = 0


func suite_name() -> String:
	return "menu_audio_etapa7"


# --- Utilidades ---------------------------------------------------------------

func _isolar() -> void:
	_caminho_opcoes_original = GameSettings.caminho
	GameSettings.caminho = OPCOES_TESTE
	_apagar(OPCOES_TESTE)
	_apagar(SAVE_TESTE)


func _restaurar() -> void:
	_apagar(OPCOES_TESTE)
	_apagar(SAVE_TESTE)
	GameSettings.caminho = _caminho_opcoes_original


func _apagar(caminho: String) -> void:
	if FileAccess.file_exists(caminho):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))


func _regras() -> CombatRules:
	return load(REGRAS) as CombatRules


func _party() -> Node:
	var ps: Node = (load(PARTY_STATE) as GDScript).new()
	ps.caminho_save = SAVE_TESTE
	return ps


func _audio() -> Node:
	return (load(AUDIO_MANAGER) as GDScript).new()


func _liberar_audio(am: Node) -> void:
	am._player.free()  # fora da arvore o player nao e filho de ninguem
	am.free()


## Menu montado a partir da cena, fora da árvore (sem rodar _ready).
func _menu(ps: Node, am: Node) -> MenuPrincipal:
	var m := (load(CENA_MENU) as PackedScene).instantiate() as MenuPrincipal
	m.party = ps
	m.audio = am
	m.construir()
	m.mostrar("principal")
	return m


func _contar_faixa(_faixa: StringName) -> void:
	_contagem_faixas += 1


# --- GameSettings -------------------------------------------------------------

func test_opcoes_padrao_sem_arquivo() -> void:
	_isolar()
	assert_true(GameSettings.musica_ligada())
	assert_true(absf(GameSettings.volume_musica() - 0.8) < 0.001)
	assert_false(GameSettings.tela_cheia())
	assert_eq(GameSettings.cena_batalha(), GameSettings.CENA_BATALHA)
	_restaurar()


func test_opcoes_sao_gravadas_e_lidas_de_volta() -> void:
	_isolar()
	GameSettings.definir_musica_ligada(false)
	GameSettings.definir_volume_musica(0.35)
	GameSettings.definir_tela_cheia(true)
	assert_false(GameSettings.musica_ligada())
	assert_true(absf(GameSettings.volume_musica() - 0.35) < 0.001)
	assert_true(GameSettings.tela_cheia())
	_restaurar()


func test_volume_fica_entre_0_e_1() -> void:
	_isolar()
	GameSettings.definir_volume_musica(7.0)
	assert_true(absf(GameSettings.volume_musica() - 1.0) < 0.001)
	GameSettings.definir_volume_musica(-3.0)
	assert_true(absf(GameSettings.volume_musica()) < 0.001)
	_restaurar()


func test_cenas_do_jogo_existem() -> void:
	assert_true(ResourceLoader.exists(GameSettings.CENA_MENU))
	assert_true(ResourceLoader.exists(GameSettings.CENA_BATALHA))
	assert_true(ResourceLoader.exists(GameSettings.CENA_EXPLORACAO))
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), GameSettings.CENA_MENU)


# --- AudioManager -------------------------------------------------------------

func test_alternar_musica_liga_e_desliga_e_grava() -> void:
	_isolar()
	var am := _audio()
	assert_true(am.musica_ligada())
	assert_false(am.alternar_musica(), "primeira vez desliga")
	assert_false(GameSettings.musica_ligada(), "a opcao fica gravada")
	assert_true(am.alternar_musica(), "segunda vez religa")
	assert_true(GameSettings.musica_ligada())
	_liberar_audio(am)
	_restaurar()


func test_com_musica_desligada_a_faixa_do_momento_e_lembrada() -> void:
	_isolar()
	var am := _audio()
	am.definir_ligada(false)
	am.tocar_musica_batalha()
	assert_eq(am.faixa_atual, &"batalha", "lembra a faixa mesmo desligada")
	assert_true(am._player.stream == null, "nada foi carregado com o som desligado")
	assert_false(am.tocando())
	am.tocar_musica_vitoria()
	assert_eq(am.faixa_atual, &"vitoria", "religar volta a musica do momento, nao a antiga")
	am.definir_ligada(true)
	var existe := AudioManager_caminho(&"vitoria") != ""
	assert_eq(am._player.stream != null, existe, "ao religar carrega a faixa atual (se o arquivo existe)")
	_liberar_audio(am)
	_restaurar()


func AudioManager_caminho(faixa: StringName) -> String:
	return (load(AUDIO_MANAGER) as GDScript).caminho_da_faixa(faixa)


func test_pedir_a_mesma_faixa_nao_avisa_de_novo() -> void:
	_isolar()
	var am := _audio()
	_contagem_faixas = 0
	am.faixa_alterada.connect(_contar_faixa)
	am.tocar(&"batalha")
	am.tocar(&"batalha")
	am.tocar(&"boss")
	assert_eq(_contagem_faixas, 2)
	_liberar_audio(am)
	_restaurar()


func test_parar_esquece_a_faixa() -> void:
	_isolar()
	var am := _audio()
	am.tocar_musica_exploracao()
	am.parar()
	assert_eq(am.faixa_atual, &"")
	_liberar_audio(am)
	_restaurar()


func test_faixa_desconhecida_nao_tem_arquivo() -> void:
	assert_eq(AudioManager_caminho(&"nao_existe"), "")


func test_todas_as_faixas_do_python_estao_mapeadas() -> void:
	# Musicas.py: batalha, exploracao, Boss, vitoria, deepcave (+ derrota, que existia sem uso).
	var script := load(AUDIO_MANAGER) as GDScript
	for faixa in [&"batalha", &"exploracao", &"boss", &"vitoria", &"deepcave", &"derrota"]:
		assert_true(script.FAIXAS.has(faixa), String(faixa))


func test_volume_do_audio_manager_e_gravado() -> void:
	_isolar()
	var am := _audio()
	am.definir_volume(0.4)
	assert_true(absf(GameSettings.volume_musica() - 0.4) < 0.001)
	am.definir_volume(5.0)
	assert_true(absf(am.volume - 1.0) < 0.001)
	_liberar_audio(am)
	_restaurar()


func test_tecla_m_esta_configurada() -> void:
	var script := load(AUDIO_MANAGER) as GDScript
	assert_eq(script.TECLA_ALTERNAR, KEY_M)


# --- Menu ---------------------------------------------------------------------

func test_menu_principal_tem_os_cinco_botoes() -> void:
	_isolar()
	var ps := _party()
	var am := _audio()
	var m := _menu(ps, am)
	assert_eq(m.textos_dos_botoes(), ["NOVO JOGO", "CONTINUAR", "OPÇÕES", "CRÉDITOS", "SAIR"])
	assert_true(m.botao_por_texto("EXPLORAR") == null, "EXPLORAR saiu do menu: a aventura começa em NOVO JOGO")
	m.free()
	ps.free()
	_liberar_audio(am)
	_restaurar()


func test_continuar_so_fica_ativo_com_save() -> void:
	_isolar()
	var ps := _party()
	var am := _audio()
	var m := _menu(ps, am)
	assert_true(m.botao_por_texto("CONTINUAR").disabled, "sem save")
	ps.obter_grupo(_regras(), CombatRng.new(1))
	assert_true(ps.salvar())
	m.mostrar("principal")
	assert_false(m.botao_por_texto("CONTINUAR").disabled, "com save")
	m.free()
	ps.free()
	_liberar_audio(am)
	_restaurar()


func test_novo_jogo_zera_o_grupo_e_liga_o_autosave() -> void:
	_isolar()
	var ps := _party()
	var am := _audio()
	var herois: Array[Hero] = ps.obter_grupo(_regras(), CombatRng.new(1))
	herois[0].ganhar_xp(100)
	var m := _menu(ps, am)
	m.novo_jogo()
	assert_false(ps.tem_grupo(), "grupo zerado")
	assert_true(ps.autosave)
	m.free()
	ps.free()
	_liberar_audio(am)
	_restaurar()


func test_continuar_carrega_o_grupo_salvo() -> void:
	_isolar()
	var regras := _regras()
	var ps0 := _party()
	var herois: Array[Hero] = ps0.obter_grupo(regras, CombatRng.new(1))
	ps0.heroi_por_nome("Cezar").ganhar_xp(100)
	ps0.batalhas_vencidas = 2
	assert_true(ps0.salvar())
	assert_eq(herois.size(), 3)
	ps0.free()

	var ps := _party()
	var am := _audio()
	var m := _menu(ps, am)
	assert_true(m.continuar_jogo())
	assert_eq(ps.heroi_por_nome("Cezar").nivel, 6)
	assert_eq(ps.batalhas_vencidas, 2)
	assert_true(ps.autosave)
	m.free()
	ps.free()
	_liberar_audio(am)
	_restaurar()


func test_continuar_sem_save_avisa_e_nao_faz_nada() -> void:
	_isolar()
	var ps := _party()
	var am := _audio()
	var m := _menu(ps, am)
	assert_false(m.continuar_jogo())
	assert_false(ps.autosave)
	assert_true(m._rotulo_mensagem.text != "", "mostra o aviso")
	assert_eq(m.tela_atual, "principal")
	m.free()
	ps.free()
	_liberar_audio(am)
	_restaurar()


func test_opcoes_alternam_a_musica() -> void:
	_isolar()
	var ps := _party()
	var am := _audio()
	var m := _menu(ps, am)
	m.mostrar("opcoes")
	assert_eq(m.tela_atual, "opcoes")
	assert_false(m.tela("principal").visible, "só uma tela aparece por vez")
	assert_true(m.textos_dos_botoes().has("VOLTAR"))

	m.botao_por_texto("Música: Ligada").pressed.emit()
	assert_false(am.musica_ligada())
	assert_true(m.botao_por_texto("Música: Desligada") != null, "o texto do botao acompanha")

	m.botao_por_texto("VOLTAR").pressed.emit()
	assert_eq(m.tela_atual, "principal")
	m.free()
	ps.free()
	_liberar_audio(am)
	_restaurar()


func test_creditos_mostram_a_equipe() -> void:
	_isolar()
	var ps := _party()
	var am := _audio()
	var m := _menu(ps, am)
	m.mostrar("creditos")
	assert_eq(m.tela_atual, "creditos")
	var achou := false
	for filho in m.tela("creditos").get_children():
		if filho is Label and (filho as Label).text == "Guilherme Machado":
			achou = true
	assert_true(achou)
	assert_true(m.botao_por_texto("VOLTAR") != null)
	m.free()
	ps.free()
	_liberar_audio(am)
	_restaurar()


# --- Autosave -----------------------------------------------------------------

func test_vitoria_salva_so_com_autosave_ligado() -> void:
	_isolar()
	var ps := _party()
	ps.obter_grupo(_regras(), CombatRng.new(1))
	ps.registrar_resultado(true)
	assert_false(ps.existe_save(), "autosave desligado: nada salvo")
	ps.autosave = true
	ps.registrar_resultado(true)
	assert_true(ps.existe_save(), "vitoria com autosave salva")
	ps.free()
	_restaurar()
