extends "res://tools/shots/chases.gd"
## Falling, frame by frame: godot --path . --fixed-fps 60 res://tools/shots/tumble.tscn [-- name ...]. Each is a sheet of
## eight moments, build/shots/tumble_<name>.png.

const Jostle := preload("res://src/actors/jostle.gd")
const SETS := ["hood", "roof", "shove", "tackle", "crate", "shot", "drop", "glass", "drag", "limp", "trunk", "view", "up", "cling", "splat", "crawl", "fists", "guard", "belt", "among", "hurt", "stir", "heave", "boot", "roll", "bar"]
const HALF := Vector2i(640, 360)

var cam := Camera3D.new()
var eye := Vector3.ZERO            # from who it watches
var who: Body = null
var n := OS.get_process_id() % 100000      # the dead of the last run still lie there


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().disable_3d = true
	var want := OS.get_cmdline_user_args()
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	police = play.police
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	play.town.set_busy(0.0)
	me.put(AT + Vector3(-9, 0.2, 0))
	await _load()
	play.world.add_child(cam)
	cam.fov = 42.0
	process_priority = 100
	for r: Cars.Row in play.cars.rows.values():
		if r.at.distance_to(AT) < 60.0:
			play.cars.remove(r.id)
	for b: int in play.left.things.keys():       # the dead of the last run
		if play.left.things[b].k == "body":
			play.left.drop(b)
	for s: String in SETS:
		if want.is_empty() or want.has(s):
			await call("_" + s)
	Game.close_world()
	get_tree().quit()


func _process(_d: float) -> void:
	if who != null and is_instance_valid(who):
		cam.make_current()
		cam.position = who.get_global_transform_interpolated().origin + eye
		cam.look_at(who.get_global_transform_interpolated().origin + Vector3.UP * 0.6)


func _someone(at: Vector3, yaw: float) -> int:
	n += 1
	var id := (Players.Ids.Kind.PERSON << Players.Ids.SHIFT) | (0x800000 + 5000 + n)
	play.strays.lend(id, at, yaw, Vector3.ZERO, at + Vector3(0, 0, 40))
	play.strays.lead(id, func(_b: Body) -> Cmd: return Cmd.new(), Callable())
	return id


## moments: steps after now.
func _sheet(name_: String, moments: Array) -> void:
	var sheet := Image.create(HALF.x * 4, HALF.y * 2, false, Image.FORMAT_RGB8)
	var k := 0
	for f in range(int(moments[-1]) + 1):
		get_viewport().disable_3d = f < int(moments[k]) - 1      # only what is kept is drawn
		await get_tree().process_frame
		if f == int(moments[k]):
			await RenderingServer.frame_post_draw
			var i := get_viewport().get_texture().get_image()
			i.convert(Image.FORMAT_RGB8)
			i.resize(HALF.x, HALF.y)
			sheet.blit_rect(i, Rect2i(Vector2i.ZERO, HALF), Vector2i(HALF.x * (k % 4), HALF.y * (k / 4)))
			k += 1
	get_viewport().disable_3d = true
	sheet.save_png("res://build/shots/tumble_%s.png" % name_)
	print("shot ", name_)


func _steps(k: int) -> void:
	for i in k:
		await get_tree().physics_frame


func _by_car(model: String, v: float, name_: String, moments: Array) -> void:
	var id := _someone(AT + Vector3(0.2, 0.1, -3), 1.2)
	who = play.players.strays[id]
	eye = Vector3(5.6, 1.5, 1.0)
	var r: Cars.Row = play.cars.add(model, 1, AT + Vector3(0, 0.45, 9), 0.0)
	r.keep = true
	await _steps(30)
	r.car.wake()
	r.car.drivetrain.gear = 0
	r.car.linear_velocity = Vector3(0, 0, -v)
	await _sheet(name_, moments)
	play.cars.remove(r.id)
	await _steps(5)


func _hood() -> void:
	await _by_car("plover", 11.0, "hood", [44, 52, 58, 64, 72, 84, 110, 150])


func _roof() -> void:
	await _by_car("kite", 22.0, "roof", [22, 26, 30, 34, 40, 48, 60, 100])


func _shove() -> void:
	var id := _someone(AT, 0.0)
	who = play.players.strays[id]
	eye = Vector3(3.6, 1.0, 0.6)
	await _steps(30)
	play.combat.stagger(id, Vector3(0, 0, 3.6), 0.6)
	await _sheet("shove", [2, 7, 12, 18, 24, 32, 42, 60])


func _pair() -> Array:
	var id := _someone(AT, PI)
	var by := _someone(AT + Vector3(0, 0, 0.85), 0.0)
	who = play.players.strays[id]
	eye = Vector3(3.9, 1.5, 0.5)
	await _steps(30)
	return [id, by]


## The hook, and what it does to somebody who has had enough.
func _fists() -> void:
	var p: Array = await _pair()
	var row: Dictionary = play.combat.Guns.row("fists")
	for i in 2:
		play.combat._swing(p[1], play.players.strays[p[1]], row, Clock.tick_count, false)
		await _steps(26)
	(play.players.strays[p[0]] as Body).put(AT)
	await _steps(4)
	play.combat.wounds[p[0]].health = 30.0
	play.combat._swing(p[1], play.players.strays[p[1]], row, Clock.tick_count, false)
	await _sheet("fists", [2, 7, 12, 18, 26, 36, 60, 140])


func _guard() -> void:
	var p: Array = await _pair()
	play.strays.lead(p[0], func(b: Body) -> Cmd:
		var c := Cmd.new()
		c.yaw = b.yaw
		c.buttons = Cmd.B.AIM
		return c, Callable())
	await _steps(20)
	play.combat._swing(p[1], play.players.strays[p[1]], play.combat.Guns.row("fists"), Clock.tick_count, false)
	await _sheet("guard", [0, 4, 8, 12, 16, 22, 30, 50])


## Into the back of a truck with the belt on.
func _belt() -> void:
	var r: Cars.Row = play.cars.add("plover", 2, AT + Vector3(0, 0.45, 9), 0.0)
	r.keep = true
	var wall: Cars.Row = play.cars.add("packmule", 1, AT + Vector3(0, 0.6, -4), PI * 0.5)
	wall.keep = true
	await _steps(30)
	me.put(r.at + Vector3(-1.6, 0.0, 0.0))
	await _steps(5)
	me._get_in(r.id, 0, 1.0)
	await _steps(20)
	for q: Object in play.people.shown.values():
		q.set(&"_sat", 9.0)
	who = me
	eye = Vector3(-1.5, 0.75, -1.3)
	(play.fleet.near[r.id] as Node3D).visible = false        # nobody could see it through the glass
	play.hud.visible = false
	r.car.wake()
	r.car.linear_velocity = Vector3(0, 0, -12.0)
	for i in 120:
		await _steps(1)
		var was := r.vel
		await _steps(1)
		if (r.vel - was).length() > 1.5 and i > 5:
			break
	await _sheet("belt", [0, 3, 6, 9, 14, 20, 30, 60])
	play.hud.visible = true
	play.cars.remove(r.id)
	play.cars.remove(wall.id)


## Down between what stands about there.
func _among() -> void:
	var near: Array = play.props.about(AT, 60.0)
	var k := 0
	for i: int in near:
		if k < 5 and float(play.props.row_of(i).mass) < 20.0 and float(play.props.row_of(i).hold) <= 0.0:
			play.props.lay(i, AT + Vector3(sin(k * 1.26) * 0.75, 0.05, cos(k * 1.26) * 0.75), k * 0.7)
			k += 1
	print("among ", k)
	var id := _someone(AT, 0.4)
	who = play.players.strays[id]
	eye = Vector3(2.8, 1.7, 1.0)
	await _steps(40)
	play.combat.knock(id, Vector3(0, 0.6, 2.6), 1.0)
	await _sheet("among", [1, 10, 18, 24, 28, 34, 44, 80])


## Hit on the head, and on their feet again.
func _hurt() -> void:
	var id := _someone(AT, PI * 0.5)
	who = play.players.strays[id]
	eye = Vector3(2.4, 1.5, 0.8)
	await _steps(30)
	(play.people.shown[id] as Object).call(&"flinch", Vector3(-1, 0, 0), 0.6, 0)
	play.strays.lead(id, func(b: Body) -> Cmd:
		var c := Cmd.new()
		c.yaw = b.yaw
		c.move = Vector2(0, 0.35)
		return c, Callable())
	await _sheet("hurt", [2, 8, 30, 60, 90, 120, 150, 180])


## Four who lie there, and what they do about it.
func _stir() -> void:
	var id := _someone(AT, 0.4)
	who = play.players.strays[id]
	eye = Vector3(2.0, 1.6, 1.2)
	await _steps(30)
	play.combat.strike(id, 2, who.at() + Vector3.UP * 1.0, 30.0, 0)
	play.combat.knock(id, Vector3(0, 0.4, 2.0), 1.0)
	who.stun = 60.0
	await _sheet("stir", [60, 200, 400, 520, 600, 700, 820, 900])


func _heave() -> void:
	var p: Array = await _pair()
	eye = Vector3(4.2, 1.5, -0.8)
	play.combat.heave(p[1], p[0], Vector3(0, 0, -1))
	await _sheet("heave", [2, 6, 11, 17, 24, 32, 44, 70])


func _boot() -> void:
	var p: Array = await _pair()
	eye = Vector3(3.0, 1.1, -0.4)
	play.combat.knock(p[0], Vector3(0, 0.3, -0.6), 1.0)
	for i in 70:
		await get_tree().process_frame
	var b: Body = play.strays.players.strays[p[1]]
	b.arms.cool = 0.0
	play.combat._swing(p[1], b, play.combat.Guns.row("fists"), Clock.tick_count + Clock.alpha(), false)
	await _sheet("boot", [1, 6, 11, 14, 17, 22, 30, 50])


## Clothes on fire: a few beats, then over and over.
func _roll() -> void:
	var id := _someone(AT, PI)
	who = play.players.strays[id]
	eye = Vector3(3.0, 1.6, 0.6)
	await _steps(20)
	play.liquids.alight[id] = 200
	play.liquids.torches = [id]
	await _steps(12)
	play.strays.lead(id, func(b: Body) -> Cmd: return Cmd.new(), Callable())
	await _sheet("roll", [2, 8, 60, 90, 110, 130, 150, 170])


## The pry bar, from over the shoulder.
func _bar() -> void:
	var p: Array = await _pair()
	eye = Vector3(3.2, 1.5, 0.4)
	var b: Body = play.players.strays[p[1]]
	b.arms.carried[5] = {"gun": "pry_bar", "mag": 0, "spare": 0}
	play.strays.lead(p[1], func(_b: Body) -> Cmd:
		var c := Cmd.new()
		c.slot = 5
		return c, Callable())
	await _steps(30)
	play.combat._swing(p[1], b, play.combat.Guns.row("pry_bar"), Clock.tick_count, false)
	await _sheet("bar", [1, 5, 9, 13, 17, 22, 28, 40])


func _tackle() -> void:
	var id := _someone(AT + Vector3(0, 0, -3), PI)
	who = play.players.strays[id]
	eye = Vector3(5.0, 1.2, 1.5)
	me.put(AT + Vector3(0, 0.1, 6))
	cmd = Cmd.new()
	await _steps(30)
	cmd.move = Vector2(0, 1)
	cmd.buttons = Cmd.B.SPRINT
	for i in 200:
		await _steps(1)
		if me.at().z < AT.z - 0.4:
			cmd.buttons |= Cmd.B.JUMP
		if not (play.get_node("Jostle").hits as Dictionary).is_empty():
			break
	cmd = Cmd.new()
	await _sheet("tackle", [1, 6, 12, 18, 26, 36, 50, 80])
	me.put(AT + Vector3(-9, 0.2, 0))


func _crate() -> void:
	var id := _someone(AT, 0.4)
	who = play.players.strays[id]
	eye = Vector3(4.2, 1.2, 1.0)
	await _steps(30)
	play.combat.strike(id, 0, who.at() + Vector3.UP * 1.6, 30.0, 0)
	play.combat.knock(id, Vector3(0, 0.9, 3.2), 0.6)
	await _sheet("crate", [2, 8, 14, 20, 28, 38, 60, 90])


func _shot() -> void:
	var id := _someone(AT, 0.0)
	who = play.players.strays[id]
	eye = Vector3(3.6, 1.6, -1.6)
	await _steps(30)
	play.guns._from[1] = AT + Vector3(0, 1.4, -10)
	play.combat.strike(id, 2, who.at() + Vector3.UP * 1.05, 120.0, 1)
	await _sheet("shot", [2, 10, 18, 26, 36, 60, 100, 170])


func _drop() -> void:
	var id := _someone(AT + Vector3(0, 7.0, 0), 0.0)
	who = play.players.strays[id]
	eye = Vector3(6.5, 0.8, 1.0)
	play.combat.knock(id, Vector3(0, 0.5, -2.5), 1.0)
	await _sheet("drop", [4, 14, 22, 30, 38, 46, 56, 90])


func _glass() -> void:
	var r: Cars.Row = play.cars.add("plover", 2, AT + Vector3(0, 0.45, 12), 0.0)
	r.keep = true
	var wall: Cars.Row = play.cars.add("packmule", 1, AT + Vector3(0, 0.6, -4), PI * 0.5)
	wall.keep = true
	await _steps(30)
	me.put(r.at + Vector3(-1.6, 0.0, 0.0))
	await _steps(5)
	me._get_in(r.id, 0, 1.0)
	await _steps(5)
	who = me
	eye = Vector3(1.5, 2.6, 6.5)
	r.car.wake()
	r.car.linear_velocity = Vector3(0, 0, -27.0)
	for i in 120:
		await _steps(1)
		if me.mode == Body.Mode.DOWN:
			break
	await _sheet("glass", [1, 5, 10, 16, 24, 34, 50, 80])
	play.cars.remove(r.id)
	play.cars.remove(wall.id)
	me.rise()
	me.put(AT + Vector3(-9, 0.2, 0))
	await _steps(5)


func _drag() -> void:
	var id := _someone(AT + Vector3(0, 0, -2), 0.0)
	var b: Body = play.players.strays[id]
	await _steps(20)
	play.combat.strike(id, 1, b.at() + Vector3.UP * 1.3, 200.0, 0)
	await _steps(70)
	me.put(b.at() + Vector3(0, 0.1, 1.0))
	me.yaw = 0.0
	await _steps(10)
	who = me
	eye = Vector3(3.6, 1.1, 0.4)
	cmd = Cmd.new()
	cmd.buttons = Cmd.B.USE
	await _steps(3)
	cmd.buttons = 0
	print("drags ", me.drags, " ", me.prompt())
	cmd.move = Vector2(0, -1)
	await _sheet("drag", [6, 14, 26, 40, 60, 80, 110, 140])
	cmd = Cmd.new()
	me.drags = 0
	me.put(AT + Vector3(-9, 0.2, 0))


func _limp() -> void:
	var id := _someone(AT + Vector3(0, 0, 3), 0.0)
	who = play.players.strays[id]
	eye = Vector3(3.4, 1.1, -0.8)
	await _steps(20)
	play.guns._from[1] = AT + Vector3(0, 1.4, -10)
	play.combat.strike(id, 6, who.at() + Vector3.UP * 0.5, 22.0, 1)
	play.strays.lead(id, func(_b: Body) -> Cmd:
		var c := Cmd.new()
		c.move = Vector2(0, 1)
		c.buttons = Cmd.B.WALK
		return c, Callable())
	await _sheet("limp", [130, 142, 154, 166, 178, 190, 202, 214])


func _trunk() -> void:
	var r: Cars.Row = play.cars.add("plover", 1, AT + Vector3(0, 0.45, 4.4), PI)
	r.keep = true
	var id := _someone(AT + Vector3(0, 0, -2), 0.0)
	var b: Body = play.players.strays[id]
	await _steps(20)
	play.combat.strike(id, 1, b.at() + Vector3.UP * 1.3, 200.0, 0)
	await _steps(70)
	me.put(b.at() + Vector3(0, 0.1, 1.0))
	me.yaw = 0.0
	await _steps(10)
	who = me
	eye = Vector3(4.6, 1.7, -0.6)
	cmd = Cmd.new()
	cmd.buttons = Cmd.B.USE
	await _steps(3)
	cmd.buttons = 0
	cmd.move = Vector2(0, -1)
	for i in 400:
		await _steps(1)
		if me.prompt() == "PUT THEM IN":
			break
	await _steps(16)
	cmd.move = Vector2.ZERO
	get_tree().create_timer(0.5).timeout.connect(func() -> void: cmd.buttons = Cmd.B.USE)
	get_tree().create_timer(0.7).timeout.connect(func() -> void: cmd.buttons = 0)
	get_tree().create_timer(1.8).timeout.connect(func() -> void: cmd.buttons = Cmd.B.USE)
	get_tree().create_timer(2.0).timeout.connect(func() -> void: cmd.buttons = 0)
	await _sheet("trunk", [4, 24, 34, 50, 90, 112, 122, 150])
	cmd = Cmd.new()
	me.drags = 0
	play.cars.remove(r.id)
	me.put(AT + Vector3(-9, 0.2, 0))


## What whoever is hit sees of it.
func _view() -> void:
	who = null
	(play.cam as Camera3D).make_current()
	play.combat.wounds[Players.id_of(1)].mend()
	me.rise()
	me.put(AT + Vector3(0.2, 0.1, -3))
	me.yaw = 1.2
	play.controls.yaw = 0.9
	play.controls.pitch = -0.12
	var r: Cars.Row = play.cars.add("plover", 1, AT + Vector3(0, 0.45, 9), 0.0)
	r.keep = true
	await _steps(30)
	r.car.wake()
	r.car.linear_velocity = Vector3(0, 0, -12.0)
	await _sheet("view", [40, 52, 58, 66, 76, 90, 120, 190])
	play.cars.remove(r.id)
	me.rise()
	me.put(AT + Vector3(-9, 0.2, 0))


func _up() -> void:
	var id := _someone(AT, 0.0)
	who = play.players.strays[id]
	eye = Vector3(3.0, 1.0, 0.4)
	await _steps(20)
	play.guns._from[1] = AT + Vector3(0, 1.4, -10)
	play.combat.strike(id, 2, who.at() + Vector3.UP * 1.05, 75.0, 1)
	await _steps(5)
	for i in 400:
		if who.mode == Body.Mode.RISE:
			break
		await _steps(1)
	await _sheet("up", [2, 18, 34, 50, 70, 90, 110, 130])


## On the roof of a car that weaves, holding on.
func _cling() -> void:
	who = null
	(play.cam as Camera3D).make_current()
	play.combat.wounds[Players.id_of(1)].mend()
	me.rise()
	me.stamina = 1.0
	var r: Cars.Row = play.cars.add("plover", 1, AT + Vector3(0, 0.45, 9), 0.0)
	r.keep = true
	me.put(AT + Vector3(3, 0.1, 9))
	await _steps(30)
	r.car.wake()
	r.car.drivetrain.gear = 0
	r.car.linear_velocity = Vector3(0, 0, -10.0)
	me.put(r.at + Vector3(0, 1.9, 0.3))
	me.velocity = Vector3(0, 0, -10.0)
	me.mode = Body.Mode.AIR
	cmd.buttons = preload("res://src/actors/cmd.gd").B.USE
	play.controls.yaw = 0.7
	play.controls.pitch = -0.2
	var go := func() -> void:
		if r.car != null:
			r.car.linear_velocity = Vector3(2.5 * sin(Engine.get_physics_frames() * 0.045), r.car.linear_velocity.y, -10.0)
	get_tree().physics_frame.connect(go)
	await _sheet("cling", [6, 16, 28, 40, 60, 80, 110, 150])
	get_tree().physics_frame.disconnect(go)
	cmd.buttons = 0
	play.cars.remove(r.id)
	me.rise()
	me.put(AT + Vector3(-9, 0.2, 0))


## From a roof onto a parked car.
func _splat() -> void:
	var r: Cars.Row = play.cars.add("plover", 1, AT + Vector3(0, 0.45, 0), 0.3)
	r.keep = true
	await _steps(30)
	var id := _someone(AT + Vector3(0, 6.5, 0.2), 0.0)
	who = play.players.strays[id]
	who.fall(Vector3(0.3, 0, 0.3), 1.5)
	eye = Vector3(4.6, 1.6, -2.4)
	await _sheet("splat", [20, 40, 50, 56, 62, 76, 110, 200])
	play.cars.remove(r.id)


func _crawl() -> void:
	n += 1
	var id: int = play.residents.folk.all[23].id
	who = play.strays.lend(id, AT, 0.4, Vector3.ZERO, AT + Vector3(0, 0, 6))
	eye = Vector3(3.0, 1.0, 0.4)
	await _steps(20)
	play.guns._from[1] = AT + Vector3(0, 1.4, 10)
	play.combat.strike(id, 2, who.at() + Vector3.UP * 1.05, 78.0, 1)
	await _sheet("crawl", [20, 90, 130, 160, 190, 240, 300, 360])
	who = null
