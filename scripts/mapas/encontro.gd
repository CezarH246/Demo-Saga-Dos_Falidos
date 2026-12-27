extends Node
## Autoload "Encontro": liga o mapa de exploração à batalha e de volta
## (equivale a abrir_batalha / fechar_batalha de mapa_cenas.py no protótipo).
##
## O mapa chama iniciar() quando o grupo encosta num inimigo; a batalha lê
## quantidade/chefe para montar a luta; no fim, concluir() volta ao mapa.
## Vitória: o inimigo some. Derrota ou fuga: ele fica ignorado até o
## grupo se afastar (para não reabrir a luta no mesmo lugar).
## Sem class_name de propósito: o nome global já é o do autoload.

## true enquanto existe uma batalha aberta a partir do mapa.
var ativo: bool = false
## true logo depois de concluir(), até o mapa ler o estado salvo.
var voltando: bool = false
## Cena do mapa para onde voltar.
var cena_retorno: String = ""
## Nome do nó do inimigo tocado (no mapa).
var inimigo: String = ""
var quantidade: int = 3
var chefe: bool = false

## Estado do mapa guardado durante a luta.
var posicao_jogador: Vector3 = Vector3.ZERO
var direcao_jogador: String = "sul"
var estados_inimigos: Dictionary = {}
## Inimigos já vencidos ("<cena>:<nó>"), para não voltarem ao mapa.
var derrotados: Array[String] = []
## Inimigo que não reabre a luta enquanto o grupo continuar encostado nele.
var ignorado: String = ""
## Aviso que o mapa mostra ao voltar.
var mensagem: String = ""


## Começa do zero (menu > NOVO JOGO): todos os inimigos de volta.
func reiniciar() -> void:
	ativo = false
	voltando = false
	cena_retorno = ""
	inimigo = ""
	estados_inimigos.clear()
	derrotados.clear()
	ignorado = ""
	mensagem = ""


## Guarda o estado do mapa e marca qual luta abrir.
func iniciar(mapa: String, alvo: InimigoMapa, jogador: PersonagemExploracao, inimigos: Array) -> void:
	ativo = true
	voltando = false
	cena_retorno = mapa
	inimigo = alvo.name
	quantidade = alvo.quantidade_combate
	chefe = alvo.eh_chefe
	posicao_jogador = jogador.position
	direcao_jogador = jogador.direcao
	estados_inimigos.clear()
	for i in inimigos:
		estados_inimigos[i.name] = i.exportar_estado()


## Fim da luta: registra o resultado e volta ao mapa.
func concluir(vitoria: bool) -> void:
	if not ativo:
		return
	if vitoria:
		derrotados.append(chave(cena_retorno, inimigo))
		if chefe:
			mensagem = "O Rei Tritão foi derrotado!"
		else:
			mensagem = "Vitória! O inimigo foi removido e as recompensas foram aplicadas."
	else:
		ignorado = inimigo
		mensagem = "O grupo retornou ao mapa após a batalha."
	ativo = false
	voltando = true
	get_tree().change_scene_to_file(cena_retorno)


## Sai da luta pelo menu principal: nada de voltar ao mapa.
func cancelar() -> void:
	ativo = false
	voltando = false


func foi_derrotado(mapa: String, nome: String) -> bool:
	return derrotados.has(chave(mapa, nome))


static func chave(mapa: String, nome: String) -> String:
	return "%s:%s" % [mapa, nome]
