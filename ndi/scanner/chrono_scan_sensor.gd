class_name ChronoScanSensor
extends Node
## Jumeau numérique autonome du boîtier scanner ChronoScan-46 (distance, température, rayonnement EM).

enum State { IDLE, SCAN, ALERT }

signal telemetry_updated(distance: float, temperature: float, radiation: float, current_state: int)
signal state_changed(new_state: int)
signal logs_updated(logs: Array[String])

const TICK_INTERVAL := 0.5
const HISTORY_SIZE := 30
const INITIAL_HISTORY_POINTS := 10
const MAX_LOGS := 5

const DIST_MIN := 0.5
const DIST_MAX := 3.0
const DIST_REST := 2.0
const DIST_SCAN_THRESHOLD := 1.5
const DIST_CRITICAL := 0.4
const DIST_SAFE_RECOVERY := 0.65

const TEMP_REST := 24.0
const TEMP_SCAN_MAX := 50.0
const TEMP_CRITICAL := 65.0
const TEMP_SAFE_RECOVERY := 55.0

const RAD_REST := 2.0
const RAD_SCAN_MAX := 58.0
const RAD_CRITICAL := 80.0
const RAD_SAFE_RECOVERY := 65.0

const INERTIA := 0.15

var distance: float = 1.75
var temperature: float = TEMP_REST
var radiation: float = RAD_REST
var state: State = State.IDLE

var temp_history: PackedFloat32Array = PackedFloat32Array()
var radiation_history: PackedFloat32Array = PackedFloat32Array()
var distance_history: PackedFloat32Array = PackedFloat32Array()
var logs: Array[String] = []

var _timer: Timer
var _elapsed: float = 0.0
var _has_custom_target: bool = false
var _target_name: String = ""
var _custom_temp_target: float = TEMP_REST
var _custom_rad_target: float = RAD_REST
var _custom_dist_target: float = 0.9


func _ready() -> void:
	if distance_history.is_empty():
		for _i in range(INITIAL_HISTORY_POINTS):
			distance_history.append(distance)
			temp_history.append(temperature)
			radiation_history.append(radiation)

	_add_log("Initialisation ChronoScan-46")

	_timer = Timer.new()
	_timer.name = "TelemetryTimer"
	_timer.wait_time = TICK_INTERVAL
	_timer.one_shot = false
	_timer.autostart = true
	_timer.timeout.connect(_on_timer_timeout)
	add_child(_timer)


func _on_timer_timeout() -> void:
	step_simulation(TICK_INTERVAL)


func step_simulation(dt: float = TICK_INTERVAL) -> void:
	_elapsed += dt
	var prev_state := state

	if state == State.ALERT:
		# Scan mis en pause : retour progressif vers la zone sûre.
		distance += (DIST_REST - distance) * INERTIA + randf_range(-0.02, 0.02)
		temperature += (TEMP_REST - temperature) * INERTIA + randf_range(-0.2, 0.2)
		radiation += (RAD_REST - radiation) * INERTIA + randf_range(-0.2, 0.2)

		distance = clampf(distance, 0.1, 3.5)
		temperature = clampf(temperature, 18.0, 95.0)
		radiation = clampf(radiation, 1.5, 100.0)

		if temperature <= TEMP_SAFE_RECOVERY and radiation <= RAD_SAFE_RECOVERY and distance >= DIST_SAFE_RECOVERY:
			state = State.IDLE
			_add_log("Retour en zone sûre")
	else:
		var dist_target: float
		var temp_target: float
		var rad_target: float

		if _has_custom_target:
			dist_target = _custom_dist_target
			temp_target = _custom_temp_target
			rad_target = _custom_rad_target
		else:
			# Onde lente simulant l'approche et l'éloignement naturel d'une vitrine (0.65 m à 2.80 m).
			dist_target = 1.725 - 1.075 * sin(_elapsed * 0.14)

			if distance < DIST_SCAN_THRESHOLD:
				var prox := clampf((DIST_SCAN_THRESHOLD - distance) / (DIST_SCAN_THRESHOLD - DIST_MIN), 0.0, 1.0)
				temp_target = lerpf(TEMP_REST, TEMP_SCAN_MAX, prox)
				rad_target = lerpf(4.5, RAD_SCAN_MAX, prox)
			else:
				var idle_prox := clampf((DIST_MAX - distance) / (DIST_MAX - DIST_SCAN_THRESHOLD), 0.0, 1.0)
				temp_target = TEMP_REST
				rad_target = lerpf(RAD_REST, 4.5, idle_prox)

		distance += (dist_target - distance) * INERTIA + randf_range(-0.04, 0.04)
		temperature += (temp_target - temperature) * INERTIA + randf_range(-0.3, 0.3)
		radiation += (rad_target - radiation) * INERTIA + randf_range(-0.3, 0.3)

		distance = clampf(distance, 0.1, 3.5)
		temperature = clampf(temperature, 18.0, 95.0)
		radiation = clampf(radiation, 1.5, 100.0)

		if temperature >= TEMP_CRITICAL or radiation >= RAD_CRITICAL or distance < DIST_CRITICAL:
			state = State.ALERT
			_add_log("Alerte seuil : refroidissement et blindage EM activés")
		else:
			var next_state := State.SCAN if distance < DIST_SCAN_THRESHOLD else State.IDLE
			if next_state != state:
				state = next_state
				if state == State.SCAN:
					_add_log("Passage en mode SCAN")
				else:
					_add_log("Retour en mode VEILLE")

	_append_histories()

	if state != prev_state:
		state_changed.emit(state)
	telemetry_updated.emit(distance, temperature, radiation, state)


func simulate_exceedance() -> void:
	var prev_state := state
	temperature = 72.5
	radiation = 89.0
	distance = 0.35
	state = State.ALERT

	_append_histories()
	_add_log("Alerte seuil : refroidissement et blindage EM activés")

	if state != prev_state:
		state_changed.emit(state)
	telemetry_updated.emit(distance, temperature, radiation, state)


func set_cible_scan(nom: String, temp_cible: float, ray_cible: float, dist_cible: float = 0.9) -> void:
	_has_custom_target = true
	_target_name = nom
	_custom_temp_target = temp_cible
	_custom_rad_target = ray_cible
	_custom_dist_target = dist_cible
	if not nom.is_empty():
		_add_log("Cible détectée : %s" % nom)


func clear_cible_scan() -> void:
	_has_custom_target = false
	_target_name = ""


func get_state_label() -> String:
	match state:
		State.SCAN:
			return "SCAN EN COURS"
		State.ALERT:
			return "ALERTE SEUIL"
		_:
			return "VEILLE"


func _append_histories() -> void:
	distance_history = _push_history(distance_history, distance)
	temp_history = _push_history(temp_history, temperature)
	radiation_history = _push_history(radiation_history, radiation)


func _push_history(history: PackedFloat32Array, value: float) -> PackedFloat32Array:
	history.append(value)
	if history.size() > HISTORY_SIZE:
		history = history.slice(history.size() - HISTORY_SIZE)
	return history


func _add_log(msg: String) -> void:
	var entry := "%s — %s" % [Time.get_time_string_from_system(), msg]
	logs.append(entry)
	while logs.size() > MAX_LOGS:
		logs.remove_at(0)
	logs_updated.emit(logs)
