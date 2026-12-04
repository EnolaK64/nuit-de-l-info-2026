extends Node
## MODE « NUIT AU MUSÉE » (défi Lasergame Evolution)
##
## La nuit, les inventions du musée se dérèglent : chaque porte prend l'effet d'une invention.
## On a 3 minutes pour franchir un maximum de portes et trouver la sortie avec le meilleur score.
##  - Les effets des portes changent toutes les 30 secondes, et les portes se ressemblent toutes.
##  - Franchir des portes à la suite (moins de 4 s d'écart) fait monter un combo (x2 ... x5).
##  - Sortir avant la fin du chrono rapporte un bonus de temps.
##  - Classement local (top 10) avec score, portes, portes différentes, temps, clics, œuvres scannées.

const DUREE_PARTIE := 180.0
const DUREE_MELANGE := 30.0
const DEPART := Vector3(-15, 1, 18)
const CENTRES_SALLES := [-15, -5, 5, 15]
const FICHIER_CLASSEMENT := "user://classement_nuit.json"

# nom -> [texte annoncé, durée (0 = instantané), poids au tirage]
const EFFETS := {
	"neutre": ["", 0.0, 7],
	"temps_arrete": ["SALLE DU TEMPS : le chrono s'arrête 10 s !", 10.0, 2],
	"temps_rapide": ["SALLE DU TEMPS DÉRÉGLÉE : le chrono file x2 !", 10.0, 2],
	"teleportation": ["TROU BLANC : téléportation !", 0.0, 2],
	"commandes_inversees": ["SINGULARITÉ DE L'IA : commandes inversées !", 12.0, 2],
	"exosquelette": ["EXOSQUELETTE : vitesse x2 !", 10.0, 2],
	"brouillard": ["TÉLÉCOMMANDE MÉTÉO : brouillard !", 12.0, 2],
	"realite_virtuelle": ["RÉALITÉ VIRTUELLE : couleurs inversées !", 10.0, 2],
	"points_inverses": ["CHAT-TARTINE : MIAOU ! Points inversés !", 15.0, 2],
	"jackpot": ["FRIGO NÉGOCIATEUR : promo, +50 points !", 0.0, 1],
	"malus": ["BACTÉRIE : -30 points...", 0.0, 1],
}

var en_cours := false
var pseudo := "Visiteur"

var _portes: Array = []              # [{id, zone, effet}]
var _temps := DUREE_PARTIE
var _avant_melange := DUREE_MELANGE
var _score := 0
var _franchies := 0
var _differentes := {}
var _clics := 0
var _combo := 1
var _meilleur_combo := 1
var _effets_subis := 0
var _murs := 0
var _dernier_passage := -100.0
var _derniere_porte := ""
var _horloge := 0.0
var _actifs := {}                    # effet -> temps restant
var _joueur: Node3D = null
var _brouillard_normal := 0.03

var _hud: CanvasLayer
var _lbl_chrono: Label
var _lbl_score: Label
var _lbl_infos: Label
var _lbl_effets: Label
var _lbl_annonce: Label
var _voile_vr: ColorRect
var _menu: Control
var _champ_pseudo: LineEdit
var _aide: Control
var _fin: Control
var _lbl_fin: Label
var _lbl_classement: Label


func _ready() -> void:
	add_to_group("nuit")
	_creer_interface()
	call_deferred("_preparer")


func _preparer() -> void:
	var cam := get_viewport().get_camera_3d()
	_joueur = cam.get_parent() if cam else null
	_creer_zones_portes()
	var env = _environnement()
	if env:
		_brouillard_normal = env.fog_density
	_ouvrir_menu()


# ================================================================ zones de portes

func _creer_zones_portes() -> void:
	var scene := get_tree().current_scene
	for mur in scene.get_children():
		if not (mur is CSGBox3D):
			continue
		for trou in mur.get_children():
			if not (trou is CSGBox3D) or (trou as CSGBox3D).operation != CSGShape3D.OPERATION_SUBTRACTION:
				continue
			var t: Transform3D = (mur as Node3D).global_transform * (trou as Node3D).transform
			var p := t.origin
			if abs(p.x) > 19.0 or abs(p.z) > 19.0:
				continue   # portes extérieures (entrée / sortie)
			var zone := Area3D.new()
			zone.name = "ZonePorte_%s_%s" % [mur.name, trou.name]
			var forme := BoxShape3D.new()
			forme.size = Vector3(2.0, 3.0, 1.0)
			var col := CollisionShape3D.new()
			col.shape = forme
			zone.add_child(col)
			add_child(zone)
			zone.global_transform = Transform3D(t.basis.orthonormalized(), Vector3(p.x, 1.5, p.z))
			var porte := {"id": String(zone.name), "zone": zone, "effet": "neutre"}
			zone.body_entered.connect(_sur_porte.bind(porte))
			_portes.append(porte)
	_melanger_effets()


func _melanger_effets() -> void:
	var sac: Array = []
	for nom in EFFETS.keys():
		for i in int(EFFETS[nom][2]):
			sac.append(nom)
	for porte in _portes:
		porte["effet"] = sac.pick_random()


func _sur_porte(corps: Node3D, porte: Dictionary) -> void:
	if not en_cours or corps != _joueur:
		return
	if porte["id"] == _derniere_porte and _horloge - _dernier_passage < 1.2:
		return
	# combo
	if _horloge - _dernier_passage < 4.0:
		_combo = min(_combo + 1, 5)
	else:
		_combo = 1
	_meilleur_combo = max(_meilleur_combo, _combo)
	_dernier_passage = _horloge
	_derniere_porte = porte["id"]
	_franchies += 1
	var nouvelle := not _differentes.has(porte["id"])
	_differentes[porte["id"]] = true
	_ajouter_points(10 * _combo + (5 if nouvelle else 0))
	_appliquer(porte["effet"])
	_maj_hud()


# Appelé par le pistolet amélioré
func mur_detruit() -> void:
	_murs += 1
	_ajouter_points(20)
	_annoncer("RACCOURCI OUVERT ! +20 points")
	_maj_hud()


func mur_porteur() -> void:
	_temps -= 5.0
	_annoncer("MUR PORTEUR ! Le tir ricoche : -5 secondes")
	_maj_hud()


func _ajouter_points(n: int) -> void:
	if _actifs.has("points_inverses"):
		n = -n
	_score += n


# ================================================================ effets

func _appliquer(effet: String) -> void:
	if effet == "neutre":
		return
	_effets_subis += 1
	_annoncer(EFFETS[effet][0])
	var duree: float = EFFETS[effet][1]
	match effet:
		"teleportation":
			if _joueur:
				var x: int = CENTRES_SALLES.pick_random()
				var z: int = CENTRES_SALLES.pick_random()
				_joueur.global_position = Vector3(x + 2.5, 1.0, z + 2.5)
		"jackpot":
			_score += 50
		"malus":
			_score -= 30
		"commandes_inversees":
			if _joueur:
				_joueur.set("inversion", -1.0)
		"exosquelette":
			if _joueur:
				_joueur.set("vitesse_mult", 2.0)
		"brouillard":
			var env = _environnement()
			if env:
				env.fog_enabled = true
				create_tween().tween_property(env, "fog_density", 0.35, 0.8)
		"realite_virtuelle":
			_voile_vr.visible = true
	if duree > 0.0:
		_actifs[effet] = duree


func _fin_effet(effet: String) -> void:
	match effet:
		"commandes_inversees":
			if _joueur:
				_joueur.set("inversion", 1.0)
		"exosquelette":
			if _joueur:
				_joueur.set("vitesse_mult", 1.0)
		"brouillard":
			var env = _environnement()
			if env:
				create_tween().tween_property(env, "fog_density", _brouillard_normal, 1.5)
		"realite_virtuelle":
			_voile_vr.visible = false


func _tout_annuler() -> void:
	for e in _actifs.keys():
		_fin_effet(e)
	_actifs.clear()


func _environnement():
	var we = get_tree().current_scene.get_node_or_null("WorldEnvironment")
	return we.environment if we else null


# ================================================================ boucle de jeu

func _process(delta: float) -> void:
	if not en_cours:
		return
	_horloge += delta
	if not _actifs.has("temps_arrete"):
		_temps -= delta * (2.0 if _actifs.has("temps_rapide") else 1.0)
	_avant_melange -= delta
	if _avant_melange <= 0.0:
		_avant_melange = DUREE_MELANGE
		_melanger_effets()
		_annoncer("Les inventions se dérèglent : les portes ont changé !")
	for e in _actifs.keys():
		_actifs[e] -= delta
		if _actifs[e] <= 0.0:
			_actifs.erase(e)
			_fin_effet(e)
	if _horloge - _dernier_passage > 4.0:
		_combo = 1
	_maj_hud()
	if _temps <= 0.0:
		_temps = 0.0
		terminer(false)


func _input(event: InputEvent) -> void:
	if en_cours and event is InputEventMouseButton and event.pressed:
		_clics += 1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		if _menu.visible or _fin.visible:
			return
		_aide.visible = not _aide.visible
		get_viewport().set_input_as_handled()


# ================================================================ début / fin

func _ouvrir_menu() -> void:
	_mettre_en_pause(true)
	_hud.visible = true
	_fin.visible = false
	_menu.visible = true
	_lbl_chrono.text = ""
	_champ_pseudo.text = pseudo if pseudo != "Visiteur" else ""
	_champ_pseudo.grab_focus()


func _demarrer(_t := "") -> void:
	var p := _champ_pseudo.text.strip_edges()
	pseudo = p.substr(0, 16) if p != "" else "Visiteur"
	_menu.visible = false
	_fin.visible = false
	_temps = DUREE_PARTIE
	_avant_melange = DUREE_MELANGE
	_score = 0
	_franchies = 0
	_differentes.clear()
	_clics = 0
	_combo = 1
	_meilleur_combo = 1
	_effets_subis = 0
	_murs = 0
	_dernier_passage = -100.0
	get_tree().call_group("mur_fragile", "reparer")
	_derniere_porte = ""
	_horloge = 0.0
	_tout_annuler()
	_melanger_effets()
	if _joueur:
		_joueur.global_position = DEPART
		_joueur.rotation = Vector3.ZERO
	en_cours = true
	_mettre_en_pause(false)
	_annoncer("C'est parti, %s ! Trouvez la sortie en 3 minutes." % pseudo)


func _visite_libre() -> void:
	en_cours = false
	_menu.visible = false
	_lbl_chrono.text = ""
	_lbl_score.text = ""
	_lbl_infos.text = "Visite libre  —  H : aide"
	_lbl_effets.text = ""
	_mettre_en_pause(false)


# Appelé par la zone de sortie (fin.gd) ou quand le chrono arrive à zéro.
func terminer(sortie: bool) -> void:
	if not en_cours:
		return
	en_cours = false
	_tout_annuler()
	var bonus := int(_temps) * 2 if sortie else 0
	_score += bonus
	var scanner = get_tree().get_first_node_in_group("artwork_scanner")
	var oeuvres: int = scanner.get_scanned_count() if scanner else 0
	var duree := DUREE_PARTIE - _temps
	var ligne := {"pseudo": pseudo, "score": _score, "portes": _franchies, "differentes": _differentes.size(),
		"temps": int(round(duree)), "clics": _clics, "oeuvres": oeuvres, "combo": _meilleur_combo, "murs": _murs, "sortie": sortie}
	var classement := _enregistrer(ligne)
	var titre := "SORTIE TROUVÉE !" if sortie else "TEMPS ÉCOULÉ !"
	_lbl_fin.text = "%s\n\n%s : %d points\n\nPortes franchies : %d  (dont %d différentes)\nMeilleur combo : x%d     Effets subis : %d     Murs détruits : %d\nTemps : %s     Clics : %d     Œuvres scannées : %d%s" % [
		titre, pseudo, _score, _franchies, _differentes.size(), _meilleur_combo, _effets_subis, _murs,
		_mmss(duree), _clics, oeuvres, ("\nBonus de temps : +%d" % bonus) if sortie else ""]
	var txt := "CLASSEMENT (top 10)\n\n"
	for i in classement.size():
		var c: Dictionary = classement[i]
		var moi: bool = c.get("_moi", false)
		txt += "%s%2d. %-16s %6d pts   %3d portes   %s%s\n" % [">> " if moi else "   ", i + 1, str(c["pseudo"]), int(c["score"]), int(c["portes"]), _mmss(float(c["temps"])), " <<" if moi else ""]
	_lbl_classement.text = txt
	_fin.visible = true
	_mettre_en_pause(true)
	(_fin.find_child("Rejouer", true, false) as Button).grab_focus()


func _enregistrer(ligne: Dictionary) -> Array:
	var liste: Array = []
	if FileAccess.file_exists(FICHIER_CLASSEMENT):
		var f := FileAccess.open(FICHIER_CLASSEMENT, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_ARRAY:
			liste = d
	liste.append(ligne)
	liste.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	liste = liste.slice(0, 10)
	var f2 := FileAccess.open(FICHIER_CLASSEMENT, FileAccess.WRITE)
	if f2:
		f2.store_string(JSON.stringify(liste))
	var affichage: Array = []
	for c in liste:
		var copie: Dictionary = c.duplicate()
		copie["_moi"] = c == ligne
		affichage.append(copie)
	return affichage


func _mettre_en_pause(pause: bool) -> void:
	if _joueur:
		_joueur.set_physics_process(not pause)
		_joueur.set_process_unhandled_input(not pause)
		if pause:
			_joueur.set("velocity", Vector3.ZERO)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pause else Input.MOUSE_MODE_CAPTURED


# ================================================================ affichage

func _annoncer(texte: String) -> void:
	if texte == "":
		return
	_lbl_annonce.text = texte
	_lbl_annonce.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(_lbl_annonce, "modulate:a", 0.0, 0.6)


func _maj_hud() -> void:
	if not en_cours:
		return
	_lbl_chrono.text = _mmss(_temps)
	_lbl_chrono.add_theme_color_override("font_color", Color(1, 0.3, 0.3) if _temps < 30.0 else Color.WHITE)
	_lbl_score.text = "%d pts" % _score
	_lbl_infos.text = "Portes : %d   ·   Combo x%d   ·   Mélange dans %d s   ·   H : aide" % [_franchies, _combo, int(ceil(_avant_melange))]
	var lignes: Array = []
	for e in _actifs.keys():
		lignes.append("%s  %d s" % [_nom_court(e), int(ceil(_actifs[e]))])
	_lbl_effets.text = "\n".join(PackedStringArray(lignes))


func _nom_court(e: String) -> String:
	match e:
		"temps_arrete": return "Chrono arrêté"
		"temps_rapide": return "Chrono x2"
		"commandes_inversees": return "Commandes inversées"
		"exosquelette": return "Vitesse x2"
		"brouillard": return "Brouillard"
		"realite_virtuelle": return "Couleurs inversées"
		"points_inverses": return "Points inversés"
	return e


func _mmss(t: float) -> String:
	var s := int(ceil(max(t, 0.0)))
	return "%02d:%02d" % [s / 60, s % 60]


func _creer_interface() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 12
	add_child(_hud)

	# filtre « réalité virtuelle » (couleurs inversées)
	_voile_vr = ColorRect.new()
	_voile_vr.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voile_vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform sampler2D ecran : hint_screen_texture, filter_linear;\nvoid fragment() {\n\tvec3 c = texture(ecran, SCREEN_UV).rgb;\n\tCOLOR = vec4(vec3(1.0) - c, 1.0);\n}\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_voile_vr.material = mat
	_voile_vr.visible = false
	_hud.add_child(_voile_vr)

	_lbl_chrono = _texte(44, Color.WHITE)
	_lbl_chrono.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_chrono.offset_top = 10
	_lbl_chrono.offset_left = -150
	_lbl_chrono.offset_right = 150
	_hud.add_child(_lbl_chrono)
	_lbl_score = _texte(30, Color(1, 0.85, 0.3))
	_lbl_score.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lbl_score.offset_left = -260
	_lbl_score.offset_right = -20
	_lbl_score.offset_top = 16
	_lbl_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.add_child(_lbl_score)
	_lbl_infos = _texte(18, Color(0.85, 0.9, 1))
	_lbl_infos.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_infos.offset_top = 66
	_lbl_infos.offset_left = -400
	_lbl_infos.offset_right = 400
	_hud.add_child(_lbl_infos)
	_lbl_effets = _texte(18, Color(0.5, 1, 0.9))
	_lbl_effets.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lbl_effets.offset_left = -360
	_lbl_effets.offset_right = -20
	_lbl_effets.offset_top = 60
	_lbl_effets.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.add_child(_lbl_effets)
	_lbl_annonce = _texte(30, Color(1, 0.95, 0.5))
	_lbl_annonce.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_annonce.offset_left = -500
	_lbl_annonce.offset_right = 500
	_lbl_annonce.offset_top = -160
	_lbl_annonce.offset_bottom = -100
	_lbl_annonce.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud.add_child(_lbl_annonce)

	# ---- menu de départ
	_menu = _panneau(Vector2(640, 0))
	var v := _menu.get_child(0) as VBoxContainer
	v.add_child(_texte(46, Color(0.75, 0.6, 1), "NUIT AU MUSÉE"))
	v.add_child(_texte(19, Color(0.85, 0.85, 0.95), "Cette nuit, les inventions se dérèglent. Chaque porte cache un effet,\net tout change toutes les 30 secondes. Franchissez un maximum de portes\net trouvez la sortie en 3 minutes !"))
	v.add_child(_texte(20, Color.WHITE, "Votre pseudo :"))
	_champ_pseudo = LineEdit.new()
	_champ_pseudo.placeholder_text = "Visiteur"
	_champ_pseudo.max_length = 16
	_champ_pseudo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_champ_pseudo.add_theme_font_size_override("font_size", 24)
	_champ_pseudo.text_submitted.connect(_demarrer)
	v.add_child(_champ_pseudo)
	var b1 := _bouton("Jouer (Entrée)")
	b1.pressed.connect(_demarrer)
	v.add_child(b1)
	var b2 := _bouton("Visite libre (sans chrono)")
	b2.pressed.connect(_visite_libre)
	v.add_child(b2)
	v.add_child(_texte(16, Color(0.7, 0.7, 0.8), "Souris : regarder  ·  ZQSD / flèches : bouger  ·  E ou clic : scanner / utiliser  ·  H : aide"))
	_hud.add_child(_menu)

	# ---- aide
	_aide = _panneau(Vector2(820, 0))
	var va := _aide.get_child(0) as VBoxContainer
	va.add_child(_texte(34, Color(0.75, 0.6, 1), "AIDE  —  NUIT AU MUSÉE"))
	va.add_child(_texte(17, Color.WHITE, "But : franchir un maximum de portes et sortir par la porte de sortie (dernière salle) avant la fin du chrono.\n\n+10 points par porte, multipliés par le combo (portes enchaînées en moins de 4 s, jusqu'à x5).\n+5 points la première fois qu'on passe une porte. Bonus de temps si on sort avant la fin.\n\nChaque porte a un effet d'invention, et les effets changent toutes les 30 secondes :\nchrono arrêté ou accéléré, téléportation, commandes inversées, vitesse x2, brouillard,\ncouleurs inversées, points inversés, jackpot +50, malus -30... ou rien du tout.\nLes portes se ressemblent toutes : à vous de vous souvenir !\n\nScanner les œuvres (E) et jouer au blackjack rapportent des jetons. Avec 20 jetons, améliorez\nle pistolet (U) : touche F pour détruire les murs fragiles (fines fissures) = raccourcis, +20 points.\nMais tirer sur un mur porteur coûte 5 secondes !\n\nH : fermer l'aide"))
	_aide.visible = false
	_hud.add_child(_aide)

	# ---- fin de partie
	_fin = _panneau(Vector2(860, 0))
	var vf := _fin.get_child(0) as VBoxContainer
	_lbl_fin = _texte(22, Color.WHITE, "")
	vf.add_child(_lbl_fin)
	_lbl_classement = _texte(17, Color(1, 0.85, 0.3), "")
	_lbl_classement.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vf.add_child(_lbl_classement)
	var rangee := HBoxContainer.new()
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", 16)
	vf.add_child(rangee)
	var rejouer := _bouton("Rejouer")
	rejouer.name = "Rejouer"
	rejouer.pressed.connect(_ouvrir_menu)
	rangee.add_child(rejouer)
	var libre := _bouton("Visite libre")
	libre.pressed.connect(_visite_libre_depuis_fin)
	rangee.add_child(libre)
	_fin.visible = false
	_hud.add_child(_fin)


func _visite_libre_depuis_fin() -> void:
	_fin.visible = false
	_visite_libre()


func _panneau(taille: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = taille
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.03, 0.1, 0.95)
	st.border_color = Color(0.6, 0.4, 1)
	st.set_border_width_all(3)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(28)
	p.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	return p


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
	b.custom_minimum_size = Vector2(280, 52)
	b.add_theme_font_size_override("font_size", 22)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.15, 0.1, 0.3)
	normal.border_color = Color(0.6, 0.4, 1)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Color(0.28, 0.18, 0.5)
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
