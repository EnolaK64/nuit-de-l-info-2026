extends StaticBody3D
## Un levier : quand le joueur le vise et clique, il bascule
## et ouvre la porte secrète (le tableau pivote comme une porte).

@export var porte: NodePath                 ## la porte à ouvrir (elle pivote autour de sa charnière)
@export var levier: NodePath = ^"Levier"    ## la partie qui bascule
@export var angle_ouverture := -95.0        ## angle d'ouverture de la porte, en degrés

var active := false


func interagir() -> void:
	if active:
		return
	active = true
	var tween := create_tween()
	var l = get_node_or_null(levier)
	if l:
		tween.tween_property(l, "rotation:x", 2.6, 0.35).set_trans(Tween.TRANS_BACK)
	var p = get_node_or_null(porte)
	if p:
		tween.tween_property(p, "rotation:y", deg_to_rad(angle_ouverture), 2.0).set_trans(Tween.TRANS_SINE)
