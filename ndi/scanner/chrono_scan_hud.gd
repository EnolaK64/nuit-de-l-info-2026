extends CanvasLayer
## HUD minimaliste monochrome du scanner ChronoScan-46 (haut-droite, 3 mesures temps réel).

const ChronoScanSensor := preload("res://scanner/chrono_scan_sensor.gd")
const MetricGraph := preload("res://scanner/metric_graph.gd")

const COLOR_IDLE := Color(0.45, 0.45, 0.45, 1.0)
const COLOR_SCAN := Color(0.75, 0.75, 0.75, 1.0)
const COLOR_ALERT := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_ALERT_DIM := Color(0.35, 0.35, 0.35, 1.0)

@onready var sensor: ChronoScanSensor = $ChronoScanSensor
@onready var intro_popup: AcceptDialog = $ScannerIntroPopup
@onready var toggle_button: Button = $Root/TopRightAnchor/ToggleButton
@onready var graph_panel: PanelContainer = $Root/TopRightAnchor/GraphPanel
@onready var title_label: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/Header/TitleLabel
@onready var state_badge: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/Header/StateBadge
@onready var help_button: Button = $Root/TopRightAnchor/GraphPanel/Margin/Content/Header/HelpButton
@onready var distance_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection/DistanceHeader/DistanceTitle
@onready var distance_value: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection/DistanceHeader/DistanceValue
@onready var distance_bar: ProgressBar = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection/DistanceBar
@onready var distance_hint: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/DistanceSection/DistanceHint
@onready var temp_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/TempSection/TempHeader/TempTitle
@onready var temp_value: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/TempSection/TempHeader/TempValue
@onready var temp_graph: MetricGraph = $Root/TopRightAnchor/GraphPanel/Margin/Content/TempSection/TemperatureGraph
@onready var rad_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/RadSection/RadHeader/RadTitle
@onready var rad_value: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/RadSection/RadHeader/RadValue
@onready var rad_graph: MetricGraph = $Root/TopRightAnchor/GraphPanel/Margin/Content/RadSection/RadiationGraph
@onready var alert_label: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/AlertLabel
@onready var logs_title: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/LogsTitle
@onready var logs_label: Label = $Root/TopRightAnchor/GraphPanel/Margin/Content/LogsLabel
@onready var simulate_button: Button = $Root/TopRightAnchor/GraphPanel/Margin/Content/SimulateExceedanceButton

var _toggle_style_normal: StyleBoxFlat
var _toggle_style_hover: StyleBoxFlat
var _panel_style: StyleBoxFlat
var _bar_fill_style: StyleBoxFlat
var _alert_label_style: StyleBoxFlat

var _last_distance: float = 2.0
var _last_temp: float = 24.0
var _last_rad: float = 2.0


func _ready() -> void:
	_setup_styles()

	graph_panel.visible = false
	alert_label.visible = false

	toggle_button.pressed.connect(_on_toggle_pressed)
	help_button.pressed.connect(_on_help_pressed)
	simulate_button.pressed.connect(_on_simulate_exceedance_pressed)
	sensor.telemetry_updated.connect(_on_telemetry_updated)
	sensor.state_changed.connect(_on_state_changed)
	sensor.logs_updated.connect(_on_logs_updated)

	_refresh_logs(sensor.logs)
	_refresh_ui(sensor.distance, sensor.temperature, sensor.radiation, sensor.state)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		_on_toggle_pressed()


func _process(_delta: float) -> void:
	if sensor.state == ChronoScanSensor.State.ALERT:
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.01)
		var border := COLOR_ALERT_DIM.lerp(COLOR_ALERT, pulse)
		_toggle_style_normal.border_color = border
		_toggle_style_hover.border_color = border
		_panel_style.border_color = border
		_alert_label_style.border_color = border
		_bar_fill_style.bg_color = Color(0.65, 0.65, 0.65, 1.0).lerp(Color.WHITE, pulse)
		state_badge.add_theme_color_override("font_color", border)
		toggle_button.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 1.0).lerp(Color.WHITE, pulse))


func _setup_styles() -> void:
	_toggle_style_normal = StyleBoxFlat.new()
	_toggle_style_normal.bg_color = Color(0.08, 0.08, 0.08, 0.90)
	_toggle_style_normal.border_color = COLOR_IDLE
	_toggle_style_normal.set_border_width_all(1)
	_toggle_style_normal.set_corner_radius_all(6)
	_toggle_style_normal.content_margin_left = 12
	_toggle_style_normal.content_margin_right = 12
	_toggle_style_normal.content_margin_top = 6
	_toggle_style_normal.content_margin_bottom = 6

	_toggle_style_hover = _toggle_style_normal.duplicate()
	_toggle_style_hover.bg_color = Color(0.16, 0.16, 0.16, 0.96)

	toggle_button.add_theme_stylebox_override("normal", _toggle_style_normal)
	toggle_button.add_theme_stylebox_override("hover", _toggle_style_hover)
	toggle_button.add_theme_stylebox_override("pressed", _toggle_style_hover)

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.08, 0.08, 0.08, 0.92)
	_panel_style.border_color = COLOR_IDLE
	_panel_style.set_border_width_all(1)
	_panel_style.set_corner_radius_all(6)
	graph_panel.add_theme_stylebox_override("panel", _panel_style)

	var help_style := StyleBoxFlat.new()
	help_style.bg_color = Color(0.14, 0.14, 0.14, 0.95)
	help_style.border_color = Color(0.45, 0.45, 0.45, 1.0)
	help_style.set_border_width_all(1)
	help_style.set_corner_radius_all(4)
	help_style.content_margin_left = 4
	help_style.content_margin_right = 4
	help_style.content_margin_top = 1
	help_style.content_margin_bottom = 1

	var help_hover := help_style.duplicate()
	help_hover.bg_color = Color(0.24, 0.24, 0.24, 0.98)
	help_hover.border_color = Color(0.80, 0.80, 0.80, 1.0)

	help_button.add_theme_stylebox_override("normal", help_style)
	help_button.add_theme_stylebox_override("hover", help_hover)
	help_button.add_theme_stylebox_override("pressed", help_hover)
	help_button.add_theme_color_override("font_color", Color(0.90, 0.90, 0.90, 1.0))

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.05, 0.05, 0.05, 0.95)
	bar_bg.border_color = Color(0.32, 0.32, 0.32, 1.0)
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(3)

	_bar_fill_style = StyleBoxFlat.new()
	_bar_fill_style.bg_color = Color(0.55, 0.55, 0.55, 1.0)
	_bar_fill_style.set_corner_radius_all(2)

	distance_bar.add_theme_stylebox_override("background", bar_bg)
	distance_bar.add_theme_stylebox_override("fill", _bar_fill_style)

	_alert_label_style = StyleBoxFlat.new()
	_alert_label_style.bg_color = Color(0.16, 0.16, 0.16, 0.96)
	_alert_label_style.border_color = COLOR_ALERT
	_alert_label_style.set_border_width_all(1)
	_alert_label_style.set_corner_radius_all(4)
	_alert_label_style.content_margin_left = 8
	_alert_label_style.content_margin_right = 8
	_alert_label_style.content_margin_top = 5
	_alert_label_style.content_margin_bottom = 5
	alert_label.add_theme_stylebox_override("normal", _alert_label_style)
	alert_label.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98, 1.0))

	var logs_style := StyleBoxFlat.new()
	logs_style.bg_color = Color(0.05, 0.05, 0.05, 0.92)
	logs_style.border_color = Color(0.25, 0.25, 0.25, 1.0)
	logs_style.set_border_width_all(1)
	logs_style.set_corner_radius_all(4)
	logs_style.content_margin_left = 8
	logs_style.content_margin_right = 8
	logs_style.content_margin_top = 4
	logs_style.content_margin_bottom = 4
	logs_label.add_theme_stylebox_override("normal", logs_style)
	logs_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 1.0))

	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.14, 0.14, 0.14, 0.95)
	btn_style.border_color = Color(0.45, 0.45, 0.45, 1.0)
	btn_style.set_border_width_all(1)
	btn_style.set_corner_radius_all(6)
	btn_style.content_margin_left = 10
	btn_style.content_margin_right = 10
	btn_style.content_margin_top = 5
	btn_style.content_margin_bottom = 5

	var btn_hover := btn_style.duplicate()
	btn_hover.bg_color = Color(0.22, 0.22, 0.22, 0.98)
	btn_hover.border_color = Color(0.75, 0.75, 0.75, 1.0)

	simulate_button.add_theme_stylebox_override("normal", btn_style)
	simulate_button.add_theme_stylebox_override("hover", btn_hover)
	simulate_button.add_theme_stylebox_override("pressed", btn_hover)
	simulate_button.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))

	title_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
	distance_title.add_theme_color_override("font_color", Color(0.80, 0.80, 0.80, 1.0))
	distance_value.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
	distance_hint.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55, 1.0))
	temp_title.add_theme_color_override("font_color", Color(0.80, 0.80, 0.80, 1.0))
	temp_value.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
	rad_title.add_theme_color_override("font_color", Color(0.80, 0.80, 0.80, 1.0))
	rad_value.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
	logs_title.add_theme_color_override("font_color", Color(0.68, 0.68, 0.68, 1.0))


func _on_toggle_pressed() -> void:
	graph_panel.visible = not graph_panel.visible
	_update_toggle_text(_last_distance, _last_temp, _last_rad)


func _on_help_pressed() -> void:
	if intro_popup != null and intro_popup.has_method("open_popup"):
		intro_popup.open_popup()


func _on_simulate_exceedance_pressed() -> void:
	sensor.simulate_exceedance()


func _on_telemetry_updated(dist: float, temp: float, rad: float, current_state: int) -> void:
	_refresh_ui(dist, temp, rad, current_state)


func _on_state_changed(_new_state: int) -> void:
	_refresh_ui(sensor.distance, sensor.temperature, sensor.radiation, sensor.state)


func _on_logs_updated(new_logs: Array[String]) -> void:
	_refresh_logs(new_logs)


func _refresh_ui(dist: float, temp: float, rad: float, current_state: int) -> void:
	_last_distance = dist
	_last_temp = temp
	_last_rad = rad
	_update_toggle_text(dist, temp, rad)

	distance_value.text = "%.2f m" % dist
	distance_bar.value = clampf(dist, distance_bar.min_value, distance_bar.max_value)
	temp_value.text = "%.1f °C" % temp
	rad_value.text = "%.1f µT" % rad

	var accent := _get_state_color(current_state)
	var is_alert := current_state == ChronoScanSensor.State.ALERT

	if not is_alert:
		_toggle_style_normal.border_color = accent
		_toggle_style_hover.border_color = accent
		_panel_style.border_color = accent
		_bar_fill_style.bg_color = Color(0.78, 0.78, 0.78, 1.0) if current_state == ChronoScanSensor.State.SCAN else Color(0.50, 0.50, 0.50, 1.0)
		toggle_button.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
		state_badge.add_theme_color_override("font_color", accent)

	state_badge.text = sensor.get_state_label()
	alert_label.visible = is_alert
	temp_graph.update_data(sensor.temp_history, is_alert)
	rad_graph.update_data(sensor.radiation_history, is_alert)


func _refresh_logs(entries: Array[String]) -> void:
	if entries.is_empty():
		logs_label.text = "—"
		return
	var start_idx := maxi(0, entries.size() - 5)
	var visible_entries: PackedStringArray = PackedStringArray()
	for i in range(start_idx, entries.size()):
		visible_entries.append(entries[i])
	logs_label.text = "\n".join(visible_entries)


func _update_toggle_text(dist: float, temp: float, rad: float) -> void:
	var arrow := "▴" if graph_panel.visible else "▾"
	toggle_button.text = "%.1f m | %.1f °C | %.1f µT  %s" % [dist, temp, rad, arrow]


func _get_state_color(current_state: int) -> Color:
	match current_state:
		ChronoScanSensor.State.SCAN:
			return COLOR_SCAN
		ChronoScanSensor.State.ALERT:
			return COLOR_ALERT
		_:
			return COLOR_IDLE
