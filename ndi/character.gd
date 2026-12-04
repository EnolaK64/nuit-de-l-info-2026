extends CharacterBody3D


const SPEED = 5.0

@export var speedCameraTurn = 1

func _physics_process(delta: float) -> void:

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	
	var mult = 0
	var positionX = sin(self.rotation.y);
	var positionZ = cos(self.rotation.y);
	
	if(Input.is_action_pressed("move_forward")):
		mult = -1 * SPEED
	if(Input.is_action_pressed("move_backwards")):
		mult = 1 * SPEED
	
	self.velocity = Vector3(positionX * mult, 0, positionZ * mult)
	
	
		
	if(Input.is_action_pressed("turn_left")):
		self.rotation.y += speedCameraTurn * delta
	if(Input.is_action_pressed("turn_right")):
		self.rotation.y -= speedCameraTurn * delta
		pass
	move_and_slide()
