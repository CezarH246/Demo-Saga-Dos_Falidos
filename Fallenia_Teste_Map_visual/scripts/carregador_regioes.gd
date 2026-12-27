@tool
extends Node3D
## Carrega e descarrega as regioes do mundo aberto conforme o heroi anda.
## Cada regiao e uma cena propria (A3_VilarejoTaverna.tscn etc.) colocada no
## centro da celula dela numa grade 3x3 (colunas A-B-C de oeste para leste,
## linhas 1-2-3 de norte para sul). So ficam na memoria as regioes perto do heroi;
## as proximas sao lidas em segundo plano (thread) antes de o heroi chegar.
## No editor todas as regioes aparecem, so para visualizar (nao sao salvas na cena).

@export var alvo: NodePath                      ## o heroi lider
@export var tamanho_regiao := Vector2(68.8, 38.4)
@export var cenas := {                          ## regiao -> cena (vazio = ainda nao montada)
	"A3": "res://cenas/exploracao/A3_VilarejoTaverna.tscn",
}
@export var distancia_carregar := 30.0          ## metros ate a borda da regiao para comecar a carregar
@export var distancia_descarregar := 50.0       ## metros para tirar da memoria (maior que carregar, evita piscar)
@export var intervalo := 0.4                    ## segundos entre verificacoes

var _ativas := {}     # nome -> Node3D instanciado
var _pedidas := {}    # nome -> caminho em carregamento
var _t := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		_previa_editor()
		return
	# a regiao onde o heroi nasce entra na hora, sem esperar a thread
	var h := _heroi()
	for nome in cenas:
		if h and _distancia(nome, h.global_position) <= 0.0:
			_instanciar(nome, load(cenas[nome]))

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if _t < intervalo:
		return
	_t = 0.0
	var h := _heroi()
	if h == null:
		return
	var p := h.global_position
	for nome in cenas:
		var d := _distancia(nome, p)
		if d < distancia_carregar and not _ativas.has(nome) and not _pedidas.has(nome):
			ResourceLoader.load_threaded_request(cenas[nome])
			_pedidas[nome] = cenas[nome]
		elif d > distancia_descarregar and _ativas.has(nome):
			_ativas[nome].queue_free()
			_ativas.erase(nome)
	for nome in _pedidas.keys():
		var st := ResourceLoader.load_threaded_get_status(_pedidas[nome])
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var cena := ResourceLoader.load_threaded_get(_pedidas[nome]) as PackedScene
			_pedidas.erase(nome)
			if _distancia(nome, p) < distancia_descarregar:
				_instanciar(nome, cena)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_warning("Regiao %s nao carregou: %s" % [nome, _pedidas[nome]])
			_pedidas.erase(nome)

func centro(nome: String) -> Vector3:
	var c := "ABC".find(nome[0])
	var r := int(nome.substr(1))
	return Vector3((c - 1) * tamanho_regiao.x, 0.0, (r - 2) * tamanho_regiao.y)

func _distancia(nome: String, p: Vector3) -> float:
	# distancia do ponto ate o retangulo da regiao (0 = dentro)
	var c := centro(nome)
	var dx := maxf(absf(p.x - c.x) - tamanho_regiao.x * 0.5, 0.0)
	var dz := maxf(absf(p.z - c.z) - tamanho_regiao.y * 0.5, 0.0)
	return Vector2(dx, dz).length()

func _instanciar(nome: String, cena: PackedScene) -> void:
	if cena == null:
		return
	var n := cena.instantiate() as Node3D
	n.name = "Regiao_" + nome
	n.position = centro(nome)
	add_child(n)
	_ativas[nome] = n

func _heroi() -> Node3D:
	return get_node_or_null(alvo) as Node3D

func _previa_editor() -> void:
	for c in get_children():
		c.queue_free()
	for nome in cenas:
		var cena := load(cenas[nome]) as PackedScene
		if cena:
			var n := cena.instantiate() as Node3D
			n.name = "Previa_" + nome
			n.position = centro(nome)
			add_child(n)  # sem owner: aparece no editor mas nao e salvo na cena
