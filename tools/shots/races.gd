extends "res://tools/shots/rules.gd"
## Street races: build/shots/races_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/races.tscn -- [line lights race corner end map phone]

const Races := preload("res://src/races/races.gd")
const Course := preload("res://src/races/course.gd")
const ID := "front"

var races: Races
var c: Course
var r: Cars.Row


func _pictures() -> Array:
	races = play.races
	c = (races.meets[ID] as Races.Meet).course
	return [["line", _s_line], ["lights", _s_lights], ["race", _s_race], ["corner", _s_corner], ["map", _s_map], ["phone", _s_phone], ["end", _s_end]]


func _keep(s: String) -> void:
	RenderingServer.render_loop_enabled = true      # off while it waits: there may be no graphics card
	get_viewport().disable_3d = false
	for n in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/races_%s.png" % s)
	get_viewport().disable_3d = true
	RenderingServer.render_loop_enabled = false
	print("races_%s" % s)


func _own_view() -> void:
	if cam.is_inside_tree():
		remove_child(cam)
	play.cam.make_current()
	play.players.read_input = play.controls.command
	_behind()


## Down the road, like while driving.
func _behind() -> void:
	if r != null:
		play.controls.yaw = r.q.get_euler().y
		play.controls.pitch = -0.08


func _at_line() -> void:
	if r != null:
		return
	Clock.game_s = floorf(Clock.game_s / 86400.0) * 86400.0 + float(OS.get_environment("HOUR") if OS.get_environment("HOUR") != "" else "21.3") * 3600.0
	await _set_up(c.at(40.0) + c.dir(40.0).cross(Vector3.UP) * -8.0)
	races.fill(ID)
	Wallet.change(1, 5000, &"test")
	var d := c.dir(39.0)
	r = play.cars.add("raijin", 2, c.at(39.0) + d.cross(Vector3.UP) * -1.2, atan2(-d.x, -d.z))
	r.used = Clock.game_s
	RenderingServer.render_loop_enabled = false
	me._get_in(r.id, 0)
	await _when(func() -> bool: return me.way_t >= 1.0 and play.cars.mine() == r, 8.0)
	r.car.light_mode = 1
	_own_view()
	await _wait(2.0)


func _s_line() -> void:
	await _at_line()
	await _keep("line")
	var d := c.dir(46.0)
	_look(c.at(58.0) + d.cross(Vector3.UP) * -4.5 + Vector3.UP * 2.2, c.at(36.0) + Vector3.UP * 0.6)
	await _keep("line_front")
	_own_view()


func _s_lights() -> void:
	await _at_line()
	races.ask(ID, "pot")
	await _wait(2.0)
	await _keep("wait")
	await _when(func() -> bool: return races.until() < 1.6, 12.0)
	await _keep("lights")


func _start() -> void:
	await _at_line()
	if not races.racing():
		races.ask(ID, "pot")
		await _when(func() -> bool: return races.racing(), 14.0)


## n: the next gate, back: m before it.
func _put(n: int, back: float) -> void:
	var s := c.gate(n).s - back
	for o in (races.meets[ID] as Races.Meet).ones:
		if o.peer == 1:
			o.gate = n
			o.last = c.at(s)
	play.cars.put(r, c.at(s) + Vector3.UP * 0.5, Basis.looking_at(c.dir(s)).get_rotation_quaternion())
	_behind()
	await _wait(0.6)


func _s_race() -> void:
	await _start()
	await _wait(6.0)
	await _put(0, 120.0)
	r.car.linear_velocity = c.dir(c.gate(0).s - 110.0) * 22.0
	await _wait(0.5)
	await _keep("race")


func _s_corner() -> void:
	await _start()
	await _put(1, 34.0)
	await _keep("corner")
	await _put(2, 60.0)
	await _keep("next")


func _s_map() -> void:
	await _start()
	var at := me.at()
	play.hud.big.open(Vector2(at.x, at.z))
	await _wait(0.6)
	await _keep("map")
	play.hud.big.shut()


func _s_phone() -> void:
	await _at_line()
	play.hud.phone.take()
	var shell = play.hud.phone.shell
	for x: Array in [["home", null], ["race", ID]]:
		shell.open("lineup", x[0], x[1])
		await _wait(1.2)
		await _keep("phone_" + x[0])


func _s_end() -> void:
	await _start()
	await _put(c.count() - 1, 40.0)
	await _keep("finish")
	r.car.linear_velocity = c.dir(c.gates[-1].s - 5.0) * 25.0
	await _when(func() -> bool: return not races.racing(), 6.0)
	await _wait(0.4)
	await _keep("end")
