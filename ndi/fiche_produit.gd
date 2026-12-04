extends CanvasLayer
## FICHE PRODUIT CAMÉLÉON (défi Decathlon « Smart description »)
##
## Une seule fiche pour tous les produits : elle lit le JSON Decathlon du produit,
## détecte toute seule son profil (« produit du quotidien » ou « équipement technique »)
## et change d'apparence, de discours et de fonctionnalités en conséquence.
##
##  Niveau 1 : mise en page différente selon le profil (chaussettes : lots, couleurs,
##             résistance / vélo : composants, fiche technique, atelier).
##  Niveau 2 : guide des tailles intelligent, accessoires recommandés, seconde vie,
##             impact carbone, réservation atelier.
##  Niveau 3 : navigation clavier, contraste élevé, lecture épurée, taille du texte,
##             synthèse vocale.
##  Niveau 4 : moteur d'adaptation au niveau (débutant / expert) : vulgarisation
##             automatique avec un glossaire, ordre des sections, détail des données.

const GLOSSAIRE := {
	"1x12": "un seul plateau à l'avant et 12 vitesses à l'arrière : plus simple à utiliser, moins de réglages.",
	"hydraulique": "freins à huile : on freine fort avec un seul doigt, même sous la pluie.",
	"disque": "le frein serre un disque au centre de la roue, plus efficace que sur la jante.",
	"carbone": "matériau très léger et rigide, qui absorbe les vibrations.",
	"aluminium": "métal léger qui ne rouille pas.",
	"gravel": "vélo entre la route et le VTT, fait pour les chemins de terre et de gravier.",
	"bikepacking": "voyage à vélo en autonomie, avec des sacoches.",
	"transmission": "la chaîne, les pignons et le dérailleur : tout ce qui fait avancer le vélo.",
	"cintre": "c'est le guidon.",
	"potence": "la pièce qui relie le guidon au cadre.",
	"géométrie": "les angles et longueurs du cadre, qui décident si on est assis droit ou penché.",
	"bouclette": "tissu plus épais là où ça frotte (talon, orteils, plante du pied) : plus de confort.",
	"élasthanne": "fibre élastique : la chaussette tient bien sans glisser.",
	"polyester": "fibre synthétique qui sèche vite et résiste à l'usure.",
	"abrasion": "l'usure due aux frottements.",
}

const TAILLES_VELO := [   # taille du cycliste (cm) -> taille de cadre
	[160, "XS"], [168, "S"], [176, "M"], [184, "L"], [192, "XL"], [999, "XXL"],
]

var _data: Dictionary = {}
var _chemin := ""
var _profil := "quotidien"          # quotidien | technique
var _raisons: Array = []
var _modeles: Array = []
var _niveau := "debutant"           # debutant | expert
var _epure := false
var _contraste := false
var _echelle := 1.0
var _couleur := 0
var _lots := 1
var _pointure := 40
var _hauteur := 175
var _creneau := ""
var _joueur = null
var _mode_ecran := Window.CONTENT_SCALE_MODE_VIEWPORT
var _taille_ecran := Vector2i(1280, 800)
var _focus_nom := ""

var _fond: ColorRect
var _panneau: PanelContainer
var _barre: HFlowContainer
var _badge: Label
var _defilement: ScrollContainer
var _contenu: VBoxContainer
var _btn_debutant: Button
var _btn_expert: Button
var _btn_epure: Button
var _btn_contraste: Button
var _btn_fermer: Button


func _ready() -> void:
	add_to_group("fiche_produit")
	layer = 15
	visible = false
	_creer_cadre()


# ================================================================ ouverture / fermeture

func ouvrir(chemin_json: String) -> void:
	if not _charger(chemin_json):
		return
	var cam := get_viewport().get_camera_3d()
	_joueur = cam.get_parent() if cam else null
	if _joueur:
		_joueur.set_physics_process(false)
		_joueur.set("velocity", Vector3.ZERO)
	var w := get_window()
	_mode_ecran = w.content_scale_mode
	_taille_ecran = w.content_scale_size
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = Vector2i(1280, 800)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_construire()
	if _niveau == "debutant":
		_btn_debutant.grab_focus()
	else:
		_btn_expert.grab_focus()


func fermer() -> void:
	if DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()
	visible = false
	var w := get_window()
	w.content_scale_mode = _mode_ecran
	w.content_scale_size = _taille_ecran
	if _joueur:
		_joueur.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		fermer()
		get_viewport().set_input_as_handled()


# ================================================================ réactions aux boutons

func _sur_debutant() -> void:
	_niveau = "debutant"
	_construire()


func _sur_expert() -> void:
	_niveau = "expert"
	_construire()


func _sur_epure() -> void:
	_epure = _btn_epure.button_pressed
	_construire()


func _sur_contraste() -> void:
	_contraste = _btn_contraste.button_pressed
	_construire()


func _plus_petit() -> void:
	_echelle = max(0.8, _echelle - 0.1)
	_construire()


func _plus_grand() -> void:
	_echelle = min(1.6, _echelle + 0.1)
	_construire()


func _choisir_couleur(i: int) -> void:
	_couleur = i
	_construire()


func _choisir_lots(n: int) -> void:
	_lots = n
	_construire()


func _changer_pointure(v: float) -> void:
	_pointure = int(v)
	_construire()


func _changer_hauteur(v: float) -> void:
	_hauteur = int(v)
	_construire()


func _reserver(creneau: String) -> void:
	_creneau = creneau
	_construire()


func _maj1(t: String) -> String:
	t = t.strip_edges()
	return t if t.is_empty() else t.left(1).to_upper() + t.substr(1)


# ================================================================ données

func _charger(chemin: String) -> bool:
	var f := FileAccess.open(chemin, FileAccess.READ)
	if f == null:
		push_error("Fiche produit : impossible d'ouvrir " + chemin)
		return false
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Fiche produit : JSON invalide " + chemin)
		return false
	if chemin != _chemin:
		_creneau = ""
		_couleur = 0
		_lots = 1
	_chemin = chemin
	_data = d
	_modeles.clear()
	for m in d.get("models", []):
		var c: Dictionary = m["colors"][0] if not m.get("colors", []).is_empty() else {}
		var skus: Array = []
		for s in m.get("skus", []):
			var pointures: Array = []
			for g in s.get("sizeGroups", []):
				for it in g.get("sizeGroupItems", []):
					pointures.append(str(it.get("label", "")))
			var poids = s.get("weight", {})
			skus.append({
				"taille": str(s.get("sizeValueLabel", "")),
				"prix": float(s.get("price", 0.0)),
				"ancien": float(s["previousPrice"]) if s.get("previousPrice") != null else 0.0,
				"dispo": bool(s.get("isSkuAvailable", true)),
				"pointures": pointures,
				"qte": int(s["itemQuantity"]) if s.get("itemQuantity") != null else 1,
				"poids": float(poids.get("value", 0.0)) if typeof(poids) == TYPE_DICTIONARY else 0.0,
			})
		_modeles.append({
			"couleur": str(c.get("colorLabel", "")),
			"hexa": str(c.get("colorHexa", "#888888")),
			"composition": str(m.get("composition", "")),
			"livraison": m.get("leadTimes") != null,
			"skus": skus,
		})
	# couleur par défaut : la première qui a du stock
	if _couleur >= _modeles.size() or not _a_du_stock(_couleur):
		for i in _modeles.size():
			if _a_du_stock(i):
				_couleur = i
				break
	_detecter_profil()
	return true


func _a_du_stock(i: int) -> bool:
	for s in _modeles[i]["skus"]:
		if s["dispo"]:
			return true
	return false


# Le caméléon décide tout seul quel « moule » utiliser, à partir des données.
func _detecter_profil() -> void:
	_raisons.clear()
	var score := 0
	var prix := _prix_min()
	if prix >= 100.0:
		score += 2
		_raisons.append("prix élevé (%s)" % _euros(prix))
	var nb_fonc: int = _data.get("functionalities", []).size()
	if nb_fonc >= 5:
		score += 1
		_raisons.append("%d composants décrits" % nb_fonc)
	for sv in _data.get("structurationValues", []):
		var v := str(sv.get("structurationValueLabel", "")).to_lower()
		if v == "confirmé" or v == "expert":
			score += 1
			_raisons.append("pratique « %s »" % v)
	if _data.has("notice"):
		score += 1
		_raisons.append("notice technique")
	_profil = "technique" if score >= 2 else "quotidien"
	if _raisons.is_empty():
		_raisons.append("produit simple, petit prix")


func _prix_min() -> float:
	var p := INF
	for m in _modeles:
		for s in m["skus"]:
			if s["prix"] > 0.0:
				p = min(p, s["prix"])
	return 0.0 if p == INF else p


func _structuration() -> Array:
	var out: Array = []
	for sv in _data.get("structurationValues", []):
		var v := str(sv.get("structurationValueLabel", "")).strip_edges()
		if v.to_lower().begins_with("non concern"):
			continue
		out.append([str(sv.get("structurationTypeLabel", "")), v])
	return out


func _valeur_structure(cle: String) -> String:
	for sv in _structuration():
		if sv[0].to_lower() == cle:
			return sv[1]
	return ""


func _sports() -> Array:
	var out: Array = []
	for s in _data.get("sports", []):
		out.append(str(s.get("sportLabel", "")))
	return out


# ================================================================ moteur d'adaptation (niveau 4)

# Version débutant : la première phrase, sans jargon, + les définitions des mots techniques trouvés.
func _vulgariser(texte: String) -> String:
	var t := texte.replace("\n", " ").strip_edges()
	var fin := t.find(". ")
	if fin > 0 and fin < 220:
		t = t.substr(0, fin + 1)
	elif t.length() > 220:
		t = t.substr(0, 217) + "..."
	return t


func _termes_trouves(texte: String) -> Array:
	var bas := texte.to_lower()
	var out: Array = []
	for mot in GLOSSAIRE.keys():
		if bas.find(mot) >= 0:
			out.append(mot)
	return out


func _texte_niveau(texte: String) -> String:
	return _vulgariser(texte) if _niveau == "debutant" else texte.strip_edges()


func _resume_vocal() -> String:
	var t := "%s. " % str(_data.get("webLabel", ""))
	var m = _modeles[_couleur] if not _modeles.is_empty() else null
	if m:
		var s = m["skus"][0]
		t += "Prix : %s. " % _euros(s["prix"]).replace("€", "euros")
	t += _vulgariser(str(_data.get("catchline", ""))) + " "
	if _profil == "technique":
		t += "Taille conseillée pour %d centimètres : %s. " % [_hauteur, _taille_velo(_hauteur)]
	else:
		t += "Pour une pointure %d, prenez la taille %s. " % [_pointure, _taille_chaussette(_pointure)]
	return t


# ================================================================ guides des tailles (niveau 2)

func _taille_velo(cm: int) -> String:
	for palier in TAILLES_VELO:
		if cm < palier[0]:
			return palier[1]
	return "XXL"


func _taille_chaussette(p: int) -> String:
	if _modeles.is_empty():
		return "?"
	for s in _modeles[_couleur]["skus"]:
		if str(p) in s["pointures"]:
			return s["taille"]
	return "hors gamme"


func _sku_choisi():
	if _modeles.is_empty():
		return null
	var cible := _taille_velo(_hauteur) if _profil == "technique" else _taille_chaussette(_pointure)
	for s in _modeles[_couleur]["skus"]:
		if s["taille"] == cible or (cible == "XXL" and s["taille"] == "XXL"):
			return s
	return _modeles[_couleur]["skus"][0]


# ================================================================ palette (niveau 1 + 3)

func _pal() -> Dictionary:
	if _contraste:
		return {"fond": Color.BLACK, "carte": Color(0.05, 0.05, 0.05), "texte": Color.WHITE, "doux": Color(0.9, 0.9, 0.9),
			"accent": Color(1, 0.9, 0.1), "sur_accent": Color.BLACK, "bord": Color.WHITE, "rayon": 4}
	if _profil == "technique":
		return {"fond": Color(0.07, 0.08, 0.1), "carte": Color(0.12, 0.13, 0.16), "texte": Color(0.93, 0.94, 0.96), "doux": Color(0.65, 0.68, 0.74),
			"accent": Color(1, 0.48, 0.12), "sur_accent": Color.BLACK, "bord": Color(0.25, 0.27, 0.32), "rayon": 4}
	return {"fond": Color(0.96, 0.97, 0.99), "carte": Color.WHITE, "texte": Color(0.07, 0.1, 0.2), "doux": Color(0.35, 0.4, 0.5),
		"accent": Color(0.0, 0.51, 0.76), "sur_accent": Color.WHITE, "bord": Color(0.82, 0.86, 0.92), "rayon": 18}


func _fs(n: int) -> int:
	var f := _echelle
	if _profil == "quotidien":
		f *= 1.12
	if _epure:
		f *= 1.12
	return int(round(n * f))


# ================================================================ cadre fixe (barre d'outils)

func _creer_cadre() -> void:
	_fond = ColorRect.new()
	_fond.color = Color(0, 0, 0, 0.6)
	_fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fond)

	_panneau = PanelContainer.new()
	_panneau.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panneau.offset_left = 50
	_panneau.offset_right = -50
	_panneau.offset_top = 24
	_panneau.offset_bottom = -24
	add_child(_panneau)

	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 10)
	_panneau.add_child(colonne)

	_badge = Label.new()
	colonne.add_child(_badge)

	_barre = HFlowContainer.new()
	_barre.add_theme_constant_override("h_separation", 8)
	_barre.add_theme_constant_override("v_separation", 8)
	colonne.add_child(_barre)

	var groupe := ButtonGroup.new()
	_btn_debutant = _outil("Débutant", _sur_debutant)
	_btn_debutant.toggle_mode = true
	_btn_debutant.button_group = groupe
	_btn_expert = _outil("Expert", _sur_expert)
	_btn_expert.toggle_mode = true
	_btn_expert.button_group = groupe
	_btn_debutant.button_pressed = true
	_btn_epure = _outil("Lecture épurée", _sur_epure)
	_btn_epure.toggle_mode = true
	_btn_contraste = _outil("Contraste élevé", _sur_contraste)
	_btn_contraste.toggle_mode = true
	_outil("A-", _plus_petit)
	_outil("A+", _plus_grand)
	_outil("Écouter", _lire_a_voix_haute)
	_btn_fermer = _outil("Fermer (Échap)", fermer)

	_defilement = ScrollContainer.new()
	_defilement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonne.add_child(_defilement)
	_contenu = VBoxContainer.new()
	_contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defilement.add_child(_contenu)


func _outil(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	_barre.add_child(b)
	return b


func _lire_a_voix_haute() -> void:
	if DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()
		return
	var voix := DisplayServer.tts_get_voices_for_language("fr")
	if voix.is_empty():
		push_warning("Aucune voix française trouvée pour la synthèse vocale.")
		return
	DisplayServer.tts_speak(_resume_vocal(), voix[0])


# ================================================================ construction de la fiche

func _construire() -> void:
	var p := _pal()
	# style général selon le profil
	var st := StyleBoxFlat.new()
	st.bg_color = p["fond"]
	st.set_corner_radius_all(p["rayon"])
	st.set_border_width_all(3 if _contraste else 1)
	st.border_color = p["bord"]
	st.set_content_margin_all(22)
	_panneau.add_theme_stylebox_override("panel", st)
	for b in _barre.get_children():
		if b is Button:
			_styler_bouton(b, false)
	_badge.text = ("PROFIL DÉTECTÉ : ÉQUIPEMENT TECHNIQUE" if _profil == "technique" else "PROFIL DÉTECTÉ : PRODUIT DU QUOTIDIEN")
	_badge.add_theme_color_override("font_color", p["accent"])
	_badge.add_theme_font_size_override("font_size", _fs(15))

	var focus := get_viewport().gui_get_focus_owner()
	_focus_nom = str(focus.name) if focus and _contenu.is_ancestor_of(focus) else ""
	for enfant in _contenu.get_children():
		_contenu.remove_child(enfant)
		enfant.queue_free()
	_contenu.add_theme_constant_override("separation", 14 if not _epure else 22)

	_entete()
	if _profil == "technique":
		_fiche_technique()
	else:
		_fiche_quotidien()

	if _focus_nom != "":
		var n := _contenu.find_child(_focus_nom, true, false)
		if n is Control:
			(n as Control).grab_focus.call_deferred()


func _entete() -> void:
	var p := _pal()
	var nom := _label(str(_data.get("webLabel", "Produit")), 30, p["texte"])
	_contenu.add_child(nom)
	var marque := _label("%s  ·  pensé pour : %s" % [str(_data.get("brandLabel", "")), ", ".join(PackedStringArray(_sports().slice(0, 4)))], 15, p["doux"])
	_contenu.add_child(marque)
	var avis = _data.get("reviews", {})
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 24)
	_contenu.add_child(ligne)
	var s = _sku_choisi()
	if s:
		if _profil == "technique" and s["ancien"] > s["prix"]:
			var remise := int(round(100.0 * (1.0 - s["prix"] / s["ancien"])))
			ligne.add_child(_label("%s" % _euros(s["prix"]), 30, p["accent"], false))
			ligne.add_child(_label("au lieu de %s  (-%d %%)" % [_euros(s["ancien"]), remise], 17, p["doux"], false))
		elif _profil == "quotidien":
			var paires: int = s["qte"] * _lots
			ligne.add_child(_label(_euros(s["prix"] * _lots), 30, p["accent"], false))
			ligne.add_child(_label("pour %d paires  —  soit %s la paire" % [paires, _euros(s["prix"] / max(s["qte"], 1))], 17, p["doux"], false))
		else:
			ligne.add_child(_label(_euros(s["prix"]), 30, p["accent"], false))
	if typeof(avis) == TYPE_DICTIONARY and avis.has("notation"):
		ligne.add_child(_label("Note : %s / 5  (%d avis)" % [str(snappedf(float(avis["notation"]), 0.1)).replace(".", ","), int(avis.get("count", 0))], 17, p["texte"], false))
	if not _epure:
		_contenu.add_child(_label(_texte_niveau(str(_data.get("catchline", ""))), 17, p["texte"]))
		_contenu.add_child(_label("Pourquoi cette fiche ? Le caméléon a reconnu : %s." % ", ".join(PackedStringArray(_raisons)), 13, p["doux"]))


# ---------------------------------------------------------------- PRODUIT DU QUOTIDIEN (chaussettes)

func _fiche_quotidien() -> void:
	var sections := []
	if _niveau == "debutant":
		sections = ["choisir", "benefices", "entretien", "seconde_vie", "accessoires"]
	else:
		sections = ["choisir", "technique", "benefices", "entretien", "seconde_vie", "accessoires"]
	if _epure:
		sections = ["choisir", "benefices", "entretien"]
	for sec in sections:
		match sec:
			"choisir": _q_choisir()
			"benefices": _q_benefices()
			"technique": _q_technique()
			"entretien": _q_entretien()
			"seconde_vie": _q_seconde_vie()
			"accessoires": _accessoires()


func _q_choisir() -> void:
	var p := _pal()
	var c := _carte("Choisir mes chaussettes")
	# couleurs
	c.add_child(_label("Couleur :", 17, p["texte"]))
	var rang := HFlowContainer.new()
	rang.add_theme_constant_override("h_separation", 8)
	rang.add_theme_constant_override("v_separation", 8)
	c.add_child(rang)
	for i in _modeles.size():
		var m = _modeles[i]
		var txt: String = m["couleur"] + ("" if _a_du_stock(i) else "  (épuisé)")
		var b := _puce(txt, i == _couleur, "couleur_%d" % i)
		b.icon = _pastille(Color.html(m["hexa"]))
		b.disabled = not _a_du_stock(i)
		b.pressed.connect(_choisir_couleur.bind(i))
		rang.add_child(b)
	# guide des tailles intelligent
	c.add_child(_label("Guide des tailles : quelle est votre pointure ?", 17, p["texte"]))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 14)
	c.add_child(ligne)
	var sp := SpinBox.new()
	sp.name = "pointure"
	sp.min_value = 30
	sp.max_value = 50
	sp.value = _pointure
	sp.custom_minimum_size = Vector2(120, 0)
	sp.value_changed.connect(_changer_pointure)
	ligne.add_child(sp)
	var taille := _taille_chaussette(_pointure)
	var s = _sku_choisi()
	var dispo := "en stock" if s and s["dispo"] else "en rupture dans cette couleur"
	ligne.add_child(_label("Prenez la taille %s  (%s)" % [taille, dispo], 19, p["accent"], false))
	var tailles := HFlowContainer.new()
	tailles.add_theme_constant_override("h_separation", 8)
	c.add_child(tailles)
	for sk in _modeles[_couleur]["skus"]:
		var t := _puce("%s%s" % [sk["taille"], "" if sk["dispo"] else " (épuisé)"], sk["taille"] == taille, "taille_" + str(sk["taille"]).replace("/", "_"))
		t.disabled = true
		tailles.add_child(t)
	# lots
	c.add_child(_label("Combien de lots ?", 17, p["texte"]))
	var lots := HBoxContainer.new()
	lots.add_theme_constant_override("separation", 8)
	c.add_child(lots)
	var qte: int = s["qte"] if s else 3
	for n in [1, 2, 3]:
		var b := _puce("%d lot%s (%d paires)" % [n, "s" if n > 1 else "", n * qte], n == _lots, "lot_%d" % n)
		b.pressed.connect(_choisir_lots.bind(n))
		lots.add_child(b)
	if s:
		c.add_child(_label("Total : %s" % _euros(s["prix"] * _lots), 20, p["accent"]))
	if not _epure:
		c.add_child(_label("Astuce du musée : prenez toutes vos paires dans la même couleur, vous n'aurez plus jamais de chaussette orpheline !", 15, p["doux"]))


func _q_benefices() -> void:
	var p := _pal()
	var c := _carte("Ce qu'elles vous apportent")
	var rang := HFlowContainer.new()
	rang.add_theme_constant_override("h_separation", 8)
	rang.add_theme_constant_override("v_separation", 8)
	c.add_child(rang)
	for b in _data.get("productBenefits", []):
		var puce := _puce(_maj1(str(b.get("productBenefitLabel", ""))), true, "")
		puce.disabled = true
		rang.add_child(puce)
	for f in _data.get("functionalities", []):
		c.add_child(_label(str(f.get("functionalityTitle", "")), 18, p["texte"]))
		var v := str(f.get("functionalityValue", ""))
		c.add_child(_label(_texte_niveau(v), 16, p["doux"]))
		_glossaire(c, v)
	var tests := str(_data.get("labTests", ""))
	if tests != "":
		if _niveau == "debutant":
			c.add_child(_label("Résistance : testées en laboratoire contre l'usure, les UV et des lavages répétés.", 16, p["texte"]))
		else:
			c.add_child(_label("Tests : " + tests.replace("\n", " "), 15, p["doux"]))


func _q_technique() -> void:
	var p := _pal()
	var c := _carte("Fiche technique")
	if not _modeles.is_empty():
		c.add_child(_label(_modeles[_couleur]["composition"], 16, p["texte"]))
	_tableau(c, _structuration())
	var s = _sku_choisi()
	if s and s["poids"] > 0:
		c.add_child(_label("Poids du lot : %d g" % int(round(s["poids"] * 1000)), 15, p["doux"]))


func _q_entretien() -> void:
	var p := _pal()
	var c := _carte("Entretien")
	var conseils: Array = []
	for cs in _data.get("careSymbols", []):
		conseils.append(str(cs.get("careSymbolLabel", "")))
	if _niveau == "debutant":
		c.add_child(_label("Machine à 40 °C maximum, sèche-linge possible à basse température, pas de repassage.", 17, p["texte"]))
	else:
		for t in conseils:
			c.add_child(_label("• " + t, 15, p["doux"]))
	c.add_child(_label(str(_data.get("maintenanceAdv", "")).replace("\n", " "), 15, p["doux"]))


func _q_seconde_vie() -> void:
	var p := _pal()
	var c := _carte("Seconde vie & impact")
	var co2 = _data.get("climateImpactKgCO2e", {})
	if typeof(co2) == TYPE_DICTIONARY and co2.has("total"):
		var total := float(co2["total"])
		c.add_child(_label("Empreinte carbone : %s kg CO2e par lot" % str(snappedf(total, 0.01)).replace(".", ","), 18, p["texte"]))
		var parts := [["Production / matière", total - float(co2.get("use", 0)) - float(co2.get("transport", 0)) - float(co2.get("endOfLife", 0))],
			["Utilisation (lavages)", float(co2.get("use", 0))], ["Transport", float(co2.get("transport", 0))], ["Fin de vie", float(co2.get("endOfLife", 0))]]
		for pt in parts:
			var l := HBoxContainer.new()
			l.add_theme_constant_override("separation", 10)
			var nom := _label(pt[0], 15, p["doux"], false)
			nom.custom_minimum_size = Vector2(230, 0)
			l.add_child(nom)
			var barre := ProgressBar.new()
			barre.max_value = total
			barre.value = max(pt[1], 0.0)
			barre.show_percentage = false
			barre.custom_minimum_size = Vector2(320, 16)
			var plein := StyleBoxFlat.new()
			plein.bg_color = p["accent"]
			barre.add_theme_stylebox_override("fill", plein)
			l.add_child(barre)
			l.add_child(_label("%d %%" % int(round(100.0 * max(pt[1], 0.0) / total)), 15, p["doux"], false))
			c.add_child(l)
		c.add_child(_label("Le conseil : laver à 30 °C au lieu de 40 °C réduit encore la part des lavages.", 15, p["texte"]))
	c.add_child(_label("Une chaussette trouée ? Elle devient chiffon, ou se dépose dans un point de collecte textile. Les chaussettes jumelles de 2028 n'existent pas encore... alors gardez les paires ensemble.", 15, p["doux"]))


# ---------------------------------------------------------------- ÉQUIPEMENT TECHNIQUE (vélo)

func _fiche_technique() -> void:
	var sections := []
	if _niveau == "debutant":
		sections = ["en_bref", "taille", "composants", "atelier", "seconde_vie", "accessoires"]
	else:
		sections = ["fiche", "composants", "taille", "atelier", "seconde_vie", "tests", "accessoires"]
	if _epure:
		sections = ["en_bref", "taille", "atelier"]
	for sec in sections:
		match sec:
			"en_bref": _t_en_bref()
			"fiche": _t_fiche()
			"taille": _t_taille()
			"composants": _t_composants()
			"atelier": _t_atelier()
			"seconde_vie": _t_seconde_vie()
			"tests": _t_tests()
			"accessoires": _accessoires()


func _t_en_bref() -> void:
	var p := _pal()
	var c := _carte("En bref, sans jargon")
	var points := [
		["%s" % _valeur_structure("nombre de vitesse"), "Assez de vitesses pour grimper comme pour filer en descente."],
		["%s" % _valeur_structure("type de freins"), "Un freinage puissant et sûr, même sous la pluie."],
		["%s" % _valeur_structure("poids (en kg)"), "Assez léger pour le porter dans un escalier."],
		["Charge max %s" % _valeur_structure("charge maximale"), "Cycliste + équipement compris."],
		["%s" % _valeur_structure("matière du cadre de vélo"), "Un cadre qui ne rouille pas et qui est garanti à vie."],
	]
	for pt in points:
		if pt[0].strip_edges() == "" or pt[0] == "Charge max ":
			continue
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 12)
		var k := _label(_maj1(pt[0]), 18, p["accent"])
		k.custom_minimum_size = Vector2(300, 0)
		l.add_child(k)
		var v := _label(pt[1], 17, p["texte"])
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size = Vector2(300, 0)
		l.add_child(v)
		c.add_child(l)


func _t_fiche() -> void:
	var c := _carte("Fiche technique complète")
	_tableau(c, _structuration())
	var s = _sku_choisi()
	if s and s["poids"] > 0:
		c.add_child(_label("Poids mesuré (taille %s) : %s kg" % [s["taille"], str(s["poids"]).replace(".", ",")], 15, _pal()["doux"]))
	c.add_child(_label(str(_modeles[_couleur]["composition"]) if not _modeles.is_empty() else "", 15, _pal()["doux"]))


func _t_taille() -> void:
	var p := _pal()
	var c := _carte("Guide des tailles intelligent")
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 14)
	c.add_child(ligne)
	ligne.add_child(_label("Votre taille (cm) :", 17, p["texte"], false))
	var sp := SpinBox.new()
	sp.name = "hauteur"
	sp.min_value = 140
	sp.max_value = 210
	sp.value = _hauteur
	sp.custom_minimum_size = Vector2(120, 0)
	sp.value_changed.connect(_changer_hauteur)
	ligne.add_child(sp)
	var t := _taille_velo(_hauteur)
	ligne.add_child(_label("Cadre conseillé : %s" % t, 20, p["accent"], false))
	var rang := HFlowContainer.new()
	rang.add_theme_constant_override("h_separation", 8)
	c.add_child(rang)
	for sk in _modeles[_couleur]["skus"]:
		var b := _puce("%s%s" % [sk["taille"], "" if sk["dispo"] else " (épuisé)"], sk["taille"] == t, "")
		b.disabled = true
		rang.add_child(b)
	if _niveau == "expert":
		c.add_child(_label("Repères utilisés : XS < 160 cm, S 160–167, M 168–175, L 176–183, XL 184–191, XXL 192 et plus. À affiner avec l'entrejambe en magasin.", 14, p["doux"]))
	else:
		c.add_child(_label("Une estimation selon votre taille. Un vendeur peut l'ajuster en magasin.", 15, p["doux"]))


func _t_composants() -> void:
	var p := _pal()
	var c := _carte("Les composants" + (" expliqués" if _niveau == "debutant" else ""))
	var fonc: Array = _data.get("functionalities", [])
	var liste := fonc if _niveau == "expert" else fonc.slice(1, 9)
	for f in liste:
		c.add_child(_label(_maj1(str(f.get("functionalityTitle", "")).to_lower()), 18, p["accent"]))
		var v := str(f.get("functionalityValue", ""))
		c.add_child(_label(_texte_niveau(v), 15 if _niveau == "expert" else 16, p["texte"] if _niveau == "debutant" else p["doux"]))
		if _niveau == "debutant":
			_glossaire(c, v)


func _t_atelier() -> void:
	var p := _pal()
	var c := _carte("Disponibilité atelier")
	if _creneau != "":
		c.add_child(_label("Réglage de mise en route réservé : %s. Votre vélo sera prêt à rouler !" % _creneau, 18, p["accent"]))
		var b := _puce("Annuler la réservation", false, "annuler_atelier")
		b.pressed.connect(_reserver.bind(""))
		c.add_child(b)
		return
	c.add_child(_label("Prochains créneaux de réglage (selle, freins, vitesses) :", 16, p["texte"]))
	var rang := HFlowContainer.new()
	rang.add_theme_constant_override("h_separation", 8)
	rang.add_theme_constant_override("v_separation", 8)
	c.add_child(rang)
	var jours := ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
	var maintenant := int(Time.get_unix_time_from_system())
	var heures := ["10h00", "14h30", "17h00"]
	var n := 0
	for decalage in [1, 2, 3, 5]:
		var dt := Time.get_datetime_dict_from_unix_time(maintenant + decalage * 86400)
		var txt := "%s %d/%d à %s" % [jours[dt["weekday"]], dt["day"], dt["month"], heures[n % heures.size()]]
		var b := _puce(txt, false, "creneau_%d" % n)
		b.pressed.connect(_reserver.bind(txt))
		rang.add_child(b)
		n += 1


func _t_seconde_vie() -> void:
	var p := _pal()
	var c := _carte("Garantie, réparation & seconde vie")
	var g := str(_data.get("guarantee", "")).split("\n")
	c.add_child(_label(g[g.size() - 1] if g.size() > 0 else "", 17, p["texte"]))
	c.add_child(_label("Pièces détachées disponibles : le vélo se répare au lieu de se jeter.", 16, p["texte"]))
	if _niveau == "expert":
		c.add_child(_label("Entretien : " + str(_data.get("maintenanceAdv", "")).replace("\n", " "), 15, p["doux"]))
		c.add_child(_label("Stockage : " + str(_data.get("storageAdv", "")).replace("\n", " "), 15, p["doux"]))
	else:
		c.add_child(_label("Après une sortie boueuse : on rince sans jet haute pression, on sèche, on graisse la chaîne.", 16, p["doux"]))
	c.add_child(_label("Envie de changer ? Le vélo peut être revendu en seconde main et repartir pour une nouvelle vie.", 16, p["doux"]))
	var r := str(_data.get("usageRestriction", ""))
	if r != "":
		c.add_child(_label("Attention : " + r, 15, p["accent"]))


func _t_tests() -> void:
	var c := _carte("Tests en laboratoire et sur le terrain")
	c.add_child(_label(str(_data.get("labTests", "")).replace("\n", " "), 15, _pal()["doux"]))


# ---------------------------------------------------------------- commun

func _accessoires() -> void:
	var p := _pal()
	var c := _carte("Souvent pris avec")
	var sports := _sports()
	var idees: Array = []
	if "gravel" in sports or "cyclotourisme" in sports:
		idees = [["Casque", "indispensable sur les chemins"], ["Sacoches de cadre", "pour vos aventures en bikepacking"],
			["Pompe à main + kit crevaison", "les pneus de 45 mm se réparent en 5 minutes"], ["Éclairage avant/arrière", "pour rentrer après le coucher du soleil"]]
	elif "tennis" in sports or "badminton" in sports or "padel" in sports:
		idees = [["Balles de tennis", "le duo parfait pour débuter"], ["Chaussures de tennis", "l'amorti qui va avec la bouclette"],
			["Poignets éponge", "pour garder une bonne prise"], ["Sac de sport", "tout tient dedans, même les chaussettes"]]
	else:
		idees = [["Gourde", "pour rester hydraté"], ["Sac de sport", "pour tout emporter"]]
	var rang := HFlowContainer.new()
	rang.add_theme_constant_override("h_separation", 10)
	rang.add_theme_constant_override("v_separation", 10)
	c.add_child(rang)
	for i in idees:
		var carte := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = p["fond"]
		st.border_color = p["bord"]
		st.set_border_width_all(1)
		st.set_corner_radius_all(p["rayon"])
		st.set_content_margin_all(10)
		carte.add_theme_stylebox_override("panel", st)
		var v := VBoxContainer.new()
		carte.add_child(v)
		v.add_child(_label(i[0], 16, p["texte"]))
		v.add_child(_label(i[1], 13, p["doux"]))
		carte.custom_minimum_size = Vector2(250, 0)
		rang.add_child(carte)


func _glossaire(parent: Control, texte: String) -> void:
	var termes := _termes_trouves(texte)
	if termes.is_empty():
		return
	var p := _pal()
	for t in termes:
		parent.add_child(_label("  Le mot « %s » : %s" % [t, GLOSSAIRE[t]], 14, p["accent"]))


func _tableau(parent: Control, lignes: Array) -> void:
	var p := _pal()
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 6)
	parent.add_child(g)
	for l in lignes:
		var k := _label(_maj1(str(l[0])), 15, p["doux"])
		k.custom_minimum_size = Vector2(320, 0)
		g.add_child(k)
		var v := _label(str(l[1]), 15, p["texte"])
		v.custom_minimum_size = Vector2(420, 0)
		g.add_child(v)


# ================================================================ petits éléments d'interface

func _carte(titre: String) -> VBoxContainer:
	var p := _pal()
	var panneau := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = p["carte"]
	st.border_color = p["bord"]
	st.set_border_width_all(2 if _contraste else 1)
	st.set_corner_radius_all(p["rayon"])
	st.set_content_margin_all(18 if _profil == "quotidien" else 14)
	if _profil == "technique" and not _contraste:
		st.border_width_left = 4
		st.border_color = p["accent"]
	panneau.add_theme_stylebox_override("panel", st)
	_contenu.add_child(panneau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8 if not _epure else 14)
	panneau.add_child(v)
	var t := titre.to_upper() if _profil == "technique" else titre
	v.add_child(_label(t, 22, p["accent"] if _profil == "quotidien" else p["texte"]))
	return v


func _label(texte: String, taille: int, couleur: Color, retour_ligne := true) -> Label:
	var l := Label.new()
	l.text = texte
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if retour_ligne else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", _fs(taille))
	l.add_theme_color_override("font_color", couleur)
	return l


func _puce(texte: String, choisi: bool, nom: String) -> Button:
	var b := Button.new()
	b.text = texte
	if nom != "":
		b.name = nom
	b.focus_mode = Control.FOCUS_ALL
	_styler_bouton(b, choisi)
	return b


func _styler_bouton(b: Button, choisi: bool) -> void:
	var p := _pal()
	var normal := StyleBoxFlat.new()
	normal.bg_color = p["accent"] if choisi else p["carte"]
	normal.border_color = p["accent"]
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(999 if _profil == "quotidien" and not _contraste else 4)
	normal.set_content_margin_all(10)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = p["accent"].lerp(p["carte"], 0.6) if not choisi else p["accent"]
	var appuye: StyleBoxFlat = normal.duplicate()
	appuye.bg_color = p["accent"]
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(1, 0.85, 0.0) if not _contraste else Color(0, 1, 1)
	focus.set_border_width_all(4)
	focus.set_corner_radius_all(normal.corner_radius_top_left)
	var inactif: StyleBoxFlat = normal.duplicate()
	if not choisi:
		inactif.bg_color = p["carte"]
		inactif.border_color = p["bord"]
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", appuye)
	b.add_theme_stylebox_override("hover_pressed", appuye)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", inactif)
	var couleur_txt: Color = p["sur_accent"] if choisi else p["texte"]
	b.add_theme_color_override("font_color", couleur_txt)
	b.add_theme_color_override("font_hover_color", couleur_txt)
	b.add_theme_color_override("font_pressed_color", p["sur_accent"])
	b.add_theme_color_override("font_hover_pressed_color", p["sur_accent"])
	b.add_theme_color_override("font_focus_color", couleur_txt)
	b.add_theme_color_override("font_disabled_color", couleur_txt if choisi else p["doux"])
	b.add_theme_font_size_override("font_size", _fs(14) if b.get_parent() == _barre else _fs(15))


func _pastille(c: Color) -> Texture2D:
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(c)
	for i in 16:
		for j in [0, 15]:
			img.set_pixel(i, j, Color(0.5, 0.5, 0.5))
			img.set_pixel(j, i, Color(0.5, 0.5, 0.5))
	return ImageTexture.create_from_image(img)


func _euros(v: float) -> String:
	var centimes := int(round(v * 100.0))
	var entier := str(centimes / 100)
	var groupe := ""
	while entier.length() > 3:
		groupe = " " + entier.substr(entier.length() - 3) + groupe
		entier = entier.substr(0, entier.length() - 3)
	return "%s%s,%02d €" % [entier, groupe, centimes % 100]
