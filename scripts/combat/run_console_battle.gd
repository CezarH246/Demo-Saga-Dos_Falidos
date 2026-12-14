extends SceneTree
## Roda uma batalha aleatoria no console, fora do editor:
##   godot --headless --path <pasta do projeto> -s res://scripts/combat/run_console_battle.gd
## Argumentos opcionais depois de "--": semente e nivel dos inimigos.
##   ... -s res://scripts/combat/run_console_battle.gd -- 123 5


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var semente: int = int(args[0]) if args.size() > 0 else -1
	var nivel: int = int(args[1]) if args.size() > 1 else 5
	var regras := BattleFactory.carregar_regras()
	var rng := CombatRng.new(semente)
	var herois := BattleFactory.criar_herois(regras, rng)
	var inimigos := BattleFactory.criar_cenario(nivel, regras, rng)
	var batalha := BattleFactory.criar_batalha(herois, inimigos, regras, rng)
	BattleConsole.executar(batalha)
	quit()
