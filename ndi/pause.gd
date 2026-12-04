extends Node
## Pause : touche P ou bouton « ⏸ Pause » en bas à gauche.
## Met tout le jeu en pause (chrono de la Nuit au musée, joueur, capteurs, sons)
## et ouvre un menu : Reprendre, Son, Plein écran, Quitter.

var _calque: CanvasLayer
var _bouton_pause: Button
var _voile: ColorRect
var _menu: PanelContainer
var _btn_son: Button
var _btn_ecran: Button
var _souris_avant := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	add_to_group("pause")
	process_mode = Node.PROCESS_MODE_ALWAYS   # continue de tourner quand le jeu est en pause
	_creer_interface()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P:
		basculer()
		get_viewport().set_input_as_handled()


func basculer() -> void:
	if get_tree().paused:
		reprendre()
	else:
		mettre_en_pause()


func mettre_en_pause() -> void:
	_souris_avant = Input.mouse_mode
	get_tree().paused = true
	_voile.visible = true
	_menu.visible = true
	_bouton_pause.visible = false
	_maj_textes()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var premier := _menu.get_child(0).get_child(1) as Button
	premier.grab_focus()


func reprendre() -> void:
	get_tree().paused = false
	_voile.visible = false
	_menu.visible = false
	_bouton_pause.visible = true
	Input.mouse_mode = _souris_avant if _souris_avant != Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_CAPTURED


func _basculer_son() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, not AudioServer.is_bus_mute(bus))
	var sons = get_tree().get_first_node_in_group("sons")
	if sons:
		sons.set("_muet", AudioServer.is_bus_mute(bus))   # reste synchro avec la touche M
	_maj_textes()


func _basculer_ecran() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	_maj_textes()


func _quitter() -> void:
	get_tree().quit()


func _maj_textes() -> void:
	var muet := AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))
	_btn_son.text = "Son : coupé" if muet else "Son : activé"
	_btn_ecran.text = "Mode fenêtre" if get_window().mode == Window.MODE_FULLSCREEN else "Plein écran"


# ================================================================ interface

func _creer_interface() -> void:
	_calque = CanvasLayer.new()
	_calque.layer = 50   # au-dessus de tout le reste
	add_child(_calque)

	# Petit bouton toujours visible en bas à gauche
	_bouton_pause = _bouton("⏸  Pause (P)", Vector2(150, 36), 15)
	_bouton_pause.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bouton_pause.offset_left = 16
	_bouton_pause.offset_top = -52
	_bouton_pause.offset_right = 166
	_bouton_pause.offset_bottom = -16
	_bouton_pause.focus_mode = Control.FOCUS_NONE
	_bouton_pause.pressed.connect(mettre_en_pause)
	_calque.add_child(_bouton_pause)

	_voile = ColorRect.new()
	_voile.color = Color(0, 0, 0, 0.6)
	_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voile.visible = false
	_calque.add_child(_voile)

	_menu = PanelContainer.new()
	_menu.set_anchors_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.custom_minimum_size = Vector2(380, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.03, 0.1, 0.95)
	st.border_color = Color(0.6, 0.4, 1)
	st.set_border_width_all(3)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(28)
	_menu.add_theme_stylebox_override("panel", st)
	_menu.visible = false
	_calque.add_child(_menu)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_menu.add_child(v)

	var titre := Label.new()
	titre.text = "PAUSE"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.add_theme_font_size_override("font_size", 40)
	titre.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	v.add_child(titre)

	var reprendre_btn := _bouton("Reprendre", Vector2(320, 52), 22)
	reprendre_btn.pressed.connect(reprendre)
	v.add_child(reprendre_btn)

	_btn_son = _bouton("Son", Vector2(320, 52), 22)
	_btn_son.pressed.connect(_basculer_son)
	v.add_child(_btn_son)

	_btn_ecran = _bouton("Plein écran", Vector2(320, 52), 22)
	_btn_ecran.pressed.connect(_basculer_ecran)
	v.add_child(_btn_ecran)

	if not OS.has_feature("web"):   # pas de « Quitter » dans le navigateur
		var quitter_btn := _bouton("Quitter le jeu", Vector2(320, 52), 22)
		quitter_btn.pressed.connect(_quitter)
		v.add_child(quitter_btn)

	var aide := Label.new()
	aide.text = "P : reprendre"
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.add_theme_font_size_override("font_size", 14)
	aide.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	v.add_child(aide)


func _bouton(t: String, taille: Vector2, police: int) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = taille
	b.add_theme_font_size_override("font_size", police)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.15, 0.1, 0.3, 0.9)
	normal.border_color = Color(0.6, 0.4, 1)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Color(0.28, 0.18, 0.5)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(1, 1, 0.3)
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", focus)
	return b
