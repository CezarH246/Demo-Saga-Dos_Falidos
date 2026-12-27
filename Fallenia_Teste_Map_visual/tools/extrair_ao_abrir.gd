@tool
extends Node
# Abre a cena tools/ExtrairAnimacoes.tscn no editor para extrair os zips de res://_importar.

func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	var base := ProjectSettings.globalize_path("res://")
	var total := 0
	for nome in DirAccess.get_files_at(base + "_importar"):
		if not nome.ends_with(".zip"):
			continue
		var zip := ZIPReader.new()
		if zip.open(base + "_importar/" + nome) != OK:
			push_error("Nao abriu " + nome)
			continue
		for arq in zip.get_files():
			if arq.ends_with("/"):
				continue
			var destino: String = base + arq if arq.begins_with("assets/") else base + "docs/" + arq.get_file()
			DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
			var f := FileAccess.open(destino, FileAccess.WRITE)
			f.store_buffer(zip.read_file(arq))
			f.close()
			total += 1
		zip.close()
	print("EXTRAIDO: ", total, " arquivos")
	EditorInterface.get_resource_filesystem().scan()
