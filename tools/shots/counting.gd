extends Node
## The counting room over a bar and whoever minds it: build/shots/count_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/counting.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Counting := preload("res://src/crime/counting.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Footing := preload("res://src/interiors/footing.gd")
## name -> [h of the evening, where they are, share of the money that was taken, what we look at]
const SHOTS := {"count_minder": [22.0, "post", 0.0, "them"], "count_early": [16.0, "stairs", 0.0, "table"], "count_late": [24.5, "stairs", 0.0, "table"], "count_gone": [24.5, "stairs", 1.0, "table"], "count_stairs": [22.0, "stairs", 0.0, "them"]}

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 22.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.weather.hold(20.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var counting: Counting = play.counting
	var p: Vault.Place = null
	for q: Vault.Place in play.vault.all:
		if p == null and not q.room.of.is_empty() and Plan.make(q.room.of).has("watch"):
			p = q
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		Clock.game_s = 9.0 * Days.DAY + float(o[0]) * Days.H
		me.put(p.room.spot([float(p.room.of.door), 7.0]) + Vector3.UP * 0.3)
		for i in 600:
			await get_tree().process_frame
			if p.room.ready and i > 20:
				break
		counting._state.clear()
		if counting.watches.has(p.i) and counting.watches[p.i].l != null:      # not two of them
			counting._end(counting.watches[p.i])
			play.residents.gone_up(counting.watches[p.i].l)
		counting.watches.erase(p.i)
		_put(p.room.door)
		for i in 600:
			await get_tree().process_frame
			if counting.watches.has(p.i) and counting.watches[p.i].came:
				break
		var w: Counting.Watch = counting.watches[p.i]
		w.paid = 9000.0
		var row: Dictionary = p.room.row
		var f := Footing.make(row.solids, Vector3(float(p.room.of.door), 0.0, -0.75)) as Footing
		var t := Counting._table_of(p.room)
		var look := p.room.spot([t[0], float(t[1]), t[2]])
		if o[1] == "stairs":
			counting._go(w, Counting.P.STAIRS, 900.0)
			for i in 1800:
				await get_tree().process_frame
				if w.l.prowl == 0 and i > 5:
					break
		if float(o[2]) > 0.0:
			counting._state[p.id] = [w.night, counting.pile(p)]
		var from := f.nearest(Vector3(t[0], float(row.watch.at[1]), t[2]))
		if o[3] == "them":
			look = w.l.at + Vector3.UP * 1.3
			var here := p.room.spot_of(w.l.at)
			var best := 0.0
			for a in 24:               # as far off as one still sees them
				for d: float in [1.6, 2.4, 3.2]:
					var q := f.nearest(here + Vector3(sin(a * TAU / 24.0), 0, cos(a * TAU / 24.0)) * d)
					var at := p.room.spot([q.x, q.y, q.z])
					var facing := (at - w.l.at).normalized().dot(Vector3(-sin(w.l.yaw), 0, -cos(w.l.yaw)))
					if absf(q.y - here.y) < 0.2 and play.minds.combat._wall(at + Vector3.UP * 1.6, look).is_empty() and at.distance_to(w.l.at) * (1.0 + facing) > best:
						best = at.distance_to(w.l.at) * (1.0 + facing)
						from = q
		me.put(p.room.spot([from.x, from.y, from.z]) + Vector3.UP * 0.05)
		await _load()
		var to := look - (me.at() + Vector3.UP * 1.62)
		cmd.yaw = atan2(-to.x, -to.z)
		cmd.aim_yaw = cmd.yaw
		play.controls.yaw = cmd.yaw
		cmd.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		cmd.aim_pitch = cmd.pitch
		play.controls.pitch = cmd.pitch
		await _wait(1.0)
		print("%s: %s, $%d, %s" % [s, p.room.of.name, counting.money(p.room), w.l.one.title])
		await _take(s)
	Game.close_world()
	get_tree().quit()


## Somebody behind the bar.
func _put(door: int) -> void:
	var folk: Node = play.residents
	var l: Object = folk.lives[5]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	var s := Days.Step.new()
	s.act = Days.Act.WORK
	s.place = door
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)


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


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
