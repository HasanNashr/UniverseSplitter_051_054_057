class_name AudioDirector
extends Node
## Music, ambience and SFX for the Godot build, with a Web-autoplay gate.
##
## Strategy (see assets/audio/MANIFEST.md):
## - SFX are short samples kept in an 8-voice pool, so overlapping hits never
##   cut each other off.
## - BGM and ambience are long loops played by one streamed player each, so
##   only one track per bus is ever decoded.
## - Buses: Music, SFX, Ambience -> Master. Volume/mute are independent and
##   persisted to user:// (IndexedDB on Web).
## - On Web nothing starts until the first real gesture (key, mouse, touch or
##   pad). Desired tracks wait in `pending_*` and start on unlock.
##
## Integration (documented API, no host file edits needed):
##   var audio := AudioDirector.new(); add_child(audio)
##   audio.play_bgm("field_kampung")   # or "battle_hutan"
##   audio.play_ambience("village_dawn")
##   audio.play_sfx("ui_click")

signal audio_unlocked()
signal bgm_changed(track_id: String)
signal ambience_changed(track_id: String)
signal sfx_played(sfx_id: String)
signal settings_changed(music_db: float, sfx_db: float, muted: bool)

const AUDIO_DIR := "res://assets/audio/"
const SETTINGS_PATH := "user://vector_valley_audio.cfg"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const AMBIENCE_BUS := "Ambience"
const SFX_VOICES := 8
const MIN_DB := -40.0
const MAX_DB := 6.0

const BGM := {
	"field_kampung": "bgm_field_kampung.wav",
	"battle_hutan": "bgm_battle_hutan.wav",
	"cinematic_east": "bgm_cinematic_east.wav",
}
const AMBIENCE := {
	"village_dawn": "ambience_village.wav",
	"forest": "ambience_forest.wav",
}
const SFX := {
	"ui_click": "sfx_ui_click.wav",
	"crystal_chime": "sfx_crystal_chime.wav",
	"wind_gust": "sfx_wind_gust.wav",
	"whoosh": "sfx_whoosh.wav",
	"crystal_dim": "sfx_crystal_dim.wav",
	"battle_hit": "sfx_battle_hit.wav",
	"footstep": "sfx_footstep.wav",
}

var settings_path := SETTINGS_PATH
var music_db := -4.0
var sfx_db := -2.0
var muted := false
## True on Web until a gesture unlocks audio; tests may force it.
var require_gesture := false
var unlocked := false
var current_bgm := ""
var current_ambience := ""
var pending_bgm := ""
var pending_ambience := ""

var _previous_bgm := ""
var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor := 0
var _streams: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_ensure_bus(AMBIENCE_BUS)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = MUSIC_BUS
	add_child(_music_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = AMBIENCE_BUS
	add_child(_ambience_player)

	for i in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.name = "SfxVoice%d" % i
		voice.bus = SFX_BUS
		add_child(voice)
		_sfx_pool.append(voice)

	if OS.has_feature("web"):
		require_gesture = true
	if not require_gesture:
		unlocked = true
	load_settings()
	_apply_buses()


# --- Public API ---------------------------------------------------------

func play_bgm(track_id: String, remember_previous := true) -> bool:
	if track_id == "":
		return false
	if track_id == current_bgm:
		return true
	if not unlocked and require_gesture:
		pending_bgm = track_id
		return false
	var stream := _load_stream(BGM, track_id, true)
	if stream == null:
		return false
	if remember_previous and current_bgm != "":
		_previous_bgm = current_bgm
	current_bgm = track_id
	_music_player.stream = stream
	_music_player.play()
	bgm_changed.emit(track_id)
	return true


func stop_bgm() -> void:
	if _music_player != null:
		_music_player.stop()
	current_bgm = ""


## Return to the track that played before the last play_bgm (used after a
## cinematic to restore field/battle music).
func restore_previous_bgm() -> bool:
	var previous := _previous_bgm
	_previous_bgm = ""
	if previous == "":
		stop_bgm()
		return false
	current_bgm = ""
	return play_bgm(previous, false)


func play_ambience(track_id: String) -> bool:
	if track_id == "":
		return false
	if track_id == current_ambience:
		return true
	if not unlocked and require_gesture:
		pending_ambience = track_id
		return false
	var stream := _load_stream(AMBIENCE, track_id, true)
	if stream == null:
		return false
	current_ambience = track_id
	_ambience_player.stream = stream
	_ambience_player.play()
	ambience_changed.emit(track_id)
	return true


func stop_ambience() -> void:
	if _ambience_player != null:
		_ambience_player.stop()
	current_ambience = ""


func play_sfx(sfx_id: String, volume_offset_db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	if not unlocked and require_gesture:
		return null
	var stream := _load_stream(SFX, sfx_id, false)
	if stream == null:
		return null
	var voice := _free_sfx_voice()
	voice.stream = stream
	voice.volume_db = volume_offset_db
	voice.pitch_scale = clampf(pitch, 0.25, 4.0)
	voice.play()
	sfx_played.emit(sfx_id)
	return voice


func set_music_volume(db: float) -> void:
	music_db = clampf(db, MIN_DB, MAX_DB)
	_apply_buses()
	settings_changed.emit(music_db, sfx_db, muted)
	save_settings()


func set_sfx_volume(db: float) -> void:
	sfx_db = clampf(db, MIN_DB, MAX_DB)
	_apply_buses()
	settings_changed.emit(music_db, sfx_db, muted)
	save_settings()


func set_muted(value: bool) -> void:
	muted = value
	_apply_buses()
	settings_changed.emit(music_db, sfx_db, muted)
	save_settings()


func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	audio_unlocked.emit()
	if pending_bgm != "":
		var track := pending_bgm
		pending_bgm = ""
		play_bgm(track)
	if pending_ambience != "":
		var track := pending_ambience
		pending_ambience = ""
		play_ambience(track)


func is_unlocked() -> bool:
	return unlocked


func stream_length(track_id: String) -> float:
	var stream: AudioStream = _streams.get(track_id)
	if stream == null:
		var table := BGM
		if AMBIENCE.has(track_id):
			table = AMBIENCE
		elif SFX.has(track_id):
			table = SFX
		stream = _load_stream(table, track_id, BGM.has(track_id) or AMBIENCE.has(track_id))
	return 0.0 if stream == null else stream.get_length()


func background_track_id() -> String:
	return current_bgm


func save_settings(path: String = "") -> Error:
	if path == "": path = settings_path
	var config := ConfigFile.new()
	config.set_value("audio", "music_db", music_db)
	config.set_value("audio", "sfx_db", sfx_db)
	config.set_value("audio", "muted", muted)
	return config.save(path)


func load_settings(path: String = "") -> bool:
	if path == "": path = settings_path
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return false
	music_db = clampf(float(config.get_value("audio", "music_db", music_db)), MIN_DB, MAX_DB)
	sfx_db = clampf(float(config.get_value("audio", "sfx_db", sfx_db)), MIN_DB, MAX_DB)
	muted = bool(config.get_value("audio", "muted", muted))
	_apply_buses()
	settings_changed.emit(music_db, sfx_db, muted)
	return true


# --- Input / autoplay gate ----------------------------------------------

func _input(event: InputEvent) -> void:
	if unlocked:
		return
	var pressed := false
	if event is InputEventMouseButton:
		pressed = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	elif event is InputEventKey:
		var key := event as InputEventKey
		pressed = key.pressed and not key.echo
	elif event is InputEventJoypadButton:
		pressed = (event as InputEventJoypadButton).pressed
	if pressed:
		unlock()


# --- Internals ----------------------------------------------------------

func _ensure_bus(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		return index
	AudioServer.add_bus()
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return index


func _apply_buses() -> void:
	AudioServer.set_bus_volume_db(_ensure_bus(MUSIC_BUS), music_db)
	AudioServer.set_bus_volume_db(_ensure_bus(SFX_BUS), sfx_db)
	AudioServer.set_bus_volume_db(_ensure_bus(AMBIENCE_BUS), sfx_db - 4.0)
	AudioServer.set_bus_mute(0, muted)


func _free_sfx_voice() -> AudioStreamPlayer:
	for i in _sfx_pool.size():
		var index := (_sfx_cursor + i) % _sfx_pool.size()
		if not _sfx_pool[index].playing:
			_sfx_cursor = (index + 1) % _sfx_pool.size()
			return _sfx_pool[index]
	var fallback := _sfx_pool[_sfx_cursor % _sfx_pool.size()]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	return fallback


func _load_stream(table: Dictionary, track_id: String, loop: bool) -> AudioStream:
	var cache_key := ("loop:" if loop else "one:") + track_id
	if _streams.has(cache_key):
		return _streams[cache_key]
	var file_name := str(table.get(track_id, ""))
	if file_name == "":
		push_warning("Audio id tidak dikenal: " + track_id)
		return null
	var path := AUDIO_DIR + file_name
	if not ResourceLoader.exists(path):
		push_warning("Berkas audio tidak ditemukan: " + path)
		return null
	var stream := load(path) as AudioStream
	if stream == null:
		return null
	if loop and stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	_streams[cache_key] = stream
	# Keep the plain id lookup used by stream_length().
	_streams[track_id] = stream
	return stream
