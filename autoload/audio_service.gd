extends Node
## One game-wide audio director. Original tracks and cues are shared by title,
## exploration, combat and cinematics, with a browser gesture gate.
##
## Port ke Rust (gdext): VvAudioService memegang tabel ambience, status unlock
## dan hitungan klik; AudioDirector (child node), signal dan pemanggilan player
## tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke implementasi
## GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

var director: AudioDirector
var unlocked := false
var click_count := 0

var _rust: Object = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_rust()
	director = AudioDirector.new()
	director.name = "GameAudioDirector"
	var test_root := OS.get_environment("VV_QA_SAVE_ROOT")
	if test_root != "": director.settings_path = test_root.path_join("game_audio_qa.cfg")
	add_child(director)
	director.audio_unlocked.connect(func() -> void: unlocked = true)
	unlocked = director.is_unlocked()


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvAudioService"):
		_rust = ClassDB.class_call_static("VvAudioService", "create", RustBridge.plain(REGION_AMBIENCE))


## Push field Node yang terlihat GDScript sebelum tiap panggilan Rust.
func _sync() -> void:
	if _rust == null:
		return
	_rust.call("sync", unlocked, click_count)


func click() -> void:
	if _rust != null:
		_sync()
		click_count = int(_rust.call("click"))
		_click_director()
		return
	_gd_click()


func play_title() -> void:
	if director == null: return
	director.stop_ambience()
	director.play_bgm("field_kampung")

func play_field(region: int) -> void:
	if director == null: return
	director.play_bgm("field_kampung")
	director.play_ambience(region_ambience(region))


## Region identity -> ambience track. Indexed by map index (0..7).
const REGION_AMBIENCE: Array[String] = [
	"village_dawn", "forest", "lake", "cave", "ruins", "tower", "market", "harbor",
]


func region_ambience(region: int) -> String:
	if _rust != null:
		return str(_rust.call("region_ambience", region))
	return _gd_region_ambience(region)


func play_battle() -> void:
	if director == null: return
	director.stop_ambience()
	director.play_bgm("battle_hutan")


func cue(id: String) -> void:
	if director != null: director.play_cue(id)

func sfx(id: String, volume_db := 0.0, pitch := 1.0) -> void:
	if director != null: director.play_sfx(id, volume_db, pitch)

func status() -> String:
	if _rust != null:
		_sync()
		return str(_rust.call("status"))
	return _gd_status()


func _click_director() -> void:
	if director == null: return
	director.unlock()
	unlocked = director.is_unlocked()
	director.play_sfx("ui_click", -6.0)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_click() -> void:
	click_count += 1
	_click_director()


func _gd_region_ambience(region: int) -> String:
	return REGION_AMBIENCE[clampi(region, 0, REGION_AMBIENCE.size() - 1)]


func _gd_status() -> String:
	return "audio: unlocked (%d klik)" % click_count if unlocked else "audio: belum unlock - klik tombol"
