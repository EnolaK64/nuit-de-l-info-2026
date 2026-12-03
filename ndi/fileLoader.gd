class_name FileLoader

var base_dir: String

func _init(p_base_dir: String = "res://") -> void:
	base_dir = p_base_dir

func load_json(relative_path: String) -> Variant:
	var full_path := base_dir.path_join(relative_path)

	if not FileAccess.file_exists(full_path):
		push_error("FileLoader: fichier introuvable -> " + full_path)
		return null

	var file := FileAccess.open(full_path, FileAccess.READ)
	if file == null:
		push_error("FileLoader: impossible d'ouvrir -> " + full_path)
		return null

	var content := file.get_as_text()
	file.close()

	var json := JSON.new()
	if json.parse(content) != OK:
		push_error("FileLoader: JSON invalide ligne %d -> %s" % [json.get_error_line(), json.get_error_message()])
		return null

	return json.data

func load_many(entries: Dictionary) -> Dictionary:
	var results: Dictionary = {}
	for key in entries.keys():
		results[key] = load_json(str(entries[key]))
	return results
