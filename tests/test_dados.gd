@tool
extends McpTestSuite
## Etapa 1: confere se os recursos de dados reproduzem as fórmulas do protótipo Python.
## Os números esperados foram calculados à mão a partir de combate_core/*.py.

const REGRAS_PATH: String = "res://data/combat_rules.tres"


func suite_name() -> String:
	return "dados_etapa1"


func _heroi(nome: String) -> HeroData:
	return load("res://data/heroes/%s.tres" % nome) as HeroData


func _inimigo(nome: String) -> EnemyData:
	return load("res://data/enemies/%s.tres" % nome) as EnemyData


func _regras() -> CombatRules:
	return load(REGRAS_PATH) as CombatRules


# --- Heróis: base + nível x ganho -------------------------------------------

func test_cezar_ladino_nivel_5() -> void:
	var h := _heroi("cezar")
	assert_eq(h.vida_max(5), 125)
	assert_eq(h.ataque(5), 28)
	assert_eq(h.velocidade(5), 42)


func test_guilherme_mago_nivel_5() -> void:
	var h := _heroi("guilherme")
	assert_eq(h.vida_max(5), 100)
	assert_eq(h.ataque(5), 32)
	assert_eq(h.velocidade(5), 25)


func test_lucas_berserk_nivel_5() -> void:
	var h := _heroi("lucas")
	assert_eq(h.vida_max(5), 180)
	assert_eq(h.ataque(5), 26)
	assert_eq(h.velocidade(5), 19)
	assert_true(is_equal_approx(h.escala, 1.1))


func test_cezar_nivel_maximo() -> void:
	var h := _heroi("cezar")
	assert_eq(h.vida_max(10), 185)
	assert_eq(h.ataque(10), 48)
	assert_eq(h.velocidade(10), 72)


func test_herois_tem_as_quatro_habilidades() -> void:
	for nome in ["cezar", "guilherme", "lucas"]:
		var h := _heroi(nome)
		assert_true(h.ataque_basico != null, nome + ": ataque básico")
		assert_true(h.habilidade_especial != null, nome + ": especial")
		assert_true(h.segunda_habilidade != null, nome + ": segunda")
		assert_true(h.ultimate != null, nome + ": ultimate")
		assert_eq(h.habilidade_especial.custo_pa, 20)
		assert_eq(h.segunda_habilidade.custo_pa, 40)
		assert_eq(h.segunda_habilidade.nivel_minimo, 5)


# --- Habilidades: faixas de dano --------------------------------------------

func test_dano_ataque_basico_e_especial_do_cezar() -> void:
	var h := _heroi("cezar")
	var atq := h.ataque(5)
	assert_eq(h.ataque_basico.dano_minimo(atq), 28)
	assert_eq(h.ataque_basico.dano_maximo(atq), 38)
	assert_eq(h.habilidade_especial.dano_minimo(atq), 43)
	assert_eq(h.habilidade_especial.dano_maximo(atq), 58)


func test_dano_segunda_habilidade_do_guilherme() -> void:
	var h := _heroi("guilherme")
	assert_eq(h.segunda_habilidade.dano_minimo(h.ataque(5)), 57)
	assert_eq(h.segunda_habilidade.dano_maximo(h.ataque(5)), 72)


func test_dano_ultimates() -> void:
	# Ladino: ataque x4 + ações x10 + 20..40 (5 ações)
	var cezar := _heroi("cezar")
	assert_eq(cezar.ultimate.dano_minimo(cezar.ataque(5), 5), 182)
	assert_eq(cezar.ultimate.dano_maximo(cezar.ataque(5), 5), 202)
	# Mago: ataque x4 + PA gasto + 30..50 (60 PA gastos)
	var gui := _heroi("guilherme")
	assert_eq(gui.ultimate.dano_minimo(gui.ataque(5), 60), 218)
	assert_eq(gui.ultimate.dano_maximo(gui.ataque(5), 60), 238)
	assert_eq(gui.ultimate.valor_requisito, 60)
	# Berserk: ataque x3 + dano recebido + 20..40 (50 de dano)
	var lucas := _heroi("lucas")
	assert_eq(lucas.ultimate.dano_minimo(lucas.ataque(5), 50), 148)
	assert_eq(lucas.ultimate.dano_maximo(lucas.ataque(5), 50), 168)
	assert_eq(lucas.ultimate.valor_requisito, 50)


# --- Inimigos: categoria, tipo e XP -----------------------------------------

func test_soldado_normal_nivel_5() -> void:
	var e := _inimigo("seguidor_de_harkbal")
	var r := _regras()
	var cat := CombatRules.Categoria.NORMAL
	assert_eq(e.vida_max(5, cat, r), 150)
	assert_eq(e.ataque(5, cat, r), 23)
	assert_eq(e.defesa(5, cat, r), 6)
	assert_true(is_equal_approx(e.velocidade(5, r), 14.0))
	assert_eq(e.xp_drop(5, cat, r), 250)


func test_xama_elite_nivel_5() -> void:
	var e := _inimigo("cantor_dos_rios")
	var r := _regras()
	var cat := CombatRules.Categoria.ELITE
	assert_eq(e.vida_max(5, cat, r), 180)
	assert_eq(e.ataque(5, cat, r), 44)
	assert_eq(e.defesa(5, cat, r), 9)
	assert_true(is_equal_approx(e.velocidade(5, r), 21.0))
	assert_eq(e.xp_drop(5, cat, r), 500)


func test_batedor_boss_nivel_3() -> void:
	var e := _inimigo("mergulhadora_celeste")
	var r := _regras()
	var cat := CombatRules.Categoria.BOSS
	assert_eq(e.vida_max(3, cat, r), 193)
	assert_eq(e.ataque(3, cat, r), 30)
	assert_eq(e.defesa(3, cat, r), 8)
	assert_true(is_equal_approx(e.velocidade(3, r), 20.0))
	assert_eq(e.xp_drop(3, cat, r), 750)


func test_rei_tritao_nivel_5() -> void:
	var e := _inimigo("rei_tritao")
	var r := _regras()
	var cat := CombatRules.Categoria.BOSS
	assert_eq(e.vida_max(5, cat, r), 630)
	assert_eq(e.ataque(5, cat, r), 73)
	assert_eq(e.defesa(5, cat, r), 17)
	assert_true(is_equal_approx(e.velocidade(5, r), 15.4))
	assert_eq(e.xp_drop(5, cat, r), 2500)
	assert_true(is_equal_approx(e.escala, 1.95))


func test_nove_inimigos_com_tipo_correto() -> void:
	var xama := ["cantor_dos_rios", "trita_das_nevoas", "biomante_bentico"]
	var soldado := ["seguidor_de_harkbal", "mestre_do_tridente_perolado", "elite_da_raiz_profunda"]
	var batedor := ["mergulhadora_da_caverna", "mergulhadora_celeste", "nicanzil"]
	for n in xama:
		assert_eq(_inimigo(n).tipo_inimigo, EnemyData.TipoInimigo.XAMA, n)
		assert_true(is_equal_approx(_inimigo(n).mult_velocidade_tipo, 3.0), n)
	for n in soldado:
		assert_eq(_inimigo(n).tipo_inimigo, EnemyData.TipoInimigo.SOLDADO, n)
		assert_true(is_equal_approx(_inimigo(n).mult_velocidade_tipo, 2.0), n)
	for n in batedor:
		assert_eq(_inimigo(n).tipo_inimigo, EnemyData.TipoInimigo.BATEDOR, n)
		assert_true(is_equal_approx(_inimigo(n).mult_velocidade_tipo, 4.0), n)


func test_pastas_de_sprites_dos_inimigos_existem() -> void:
	for n in ["cantor_dos_rios", "trita_das_nevoas", "biomante_bentico", "seguidor_de_harkbal",
			"mestre_do_tridente_perolado", "elite_da_raiz_profunda", "mergulhadora_da_caverna",
			"mergulhadora_celeste", "nicanzil"]:
		var pasta := _inimigo(n).pasta_sprites_batalha
		assert_true(DirAccess.dir_exists_absolute(pasta), n + ": " + pasta)


# --- Regras gerais ----------------------------------------------------------

func test_regras_gerais() -> void:
	var r := _regras()
	assert_true(is_equal_approx(r.atb_maximo, 100.0))
	assert_eq(r.bonus_defesa_ao_defender, 5)
	assert_eq(r.recuperacao_pocao_pa, 50)
	assert_true(is_equal_approx(r.chance_drop_pocao, 0.3))
	assert_eq(r.nivel_maximo, 10)
	assert_true(is_equal_approx(r.crescimento_xp_necessario, 1.5))
	assert_eq(r.peso_normal + r.peso_elite + r.peso_boss, 100)
