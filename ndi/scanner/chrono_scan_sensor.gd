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

# ------------------------------------------------------------------ capteurs secondaires
# Mesures ajoutées au jumeau numérique : énergie, refroidissement, conservation
# de l'œuvre visée (humidité / éclairement), liaison radio, dérive d'horloge.
const BATTERIE_COUT_SCAN := 3.0        # % consommés au déclenchement d'un scan
const BATTERIE_CONSO_SCAN := 0.9       # %/tick pendant la rafale de scan
const BATTERIE_CONSO_ALERTE := 0.5     # %/tick : ventilateur + blindage EM
const BATTERIE_CONSO_VEILLE := 0.02    # %/tick
const BATTERIE_RECHARGE := 0.25        # %/tick : recharge par induction au repos (< 30 °C)
const BATTERIE_FAIBLE := 20.0
const BATTERIE_CRITIQUE := 5.0
const VENTILO_DEMARRAGE := 28.0        # °C
const VENTILO_MAX := 6000.0            # tr/min à 43 °C
const VENTILO_ALERTE := 7200.0         # tr/min en refroidissement forcé
const HUMIDITE_MIN := 40.0             # %HR : plage de conservation muséale
const HUMIDITE_MAX := 60.0
const LUX_MAX_OEUVRE := 200.0          # lux : recommandation conservation (ICOM)
const BORNE_POSITION := Vector2(0.0, 0.0)   # borne radio au centre du musée
const SALLE_DU_TEMPS := Vector2i(0, 2)
const SALLE_CASINO := Vector2i(3, 1)

var batterie: float = 100.0
var ventilateur: float = 0.0
var humidite: float = 50.0
var eclairement: float = -1.0          # -1 = aucune œuvre visée
var signal_dbm: float = -45.0
var derive_ms: float = 0.0
var nb_scans: int = 0
var nb_alertes: int = 0
var temps_marche: float = 0.0
var zone: String = "—"
var batterie_history: PackedFloat32Array = PackedFloat32Array()

var _alerte_batterie_faible := false
var _alerte_batterie_critique := false
var _alerte_humidite := false
var _alerte_lux := false
var _alerte_derive := false
var _cellule := Vector2i(-1, -1)


func _ready() -> void:
	if temp_history.is_empty():
		for _i in range(INITIAL_HISTORY_POINTS):
			temp_history.append(temperature)
			radiation_history.append(radiation)
			batterie_history.append(batterie)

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
	nb_scans += 1
	batterie = maxf(batterie - BATTERIE_COUT_SCAN, 0.0)
	if batterie <= BATTERIE_CRITIQUE:
		_add_log("Scan en mode économie d'énergie (batterie %d %%)" % int(batterie))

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
			nb_alertes += 1
			_add_log("Alerte seuil (IEC 60601 / ICNIRP) : refroidissement et blindage EM")

	_step_secondaires(dt)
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
	nb_alertes += 1
	ventilateur = VENTILO_ALERTE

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
	batterie_history = _push_history(batterie_history, batterie)


# ------------------------------------------------------------------ capteurs secondaires

func _step_secondaires(dt: float) -> void:
	temps_marche += dt

	# Position du porteur (caméra active) → salle, signal radio, phénomènes locaux
	var pos := Vector2(INF, INF)
	var vp := get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null:
			pos = Vector2(cam.global_position.x, cam.global_position.z)
	if pos.x != INF:
		var c := Vector2i(clampi(int(floor((pos.x + 20.0) / 10.0)), 0, 3), clampi(int(floor((pos.y + 20.0) / 10.0)), 0, 3))
		if c != _cellule:
			_cellule = c
			if c == SALLE_DU_TEMPS:
				zone = "Salle du temps"
			elif c == SALLE_CASINO:
				zone = "Casino"
			else:
				zone = "Salle %s%d" % [char(65 + c.x), c.y + 1]

	# Énergie
	if state == State.ALERT:
		batterie -= BATTERIE_CONSO_ALERTE
	elif _scan_burst_remaining > 0.0:
		batterie -= BATTERIE_CONSO_SCAN
	elif temperature < 30.0:
		batterie += BATTERIE_RECHARGE
	else:
		batterie -= BATTERIE_CONSO_VEILLE
	batterie = clampf(batterie, 0.0, 100.0)
	if batterie <= BATTERIE_FAIBLE and not _alerte_batterie_faible:
		_alerte_batterie_faible = true
		_add_log("Batterie faible (%d %%)" % int(batterie))
	elif batterie >= BATTERIE_FAIBLE + 10.0:
		_alerte_batterie_faible = false
	if batterie <= BATTERIE_CRITIQUE and not _alerte_batterie_critique:
		_alerte_batterie_critique = true
		_add_log("Batterie critique : passez en veille pour recharger")
	elif batterie >= BATTERIE_CRITIQUE + 10.0:
		_alerte_batterie_critique = false

	# Ventilateur asservi à la température
	var cible_ventilo := 0.0
	if state == State.ALERT:
		cible_ventilo = VENTILO_ALERTE
	elif temperature > VENTILO_DEMARRAGE:
		cible_ventilo = remap(minf(temperature, TEMP_CRITICAL), VENTILO_DEMARRAGE, TEMP_CRITICAL, 1200.0, VENTILO_MAX)
	ventilateur += (cible_ventilo - ventilateur) * 0.35 + randf_range(-25.0, 25.0)
	ventilateur = maxf(ventilateur, 0.0)
	if cible_ventilo == 0.0 and ventilateur < 60.0:
		ventilateur = 0.0

	# Humidité relative : cycle lent de la climatisation + condensation dans la salle du temps
	var cible_hum := 50.0 + 4.0 * sin(temps_marche / 25.0)
	if _cellule == SALLE_DU_TEMPS:
		cible_hum += 14.0
	humidite += (cible_hum - humidite) * 0.08 + randf_range(-0.2, 0.2)
	var hors_plage := humidite < HUMIDITE_MIN or humidite > HUMIDITE_MAX
	if hors_plage and not _alerte_humidite:
		_add_log("Humidité hors plage de conservation : %.0f %%HR" % humidite)
	_alerte_humidite = hors_plage

	# Éclairement mesuré sur l'œuvre visée (spot de projecteur)
	if has_target:
		var lux := 90.0 + 320.0 / (1.0 + distance * distance)
		if _cellule == SALLE_CASINO:
			lux += 120.0   # néons du casino
		eclairement = maxf(lux + randf_range(-6.0, 6.0), 0.0)
		var trop := eclairement > LUX_MAX_OEUVRE
		if trop and not _alerte_lux:
			_add_log("Éclairement élevé sur l'œuvre : %d lx" % int(eclairement))
		_alerte_lux = trop
	else:
		eclairement = -1.0
		_alerte_lux = false

	# Liaison radio vers la borne centrale (RSSI)
	if pos.x != INF:
		var d := pos.distance_to(BORNE_POSITION)
		var cible_rssi := -38.0 - 1.6 * d
		if _cellule == SALLE_CASINO:
			cible_rssi -= 12.0   # interférences des écrans holographiques
		if state == State.ALERT:
			cible_rssi -= 8.0    # blindage EM actif
		signal_dbm += (cible_rssi - signal_dbm) * 0.3 + randf_range(-1.5, 1.5)

	# Dérive de l'horloge interne (anomalie temporelle de la salle du temps)
	if _cellule == SALLE_DU_TEMPS:
		derive_ms += randf_range(4.0, 18.0)
	else:
		derive_ms *= 0.8   # resynchronisation NTP
		if absf(derive_ms) < 0.5:
			derive_ms = 0.0
	var deriv := absf(derive_ms) > 50.0
	if deriv and not _alerte_derive:
		_add_log("Dérive d'horloge détectée : +%d ms (anomalie temporelle)" % int(derive_ms))
	elif not deriv and _alerte_derive:
		_add_log("Horloge resynchronisée")
	_alerte_derive = deriv


func get_qualite_signal() -> String:
	if signal_dbm > -55.0:
		return "excellent"
	if signal_dbm > -67.0:
		return "bon"
	if signal_dbm > -78.0:
		return "faible"
	return "très faible"


func get_temps_marche_texte() -> String:
	var t := int(temps_marche)
	return "%02d:%02d" % [t / 60, t % 60]


## Instantané complet du jumeau numérique (export JSON / serveur).
func get_instantane() -> Dictionary:
	return {
		"appareil": "ChronoScan-46",
		"horodatage": Time.get_datetime_string_from_system(),
		"etat": get_state_label(),
		"zone": zone,
		"distance_m": snappedf(distance, 0.01) if has_target else null,
		"temperature_c": snappedf(temperature, 0.1),
		"rayonnement_ut": snappedf(radiation, 0.1),
		"batterie_pct": snappedf(batterie, 0.1),
		"ventilateur_trmin": int(ventilateur),
		"humidite_pct": snappedf(humidite, 0.1),
		"eclairement_lux": int(eclairement) if eclairement >= 0.0 else null,
		"signal_dbm": snappedf(signal_dbm, 0.1),
		"derive_horloge_ms": snappedf(derive_ms, 0.1),
		"scans": nb_scans,
		"alertes": nb_alertes,
		"temps_marche_s": int(temps_marche),
		"historique_temperature": Array(temp_history),
		"historique_rayonnement": Array(radiation_history),
		"journal": logs.duplicate(),
	}


## Écrit l'instantané dans user://chronoscan_telemetrie.json et renvoie le chemin réel.
func exporter_telemetrie() -> String:
	var chemin := "user://chronoscan_telemetrie.json"
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	if f == null:
		_add_log("Export impossible")
		return ""
	f.store_string(JSON.stringify(get_instantane(), "  "))
	f.close()
	_add_log("Télémétrie exportée (JSON)")
	return ProjectSettings.globalize_path(chemin)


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
