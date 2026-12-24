extends Node
## What lies about (docs/systems/persist.md): build/shots/left_*.png. Which ones: `-- street hole wall floor`.

const Cmd := preload("res://src/actors/cmd.gd")
const Days := preload("res://src/pop/days.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Stashes := preload("res://src/items/stashes.gd")
const Body := preload("res://src/actors/body.gd")

var play: Node
var me: Object
var cmd := Cmd.new()


func _ready() -> void:
	OS.set_environment("RAINSHADOW_STILL", "1")
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	var want := Array(OS.get_cmdline_user_args())
	for s: String in ["street", "hole", "wall", "floor"]:
		if want.is_empty() or want.has(s):
			await call("_" + s)
	get_tree().quit()


func _street() -> void:
	var at := Vector3(-226.0, 3.9, 60.0)
	await _to(at)
	print("before: ", play.clothes.soiled.get(play.players.id_of(1)), " ", me.health)
	play.left.put("body", at + Vector3(0.9, 0, -3.2), 0.8, {"id": play.residents.folk.all[7].id})
	play.left.put("gun", at + Vector3(0.3, -0.13, -2.0), 1.0, {"gun": "wasp", "mag": 4, "spare": 9})
	play.left.put("part", at + Vector3(-1.5, 0.1, -3.4), 0.0, {"id": "plover", "color": 2, "part": Dents.Part.HOOD, "car": 99, "q": Quaternion.IDENTITY})
	await _wait(2.0)
	print("after: ", play.clothes.soiled.get(play.players.id_of(1)), " ", me.health)
	await _snap("street", 0.0, -0.3)


## The first soft ground up on the hill.
func _hole() -> void:
	for k in 60:
		await _to(Vector3(515.0 + (k % 10) * 9.0, 90.0, -30.0 + k / 10 * 12.0))
		if play.stashes.soft(me):
			break
	print("soft: ", play.stashes.soft(me), " at ", me.at())
	play.left.put("hole", _down(me.at() + Vector3(0.7, 0.5, -2.0)), 0.3, {"_in": {"guns": [], "cash": 5, "loads": []}})
	await _snap("hole", 0.0, -0.45)


func _down(p: Vector3) -> Vector3:
	var h: Dictionary = me._ray(p, p + Vector3.DOWN * 5.0)
	return h.position if not h.is_empty() else p


func _wall() -> void:
	var seen := {}
	for c: Vector2i in play.stashes._walls:
		for w: Array in play.stashes._walls[c]:
			if seen.has(w[3]) or seen.size() >= 3:
				continue
			await _to((w[1] as Vector3) + (w[2] as Vector3) * 1.4 + Vector3.UP * 2.0)
			var s: Stashes.Spot = play.stashes.spots.get(w[0])
			if s == null:
				print("no wall: ", w)
				continue
			seen[w[3]] = true
			me.put(_down(s.at + s.out * 1.1 + Vector3.UP * 0.3))
			cmd.stance = Body.Stance.CROUCH
			await _wait(0.6)
			print(w[3], " ", me.prompt())
			await _snap(w[3], atan2(s.out.x, s.out.z), -0.1)
			cmd.stance = 0


func _floor() -> void:
	for r: RefCounted in play.interiors.all:
		if r.of.is_empty() or String(r.of.use) != "apartments" or int(r.of.seed) % 3 != 0:
			continue
		await _to(r.at + Basis(Vector3.UP, r.yaw).z * 2.0 + Vector3.UP * 0.6)
		await _wait(1.5)
		var s: Stashes.Spot = play.stashes.spots.get(Stashes.FLOOR + r.door)
		if s == null:
			continue
		me.put(s.at + Vector3(0.0, 0.1, 0.0))
		cmd.stance = Body.Stance.CROUCH
		await _wait(0.8)
		print("floor ", me.prompt())
		await _snap("floor", r.yaw + PI, -0.5)
		return


func _to(at: Vector3) -> void:
	me.put(at)
	me.velocity = Vector3.ZERO
	var end := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < end and not (Streamer.idle() and play.players._stands(me)):
		await get_tree().process_frame
	await _wait(0.8)


func _snap(name_: String, yaw: float, pitch: float) -> void:
	get_viewport().disable_3d = false
	var end := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < end:
		play.controls.yaw = yaw
		play.controls.pitch = pitch
		cmd.yaw = yaw
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/left_%s.png" % name_)
	print("  left_%s" % name_)
	get_viewport().disable_3d = true


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
