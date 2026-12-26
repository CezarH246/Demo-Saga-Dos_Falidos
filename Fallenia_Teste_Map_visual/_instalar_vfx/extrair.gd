extends Node
# Extrai o zip do addon godot-3d-vfx para dentro do projeto (uso unico).
func _ready() -> void:
	var z := ZIPReader.new()
	if z.open("res://_instalar_vfx/vfx_addons.zip") != OK:
		print("VFX_INSTALL erro ao abrir zip")
		get_tree().quit()
		return
	var n := 0
	for f in z.get_files():
		if f.ends_with("/"):
			continue
		var destino := "res://" + f
		DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
		var arq := FileAccess.open(destino, FileAccess.WRITE)
		if arq == null:
			print("VFX_INSTALL falhou ", destino)
			continue
		arq.store_buffer(z.read_file(f))
		arq.close()
		n += 1
	z.close()
	print("VFX_INSTALL ok ", n, " arquivos")
	get_tree().quit()
