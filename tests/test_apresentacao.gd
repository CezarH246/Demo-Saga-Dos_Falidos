@tool
extends SuiteTeste
## Apresentação da batalha: animações/efeitos citados nos dados existem,
## cada personagem tem sua cena e a arena tem as posições certas.

const HEROIS := ["cezar", "guilherme", "lucas"]
const INIMIGOS := [
	"cantor_dos_rios", "trita_das_nevoas", "biomante_bentico", "seguidor_de_harkbal",
	"mestre_do_tridente_perolado", "elite_da_raiz_profunda", "mergulhadora_da_caverna",
	"mergulhadora_celeste", "nicanzil", "rei_tritao",
]


func suite_name() -> String:
	return "apresentacao_etapa4"


func _efeitos() -> SpriteFrames:
	return load("res://data/sprites/efeitos.tres") as SpriteFrames


func test_herois_tem_sprites_e_animacoes_das_habilidades() -> void:
	var efeitos := _efeitos()
	assert_true(efeitos != null, "efeitos.tres carrega")
	for id in HEROIS:
		var h := load("res://data/heroes/%s.tres" % id) as HeroData
		assert_true(h.sprite_frames != null, "%s tem sprite_frames" % id)
		assert_true(h.sprite_frames.has_animation(&"idle"), "%s tem idle" % id)
		assert_true(h.sprite_frames.has_animation(&"ultimate_pronta"), "%s tem ultimate_pronta" % id)
		for hab: SkillData in [h.ataque_basico, h.habilidade_especial, h.segunda_habilidade, h.ultimate]:
			assert_true(h.sprite_frames.has_animation(hab.animacao), "%s: animacao '%s' existe" % [hab.nome, hab.animacao])
			for fx in [hab.efeito_origem, hab.projetil, hab.efeito_alvo]:
				if fx != &"":
					assert_true(efeitos.has_animation(fx), "%s: efeito '%s' existe" % [hab.nome, fx])
			if hab.usa_dash:
				assert_true(h.sprite_frames.has_animation(&"dash"), "%s: tem dash" % id)


## O ataque básico do mago é o GIF que o dono do projeto indicou:
## assets/personagens/Guilherme_Protagonista/ataque-basico/
## pixellab-Create-a-smooth-and-powerful-e-...gif (41 quadros, o mago conjurando
## a bola de fogo), extraído para assets/battle/fx/guilherme_habilidade/.
func test_ataque_basico_do_mago_usa_a_arte_da_bola_de_fogo() -> void:
	var guilherme := load("res://data/sprites/guilherme.tres") as SpriteFrames
	assert_eq(guilherme.get_frame_count(&"ataque"), 41, "mago: ataque básico com os 41 quadros do GIF")
	assert_true(
		guilherme.get_frame_texture(&"ataque", 0).resource_path.contains("guilherme_habilidade"),
		"mago: os quadros do ataque básico vêm do GIF da bola de fogo")
	var hab := load("res://data/skills/guilherme_ataque_basico.tres") as SkillData
	assert_eq(hab.animacao, &"ataque", "o ataque básico do mago usa a animação 'ataque'")


func test_inimigos_tem_idle_e_efeito_de_ataque() -> void:
	var efeitos := _efeitos()
	for id in INIMIGOS:
		var e := load("res://data/enemies/%s.tres" % id) as EnemyData
		assert_true(e.sprite_frames != null, "%s tem sprite_frames" % id)
		assert_true(e.sprite_frames.has_animation(&"idle"), "%s tem idle" % id)
		assert_true(efeitos.has_animation(e.efeito_ataque), "%s: efeito de ataque existe" % id)


func test_cada_heroi_tem_sua_cena_com_a_ficha_certa() -> void:
	for id in HEROIS:
		var caminho := "res://scenes/personagens/herois/%s.tscn" % id
		assert_true(ResourceLoader.exists(caminho), caminho)
		var ator := (load(caminho) as PackedScene).instantiate() as AtorHeroi
		assert_true(ator != null, "%s é um AtorHeroi" % id)
		assert_eq(ator.ficha.resource_path, "res://data/heroes/%s.tres" % id)
		assert_true(ator.has_node("Corpo") and ator.has_node("Sombra"), "%s tem Corpo e Sombra" % id)
		ator.free()


func test_cada_inimigo_tem_sua_cena_com_a_ficha_certa() -> void:
	for id in INIMIGOS:
		var caminho := "res://scenes/personagens/inimigos/%s.tscn" % id
		assert_true(ResourceLoader.exists(caminho), caminho)
		var ator := (load(caminho) as PackedScene).instantiate() as AtorInimigo
		assert_true(ator != null, "%s é um AtorInimigo" % id)
		assert_eq(ator.ficha.resource_path, "res://data/enemies/%s.tres" % id)
		ator.free()


func test_arena_tem_posicoes_de_herois_e_inimigos() -> void:
	var arena := (load("res://scenes/mapas/batalha/arena_docas.tscn") as PackedScene).instantiate()
	for nome in ["Guilherme", "Cezar", "Lucas"]:
		var m := arena.get_node_or_null("Posicoes/Herois/" + nome) as Marker3D
		assert_true(m != null, "marcador do herói " + nome)
		assert_true(m.position.x < 0.0, "heróis ficam à esquerda")
	for nome in ["Inimigo1", "Inimigo2", "Inimigo3", "Chefe"]:
		var m := arena.get_node_or_null("Posicoes/Inimigos/" + nome) as Marker3D
		assert_true(m != null, "marcador " + nome)
		assert_true(m.position.x > 0.0, "inimigos ficam à direita")
	assert_true(arena.get_node("Camera") is Camera3D)
	arena.free()


func test_duracoes_das_animacoes_batem_com_o_prototipo() -> void:
	var cezar := load("res://data/sprites/cezar.tres") as SpriteFrames
	var guilherme := load("res://data/sprites/guilherme.tres") as SpriteFrames
	# 10 quadros a 12,5 fps = 0,8 s; 98 quadros a 30 fps = 3,27 s; 81 quadros a 16,67 fps = 4,86 s.
	assert_true(absf(AtorBatalha.duracao_anim(cezar, &"ataque") - 0.8) < 0.05, "ataque do Cezar ~0,8 s")
	assert_true(absf(AtorBatalha.duracao_anim(cezar, &"ultimate_px") - 4.86) < 0.1, "ultimate do Cezar ~4,86 s")
	assert_true(absf(AtorBatalha.duracao_anim(guilherme, &"ultimate") - 3.27) < 0.1, "ultimate do Guilherme ~3,27 s")
	assert_eq(AtorBatalha.duracao_anim(cezar, &"nao_existe"), 0.0)


func test_direcoes_da_exploracao() -> void:
	assert_eq(PersonagemExploracao.direcao_de(Vector2.RIGHT), "leste")
	assert_eq(PersonagemExploracao.direcao_de(Vector2.DOWN), "sul")
	assert_eq(PersonagemExploracao.direcao_de(Vector2.LEFT), "oeste")
	assert_eq(PersonagemExploracao.direcao_de(Vector2.UP), "norte")
	assert_eq(PersonagemExploracao.direcao_de(Vector2(1, -1)), "nordeste")
	assert_eq(PersonagemExploracao.direcao_de(Vector2(-1, 1)), "sudoeste")
