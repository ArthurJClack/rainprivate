extends Node
## The armored truck and what one can do to it: build/shots/van_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/rounds.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Cash := preload("res://src/economy/cash.gd")
const Rounds := preload("res://src/economy/rounds.gd")
const Works := preload("res://src/traffic/works.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
## name -> [where we stand and what we look at, both in the truck's space, what else]
const SHOTS := {
	"van_front": [Vector3(-4.6, 0, -5.6), Vector3(0, 0.4, 0), ""], "van_side": [Vector3(-6.6, 0, 1.6), Vector3(0, 0.4, 0.3), ""],
	"van_back": [Vector3(-2.8, 0, 7.4), Vector3(0, 0.3, 1.0), ""], "van_guard": [Vector3(-3.4, 0, 6.0), Vector3(-1.4, 0.3, 2.6), "guard"],
	"van_hands": [Vector3(-3.8, 0, 7.2), Vector3(-1.4, 0.3, 3.0), "hands"], "van_drill": [Vector3(-1.5, 0, 4.6), Vector3(0.5, 0.6, 2.8), "drill"],
	"van_open": [Vector3(-1.9, 0, 5.4), Vector3(0, 0.3, 2.0), "open"], "van_blown": [Vector3(-2.0, 0, 6.6), Vector3(0, 0.3, 2.0), "blown"]}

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
	play.weather.hold(14.0)
	var rounds: Rounds = play.rounds
	rounds._wait = 1.0e9
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var j := Works.Job.new()
	j.kind = "cash"
	var a: Cash.Atm = null
	var stop: Array = []
	for x: Cash.Atm in play.cash.all:
		j.at = x.at
		stop = play.town.works._stop_at(j)
		if not stop.is_empty() and (stop[0].at(stop[1])[0] as Vector3).distance_to(x.at) < 14.0:
			a = x
			break
	var on: Array = stop[0].at(stop[1])
	me.put(a.at + Vector3(sin(a.yaw), 0, cos(a.yaw)) * 1.5 + Vector3.UP * 0.2)
	await _load()
	for old: Cars.Row in play.cars.rows.values():
		if old.at.distance_to(a.at) < 40.0:
			play.cars.remove(old.id)
	var way: Vector3 = on[1]
	var r: Cars.Row = play.cars.add("bulwark", 0, (on[0] as Vector3) + Vector3.UP * 0.1, atan2(-way.x, -way.z))
	rounds._stock(r)
	await _wait(1.0)
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var x: Array = SHOTS[s]
		var spot := r.xf() * (x[0] as Vector3)
		var at := r.xf() * (x[1] as Vector3)
		me.put(Vector3(spot.x, a.at.y + 0.3, spot.z))
		await _wait(0.6)
		var to := at - me.at() - Vector3.UP * 1.6
		tilt = atan2(to.y, Vector2(to.x, to.z).length())
		await _aim(cmd, atan2(-to.x, -to.z))
		match String(x[2]):
			"guard", "hands":
				j.at = a.at
				j.truck = r
				j.state = 2
				rounds._at = a
				var steps: Array = [["wait", func() -> bool: return false, Works.HANDS, r.at]] if x[2] == "guard" else [["own", rounds._stand]]
				var g := Rounds.Guard.new()
				g.job = j
				g.p = play.town.works.step_out(r, steps)
				g.id = g.p.id
				g.body = g.p.body
				g.gave = x[2] == "hands"
				g.foe = 1
				g.body.put(Rounds.rear(r) + r.xf().basis * Vector3(-0.8, 0.1, 0.2))
				g.body.arms.take("harbor_9", 12, 40)
				rounds.guard = g
				await _wait(1.2)
			"drill":
				me.gear |= Gear.DRILL
				rounds._begin(1, r, Rounds.Do.DRILL)
				rounds.work[r.id].t = 0.4
				rounds.work[r.id].bites = 99.0
				await _wait(0.6)
			"open", "blown":
				rounds._begin(1, r, Rounds.Do.LOCK)
				rounds._open(r, 1, x[2] == "blown")
				await _wait(0.8 if x[2] == "open" else 1.6)
		await _take(s)
		if rounds.guard != null:
			play.town.works._end(rounds.guard.p, false)
			play.strays.list.filter(func(q: Object) -> bool: return q.id == rounds.guard.id).map(func(q: Object) -> void: play.strays._drop(play.strays.list.find(q)))
			rounds.guard = null
			rounds.keys_at = Vector3.INF
		r.life["seal"] = Rounds.Seal.SHUT
		rounds.work.clear()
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
