extends CanvasLayer
## Cartel d'exposition du Musée des Innovations (2006–2046).
## Affiche l'indice de visée discret et la fiche d'archive d'une œuvre scannée.

signal panel_closed

const OBS := Color(0.051, 0.051, 0.059, 0.96)
const BACKDROP := Color(0.02, 0.02, 0.025, 0.58)
const FRAME_BG := Color(0.078, 0.078, 0.090, 1.0)
const HAIRLINE := Color(0.153, 0.153, 0.169, 1.0)
const BRASS := Color(0.78, 0.62, 0.30, 1.0)
const BRASS_MUTED := Color(0.78, 0.62, 0.30, 0.55)
const INK := Color(0.949, 0.937, 0.914, 1.0)
const INK_BODY := Color(0.949, 0.937, 0.914, 0.88)
const MUTED := Color(0.557, 0.545, 0.510, 1.0)
const BUTTON_HOVER_BG := Color(0.095, 0.093, 0.102, 1.0)
const ALERT_BG := Color(0.106, 0.035, 0.039, 0.96)
const ALERT_RED := Color(0.851, 0.220, 0.220, 1.0)
const ALERT_RED_BRIGHT := Color(0.941, 0.322, 0.322, 1.0)
const ALERT_HINT := Color(0.945, 0.541, 0.541, 1.0)

const OPEN_DURATION := 0.16
const OPEN_SLIDE_PX := 8.0

const CATEGORY_LABELS := {
	"biotech": "Biotechnologie",
	"art_numerique": "Art numérique",
	"cryptographie": "Cryptographie",
	"resistance": "Résistance",
	"infrastructure": "Infrastructure",
	"intelligence_artificielle": "Intelligence artificielle",
	"neurotechnologie": "Neurotechnologie",
	"transport": "Transport",
	"mecanique": "Mécanique",
	"reseau": "Réseau",
	"securite": "Sécurité",
	"stockage": "Stockage",
	"memoire": "Mémoire",
	"archive": "Archive",
	"archives": "Archives",
	"patrimoine": "Patrimoine",
	"manifeste": "Manifeste",
	"musee": "Musée",
	"informatique": "Informatique",
	"materiel": "Matériel",
	"histoire": "Histoire",
	"exposition": "Exposition",
}

@onready var jeton_hud: PanelContainer = $JetonHud
@onready var jeton_tick: ColorRect = $JetonHud/JetonMargin/JetonRow/JetonTick
@onready var jeton_count_label: Label = $JetonHud/JetonMargin/JetonRow/JetonCountLabel

@onready var scan_prompt: PanelContainer = $ScanPrompt
@onready var brass_tick: ColorRect = $ScanPrompt/PromptMargin/PromptRow/BrassTick
@onready var prompt_title: Label = $ScanPrompt/PromptMargin/PromptRow/PromptText/PromptTitle
@onready var prompt_hint: Label = $ScanPrompt/PromptMargin/PromptRow/PromptText/PromptHint

@onready var info_overlay: Control = $InfoOverlay
@onready var backdrop: ColorRect = $InfoOverlay/Backdrop
@onready var center_holder: CenterContainer = $InfoOverlay/CenterHolder
@onready var placard: PanelContainer = $InfoOverlay/CenterHolder/Placard
@onready var brass_top_bar: ColorRect = $InfoOverlay/CenterHolder/Placard/PlacardStack/BrassTopBar
@onready var preview_frame: PanelContainer = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/LeftColumn/PreviewFrame
@onready var artwork_preview: TextureRect = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/LeftColumn/PreviewFrame/ArtworkPreview
@onready var archive_progress_track: ColorRect = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/LeftColumn/ArchiveProgressTrack
@onready var archive_progress_fill: ColorRect = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/LeftColumn/ArchiveProgressTrack/ArchiveProgressFill
@onready var archive_counter: Label = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/LeftColumn/ArchiveCounter
@onready var jeton_reward_label: Label = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/LeftColumn/JetonRewardLabel
@onready var title_label: Label = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/RightColumn/TitleLabel
@onready var meta_grid: GridContainer = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/RightColumn/MetaGrid
@onready var rule: HSeparator = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/RightColumn/Rule
@onready var description_label: Label = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/RightColumn/DescriptionLabel
@onready var shortcut_hint: Label = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/RightColumn/FooterRow/ShortcutHint
@onready var close_button: Button = $InfoOverlay/CenterHolder/Placard/PlacardStack/PlacardMargin/Columns/RightColumn/FooterRow/CloseButton

var _is_open: bool = false
var _open_tween: Tween
var _jeton_tween: Tween
var _prompt_style: StyleBoxFlat
var _jeton_style: StyleBoxFlat


func _ready() -> void:
	_setup_styles()
	scan_prompt.visible = false
	info_overlay.visible = false
	_is_open = false

	close_button.pressed.connect(close_panel)
	backdrop.gui_input.connect(_on_backdrop_gui_input)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		close_panel()
		get_viewport().set_input_as_handled()


func show_target_prompt(artwork_name: String, already_scanned: bool = false, scan_locked: bool = false) -> void:
	if _is_open:
		scan_prompt.visible = false
		return

	prompt_title.text = artwork_name
	if scan_locked:
		if _prompt_style != null:
			_prompt_style.bg_color = ALERT_BG
			_prompt_style.border_color = ALERT_RED
		prompt_hint.text = "Scan verrouillé — Refroidissement en cours"
		prompt_hint.add_theme_color_override("font_color", ALERT_HINT)
		brass_tick.color = ALERT_RED_BRIGHT
	else:
		if _prompt_style != null:
			_prompt_style.bg_color = OBS
			_prompt_style.border_color = HAIRLINE
		prompt_hint.add_theme_color_override("font_color", MUTED)
		if already_scanned:
			prompt_hint.text = "Déjà archivée — E ou clic pour relire"
			brass_tick.color = BRASS_MUTED
		else:
			prompt_hint.text = "Appuyer sur E ou cliquer pour analyser"
			brass_tick.color = BRASS
	scan_prompt.visible = true


func hide_target_prompt() -> void:
	scan_prompt.visible = false


func show_artwork(data: Dictionary, preview_texture: Texture2D, scanned_count: int, total_count: int, just_unlocked_jeton: bool = false) -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
		_open_tween = null

	scan_prompt.visible = false
	_is_open = true

	title_label.text = str(data.get("nom", "Œuvre sans titre"))
	description_label.text = str(data.get("description", "Aucune notice d'archive disponible."))
	artwork_preview.texture = preview_texture

	_populate_metadata(data)
	_update_archive_progress(scanned_count, total_count)
	if just_unlocked_jeton:
		jeton_reward_label.text = "+1 jeton débloqué"
		jeton_reward_label.add_theme_color_override("font_color", BRASS)
	else:
		jeton_reward_label.text = "Jeton déjà obtenu"
		jeton_reward_label.add_theme_color_override("font_color", MUTED)

	info_overlay.visible = true
	if is_inside_tree():
		info_overlay.modulate.a = 0.0
		center_holder.offset_top = OPEN_SLIDE_PX
		center_holder.offset_bottom = OPEN_SLIDE_PX

		_open_tween = create_tween()
		_open_tween.set_parallel(true)
		_open_tween.set_trans(Tween.TRANS_CUBIC)
		_open_tween.set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(info_overlay, "modulate:a", 1.0, OPEN_DURATION)
		_open_tween.tween_property(center_holder, "offset_top", 0.0, OPEN_DURATION)
		_open_tween.tween_property(center_holder, "offset_bottom", 0.0, OPEN_DURATION)
	else:
		info_overlay.modulate.a = 1.0
		center_holder.offset_top = 0.0
		center_holder.offset_bottom = 0.0


func close_panel() -> void:
	if not _is_open:
		return

	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
		_open_tween = null

	_is_open = false
	info_overlay.visible = false
	info_overlay.modulate.a = 1.0
	center_holder.offset_top = 0.0
	center_holder.offset_bottom = 0.0
	panel_closed.emit()


func is_panel_open() -> bool:
	return _is_open


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_panel()
		get_viewport().set_input_as_handled()


func _populate_metadata(data: Dictionary) -> void:
	for child in meta_grid.get_children():
		meta_grid.remove_child(child)
		child.queue_free()

	var periode := str(data.get("periode", "")).strip_edges()
	var statut := str(data.get("statut", "")).strip_edges()
	var categorie_raw := str(data.get("categorie", "")).strip_edges()
	var inventeur := str(data.get("inventeur", "")).strip_edges()
	var porteur := str(data.get("porteur", "")).strip_edges()

	if not periode.is_empty():
		_add_meta_row("Période", periode)
	if not statut.is_empty():
		_add_meta_row("Statut", statut)
	if not categorie_raw.is_empty():
		_add_meta_row("Catégorie", _format_category(categorie_raw))
	if not inventeur.is_empty():
		_add_meta_row("Inventeur", inventeur)
	if not porteur.is_empty():
		_add_meta_row("Porteur", porteur)

	meta_grid.visible = meta_grid.get_child_count() > 0


func _add_meta_row(field_label: String, field_value: String) -> void:
	var key_node := Label.new()
	key_node.text = field_label
	key_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_node.add_theme_font_size_override("font_size", 12)
	key_node.add_theme_color_override("font_color", MUTED)
	key_node.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var val_node := Label.new()
	val_node.text = field_value
	val_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_node.add_theme_font_size_override("font_size", 13)
	val_node.add_theme_color_override("font_color", INK)
	val_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	meta_grid.add_child(key_node)
	meta_grid.add_child(val_node)


func _format_category(raw: String) -> String:
	var normalized := raw.to_lower()
	if CATEGORY_LABELS.has(normalized):
		return CATEGORY_LABELS[normalized]
	var spaced := raw.replace("_", " ").strip_edges()
	if spaced.is_empty():
		return ""
	return spaced.left(1).to_upper() + spaced.substr(1)


func _update_archive_progress(scanned_count: int, total_count: int) -> void:
	var safe_total := maxi(total_count, 0)
	var safe_scanned := clampi(scanned_count, 0, safe_total) if safe_total > 0 else maxi(scanned_count, 0)
	archive_counter.text = "%d sur %d œuvres archivées" % [safe_scanned, safe_total]
	var ratio := float(safe_scanned) / float(safe_total) if safe_total > 0 else 0.0
	archive_progress_fill.anchor_right = clampf(ratio, 0.0, 1.0)


func update_jetons(total_jetons: int, delta: int = 0) -> void:
	var count := maxi(total_jetons, 0)
	var suffix := "jetons" if count > 1 else "jeton"
	jeton_count_label.text = "%d %s" % [count, suffix]
	if delta > 0 and _jeton_style != null and is_inside_tree():
		if _jeton_tween != null and _jeton_tween.is_valid():
			_jeton_tween.kill()
		_jeton_style.border_color = BRASS
		_jeton_tween = create_tween()
		_jeton_tween.tween_property(_jeton_style, "border_color", HAIRLINE, 0.55)


func _setup_styles() -> void:
	# Compteur de jetons discret (haut-gauche)
	_jeton_style = StyleBoxFlat.new()
	_jeton_style.bg_color = OBS
	_jeton_style.border_color = HAIRLINE
	_jeton_style.set_border_width_all(1)
	_jeton_style.set_corner_radius_all(2)
	jeton_hud.add_theme_stylebox_override("panel", _jeton_style)
	jeton_tick.color = BRASS
	jeton_count_label.add_theme_color_override("font_color", INK)
	update_jetons(0, 0)

	# Prompt de visée discret (bas-centre)
	_prompt_style = StyleBoxFlat.new()
	_prompt_style.bg_color = OBS
	_prompt_style.border_color = HAIRLINE
	_prompt_style.set_border_width_all(1)
	_prompt_style.set_corner_radius_all(2)
	scan_prompt.add_theme_stylebox_override("panel", _prompt_style)

	prompt_title.add_theme_color_override("font_color", INK)
	prompt_hint.add_theme_color_override("font_color", MUTED)
	brass_tick.color = BRASS

	# Voile d'arrière-plan
	backdrop.color = BACKDROP

	# Cartel d'exposition principal (obsidienne matte + filet laiton supérieur 2px)
	var placard_style := StyleBoxFlat.new()
	placard_style.bg_color = OBS
	placard_style.border_color = HAIRLINE
	placard_style.border_width_left = 1
	placard_style.border_width_right = 1
	placard_style.border_width_bottom = 1
	placard_style.border_width_top = 0
	placard_style.corner_radius_top_left = 0
	placard_style.corner_radius_top_right = 0
	placard_style.corner_radius_bottom_left = 2
	placard_style.corner_radius_bottom_right = 2
	placard.add_theme_stylebox_override("panel", placard_style)
	brass_top_bar.color = BRASS

	# Fond en retrait pour l'aperçu de l'œuvre (sans bordure superflue)
	var preview_style := StyleBoxFlat.new()
	preview_style.bg_color = FRAME_BG
	preview_style.set_corner_radius_all(2)
	preview_style.content_margin_left = 6
	preview_style.content_margin_right = 6
	preview_style.content_margin_top = 6
	preview_style.content_margin_bottom = 6
	preview_frame.add_theme_stylebox_override("panel", preview_style)

	archive_progress_track.color = HAIRLINE
	archive_progress_fill.color = BRASS
	archive_counter.add_theme_color_override("font_color", MUTED)

	# Typographie du cartel
	title_label.add_theme_color_override("font_color", INK)
	description_label.add_theme_color_override("font_color", INK_BODY)
	shortcut_hint.add_theme_color_override("font_color", MUTED)

	var rule_style := StyleBoxLine.new()
	rule_style.color = HAIRLINE
	rule_style.thickness = 1
	rule.add_theme_stylebox_override("separator", rule_style)

	# Bouton Fermer : filet 1px discret, laiton au survol
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	btn_normal.border_color = HAIRLINE
	btn_normal.set_border_width_all(1)
	btn_normal.set_corner_radius_all(2)
	btn_normal.content_margin_left = 16
	btn_normal.content_margin_right = 16
	btn_normal.content_margin_top = 6
	btn_normal.content_margin_bottom = 6

	var btn_hover: StyleBoxFlat = btn_normal.duplicate()
	btn_hover.bg_color = BUTTON_HOVER_BG
	btn_hover.border_color = BRASS

	close_button.add_theme_stylebox_override("normal", btn_normal)
	close_button.add_theme_stylebox_override("hover", btn_hover)
	close_button.add_theme_stylebox_override("pressed", btn_hover)
	close_button.add_theme_color_override("font_color", INK)
	close_button.add_theme_color_override("font_hover_color", INK)
	close_button.add_theme_color_override("font_pressed_color", INK)
