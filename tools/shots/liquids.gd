extends Node
## Spills and fire (docs/systems/liquids.md): build/shots/spill_*.png. Which ones: `-- kinds barrel trail boom hydrant`.

const Cmd := preload("res://src/actors/cmd.gd")
const Days := preload("res://src/pop/days.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Liquids := preload("res://src/world/liquids.gd")

const AT := Vector3(-226.0, 3.9, 60.0)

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
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	var want := Array(OS.get_cmdline_user_args())
	for s: String in ["kinds", "barrel", "hydrant", "trail", "boom"]:
		if want.is_empty() or want.has(s):
			Clock.game_s = 9.0 * Days.DAY + (13.0 if s in ["kinds", "barrel", "hydrant"] else 20.6) * Days.H
			await _to(AT)
			await call("_" + s)
			for i: int in play.props.moved.keys():
				if i < play.props.spares:
					play.props.lay(i, Vector3(0, -300, 0), 0.0)
			for n: int in play.liquids.pools.keys():
				play.liquids._forget(n)
	get_tree().quit()


func _kinds() -> void:
	var k := 0
	for kind: String in ["gas", "oil", "water", "blood", "paint", "coolant"]:
		play.liquids.spill(kind, AT + Vector3(-2.6 + (k % 3) * 2.6, 0.1, -3.4 - k / 3 * 2.8), 2600)
		k += 1
	await _wait(5.0)
	await _snap("kinds", 0.0, -0.35)


func _barrel() -> void:
	for i in play.props.spares:
		if String(play.props.list[i][0]) == "barrel" and Liquids.drum_of(i) == "oil":
			play.props.lay(i, AT + Vector3(0.5, 0.05, -3.4), 0.0)
			await _wait(1.0)
			play.liquids._pierced(i, play.props.place(i).origin + Vector3(0, 0.3, 0.29), 900.0)
			play.liquids._drums[i][0] = 700
			break
	await _wait(5.0)
	await _snap("barrel", 0.0, -0.3)


func _hydrant() -> void:
	for n in play.props.spares:
		if String(play.props.list[n][0]) == "hydrant" and not play.props.broken(n):
			await _to(play.props.home[n].origin + Vector3(-3.5, 0.3, 6.0))
			play.props.loosen(n)
			break
	await _wait(9.0)
	await _snap("hydrant", -0.5, -0.2)


func _trail() -> void:
	for k in 30:
		play.liquids.spill("gas", AT + Vector3(sin(k * 0.3) * 1.2, 0.1, -3.0 - k * 0.45), 900)
	await _wait(1.0)
	me.put(AT + Vector3(2.5, 0, 0.5))
	play.liquids.ignite(AT + Vector3(0, 0, -3.0), 2.0, 0)
	await _wait(2.0)
	await _snap("trail", 0.1, -0.12)


func _boom() -> void:
	var at := AT + Vector3(2.4, 0, -6.0)
	var r: Object = play.cars.add("plover", 0, at, 1.1)
	play.cars.add("plover", 3, at + Vector3(-5.4, 0, -1.5), 0.2)
	await _wait(2.0)
	play.liquids.spill("gas", at + Vector3(0, 0.1, 1.2), 9000)
	await _wait(1.0)
	play.liquids.ignite(at + Vector3(0, 0, 1.2), 2.0, 0)
	await _wait(2.0)
	me.put(AT + Vector3(0, 0, 3.0))
	await _snap("cooking", 0.0, -0.08)
	get_viewport().disable_3d = false
	while not r.theft.has("burnt"):
		await get_tree().process_frame
	for k: Array in [["boom", 0.12], ["boom_soot", 0.6], ["boom_smoke", 2.6]]:
		await _wait(k[1])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/spill_%s.png" % k[0])
	await _wait(14.0)
	me.put(AT + Vector3(-1.0, 0, -2.5))
	await _snap("burnt", 0.0, -0.1)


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
	get_viewport().get_texture().get_image().save_png("res://build/shots/spill_%s.png" % name_)
	print("  spill_%s" % name_)
	get_viewport().disable_3d = true


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
