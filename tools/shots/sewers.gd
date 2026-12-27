extends Node
## The storm drains under the avenues: build/shots/sewer_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/sewers.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Police := preload("res://src/police/police.gd")
const Sewers := preload("res://src/world/sewers.gd")
## name -> [m from the third manhole, or from the crossing after it if the seventh is true: the eye [x, y, z], what it looks at, is the weather wild, h of the day, are we on the ladder: how far up]
const SHOTS := {
	"sewer_tunnel": [Vector3(0.9, 1.6, 9.0), Vector3(-0.1, 1.0, -8.0), false, 14.0, -1.0, false],
	"sewer_lamp": [Vector3(-1.0, 1.5, 4.0), Vector3(1.4, 1.2, 0.0), false, 14.0, -1.0, false],
	"sewer_up": [Vector3(0.3, 0.7, 0.9), Vector3(1.25, 3.4, 0.0), false, 13.0, -1.0, false],
	"sewer_chamber": [Vector3(0.9, 1.6, 1.8), Vector3(-1.6, 1.0, -1.5), false, 14.0, -1.0, true],
	"sewer_bars": [Vector3(-0.9, 1.5, 0.9), Vector3(3.6, 1.0, -0.5), false, 14.0, -1.0, true],
	"sewer_flood": [Vector3(0.9, 1.5, 9.0), Vector3(-0.1, 0.4, -4.0), true, 14.0, -1.0, false],
	"sewer_street": [Vector3(-1.6, 5.1, 2.6), Vector3(1.0, 3.5, 0.0), false, 14.0, -1.0, false],
	"sewer_climb": [Vector3(-1.4, 5.0, 2.4), Vector3(1.0, 3.7, 0.0), false, 14.0, 3.0, false],
	"sewer_own": [Vector3.ZERO, Vector3.ZERO, false, 14.0, -1.0, false],
}

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var r: Dictionary = play.sewers.list[0]
	var cam := Camera3D.new()
	play.world.add_child(cam)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		get_viewport().disable_3d = true
		play.weather.hold(o[3])
		var at := Vector3(float(r.x), float(r.y), float(r.lids[2][0]) if not o[5] else float(r.stops[3][0]))
		var side := float(r.lids[2][1]) if not o[5] else 1.0
		var turn := func(p: Vector3) -> Vector3: return at + Vector3(p.x * side, p.y, p.z)
		cmd.move = Vector2.ZERO
		me.mode = Body.Mode.GROUND
		var deep: bool = (o[0] as Vector3).y < 3.0 and float(o[4]) < 0.0
		me.put(turn.call(Vector3(-1.1, 0.1 if deep else 3.6, 12.0 if s != "sewer_own" else 14.0)))
		await _until(func() -> bool: return Streamer.idle(), 20.0)
		Sewers.hold = 1.0 if o[2] else 0.4
		if float(o[4]) >= 0.0:
			me.put(turn.call(Vector3(0.6, 3.55, 0.0)))
			await _frames(10)
			cmd.buttons = Cmd.B.USE
			await _frames(6)
			cmd.buttons = 0
			await _frames(30)
			me.put(Vector3(me.at().x, float(r.y) + float(o[4]) - 0.6, me.at().z))
			print(me.mode, me.at())
		if s != "sewer_own":
			cam.global_position = play.world.from_world(turn.call(o[0]).x, turn.call(o[0]).y, turn.call(o[0]).z)
			var to: Vector3 = play.world.from_world(turn.call(o[1]).x, turn.call(o[1]).y, turn.call(o[1]).z)
			cam.look_at(to, Vector3.UP if absf((to - cam.global_position).normalized().y) < 0.95 else Vector3.BACK)
			cam.fov = 78.0
			cam.make_current()
		else:
			cam.current = false
			play.cam.make_current()
			play.controls.yaw = 0.0
			cmd.yaw = 0.0
			cmd.aim_yaw = 0.0
			cmd.move = Vector2(0, 1)
		await _frames(70)
		get_viewport().disable_3d = false
		await _frames(16)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print("  ", s, " ", me.at())
	if want.is_empty() or want.has("sewer_bed"):
		await _bed(me, cam)
	if want.is_empty() or want.has("sewer_hatch"):
		await _hatch(me, cam)
	if want.is_empty() or want.has("sewer_cops"):
		await _cops(me, cmd, r, cam)
	get_tree().quit()


## Two officers after us: one comes along the tunnel with a lamp, seen over our shoulder.
func _cops(me: Body, cmd: Cmd, r: Dictionary, cam: Camera3D) -> void:
	get_viewport().disable_3d = true
	Sewers.hold = 0.4
	var police: Police = play.police
	var foot := Sewers.foot(r, 4)
	me.put(foot + Vector3(0, Sewers.DEEP + 0.2, 0))
	await _until(func() -> bool: return Streamer.idle(), 20.0)
	var u: Police.Unit = null
	for x: Police.Unit in police.units:
		for n in (80 if x.row == null and x.force.n == 0 else 0):
			var p: Object = police._on_beat(x)
			if p != null and p.length > 30.0 and police._man(x, play.town.send_out("patrol", p, p.length * 0.5, 100.0)):
				break
		if x.row != null and x.force.n == 0:
			u = x
			break
	play.town.release(u.row)
	u.row.at = Vector3(float(r.x) - 3.0, float(r.street) + 0.4, foot.z - 14.0)
	u.row.q = Quaternion.IDENTITY
	police._assign(u, police._witness(u.force, "shoplifting", Police.Players.id_of(1), me, me.at(), 0, 1.0))
	police._get_out(u)
	police._doors(u)
	var o: Object = u.crew[0]
	(o.body as Body).put(foot + Vector3(0, 0.1, -16.0))
	me.put(foot + Vector3(0, 0.1, 12.0))
	cam.make_current()
	get_viewport().disable_3d = false
	for i in 900:
		cam.global_position = play.world.from_world(float(r.x) - 0.9, float(r.y) + 1.5, foot.z + 13.5)
		cam.look_at(play.world.from_world(float(r.x) + 0.3, float(r.y) + 1.1, foot.z))
		police._spot(u.case, Police.Players.id_of(1), me)
		if o.body.at().z > foot.z + 2.5 or o.body.at().z < foot.z - 20.0:
			break
		await get_tree().process_frame
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/sewer_cops.png")
	print("  sewer_cops ", o.body.at() - foot, " lit ", o.body.arms.lit, " ", o.body.arms.row().get("light"))


func _until(f: Callable, s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	await _frames(5)
	while not f.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


## Somebody at home, at night.
func _bed(me: Body, cam: Camera3D) -> void:
	get_viewport().disable_3d = true
	Sewers.hold = 0.3
	var s: Object = play.stands.all.filter(func(x: Object) -> bool: return x.row.has("below"))[0]
	me.put(s.at + Vector3(40.0, 4.0, 200.0 if s.at.z < 0.0 else -200.0))
	play.weather.hold(22.0)
	Clock.game_s = floorf(Clock.game_s / Days.DAY) * Days.DAY + 22.0 * Days.H
	await _until(func() -> bool: return s.who != 0, 30.0)
	me.put(s.at + s.out() * 1.6 + Vector3(0, 0.1, 9.0))
	await _until(func() -> bool: return Streamer.idle(), 20.0)
	for i in 3:
		var eye: Vector3 = s.at + s.out() * [2.7, 2.2, 0.9][i] + Vector3(0, [1.55, 1.3, 1.7][i], [1.5, -1.3, 0.2][i])
		var to: Vector3 = s.at + Vector3(0, [0.6, 0.6, 0.3][i], [0.1, 0.4, 0.9][i]) - s.out() * [0.0, 0.2, 0.6][i]
		cam.global_position = play.world.from_world(eye.x, eye.y, eye.z)
		cam.look_at(play.world.from_world(to.x, to.y, to.z))
		cam.fov = 75.0
		cam.make_current()
		await _frames(70 if i == 0 else 10)
		get_viewport().disable_3d = false
		await _frames(16)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/sewer_bed%d.png" % i)
		print("  sewer_bed%d %d" % [i, s.who])


## A door from the drain into a basement: shut, open, from the passage, from the basement.
func _hatch(me: Body, cam: Camera3D) -> void:
	get_viewport().disable_3d = true
	var r: Dictionary = play.sewers.list[0]
	var d: Dictionary = r.doors[0]
	var p: Object = play.vault.all.filter(func(x: Object) -> bool: return x.id == d.id)[0]
	var side := float(d.side)
	var wall := float(r.x) + side * Sewers.HALF
	var up: float = p.room.at.y - 2.85
	me.put(Vector3(float(r.x) - side * 1.2, float(r.y) + 0.1, float(d.z) - 14.0))
	await _until(func() -> bool: return Streamer.idle() and p.room.ready, 30.0)
	var turn := func() -> void:
		for i: int in p.room.doors:
			if play.doors.list[i].kind == "cellar_door" and p.room.spot_of(play.doors.list[i].at).z > 0.0:
				play.doors.picked(i)
				play.doors.use(i, Vector3(wall + side * 1.0, float(r.y), float(d.z)))
	var far := float(d.long)
	for s: Array in [[-2.5, 1.5, 3.2, 0.1, 1.2, 0.0, false], [-2.6, 1.6, 0.5, 3.0, 1.2, 0.0, true], [far - 1.0, up - float(r.y) + 1.6, 0.25, 0.0, 1.0, 0.0, true], [far + 3.0, up - float(r.y) + 1.6, 0.9, 1.0, 1.1, 0.0, true], [2.6, 1.6, 0.2, -1.6, 1.1, -0.5, true], [9.0, 2.2, 0.1, 6.5, 2.9, 0.0, true]]:
		var k: int = [-2.5, -2.6, far - 1.0, far + 3.0, 2.6, 9.0].find(s[0])
		cam.global_position = play.world.from_world(wall + side * float(s[0]), float(r.y) + float(s[1]), float(d.z) + float(s[2]))
		cam.look_at(play.world.from_world(wall + side * float(s[3]), float(r.y) + float(s[4]), float(d.z) + float(s[5])))
		cam.fov = 75.0
		cam.make_current()
		await _frames(40)
		if s[6]:
			turn.call()
		await _frames(30)
		get_viewport().disable_3d = false
		await _frames(16)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/sewer_hatch%d.png" % k)
		get_viewport().disable_3d = true
		print("  sewer_hatch%d" % k)
