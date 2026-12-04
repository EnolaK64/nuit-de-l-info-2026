extends CanvasLayer
## HUD monochrome épuré du scanner ChronoScan-46 (haut-droite, 3 mesures temps réel).

const ChronoScanSensor := preload("res://scanner/chrono_scan_sensor.gd")
const MetricGraph := preload("res://scanner/metric_graph.gd")

const VOID := Color(0.039, 0.039, 0.039, 0.93)
const SURFACE := Color(0.078, 0.078, 0.078, 1.0)
const SURFACE_HOVER := Color(0.145, 0.145, 0.145, 1.0)
const HAIRLINE := Color(0.165, 0.165, 0.165, 1.0)
const MUTED := Color(0.478, 0.478, 0.478, 1.0)
const INK := Color(0.961, 0.961, 0.961, 1.0)

const ALERT_BG := Color(0.106, 0.035, 0.039, 0.95)
const ALERT_BG_HOVER := Color(0.165, 0.055, 0.060, 0.98)
const ALERT_RED_DIM := Color(0.431, 0.114, 0.114, 1.0)
const ALERT_RED := Color(0.851, 0.220, 0.220, 1.0)
const ALERT_RED_BRIGHT := Color(0.941, 0.322, 0.322, 1.0)
const ALERT_BANNER_BG := Color(0.788, 0.165, 0.165, 1.0)
const ALERT_BANNER_INK := Color(0.992, 0.949, 0.949, 1.0)
const ALERT_TEXT_SOFT := Color(0.945, 0.580, 0.580, 1.0)

@onready var sensor: ChronoScanSensor = $ChronoScanSensor
@onready var intro_popup: AcceptDialog = $ScannerIntroPopup
@onready var toggle_button: Button = $Root/TopRightAnchor/ToggleButton
@onready var graph_panel: PanelContainer = $Root/TopRightAnchor/GraphPanel
@onready var title_label: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/Header/TitleLabel
@onready var state_badge: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/Header/StateBadge
@onready var help_button: Button = $Root/TopRightAnchor/GraphPanel/Margin/Content/Header/HelpButton
@onready var divider_1: HSeparator = $Root/TopRightAnchor/GraphPanel/Margin/Content/Divider1
@onready var divider_2: HSeparator = $Root/TopRightAnchor/GraphPanel/Margin/Content/Divider2
@onready var distance_section: VBoxContainer = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection
@onready var distance_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection/DistanceHeader/DistanceTitle
@onready var distance_value: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection/DistanceHeader/DistanceValue
@onready var distance_bar: ProgressBar = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection/DistanceBar
@onready var temp_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/TempSection/TempHeader/TempTitle
@onready var temp_value: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/TempSection/TempHeader/TempValue
@onready var temp_graph: MetricGraph = $Root/TopRightAnchor/GraphPanel/Margin/Content/TempSection/TemperatureGraph
@onready var rad_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/RadSection/RadHeader/RadTitle
@onready var rad_value: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/RadSection/RadHeader/RadValue
@onready var rad_graph: MetricGraph = $Root/TopRightAnchor/GraphPanel/Margin/Content/RadSection/RadiationGraph
@onready var alert_label: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/AlertLabel
@onready var logs_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/LogsTitle
@onready var logs_label: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/LogsLabel
@onready var standards_note: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/StandardsNote
@onready var simulate_button: Button = $Root/TopRightAnchor/GraphPanel/Margin/Content/SimulateExceedanceButton

var _toggle_style_normal: StyleBoxFlat
var _toggle_style_hover: StyleBoxFlat
var _panel_style: StyleBoxFlat
var _div_style: StyleBoxLine
var _bar_fill_style: StyleBoxFlat
var _alert_style: StyleBoxFlat

var _last_has_target: bool = false
var _last_distance: float = -1.0
var _last_temp: float = 23.0
var _last_rad: float = 0.5

# Capteurs avancés (construits en code sous Content)
const AVANCE_ORDRE := ["zone", "batterie", "ventilateur", "humidite", "eclairement", "signal", "horloge", "compteurs", "marche"]
const AVANCE_TITRES := {
	"zone": "Zone", "batterie": "Batterie", "ventilateur": "Ventilateur",
	"humidite": "Humidité ambiante", "eclairement": "Éclairement œuvre",
	"signal": "Liaison radio", "horloge": "Dérive horloge",
	"compteurs": "Scans / alertes", "marche": "En service",
}
var _avance_bouton: Button
var _avance_boite: VBoxContainer
var _avance_valeurs := {}
var _batterie_barre: ProgressBar
var _batterie_fill: StyleBoxFlat
var _export_bouton: Button


func _ready() -> void:
	add_to_group("chrono_scan_hud")
	_setup_styles()
	_construire_capteurs_avances()

	graph_panel.visible = false
	alert_label.visible = false
	distance_section.visible = false

	toggle_button.pressed.connect(_on_toggle_pressed)
	help_button.pressed.connect(_on_help_pressed)
	simulate_button.pressed.connect(_on_simulate_exceedance_pressed)
	sensor.telemetry_updated.connect(_on_telemetry_updated)
	sensor.state_changed.connect(_on_state_changed)
	sensor.logs_updated.connect(_on_logs_updated)

	_refresh_logs(sensor.logs)
	_refresh_ui(sensor.has_target, sensor.distance, sensor.temperature, sensor.radiation, sensor.state)


func get_sensor() -> ChronoScanSensor:
	return sensor


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		_on_toggle_pressed()


func _process(_delta: float) -> void:
	if sensor.state == ChronoScanSensor.State.ALERT:
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.01)
		var border := ALERT_RED_DIM.lerp(ALERT_RED_BRIGHT, pulse)
		_toggle_style_normal.border_color = border
		_toggle_style_hover.border_color = ALERT_RED_BRIGHT
		_panel_style.border_color = border
		_bar_fill_style.bg_color = ALERT_RED.lerp(ALERT_RED_BRIGHT, pulse)
		state_badge.add_theme_color_override("font_color", ALERT_RED.lerp(ALERT_RED_BRIGHT, pulse))
		toggle_button.add_theme_color_override("font_color", ALERT_TEXT_SOFT.lerp(ALERT_BANNER_INK, pulse))


func _setup_styles() -> void:
	_toggle_style_normal = StyleBoxFlat.new()
	_toggle_style_normal.bg_color = VOID
	_toggle_style_normal.border_color = HAIRLINE
	_toggle_style_normal.set_border_width_all(1)
	_toggle_style_normal.set_corner_radius_all(2)
	_toggle_style_normal.content_margin_left = 12
	_toggle_style_normal.content_margin_right = 12
	_toggle_style_normal.content_margin_top = 6
	_toggle_style_normal.content_margin_bottom = 6

	_toggle_style_hover = _toggle_style_normal.duplicate()
	_toggle_style_hover.bg_color = SURFACE_HOVER
	_toggle_style_hover.border_color = MUTED

	toggle_button.add_theme_stylebox_override("normal", _toggle_style_normal)
	toggle_button.add_theme_stylebox_override("hover", _toggle_style_hover)
	toggle_button.add_theme_stylebox_override("pressed", _toggle_style_hover)

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = VOID
	_panel_style.border_color = HAIRLINE
	_panel_style.set_border_width_all(1)
	_panel_style.set_corner_radius_all(2)
	graph_panel.add_theme_stylebox_override("panel", _panel_style)

	_div_style = StyleBoxLine.new()
	_div_style.color = HAIRLINE
	_div_style.thickness = 1
	divider_1.add_theme_stylebox_override("separator", _div_style)
	divider_2.add_theme_stylebox_override("separator", _div_style)

	# Bouton ? sans bordure superflue (ghost button).
	var help_empty := StyleBoxEmpty.new()
	var help_hover := StyleBoxFlat.new()
	help_hover.bg_color = SURFACE_HOVER
	help_hover.set_corner_radius_all(2)
	help_button.add_theme_stylebox_override("normal", help_empty)
	help_button.add_theme_stylebox_override("hover", help_hover)
	help_button.add_theme_stylebox_override("pressed", help_hover)
	help_button.add_theme_color_override("font_color", MUTED)
	help_button.add_theme_color_override("font_hover_color", INK)

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = SURFACE
	bar_bg.set_corner_radius_all(1)

	_bar_fill_style = StyleBoxFlat.new()
	_bar_fill_style.bg_color = MUTED
	_bar_fill_style.set_corner_radius_all(1)

	distance_bar.add_theme_stylebox_override("background", bar_bg)
	distance_bar.add_theme_stylebox_override("fill", _bar_fill_style)

	# Bandeau d'alerte rouge clinique à fort contraste.
	_alert_style = StyleBoxFlat.new()
	_alert_style.bg_color = ALERT_BANNER_BG
	_alert_style.set_corner_radius_all(2)
	_alert_style.content_margin_left = 8
	_alert_style.content_margin_right = 8
	_alert_style.content_margin_top = 6
	_alert_style.content_margin_bottom = 6
	alert_label.add_theme_stylebox_override("normal", _alert_style)
	alert_label.add_theme_color_override("font_color", ALERT_BANNER_INK)
	alert_label.text = "Seuil critique dépassé — Scan verrouillé pendant le refroidissement"

	# Logs sans boîte imbriquée : texte calme directement sur la surface du panneau.
	logs_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	logs_label.add_theme_color_override("font_color", MUTED)

	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = SURFACE
	btn_style.border_color = MUTED
	btn_style.set_border_width_all(1)
	btn_style.set_corner_radius_all(2)
	btn_style.content_margin_left = 10
	btn_style.content_margin_right = 10
	btn_style.content_margin_top = 6
	btn_style.content_margin_bottom = 6

	var btn_hover := btn_style.duplicate()
	btn_hover.bg_color = SURFACE_HOVER
	btn_hover.border_color = INK

	simulate_button.add_theme_stylebox_override("normal", btn_style)
	simulate_button.add_theme_stylebox_override("hover", btn_hover)
	simulate_button.add_theme_stylebox_override("pressed", btn_hover)
	simulate_button.add_theme_color_override("font_color", INK)

	title_label.add_theme_color_override("font_color", INK)
	distance_title.add_theme_color_override("font_color", MUTED)
	distance_value.add_theme_color_override("font_color", INK)
	temp_title.add_theme_color_override("font_color", MUTED)
	temp_value.add_theme_color_override("font_color", INK)
	rad_title.add_theme_color_override("font_color", MUTED)
	rad_value.add_theme_color_override("font_color", INK)
	logs_title.add_theme_color_override("font_color", MUTED)
	standards_note.add_theme_color_override("font_color", MUTED)


func _on_toggle_pressed() -> void:
	graph_panel.visible = not graph_panel.visible
	# Panneau ouvert : souris libérée pour pouvoir cliquer sur les boutons.
	# Panneau fermé : on reprend la souris pour regarder autour.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if graph_panel.visible else Input.MOUSE_MODE_CAPTURED
	_update_toggle_text(_last_has_target, _last_distance, _last_temp, _last_rad)


func _on_help_pressed() -> void:
	if intro_popup != null and intro_popup.has_method("open_popup"):
		intro_popup.open_popup()


func _on_simulate_exceedance_pressed() -> void:
	sensor.simulate_exceedance()


func _on_telemetry_updated(has_target: bool, dist: float, temp: float, rad: float, current_state: int) -> void:
	_refresh_ui(has_target, dist, temp, rad, current_state)


func _on_state_changed(_new_state: int) -> void:
	_refresh_ui(sensor.has_target, sensor.distance, sensor.temperature, sensor.radiation, sensor.state)


func _on_logs_updated(new_logs: Array[String]) -> void:
	_refresh_logs(new_logs)


func _refresh_ui(has_target: bool, dist: float, temp: float, rad: float, current_state: int) -> void:
	_last_has_target = has_target
	_last_distance = dist
	_last_temp = temp
	_last_rad = rad
	_update_toggle_text(has_target, dist, temp, rad)

	distance_section.visible = has_target
	if has_target:
		distance_value.text = "%.2f m" % dist
		distance_bar.value = clampf(dist, 0.0, 5.0)
	temp_value.text = "%.1f °C" % temp
	rad_value.text = "%.1f µT" % rad

	var is_alert := current_state == ChronoScanSensor.State.ALERT
	var is_scan := current_state == ChronoScanSensor.State.SCAN

	if is_alert:
		_toggle_style_normal.bg_color = ALERT_BG
		_toggle_style_hover.bg_color = ALERT_BG_HOVER
		_toggle_style_normal.border_color = ALERT_RED
		_toggle_style_hover.border_color = ALERT_RED_BRIGHT
		_panel_style.bg_color = ALERT_BG
		_panel_style.border_color = ALERT_RED
		_div_style.color = ALERT_RED_DIM
		_bar_fill_style.bg_color = ALERT_RED
		title_label.add_theme_color_override("font_color", ALERT_TEXT_SOFT)
		temp_value.add_theme_color_override("font_color", ALERT_RED_BRIGHT)
		rad_value.add_theme_color_override("font_color", ALERT_RED_BRIGHT)
		distance_value.add_theme_color_override("font_color", ALERT_BANNER_INK)
		state_badge.add_theme_color_override("font_color", ALERT_RED_BRIGHT)
		toggle_button.add_theme_color_override("font_color", ALERT_BANNER_INK)
	else:
		var border := Color(0.32, 0.32, 0.32, 1.0) if is_scan else HAIRLINE
		_toggle_style_normal.bg_color = VOID
		_toggle_style_hover.bg_color = SURFACE_HOVER
		_toggle_style_normal.border_color = border
		_toggle_style_hover.border_color = MUTED
		_panel_style.bg_color = VOID
		_panel_style.border_color = border
		_div_style.color = HAIRLINE
		_bar_fill_style.bg_color = Color(0.78, 0.78, 0.78, 1.0) if is_scan else MUTED
		title_label.add_theme_color_override("font_color", INK)
		temp_value.add_theme_color_override("font_color", INK)
		rad_value.add_theme_color_override("font_color", INK)
		distance_value.add_theme_color_override("font_color", INK)
		toggle_button.add_theme_color_override("font_color", INK)
		state_badge.add_theme_color_override("font_color", INK if is_scan else MUTED)

	state_badge.text = sensor.get_state_label()
	alert_label.visible = is_alert
	temp_graph.update_data(sensor.temp_history, is_alert)
	rad_graph.update_data(sensor.radiation_history, is_alert)
	_refresh_avance(is_alert)


func _refresh_logs(entries: Array[String]) -> void:
	if entries.is_empty():
		logs_label.text = "—"
		return
	var start_idx := maxi(0, entries.size() - 5)
	var visible_entries: PackedStringArray = PackedStringArray()
	for i in range(start_idx, entries.size()):
		visible_entries.append(entries[i])
	logs_label.text = "\n".join(visible_entries)


func _update_toggle_text(has_target: bool, dist: float, temp: float, rad: float) -> void:
	# Bouton compact : on active le ChronoScan, les mesures sont dans le panneau.
	var alerte := sensor != null and sensor.state == ChronoScanSensor.State.ALERT
	var fleche := "▾" if graph_panel.visible else "▸"
	toggle_button.text = "%s ChronoScan (T)%s" % [fleche, "  ⚠" if alerte else ""]


# ================================================================ capteurs avancés

func _construire_capteurs_avances() -> void:
	var content := alert_label.get_parent()
	var rad_section := rad_title.get_parent().get_parent()
	var idx := rad_section.get_index() + 1

	_avance_bouton = Button.new()
	_avance_bouton.flat = true
	_avance_bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_avance_bouton.focus_mode = Control.FOCUS_NONE
	_avance_bouton.add_theme_font_size_override("font_size", 11)
	_avance_bouton.add_theme_color_override("font_color", MUTED)
	_avance_bouton.add_theme_color_override("font_hover_color", INK)
	_avance_bouton.pressed.connect(_on_avance_pressed)
	content.add_child(_avance_bouton)
	content.move_child(_avance_bouton, idx)

	_avance_boite = VBoxContainer.new()
	_avance_boite.add_theme_constant_override("separation", 4)
	content.add_child(_avance_boite)
	content.move_child(_avance_boite, idx + 1)

	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 12)
	grille.add_theme_constant_override("v_separation", 2)
	_avance_boite.add_child(grille)
	for cle in AVANCE_ORDRE:
		var t := Label.new()
		t.text = AVANCE_TITRES[cle]
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_font_size_override("font_size", 11)
		t.add_theme_color_override("font_color", MUTED)
		grille.add_child(t)
		var v := Label.new()
		v.text = "—"
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_theme_font_size_override("font_size", 12)
		v.add_theme_color_override("font_color", INK)
		grille.add_child(v)
		_avance_valeurs[cle] = v

	_batterie_barre = ProgressBar.new()
	_batterie_barre.custom_minimum_size = Vector2(0, 6)
	_batterie_barre.show_percentage = false
	_batterie_barre.max_value = 100.0
	var fond := StyleBoxFlat.new()
	fond.bg_color = SURFACE
	fond.set_corner_radius_all(1)
	_batterie_fill = StyleBoxFlat.new()
	_batterie_fill.bg_color = MUTED
	_batterie_fill.set_corner_radius_all(1)
	_batterie_barre.add_theme_stylebox_override("background", fond)
	_batterie_barre.add_theme_stylebox_override("fill", _batterie_fill)
	_avance_boite.add_child(_batterie_barre)

	# Bouton d'export JSON à côté de « Simuler un dépassement »
	_export_bouton = simulate_button.duplicate(0) as Button
	_export_bouton.text = "Exporter les mesures (JSON)"
	content.add_child(_export_bouton)
	content.move_child(_export_bouton, simulate_button.get_index() + 1)
	_export_bouton.pressed.connect(_on_export_pressed)

	standards_note.text = "Seuils : 43 °C (IEC 60601-2-37) · 100 µT (ICNIRP) · 40–60 %HR · ≤ 200 lx (conservation)"
	standards_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_maj_bouton_avance()


func _on_avance_pressed() -> void:
	_avance_boite.visible = not _avance_boite.visible
	_maj_bouton_avance()


func _maj_bouton_avance() -> void:
	_avance_bouton.text = ("▾ " if _avance_boite.visible else "▸ ") + "Capteurs avancés"


func _on_export_pressed() -> void:
	var chemin := sensor.exporter_telemetrie()
	if chemin != "":
		print("ChronoScan-46 : télémétrie exportée → ", chemin)


func _valeur(cle: String, texte: String, alerte: bool) -> void:
	var l: Label = _avance_valeurs[cle]
	l.text = texte
	l.add_theme_color_override("font_color", ALERT_RED_BRIGHT if alerte else INK)


func _refresh_avance(is_alert: bool) -> void:
	if _avance_boite == null:
		return
	_valeur("zone", sensor.zone, false)
	var bat := sensor.batterie
	_valeur("batterie", "%d %%" % int(round(bat)), bat <= ChronoScanSensor.BATTERIE_FAIBLE)
	_batterie_barre.value = bat
	if bat <= ChronoScanSensor.BATTERIE_FAIBLE:
		_batterie_fill.bg_color = ALERT_RED
	else:
		_batterie_fill.bg_color = Color(0.78, 0.78, 0.78, 1.0) if bat >= 60.0 else MUTED
	_valeur("ventilateur", "arrêt" if sensor.ventilateur <= 0.0 else "%d tr/min" % int(sensor.ventilateur), is_alert)
	_valeur("humidite", "%.0f %%HR" % sensor.humidite, sensor.humidite < ChronoScanSensor.HUMIDITE_MIN or sensor.humidite > ChronoScanSensor.HUMIDITE_MAX)
	if sensor.eclairement < 0.0:
		_valeur("eclairement", "aucune œuvre visée", false)
	else:
		_valeur("eclairement", "%d lx" % int(sensor.eclairement), sensor.eclairement > ChronoScanSensor.LUX_MAX_OEUVRE)
	_valeur("signal", "%d dBm · %s" % [int(sensor.signal_dbm), sensor.get_qualite_signal()], sensor.signal_dbm <= -78.0)
	if sensor.derive_ms <= 0.0:
		_valeur("horloge", "synchronisée", false)
	else:
		_valeur("horloge", "+%d ms" % int(sensor.derive_ms), sensor.derive_ms > 50.0)
	_valeur("compteurs", "%d / %d" % [sensor.nb_scans, sensor.nb_alertes], false)
	_valeur("marche", sensor.get_temps_marche_texte(), false)
