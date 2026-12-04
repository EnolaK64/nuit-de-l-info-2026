extends CharacterBody3D


const SPEED = 5.0
const JUMP_VELOCITY = 4.5
const SENSI = 0.003

@onready var camera: Camera3D = $Camera3D

var rayon: RayCast3D
var viseur: ColorRect


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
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


func _process(_delta: float) -> void:
	var cible := _cible()
	viseur.color = Color(1, 0.85, 0.1) if cible and not cible.get("active") else Color(1, 1, 1, 0.6)


func _cible() -> Object:
	if rayon and rayon.is_colliding():
		var c := rayon.get_collider()
		if c and c.has_method("interagir"):
			return c
	return null


func _unhandled_input(event: InputEvent) -> void:
	# Tourner avec la souris
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * SENSI)
		camera.rotate_x(-event.relative.y * SENSI)
		camera.rotation.x = clamp(camera.rotation.x, -1.4, 1.4)
	# Échap : libérer la souris
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Clic gauche : utiliser ce qu'on vise (ou reprendre la souris)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			var cible := _cible()
			if cible:
				cible.interagir()


func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()
