extends Node
## What hits leave behind (docs/systems/impacts.md): build/shots/blood_*.png. Which ones: `-- wall street holes boom`.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const AT := Vector3(-226.0, 3.9, 60.0)
const SIDE := Vector3(-79.6, 5.3, 100.0)       # a sidewalk with fronts

var play: Node
var me: Body
var cmd := Cmd.new()
var wall := {}                     # {at, normal} near AT, world
var _one := 7


func _ready() -> void:
	OS.set_environment("RAINSHADOW_STILL", "1")
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	var want := Array(OS.get_cmdline_user_args())
	me.put(AT if want == ["street"] else SIDE)
	await _wait(1.0)
	var end := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < end and not (Streamer.idle() and Textures.poll() and play.players._stands(me)):
		await get_tree().process_frame
	for r: float in [12.0, 25.0, 45.0]:
		for k in 24:
			var from := me.at() + Vector3.UP * 1.3
			var h: Dictionary = play.combat._wall(from, from + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 24.0) * r)
			if wall.is_empty() and not h.is_empty() and absf((h.normal as Vector3).y) < 0.1 and String(h.material) != "glass" and _long(h):
				wall = h
	print("wall: ", wall)
	for s: String in ["wall", "street", "holes", "boom"]:
		if want.is_empty() or want.has(s):
			await call("_" + s)
	Game.close_world()
	get_tree().quit()


## The same wall a good way to both sides.
func _long(h: Dictionary) -> bool:
	for k: float in [-2.2, -1.1, 1.1, 2.2]:
		var p: Vector3 = h.at + (h.normal as Vector3).cross(Vector3.UP) * k
		var o: Dictionary = play.combat._wall(p + h.normal, p - h.normal)
		if o.is_empty() or (o.at as Vector3).distance_to(p) > 0.05 or o.material != h.material:
			return false
	return true


func _stand(at: Vector3, yaw: float) -> int:
	_one += 1
	var id: int = play.residents.folk.all[_one].id
	play.strays.lend(id, at, yaw, Vector3.ZERO, at)
	return id


func _shoot(from: Vector3, to: Vector3, gun: String) -> void:
	play.combat._loose(play.players.id_of(1), gun, play.combat.Guns.row(gun), from, (to - from).normalized(), 0.0, randi(), Clock.tick_count, true, true)


func _wall() -> void:
	var n: Vector3 = wall.normal
	var foot := Vector3(wall.at.x, wall.at.y - 1.3, wall.at.z)
	me.put(foot + n * 5.0 + Vector3.UP * 0.2)
	await _wait(0.5)
	var who := [_stand(foot + n * 0.6, atan2(-n.x, -n.z)), _stand(foot + n * 1.4 + n.cross(Vector3.UP) * 2.2, atan2(-n.x, -n.z))]
	await _wait(0.5)
	for id: int in who:
		var b: Body = play.players.strays.get(id)
		for h: float in [1.25, 1.05, 1.2]:
			_shoot(b.at() + n * 4.0 + Vector3.UP * 1.4, b.at() + Vector3(randf_range(-0.05, 0.05), h, 0), "foundry_15")
			await _wait(0.12)
	await _wait(4.0)
	var mid := Vector3.ZERO
	for id: int in who:
		mid += ((play.players.strays.get(id) as Body).at() if play.players.strays.has(id) else foot) * 0.5
	print("marks: ", play.guns.impacts.marks.used)
	me.put(mid * Vector3(1, 0, 1) + n * 3.0 + Vector3.UP * (foot.y + 0.2))
	await _snap("wall", _yaw(me.at(), mid), -0.18, true)
	# Every kind there is, on the roller door next to it.
	var side := n.cross(Vector3.UP)
	var fx: Object = play.guns.impacts
	var door := {}
	for k in 60:
		var p: Vector3 = wall.at + side * (k * 0.2 - 6.0)
		var h: Dictionary = play.combat._wall(p + n, p - n * 1.5)
		if door.is_empty() and not h.is_empty() and h.material == "sheet_metal" and String(play.combat._wall(p + side * 2.0 + n, p + side * 2.0 - n * 1.5).get("material", "")) == "sheet_metal":
			door = h
	var at: Vector3 = play.guns._local(door.at + n * 0.002)
	fx.spray(at + side * 0.1 + Vector3.UP * 0.2, n, -n, 0.5, false)
	fx.spray(at + side * 0.9 + Vector3.UP * 0.2, n, (-n + side).normalized(), 1.5, false)
	fx._run(at + side * 1.9 + Vector3.UP * 0.3, n, 1.0, false)
	var red := Color(fx._fresh, 0.95)
	fx.marks.put(fx.Ring.BLOOD, fx.Cell.WIPE, at + side * 2.4 + Vector3.DOWN * 0.6, n, Vector2(0.5, 1.3), Vector3.UP, red, 0.9, true)
	fx.marks.put(fx.Ring.BLOOD, fx.Cell.HAND, at + side * 1.55 + Vector3.UP * 0.1, n, Vector2(0.21, 0.25), Vector3.UP, red, 0.6, true)
	var foot_: Vector3 = door.at + side * 1.2
	me.put(Vector3(foot_.x, foot.y + 0.2, foot_.z) + n * 1.6)
	await _wait(6.0)
	await _snap("wall_near", _yaw(me.at(), foot_), -0.12, true)


## Somebody hurt who runs, and somebody who walked through what is left.
func _street() -> void:
	var id := _stand(AT + Vector3(0.6, 0, -2.0), 0.0)
	await _wait(0.3)
	var b: Body = play.players.strays.get(id)
	for high: float in [1.25, 0.7]:
		_shoot(b.at() + Vector3(3, 1.0, 0.0), b.at() + Vector3.UP * high, "harbor_9")
		await _wait(0.1)
	await _wait(1.2)
	play.liquids.spill("blood", AT + Vector3(-1.2, 0.1, -1.2), 1100)
	await _wait(1.5)
	var from := AT + Vector3(-1.2, 0.0, -0.9)
	me.put(from)
	cmd.yaw = 0.0
	play.controls.yaw = 0.0
	cmd.move = Vector2(0, 1)
	await _wait(3.0)
	cmd.move = Vector2.ZERO
	print("hurt ", play.players.strays.has(id), " marks ", play.guns.impacts.marks.used, " treads ", play.guns.impacts.treads, " pools ", play.liquids.pools.values().map(func(p: Object) -> Array: return [p.kind, p.total(), p.squares.size()]))
	me.put(AT + Vector3(-0.8, 0.1, 0.6))
	await _snap("street", 0.0, -0.75, true)
	if play.players.strays.has(id):
		b = play.players.strays[id]
		b.stun = 30.0
		me.put(b.at() + Vector3(0.6, 0.1, 1.9))
		await _snap("hurt", 0.3, -0.3, true)


func _holes() -> void:
	me.put(AT + Vector3(2, 0, 0))
	await _wait(0.3)
	var n: Vector3 = wall.normal
	var side := n.cross(Vector3.UP)
	var foot: Vector3 = wall.at
	var k := 0
	for m: String in ["concrete", "brick", "drywall", "wood", "sheet_metal", "glass", "dirt", "steel_plate"]:
		var at := foot + side * (k % 4 * 0.45 - 1.4) + Vector3.UP * (0.45 - k / 4 * 0.5)
		var b := Ballistics.bullet(play.combat.Guns.calibers["9mm"], at + n, -n, 300.0)
		b.age = 1.0
		play.combat.struck.emit(at + n * 0.002, n, m, "in", b)
		k += 1
	await _wait(4.0)
	me.put(Vector3(foot.x, foot.y - 1.3, foot.z) - side * 0.7 + n * 1.5 + Vector3.UP * 0.2)
	await _snap("holes", _yaw(me.at(), foot - side * 0.7), -0.05, true)


func _boom() -> void:
	var n: Vector3 = wall.normal
	var at: Vector3 = wall.at + n * 1.8 + Vector3.DOWN * 1.1
	me.put(at + n * 5.0)
	await _wait(0.5)
	play.liquids.boomed.emit(at, 1.0)
	await _wait(6.0)
	await _snap("boom", _yaw(me.at(), at), -0.25, true)


func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _snap(name_: String, yaw: float, pitch: float, first: bool = false) -> void:
	get_viewport().disable_3d = false
	play.controls.first_person = first
	var end := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < end or first and play.cam.blend < 0.99 and Time.get_ticks_msec() < end + 10000:
		play.controls.yaw = yaw
		play.controls.pitch = pitch
		cmd.yaw = yaw
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/blood_%s.png" % name_)
	print("  blood_%s" % name_)
	play.controls.first_person = false
	get_viewport().disable_3d = true


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
