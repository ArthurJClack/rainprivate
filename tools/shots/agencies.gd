extends Node
## Pictures of the three agencies: godot --path . res://tools/shots/agencies.tscn [-- name ...], saved to build/shots/.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Police := preload("res://src/police/police.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
# name -> [agency, where we stand, which way we look, where its car stands from there, the way it points]
const SHOTS := {
	"agencies_county": ["hcso", Vector3(3782, 7.75, 330), 0.0, Vector3(-1.2, 0.1, -13.0), 0.75],
	"agencies_state": ["csp", Vector3(2600, 5.3, 12), -1.57, Vector3(13.0, 0.1, 0.5), 0.8],
	"agencies_city": ["phpb", Vector3(-70, 5.3, 110), 0.0, Vector3(1.6, -0.2, -13.0), 0.75],
	"agencies_sheriff": ["hcso", Vector3.INF, 0.0, Vector3.ZERO, 0.0],
	"agencies_barracks": ["csp", Vector3.INF, 0.0, Vector3.ZERO, 0.0],
}

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	var police: Police = play.police
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var id := Players.id_of(1)
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var x: Array = SHOTS[s]
		police.amnesty()
		play.combat.wounds[id].mend()
		var f: Police.Force = police.forces.filter(func(o: Police.Force) -> bool: return o.key == x[0])[0]
		if x[1] == Vector3.INF:
			me.put(f.door + Vector3(sin(f.door_yaw), 0, cos(f.door_yaw)) * 11.0 + Vector3.UP * 0.2)
			await _aim(cmd, f.door_yaw)
			await _load()
			await _take(s)
			continue
		me.put(x[1])
		await _load()
		var r: Cars.Row = play.cars.add(String(f.row.car), int(f.row.color), (x[1] as Vector3) + (x[3] as Vector3), float(x[4]))
		await _aim(cmd, float(x[2]))
		var u: Police.Unit = police.units.filter(func(o: Police.Unit) -> bool: return o.force == f)[0]
		police._lose(u)
		r.npc = true
		police._man(u, r)
		# The city wanted us first, the others have it from the radio.
		var c := police._witness(police.forces[0], "robbery", id, me, me.at(), 0, 0.9)
		c.car = {"model": "plover", "color": 2}
		c.plates = ["KRD 417"]
		if f.n != 0:
			c.out = me.at() + Vector3(60, 0, 0)
			var o := police.agencies.hand_over(c, f, Police.now())
			police._assign(u, o)
		else:
			police._assign(u, c)
		await _wait(0.4)
		police._get_out(u)
		r.windows |= 96
		await _wait(1.2)
		await _take(s)
		play.cars.remove(r.id)
	Game.close_world()
	get_tree().quit()


func _aim(cmd: Cmd, yaw: float) -> void:
	play.controls.yaw = yaw
	play.controls.pitch = -0.05
	cmd.yaw = yaw
	cmd.aim_yaw = yaw
	await _wait(0.3)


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
	print("%s: heat %d" % [s, int(play.police.me.heat)])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
