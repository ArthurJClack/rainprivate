extends Node
## Someone on every kind of bike, standing, leaned over, on one wheel: build/shots/ride_*.png.
##   godot --path . res://tools/shots/riding.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Masks := preload("res://src/clothing/masks.gd")
const AT := Vector3(49.6, 13.4, 118.0)
## bike, throttle, steer, s, lean of the rider, camera turn, pitch, first person, helmet, way (0..1: stop halfway on)
const SHOTS := {
	"ride_sport": {"bike": "shrike6", "throttle": 0.6, "s": 2.6, "turn": 1.45, "pitch": -0.08, "helmet": "full_face"},
	"ride_turn": {"bike": "stray7", "throttle": 0.32, "steer": 0.55, "s": 3.2, "turn": 0.2, "pitch": -0.1, "helmet": "full_face_clear"},
	"ride_stop": {"bike": "longshore", "s": 0.6, "turn": 1.9, "pitch": -0.12, "helmet": "open_face"},
	"ride_wheelie": {"bike": "sidewinder", "throttle": 1.0, "reach": -1.0, "s": 1.5, "turn": 1.5, "pitch": -0.05, "helmet": "full_face"},
	"ride_scooter": {"bike": "gull150", "throttle": 0.6, "s": 2.2, "turn": 2.4, "pitch": -0.1},
	"ride_road": {"bike": "rainline", "throttle": 0.8, "s": 3.0, "turn": 1.5, "pitch": -0.08, "helmet": "bike_helmet"},
	"ride_trail": {"bike": "rootline", "throttle": 0.8, "s": 3.0, "turn": 2.2, "pitch": -0.1},
	"ride_kick": {"bike": "skim", "throttle": 0.7, "s": 2.4, "turn": 1.7, "pitch": -0.08},
	"ride_on": {"bike": "pier800", "way": 0.6, "turn": 1.0, "pitch": -0.1},
	"ride_eyes": {"bike": "stray7", "throttle": 0.4, "s": 2.4, "first": true, "pitch": -0.25, "steer": 0.2},
	"ride_cruiser": {"bike": "longshore", "throttle": 0.4, "s": 2.4, "first": true, "pitch": -0.25},
	"ride_cafe": {"bike": "pier800", "throttle": 0.4, "s": 2.4, "first": true, "pitch": -0.25},
	"ride_moped": {"bike": "teacup", "throttle": 0.4, "s": 2.4, "first": true, "pitch": -0.25},
	"ride_gull": {"bike": "gull150", "throttle": 0.4, "s": 2.4, "first": true, "pitch": -0.25},
	"ride_drops": {"bike": "rainline", "throttle": 0.8, "s": 2.4, "first": true, "pitch": -0.4}}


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
		me.put(AT + Vector3(-1.2, 0.1, 0.5))
		play.weather.hold(13.0)
		var id := Players.id_of(1)
		var w := Clothes.wear(id).duplicate()
		for slot: int in [Outfit.HEAD, Outfit.EYES, Outfit.FACE, Outfit.HELMET]:
			w[slot * 3] = 0
		if o.has("helmet"):
			Outfit.put(w, String(o.helmet))
		Clothes.sets[id] = w
		Masks.on[id] = Masks.HELMET if o.has("helmet") else 0
		play.people.crowd.redress(id)
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(0.8).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		var row = play.cars.add(o.bike, 0, AT, 0.0)
		me.put(AT + Vector3(-1.2, 0.1, 0.2))
		await get_tree().create_timer(0.6).timeout
		play.controls.first_person = o.get("first", false)
		play.controls.yaw = 0.0
		play.cars.read_drive = func(_c: Object) -> Dictionary:
			return {"steer": o.get("steer", 0.0), "throttle": o.get("throttle", 0.0), "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "reach": o.get("reach", 0.0), "keys": true}
		press[0] = Cmd.B.ENTER
		var until := float(o.get("way", 1.0))
		for i in 400:
			await get_tree().physics_frame
			if me.mode == 9 and me.way_t >= until or i > 5 and press[0] == 0:
				break
		press[0] = 0
		if o.has("way"):
			get_tree().paused = true
		else:
			var top := 0
			for i in int(float(o.get("s", 1.0)) * 60.0):
				await get_tree().physics_frame
				if OS.has_environment("SAY") and i % 6 == 0:
					print("SAY %s %d v %.1f lean %.0f pitch %.0f thr %.2f gear %d steer %.2f loads %s" % [s, i, row.vel.length(), rad_to_deg(row.car.lean), rad_to_deg(row.car.pitch), row.car.throttle_input, row.car.gear_now(), row.car.wheels[0].steer_angle, row.car.wheels.map(func(w): return int(w.load))])
				if row.car != null and row.car.manual() and row.car.throttle_input > 0.0 and (top == 0 and i > 20 or row.car.rpm() > row.car.drivetrain.redline * 0.75 and row.car.gear_now() == top and not o.has("reach")):
					top += 1
					play.cars.act("gear_up")
		play.controls.yaw = float(o.get("turn", 0.0))
		play.controls.pitch = float(o.get("pitch", 0.0))
		get_viewport().disable_3d = false
		if o.has("way"):
			play.process_mode = Node.PROCESS_MODE_ALWAYS
			play.cars.process_mode = Node.PROCESS_MODE_PAUSABLE
			play.players.process_mode = Node.PROCESS_MODE_PAUSABLE
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		var c = row.car
		print("shot %s, mode %d way %.2f, %.1f m/s, gear %d, lean %.0f pitch %.0f" % [s, me.mode, me.way_t, row.vel.length(), c.gear_now(), rad_to_deg(c.lean), rad_to_deg(c.pitch)])
		get_tree().paused = false
		get_viewport().disable_3d = true
		play.cars.remove(row.id)
		for i in 5:
			await get_tree().physics_frame
	Game.close_world()
	get_tree().quit()
