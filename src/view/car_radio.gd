extends Node
## The radio of the car we sit in, and what leaks out of the ones that go by. What is on where is data/audio/radio.json, and
## everybody hears the same second of the same song: it goes by the clock of the world. Which station a car is on is in its
## row (life.r), so a crew in one car shares it. docs/systems/radio.md

const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Origin := preload("res://src/world/origin.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Cost := preload("res://src/core/cost.gd")
const Streets := preload("res://src/roads/streets.gd")
const Graph := preload("res://src/roads/graph.gd")
const PATH := "res://data/audio/radio.json"
const SONGS := "res://assets/audio/radio/%s.ogg"
const OFF := -1
const GAP := 1.5                   # s between two songs
const LOUD := -9.0                 # dB
const UNDER := -10.0               # dB less while somebody talks
const LEAK := &"Leak"              # the bus for music through a closed door
const LEAKS := 2                   # other cars heard at once
const FAR := 32.0                  # m
const ROOM := 14.0                 # m the radio of a shop carries
const NEWS := 15.0                 # s between two items
const OFTEN := 0.3                 # share of the drivers who have it on that loud
const RATE := 22050
static var _table: Dictionary = {}

var world: Origin
var station := OFF                 # what comes out of ours, an index
var song := ""
var interiors: Interiors = null
var shop: Rooms.Room = null        # whose radio we hear
var _shelf := AudioStreamPlayer3D.new()
var said: Array = []               # the last few things said, for tests
var leaking: Dictionary = {}       # car -> player
var _own := AudioStreamPlayer.new()
var _tune := AudioStreamPlayer.new()
var _free: Array[AudioStreamPlayer3D] = []
var _streams: Dictionary = {}      # song -> AudioStream, or null while it loads
var _level := 0.0                  # 0 silent .. 1
var _duck := 0.0
var _cover := 0.0                  # 0 open sky .. 1 a bridge or a roof over us, where nothing much comes in
var _roof := 0.0
var _due := 0.0
var _look := 0.0
var _items := 0
var _spoke := -1                   # the round of the program we last heard the voice in
var _voices := PackedStringArray()
var _asked := false


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table


static func stations() -> Array:
	return table().stations


static func index(id: String) -> int:
	var list := stations()
	for i in list.size():
		if list[i].id == id:
			return i
	return OFF


## Bikes and trailers have none, and in a patrol car it is the other kind.
static func has(model: String) -> bool:
	return not Models.bare(model) and not Models.row(model).shape.get("police", false)


## The station a car is on: what somebody picked, or what its owner likes.
static func on(r: Cars.Row) -> int:
	if not has(r.model):
		return OFF
	var picked := int(r.life.get("r", 0))
	if picked != 0:
		return clampi(picked - 1, 0, stations().size() - 1) if picked > 0 else OFF
	var n := absi(hash(r.id * 5503 + 29))
	var likes: Array = (table().likes as Dictionary).get(r.model, [])
	return index(likes[n % likes.size()]) if not likes.is_empty() else n % stations().size()


## The next one on the dial as life.r has it: past the last one is off, then the first again.
static func after(r: Cars.Row) -> int:
	var i := on(r) + 1
	return i + 1 if i < stations().size() else OFF


## What a station plays at t seconds of the world: {song, at = s into it, left, round = how many went before}.
static func program(i: int, t: float) -> Dictionary:
	var songs: Array = stations()[i].songs
	var whole := 0.0
	for s: Array in songs:
		whole += float(s[1]) + GAP
	t += float(i) * 37.0
	var at := fposmod(t, whole)
	var round_ := int(floorf(t / whole)) * songs.size()
	for s: Array in songs:
		if at < float(s[1]) + GAP:
			return {"song": s[0], "at": at, "left": float(s[1]) - at, "round": round_}
		at -= float(s[1]) + GAP
		round_ += 1
	return {"song": songs[0][0], "at": 0.0, "left": float(songs[0][1]), "round": round_}


func _ready() -> void:
	_own.bus = &"Music"
	_tune.bus = &"Music"
	_tune.volume_db = -20.0
	_tune.stream = _static()
	_shelf.unit_size = 2.4
	_shelf.max_distance = ROOM
	_shelf.volume_db = -5.0
	add_child(_shelf)
	add_child(_own)
	add_child(_tune)
	if AudioServer.get_bus_index(LEAK) < 0:
		AudioServer.add_bus()
		var b := AudioServer.bus_count - 1
		AudioServer.set_bus_name(b, LEAK)
		AudioServer.set_bus_send(b, &"Music")
		var low := AudioEffectLowPassFilter.new()
		low.cutoff_hz = 420.0
		low.resonance = 0.6
		AudioServer.add_bus_effect(b, low)
	for i in LEAKS:
		var p := AudioStreamPlayer3D.new()
		p.bus = LEAK
		p.unit_size = 5.0
		p.max_distance = FAR
		p.volume_db = 2.0
		add_child(p)
		_free.append(p)


func _exit_tree() -> void:
	_hush()


## Every frame. r: the car we sit in, or null. current: there is power for it. more: {weather, heat, at, bridge, graph} for the news.
func update(delta: float, r: Cars.Row, current: bool, near: Array, eye: Vector3, more: Dictionary) -> void:
	var t0 := Cost.begin()
	var want := on(r) if r != null and current else OFF
	if want != station:
		if want == OFF or station != OFF:
			_hush()
		if want != OFF:
			_tune.volume_db = -20.0
			_tune.play()
			_level = -0.25             # a moment of nothing but noise
		station = want
		song = ""
		_spoke = -1
		_due = 1.5
	if station != OFF:
		_level = minf(_level + delta * 1.6, 1.0)
		var p := program(station, Clock.play_s)
		_play(_own, p)
		song = p.song
		_talk(delta, p, more)
		_duck = move_toward(_duck, 1.0 if _speaking() else 0.0, delta * 3.0)
		_cover = move_toward(_cover, _roof, delta * 1.5)
		_own.volume_db = LOUD + UNDER * _duck - 9.0 * _cover + linear_to_db(clampf(_level, 0.0001, 1.0))
	elif _own.playing:
		_level = maxf(_level, 0.0) - delta * 5.0
		_own.volume_db = LOUD + linear_to_db(clampf(_level, 0.0001, 1.0))
		if _level <= 0.0:
			_own.stop()
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_pass_by(r, near, eye)
		_in_shops(eye)
		_roof = 1.0 if station != OFF and r != null and _covered(r) else 0.0
		if _cover > 0.3 and not _tune.playing and randf() < 0.45:
			_tune.volume_db = -30.0 + 9.0 * _cover
			_tune.play(randf() * 0.2)
	for id: int in leaking:
		var o: Cars.Row = null
		for x: Cars.Row in near:
			if x.id == id:
				o = x
				break
		if o != null and o.car != null:
			(leaking[id] as AudioStreamPlayer3D).global_position = o.car.global_position
	Cost.end(&"car_radio", t0)


## Does it play so that the whole street gets it? Somebody has to sit in it, and be one of those people.
static func loud(r: Cars.Row) -> bool:
	return (r.npc or not r.riders.is_empty()) and on(r) != OFF and (r.windows & 1 != 0 or float(absi(hash(r.id * 911 + 3)) % 1000) < OFTEN * 1000.0)


func _pass_by(own: Cars.Row, near: Array, eye: Vector3) -> void:
	var list: Array = []
	for r: Cars.Row in near:
		if r != own and r.car != null and loud(r):
			var d := r.car.global_position.distance_to(eye) - (4.0 if leaking.has(r.id) else 0.0)
			if d < FAR:
				list.append([d, r])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	list.resize(mini(list.size(), LEAKS))
	for id: int in leaking.keys():
		if not list.any(func(a: Array) -> bool: return (a[1] as Cars.Row).id == id):
			(leaking[id] as AudioStreamPlayer3D).stop()
			_free.append(leaking[id])
			leaking.erase(id)
	for a: Array in list:
		var r: Cars.Row = a[1]
		if not leaking.has(r.id):
			var p: AudioStreamPlayer3D = _free.pop_back()
			p.global_position = r.car.global_position
			leaking[r.id] = p
		_play(leaking[r.id], program(on(r), Clock.play_s))


static func _covered(r: Cars.Row) -> bool:
	if r.car == null or not r.car.is_inside_tree():
		return false
	var from := r.car.global_position + Vector3.UP * 2.6
	return not r.car.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 16.0, 1)).is_empty()


## What the radio in a room is on: whoever works there picked it, and it stays.
static func plays(r: Rooms.Room) -> int:
	var likes: Array = (table().rooms as Dictionary).get(r.row.get("kind", ""), [])
	return index(likes[absi(hash(int(r.of.get("seed", 0)) * 31 + 7)) % likes.size()]) if not likes.is_empty() and r.row.has("radio") else OFF


## The closest radio on a shelf, while somebody is there to listen to it. From the street only the bass comes through.
func _in_shops(eye: Vector3) -> void:
	var best: Rooms.Room = null
	var least := ROOM
	var from := Vector3.ZERO
	if interiors != null:
		for r: Rooms.Room in interiors.live:
			if plays(r) == OFF or not interiors.lit(r):
				continue
			var p: Array = r.row.radio
			var at := (interiors.live[r] as Node3D).global_transform * Vector3(p[0], p[1], p[2])
			var d := at.distance_to(eye) - (2.0 if r == shop else 0.0)
			if d < least:
				least = d
				best = r
				from = at
	if best != shop:
		shop = best
		_shelf.stop()
	if best == null:
		return
	_shelf.global_position = from
	var o := interiors.world
	var bus := &"Music" if best.holds(Vector3(eye.x + o.offset_x, eye.y - 0.5, eye.z + o.offset_z)) else LEAK
	if _shelf.bus != bus:
		_shelf.bus = bus
	_play(_shelf, program(plays(best), Clock.play_s))


## Puts a player where the program is. It is only moved when it has drifted off by more than anybody would accept.
func _play(p: Node, now: Dictionary) -> void:
	if float(now.left) <= 0.05:
		return
	var s := _stream(now.song)
	if s == null:
		return
	if p.get(&"stream") != s or not bool(p.get(&"playing")):
		p.set(&"stream", s)
		p.call(&"play", float(now.at))
	elif absf(float(p.call(&"get_playback_position")) - float(now.at)) > 1.0:
		p.call(&"seek", float(now.at))


## Read from the disk on a thread, so that turning the dial costs no frame.
func _stream(name_: String) -> AudioStream:
	if _streams.get(name_) != null:
		return _streams[name_]
	var path := SONGS % name_
	if not _streams.has(name_):
		_streams[name_] = null
		ResourceLoader.load_threaded_request(path)
	elif ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
		_streams[name_] = ResourceLoader.load_threaded_get(path)
	return _streams[name_]


func _talk(delta: float, now: Dictionary, more: Dictionary) -> void:
	var row: Dictionary = stations()[station]
	if bool(row.get("news", false)):
		_due -= delta
		if _due <= 0.0 and not _speaking():
			_due = NEWS
			_say(item(_items, more), int(row.voice))
			_items += 1
		return
	if _spoke != int(now.round):
		# The voice comes in over the start of a song; whoever tunes in halfway has missed it.
		if float(now.at) > 1.0 and float(now.at) < 4.0:
			var lines: Array = row.lines
			_say(lines[posmod(int(now.round), lines.size())], int(row.voice))
			_spoke = now.round
		elif float(now.at) >= 4.0:
			_spoke = now.round


## What the news has to say: who it is and what time, the weather, whatever is going on, and then the rest.
static func item(n: int, more: Dictionary) -> String:
	var news: Dictionary = table().news
	var list: Array = []
	match n % 4:
		0:
			list = news.id
		1:
			list = (news.weather as Dictionary).get(more.get("weather", ""), [])
		2:
			var place := ""
			if more.get("graph") != null and int(more.get("heat", 0)) > 0:
				place = Streets.place(more.graph as Graph, more.at)
			if place != "":
				list = news.manhunt if int(more.heat) >= 4 else news.wanted
			elif bool(more.get("bridge", false)):
				list = news.bridge
			if place != "":
				return String(list[(n >> 2) % list.size()]).format({"place": place})
	if list.is_empty():
		list = news.always
		return list[(n >> 1) % list.size()]
	return String(list[(n >> 2) % list.size()]).format({"hour": hour(Clock.game_s)})


## "ten past four", as one says it.
static func hour(s: float) -> String:
	const NAMES := ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"]
	var m := int(s / 60.0) % 1440
	var five := int((m % 60) / 5.0)
	var h := int(m / 60.0)
	var past := ["", "five past ", "ten past ", "a quarter past ", "twenty past ", "twenty five past ", "half past ", "twenty five to ", "twenty to ", "a quarter to ", "ten to ", "five to "]
	var name_: String = NAMES[(h + (1 if five > 6 else 0)) % 12]
	return "%s%s" % [past[five], name_] if five != 0 else name_ + " o'clock"


func _say(text: String, who: int) -> void:
	said.append(text)
	if said.size() > 12:
		said.pop_front()
	var loud_ := float(Settings.value("audio/master")) * float(Settings.value("audio/music"))
	if loud_ <= 0.01 or DisplayServer.get_name() == "headless":
		return
	if not _asked:
		_asked = true
		if bool(ProjectSettings.get_setting_with_override("audio/general/text_to_speech")) and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
			_voices = DisplayServer.tts_get_voices_for_language("en")
	if not _voices.is_empty():
		DisplayServer.tts_speak(text, _voices[who % _voices.size()], roundi(clampf(loud_, 0.0, 1.0) * 70.0), 0.92 + 0.06 * (who % 4), 1.0)


func _speaking() -> bool:
	return not _voices.is_empty() and DisplayServer.tts_is_speaking()


func _hush() -> void:
	if _speaking():
		DisplayServer.tts_stop()


## Between two stations.
static func _static() -> AudioStreamWAV:
	var n := roundi(RATE * 0.42)
	var x := PackedByteArray()
	x.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low = lerpf(low, r.randf_range(-1.0, 1.0), 0.45)
		var whistle := sin(TAU * (900.0 + 2600.0 * t) * t) * 0.18 * exp(-absf(t - 0.2) * 14.0)
		x.encode_s16(i * 2, roundi(clampf((low * 0.8 + whistle) * minf(t * 60.0, 1.0) * minf((0.42 - t) * 9.0, 1.0), -1.0, 1.0) * 24000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = x
	return w
