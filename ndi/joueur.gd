extends CharacterBody3D

const SPEED := 5.0
const ArtworkScannerScript := preload("res://scanner/artwork_scanner.gd")
@export var turn_speed := 2.0

@onready var camera: Camera3D = $Camera3D

var rayon: RayCast3D
var viseur: ColorRect
var artwork_scanner: ArtworkScannerScript


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Rayon invisible qui part des yeux pour savoir ce qu'on vise (3 m)
	rayon = RayCast3D.new()
	rayon.target_position = Vector3(0, 0, -3)
	rayon.collide_with_areas = true
	rayon.add_exception(self)
	camera.add_child(rayon)
	# Petit point de visée au centre de l'écran (jaune quand on vise un objet utilisable)
	var calque := CanvasLayer.new()
	add_child(calque)
	viseur = ColorRect.new()
	viseur.set_anchors_preset(Control.PRESET_CENTER)
	viseur.position = Vector2(-1, -1)
	viseur.size = Vector2(2, 2)
	viseur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.add_child(viseur)
	# Scanner d'œuvres du musée (détection et cartel d'exposition)
	artwork_scanner = ArtworkScannerScript.new()
	artwork_scanner.name = "ArtworkScanner"
	add_child(artwork_scanner)
	artwork_scanner.setup(camera, self)


func _process(_delta: float) -> void:
	var cible := _cible()
	if artwork_scanner != null:
		artwork_scanner.update_targeting(cible != null)
		viseur.visible = not artwork_scanner.is_info_open()
	if cible and not cible.get("active"):
		viseur.color = Color(1, 0.85, 0.1)
	elif artwork_scanner != null and artwork_scanner.is_scan_locked():
		viseur.color = Color(0.941, 0.322, 0.322, 1.0)
	elif artwork_scanner != null and artwork_scanner.has_target():
		viseur.color = Color(0.78, 0.62, 0.30, 1.0)
	else:
		viseur.color = Color(1, 1, 1, 0.6)


func _cible() -> Object:
	if rayon and rayon.is_colliding():
		var c := rayon.get_collider()
		if c and c.has_method("interagir"):
			return c
	return null


func _unhandled_input(event: InputEvent) -> void:
	if artwork_scanner != null and artwork_scanner.is_info_open():
		var close_pressed := event.is_action_pressed("ui_cancel")
		if not close_pressed and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
			close_pressed = true
		if close_pressed:
			artwork_scanner.close_info()
			get_viewport().set_input_as_handled()
		return

	# Interaction avec un objet visé (touche E ou clic gauche hors UI)
	var trigger_interact := false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		trigger_interact = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		trigger_interact = true

	if trigger_interact:
		var cible := _cible()
		if cible:
			cible.interagir()
		elif artwork_scanner != null and artwork_scanner.try_scan_current_target():
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	# Gravité
	if not is_on_floor():
		velocity += get_gravity() * delta

	if artwork_scanner != null and artwork_scanner.is_info_open():
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	# Rotation au clavier uniquement (flèches gauche/droite ou Q/D)
	if Input.is_action_pressed("turn_left"):
		rotate_y(turn_speed * delta)
	if Input.is_action_pressed("turn_right"):
		rotate_y(-turn_speed * delta)

	# Déplacement avant / arrière au clavier uniquement (flèches haut/bas ou Z/S)
	var mult := 0.0
	if Input.is_action_pressed("move_forward"):
		mult -= 1.0
	if Input.is_action_pressed("move_backwards"):
		mult += 1.0

	var forward_dir := transform.basis.z * mult
	velocity.x = forward_dir.x * SPEED
	velocity.z = forward_dir.z * SPEED

	move_and_slide()
