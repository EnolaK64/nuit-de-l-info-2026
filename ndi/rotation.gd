extends Node3D
## Fait tourner un objet en continu sur lui-même (disques, aiguilles d'horloge...).

@export var axe := Vector3.UP   ## axe de rotation (dans le repère de l'objet)
@export var vitesse := 1.0      ## en radians par seconde (négatif = sens inverse)


func _process(delta: float) -> void:
	rotate_object_local(axe.normalized(), vitesse * delta)
