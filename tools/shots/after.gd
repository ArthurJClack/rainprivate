extends "res://tools/tests/lifecycle_test.gd"
## What comes after somebody is hurt, arrested or killed: build/shots/after_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/after.tscn -- [hurt medic grave vigil sign marks cuffs]

const Textures := preload("res://src/render/texture_sets.gd")

var cam := Camera3D.new()
var see := Vector3.ZERO
var from := Vector3.ZERO


func _ready() -> void:
	_shots.call_deferred()


func _process(_dt: float) -> void:
	if cam.is_inside_tree():
		cam.global_position = _here(from)
		cam.look_at(_here(see))
		cam.make_current()


func _here(at: Vector3) -> Vector3:
	return play.world.from_world(at.x, at.y, at.z)


func _shots() -> void:
	_start()
	Engine.max_fps = 30
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = 8.0 * DAY + 12.4 * H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	await _pause(1.0)
	play = get_tree().current_scene
	folk = play.residents
	minds = play.minds
	tempers = play.tempers
	tempers.spats = false
	life = play.lifecycle
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	for n: int in play.left.things.keys():
		if play.left.things[n].k == "memorial":
			play.left.drop(n)
	cam.fov = 48.0
	var want := OS.get_cmdline_user_args()
	for p: Array in [["marks", _s_marks], ["hurt", _s_hurt], ["cuffs", _s_cuffs], ["sign", _s_sign], ["grave", _s_grave]]:
		if want.is_empty() or want.has(p[0]):
			_fresh()
			await (p[1] as Callable).call()
	Game.close_world()
	get_tree().quit()


func _look(a: Vector3, at: Vector3) -> void:
	from = a
	see = at
	if not cam.is_inside_tree():
		add_child(cam)


func _load(at: Vector3) -> void:
	get_viewport().disable_3d = true
	me.put(at)
	var t0 := Time.get_ticks_msec()
	await _pause(0.5)
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame


func _shot(s: String) -> void:
	get_viewport().disable_3d = false
	for n in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/after_%s.png" % s)
	get_viewport().disable_3d = true
	print("shot after_", s)


## Door of a shop with some room in front of it, and out of it.
func _shop() -> Array:
	for i in folk.walks.doors.size():
		var use := String(folk.walks.doors[i].use)
		if use in ["cafe", "shop", "bar"] and folk.folk.staff.has(i) and String(folk.walks.doors[i].name) != "":
			var yaw := float(folk.walks.doors[i].yaw)
			return [i, folk.walks.door(i), Vector3(sin(yaw), 0, cos(yaw)), Vector3(cos(yaw), 0, -sin(yaw))]
	return []


func _s_marks() -> void:
	var d := _shop()
	await _load(d[1] + d[2] * 9.0)
	var all: Array = []
	for k in 4:
		var l := _stage(30 + k, d[1] + d[2] * 2.6 + d[3] * (k * 1.0 - 1.5), atan2(-(d[2] as Vector3).x, -(d[2] as Vector3).z), {"brave": 0.4, "calm": 0.8})
		life._mark(l, [Lifecycle.Mark.CAST_L, Lifecycle.Mark.CAST_R | Lifecycle.Mark.HEAD, Lifecycle.Mark.HEAD, Lifecycle.Mark.CAST_L][k])
		l.gesture = Residents.MOURN if k == 2 else 0
		l.held = 99.0
		all.append(l)
	await _pause(1.0)
	_look(d[1] + d[2] * 6.6 + Vector3.UP * 1.7, d[1] + d[2] * 2.6 + Vector3.UP * 1.1)
	await _shot("marks")


func _s_hurt() -> void:
	var d := _shop()
	await _load(d[1] + d[2] * 9.0 + d[3] * 6.0)
	play.town.set_busy(0.3)
	var l := _stage(30, d[1] + d[2] * 2.4 + d[3] * 1.5, atan2(-(d[2] as Vector3).x, -(d[2] as Vector3).z), {"brave": 0.2, "calm": 0.8})
	life._hurt[l.one.id] = {"least": 40.0, "zones": {"leg_l": 30.0}}
	life._calmed(l)
	await _pause(1.5)
	_look(l.at + d[2] * 3.6 + d[3] * 1.4 + Vector3.UP * 1.5, l.at + Vector3.UP * 0.6)
	await _shot("hurt")
	await _until(func() -> bool: return life.patients.has(l) and life.patients[l].job != null and life.patients[l].job.state == 2, 120.0)
	if not life.patients.has(l) or life.patients[l].job == null:
		return
	var j: RefCounted = life.patients[l].job
	await _until(func() -> bool: return j.worker != null and j.worker.body.at().distance_to(l.at) < 1.6, 20.0)
	await _pause(1.5)
	var side: Vector3 = (j.truck.at - l.at) * Vector3(1, 0, 1)
	var right := side.normalized().cross(Vector3.UP)
	right *= signf(right.dot(d[2])) if absf(right.dot(d[2])) > 0.3 else 1.0
	_look(l.at + d[2] * 3.4 + right * 1.6 + Vector3.UP * 1.7, l.at + side.normalized() * 0.4 + Vector3.UP * 0.7)
	await _shot("medic")
	await _until(func() -> bool: return l.mode == M.BODY, 20.0)
	await _pause(1.6)
	_look(j.truck.xf() * Vector3(4.6, 0.9, 7.0), j.truck.xf() * Vector3(0, 0.3, 1.6))
	await _shot("ride")
	play.town.set_busy(1.0)


func _s_cuffs() -> void:
	var d := _shop()
	await _load(d[1] + d[2] * 9.0)
	var l := _stage(31, d[1] + d[2] * 2.6, atan2(-(d[2] as Vector3).x, -(d[2] as Vector3).z), {"brave": 0.9, "calm": 0.5})
	l.held = 60.0
	l.gesture = Residents.HANDS
	_look(d[1] + d[2] * 6.0 + d[3] * 1.0 + Vector3.UP * 1.6, d[1] + d[2] * 2.6 + Vector3.UP * 1.1)
	await _pause(1.0)
	await _shot("cuffs")


func _s_sign() -> void:
	var d := _shop()
	await _load(d[1] + d[2] * 6.0 + d[3] * 3.0)
	life.hiring[d[0]] = true
	play.shop_signs._wait = 0.0
	_look(folk.walks.before(d[0], 1.7) + d[3] * 0.4 + Vector3.UP * 1.5, folk.walks.before(d[0], 0.1) + Vector3.UP * 1.35)
	await _pause(1.0)
	await _shot("sign")
	life.hiring.erase(d[0])


func _s_grave() -> void:
	var d := _shop()
	await _load(d[1] + d[2] * 10.0 + d[3] * 6.0)
	var w := life._wall(d[1] + d[2] * 1.0 + d[3] * 0.6)
	var n: int = play.left.put("memorial", w[0], float(w[1]), {"names": [folk.lives[12].one.name], "id": folk.lives[12].one.id, "lit": 7})
	Clock.game_s = Clock.day() * DAY + 18.8 * H
	await _pause(1.0)
	var out := Basis(Vector3.UP, float(w[1])) * Vector3.BACK
	var side := Basis(Vector3.UP, float(w[1])) * Vector3.RIGHT
	_look((w[0] as Vector3) + out * 1.9 + side * 0.5 + Vector3.UP * 0.95, (w[0] as Vector3) + Vector3.UP * 0.18)
	await _shot("grave")
	for k in 5:
		var a := (k - 2) * 0.55
		var at: Vector3 = (w[0] as Vector3) + out * cos(a) * 1.5 + side * sin(a) * 1.5
		var l := _stage(40 + k, at, atan2(at.x - (w[0] as Vector3).x, at.z - (w[0] as Vector3).z), {"brave": 0.4, "calm": 0.8})
		l.held = 99.0
		l.gaze = w[0]
		l.gesture = Residents.MOURN
	await _pause(1.0)
	_look((w[0] as Vector3) + out * 4.2 + side * 3.0 + Vector3.UP * 1.8, (w[0] as Vector3) + out * 0.6 + Vector3.UP * 0.7)
	await _shot("vigil")
	play.left.drop(n)
