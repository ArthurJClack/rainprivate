extends Node
## The GPS's voice: two notes, made here, and the turn read out by the computer's own speech (none on a machine that has no
## voices: then only the notes). Which notes and which voice: data/gps.json. Off with map/voice.

const Guide := preload("res://src/roads/guide.gd")
const RATE := 22050

var said: Array = []               # the last few things, for tests
var _player := AudioStreamPlayer.new()
var _notes: Dictionary = {}        # device -> AudioStreamWAV
var _voices := PackedStringArray()
var _asked := false


func _ready() -> void:
	_player.bus = &"SFX"
	_player.volume_db = -13.0
	add_child(_player)


func say(text: String, device: String) -> void:
	var row: Dictionary = (Guide.table().devices as Dictionary).get(device, {})
	if text == "" or row.is_empty() or not bool(Settings.value("map/voice")):
		return
	said.append(text)
	if said.size() > 12:
		said.pop_front()
	if not _notes.has(device):
		_notes[device] = _two(float(row.tone[0]), float(row.tone[1]))
	_player.stream = _notes[device]
	_player.play()
	var who := int(row.voice)
	if who < 0 or not _speaks():
		return
	DisplayServer.tts_stop()
	var loud := float(Settings.value("audio/master")) * float(Settings.value("audio/sfx"))
	DisplayServer.tts_speak(text.replace(" St.", " Street"), _voices[who % _voices.size()], roundi(clampf(loud, 0.0, 1.0) * 75.0), 1.0, 1.05)


func hush() -> void:
	if _asked and not _voices.is_empty():
		DisplayServer.tts_stop()


func _exit_tree() -> void:
	hush()


## Asked for only once there is something to say: it takes the system a moment.
func _speaks() -> bool:
	if not _asked:
		_asked = true
		if bool(ProjectSettings.get_setting_with_override("audio/general/text_to_speech")) and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
			_voices = DisplayServer.tts_get_voices_for_language("en")
	return not _voices.is_empty()


static func _two(a: float, b: float) -> AudioStreamWAV:
	var n := roundi(RATE * 0.34)
	var x := PackedByteArray()
	x.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var first := t < 0.13
		var u := t if first else t - 0.13
		var f := a if first else b
		var env := minf(u * 220.0, 1.0) * exp(-u * (9.0 if first else 13.0)) * (1.0 if not first or t < 0.118 else maxf((0.13 - t) / 0.012, 0.0))
		x.encode_s16(i * 2, roundi((sin(TAU * f * u) * 0.75 + sin(TAU * f * 2.0 * u) * 0.18) * env * 24000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = x
	return w
