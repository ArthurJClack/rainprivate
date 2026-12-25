extends Node
## Cash machines, money on the ground and what the bank's app says: build/shots/cash_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/cash.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Cash := preload("res://src/economy/cash.gd")
const Crew := preload("res://src/economy/crew.gd")
const Bank := preload("res://src/economy/bank.gd")
const Wallet := preload("res://src/economy/wallet.gd")
## name -> [which machine (one of the bank's own or not), how far off, to the side, hour, what else]
const SHOTS := {
	"cash_street": [false, 5.0, 2.2, 15.0, ""], "cash_bank": [true, 4.0, -2.0, 11.0, ""], "cash_night": [false, 3.2, 1.2, 22.5, ""],
	"cash_close": [false, 0.95, 0.0, 14.0, ""], "cash_menu": [false, 0.95, 0.0, 14.0, "use"], "cash_lying": [true, 2.0, 0.5, 14.0, "lie"],
	"cash_app": [true, 2.0, 0.5, 14.0, "app"], "cash_crew": [true, 2.0, 0.5, 14.0, "crew"], "cash_machines": [true, 2.0, 0.5, 14.0, "machines"]}

var play: Node
var tilt := 0.0


func _ready() -> void:
	_go.call_deferred()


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
	var cash: Cash = play.cash
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	Game.state.cash[Wallet.key_of(1)] = 640
	Bank.account(1).sum = 2140
	var want := OS.get_cmdline_user_args()
	var k := 0
	for s: String in SHOTS:
		k += 1
		if not want.is_empty() and not want.has(s):
			continue
		var x: Array = SHOTS[s]
		var some := cash.all.filter(func(o: Cash.Atm) -> bool: return o.branch == x[0])
		var a: Cash.Atm = some[k % some.size()]
		play.weather.hold(float(x[3]))
		Clock.game_s = 9.0 * Days.DAY + float(x[3]) * Days.H
		var out := Vector3(sin(a.yaw), 0, cos(a.yaw))
		var spot := a.at + out * float(x[1]) + out.cross(Vector3.UP) * float(x[2])
		var at := a.at + Vector3.UP * 1.05
		if x[4] == "lie":
			at = a.at + out * 0.9
			spot = at + out * 1.7
			play.left.put("money", at + Vector3.UP * 0.02, 0.6, {"sum": 1340, "things": 3, "_goods": []})
		me.put(spot + Vector3.UP * 0.2)
		await _load()
		var to := at - me.at() - Vector3.UP * 1.6
		tilt = atan2(to.y, Vector2(to.x, to.z).length())
		await _aim(cmd, atan2(-to.x, -to.z))
		await _wait(0.8)
		match String(x[4]):
			"use":
				cash.use(me, a.n + 1)
				await _wait(0.5)
			"app", "machines", "crew":
				if x[4] == "crew":
					var c := Crew.found(Wallet.key_of(1), "You")
					Crew.join(c, "two", "Mags")
					Crew.put(1, 900)
					Crew.take("two", 750)
					play.phone.apps.cedar.welcome(1)
				play.hud.phone.shell.take()
				play.hud.phone.shell.open("cedar", {"app": "home"}.get(x[4], x[4]), null)
				await _wait(1.2)
		await _take(s)
		cash.ask("x")
	Game.close_world()
	get_tree().quit()


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _take(s: String) -> void:
	get_viewport().disable_3d = false
	Engine.time_scale = 0.05
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
	Engine.time_scale = 1.0
	get_viewport().disable_3d = true
	print(s)


func _aim(cmd: Cmd, yaw: float) -> void:
	cmd.yaw = yaw
	cmd.aim_yaw = yaw
	play.controls.yaw = yaw
	play.controls.pitch = tilt
	cmd.aim_pitch = tilt
	await _wait(0.4)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
