extends Node
## Basements that lead to the one next door: build/shots/tunnel_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/tunnels.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Vault := preload("res://src/crime/store_security.gd")
## name -> [which tunnel, the widest first, from: m past the outer wall of the first house, to, m to the side, is the door open, in which house: 0 or 1]
const SHOTS := {"tunnel_door": [0, -3.2, 0.0, 0.0, false, 0], "tunnel_through": [0, -1.7, 3.0, 0.25, true, 0], "tunnel_in": [1, 0.15, 6.0, -0.3, true, 0], "tunnel_out": [0, -3.0, 0.0, 0.2, true, 1], "tunnel_short": [9, -2.2, 3.0, 0.2, true, 0], "tunnel_street": [0, 0.0, 0.0, 0.0, false, 2], "tunnel_alley": [1, 0.0, 0.0, 0.0, false, 3]}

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
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	play.weather.hold(20.0)
	var want := OS.get_cmdline_user_args()
	var by := {}
	for p: Vault.Place in play.vault.all:
		by[p.id] = p
	var list: Array = []
	for p: Vault.Place in play.vault.all:
		for l: Dictionary in p.room.of.get("links", []):
			if l.door:
				list.append([p, l, by[l.to], (by[l.to].room.of.links as Array).filter(func(o: Dictionary) -> bool: return o.to == p.id)[0]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1].half > b[1].half)
	var cam := Camera3D.new()
	play.world.add_child(cam)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		var q: Array = list[mini(int(o[0]), list.size() - 1)]
		var k := 1 if int(o[5]) == 1 else 0
		var r: Object = q[k * 2].room
		var l: Dictionary = q[k * 2 + 1]
		var half: float = float(r.of.w) * 0.5
		me.put(r.spot([float(r.of.door), 1.5]) + Vector3.UP * 0.3)
		for i in 900:
			await get_tree().process_frame
			if q[0].room.ready and q[2].room.ready and i > 20:
				break
		me.put(r.spot([float(r.of.door), 0.1, -1.0]))
		var down := -float(r.of.below)
		var from := [float(l.x) * (half + float(o[1])), down + 1.62, float(l.z) + float(o[3])]
		var to := [float(l.x) * (half + float(o[2])), down + 1.3, float(l.z)]
		if int(o[5]) == 2:             # what one sees of it from the street: nothing
			from = [float(l.x) * (half + float(l.half)), 1.7, 7.0]
			to = [float(l.x) * (half + float(l.half)), 0.2, float(l.z)]
		elif int(o[5]) == 3:
			from = [float(l.x) * (half + float(l.half)), 3.0, float(l.z) + 4.0]
			to = [float(l.x) * (half + float(l.half)), 0.0, float(l.z)]
		var turn := func() -> void:
			for i: int in q[0].room.doors:
				var d: Object = play.doors.list[i]
				if d.kind == "cellar_door" and q[0].room.spot_of(d.at).x * float(q[1].x) > 0.0:
					play.doors.picked(i)
					play.doors.use(i, q[0].room.spot([float(q[1].x) * (float(q[0].room.of.w) * 0.5 - 1.0), down, q[1].z]))
		await _load()
		cam.global_position = play.world.from_world(r.spot(from).x, r.spot(from).y, r.spot(from).z)
		cam.look_at(play.world.from_world(r.spot(to).x, r.spot(to).y, r.spot(to).z))
		cam.fov = 78.0
		cam.make_current()
		me.visible = false
		if bool(o[4]):
			turn.call()
		print("%s: %s %s to %s, %.2f m" % [s, q[0].room.of.name, q[0].id, q[2].room.of.name, float(q[1].half) * 2.0])
		for i in 60:
			await get_tree().process_frame
		get_viewport().disable_3d = false
		for i in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		get_viewport().disable_3d = true
	get_tree().quit()


func _load() -> void:
	for i in 900:
		await get_tree().process_frame
		if i > 40 and Streamer.running() and Streamer.idle() and Textures.poll():
			break
