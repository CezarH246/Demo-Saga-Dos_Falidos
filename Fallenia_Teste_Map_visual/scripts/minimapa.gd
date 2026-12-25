extends Control
## Mini mapa simples no canto da tela. Usa as imagens de layout do tt-rpg de
## cada regiao (1 imagem = 1 regiao inteira), posicionadas na grade 3x3 do
## mundo, e rola junto com o heroi, que fica sempre no centro como uma seta.

@export var alvo: NodePath                          ## heroi lider
@export var tamanho_regiao := Vector2(68.8, 38.4)
@export var mapas := {                              ## regiao -> imagem do layout
	"A3": preload("res://assets/mapas/A3/A3_referencia_ttrpg.png"),
}
@export var pixels_por_metro := 4.5                 ## zoom do mini mapa
@export var cor_fundo := Color(0.13, 0.2, 0.12, 0.92)
@export var cor_borda := Color(0.86, 0.74, 0.5, 1)
@export var cor_heroi := Color(1, 0.92, 0.55, 1)

func _process(_delta: float) -> void:
	queue_redraw()

func centro(nome: String) -> Vector2:
	var c := "ABC".find(nome[0])
	var r := int(nome.substr(1))
	return Vector2((c - 1) * tamanho_regiao.x, (r - 2) * tamanho_regiao.y)

func _draw() -> void:
	var meio := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), cor_fundo)
	var h := get_node_or_null(alvo) as Node3D
	if h == null:
		return
	var p := Vector2(h.global_position.x, h.global_position.z)
	for nome in mapas:
		var tex: Texture2D = mapas[nome]
		if tex == null:
			continue
		var canto := (centro(nome) - tamanho_regiao * 0.5 - p) * pixels_por_metro + meio
		draw_texture_rect(tex, Rect2(canto, tamanho_regiao * pixels_por_metro), false)
	# seta do heroi apontando para onde ele olha (8 direcoes da folha: 0 S, 1 SW, 2 W ...)
	var d: int = h.get("_direcao") if h.get("_direcao") != null else 0
	var ang := d * PI / 4.0
	var frente := Vector2(-sin(ang), cos(ang))
	var lado := Vector2(-frente.y, frente.x)
	var pts := PackedVector2Array([meio + frente * 9.0, meio - frente * 6.0 + lado * 6.0, meio - frente * 3.0, meio - frente * 6.0 - lado * 6.0])
	draw_colored_polygon(pts, cor_heroi)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.15, 0.1, 0.05), 1.5)
	# moldura
	draw_rect(Rect2(Vector2.ZERO, size), cor_borda, false, 3.0)
	draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(cor_borda, 0.35), false, 1.0)
