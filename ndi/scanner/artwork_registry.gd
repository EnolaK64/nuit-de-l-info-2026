class_name ArtworkRegistry
extends RefCounted

const INNOVATIONS_PATH := "res://json/innovations.json"
const HITBOX_COLLISION_LAYER := 4

const NODE_TO_ID := {
	"TableauChatTartine": "chat_tartine",
	"TableauSalleDuTemps": "salle_du_temps",
	"TableauTrouBlanc": "trou_blanc",
	"PortailInterspatial": "portail_interspatial",
	"TableauPuce": "puce_intracranienne",
	"TableauImplantOeil": "implant_oeil",
	"TableauAscenseurSpatial": "ascenseur_spatial",
	"TableauSphereDyson": "sphere_dyson",
	"TableauSingularite": "singularite_ia",
	"TableauTraducteur": "traducteur_universel",
	"TableauVoyageInterstellaire": "voyage_interstellaire",
	"TableauVieExtraterrestre": "vie_extraterrestre",
	"TableauMeteo": "meteo",
	"TableauAntigravite": "antigravite",
	"TableauChaussettes": "chaussettes_jumelles",
	"TableauFrigo": "frigo_negociateur",
	"TableauRoue": "la_roue",
	"TableauPansement": "pansement_reparateur",
	"TableauOrganes": "organes_imprimes",
	"TableauFermeVerticale": "ferme_verticale",
	"TableauImprimanteRepas": "imprimante_repas",
	"TableauRouteSolaire": "route_solaire",
	"TableauVilleSousMarine": "ville_sous_marine",
	"TableauAspirateurCO2": "aspirateur_co2",
	"TableauBacterie": "bacterie_anti_plastique",
	"TableauRobotDomestique": "robot_domestique",
	"TableauExosquelette": "exosquelette",
	"TableauRealiteVirtuelle": "realite_virtuelle_totale",
	"TableauConcertHolo": "concert_holographique",
}

var _artworks: Dictionary = {}


func _init() -> void:
	_load_innovations()


func _load_innovations() -> void:
	_artworks.clear()
	var file := FileAccess.open(INNOVATIONS_PATH, FileAccess.READ)
	if file == null:
		push_error("ArtworkRegistry: impossible d'ouvrir %s" % INNOVATIONS_PATH)
		return

	var raw_text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ArtworkRegistry: JSON invalide dans %s" % INNOVATIONS_PATH)
		return

	var items: Variant = parsed.get("innovations", [])
	if typeof(items) != TYPE_ARRAY:
		push_error("ArtworkRegistry: champ 'innovations' manquant ou invalide")
		return

	for entry in items:
		if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
			var artwork_id := String(entry["id"])
			_artworks[artwork_id] = entry


func get_artwork(artwork_id: String) -> Dictionary:
	return _artworks.get(artwork_id, {})


func get_total_count() -> int:
	return NODE_TO_ID.size()


func setup_painting_hitboxes(scene_root: Node) -> int:
	if scene_root == null:
		return 0
	return _setup_recursive(scene_root)


func _setup_recursive(node: Node) -> int:
	var created := 0

	if node is Sprite3D:
		var sprite := node as Sprite3D
		var node_name := String(sprite.name)
		if NODE_TO_ID.has(node_name) and not sprite.has_node("ScanHitbox"):
			var artwork_id: String = NODE_TO_ID[node_name]
			_attach_hitbox(sprite, artwork_id)
			created += 1

	for child in node.get_children():
		created += _setup_recursive(child)

	return created


func _attach_hitbox(sprite: Sprite3D, artwork_id: String) -> void:
	var dims := Vector2(2.0, 2.0)
	if sprite.texture != null:
		dims = sprite.texture.get_size() * sprite.pixel_size

	var area := Area3D.new()
	area.name = "ScanHitbox"
	area.collision_layer = HITBOX_COLLISION_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("artwork_id", artwork_id)
	area.set_meta("artwork_sprite", sprite)

	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(dims.x, 0.1), maxf(dims.y, 0.1), 0.35)

	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape

	area.add_child(collider)
	sprite.add_child(area)
