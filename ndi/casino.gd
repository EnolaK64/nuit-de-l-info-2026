extends StaticBody3D
## Table du casino : le joueur clique dessus pour jouer au BLACKJACK contre NOVA, l'IA croupier.
##
## Règles :
##  - Le joueur mise 1, 2 ou 3 jetons (gagnés en regardant les tableaux du musée).
##  - Il reçoit 2 cartes, NOVA aussi (une cachée). Le but : s'approcher de 21 sans dépasser.
##  - As = 1 ou 11, figures = 10. Blackjack (21 avec 2 cartes) = gain double.
##
## L'IA de NOVA :
##  - elle s'arrête obligatoirement quand elle atteint le seuil (21 par défaut) ;
##  - sinon elle compte les cartes restantes dans le sabot, calcule son risque de dépasser 21
##    et décide de tirer ou de rester, en l'expliquant à voix haute ;
##  - elle conseille aussi le joueur avec la même probabilité (bouton « Conseil »).

const MISES := [1, 2, 3]
const BANQUE_NOVA := 15
const VALEURS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "V", "D", "R"]
const COULEURS := ["pique", "cœur", "carreau", "trèfle"]

@export var seuil_arret := 21    ## NOVA s'arrête obligatoirement à partir de ce total
@export var roulette: NodePath   ## la roulette holographique (elle tourne)
@export var robot: NodePath      ## NOVA (elle flotte)
@export var ecran: NodePath      ## Label3D de l'écran JACKPOT

var active := false              # true pendant une partie

var _visite = null
var _joueur = null
var _banque := BANQUE_NOVA
var _mise := 1
var _sabot: Array = []           # cartes restantes : [valeur, couleur]
var _main_joueur: Array = []
var _main_nova: Array = []
var _carte_cachee := true
var _etat := "mise"              # mise, joueur, nova, fin
var _temps := 0.0
var _robot_y := 0.0
var _mode_ecran := Window.CONTENT_SCALE_MODE_VIEWPORT
var _taille_ecran := Vector2i(320, 200)

# interface
var _ui: CanvasLayer
var _lbl_score: Label
var _cartes_nova: HBoxContainer
var _cartes_joueur: HBoxContainer
var _total_nova: Label
var _total_joueur: Label
var _lbl_nova: Label
var _lbl_analyse: Label
var _rangee_mise: HBoxContainer
var _rangee_jeu: HBoxContainer
var _btn_mises: Array[Button] = []
var _btn_distribuer: Button
var _btn_tirer: Button
var _btn_rester: Button
var _btn_conseil: Button
var _btn_suivant: Button


func _ready() -> void:
	var r = get_node_or_null(robot)
	if r:
		_robot_y = r.position.y
	_creer_interface()
	_maj_ecran()


func _process(delta: float) -> void:
	_temps += delta
	var ro = get_node_or_null(roulette)
	if ro:
		ro.rotate_object_local(Vector3.UP, delta * (2.0 if active else 0.6))
	var r = get_node_or_null(robot)
	if r:
		r.position.y = _robot_y + sin(_temps * 2.0) * 0.05


# Appelé par le joueur quand il clique sur la table ou sur NOVA
func interagir() -> void:
	if active:
		return
	_ouvrir()


func _ouvrir() -> void:
	active = true
	_visite = get_tree().get_first_node_in_group("visite")
	var cam := get_viewport().get_camera_3d()
	_joueur = cam.get_parent() if cam else null
	if _joueur:
		_joueur.set_physics_process(false)
		_joueur.set("velocity", Vector3.ZERO)
	# Interface en haute définition pour qu'elle soit bien lisible
	var w := get_window()
	_mode_ecran = w.content_scale_mode
	_taille_ecran = w.content_scale_size
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = Vector2i(1280, 800)
	if _visite:
		_visite.set_hud_visible(false)
		if _visite.jetons < 1:
			_visite.ajouter_jetons(3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui.visible = true
	_banque = BANQUE_NOVA
	_nouveau_sabot()
	_phase_mise("NOVA : « Bienvenue au blackjack du musée. Choisissez votre mise. »")


func _fermer() -> void:
	_ui.visible = false
	active = false
	var w := get_window()
	w.content_scale_mode = _mode_ecran
	w.content_scale_size = _taille_ecran
	if _visite:
		_visite.set_hud_visible(true)
	if _joueur:
		_joueur.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_maj_ecran()


func _jetons_joueur() -> int:
	return _visite.jetons if _visite else 0


func _ajouter_jetons(n: int) -> void:
	if _visite:
		_visite.ajouter_jetons(n)


# ---------------------------------------------------------------- cartes

func _nouveau_sabot() -> void:
	_sabot.clear()
	for c in COULEURS.size():
		for v in VALEURS.size():
			_sabot.append([v, c])
	_sabot.shuffle()


func _piocher() -> Array:
	if _sabot.size() < 10:
		_nouveau_sabot()
	return _sabot.pop_back()


func _points(v: int) -> int:
	if v == 0:
		return 11            # As (ramené à 1 si besoin)
	return min(v + 1, 10)    # 2..10, figures = 10


func _total(main: Array) -> int:
	var t := 0
	var nb_as := 0
	for carte in main:
		var v: int = carte[0]
		t += _points(v)
		if v == 0:
			nb_as += 1
	while t > 21 and nb_as > 0:
		t -= 10
		nb_as -= 1
	return t


# Probabilité de dépasser 21 si on tire une carte, calculée sur les cartes qui restent.
# Les cartes cachées de l'adversaire ne sont pas connues : on les compte comme « encore dans le sabot ».
func _proba_depasser(main: Array, cartes_inconnues: Array) -> float:
	var reste: Array = _sabot + cartes_inconnues
	if reste.is_empty():
		return 0.0
	var depasse := 0
	for carte in reste:
		var essai := main.duplicate()
		essai.append(carte)
		if _total(essai) > 21:
			depasse += 1
	return float(depasse) / float(reste.size())


# ---------------------------------------------------------------- déroulement

func _phase_mise(message: String) -> void:
	_etat = "mise"
	_main_joueur.clear()
	_main_nova.clear()
	_carte_cachee = true
	if _jetons_joueur() <= 0 or _banque <= 0:
		_fin_partie()
		return
	_lbl_nova.text = message
	_lbl_analyse.text = "Raccourcis : 1, 2, 3 pour la mise, puis Entrée pour distribuer."
	_rangee_mise.visible = true
	_rangee_jeu.visible = false
	_btn_suivant.visible = false
	_choisir_mise(min(_mise, max(_jetons_joueur(), 1)))
	_afficher_mains()
	_btn_distribuer.grab_focus()


func _choisir_mise(m: int) -> void:
	_mise = m
	for b in _btn_mises:
		var valeur := int(b.get_meta("mise"))
		b.button_pressed = (valeur == m)
		b.disabled = valeur > _jetons_joueur()
	_maj_score()


func _distribuer() -> void:
	if _etat != "mise":
		return
	_mise = min(_mise, _jetons_joueur())
	_main_joueur = [_piocher(), _piocher()]
	_main_nova = [_piocher(), _piocher()]
	_carte_cachee = true
	_etat = "joueur"
	_rangee_mise.visible = false
	_rangee_jeu.visible = true
	_lbl_nova.text = "NOVA : « À vous. Tirer ou rester ? »"
	_lbl_analyse.text = "Raccourcis : T pour tirer, R pour rester, C pour un conseil."
	_afficher_mains()
	_btn_tirer.disabled = false
	_btn_rester.disabled = false
	_btn_conseil.disabled = false
	_btn_tirer.grab_focus()
	if _total(_main_joueur) == 21:
		_lbl_nova.text = "NOVA : « Blackjack ! Voyons si je peux égaler... »"
		_rester()


func _tirer() -> void:
	if _etat != "joueur":
		return
	_main_joueur.append(_piocher())
	_afficher_mains()
	var t := _total(_main_joueur)
	if t > 21:
		_fin_main("Vous dépassez 21 avec %d. NOVA gagne la main." % t, -_mise)
	elif t == 21:
		_rester()
	else:
		_lbl_nova.text = "NOVA : « %d. Encore une ? »" % t


func _rester() -> void:
	if _etat != "joueur":
		return
	_etat = "nova"
	_btn_tirer.disabled = true
	_btn_rester.disabled = true
	_btn_conseil.disabled = true
	_tour_nova()


func _conseil() -> void:
	if _etat != "joueur":
		return
	var t := _total(_main_joueur)
	var p := _proba_depasser(_main_joueur, [_main_nova[1]])
	var avis := "tirer" if (p < 0.5 and t < 17) else "rester"
	_lbl_analyse.text = "Conseil de NOVA : avec %d, vous avez %d %% de risque de dépasser 21 en tirant. Je vous conseille de %s." % [t, int(round(p * 100.0)), avis]


# Le tour de l'IA, carte par carte, en expliquant chaque décision.
func _tour_nova() -> void:
	_carte_cachee = false
	_afficher_mains()
	var cible := _total(_main_joueur)
	var blackjack_joueur := cible == 21 and _main_joueur.size() == 2
	while true:
		await get_tree().create_timer(0.9).timeout
		if not _ui.visible:
			return
		var t := _total(_main_nova)
		var p := _proba_depasser(_main_nova, [])
		var pct := int(round(p * 100.0))
		if t >= seuil_arret:
			_lbl_analyse.text = "NOVA atteint %d : elle s'arrête obligatoirement à %d." % [t, seuil_arret]
			break
		if t > cible:
			_lbl_analyse.text = "NOVA a %d contre vos %d : elle mène déjà, elle s'arrête." % [t, cible]
			break
		if t == cible and p >= 0.5:
			_lbl_analyse.text = "NOVA a %d comme vous. Risque de dépasser en tirant : %d %%. Trop risqué, elle accepte l'égalité." % [t, pct]
			break
		if t == cible:
			_lbl_analyse.text = "NOVA a %d comme vous. Risque de dépasser en tirant : %d %%. Elle tente sa chance." % [t, pct]
		else:
			_lbl_analyse.text = "NOVA a %d contre vos %d. Risque de dépasser en tirant : %d %%. Elle doit tirer pour gagner." % [t, cible, pct]
		_lbl_nova.text = "NOVA : « Je tire. »"
		await get_tree().create_timer(0.9).timeout
		if not _ui.visible:
			return
		_main_nova.append(_piocher())
		_afficher_mains()
	var tn := _total(_main_nova)
	if tn > 21:
		_fin_main("NOVA dépasse 21 avec %d. Vous gagnez la main !" % tn, _mise * (2 if blackjack_joueur else 1))
	elif tn > cible:
		_fin_main("NOVA gagne avec %d contre %d." % [tn, cible], -_mise)
	elif tn < cible:
		var gain := _mise * 2 if blackjack_joueur else _mise
		var debut := "BLACKJACK ! " if blackjack_joueur else ""
		_fin_main(debut + "Vous gagnez avec %d contre %d !" % [cible, tn], gain)
	else:
		_fin_main("Égalité à %d. Votre mise vous est rendue." % tn, 0)


func _fin_main(message: String, gain: int) -> void:
	_etat = "fin"
	_carte_cachee = false
	_afficher_mains()
	_ajouter_jetons(gain)
	_banque -= gain
	var detail := ""
	if gain > 0:
		detail = "  +%d jeton%s." % [gain, "s" if gain > 1 else ""]
	elif gain < 0:
		detail = "  %d jeton%s." % [gain, "s" if gain < -1 else ""]
	_lbl_nova.text = message + detail
	_rangee_jeu.visible = false
	_btn_suivant.text = "Main suivante (Entrée)"
	_btn_suivant.visible = true
	_btn_suivant.grab_focus()
	_maj_score()
	_maj_ecran()


func _fin_partie() -> void:
	_etat = "fin"
	_rangee_mise.visible = false
	_rangee_jeu.visible = false
	if _banque <= 0:
		_ajouter_jetons(5)
		_lbl_nova.text = "JACKPOT ! Vous avez fait sauter la banque de NOVA. +5 jetons bonus."
	else:
		_lbl_nova.text = "Vous n'avez plus de jetons. NOVA remporte la partie."
	_lbl_analyse.text = "NOVA : « Regardez encore les œuvres du musée pour gagner des jetons, puis revenez me défier. »"
	_btn_suivant.text = "Rejouer (Entrée)"
	_btn_suivant.visible = true
	_btn_suivant.grab_focus()
	_maj_score()
	_maj_ecran()


func _suivant() -> void:
	if _btn_suivant.text.begins_with("Rejouer"):
		_banque = BANQUE_NOVA
		if _jetons_joueur() < 1:
			_ajouter_jetons(3)
		_nouveau_sabot()
		_phase_mise("NOVA : « Nouvelle partie. Choisissez votre mise. »")
		return
	_phase_mise("NOVA : « Nouvelle main. Votre mise ? »")


# ---------------------------------------------------------------- affichage

func _afficher_mains() -> void:
	for enfant in _cartes_joueur.get_children():
		enfant.queue_free()
	for enfant in _cartes_nova.get_children():
		enfant.queue_free()
	for carte in _main_joueur:
		_cartes_joueur.add_child(_carte_ui(carte, false))
	for i in _main_nova.size():
		_cartes_nova.add_child(_carte_ui(_main_nova[i], i == 1 and _carte_cachee))
	if _main_joueur.is_empty():
		_total_joueur.text = "VOUS"
	else:
		_total_joueur.text = "VOUS : %d" % _total(_main_joueur)
	if _main_nova.is_empty():
		_total_nova.text = "NOVA"
	elif _carte_cachee:
		_total_nova.text = "NOVA : %d + ?" % _total([_main_nova[0]])
	else:
		_total_nova.text = "NOVA : %d" % _total(_main_nova)
	_maj_score()


func _carte_ui(carte: Array, cachee: bool) -> Control:
	var v: int = carte[0]
	var c: int = carte[1]
	var rouge := c == 1 or c == 2
	var couleur_texte := Color(0.8, 0.1, 0.2) if rouge else Color(0.08, 0.08, 0.12)
	var panneau := PanelContainer.new()
	panneau.custom_minimum_size = Vector2(100, 140)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(10)
	style.set_border_width_all(3)
	style.set_content_margin_all(6)
	if cachee:
		style.bg_color = Color(0.06, 0.08, 0.2)
		style.border_color = Color(1, 0.3, 0.9)
	else:
		style.bg_color = Color(0.96, 0.95, 0.92)
		style.border_color = Color(0.3, 0.9, 1)
	panneau.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panneau.add_child(col)
	if cachee:
		var q := _texte("?", 64, Color(1, 0.3, 0.9))
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(q)
		return panneau
	var coin := _texte(VALEURS[v], 20, couleur_texte)
	coin.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(coin)
	var grand := _texte(VALEURS[v], 48, couleur_texte)
	grand.autowrap_mode = TextServer.AUTOWRAP_OFF
	grand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grand.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grand)
	var nom := _texte(COULEURS[c], 16, couleur_texte)
	nom.autowrap_mode = TextServer.AUTOWRAP_OFF
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(nom)
	return panneau


func _maj_score() -> void:
	if _lbl_score:
		_lbl_score.text = "Vos jetons : %d        Banque de NOVA : %d        Mise : %d" % [_jetons_joueur(), _banque, _mise]


func _maj_ecran() -> void:
	var e = get_node_or_null(ecran)
	if e:
		var j := 0
		var v = _visite if _visite else get_tree().get_first_node_in_group("visite")
		if v:
			j = v.jetons
		e.text = "VOUS : %d     NOVA : %d" % [j, _banque]


# ---------------------------------------------------------------- clavier

func _input(event: InputEvent) -> void:
	if _ui == null or not _ui.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_fermer()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_T:
				_tirer()
				get_viewport().set_input_as_handled()
			KEY_R:
				_rester()
				get_viewport().set_input_as_handled()
			KEY_C:
				_conseil()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_KP_1:
				if _etat == "mise":
					_choisir_mise(1)
			KEY_2, KEY_KP_2:
				if _etat == "mise" and _jetons_joueur() >= 2:
					_choisir_mise(2)
			KEY_3, KEY_KP_3:
				if _etat == "mise" and _jetons_joueur() >= 3:
					_choisir_mise(3)


# ---------------------------------------------------------------- interface (accessible)

func _creer_interface() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 10
	_ui.visible = false
	add_child(_ui)

	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, 0.7)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(voile)

	var panneau := PanelContainer.new()
	panneau.set_anchors_preset(Control.PRESET_FULL_RECT)
	panneau.offset_left = 60
	panneau.offset_top = 20
	panneau.offset_right = -60
	panneau.offset_bottom = -20
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.1, 0.97)
	style.border_color = Color(0.25, 0.9, 1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(18)
	panneau.add_theme_stylebox_override("panel", style)
	_ui.add_child(panneau)

	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 8)
	panneau.add_child(colonne)

	var titre := _texte("BLACKJACK DE NOVA", 38, Color(0.3, 0.95, 1))
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(titre)
	_lbl_score = _texte("", 22, Color(1, 0.85, 0.3))
	_lbl_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(_lbl_score)

	_total_nova = _texte("NOVA", 24, Color(1, 0.45, 0.9))
	colonne.add_child(_total_nova)
	_cartes_nova = HBoxContainer.new()
	_cartes_nova.custom_minimum_size = Vector2(0, 140)
	_cartes_nova.add_theme_constant_override("separation", 10)
	colonne.add_child(_cartes_nova)

	_total_joueur = _texte("VOUS", 24, Color(0.45, 1, 0.6))
	colonne.add_child(_total_joueur)
	_cartes_joueur = HBoxContainer.new()
	_cartes_joueur.custom_minimum_size = Vector2(0, 140)
	_cartes_joueur.add_theme_constant_override("separation", 10)
	colonne.add_child(_cartes_joueur)

	_lbl_nova = _texte("", 24, Color.WHITE)
	colonne.add_child(_lbl_nova)
	_lbl_analyse = _texte("", 19, Color(0.75, 0.7, 1))
	colonne.add_child(_lbl_analyse)

	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 14)
	colonne.add_child(bas)

	_rangee_mise = HBoxContainer.new()
	_rangee_mise.add_theme_constant_override("separation", 10)
	bas.add_child(_rangee_mise)
	var groupe := ButtonGroup.new()
	for i in MISES.size():
		var valeur: int = MISES[i]
		var b := _bouton("%d jeton%s (%d)" % [valeur, "s" if valeur > 1 else "", i + 1], Color(1, 0.85, 0.3))
		b.toggle_mode = true
		b.button_group = groupe
		b.set_meta("mise", valeur)
		b.custom_minimum_size = Vector2(160, 52)
		b.pressed.connect(_choisir_mise.bind(valeur))
		_rangee_mise.add_child(b)
		_btn_mises.append(b)
	_btn_distribuer = _bouton("Distribuer (Entrée)", Color(0.3, 0.95, 1))
	_btn_distribuer.pressed.connect(_distribuer)
	_rangee_mise.add_child(_btn_distribuer)

	_rangee_jeu = HBoxContainer.new()
	_rangee_jeu.add_theme_constant_override("separation", 10)
	bas.add_child(_rangee_jeu)
	_btn_tirer = _bouton("Tirer (T)", Color(0.45, 1, 0.6))
	_btn_tirer.pressed.connect(_tirer)
	_rangee_jeu.add_child(_btn_tirer)
	_btn_rester = _bouton("Rester (R)", Color(1, 0.55, 0.85))
	_btn_rester.pressed.connect(_rester)
	_rangee_jeu.add_child(_btn_rester)
	_btn_conseil = _bouton("Conseil (C)", Color(0.75, 0.7, 1))
	_btn_conseil.pressed.connect(_conseil)
	_rangee_jeu.add_child(_btn_conseil)

	var espace := Control.new()
	espace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bas.add_child(espace)
	_btn_suivant = _bouton("Main suivante (Entrée)", Color(0.3, 0.95, 1))
	_btn_suivant.pressed.connect(_suivant)
	bas.add_child(_btn_suivant)
	var quitter := _bouton("Quitter (Échap)", Color(0.8, 0.8, 0.85))
	quitter.pressed.connect(_fermer)
	bas.add_child(quitter)


func _texte(t: String, taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	return l


func _bouton(t: String, couleur: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(190, 52)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", couleur)
	b.add_theme_color_override("font_pressed_color", Color.BLACK)
	b.add_theme_color_override("font_hover_pressed_color", Color.BLACK)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.1, 0.2)
	normal.border_color = couleur
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(8)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Color(0.14, 0.17, 0.32)
	var appuye: StyleBoxFlat = normal.duplicate()
	appuye.bg_color = couleur
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(1, 1, 0.2)
	focus.set_border_width_all(5)
	focus.set_corner_radius_all(8)
	var desactive: StyleBoxFlat = normal.duplicate()
	desactive.bg_color = Color(0.05, 0.05, 0.08)
	desactive.border_color = Color(0.3, 0.3, 0.35)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", appuye)
	b.add_theme_stylebox_override("hover_pressed", appuye)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", desactive)
	return b
