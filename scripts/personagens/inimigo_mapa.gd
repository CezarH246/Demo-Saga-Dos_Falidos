class_name InimigoMapa
extends CharacterBody3D
## Inimigo no mapa de exploração HD-2D (equivale a InimigoPeixe / ReiTritaoMapa
## do protótipo em Python, InimigoPersonagem.py).
##
## Patrulha só em um eixo (horizontal = X, vertical = Z/profundidade) e inverte
## o sentido quando bate em algo ou chega ao fim do alcance. Quando o grupo
## encosta na AreaEncontro, avisa o mapa, que abre a batalha.
##
## Cena base: scenes/personagens/inimigos_mapa/inimigo_mapa_base.tscn
##   InimigoMapa (CharacterBody3D)
##   ├─ Sprite        (AnimatedSprite3D em pé, virado para a câmera)
##   ├─ Sombra
##   ├─ Colisao
##   └─ AreaEncontro  (Area3D: tocar aqui abre a luta)
## Cada tipo (peixe, Rei Tritão...) é uma cena herdada dela.

signal jogador_encostou(inimigo: InimigoMapa)
signal jogador_saiu(inimigo: InimigoMapa)

enum Eixo { HORIZONTAL, VERTICAL }

@export_group("Patrulha")
## HORIZONTAL anda em X (esquerda/direita); VERTICAL anda em Z (fundo/frente).
@export var eixo: Eixo = Eixo.HORIZONTAL
## Unidades do mundo por segundo (0 = fica parado, como o Rei Tritão).
@export var velocidade: float = 1.8
## Distância máxima a partir do ponto inicial (0 = só inverte ao bater em algo).
@export var alcance: float = 6.0
## Direção para onde olha quando está parado.
@export_enum("leste", "oeste", "norte", "sul") var direcao_parado: String = "oeste"

@export_group("Batalha")
## Quantos inimigos sorteados aparecem na luta (o protótipo usa 3).
@export var quantidade_combate: int = 3
## Luta única contra o Rei Tritão, sozinho.
@export var eh_chefe: bool = false
## Só aparece depois que todos os inimigos comuns do mapa forem derrotados.
@export var aparece_quando_mapa_limpo: bool = false

## 1 ou -1: sentido atual da patrulha no eixo.
var sentido: int = 1
## Onde a patrulha começou (o alcance conta a partir daqui).
var origem: Vector3

@onready var sprite: AnimatedSprite3D = $Sprite
@onready var area_encontro: Area3D = $AreaEncontro


func _ready() -> void:
	origem = position
	area_encontro.body_entered.connect(_ao_entrar)
	area_encontro.body_exited.connect(_ao_sair)
	_animar(Vector3.ZERO)


func _physics_process(delta: float) -> void:
	if not visible or velocidade <= 0.0:
		_animar(Vector3.ZERO)
		return
	var direcao := Vector3(sentido, 0, 0) if eixo == Eixo.HORIZONTAL else Vector3(0, 0, sentido)
	# Ao tocar numa árvore, pedra ou borda, o inimigo inverte a patrulha (como no protótipo).
	if move_and_collide(direcao * velocidade * delta) != null:
		sentido *= -1
	elif alcance > 0.0:
		var andado := (position - origem).x if eixo == Eixo.HORIZONTAL else (position - origem).z
		if andado > alcance:
			sentido = -1
		elif andado < 0.0:
			sentido = 1
	_animar(direcao)


## Guarda posição e sentido (para voltar igual depois da batalha).
func exportar_estado() -> Dictionary:
	return {"posicao": position, "sentido": sentido, "origem": origem}


func importar_estado(estado: Dictionary) -> void:
	position = estado.get("posicao", position)
	sentido = estado.get("sentido", sentido)
	origem = estado.get("origem", origem)


## Aparece/some do mapa (o chefe fica escondido até o mapa ser limpo).
func ativar(ligado: bool) -> void:
	visible = ligado
	area_encontro.set_deferred("monitoring", ligado)
	$Colisao.set_deferred("disabled", not ligado)


func _animar(direcao: Vector3) -> void:
	var nome := "parado_" + direcao_parado
	if direcao != Vector3.ZERO:
		var lado := PersonagemExploracao.direcao_de(Vector2(direcao.x, direcao.z))
		nome = "andando_" + lado
		if not sprite.sprite_frames.has_animation(nome):
			nome = "parado_" + lado
	if sprite.sprite_frames.has_animation(nome) and sprite.animation != nome:
		sprite.play(nome)
	elif not sprite.is_playing():
		sprite.play()


func _ao_entrar(corpo: Node3D) -> void:
	if corpo is PersonagemExploracao and visible:
		jogador_encostou.emit(self)


func _ao_sair(corpo: Node3D) -> void:
	if corpo is PersonagemExploracao:
		jogador_saiu.emit(self)
