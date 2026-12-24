extends Node3D
## Every engine through a pull and a lift, from 3 m behind the car: build/shots/engine_<id>.wav, with its loudness and
## how high it sounds.   godot --headless --path . res://tools/shots/engines.tscn

const Voices := preload("res://src/view/voices.gd")
const Models := preload("res://src/vehicles/models.gd")
const RATE := 44100
const S := 6.0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/car_sounds.json"))
	rows.erase("_schema")
	var only := OS.get_cmdline_user_args()
	for id: String in rows:
		var d: Dictionary = rows[id]
		if Models.bike(id) and String(Models.row(id).bike.push) != "none" or not only.is_empty() and not only.has(id):
			continue
		var drive: Dictionary = Models.spec(id).drive
		var red := float(drive.redline)
		var idle := float(drive.idle_rpm)
		var s: Object = ClassDB.instantiate(&"SbrSynthStream")
		s.call(&"set_kind", 0)
		s.call(&"set_rate", float(RATE))
		s.call(&"set_config", PackedFloat32Array(d.config))
		s.call(&"set_params", 59, PackedFloat32Array([1.0, d.hicam, 1.0, 0.0]))
		s.call(&"set_params", 14, PackedFloat32Array(d.size))
		var pipes := PackedFloat32Array(d.pipes)
		pipes[7] *= 0.8
		var g := pow(db_to_linear(float((d.sound as Dictionary).get("loud", 0.0))), 0.4)
		s.call(&"set_params", 0, PackedFloat32Array([g, 0, 0, 3.0, 1, 22000, 4, 0, 0, 0, 0, 0]))
		var out := PackedVector2Array()
		var step := RATE / 60
		var said := ""
		for i in int(S * 60.0):
			var t := i / 60.0
			var thr := 1.0 if t > 1.2 and t < 4.6 else 0.0
			var rpm := idle if t < 1.2 else (lerpf(idle, red, (t - 1.2) / 3.4) if t < 4.6 else lerpf(red, idle, minf((t - 4.6) / 1.2, 1.0)))
			var load := 0.24 + 0.76 * thr
			for k in 4:
				pipes[11 + k] = 0.2 + 0.6 * load * rpm / red
			pipes[15] = d.bang
			s.call(&"set_params", 34, pipes)
			s.call(&"set_params", 16, PackedFloat32Array([rpm, load, thr, 1.0, 0.0, 0.0, 0.05 if thr == 0.0 and rpm > red * 0.4 else 0.0, d.sound.lumpy, red, 0.35, 0.0, 0.7 if d.turbo else 0.0, 0.3, 0.5 + 0.4 * float(d.sound.rasp), 0.12 + 0.3 * float(d.sound.rasp), 1.0, idle, 0.5 * float(d.sound.open) + 0.6 * float(d.sound.rasp)]))
			out.append_array(s.call(&"render", step))
			if i in [60, 180, 270]:
				said += _tell(out.slice(-step * 20))
		print("%-11s idle, middle, top:%s" % [id, said])
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = RATE
		w.stereo = true
		var b := PackedByteArray()
		b.resize(out.size() * 4)
		for i in out.size():
			b.encode_s16(i * 4, int(clampf(out[i].x, -1.0, 1.0) * 32000.0))
			b.encode_s16(i * 4 + 2, int(clampf(out[i].y, -1.0, 1.0) * 32000.0))
		w.data = b
		w.save_to_wav("res://build/shots/engine_%s.wav" % id)
	get_tree().quit()


## Loudness in dB, and the middle of its spectrum by how often it crosses zero.
func _tell(x: PackedVector2Array) -> String:
	var sum := 0.0
	var top := 0.0
	var cross := 0
	for i in range(1, x.size()):
		sum += x[i].x * x[i].x
		top = maxf(top, absf(x[i].x))
		cross += int(signf(x[i].x) != signf(x[i - 1].x))
	return "  %5.1f dB (peak %.2f, %4.0f Hz)" % [linear_to_db(maxf(sqrt(sum / x.size()), 1e-6)), top, cross * 0.5 * RATE / x.size()]
