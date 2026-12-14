@tool
class_name BattleConsole
extends RefCounted
## Roda uma luta inteira no piloto automatico, imprimindo o log no console.
## Serve para testar o combate sem nenhum grafico.

## Executa a luta e devolve o texto completo do log.
## imprimir = false roda em silencio (usado pelos testes).
static func executar(manager: BattleManager, imprimir: bool = true) -> String:
	var linhas: Array[String] = []
	manager.mensagem.connect(func(texto: String) -> void:
		linhas.append(texto)
		if imprimir:
			print(texto)
	)
	var cabecalho := "=== BATALHA: %s contra %s ===" % [_nomes(manager.herois), _nomes(manager.inimigos)]
	linhas.append(cabecalho)
	if imprimir:
		print(cabecalho)
	var resultado := manager.simular_automatico()
	var fim := "=== RESULTADO: %s (%d acoes) ===" % ["VITORIA" if resultado == BattleManager.Estado.VITORIA else "DERROTA", manager.rastro.size()]
	linhas.append(fim)
	if imprimir:
		print(fim)
	return "\n".join(linhas)


static func _nomes(lista: Array) -> String:
	var nomes: Array[String] = []
	for item in lista:
		nomes.append((item as Combatant).nome)
	return ", ".join(nomes)
