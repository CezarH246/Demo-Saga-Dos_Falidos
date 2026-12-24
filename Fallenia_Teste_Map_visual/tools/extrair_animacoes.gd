@tool
extends EditorScript
# Extrai os zips de res://_importar para dentro do projeto.
# Arquivos em assets/... vao para res://assets/...; os soltos (notas e escala) vao para res://docs/.
# Uso: abra este script no editor de scripts e rode com Arquivo > Executar (Ctrl+Shift+X).

func _run() -> void:
	var pasta := "res://_importar"
	var total := 0
	for nome in DirAccess.get_files_at(pasta):
		if not nome.ends_with(".zip"):
			continue
		var zip := ZIPReader.new()
		if zip.open(pasta + "/" + nome) != OK:
			push_error("Nao abriu " + nome)
			continue
		for arq in zip.get_files():
			if arq.ends_with("/"):
				continue
			var destino := "res://" + arq if arq.begins_with("assets/") else "res://docs/" + arq.get_file()
			DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
			var f := FileAccess.open(destino, FileAccess.WRITE)
			f.store_buffer(zip.read_file(arq))
			f.close()
			total += 1
		zip.close()
		print("Extraido: ", nome)
	print("Arquivos extraidos: ", total)
	EditorInterface.get_resource_filesystem().scan()
