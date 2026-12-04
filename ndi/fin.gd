extends Area3D
## Zone placée dans la porte de sortie : quand le joueur la traverse,
## on affiche le bilan de la visite (pourcentage d'œuvres scannées + jetons).

@export var retour_dans_musee := Vector3(-5, 1, 18)   ## où replacer le joueur s'il continue la visite

var _ui: CanvasLayer
var _joueur: Node3D = null
var _lbl_pourcent: Label
var _barre: ProgressBar
var _lbl_oeuvres: Label
var _lbl_jetons: Label
var _lbl_rang: Label
var _lbl_message: Label
var _btn_continuer: Button


func _ready() -> void:
	body_entered.connect(_sur_entree)
	_creer_interface()


func _sur_entree(corps: Node3D) -> void:
	if _ui.visible:
		return
	if not (corps is CharacterBody3D and corps.has_node("Camera3D")):
		return
	_joueur = corps
	# En mode « Nuit au musée », c'est le mode de jeu qui affiche la fin de partie
	var nuit = get_tree().get_first_node_in_group("nuit")
	if nuit and nuit.en_cours:
		nuit.terminer(true)
		return
	_afficher_bilan()


func _afficher_bilan() -> void:
	var scanner = get_tree().get_first_node_in_group("artwork_scanner")
	var visite = get_tree().get_first_node_in_group("visite")
	var scannees := 0
	var total := 0
	if scanner:
		scannees = scanner.get_scanned_count()
		total = scanner.get_total_count()
	var jetons := 0
	if visite:
		jetons = visite.jetons
	elif scanner:
		jetons = scanner.get_jetons()
	var pourcent := int(round(100.0 * scannees / total)) if total > 0 else 0

	_lbl_pourcent.text = "%d %%" % pourcent
	_barre.value = pourcent
	_lbl_oeuvres.text = "%d œuvre%s scannée%s sur %d" % [scannees, "s" if scannees > 1 else "", "s" if scannees > 1 else "", total]
	_lbl_jetons.text = "%d jeton%s" % [jetons, "s" if jetons > 1 else ""]

	if pourcent >= 100:
		_lbl_rang.text = "Rang : Maître du musée"
		_lbl_message.text = "Vous avez découvert toutes les inventions de 2026 à 2046. Le futur n'a plus de secret pour vous !"
	elif pourcent >= 67:
		_lbl_rang.text = "Rang : Conservateur"
		_lbl_message.text = "Presque tout vu ! Il reste encore quelques inventions à scanner."
	elif pourcent >= 34:
		_lbl_rang.text = "Rang : Visiteur curieux"
		_lbl_message.text = "Une belle visite, mais beaucoup d'œuvres vous attendent encore."
	else:
		_lbl_rang.text = "Rang : Visiteur pressé"
		_lbl_message.text = "Vous êtes passé un peu vite... Visez les tableaux et appuyez sur E pour les scanner !"
	_btn_continuer.visible = pourcent < 100

	# On met le joueur en pause et on libère la souris
	if _joueur:
		_joueur.set_physics_process(false)
		_joueur.set("velocity", Vector3.ZERO)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui.visible = true
	if _btn_continuer.visible:
		_btn_continuer.grab_focus()
	else:
		_ui.get_node("Panneau/Colonne/Boutons/Rejouer").grab_focus()


func _continuer() -> void:
	_ui.visible = false
	if _joueur:
		_joueur.global_position = retour_dans_musee
		_joueur.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _rejouer() -> void:
	_ui.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()


func _quitter() -> void:
	get_tree().quit()


# ---------------------------------------------------------------- interface

func _creer_interface() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	_ui.visible = false
	add_child(_ui)

	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, 0.8)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(voile)

	var panneau := PanelContainer.new()
	panneau.name = "Panneau"
	panneau.set_anchors_preset(Control.PRESET_CENTER)
	panneau.custom_minimum_size = Vector2(760, 0)
	panneau.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panneau.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.05, 0.04, 0.97)
	style.border_color = Color(0.85, 0.66, 0.25)
	style.set_border_width_all(4)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(34)
	panneau.add_theme_stylebox_override("panel", style)
	_ui.add_child(panneau)

	var colonne := VBoxContainer.new()
	colonne.name = "Colonne"
	colonne.add_theme_constant_override("separation", 14)
	panneau.add_child(colonne)

	colonne.add_child(_texte("FIN DE LA VISITE", 44, Color(0.95, 0.78, 0.35)))
	colonne.add_child(_texte("Musée des inventions 2026 – 2046", 20, Color(0.75, 0.7, 0.62)))

	_lbl_pourcent = _texte("0 %", 72, Color.WHITE)
	colonne.add_child(_lbl_pourcent)

	_barre = ProgressBar.new()
	_barre.custom_minimum_size = Vector2(0, 26)
	_barre.show_percentage = false
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(0.2, 0.17, 0.14)
	fond.set_corner_radius_all(6)
	var plein := StyleBoxFlat.new()
	plein.bg_color = Color(0.85, 0.66, 0.25)
	plein.set_corner_radius_all(6)
	_barre.add_theme_stylebox_override("background", fond)
	_barre.add_theme_stylebox_override("fill", plein)
	colonne.add_child(_barre)

	_lbl_oeuvres = _texte("", 26, Color(0.9, 0.88, 0.82))
	colonne.add_child(_lbl_oeuvres)
	_lbl_jetons = _texte("", 30, Color(1, 0.85, 0.3))
	colonne.add_child(_lbl_jetons)
	_lbl_rang = _texte("", 28, Color(0.45, 0.95, 1))
	colonne.add_child(_lbl_rang)
	_lbl_message = _texte("", 20, Color(0.8, 0.78, 0.72))
	_lbl_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	colonne.add_child(_lbl_message)

	var boutons := HBoxContainer.new()
	boutons.name = "Boutons"
	boutons.alignment = BoxContainer.ALIGNMENT_CENTER
	boutons.add_theme_constant_override("separation", 16)
	colonne.add_child(boutons)
	_btn_continuer = _bouton("Continuer la visite")
	_btn_continuer.pressed.connect(_continuer)
	boutons.add_child(_btn_continuer)
	var rejouer := _bouton("Rejouer")
	rejouer.name = "Rejouer"
	rejouer.pressed.connect(_rejouer)
	boutons.add_child(rejouer)
	var quitter := _bouton("Quitter")
	quitter.pressed.connect(_quitter)
	boutons.add_child(quitter)


func _texte(t: String, taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	return l


func _bouton(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(220, 54)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.15, 0.11, 0.08)
	normal.border_color = Color(0.85, 0.66, 0.25)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Color(0.25, 0.19, 0.12)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(1, 1, 0.3)
	focus.set_border_width_all(5)
	focus.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", focus)
	return b
