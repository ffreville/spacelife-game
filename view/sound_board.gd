extends Node
## Joue les sons et retient les volumes choisis par le joueur.

const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_VOLUMES: Dictionary[StringName, float] = {&"Musique": 0.5, &"Ambiance": 0.7, &"Effets": 0.8}
## Délai minimal entre deux sons identiques, pour rester agréable à vitesse x4.
const MIN_GAP_MSEC := 90

const EFFECTS: Dictionary[StringName, AudioStream] = {
	&"chop": preload("res://assets/sounds/chop.wav"),
	&"mine": preload("res://assets/sounds/mine.wav"),
	&"pick": preload("res://assets/sounds/pick.wav"),
	&"hammer": preload("res://assets/sounds/hammer.wav"),
	&"deposit": preload("res://assets/sounds/deposit.wav"),
	&"eat": preload("res://assets/sounds/eat.wav"),
	&"click": preload("res://assets/sounds/click.wav"),
	&"mark": preload("res://assets/sounds/mark.wav"),
	&"place": preload("res://assets/sounds/place.wav"),
	&"error": preload("res://assets/sounds/error.wav"),
	&"built": preload("res://assets/sounds/built.wav"),
	&"dawn": preload("res://assets/sounds/dawn.wav"),
	&"night": preload("res://assets/sounds/night.wav"),
	&"death": preload("res://assets/sounds/death.wav"),
	&"pod": preload("res://assets/sounds/pod.wav"),
	&"alarm": preload("res://assets/sounds/alarm.wav"),
	&"thunder": preload("res://assets/sounds/thunder.wav"),
	&"collapse": preload("res://assets/sounds/collapse.wav"),
	&"research": preload("res://assets/sounds/research.wav"),
	&"discovery": preload("res://assets/sounds/discovery.wav"),
	&"launch": preload("res://assets/sounds/launch.wav"),
	&"victory": preload("res://assets/sounds/victory.wav"),
	&"defeat": preload("res://assets/sounds/defeat.wav"),
}
## Sons répétitifs, joués avec une hauteur légèrement variable.
const VARIED: Array[StringName] = [&"chop", &"mine", &"pick", &"hammer", &"deposit", &"eat", &"thunder"]

var volumes := DEFAULT_VOLUMES.duplicate()

var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _last_played: Dictionary[StringName, int] = {}
var _day: AudioStreamPlayer
var _night: AudioStreamPlayer
var _storm: AudioStreamPlayer


func _ready() -> void:
	for kind in EFFECTS:
		_players[kind] = _add_player(EFFECTS[kind], &"Effets")
		_players[kind].max_polyphony = 3
	_day = _add_player(preload("res://assets/sounds/ambience_day.wav"), &"Ambiance")
	_night = _add_player(preload("res://assets/sounds/ambience_night.wav"), &"Ambiance")
	_night.volume_linear = 0.0
	_storm = _add_player(preload("res://assets/sounds/ambience_storm.wav"), &"Ambiance")
	_storm.volume_linear = 0.0
	var music := _add_player(preload("res://assets/sounds/music.wav"), &"Musique")
	for player: AudioStreamPlayer in [_day, _night, _storm, music]:
		player.play()
	_load_volumes()


func play(kind: StringName) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_played.get(kind, -MIN_GAP_MSEC) < MIN_GAP_MSEC:
		return
	_last_played[kind] = now
	_players[kind].pitch_scale = randf_range(0.9, 1.1) if kind in VARIED else 1.0
	_players[kind].play()


## [param darkness] va de 0 (plein jour) à 1 (nuit noire), [param storm] de 0 à 1 (tempête).
func set_ambience(darkness: float, storm: float) -> void:
	var calm := 1.0 - storm  # oiseaux et grillons se taisent
	_day.volume_linear = (1.0 - darkness) * calm
	_night.volume_linear = darkness * calm
	_storm.volume_linear = storm


func set_volume(bus_name: StringName, value: float) -> void:
	volumes[bus_name] = value
	var bus := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(bus, value <= 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_linear(bus, value)


func save_volumes() -> void:
	var config := ConfigFile.new()
	for bus_name in volumes:
		config.set_value("volume", bus_name, volumes[bus_name])
	config.save(SETTINGS_PATH)


func _load_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)  # absent au premier lancement : on garde les valeurs par défaut
	for bus_name in DEFAULT_VOLUMES:
		set_volume(bus_name, clampf(config.get_value("volume", bus_name, DEFAULT_VOLUMES[bus_name]), 0.0, 1.0))


func _add_player(stream: AudioStream, bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	add_child(player)
	return player
