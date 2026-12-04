extends StaticBody3D
## Un pan de mur fragile (fines fissures) : le pistolet amélioré le fait voler en éclats
## et ouvre un raccourci. Il se répare au début de chaque partie « Nuit au musée ».

@export var nb_eclats := 20

var casse := false


func _ready() -> void:
	add_to_group("mur_fragile")


func casser(direction := Vector3.FORWARD) -> void:
	if casse:
		return
	casse = true
	var maillage := get_node_or_null("Mesh") as MeshInstance3D
	var taille := Vector3(2, 3, 0.45)
	var matiere: Material = null
	if maillage:
		if maillage.mesh is BoxMesh:
			taille = (maillage.mesh as BoxMesh).size
		matiere = maillage.get_surface_override_material(0)
		maillage.visible = false
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col:
		col.set_deferred("disabled", true)
	var scene := get_tree().current_scene
	for i in nb_eclats:
		var eclat := RigidBody3D.new()
		eclat.collision_layer = 2      # le joueur ne bute pas dessus
		eclat.collision_mask = 1       # mais ils tombent sur le sol et rebondissent sur les murs
		var cote := randf_range(0.2, 0.45)
		var forme := BoxShape3D.new()
		forme.size = Vector3(cote, cote, cote * 0.6)
		var c := CollisionShape3D.new()
		c.shape = forme
		eclat.add_child(c)
		var m := MeshInstance3D.new()
		var boite := BoxMesh.new()
		boite.size = forme.size
		m.mesh = boite
		if matiere:
			m.set_surface_override_material(0, matiere)
		eclat.add_child(m)
		scene.add_child(eclat)
		var local := Vector3(randf_range(-0.5, 0.5) * taille.x, randf_range(-0.45, 0.45) * taille.y, randf_range(-0.5, 0.5) * taille.z)
		eclat.global_position = global_transform * local
		eclat.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		eclat.apply_central_impulse(direction * randf_range(2.0, 5.0) + Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 3.0), randf_range(-1.5, 1.5)))
		eclat.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		get_tree().create_timer(4.0).timeout.connect(eclat.queue_free)


func reparer() -> void:
	casse = false
	var maillage := get_node_or_null("Mesh") as MeshInstance3D
	if maillage:
		maillage.visible = true
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col:
		col.set_deferred("disabled", false)
