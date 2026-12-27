@tool
extends SuiteTeste
## Exploração: inimigos do mapa (como InimigoPeixe/ReiTritaoMapa do protótipo)
## e a ligação mapa -> batalha.

const MAPA := "res://scenes/mapas/exploracao/mapa_base.tscn"
const PEIXE := "res://scenes/personagens/inimigos_mapa/peixe.tscn"
const REI := "res://scenes/personagens/inimigos_mapa/rei_tritao_mapa.tscn"
const ENCONTRO := "res://scripts/mapas/encontro.gd"


func suite_name() -> String:
	return "exploracao"


func test_peixe_patrulha_e_abre_luta_com_tres() -> void:
	var p := (load(PEIXE) as PackedScene).instantiate()
	assert_eq(p.get_class(), "CharacterBody3D", "HD-2D: inimigo é um corpo 3D")
	assert_true(p.has_node("AreaEncontro") and p.has_node("Sprite") and p.has_node("Colisao") and p.has_node("Sombra"))
	var sprite := p.get_node("Sprite") as AnimatedSprite3D
	assert_eq(sprite.billboard, BaseMaterial3D.BILLBOARD_FIXED_Y, "sprite em pé virado para a câmera")
	var frames := sprite.sprite_frames
	for d in ["leste", "oeste", "norte", "sul"]:
		assert_true(frames.has_animation("andando_" + d), "andando_" + d)
	assert_eq(p.get("quantidade_combate"), 3)
	assert_false(p.get("eh_chefe"))
	assert_true(float(p.get("velocidade")) > 0.0)
	p.free()


func test_rei_tritao_fica_parado_e_e_chefe() -> void:
	var r := (load(REI) as PackedScene).instantiate()
	assert_true(r.get("eh_chefe"))
	assert_true(r.get("aparece_quando_mapa_limpo"))
	assert_eq(float(r.get("velocidade")), 0.0)
	assert_eq(r.get("quantidade_combate"), 1)
	r.free()


func test_mapa_tem_cezar_quatro_peixes_e_o_rei() -> void:
	var m := (load(MAPA) as PackedScene).instantiate()
	assert_true(m.has_node("Objetos/Cezar"))
	var peixes := 0
	for filho in m.get_node("Objetos/Inimigos").get_children():
		if String(filho.name).begins_with("Peixe"):
			peixes += 1
	assert_eq(peixes, 4, "quatro peixes, como em criar_inimigos_mapa_teste")
	assert_true(m.has_node("Objetos/Inimigos/ReiTritao"))
	# Camadas: o jogador (2) não esbarra nos inimigos (4); a área deles enxerga o jogador.
	assert_true(m.get_node("Camera") is Camera3D, "câmera 3D inclinada")
	assert_true(m.has_node("Cenario/Pilares"), "Covil do Rei Tritão: paredes de pedra")
	assert_true(m.get_node("Cenario/Pilares").get_child_count() > 10, "cenário com profundidade")
	assert_true(m.get_node("Cenario/Tochas").get_child_count() > 0, "covil com tochas")
	var cezar := m.get_node("Objetos/Cezar") as CollisionObject3D
	var area := m.get_node("Objetos/Inimigos/Peixe1/AreaEncontro") as Area3D
	assert_eq(cezar.collision_layer, 2)
	assert_true((area.collision_mask & cezar.collision_layer) != 0)
	m.free()


func test_cenario_respeita_a_quantidade_do_inimigo_do_mapa() -> void:
	var regras := BattleFactory.carregar_regras()
	assert_eq(BattleFactory.criar_cenario(5, regras, CombatRng.new(1), 2).size(), 2)
	assert_eq(BattleFactory.criar_cenario(5, regras, CombatRng.new(1)).size(), regras.inimigos_por_encontro)


func test_encontro_lembra_os_derrotados_e_reinicia() -> void:
	var e: Node = (load(ENCONTRO) as GDScript).new()
	e.derrotados.append(e.chave(MAPA, "Peixe1"))
	assert_true(e.foi_derrotado(MAPA, "Peixe1"))
	assert_false(e.foi_derrotado(MAPA, "Peixe2"))
	e.ignorado = "Peixe3"
	e.reiniciar()
	assert_false(e.foi_derrotado(MAPA, "Peixe1"), "EXPLORAR traz todos de volta")
	assert_eq(e.ignorado, "")
	e.free()
