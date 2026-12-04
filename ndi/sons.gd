extends Node
## Sons et musique du musée.
## Tous les sons ont été générés par l'équipe (synthèse), donc libres de droits.
## Touche M : couper / remettre le son.

const DOSSIER := "res://sons/"

var _sons := {}
var _lecteurs: Array[AudioStreamPlayer] = []
var _suivant := 0
var _musique: AudioStreamPlayer
var _muet := false


func _ready() -> void:
	add_to_group("sons")
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_lecteurs.append(p)
	_musique = AudioStreamPlayer.new()
	add_child(_musique)
	_musique.stream = _charger("musique")
	_musique.finished.connect(_musique.play)   # la musique tourne en boucle
	musique(false)
	_musique.play()


func _charger(nom: String) -> AudioStream:
	if not _sons.has(nom):
		var chemin := DOSSIER + nom + ".wav"
		_sons[nom] = load(chemin) if ResourceLoader.exists(chemin) else null
	return _sons[nom]


## Joue un son court (porte, miaou, explosion...).
func jouer(nom: String, volume_db := 0.0) -> void:
	var flux := _charger(nom)
	if flux == null:
		return
	var p := _lecteurs[_suivant]
	_suivant = (_suivant + 1) % _lecteurs.size()
	p.stream = flux
	p.volume_db = volume_db
	p.play()


## Musique : plus présente pendant une partie « Nuit au musée », plus douce en visite libre.
func musique(partie: bool) -> void:
	_musique.volume_db = -6.0 if partie else -14.0
	_musique.pitch_scale = 1.0


## Accélère la musique (dernière minute du chrono).
func vitesse_musique(v: float) -> void:
	if not is_equal_approx(_musique.pitch_scale, v):
		_musique.pitch_scale = v


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		_muet = not _muet
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), _muet)
