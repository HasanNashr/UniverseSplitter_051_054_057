extends Node
## AudioService: click cue generated in code (no art/audio assets yet).
## The first button click is the user gesture that unlocks WebAudio.

const SAMPLE_RATE := 22050

var _player: AudioStreamPlayer
var _click_stream: AudioStreamWAV
var unlocked := false
var click_count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.name = "ClickPlayer"
	add_child(_player)
	_click_stream = _make_click_stream()


func click() -> void:
	click_count += 1
	unlocked = true
	_player.stream = _click_stream
	_player.play()


func status() -> String:
	if unlocked:
		return "audio: unlocked (%d klik)" % click_count
	return "audio: belum unlock - klik tombol"


func _make_click_stream() -> AudioStreamWAV:
	var duration := 0.09
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := 1.0 - float(i) / float(count)
		var sample := sin(TAU * 660.0 * t) * env * 0.35
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
