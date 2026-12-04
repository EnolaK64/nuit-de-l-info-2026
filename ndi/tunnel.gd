extends Node3D
## Le tunnel du portail interspatial : de petites billes de matière
## sont aspirées par le trou noir et ressortent par le trou blanc.

@export var depart := Vector3(-0.9, 1.9, 0)    ## position du trou noir
@export var arrivee := Vector3(0.9, 1.9, 0)    ## position du trou blanc
@export var hauteur := 0.8                     ## hauteur de l'arche
@export var nombre := 8
@export var vitesse := 0.3

var _billes: Array[MeshInstance3D] = []
var _t := 0.0


func _ready() -> void:
	var forme := SphereMesh.new()
	forme.radius = 0.035
	forme.height = 0.07
	var matiere := StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.albedo_color = Color(1, 0.8, 1)
	forme.material = matiere
	for i in nombre:
		var b := MeshInstance3D.new()
		b.mesh = forme
		add_child(b)
		_billes.append(b)


func point(u: float) -> Vector3:
	var milieu := (depart + arrivee) * 0.5 + Vector3(0, hauteur, 0)
	return depart.lerp(milieu, u).lerp(milieu.lerp(arrivee, u), u)


func _process(delta: float) -> void:
	_t += delta * vitesse
	for i in _billes.size():
		var u := fmod(_t + float(i) / _billes.size(), 1.0)
		_billes[i].position = point(u)
		# les billes rétrécissent en entrant dans le trou noir et grossissent en sortant
		_billes[i].scale = Vector3.ONE * (0.4 + 1.2 * sin(u * PI))
