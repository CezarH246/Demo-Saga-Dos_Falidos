@tool
extends McpTestSuite
## Etapa 6: progressao (XP, level up, equipamentos, bau) e PartyState.

const REGRAS := "res://data/combat_rules.tres"
const PARTY_STATE := "res://scripts/progression/party_state.gd"
const ESPADA := "res://data/equipment/espada_de_ferro.tres"
const ANEL := "res://data/equipment/anel_do_vento.tres"
const SAVE_TESTE := "user://teste_grupo.json"


func suite_name() -> String:
	return "progressao_etapa6"


# --- Utilidades ---------------------------------------------------------------

func _regras() -> CombatRules:
	return load(REGRAS) as CombatRules


func _cezar() -> Hero:
	return Hero.new(load("res://data/heroes/cezar.tres") as HeroData, _regras(), CombatRng.new(1))


func _party() -> Node:
	var ps: Node = (load(PARTY_STATE) as GDScript).new()
	ps.caminho_save = SAVE_TESTE
	return ps


func _soma_progresso(herois: Array[Hero]) -> int:
	var total := 0
	for h in herois:
		total += h.nivel * 100000 + h.xp
	return total


func _apagar_save_teste() -> void:
	if FileAccess.file_exists(SAVE_TESTE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TESTE))


# --- Equipamentos ---------------------------------------------------------------

func test_heroi_sem_equipamento_mantem_os_atributos_de_antes() -> void:
	var h := _cezar()
	assert_eq(h.ataque, h.dados.ataque(h.nivel))
	assert_eq(int(h.velocidade), h.dados.velocidade(h.nivel))


func test_equipar_arma_soma_o_dano() -> void:
	var h := _cezar()
	var base := h.ataque
	var espada := load(ESPADA) as EquipmentData
	assert_false(h.equipar(espada), "item fora do inventario nao equipa")
	h.adicionar_item(espada)
	assert_true(h.equipar(espada))
	assert_eq(h.ataque, base + 5)
	assert_true(h.arma == espada)


func test_equipar_nao_cura() -> void:
	var h := _cezar()
	h.hp = 7
	var espada := load(ESPADA) as EquipmentData
	h.adicionar_item(espada)
	h.equipar(espada)
	assert_eq(h.hp, 7, "equipar nao mexe no HP")


func test_trocar_de_arma_nao_acumula() -> void:
	var h := _cezar()
	var base := h.ataque
	var espada := load(ESPADA) as EquipmentData
	var outra := espada.duplicate() as EquipmentData
	outra.nome = "Espada Maior"
	outra.dano = 9
	h.adicionar_item(espada)
	h.adicionar_item(outra)
	h.equipar(espada)
	h.equipar(outra)
	assert_eq(h.ataque, base + 9, "so a arma nova conta")
	assert_eq(h.inventario.size(), 2, "a antiga volta a ficar so no inventario")


func test_desequipar_devolve_os_atributos() -> void:
	var h := _cezar()
	var base := h.ataque
	var espada := load(ESPADA) as EquipmentData
	h.adicionar_item(espada)
	h.equipar(espada)
	assert_true(h.desequipar(EquipmentData.Tipo.ARMA))
	assert_eq(h.ataque, base)
	assert_false(h.desequipar(EquipmentData.Tipo.ARMA), "slot ja vazio")


func test_anel_soma_agilidade_na_velocidade() -> void:
	var h := _cezar()
	var base := int(h.velocidade)
	var anel := load(ANEL) as EquipmentData
	h.adicionar_item(anel)
	assert_true(h.equipar(anel))
	assert_eq(int(h.velocidade), base + 3)
	assert_eq(h.ataque, h.dados.ataque(h.nivel), "anel nao mexe no ataque")


func test_bonus_do_equipamento_sobrevive_ao_level_up() -> void:
	var h := _cezar()
	var espada := load(ESPADA) as EquipmentData
	h.adicionar_item(espada)
	h.equipar(espada)
	h.ganhar_xp(100)
	assert_eq(h.nivel, 6)
	assert_eq(h.ataque, h.dados.ataque(6) + 5, "ataque do novo nivel + espada")


# --- XP e nivel -------------------------------------------------------------------

func test_nivel_maximo_e_10() -> void:
	var h := _cezar()
	h.ganhar_xp(1000000)
	assert_eq(h.nivel, 10)


func test_xp_sobra_para_o_proximo_nivel() -> void:
	var h := _cezar()
	h.ganhar_xp(130)
	assert_eq(h.nivel, 6)
	assert_eq(h.xp, 30)


# --- PartyState -------------------------------------------------------------------

func test_grupo_e_criado_uma_vez_e_reaproveitado() -> void:
	var ps := _party()
	var regras := _regras()
	assert_false(ps.tem_grupo())
	var a: Array[Hero] = ps.obter_grupo(regras, CombatRng.new(1))
	var b: Array[Hero] = ps.obter_grupo(regras, CombatRng.new(2))
	assert_eq(a.size(), 3)
	assert_true(a[0] == b[0], "mesmo objeto Hero")
	ps.free()


func test_grupo_evolui_entre_batalhas() -> void:
	var ps := _party()
	var regras := _regras()
	var antes_total := 0
	var progresso_anterior := -1
	for luta in 3:
		var rng := CombatRng.new(100 + luta)
		var herois: Array[Hero] = ps.obter_grupo(regras, rng)
		if progresso_anterior < 0:
			antes_total = _soma_progresso(herois)
			progresso_anterior = antes_total
		var inimigos: Array[Enemy] = []
		for i in 2:
			inimigos.append(BattleFactory.criar_inimigo("cantor_dos_rios", 3, CombatRules.Categoria.NORMAL, regras, rng))
		var batalha := BattleFactory.criar_batalha(herois, inimigos, regras, rng)
		var resultado := batalha.simular_automatico()
		batalha.encerrar()
		assert_true(resultado == BattleManager.Estado.VITORIA, "luta %d vencida" % (luta + 1))
		ps.registrar_resultado(true)
		var agora := _soma_progresso(herois)
		assert_true(agora > progresso_anterior, "luta %d deu XP ao grupo" % (luta + 1))
		progresso_anterior = agora
	assert_eq(ps.batalhas_vencidas, 3)
	assert_true(_soma_progresso(ps.herois) > antes_total)
	ps.free()


func test_derrota_zera_o_grupo_e_vitoria_nao() -> void:
	var ps := _party()
	var regras := _regras()
	var herois: Array[Hero] = ps.obter_grupo(regras, CombatRng.new(1))
	herois[0].ganhar_xp(100)
	ps.registrar_resultado(true)
	assert_true(ps.tem_grupo())
	assert_eq(ps.herois[0].nivel, 6, "vitoria preserva o grupo")
	ps.registrar_resultado(false)
	assert_false(ps.tem_grupo(), "derrota zera")
	var novos: Array[Hero] = ps.obter_grupo(regras, CombatRng.new(1))
	assert_eq(novos[0].nivel, novos[0].dados.nivel_inicial)
	assert_eq(herois.size(), 3, "a lista antiga nao foi esvaziada por baixo dos panos")
	ps.free()


func test_dar_item_para_heroi_do_grupo() -> void:
	var ps := _party()
	ps.obter_grupo(_regras(), CombatRng.new(1))
	var espada := load(ESPADA) as EquipmentData
	assert_true(ps.dar_item("Cezar", espada))
	assert_false(ps.dar_item("Ninguem", espada))
	assert_eq(ps.heroi_por_nome("Cezar").inventario.size(), 1)
	ps.free()


# --- Bau ----------------------------------------------------------------------------

func test_bau_da_pergaminho_em_cerca_de_metade_das_vezes() -> void:
	var h := _cezar()
	var rng := CombatRng.new(2026)
	var com := 0
	for i in 400:
		var p := Rewards.abrir_bau(h, rng)
		if p != "":
			com += 1
			assert_true(Rewards.PERGAMINHOS.has(p), p)
	assert_true(com > 140 and com < 260, "%d de 400 baus com pergaminho" % com)


func test_bau_do_party_state_guarda_o_pergaminho() -> void:
	var ps := _party()
	var regras := _regras()
	var herois: Array[Hero] = ps.obter_grupo(regras, CombatRng.new(1))
	var rng := CombatRng.new(7)
	var achados := 0
	for i in 40:
		if ps.abrir_bau(herois[0], rng) != "":
			achados += 1
	assert_true(achados > 0)
	assert_eq(ps.pergaminhos.size(), achados)
	ps.free()


# --- Salvar e carregar -------------------------------------------------------------

func test_salvar_e_carregar_devolve_o_mesmo_grupo() -> void:
	_apagar_save_teste()
	var regras := _regras()
	var ps := _party()
	var herois: Array[Hero] = ps.obter_grupo(regras, CombatRng.new(1))
	var cezar: Hero = ps.heroi_por_nome("Cezar")
	var espada := load(ESPADA) as EquipmentData
	var anel := load(ANEL) as EquipmentData
	cezar.adicionar_item(espada)
	cezar.adicionar_item(anel)
	cezar.equipar(espada)
	cezar.equipar(anel)
	cezar.ganhar_xp(130)
	cezar.pocoes = 7
	ps.pergaminhos.append("Pergaminho de Fogo")
	ps.batalhas_vencidas = 4
	assert_true(ps.salvar())

	var ps2 := _party()
	assert_true(ps2.carregar(regras, CombatRng.new(1)))
	var c2: Hero = ps2.heroi_por_nome("Cezar")
	assert_eq(c2.nivel, cezar.nivel)
	assert_eq(c2.xp, cezar.xp)
	assert_eq(c2.xp_max, cezar.xp_max)
	assert_eq(c2.pocoes, 7)
	assert_eq(c2.ataque, cezar.ataque, "equipamento voltou a valer")
	assert_eq(int(c2.velocidade), int(cezar.velocidade))
	assert_true(c2.arma != null and c2.arma.nome == "Espada de Ferro")
	assert_true(c2.anel != null and c2.anel.nome == "Anel do Vento")
	assert_eq(ps2.pergaminhos, ps.pergaminhos)
	assert_eq(ps2.batalhas_vencidas, 4)
	assert_eq(herois.size(), 3)
	ps.free()
	ps2.free()
	_apagar_save_teste()


func test_carregar_sem_save_nao_mexe_no_grupo() -> void:
	_apagar_save_teste()
	var ps := _party()
	assert_false(ps.carregar(_regras(), CombatRng.new(1)))
	assert_false(ps.tem_grupo())
	ps.free()
