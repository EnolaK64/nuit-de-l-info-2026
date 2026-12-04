extends Node
## Suit la visite du musée :
## - combien de temps le joueur regarde chaque tableau,
## - un jeton gagné pour chaque tableau bien regardé.
## Le casino utilise ces infos (jetons + tableaux peu regardés).

signal jetons_changes(total: int)

@export var duree_pour_jeton := 2.0   ## secondes à regarder un tableau pour gagner un jeton
@export var distance_max := 7.0       ## distance max pour "regarder" un tableau
@export var angle_max_deg := 25.0     ## le tableau doit être à peu près au centre de l'écran
@export var jetons_depart := 3
@export var jeton_en_regardant := false   ## true = gagner un jeton juste en regardant (sans scanner)
@export var afficher_hud := false         ## le compteur du scanner affiche déjà les jetons

var jetons := 0
var temps_vu := {}        # nom du tableau -> secondes regardées
var recompenses := {}     # nom du tableau -> true quand son jeton a été donné
var tableaux: Array[Node3D] = []

var _compteur: Label
var _bulle: Label
var _bulle_temps := 0.0


func _ready() -> void:
	add_to_group("visite")
	jetons = jetons_depart
	var conteneur := get_node_or_null("../Tableaux")
	if conteneur:
		for n in conteneur.get_children():
			if n is Sprite3D and String(n.name).begins_with("Tableau"):
				tableaux.append(n)
				temps_vu[String(n.name)] = 0.0
	_creer_hud()
	_maj_hud()
	call_deferred("_brancher_scanner")


# Le scanner donne +1 jeton par œuvre scannée : on l'ajoute au compteur du musée
# (c'est ce compteur qu'utilise le casino), et on garde l'affichage du scanner à jour.
func _brancher_scanner() -> void:
	var sc = get_tree().get_first_node_in_group("artwork_scanner")
	if sc == null:
		return
	if sc.has_signal("jetons_changed") and not sc.jetons_changed.is_connected(_sur_scan):
		sc.jetons_changed.connect(_sur_scan)
	_sync_scanner(0)


func _sur_scan(_total: int, delta: int) -> void:
	if delta > 0:
		ajouter_jetons(delta)


func _sync_scanner(delta: int) -> void:
	var sc = get_tree().get_first_node_in_group("artwork_scanner")
	if sc == null:
		return
	sc.jetons = jetons
	var panneau = sc.get("_panel")
	if panneau and panneau.has_method("update_jetons"):
		panneau.update_jetons(jetons, delta)


func _creer_hud() -> void:
	var calque := CanvasLayer.new()
	calque.layer = 5
	add_child(calque)
	_compteur = _label(Color(1, 0.85, 0.2))
	_compteur.position = Vector2(4, 2)
	_compteur.visible = afficher_hud
	calque.add_child(_compteur)
	_bulle = _label(Color(0.4, 0.95, 1))
	_bulle.position = Vector2(4, 18)
	_bulle.visible = false
	calque.add_child(_bulle)


func _label(couleur: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _process(delta: float) -> void:
	if _bulle_temps > 0.0:
		_bulle_temps -= delta
		if _bulle_temps <= 0.0:
			_bulle.visible = false


func _physics_process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var oeil := cam.global_transform.origin
	var avant := -cam.global_transform.basis.z
	var espace := cam.get_world_3d().direct_space_state
	for t in tableaux:
		var vers := t.global_transform.origin - oeil
		var d := vers.length()
		if d > distance_max or d < 0.1:
			continue
		if rad_to_deg(avant.angle_to(vers)) > angle_max_deg:
			continue
		# le tableau doit être tourné vers le joueur
		if t.global_transform.basis.z.dot(-vers) <= 0.0:
			continue
		# pas de mur entre le joueur et le tableau
		var cible := t.global_transform.origin + t.global_transform.basis.z * 0.2
		var requete := PhysicsRayQueryParameters3D.create(oeil, cible)
		var joueur := cam.get_parent()
		if joueur is CollisionObject3D:
			requete.exclude = [joueur.get_rid()]
		if not espace.intersect_ray(requete).is_empty():
			continue
		var nom := String(t.name)
		temps_vu[nom] = float(temps_vu.get(nom, 0.0)) + delta
		if jeton_en_regardant and temps_vu[nom] >= duree_pour_jeton and not recompenses.has(nom):
			recompenses[nom] = true
			ajouter_jetons(1)
			montrer_message("+1 jeton : œuvre découverte !")


func ajouter_jetons(n: int) -> void:
	jetons = max(jetons + n, 0)
	_maj_hud()
	_sync_scanner(n)
	jetons_changes.emit(jetons)


func montrer_message(texte: String, duree := 2.5) -> void:
	_bulle.text = texte
	_bulle.visible = true
	_bulle_temps = duree


func set_hud_visible(v: bool) -> void:
	_compteur.visible = v and afficher_hud
	if not v:
		_bulle.visible = false


func _maj_hud() -> void:
	if _compteur:
		_compteur.text = "Jetons : %d   Œuvres : %d/%d" % [jetons, recompenses.size(), tableaux.size()]
