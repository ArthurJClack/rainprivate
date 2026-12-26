extends Node
## Every bag, on the ground and on somebody: build/shots/bags_*.png. Also prints where the ones that lie about came to rest.

const Cmd := preload("res://src/actors/cmd.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Bags := preload("res://src/items/bags.gd")
const STREET := ["hydrant", "bin", "cone", "tires", "bucket", "stool_out", "ashcan", "gumball", "plant", "bollard", "cart", "cart_dog", "foodcart", "flowers",
	"mailbox", "dumpster", "wheelie_blue", "mannequin", "sandpile", "genset", "meter", "umbrella", "table", "oldtv"]
const AT := Vector3(-226.0, 3.9, 60.0)

var play: Node
var cmd := Cmd.new()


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
	play.players.read_input = func() -> Cmd: return cmd
	var me: Object = play.players.mine()
	var want := OS.get_cmdline_user_args()
	if want.has("lying"):
		for l: Object in play.loads.bags._all():
			var at: Vector3 = play.loads.place(l)
			me.put(at + Vector3(0.9, 0.4, 0.9))
			await _wait(4.0)
			print("  %s laid at %s, is at %s, broken %s" % [l.goods, at, play.loads.place(l), play.props.broken(l.n)])
		get_tree().quit()
		return
	me.put(AT)
	await _load()
	var list: Array = []
	for k: String in Bags.rows:
		list.append(play.loads.make(k, AT + Vector3(-1.9 + (list.size() % 5) * 0.95, 0.1, -2.6 + list.size() / 5 * 0.9), 0.3))
	await _wait(1.0)
	await _snap("row", 0.0, -0.32)
	await _things()
	if want.has("things"):
		get_tree().quit()
		return
	for x: Array in [["duffel", 0], ["backpack", 1], ["guitar", 8], ["briefcase", 4], ["gymbag", 2], ["icebox", 5]]:
		var l: Object = play.loads.make(x[0], AT + Vector3(0, 1, 0), 0.0)
		me.put(AT + Vector3(0, 0, 12))
		play.props.lay(l.n, me.at(), 0.0, me)
		await _wait(0.4)
		if String(Bags.rows[x[0]].grip) == "back":
			me.slung = me.holds
			me.holds = 0
		await _wait(0.6)
		await _snap(x[0], 0.0, -0.05)
		var back: Object = play.players.mine()
		print("  %s: number %d, hands %d, back %d" % [x[0], l.n + 1, back.holds, back.slung])
		play.loads.destroy(l, "tidied")
		await _wait(0.3)
		print("    after: hands %d, back %d, there %s" % [back.holds, back.slung, play.props.live.has(l.n)])
	get_tree().quit()


## What else has round edges, from above.
func _things() -> void:
	var at := AT + Vector3(0, 0, 30)
	var n := 0
	for id: String in ["couch", "mattress", "barrel", "drum", "firebarrel", "bag", "garbage", "cashbag", "jerrycan"]:
		_stand(id, at + Vector3(-3.2 + n * 0.9 + (0.9 if n > 0 else 0.0), -0.16, -3.2 if n % 2 else -4.4))
		n += 1
	n = 0
	for id: String in STREET:          # two rows further down, for a picture of their own
		_stand(id, at + Vector3(-6.6 + (n % 10) * 1.45, -0.16, 24.0 - (n / 10) * 2.6))
		n += 1
	play.players.mine().put(at)
	await _wait(1.0)
	await _snap("things", 0.0, -0.2)
	play.players.mine().put(at + Vector3(0, 0, 29.0))
	await _wait(1.0)
	await _snap("street", 0.0, -0.16)
	for k in 4:      # and close up, a few at a time
		play.players.mine().put(at + Vector3(-5.2 + k * 3.7, 0, 26.0))
		await _wait(0.6)
		await _snap("street%d" % k, 0.0, -0.22)


func _stand(id: String, w: Vector3) -> void:
	for p: Array in play.things.pieces_of(play.props.rows[id]):
		var m := MeshInstance3D.new()
		m.mesh = p[0]
		m.material_override = play.things._material(p[1])
		m.position = play.world.from_world(w.x, w.y, w.z)
		m.rotation.y = PI + 0.4
		play.world.add_child(m)


func _snap(name_: String, yaw: float, pitch: float) -> void:
	get_viewport().disable_3d = false
	var end := Time.get_ticks_msec() + 1300
	while Time.get_ticks_msec() < end:
		play.controls.yaw = yaw + (0.6 if not name_ in ["row", "things", "street", "street0", "street1", "street2", "street3"] else 0.0)
		play.players.mine().yaw = 0.0
		play.controls.pitch = pitch
		cmd.yaw = yaw
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/bags_%s.png" % name_)
	print("  bags_%s" % name_)
	get_viewport().disable_3d = true


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
