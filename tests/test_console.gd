@tool
extends McpTestSuite
## Etapa 2: uma batalha aleatoria completa, no piloto automatico, so com texto.
## O log fica em res://tests/log_batalha_exemplo.txt para voce ler.

const SAIDA := "res://tests/log_batalha_exemplo.txt"


func suite_name() -> String:
	return "console_etapa2"


func _montar(semente: int, nivel: int, restrito: bool = false) -> BattleManager:
	var regras := BattleFactory.carregar_regras()
	if restrito:
		regras = regras.duplicate() as CombatRules
		regras.ultimates_sem_restricao = false
	var rng := CombatRng.new(semente)
	var herois := BattleFactory.criar_herois(regras, rng)
	var inimigos := BattleFactory.criar_cenario(nivel, regras, rng)
	return BattleFactory.criar_batalha(herois, inimigos, regras, rng)


## Luta mais longa: ultimates com requisito e sem uso automatico delas.
func test_batalha_completa_termina_e_gera_log() -> void:
	var batalha := _montar(2026, 7, true)
	batalha.usar_ultimate_no_automatico = false
	var log := BattleConsole.executar(batalha, false)
	var arquivo := FileAccess.open(SAIDA, FileAccess.WRITE)
	assert_true(arquivo != null, "consegue gravar o log")
	if arquivo != null:
		arquivo.store_string(log + "\n")
		arquivo.close()
	assert_true(batalha.estado != BattleManager.Estado.EM_ANDAMENTO, "a luta terminou")
	assert_true(batalha.rastro.size() > 3, "houve acoes")
	assert_true(log.contains("=== RESULTADO"), "log tem o resultado")


func test_mesma_semente_repete_a_luta() -> void:
	var a := _montar(555, 5)
	var b := _montar(555, 5)
	a.simular_automatico()
	b.simular_automatico()
	assert_eq("\n".join(a.rastro), "\n".join(b.rastro))


func test_sementes_diferentes_mudam_a_luta() -> void:
	var a := _montar(1, 5)
	var b := _montar(2, 5)
	a.simular_automatico()
	b.simular_automatico()
	assert_true("\n".join(a.rastro) != "\n".join(b.rastro))


func test_muitas_lutas_sempre_terminam() -> void:
	for semente in 40:
		var batalha := _montar(semente + 1000, 1 + semente % 10)
		var estado := batalha.simular_automatico()
		assert_true(estado != BattleManager.Estado.EM_ANDAMENTO, "semente %d terminou" % (semente + 1000))
