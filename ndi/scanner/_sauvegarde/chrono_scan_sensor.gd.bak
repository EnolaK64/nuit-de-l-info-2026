class_name ChronoScanSensor
extends Node
## Jumeau numérique du boîtier scanner ChronoScan-46 calibré sur les normes médicales :
## - Température (°C) : IEC 60601-1 & IEC 60601-2-37 (sonde d'imagerie médicale portable)
## - Rayonnement EM (µT) : Recommandation UE 1999/519/CE & ICNIRP 1998/2010

enum State { IDLE, SCAN, ALERT }

signal telemetry_updated(has_target: bool, distance: float, temperature: float, radiation: float, current_state: int)
signal state_changed(new_state: int)
signal logs_updated(logs: Array[String])

const TICK_INTERVAL := 0.5
const HISTORY_SIZE := 30
const INITIAL_HISTORY_POINTS := 10
const MAX_LOGS := 5

# Température (°C) — IEC 60601-1 & IEC 60601-2-37
const TEMP_REST := 23.0
const TEMP_SCAN_TARGET := 40.5
const TEMP_CRITICAL := 43.0
const TEMP_SAFE_RECOVERY := 36.0
const TEMP_OVERHEAT_SPIKE := 48.5
const TEMP_MIN := 18.0
const TEMP_MAX := 55.0

# Rayonnement EM (µT) — UE 1999/519/CE & ICNIRP 1998/2010
const RAD_REST := 0.5
const RAD_SCAN_TARGET := 78.0
const RAD_CRITICAL := 100.0
const RAD_SAFE_RECOVERY := 65.0
const RAD_OVERHEAT_SPIKE := 135.0
const RAD_MIN := 0.2
const RAD_MAX := 150.0

# Dynamique asymétrique : montée franche lors d'un scan, descente douce au repos
const TEMP_RISE_RATE := 0.42
const RAD_RISE_RATE := 0.46
const TEMP_COOL_RATE := 0.06
const RAD_COOL_RATE := 0.075
const ALERT_COOL_RATE := 0.14

const TEMP_NOISE := 0.12
const RAD_NOISE := 0.35

const SCAN_BURST_DURATION := 2.5
const WARM_SCAN_THRESHOLD := 34.0
const WARM_TEMP_BOOST := 3.5
const WARM_RAD_BOOST := 18.0
const SCAN_TEMP_TARGET_CAP := 46.0
const SCAN_RAD_TARGET_CAP := 112.0

var has_target: bool = false
var distance: float = -1.0
var temperature: float = TEMP_REST
var radiation: float = RAD_REST
var state: State = State.IDLE

var temp_history: PackedFloat32Array = PackedFloat32Array()
var radiation_history: PackedFloat32Array = PackedFloat32Array()
var logs: Array[String] = []

var _timer: Timer
var _scan_burst_remaining: float = 0.0
var _scan_temp_target: float = TEMP_SCAN_TARGET
var _scan_rad_target: float = RAD_SCAN_TARGET
var _last_emitted_distance: float = -1.0
var _has_custom_target: bool = false
var _custom_target_name: String = ""
var _custom_temp_target: float = TEMP_SCAN_TARGET
var _custom_rad_target: float = RAD_SCAN_TARGET


func _ready() -> void:
	if temp_history.is_empty():
		for _i in range(INITIAL_HISTORY_POINTS):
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


func set_artwork_sight(is_looking: bool, real_distance: float = -1.0) -> void:
	var new_distance := maxf(real_distance, 0.0) if is_looking else -1.0
	var target_changed := has_target != is_looking
	has_target = is_looking
	distance = new_distance

	if target_changed or (is_looking and absf(distance - _last_emitted_distance) >= 0.02):
		_last_emitted_distance = distance
		telemetry_updated.emit(has_target, distance, temperature, radiation, state)


func trigger_scan_burst(artwork_name: String = "") -> void:
	if state == State.ALERT:
		_add_log("Scan bloqué : refroidissement en cours")
		return

	_scan_burst_remaining = SCAN_BURST_DURATION

	if temperature > WARM_SCAN_THRESHOLD:
		_scan_temp_target = minf(maxf(_scan_temp_target, TEMP_SCAN_TARGET) + WARM_TEMP_BOOST, SCAN_TEMP_TARGET_CAP)
		_scan_rad_target = minf(maxf(_scan_rad_target, RAD_SCAN_TARGET) + WARM_RAD_BOOST, SCAN_RAD_TARGET_CAP)
	else:
		_scan_temp_target = _custom_temp_target if _has_custom_target else TEMP_SCAN_TARGET
		_scan_rad_target = _custom_rad_target if _has_custom_target else RAD_SCAN_TARGET

	var prev_state := state
	state = State.SCAN
	_add_log("Scan : %s" % artwork_name if not artwork_name.is_empty() else "Scan en cours")

	if state != prev_state:
		state_changed.emit(state)

	step_simulation(TICK_INTERVAL)


func step_simulation(dt: float = TICK_INTERVAL) -> void:
	var prev_state := state
	_scan_burst_remaining = maxf(_scan_burst_remaining - dt, 0.0)

	if state == State.ALERT:
		_scan_burst_remaining = 0.0
		temperature += (TEMP_REST - temperature) * ALERT_COOL_RATE + randf_range(-TEMP_NOISE, TEMP_NOISE)
		radiation += (RAD_REST - radiation) * ALERT_COOL_RATE + randf_range(-RAD_NOISE, RAD_NOISE)

		temperature = clampf(temperature, TEMP_MIN, TEMP_MAX)
		radiation = clampf(radiation, RAD_MIN, RAD_MAX)

		if temperature <= TEMP_SAFE_RECOVERY and radiation <= RAD_SAFE_RECOVERY:
			state = State.IDLE
			_scan_temp_target = TEMP_SCAN_TARGET
			_scan_rad_target = RAD_SCAN_TARGET
			_add_log("Retour en zone sûre")
	else:
		if _scan_burst_remaining > 0.0:
			temperature += (_scan_temp_target - temperature) * TEMP_RISE_RATE + randf_range(-TEMP_NOISE, TEMP_NOISE)
			radiation += (_scan_rad_target - radiation) * RAD_RISE_RATE + randf_range(-RAD_NOISE, RAD_NOISE)
			state = State.SCAN
		else:
			temperature += (TEMP_REST - temperature) * TEMP_COOL_RATE + randf_range(-TEMP_NOISE, TEMP_NOISE)
			radiation += (RAD_REST - radiation) * RAD_COOL_RATE + randf_range(-RAD_NOISE, RAD_NOISE)
			if state == State.SCAN:
				state = State.IDLE
				_add_log("Retour en mode VEILLE")

		temperature = clampf(temperature, TEMP_MIN, TEMP_MAX)
		radiation = clampf(radiation, RAD_MIN, RAD_MAX)

		if temperature >= TEMP_CRITICAL or radiation >= RAD_CRITICAL:
			_scan_burst_remaining = 0.0
			state = State.ALERT
			_add_log("Alerte seuil (IEC 60601 / ICNIRP) : refroidissement et blindage EM")

	_append_histories()

	if state != prev_state:
		state_changed.emit(state)
	_last_emitted_distance = distance
	telemetry_updated.emit(has_target, distance, temperature, radiation, state)


func simulate_exceedance() -> void:
	var prev_state := state
	temperature = TEMP_OVERHEAT_SPIKE
	radiation = RAD_OVERHEAT_SPIKE
	_scan_burst_remaining = 0.0
	state = State.ALERT

	_append_histories()
	_add_log("Alerte seuil (IEC 60601 / ICNIRP) : refroidissement et blindage EM")

	if state != prev_state:
		state_changed.emit(state)
	_last_emitted_distance = distance
	telemetry_updated.emit(has_target, distance, temperature, radiation, state)


func set_cible_scan(nom: String, temp_cible: float = TEMP_SCAN_TARGET, ray_cible: float = RAD_SCAN_TARGET, dist_cible: float = -1.0) -> void:
	_has_custom_target = true
	_custom_target_name = nom
	_custom_temp_target = clampf(temp_cible, TEMP_REST, TEMP_MAX)
	_custom_rad_target = clampf(ray_cible, RAD_REST, RAD_MAX)
	if dist_cible >= 0.0:
		set_artwork_sight(true, dist_cible)
	trigger_scan_burst(nom)


func clear_cible_scan() -> void:
	_has_custom_target = false
	_custom_target_name = ""
	_custom_temp_target = TEMP_SCAN_TARGET
	_custom_rad_target = RAD_SCAN_TARGET
	set_artwork_sight(false, -1.0)


func get_state_label() -> String:
	match state:
		State.SCAN:
			return "SCAN EN COURS"
		State.ALERT:
			return "ALERTE SEUIL"
		_:
			return "VEILLE"


func _append_histories() -> void:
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
