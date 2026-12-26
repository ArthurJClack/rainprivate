extends Node
## Breaking into shops from behind: back doors, halls, safes, recorders, guards: build/shots/heist_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/heist.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Cameras := preload("res://src/police/cameras.gd")
## name -> [tier, wish for the hall (1 stairs up from the shop, -1 down, 0 any), where one stands, hour]
const SHOTS := {
	"heist_back": [2, 1, "back", 15.0], "heist_backlow": [1, -1, "back", 15.0], "heist_night": [1, 1, "back", 23.0], "heist_cut": [2, 1, "wires", 15.0],
	"heist_up": [1, 1, "hall", 14.0], "heist_down": [1, -1, "hall", 14.0], "heist_in": [1, 1, "in", 14.0],
	"heist_lockbox": [0, 0, "safe", 14.0], "heist_drop": [1, 0, "safe", 14.0], "heist_timed": [2, 0, "safe", 14.0], "heist_drill": [1, 0, "drill", 14.0],
	"heist_empty": [1, 0, "empty", 14.0], "heist_open": [1, 0, "open", 14.0], "heist_blown": [2, 0, "blown", 14.0], "heist_recorder": [1, 0, "box", 14.0], "heist_guard": [2, 0, "guard", 13.0]}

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
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var x: Array = SHOTS[s]
		var p := _shop(int(x[0]), int(x[1]))
		if p == null:
			print("none: ", s)
			continue
		play.weather.hold(float(x[3]))
		Clock.game_s = 9.0 * Days.DAY + float(x[3]) * Days.H
		var r := p.room
		var rear := r.spot([r.back[0], float(r.back[2]) - 1.0])
		me.put(rear + Vector3.UP * 0.3)
		for i in 300:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		var spot := rear
		var at := rear
		p.safe = Vault.S.SHUT
		p.drill = -1.0
		p.cut = false
		match String(x[2]):
			"back":
				spot = r.spot([float(r.back[0]) + 2.2, float(r.back[2]) - 4.6])
				at = r.spot([r.back[0], float(r.back[2])]) + Vector3.UP * 1.3
			"wires":
				p.cut = true
				at = play.vault.wires_at(p)
				spot = rear + (at - rear) * Vector3(0.6, 0, 0.6) + Basis(Vector3.UP, r.yaw).z * -0.7
			"hall":
				spot = r.spot([r.back[0], float(r.back[1]) - 0.5])
				at = r.spot([r.back[0], float(r.back[1]) - 6.0]) + Vector3.UP * 1.3
			"in":
				spot = r.spot([r.back[0], float(r.back[2]) + 1.0])
				at = r.spot([r.back[0], float(r.back[2]) + 9.0]) + Vector3.UP * 0.8
			"box":
				at = play.vault.tapes(p)[0].box
				spot = _beside(p, at, 1.3)
			"guard":
				spot = r.spot([float(r.of.door) * 0.3, float(r.row.size[2]) * -0.6])
				at = r.spot([float(r.of.door), -0.9]) + Vector3.UP * 1.4
				for slot: int in play.residents.folk.staff[r.door]:
					_put(r, Days.Act.WORK, slot)
			_:
				at = play.vault.safe_at(p)
				var out := Basis(Vector3.UP, r.yaw + float(r.row.get("safe_face", 0.0)))
				spot = Vector3(at.x, r.at.y + 0.1, at.z) + out * Vector3(-0.75, 0, 1.0)      # beside its door, so one sees in
				if not p.room.holds(spot):
					spot = _beside(p, at, 1.25)
				p.safe = {"open": Vault.S.OPEN, "empty": Vault.S.OPEN, "blown": Vault.S.BLOWN}.get(x[2], Vault.S.SHUT)
				p.full = x[2] != "empty"
				p.drill = 0.4 if x[2] == "drill" else -1.0
		play.vault._say(p)
		var to := at - spot - Vector3.UP * 1.6
		var turn := atan2(-to.x, -to.z) - r.yaw
		play.controls.pitch = 0.0
		tilt = atan2(to.y, Vector2(to.x, to.z).length())
		me.put(spot)
		await _load()
		await _aim(cmd, r.yaw + turn)
		await _wait(0.8)
		await _take(s)
	Game.close_world()
	get_tree().quit()


func _shop(tier: int, way: int) -> Vault.Place:
	for p: Vault.Place in play.vault.all:
		if p.tier != tier or p.room.of.is_empty() or p.room.back.is_empty() or p.room.camera.is_empty():
			continue
		if way == 0 or float(p.room.back[3]) * way > 2.0:
			return p
	return null


## Somewhere in the room one can stand `d` m from it.
func _beside(p: Vault.Place, at: Vector3, d: float) -> Vector3:
	var mid := p.room.at + Basis(Vector3.UP, p.room.yaw) * Vector3(0, 0, -float(p.room.row.size[2]) * 0.5)
	for k in 16:
		var a := k * TAU / 16.0
		var q := Vector3(at.x, p.room.at.y + 0.1, at.z) + Vector3(sin(a), 0, cos(a)) * d
		if p.room.holds(q) and play.combat._wall(q + Vector3.UP * 0.5, Vector3(at.x, q.y + 0.6, at.z).lerp(q + Vector3.UP * 0.5, 0.35)).is_empty() and play.combat._wall(q + Vector3.UP * 1.6, at.lerp(q + Vector3.UP * 1.6, 0.3)).is_empty():
			return q
	return mid


## Somebody who belongs there.
func _put(r: Rooms.Room, act: int, slot: int = 5) -> void:
	var folk: Node = play.residents
	var l: Object = folk.lives[slot]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	var s := Days.Step.new()
	s.act = act
	s.place = r.door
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


func _aim(cmd: Cmd, yaw: float) -> void:
	cmd.yaw = yaw
	cmd.aim_yaw = yaw
	play.controls.yaw = yaw
	play.controls.pitch = tilt
	cmd.aim_pitch = tilt
	await _wait(0.4)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
