@tool
extends Node3D
## Deixa um modelo do Ludo com cara de pintura/pixel art em vez de "massinha":
## - reduz as texturas para `resolucao` e usa filtro Nearest (pixels nitidos);
## - tira o brilho de plastico (rugosidade alta, especular baixo).
## Anexe na raiz do modelo instanciado. resolucao = 0 mantem a textura original.

@export_range(0, 2048, 64) var resolucao := 256:
	set(v):
		resolucao = v
		if is_inside_tree(): _aplicar()
@export_range(0.0, 1.0) var rugosidade := 1.0
@export_range(0.0, 1.0) var especular := 0.15

static var _cache := {}  # textura original + resolucao -> textura reduzida (compartilhada entre copias)

func _ready() -> void:
	_aplicar()

func _aplicar() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if base == null:
				continue
			var mat := base.duplicate() as BaseMaterial3D
			mat.roughness = rugosidade
			mat.metallic = 0.0
			mat.metallic_specular = especular
			if resolucao > 0:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				mat.albedo_texture = _reduzir(mat.albedo_texture)
			mi.set_surface_override_material(i, mat)

func _reduzir(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var chave := "%s|%d" % [tex.get_rid(), resolucao]
	if _cache.has(chave):
		return _cache[chave]
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	var lado := maxi(img.get_width(), img.get_height())
	if lado > resolucao:
		var f := float(resolucao) / lado
		img.resize(maxi(1, int(img.get_width() * f)), maxi(1, int(img.get_height() * f)), Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps()
	var nova := ImageTexture.create_from_image(img)
	_cache[chave] = nova
	return nova
