@tool
extends McpTestSuite
## Etapa 2: o combate em GDScript tem que dar os mesmos resultados do Python.
## res://tests/esperado_python.txt foi gerado rodando o codigo ORIGINAL do
## prototipo (combate_core/*.py) com o mesmo gerador de sorteios (CombatRng).
## A unica diferenca de proposito: a defesa de "Defender" agora e temporaria.

const ESPERADO := "res://tests/esperado_python.txt"
const REGRAS := "res://data/combat_rules.tres"
const N := CombatRules.Categoria.NORMAL
const E := CombatRules.Categoria.ELITE
const B := CombatRules.Categoria.BOSS


func suite_name() -> String:
	return "combate_etapa2"


# --- Utilidades ---------------------------------------------------------------

func _regras(sem_restricao: bool) -> CombatRules:
	var r := (load(REGRAS) as CombatRules).duplicate() as CombatRules
	r.ultimates_sem_restricao = sem_restricao
	return r


func _esperado(letra: String) -> Array[String]:
	var texto := FileAccess.get_file_as_string(ESPERADO)
	var linhas: Array[String] = []
	var dentro := false
	for linha in texto.split("\n"):
		if linha.begins_with("#####"):
			dentro = linha.strip_edges() == "##### " + letra
			continue
		if dentro and linha != "":
			linhas.append(linha)
	return linhas


## Mesmos inimigos e nomes do harness em Python.
func _inimigo(id: String, nivel: int, cat: CombatRules.Categoria, nome: String, regras: CombatRules, rng: CombatRng) -> Enemy:
	var inimigo := BattleFactory.criar_inimigo(id, nivel, cat, regras, rng)
	inimigo.nome = nome
	return inimigo


func _rodar(letra: String) -> Array[String]:
	var semente := 0
	var sem_restricao := false
	var usar_ult := true
	match letra:
		"A":
			semente = 12345
		"B":
			semente = 777
			usar_ult = false
		"C":
			semente = 2024
			sem_restricao = true
		"D":
			semente = 99
			usar_ult = false
		"E":
			semente = 31337
			sem_restricao = true
			usar_ult = false
	var regras := _regras(sem_restricao)
	var rng := CombatRng.new(semente)
	var herois := BattleFactory.criar_herois(regras, rng)
	var inimigos: Array[Enemy] = []
	match letra:
		"A":
			herois[0].hp = 40
			inimigos.append(_inimigo("biomante_bentico", 10, E, "Biomante Bêntico Lv.10", regras, rng))
			inimigos.append(_inimigo("seguidor_de_harkbal", 10, B, "Seguidor de Harkbal Lv.10", regras, rng))
			inimigos.append(_inimigo("mergulhadora_celeste", 10, N, "Mergulhadora Celeste Lv.10", regras, rng))
		"B":
			herois[1].hp = 70
			inimigos.append(_inimigo("elite_da_raiz_profunda", 6, E, "Elite da Raiz Profunda Lv.6", regras, rng))
			inimigos.append(_inimigo("cantor_dos_rios", 6, N, "Cantor dos Rios Lv.6", regras, rng))
			inimigos.append(_inimigo("mergulhadora_celeste", 6, N, "Mergulhadora Celeste Lv.6", regras, rng))
		"D":
			inimigos.append(_inimigo("nicanzil", 10, B, "Nicanzil, Condutora da Corrente Lv.10", regras, rng))
			inimigos.append(_inimigo("mergulhadora_da_caverna", 10, B, "Mergulhadora da Caverna Lv.10", regras, rng))
			inimigos.append(_inimigo("mergulhadora_celeste", 10, B, "Mergulhadora Celeste Lv.10", regras, rng))
		_:
			inimigos.append(_inimigo("rei_tritao", 5, B, "Rei Tritão", regras, rng))
	var batalha := BattleFactory.criar_batalha(herois, inimigos, regras, rng)
	batalha.usar_ultimate_no_automatico = usar_ult
	var resultado := batalha.simular_automatico()
	var linhas: Array[String] = []
	linhas.append_array(batalha.rastro)
	for h in herois:
		linhas.append("FIM %s|nivel=%d|xp=%d/%d|hp=%d/%d|atk=%d|vel=%d|pocoes=%d|pa=%d" % [
			h.nome, h.nivel, h.xp, h.xp_max, h.hp, h.hp_max, h.ataque, int(h.velocidade), h.pocoes, h.pa])
	linhas.append("RESULTADO " + ("vitoria" if resultado == BattleManager.Estado.VITORIA else "derrota"))
	return linhas


func _comparar(letra: String) -> void:
	var esperado := _esperado(letra)
	var real := _rodar(letra)
	assert_true(esperado.size() > 5, "cenario %s: esperado carregado (%d linhas)" % [letra, esperado.size()])
	var total := maxi(esperado.size(), real.size())
	for i in total:
		var e := esperado[i] if i < esperado.size() else "<sem linha>"
		var r := real[i] if i < real.size() else "<sem linha>"
		if e != r:
			assert_true(false, "cenario %s, linha %d:\n  python:  %s\n  godot:   %s" % [letra, i + 1, e, r])
			return
	assert_eq(real.size(), esperado.size())


# --- Paridade com o Python ------------------------------------------------------

func test_paridade_A_derrota_com_ultimates() -> void:
	_comparar("A")


func test_paridade_B_vitoria_sem_ultimates() -> void:
	_comparar("B")


func test_paridade_C_rei_tritao_com_ultimates() -> void:
	_comparar("C")


func test_paridade_D_derrota_contra_tres_bosses() -> void:
	_comparar("D")


func test_paridade_E_rei_tritao_longo() -> void:
	_comparar("E")


# --- Defesa corrigida -------------------------------------------------------------

func _heroi_e_inimigo() -> Array:
	var regras := _regras(true)
	var rng := CombatRng.new(1)
	var herois := BattleFactory.criar_herois(regras, rng)
	var inimigos: Array[Enemy] = [BattleFactory.criar_inimigo("cantor_dos_rios", 5, N, regras, rng)]
	return [herois, inimigos, BattleFactory.criar_batalha(herois, inimigos, regras, rng)]


func test_defender_reduz_dano_e_nao_acumula() -> void:
	var regras := _regras(true)
	var rng := CombatRng.new(1)
	var heroi := Hero.new(load("res://data/heroes/cezar.tres") as HeroData, regras, rng)
	assert_eq(heroi.defesa_total(), 0)
	heroi.defender()
	assert_eq(heroi.defesa_total(), 5)
	heroi.defender()
	assert_eq(heroi.defesa_total(), 5, "usar defender de novo nao soma")
	assert_eq(heroi.receber_dano(20), 15)


func test_defesa_termina_no_proximo_turno() -> void:
	var regras := _regras(true)
	var rng := CombatRng.new(1)
	var heroi := Hero.new(load("res://data/heroes/cezar.tres") as HeroData, regras, rng)
	heroi.defender()
	assert_eq(heroi.defesa_total(), 5)
	heroi.iniciar_turno()
	assert_eq(heroi.defesa_total(), 0, "bonus some quando o turno do heroi comeca")
	assert_eq(heroi.receber_dano(20), 20)


func test_defesa_some_quando_a_luta_termina() -> void:
	var regras := _regras(true)
	var rng := CombatRng.new(1)
	var heroi := Hero.new(load("res://data/heroes/cezar.tres") as HeroData, regras, rng)
	heroi.defender()
	heroi.restaurar_apos_vitoria()
	assert_eq(heroi.defesa_total(), 0)


func test_defesa_dura_ate_o_proximo_turno_na_batalha() -> void:
	var dados := _heroi_e_inimigo()
	var herois: Array[Hero] = dados[0]
	var batalha: BattleManager = dados[2]
	var cezar := herois[2]
	# Deixa so o Cezar pronto.
	for h in herois:
		h.atb = 0.0
	cezar.atb = cezar.atb_max
	batalha._processar_prontos()
	assert_true(batalha.heroi_ativo == cezar)
	assert_true(batalha.executar_acao(BattleManager.Acao.DEFENDER))
	assert_eq(cezar.defesa_total(), 5, "continua defendendo depois do turno")
	cezar.atb = cezar.atb_max
	batalha._processar_prontos()
	assert_true(batalha.heroi_ativo == cezar)
	assert_eq(cezar.defesa_total(), 0, "novo turno apaga o bonus")


# --- Regras de acao ---------------------------------------------------------------

func test_acao_invalida_nao_gasta_o_turno_nem_sorteio() -> void:
	var dados := _heroi_e_inimigo()
	var herois: Array[Hero] = dados[0]
	var inimigos: Array[Enemy] = dados[1]
	var batalha: BattleManager = dados[2]
	var cezar := herois[2]
	for h in herois:
		h.atb = 0.0
	cezar.atb = cezar.atb_max
	batalha._processar_prontos()
	cezar.pa = 0
	var acoes_antes := batalha.rastro.size()
	assert_false(batalha.executar_acao(BattleManager.Acao.HABILIDADE_ESPECIAL, inimigos[0]))
	assert_true(batalha.heroi_ativo == cezar, "ainda e a vez do Cezar")
	assert_eq(batalha.rastro.size(), acoes_antes, "nada foi registrado")
	assert_true(cezar.atb >= cezar.atb_max, "barra continua cheia")
	assert_eq(inimigos[0].hp, inimigos[0].hp_max)


func test_pocao_recupera_pa_e_gasta_pocao() -> void:
	var regras := _regras(true)
	var heroi := Hero.new(load("res://data/heroes/guilherme.tres") as HeroData, regras, CombatRng.new(1))
	assert_false(heroi.usar_pocao_pa(), "PA cheio nao usa pocao")
	heroi.pa = 10
	assert_true(heroi.usar_pocao_pa())
	assert_eq(heroi.pa, 60)
	assert_eq(heroi.pocoes, 2)
	heroi.pa = 80
	heroi.usar_pocao_pa()
	assert_eq(heroi.pa, 100, "PA limitado ao maximo")


func test_segunda_habilidade_travada_abaixo_do_nivel_5() -> void:
	var regras := _regras(true)
	var dados := load("res://data/heroes/cezar.tres") as HeroData
	var rng := CombatRng.new(1)
	var heroi := Hero.new(dados, regras, rng)
	heroi.nivel = 4
	var inimigo := BattleFactory.criar_inimigo("cantor_dos_rios", 5, N, regras, rng)
	assert_false(heroi.segunda_habilidade(inimigo))
	assert_eq(inimigo.hp, inimigo.hp_max, "nada de dano")
	assert_eq(heroi.pa, heroi.pa_max, "nada de PA gasto")


func test_ultimate_exige_requisito_quando_ha_restricao() -> void:
	var regras := _regras(false)
	var rng := CombatRng.new(1)
	var gui := Hero.new(load("res://data/heroes/guilherme.tres") as HeroData, regras, rng)
	var lucas := Hero.new(load("res://data/heroes/lucas.tres") as HeroData, regras, rng)
	var cezar := Hero.new(load("res://data/heroes/cezar.tres") as HeroData, regras, rng)
	var alvo := BattleFactory.criar_inimigo("seguidor_de_harkbal", 5, N, regras, rng)
	assert_false(gui.ultimate_disponivel(), "Mago precisa gastar 60 PA")
	assert_false(lucas.ultimate_disponivel(), "ultimate do Lucas ainda nao existe")
	assert_true(cezar.ultimate_disponivel(), "Cezar nao tem requisito")
	assert_false(gui.ultimate(alvo))
	gui.pa_gasto_ultimate = 60
	assert_true(gui.ultimate_disponivel())
	assert_true(gui.ultimate(alvo))
	assert_eq(gui.pa, 0)
	assert_eq(gui.pa_gasto_ultimate, 0, "contador zera depois da ultimate")


func test_xp_dividido_e_subida_de_nivel() -> void:
	var regras := _regras(true)
	var heroi := Hero.new(load("res://data/heroes/cezar.tres") as HeroData, regras, CombatRng.new(1))
	heroi.hp = 10
	heroi.ganhar_xp(100)
	assert_eq(heroi.nivel, 6)
	assert_eq(heroi.xp, 0)
	assert_eq(heroi.xp_max, 150)
	assert_eq(heroi.hp, heroi.hp_max, "subir de nivel cura")
	assert_eq(heroi.hp_max, 65 + 6 * 12)


func test_defesa_do_inimigo_reduz_dano_do_heroi_com_minimo_1() -> void:
	var regras := _regras(true)
	var rng := CombatRng.new(1)
	var inimigo := BattleFactory.criar_inimigo("seguidor_de_harkbal", 5, N, regras, rng)
	assert_eq(inimigo.receber_dano(30), 24, "30 - defesa 6")
	assert_eq(inimigo.receber_dano(2), 1, "dano minimo")


func test_atb_nao_passa_do_maximo_e_morto_nao_carrega() -> void:
	var regras := _regras(true)
	var heroi := Hero.new(load("res://data/heroes/cezar.tres") as HeroData, regras, CombatRng.new(1))
	heroi.carregar_atb(1000.0)
	assert_true(is_equal_approx(heroi.atb, 100.0))
	heroi.resetar_atb()
	heroi.hp = 0
	heroi.carregar_atb(1000.0)
	assert_true(is_equal_approx(heroi.atb, 0.0))


func test_encontro_aleatorio_tem_tres_inimigos_validos() -> void:
	var regras := _regras(true)
	var rng := CombatRng.new(4242)
	for i in 20:
		var grupo := BattleFactory.criar_cenario(5, regras, rng)
		assert_eq(grupo.size(), 3)
		for inimigo in grupo:
			assert_true(inimigo.hp_max > 0 and inimigo.xp_drop > 0, inimigo.nome)
