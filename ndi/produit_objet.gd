extends StaticBody3D
## Un produit Decathlon posé dans le musée (le vélo, le tas de chaussettes...).
## Quand le joueur le vise et appuie sur E (ou clic), la fiche produit caméléon s'ouvre.

@export_file("*.json") var fiche := "res://json/velo.json"   ## le JSON Decathlon du produit

var active := false   # utilisé par le viseur du joueur (jaune = utilisable)


func interagir() -> void:
	var ui = get_tree().get_first_node_in_group("fiche_produit")
	if ui:
		ui.ouvrir(fiche)
