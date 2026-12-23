extends Node
## The residents on their way through the day: build/shots/city_*.png.
##   godot --path . res://tools/shots/city.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const M := Residents.M
## name -> what to look for. eye and look: from them, right / up / towards where they face.
const SHOTS := {
	"city_noon": {"hour": 12.3, "find": "busy", "eye": Vector3(1.5, 2.1, 9.0), "look": Vector3(0, 1.1, -6)},
	"city_talk": {"hour": 13.5, "find": "talk", "eye": Vector3(1.2, 1.6, 3.4), "look": Vector3(0, 1.0, 0)},
	"city_smoke": {"hour": 10.5, "find": "smoke", "eye": Vector3(1.4, 1.6, 3.2), "look": Vector3(0, 1.15, 0)},
	"city_bench": {"hour": 14.0, "find": "bench", "eye": Vector3(1.8, 1.5, 3.0), "look": Vector3(0, 0.8, 0)},
	"city_cross": {"hour": 8.0, "find": "cross", "eye": Vector3(3.5, 1.8, 6.0), "look": Vector3(0, 0.9, 0)},
	"city_open": {"hour": 11.0, "find": "open", "eye": Vector3(0.7, 1.6, 2.6), "look": Vector3(0, 1.4, 0)},
	"city_closed": {"hour": 4.0, "find": "closed", "eye": Vector3(0.7, 1.6, 2.6), "look": Vector3(0, 1.4, 0)},
	"city_run": {"hour": 12.6, "find": "busy", "scare": true, "eye": Vector3(2.0, 2.2, 8.0), "look": Vector3(0, 1.0, -4)}}

var play: Node
var folk: Residents


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Dictionary = SHOTS[s]
		get_viewport().disable_3d = true
		if play != null:
			Game.to_menu()
			await _wait(0.2)
		Game.to_play("waterfront")
		Game.state.people.clear()
		Clock.game_s = 9.0 * Days.DAY + float(o.hour) * Days.H
		await get_tree().process_frame
		while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
			await get_tree().process_frame
		play = get_tree().current_scene
		play.players.read_input = func() -> Cmd: return Cmd.new()
		play.controls.first_person = false
		folk = play.residents
		var cam := Camera3D.new()
		cam.fov = 50
		play.world.add_child(cam)
		var me: Body = play.players.mine()
		await _wait(0.3)
		var spot := _where(String(o.find))
		if spot == Vector3.INF:
			print("%s: nobody" % s)
			continue
		me.put(spot + Vector3(0, 0.3, 0))
		me.process_mode = Node.PROCESS_MODE_DISABLED
		await _wait(0.6)
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		var who := {}
		for n in 3000:
			who = _pick(String(o.find), me.at())
			if not who.is_empty():
				break
			await get_tree().physics_frame
		if who.is_empty():
			print("%s: nobody came" % s)
			continue
		var at: Vector3 = who.at
		# Out of the picture ourselves, but near enough.
		me.put(at + Basis(Vector3.UP, float(who.yaw) + PI) * Vector3(0, 0, (o.eye as Vector3).z + 8.0) + Vector3.UP * 0.3)
		if o.has("scare"):
			folk.scare(at, 60.0)
			await _wait(1.6)
		else:
			await _wait(0.4)
		if who.has("life"):
			at = (who.life as Residents.Life).at
		get_viewport().disable_3d = false
		Engine.time_scale = 0.02
		var turn := Basis(Vector3.UP, float(who.yaw) + PI)
		for i in 4:
			var here: Vector3 = play.world.from_world(at.x, at.y, at.z)
			cam.look_at_from_position(here + turn * (o.eye as Vector3), here + turn * (o.look as Vector3))
			cam.make_current()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		Engine.time_scale = 1.0
		print("%s: %s, %d out" % [s, at.round(), folk.out.size()])
	Game.close_world()
	get_tree().quit()


## Somewhere it is likely.
func _where(find: String) -> Vector3:
	if find == "open" or find == "closed":
		for i in folk.walks.doors.size():
			if String(folk.walks.doors[i].use) == "cafe" and folk.open.has(i) == (find == "open"):
				return folk.walks.before(i, 3.0)
		return Vector3.INF
	var best := Vector3.INF
	var most := 0
	for l: Residents.Life in folk.out.values():
		var n := 0
		if find == "cross":
			for j in range(l.i + 1, l.over.size()):
				if l.mode == M.WALK and l.over[j] != null and l.pts[j].distance_to(l.at) < 40.0:
					n += 50
					break
		for f: Residents.Life in folk.out.values():
			n += int(f.at.distance_to(l.at) < 45.0)
		var act := l.plan[l.k].act
		if find == "talk" and act == Days.Act.MEET or find == "smoke" and act == Days.Act.FRONT and float(l.one.traits.restless) > 0.45 or find == "bench" and act == Days.Act.BENCH:
			n += 100
		if n > most:
			most = n
			best = l.at if act not in [Days.Act.MEET, Days.Act.FRONT, Days.Act.BENCH] else folk.days.spot(l.plan[l.k])
	if find == "talk":                 # it takes them minutes to get there, so two of them are there already
		var door := range(folk.walks.doors.size()).filter(func(i: int) -> bool: return folk.walks.doors[i].use == "cafe")[0] as int
		for n in 2:
			var s := Days.Step.new()
			s.act = Days.Act.MEET
			s.place = door
			s.with = 4 - n
			s.at = Clock.game_s
			s.until = s.at + 7200.0
			var l := folk.lives[3 + n]
			l.plan = [s, l.plan[-1]]
			l.k = 0
			l.mode = M.OUT
			folk._arrive(l)
		return folk.walks.before(door, 3.0)
	return best


func _pick(find: String, near: Vector3) -> Dictionary:
	if find == "open" or find == "closed":
		for i in folk.walks.doors.size():
			if folk.walks.before(i, 3.0).distance_to(near) < 1.0:
				return {"at": folk.walks.door(i), "yaw": float(folk.walks.doors[i].yaw) + PI}
	for l: Residents.Life in folk.out.values():
		if l.at.distance_to(near) > 75.0:
			continue
		var ok := false
		match find:
			"talk": ok = l.mode == M.OUT and l.gesture == Residents.TALK
			"smoke": ok = l.mode == M.OUT and l.gesture == Residents.SMOKE
			"bench": ok = l.mode == M.OUT and l.plan[l.k].act == Days.Act.BENCH
			"cross": ok = l.mode == M.WALK and l.i < l.over.size() and l.over[l.i] != null and l.clear and l.s > 2.0
			"busy": ok = l.mode == M.WALK and folk.out.values().filter(func(f: Residents.Life) -> bool: return f.at.distance_to(l.at) < 25.0).size() > 2
		if ok:
			return {"at": l.at, "yaw": l.yaw if find != "talk" else float(folk.walks.doors[l.plan[l.k].place].yaw) + PI, "life": l}
	return {}


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame
