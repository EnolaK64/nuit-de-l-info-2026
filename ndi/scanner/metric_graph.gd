class_name MetricGraph
extends Control
## Courbe temps réel monochrome épurée (sans bordure imbriquée) avec seuil critique.

const BG_COLOR := Color(0.078, 0.078, 0.078, 1.0)
const BG_ALERT := Color(0.135, 0.043, 0.047, 1.0)
const GRID_COLOR := Color(0.165, 0.165, 0.165, 1.0)
const GRID_ALERT := Color(0.290, 0.105, 0.115, 1.0)
const LABEL_COLOR := Color(0.478, 0.478, 0.478, 1.0)
const LABEL_ALERT := Color(0.740, 0.430, 0.430, 1.0)
const CRIT_LINE_NORMAL := Color(0.55, 0.55, 0.55, 0.85)
const CRIT_LINE_ALERT := Color(0.941, 0.322, 0.322, 1.0)
const CRIT_LABEL_NORMAL := Color(0.70, 0.70, 0.70, 1.0)
const CRIT_LABEL_ALERT := Color(0.941, 0.322, 0.322, 1.0)
const CURVE_COLOR := Color(0.961, 0.961, 0.961, 1.0)
const CURVE_ALERT := Color(0.941, 0.322, 0.322, 1.0)
const FILL_COLOR := Color(0.961, 0.961, 0.961, 0.08)
const FILL_ALERT := Color(0.851, 0.220, 0.220, 0.18)

const LEFT_MARGIN := 40.0
const RIGHT_MARGIN := 6.0
const TOP_MARGIN := 6.0
const BOTTOM_MARGIN := 6.0
const LABEL_FONT_SIZE := 10

@export var min_value: float = 0.0
@export var max_value: float = 100.0
@export var critical_value: float = 65.0
@export var unit: String = "°C"
@export var ref_values: PackedFloat32Array = PackedFloat32Array([20.0, 40.0])
@export var max_points: int = 30

var _history: PackedFloat32Array = PackedFloat32Array()
var _is_alert: bool = false


func update_data(new_history: PackedFloat32Array, is_alert: bool) -> void:
	_history = new_history.duplicate()
	_is_alert = is_alert
	queue_redraw()


func _draw() -> void:
	if size.x <= LEFT_MARGIN + RIGHT_MARGIN + 4.0 or size.y <= TOP_MARGIN + BOTTOM_MARGIN + 4.0:
		return

	var full_rect := Rect2(Vector2.ZERO, size)
	draw_rect(full_rect, BG_ALERT if _is_alert else BG_COLOR, true)

	var plot_left := LEFT_MARGIN
	var plot_right := size.x - RIGHT_MARGIN
	var plot_top := TOP_MARGIN
	var plot_bottom := size.y - BOTTOM_MARGIN
	var plot_width := plot_right - plot_left
	var plot_height := plot_bottom - plot_top

	var font := get_theme_default_font()
	if font == null:
		font = ThemeDB.fallback_font

	var grid_col := GRID_ALERT if _is_alert else GRID_COLOR
	var label_col := LABEL_ALERT if _is_alert else LABEL_COLOR

	# Lignes de référence discrètes et graduation à gauche.
	for ref_val in ref_values:
		if ref_val < min_value or ref_val > max_value:
			continue
		var ref_y := _value_to_y(ref_val, plot_top, plot_bottom, plot_height)
		draw_line(Vector2(plot_left, ref_y), Vector2(plot_right, ref_y), grid_col, 1.0)
		var ref_text := "%d%s" % [int(roundf(ref_val)), unit]
		draw_string(
			font,
			Vector2(2.0, clampf(ref_y + 3.5, 11.0, size.y - 2.0)),
			ref_text,
			HORIZONTAL_ALIGNMENT_RIGHT,
			LEFT_MARGIN - 8.0,
			LABEL_FONT_SIZE,
			label_col
		)

	# Ligne de seuil critique en pointillés.
	var crit_y := _value_to_y(critical_value, plot_top, plot_bottom, plot_height)
	var crit_line_color := CRIT_LINE_ALERT if _is_alert else CRIT_LINE_NORMAL
	var crit_label_color := CRIT_LABEL_ALERT if _is_alert else CRIT_LABEL_NORMAL
	draw_dashed_line(
		Vector2(plot_left, crit_y),
		Vector2(plot_right, crit_y),
		crit_line_color,
		1.0,
		4.0
	)
	var crit_text := "%d%s" % [int(roundf(critical_value)), unit]
	draw_string(
		font,
		Vector2(2.0, clampf(crit_y + 3.5, 11.0, size.y - 2.0)),
		crit_text,
		HORIZONTAL_ALIGNMENT_RIGHT,
		LEFT_MARGIN - 8.0,
		LABEL_FONT_SIZE,
		crit_label_color
	)

	# Courbe temps réel + remplissage léger + point courant.
	var total := _history.size()
	if total > 0:
		var visible_count := mini(total, maxi(max_points, 2))
		var start_idx := total - visible_count
		var step_x := plot_width / float(maxi(max_points - 1, 1))
		var start_x := plot_right - float(visible_count - 1) * step_x

		var points := PackedVector2Array()
		points.resize(visible_count)
		for i in range(visible_count):
			var px := start_x + float(i) * step_x
			var py := _value_to_y(_history[start_idx + i], plot_top, plot_bottom, plot_height)
			points[i] = Vector2(px, py)

		var curve_col := CURVE_ALERT if _is_alert else CURVE_COLOR
		var fill_col := FILL_ALERT if _is_alert else FILL_COLOR

		if visible_count >= 2:
			var fill_poly := PackedVector2Array()
			fill_poly.resize(visible_count + 2)
			for i in range(visible_count):
				fill_poly[i] = points[i]
			fill_poly[visible_count] = Vector2(points[visible_count - 1].x, plot_bottom)
			fill_poly[visible_count + 1] = Vector2(points[0].x, plot_bottom)
			draw_colored_polygon(fill_poly, fill_col)
			draw_polyline(points, curve_col, 1.75, true)

		var latest := points[visible_count - 1]
		draw_circle(latest, 2.5, curve_col)


func _value_to_y(val: float, plot_top: float, plot_bottom: float, plot_height: float) -> float:
	var denom := maxf(max_value - min_value, 0.001)
	var norm := clampf((val - min_value) / denom, 0.0, 1.0)
	return clampf(plot_bottom - norm * plot_height, plot_top, plot_bottom)
