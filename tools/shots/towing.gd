extends Node
## Trucks with something behind them in the waterfront: build/shots/tow_*.png.
##   godot --path . res://tools/shots/towing.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Models := preload("res://src/vehicles/models.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const AT := Vector3(49.6, 13.4, 118.0)
const BY := Vector3(52.0, 13.2, 30.0)          # where traffic comes by
## name -> {by, trailer, load, strap: model on a strap, t (of the way up the deck), walk: beside it on foot, turn, pitch, throttle, steer, s}
const SHOTS := {
	"tow_loaded": {"by": "timberline", "trailer": "dovetail", "load": "plover", "throttle": 0.5, "s": 3.5, "turn": 0.75, "pitch": -0.2},
	"tow_chase": {"by": "timberline", "trailer": "dovetail", "load": "vandal", "throttle": 0.5, "s": 4.5},
	"tow_winch": {"by": "timberline", "trailer": "dovetail", "load": "wren", "t": 0.45, "walk": Vector3(-5.0, 0.1, 6.5), "turn": -1.0, "pitch": -0.12},
	"tow_box": {"by": "packmule", "trailer": "lunchbox", "throttle": 0.4, "s": 2.5, "steer": 0.35, "turn": 0.9, "pitch": -0.15},
	"tow_bike": {"by": "timberline", "trailer": "landing", "load": "sidewinder", "walk": Vector3(-3.2, 0.1, 7.2), "turn": -0.9, "pitch": -0.2},
	"tow_bed": {"by": "timberline", "bed": "longshore", "walk": Vector3(-2.6, 0.1, 4.8), "turn": -0.8, "pitch": -0.25},
	"tow_freight": {"by": "timberline", "freight": ["pallet", "crate", "crate", "barrel", "cone", "box"], "walk": Vector3(-2.4, 0.1, 4.6), "turn": -0.8, "pitch": -0.3},
	"tow_freight2": {"by": "timberline", "trailer": "landing", "freight": ["barrel", "barrel", "barrel", "crate", "crate", "crate"], "on": 1, "walk": Vector3(-3.4, 0.1, 7.4), "turn": -0.9, "pitch": -0.25},
	"traffic_car": {"traffic": "timberline", "trailer": "dovetail", "load": "kite", "freight": 1, "walk": Vector3(5.6, 0.1, 0), "turn": 0.75, "pitch": -0.14},
	"traffic_box": {"traffic": "packmule", "trailer": "stowaway", "walk": Vector3(5.6, 0.1, 0), "turn": 0.8, "pitch": -0.12},
	"traffic_bed": {"traffic": "timberline", "trailer": "landing", "freight": 1, "walk": Vector3(5.6, 0.1, 0), "turn": 0.8, "pitch": -0.2},
	"tow_strap": {"by": "timberline", "strap": "marquess", "throttle": 0.35, "s": 3.0, "turn": 1.2, "pitch": -0.12}}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 30
	Game.to_play("waterfront")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	play.weather.hold(14.0)
	var want := OS.get_cmdline_user_args()
	get_viewport().disable_3d = true
	var press := [0]
	play.players.read_input = func() -> Cmd:
		var c := Cmd.new()
		c.buttons = int(press[0])
		c.yaw = play.controls.yaw
		c.pitch = play.controls.pitch
		return c
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Dictionary = SHOTS[s]
		var me = play.players.mine()
		press[0] = 0
		me.put(AT + Vector3(-1.5, 0.1, 0.5) if not o.has("traffic") else BY + (o.walk as Vector3))
		await get_tree().create_timer(0.8).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		for old in play.cars.rows.values():
			if old.at.distance_to(AT) < 45.0:
				play.cars.remove(old.id)
		var made: Array = _line_up(play.cars, o) if not o.has("traffic") else _drive_by(play, o)
		if o.has("freight") and not o.has("traffic"):
			for id: String in o.freight:
				for i in play.props.spares:
					if play.props.row_of(i).name == play.props.rows[id].name and not play.props.ties.on.has(i) and play.props.ties.tie(i, made[int(o.get("on", 0))].id):
						break
		await get_tree().create_timer(0.6).timeout
		play.controls.first_person = false
		play.controls.yaw = 0.0
		if o.has("traffic"):
			me.put(BY + (o.walk as Vector3))
			while made[0].at.z > BY.z + 2.0:
				await get_tree().physics_frame
		elif o.has("walk"):
			me.put(AT + (o.walk as Vector3))
			await get_tree().create_timer(0.5).timeout
		else:
			play.cars.read_drive = func(_c: Object) -> Dictionary:
				return {"steer": o.get("steer", 0.0), "throttle": o.throttle, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": true}
			press[0] = Cmd.B.ENTER
			for i in 400:
				await get_tree().physics_frame
				if me.mode == 9 and me.way_t >= 1.0:
					break
			press[0] = 0
			for i in int(float(o.s) * 60.0):
				await get_tree().physics_frame
		play.controls.yaw = float(o.get("turn", 0.0))
		play.controls.pitch = float(o.get("pitch", play.controls.pitch))
		get_viewport().disable_3d = false
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print("shot %s, %.1f m/s, links %d" % [s, made[0].vel.length(), play.cars.towing.links.size()])
		get_viewport().disable_3d = true
		if o.has("traffic"):
			play.town.traffic.remove(made[0].trip)
			made.clear()
		for r in made:
			play.cars.remove(r.id)
		for i in 5:
			await get_tree().physics_frame
	Game.close_world()
	get_tree().quit()


## One of the traffic that comes up the avenue with that. [it, its trailer]
func _drive_by(play: Node, o: Dictionary) -> Array:
	var ways: Object = play.town.traffic.ways
	for p in ways.lanes:
		var s: float = p.nearest(BY)
		if (p.at(s)[0] as Vector3).distance_to(BY) < 1.5 and s > 34.0:
			var t: Object = play.town.traffic._start(p, s - 34.0, 0.0, o.traffic)
			var r = play.cars.rows[t.id]
			play.town.hauls.gone(r)
			var b = play.town.hauls.hitch(r, t, o.trailer)
			if o.has("load"):
				if b.decked != 0:
					play.town.hauls.gone(b)
				play.town.hauls.carry(b, o.load)
			if o.has("freight") and not play.props.ties.any(r.id):
				play.town.hauls.fill(r)
			return [r, b]
	return []


## The truck and what it pulls, already tied together. [truck, ...]
func _line_up(cars: Object, o: Dictionary) -> Array:
	var truck = cars.add(o.by, 0, AT, 0.0)
	var made: Array = [truck]
	var hook := Pull.hook(Models.row(o.by).shape, 1.0)
	if o.has("bed"):
		var bike = cars.add(o.bed, 0, AT + Vector3(0, 0, 5.0), 0.0)
		made.append(bike)
		var l := Towing.Link.new()
		l.what = bike.id
		cars.towing._load(l, truck, bike)
		l.t = 1.0
		cars.towing.link(l)
	elif o.has("trailer"):
		var bed = cars.add(o.trailer, 0, AT + hook - Trailer.cup_of(Models.row(o.trailer)), 0.0)
		made.append(bed)
		_tie(cars, Towing.BALL, truck, bed)
		if o.has("load"):
			var shape: Dictionary = Models.row(o.trailer).shape
			var sick = cars.add(o.load, 2, bed.at + Vector3(0, 0, float(shape.back) + 3.5), 0.0)
			made.append(sick)
			var l := Towing.Link.new()
			l.what = sick.id
			cars.towing._load(l, bed, sick)
			l.t = float(o.get("t", 1.0))
			if o.has("t"):
				l.way = 0.0
			cars.towing.link(l)
	elif o.has("strap"):
		var own: Dictionary = Models.row(o.strap).shape
		var behind = cars.add(o.strap, 1, AT + Vector3(0, 0, hook.z - float(own.nose) + 3.5), 0.0)
		made.append(behind)
		_tie(cars, Towing.STRAP, truck, behind)
	return made


func _tie(cars: Object, kind: int, by: Object, what: Object) -> void:
	var l := Towing.Link.new()
	l.kind = kind
	l.by = by.id
	l.what = what.id
	cars.towing.link(l)
