extends Node
## Autoload "PartyState": guarda o grupo entre batalhas.
## Os herois (nivel, XP, pocoes, inventario e equipamentos) vivem aqui, e nao
## mais na cena de batalha. Assim eles sobrevivem a troca de cena.
## Nao tem class_name de proposito: o nome global ja e o do autoload.

## Avisa quando algo do grupo mudou (menu, HUD, etc. podem escutar).
signal grupo_mudou

## Onde o save fica. Os testes trocam isto para nao mexer no save real.
var caminho_save: String = "user://grupo.json"

var herois: Array[Hero] = []
## Pergaminhos achados em baus (no Python so existe o nome, sem efeito).
var pergaminhos: Array[String] = []
var batalhas_vencidas: int = 0
## Se true, salva sozinho a cada vitoria. O menu liga isto ao iniciar/continuar
## uma partida (nos testes fica desligado para nao gravar saves).
var autosave: bool = false


func tem_grupo() -> bool:
	return not herois.is_empty()


## Devolve o grupo atual; se ainda nao existe, cria um novo (nivel inicial dos .tres).
func obter_grupo(regras: CombatRules, rng: CombatRng) -> Array[Hero]:
	if herois.is_empty():
		herois = BattleFactory.criar_herois(regras, rng)
		grupo_mudou.emit()
	else:
		for heroi in herois:
			heroi.rng = rng
	return herois


## Comeca do zero: herois novos na proxima batalha, sem pergaminhos.
func resetar() -> void:
	# Lista nova (nao clear): a cena e o BattleManager ainda seguram a antiga
	# enquanto mostram o fim da luta.
	herois = []
	pergaminhos = []
	batalhas_vencidas = 0
	grupo_mudou.emit()


## Chamado quando uma luta termina. Vitoria conta ponto; derrota zera o grupo
## (como o botao "Nova batalha" fazia no prototipo).
func registrar_resultado(vitoria: bool) -> void:
	if vitoria:
		batalhas_vencidas += 1
		grupo_mudou.emit()
		if autosave:
			salvar()
	else:
		resetar()


func heroi_por_nome(nome: String) -> Hero:
	for heroi in herois:
		if heroi.nome == nome:
			return heroi
	return null


## Poe um item no inventario de um heroi. Devolve false se o heroi nao existe.
func dar_item(nome_heroi: String, item: EquipmentData) -> bool:
	var heroi := heroi_por_nome(nome_heroi)
	if heroi == null or item == null:
		return false
	heroi.adicionar_item(item)
	grupo_mudou.emit()
	return true


## Um heroi abre um bau. O pergaminho achado fica guardado no grupo.
func abrir_bau(heroi: Hero, rng: CombatRng = null) -> String:
	if rng == null:
		rng = CombatRng.new()
	var pergaminho := Rewards.abrir_bau(heroi, rng)
	if pergaminho != "":
		pergaminhos.append(pergaminho)
		grupo_mudou.emit()
	return pergaminho


# ----------------------------------------------------------------------------
# Salvar e carregar
# ----------------------------------------------------------------------------

func salvar() -> bool:
	var lista: Array[Dictionary] = []
	for heroi in herois:
		lista.append(heroi.exportar())
	var texto := JSON.stringify({
		"herois": lista,
		"pergaminhos": pergaminhos,
		"batalhas_vencidas": batalhas_vencidas,
	}, "\t")
	var arquivo := FileAccess.open(caminho_save, FileAccess.WRITE)
	if arquivo == null:
		push_warning("PartyState: nao foi possivel salvar em %s" % caminho_save)
		return false
	arquivo.store_string(texto)
	return true


func existe_save() -> bool:
	return FileAccess.file_exists(caminho_save)


## Reconstroi o grupo salvo. Devolve false se nao ha save ou ele esta corrompido
## (nesse caso o grupo atual nao muda).
func carregar(regras: CombatRules, rng: CombatRng) -> bool:
	if not existe_save():
		return false
	var dados = JSON.parse_string(FileAccess.get_file_as_string(caminho_save))
	if typeof(dados) != TYPE_DICTIONARY or not dados.has("herois"):
		return false
	var novos := BattleFactory.criar_herois(regras, rng)
	for estado in dados["herois"]:
		for heroi in novos:
			if heroi.nome == estado.get("nome", ""):
				heroi.importar(estado)
	herois = novos
	pergaminhos.clear()
	for p in dados.get("pergaminhos", []):
		pergaminhos.append(str(p))
	batalhas_vencidas = int(dados.get("batalhas_vencidas", 0))
	grupo_mudou.emit()
	return true
