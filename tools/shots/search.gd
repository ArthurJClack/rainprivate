extends Node
## Officers looking through buildings (src/police/indoors.gd): build/shots/search_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/search.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Police := preload("res://src/police/police.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const InteriorView := preload("res://src/view/interior_view.gd")
const Plan := preload("res://src/interiors/plan.gd")

var play: Node
var me: Body
var cam: Camera3D
var want: PackedStringArray


func _ready() -> void:
	_go.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(f: Callable, s: float) -> bool:
	var end := Engine.get_physics_frames() + int(s * 60.0)
	while Engine.get_physics_frames() < end:
		if f.call():
			return true
		await get_tree().physics_frame
	return false


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 4.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.hud.visible = false
	me = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	want = OS.get_cmdline_user_args()
	cam = Camera3D.new()
	play.world.add_child(cam)
	var r: Rooms.Room = null
	for n: Rooms.Room in play.interiors.all:
		if r == null and not n.back.is_empty() and Plan.climb(n.of) > 0.0 and String(n.of.use) != "apartments":
			r = n
	var door := float(r.of.door)
	me.put(r.spot([door, 0.2, 14.0]))
	await _until(func() -> bool: return r.ready and Streamer.running() and play.police.rooms._map(r) != null, 20.0)
	play.police.amnesty()
	var u: Police.Unit = null
	for x: Police.Unit in play.police.units:
		for n in (80 if x.row == null and x.force.n == 0 else 0):
			var p: Object = play.police._on_beat(x)
			if p != null and p.length > 30.0 and play.police._man(x, play.town.send_out("patrol", p, p.length * 0.5, 100.0)):
				break
		if x.row != null and x.force.n == 0:
			u = x
			break
	play.town.release(u.row)
	u.row.at = r.spot([door + 7.0, 0.4, 7.0])
	u.row.q = Quaternion(Vector3.UP, r.yaw + PI * 0.5)
	play.police.alarm("break_in", r.at)
	var c: Object = u.force.book.cases[-1]
	c.den = r.id
	c.den_sure = true
	c.den_asked = true
	play.police._assign(u, c)
	play.police._get_out(u)
	play.police._doors(u)
	var a: Object = u.crew[0]
	var b: Object = u.crew[1]
	await _until(func() -> bool: return (a.body as Body).strike > 0.32, 25.0)
	await _shot("search_door", r.spot([door + 1.9, 1.5, 3.1]), a.body.at() + Vector3.UP * 1.1, 58.0)
	play.police._jail[Police.Players.id_of(1)] = 999.0       # nobody looks at us, and the upper floor is only drawn for somebody inside
	me.put(r.spot([float(r.back[0]), 0.1 + float(r.back[3]), float(r.back[2]) + 1.0]))
	await _until(func() -> bool: return a.room != null and r.spot_of(a.body.at()).z < -3.0 and r.spot_of(a.body.at()).z > -9.0 and a.body.velocity.length() > 1.0, 20.0)
	await _shot("search_in", _before(a, -1.9), _before(a, 6.0) - Vector3.UP * 0.5, 74.0)
	var back: Dictionary = play.police.rooms._rear(r)
	await _until(func() -> bool: return b.body.at().distance_to(back.out) < 2.6 and b.body.velocity.length() < 0.2, 40.0)
	await _frames(30)
	var out_: Vector3 = ((back.out as Vector3) - (back.in as Vector3)).normalized()
	await _shot("search_back", back.out + out_ * 4.4 + out_.cross(Vector3.UP) * 2.4 + Vector3.UP * 1.7, back.out + Vector3.UP * 1.1, 66.0)
	await _until(func() -> bool: return a.body.at().y > r.at.y + 1.4 and a.body.at().y < r.at.y + 2.6, 90.0)
	await _shot("search_stairs", _before(a, -1.9) + Vector3.UP * 0.2, _before(a, 4.0), 74.0)
	await _people(r, u)
	Game.quit(0)


## What people in there do: whoever stands at the counter is asked and points, and somebody opens their door.
func _people(r: Rooms.Room, u: Police.Unit) -> void:
	for o: Object in u.crew:
		play.police._take_away(o)
	for c: Object in play.police.cases():
		play.police._end(c, false)
	play.police._lose(u)
	var folk: Object = play.residents
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	await _frames(5)
	var l: Object = folk.lives[5]
	l.one.traits.brave = 0.4
	_send(l, r.door, Days.Act.WORK)
	var id := Police.Players.id_of(1)
	play.police._jail.clear()
	await _come(u, r, id)
	play.police._jail[id] = 999.0
	var up := 0.0
	for p: Vector3 in play.police.rooms._map(r).spots:
		up = maxf(up, p.y)
	(play.police.rooms.people.knows.get_or_add(l, {}) as Dictionary)[id] = [r.spot([door_of(r), up, -6.0]), Clock.tick_count]
	var a: Object = u.crew[0]
	await _until(func() -> bool: return l.gesture == 9, 40.0)
	await _frames(20)
	await _shot("search_hands", _by(l, 2.6, 1.3), l.at + Vector3.UP * 1.1, 70.0)
	await _until(func() -> bool: return l.gesture == 2, 40.0)
	await _frames(25)
	await _shot("search_points", _by(l, 2.6, 1.3), (l.at + a.body.at()) * 0.5 + Vector3.UP * 1.1, 72.0)
	for o: Object in u.crew:
		play.police._take_away(o)
	for c: Object in play.police.cases():
		play.police._end(c, false)
	play.police._lose(u)
	var h: Rooms.Room = null
	for n: Rooms.Room in play.interiors.all:
		if h == null and String(n.of.use) == "apartments" and n.at.distance_to(Vector3(-70, 5, 70)) < 260.0:
			h = n
	Clock.game_s = 9.0 * Days.DAY + 19.0 * Days.H
	me.put(h.spot([door_of(h), 0.2, 12.0]))
	await _until(func() -> bool: return h.ready and Streamer.running() and play.police.rooms._map(h) != null, 20.0)
	l.one.unit = 0
	for o: Object in folk.lives:
		if o.away == "" and not o.plan.is_empty() and o.plan[o.k].place == h.door:
			_send(o, folk.lives[9].one.home, Days.Act.HOME)
	_send(l, h.door, Days.Act.HOME)
	play.doors.turn_key(h.leaf, true)
	play.police._jail.clear()
	await _come(u, h, id)
	play.police._jail[id] = 999.0
	await _until(func() -> bool: return l.prowl == 2, 40.0)
	await _frames(16)
	await _shot("search_opens", h.spot([door_of(h) - 1.9, 1.6, -2.6]), h.spot([door_of(h) + 0.2, 1.15, -0.2]), 74.0)


static func door_of(r: Rooms.Room) -> float:
	return float(r.of.door)


## Two of them in front of that place, after somebody they saw go in.
func _come(u: Police.Unit, r: Rooms.Room, id: int) -> void:
	for n in 80:
		var p: Object = play.police._on_beat(u)
		if p != null and p.length > 30.0 and play.police._man(u, play.town.send_out("patrol", p, p.length * 0.5, 100.0)):
			break
	play.town.release(u.row)
	u.row.at = r.spot([door_of(r) + 7.0, 0.4, 7.0])
	u.row.q = Quaternion(Vector3.UP, r.yaw + PI * 0.5)
	var c: Object = play.police._witness(u.force, "robbery", id, me, r.at, 0, 1.0)
	play.police._assign(u, c)
	c.den = r.id
	c.den_sure = true
	c.last = r.at
	c.seen = -1.0
	play.police._get_out(u)
	play.police._doors(u)


func _by(l: Object, m: float, side: float) -> Vector3:
	var f := Vector3(-sin(l.yaw), 0.0, -cos(l.yaw))
	return l.at + f * m + f.cross(Vector3.UP) * side + Vector3.UP * 1.6


func _send(l: Object, door: int, act: int) -> void:
	var folk: Object = play.residents
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	l.pose = 0
	var s := Days.Step.new()
	s.act = act
	s.place = door
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	var then := Days.Step.new()
	then.act = Days.Act.HOME
	then.place = l.one.home
	then.at = s.until
	then.until = s.until + Days.DAY
	l.plan = [s, then] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)


## In front of them, a little to the side.
func _before(o: Object, m: float) -> Vector3:
	var f: Vector3 = o.body.forward()
	return o.body.at() + f * m + f.cross(Vector3.UP) * 0.5 + Vector3.UP * 1.45


func _shot(of: String, eye: Vector3, to: Vector3, fov: float) -> void:
	if not want.is_empty() and not want.has(of):
		return
	cam.global_position = play.world.from_world(eye.x, eye.y, eye.z)
	cam.look_at(play.world.from_world(to.x, to.y, to.z))
	cam.fov = fov
	cam.make_current()
	get_viewport().disable_3d = false
	for n: Node in play.world.get_children():
		if n is InteriorView:
			n._light()                 # which floors there are to be seen, from here
	get_tree().paused = true
	await _frames(14)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % of)
	print("  ", of)
	get_tree().paused = false
	get_viewport().disable_3d = true
