extends Node
## Random encounters the way a player sees them, buttons and all. build/shots/encounters_*.png. Names after -- draw only those.
##   godot --path . res://tools/shots/encounters.tscn

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Encounters := preload("res://src/encounters/encounters.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## scene, the beat to show, m from us to it, hour, who says what
const SHOTS := [["mugging", "pleads", 7.0, 18.5, "victim", "plead"], ["snatch", "grab", 6.0, 12.0, "victim", "stop"], ["stickup", "demand", 3.0, 21.0, "robber", "demand"],
	["collapsed", "asks", 2.6, 15.0, "hurt", "asks"], ["shells", "pitch", 2.6, 13.0, "dealer", "pitch"], ["drunk", "talks", 2.8, 22.0, "drunk", "story"], ["lift", "waits", 3.0, 10.0, "rider", "asks"]]

var play: Node
var cmd := Cmd.new()
var here := Vector3.ZERO
var way := Vector3.ZERO
var street := Vector3.ZERO         # toward the middle of the road
var cam := Camera3D.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.props, Game.state.left, Game.state.police, Game.state.cash]:
		d.clear()
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.3)
	play.players.read_input = func() -> Cmd: return cmd
	play.controls.first_person = false
	play.encounters.auto = false
	cam.fov = 44
	play.world.add_child(cam)
	_stretch()
	var names := OS.get_cmdline_user_args()
	for s: Array in SHOTS:
		if names.is_empty() or names.has(s[0]):
			await _scene(s)
	Game.close_world()
	get_tree().quit()


## A long sidewalk without a crossing, with as many shops around as there are.
func _stretch() -> void:
	var walks: RefCounted = play.residents.walks
	var most := -1
	for a in walks.corners:
		for b: int in walks._star.get_point_connections(a):
			var p: Vector3 = walks.at[a]
			var q: Vector3 = walks.at[b]
			if walks.crossing(a, b) != null or p.distance_to(q) < 14.0:
				continue
			var n := 0
			for d: Dictionary in walks.doors:
				n += int(d.use in ["shop", "cafe", "bar", "deli", "store", "apartments", "offices"] and Vector2(float(d.x) - p.x, float(d.z) - p.z).length() < 17.0) + int(d.use in ["shop", "cafe", "bar", "deli", "store", "apartments", "offices"] and Vector2(float(d.x) - q.x, float(d.z) - q.z).length() < 17.0)
			if n > most:
				most = n
				here = p.lerp(q, 0.1)
				way = (q - p).normalized()
	var least := INF
	for d: Dictionary in walks.doors:      # which side the houses are on
		var to := Vector3(float(d.x), here.y, float(d.z)) - here
		if to.length() < least:
			least = to.length()
			street = way.cross(Vector3.UP) * -signf(way.cross(Vector3.UP).dot(to))
	print("at ", here, ", ", most, " doors")


func _scene(s: Array) -> void:
	Clock.game_s = 9.0 * Days.DAY + float(s[3]) * Days.H
	var me: Body = play.players.mine()
	me.put(here + Vector3.UP * 0.1)
	cmd.yaw = atan2(-way.x, -way.z)
	play.controls.yaw = cmd.yaw
	play.controls.pitch = -0.08
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame
	for r: Object in play.cars.rows.values():
		if r.at.distance_to(here) < 40.0:
			play.cars.remove(r.id)
	var enc: Encounters = play.encounters
	var x := enc.start(s[0], 1, PackedVector3Array([here + way * float(s[2]), here + way * (float(s[2]) + 9.0)]))
	if x == null:
		print("nobody for ", s[0])
		return
	await _wait(0.3)
	if not x.awake:
		x.awake = true
	enc._go(x, "start")
	if s[0] == "mugging":
		enc._go(x, "demand")
	enc._go(x, s[1])
	await _wait(0.9 if s[0] == "snatch" else 1.6)
	var who: Encounters.Actor = x.cast[s[4]]
	play.speech.say(who.l.one.id, String(x.row.says[s[5]][0]), 60.0)
	play.things._all = true
	var mid := (here + enc._at(who)) * 0.5 if s[0] != "mugging" and s[0] != "snatch" else enc._at(who)
	cam.look_at_from_position(play.world.from_world(mid.x + street.x * 4.6 - way.x * 2.2, mid.y + 1.7, mid.z + street.z * 4.6 - way.z * 2.2), play.world.from_world(mid.x, mid.y + 1.05, mid.z))
	cam.make_current()
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/encounters_%s.png" % s[0])
	print(s[0], " ", x.beat, " ", play._answers)
	play.speech.say(who.l.one.id, "", 0.01)
	enc._end(x)
	await _wait(1.0)


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame
