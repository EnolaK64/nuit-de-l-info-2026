class_name ArtworkScanner
extends Node

signal jetons_changed(total_jetons: int, delta: int)

const ArtworkRegistry := preload("res://scanner/artwork_registry.gd")
const ArtworkInfoPanelScene := preload("res://scanner/artwork_info_panel.tscn")

var scan_ray: RayCast3D
var scanned_ids: Dictionary = {}
var jetons: int = 0
var current_target_id: String = ""
var current_target_sprite: Sprite3D = null

var _registry: ArtworkRegistry
var _panel: Node
var _telemetry_sensor: Node = null


func _ready() -> void:
	add_to_group("artwork_scanner")
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _registry == null:
		_registry = ArtworkRegistry.new()
	if _panel == null:
		_panel = ArtworkInfoPanelScene.instantiate()
		_panel.name = "ArtworkInfoPanel"
		add_child(_panel)


func setup(camera: Camera3D, player_body: PhysicsBody3D) -> void:
	_ensure_initialized()
	if scan_ray == null and camera != null:
		scan_ray = RayCast3D.new()
		scan_ray.name = "ScanRay"
		scan_ray.target_position = Vector3(0.0, 0.0, -5.0)
		scan_ray.collide_with_areas = true
		scan_ray.collide_with_bodies = false
		scan_ray.collision_mask = ArtworkRegistry.HITBOX_COLLISION_LAYER
		scan_ray.enabled = true
		if player_body != null:
			scan_ray.add_exception(player_body)
		camera.add_child(scan_ray)
	call_deferred("_init_hitboxes")


func _init_hitboxes() -> void:
	if _registry == null:
		return
	var scene_root: Node = null
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		scene_root = tree.current_scene
	elif get_parent() != null and get_parent().get_parent() != null:
		scene_root = get_parent().get_parent()
	elif get_parent() != null:
		scene_root = get_parent()
	if scene_root != null:
		_registry.setup_painting_hitboxes(scene_root)


func _get_telemetry_sensor() -> Node:
	if _telemetry_sensor != null and is_instance_valid(_telemetry_sensor):
		return _telemetry_sensor

	var tree := get_tree()
	if tree != null:
		var hud := tree.get_first_node_in_group("chrono_scan_hud")
		if hud != null and hud.has_method("get_sensor"):
			var found: Variant = hud.call("get_sensor")
			if found is Node:
				_telemetry_sensor = found
				return _telemetry_sensor
		if tree.current_scene != null:
			var by_scene := tree.current_scene.get_node_or_null("ChronoScanHUD/ChronoScanSensor")
			if by_scene != null:
				_telemetry_sensor = by_scene
				return _telemetry_sensor

	var root_candidate: Node = null
	if get_parent() != null and get_parent().get_parent() != null:
		root_candidate = get_parent().get_parent()
	elif get_parent() != null:
		root_candidate = get_parent()
	if root_candidate != null:
		var by_parent := root_candidate.get_node_or_null("ChronoScanHUD/ChronoScanSensor")
		if by_parent != null:
			_telemetry_sensor = by_parent
			return _telemetry_sensor

	return null


func update_targeting(blocked_by_interactable: bool) -> void:
	if is_info_open() or blocked_by_interactable:
		_clear_target()
		return

	if scan_ray != null and scan_ray.is_colliding():
		var collider := scan_ray.get_collider()
		if collider != null and collider.has_meta("artwork_id"):
			var artwork_id := str(collider.get_meta("artwork_id"))
			var sprite: Sprite3D = null
			if collider.has_meta("artwork_sprite"):
				sprite = collider.get_meta("artwork_sprite") as Sprite3D
			var data: Dictionary = _registry.get_artwork(artwork_id) if _registry != null else {}
			current_target_id = artwork_id
			current_target_sprite = sprite
			var locked := is_scan_locked()
			if _panel != null:
				_panel.call("show_target_prompt", str(data.get("nom", artwork_id)), scanned_ids.has(artwork_id), locked)
			var sensor := _get_telemetry_sensor()
			if sensor != null and sensor.has_method("set_artwork_sight"):
				var real_dist := scan_ray.global_position.distance_to(scan_ray.get_collision_point())
				sensor.call("set_artwork_sight", true, real_dist)
			return

	_clear_target()


func _clear_target() -> void:
	current_target_id = ""
	current_target_sprite = null
	if _panel != null:
		_panel.call("hide_target_prompt")
	var sensor := _get_telemetry_sensor()
	if sensor != null and sensor.has_method("set_artwork_sight"):
		sensor.call("set_artwork_sight", false, -1.0)


func has_target() -> bool:
	return not current_target_id.is_empty()


func is_info_open() -> bool:
	return _panel != null and bool(_panel.call("is_panel_open"))


func is_scan_locked() -> bool:
	var sensor := _get_telemetry_sensor()
	if sensor == null:
		return false
	return int(sensor.get("state")) == 2


func try_scan_current_target() -> bool:
	if current_target_id.is_empty() or _registry == null or _panel == null:
		return false
	var data: Dictionary = _registry.get_artwork(current_target_id)
	var sensor := _get_telemetry_sensor()
	if is_scan_locked():
		if sensor != null and sensor.has_method("trigger_scan_burst"):
			sensor.call("trigger_scan_burst", str(data.get("nom", current_target_id)))
		return false
	var tex: Texture2D = current_target_sprite.texture if current_target_sprite != null else null
	var is_new_artwork := not scanned_ids.has(current_target_id)
	if is_new_artwork:
		scanned_ids[current_target_id] = true
		jetons += 1
		if _panel.has_method("update_jetons"):
			_panel.call("update_jetons", jetons, 1)
		jetons_changed.emit(jetons, 1)
	_panel.call("hide_target_prompt")
	_panel.call("show_artwork", data, tex, scanned_ids.size(), _registry.get_total_count(), is_new_artwork)
	if sensor != null and sensor.has_method("trigger_scan_burst"):
		sensor.call("trigger_scan_burst", str(data.get("nom", current_target_id)))
	return true


func get_jetons() -> int:
	return jetons


func spend_jetons(amount: int) -> bool:
	if amount <= 0 or jetons < amount:
		return false
	jetons -= amount
	if _panel != null and _panel.has_method("update_jetons"):
		_panel.call("update_jetons", jetons, -amount)
	jetons_changed.emit(jetons, -amount)
	return true


func close_info() -> void:
	if _panel != null:
		_panel.call("close_panel")


func get_scanned_count() -> int:
	return scanned_ids.size()


func get_total_count() -> int:
	return _registry.get_total_count() if _registry != null else 0
