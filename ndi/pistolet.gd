extends Node
## Le ChronoScan amélioré : touche U pour l'améliorer (20 jetons),
## puis F pour tirer un laser qui détruit les murs fragiles.
## Les jetons se gagnent en scannant les œuvres ou en misant au casino.

const COUT := 10
const PORTEE := 40.0

var ameliore := false

var _ui: CanvasLayer
var _panneau: PanelContainer
var _lbl_texte: Label
var _btn_acheter: Button
var _lbl_aide: Label
var _lbl_message: Label


func _ready() -> void:
	add_to_group("pistolet")
	_creer_interface()


func _process(_delta: float) -> void:
	var libre := _joueur_actif()
	_lbl_aide.visible = libre and not _panneau.visible
	if ameliore:
		_lbl_aide.text = "F : tirer (pistolet amélioré)"
	else:
		_lbl_aide.text = "U : améliorer le pistolet (%d jetons — vous en avez %d)" % [COUT, _jetons()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_U and (_joueur_actif() or _panneau.visible):
			_basculer_panneau()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_F and _joueur_actif():
			_tirer()
			get_viewport().set_input_as_handled()
			return


func _joueur_actif() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	var j := cam.get_parent()
	return j != null and j.is_physics_processing()


func _jetons() -> int:
	var v = get_tree().get_first_node_in_group("visite")
	return v.jetons if v else 0


# ================================================================ amélioration

func _basculer_panneau() -> void:
	_panneau.visible = not _panneau.visible
	var cam := get_viewport().get_camera_3d()
	var j = cam.get_parent() if cam else null
	if _panneau.visible:
		_maj_panneau()
		if j:
			j.set_physics_process(false)
			j.set("velocity", Vector3.ZERO)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_btn_acheter.grab_focus()
	else:
		if j:
			j.set_physics_process(true)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _maj_panneau() -> void:
	var j := _jetons()
	if ameliore:
		_lbl_texte.text = "Votre ChronoScan est déjà amélioré !\nAppuyez sur F pour tirer sur les murs fragiles."
		_btn_acheter.disabled = true
		_btn_acheter.text = "Déjà amélioré"
	elif j >= COUT:
		_lbl_texte.text = "Amélioration « Laser destructeur » : votre pistolet pourra détruire\nles murs fragiles du musée et ouvrir des raccourcis.\n\nPrix : %d jetons — vous en avez %d." % [COUT, j]
		_btn_acheter.disabled = false
		_btn_acheter.text = "Acheter (%d jetons)" % COUT
	else:
		_lbl_texte.text = "Amélioration « Laser destructeur » : %d jetons.\nVous en avez %d : il vous en manque %d.\n\nPour gagner des jetons :\n• scannez les œuvres du musée (E) : +1 jeton par œuvre\n• misez au blackjack de NOVA, au casino" % [COUT, j, COUT - j]
		_btn_acheter.disabled = true
		_btn_acheter.text = "Pas assez de jetons"


func _acheter() -> void:
	var v = get_tree().get_first_node_in_group("visite")
	if ameliore or v == null or v.jetons < COUT:
		return
	v.ajouter_jetons(-COUT)
	ameliore = true
	_son("jackpot")
	_maj_panneau()
	_message("PISTOLET AMÉLIORÉ ! Appuyez sur F pour détruire les murs fragiles.")
	_basculer_panneau()


# ================================================================ tir

func _tirer() -> void:
	if not ameliore:
		_message("Pistolet non amélioré : appuyez sur U (%d jetons)." % COUT)
		return
	var cam := get_viewport().get_camera_3d()
	var depart := cam.global_transform.origin
	var direction := -cam.global_transform.basis.z
	var arrivee := depart + direction * PORTEE
	var requete := PhysicsRayQueryParameters3D.create(depart, arrivee)
	var j := cam.get_parent()
	if j is CollisionObject3D:
		requete.exclude = [(j as CollisionObject3D).get_rid()]
	var res := cam.get_world_3d().direct_space_state.intersect_ray(requete)
	var point := arrivee
	if not res.is_empty():
		point = res["position"]
		var cible = res["collider"]
		if cible and cible.has_method("casser"):
			cible.casser(direction)
			_son("explosion")
			var nuit = get_tree().get_first_node_in_group("nuit")
			if nuit and nuit.en_cours:
				nuit.mur_detruit()
			else:
				_message("Mur fragile détruit : raccourci ouvert !")
		elif cible is CSGShape3D and abs((res["normal"] as Vector3).y) < 0.5 \
				and abs(point.x) < 19.5 and abs(point.z) < 19.5:
			# seulement les murs intérieurs (pas le sol, le plafond, ni les murs extérieurs du musée)
			var nuit = get_tree().get_first_node_in_group("nuit")
			if nuit and nuit.en_cours:
				nuit.mur_porteur()
			else:
				_son("ricochet")
				_message("Ce mur est trop solide...")
	_son("laser")
	_laser(depart + direction * 0.4 - cam.global_transform.basis.y * 0.15, point)


func _laser(a: Vector3, b: Vector3) -> void:
	var longueur := a.distance_to(b)
	if longueur < 0.05:
		return
	var rayon := MeshInstance3D.new()
	var forme := CylinderMesh.new()
	forme.top_radius = 0.02
	forme.bottom_radius = 0.02
	forme.height = longueur
	forme.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 0.3, 0.2, 0.9)
	forme.material = mat
	rayon.mesh = forme
	get_tree().current_scene.add_child(rayon)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if abs(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	rayon.global_transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	var tw := rayon.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.tween_callback(rayon.queue_free)


func _son(nom: String) -> void:
	var sons = get_tree().get_first_node_in_group("sons")
	if sons:
		sons.jouer(nom)


# ================================================================ interface

func _message(t: String) -> void:
	_lbl_message.text = t
	_lbl_message.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(_lbl_message, "modulate:a", 0.0, 0.6)


func _creer_interface() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 13
	add_child(_ui)

	_lbl_aide = _texte(17, Color(1, 0.75, 0.45))
	_lbl_aide.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lbl_aide.offset_left = -400
	_lbl_aide.offset_right = 400
	_lbl_aide.offset_top = -44
	_lbl_aide.offset_bottom = -14
	_ui.add_child(_lbl_aide)

	_lbl_message = _texte(26, Color(1, 0.6, 0.35))
	_lbl_message.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_message.offset_left = -500
	_lbl_message.offset_right = 500
	_lbl_message.offset_top = 90
	_lbl_message.offset_bottom = 140
	_lbl_message.modulate.a = 0.0
	_ui.add_child(_lbl_message)

	_panneau = PanelContainer.new()
	_panneau.set_anchors_preset(Control.PRESET_CENTER)
	_panneau.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panneau.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panneau.custom_minimum_size = Vector2(640, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.05, 0.03, 0.96)
	st.border_color = Color(1, 0.5, 0.2)
	st.set_border_width_all(3)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(26)
	_panneau.add_theme_stylebox_override("panel", st)
	_panneau.visible = false
	_ui.add_child(_panneau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_panneau.add_child(v)
	v.add_child(_texte(32, Color(1, 0.6, 0.3), "ATELIER DU CHRONOSCAN"))
	_lbl_texte = _texte(19, Color.WHITE)
	v.add_child(_lbl_texte)
	var rangee := HBoxContainer.new()
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", 14)
	v.add_child(rangee)
	_btn_acheter = _bouton("Acheter")
	_btn_acheter.pressed.connect(_acheter)
	rangee.add_child(_btn_acheter)
	var fermer := _bouton("Fermer (U)")
	fermer.pressed.connect(_basculer_panneau)
	rangee.add_child(fermer)


func _texte(taille: int, couleur: Color, t := "") -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bouton(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(240, 50)
	b.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.2, 0.1, 0.05)
	normal.border_color = Color(1, 0.5, 0.2)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Color(0.35, 0.18, 0.08)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(1, 1, 0.3)
	focus.set_border_width_all(4)
	focus.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", focus)
	return b
