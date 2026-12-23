extends Node
## Cars after crashes: build/shots/damage_*.png.
##   godot --path . res://tools/shots/damage.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Models := preload("res://src/vehicles/models.gd")
const AT := Vector3(49.6, 13.4, 118.0)
## name -> {car, blows: [side (f, b, l, r), m/s, m half width, m along it], shots: [[x, y, z], [way]], eye, look, first}
const SHOTS := {
	"damage_wall": {"car": "plover", "blows": [["f", 14.0, 0.85, 0.0]], "eye": Vector3(-2.9, 1.5, -4.4)},
	"damage_tap": {"car": "wren", "blows": [["f", 6.0, 0.4, 0.5]], "eye": Vector3(2.4, 1.4, -4.2)},
	"damage_pole": {"car": "vandal", "blows": [["f", 12.0, 0.1, -0.25]], "eye": Vector3(-1.4, 1.9, -5.0)},
	"damage_side": {"car": "sleet", "blows": [["l", 10.0, 0.7, -0.3]], "eye": Vector3(-4.6, 1.6, -1.4)},
	"damage_rear": {"car": "marquess", "blows": [["b", 10.0, 0.7, 0.3]], "eye": Vector3(-2.8, 1.7, 5.4)},
	"damage_shot": {"car": "estate22", "blows": [], "shots": [[Vector3(-0.3, 0.75, -0.9), Vector3(0, -0.1, 1)], [Vector3(0.4, 0.68, -0.9), Vector3(0, -0.1, 1)], [Vector3(-0.86, 0.1, 0.2), Vector3(1, 0, 0)], [Vector3(-0.86, 0.2, 0.7), Vector3(1, 0, 0)], [Vector3(-0.86, 0.75, 0.6), Vector3(1, 0, 0)]], "eye": Vector3(-2.9, 1.5, -3.2)},
	"damage_total": {"car": "kite", "blows": [["f", 19.0, 0.8, 0.0], ["r", 9.0, 0.6, 0.4], ["b", 11.0, 0.4, -0.4]], "eye": Vector3(3.2, 1.8, -4.4)},
	"damage_new": {"car": "plover", "blows": [], "eye": Vector3(-2.9, 1.5, -4.4)},
	"damage_hood": {"car": "wren", "blows": [], "lose": [4, 6], "eye": Vector3(-2.2, 2.2, -3.6)},
	"damage_inside": {"car": "plover", "blows": [["f", 10.0, 0.8, 0.0]], "sit": true}}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 30
	Game.to_play("waterfront")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var want := OS.get_cmdline_user_args()
	play.players.mine().put(AT + Vector3(-9, 0.1, 9))
	get_viewport().disable_3d = true
	var t0 := Time.get_ticks_msec()
	await get_tree().create_timer(0.8).timeout
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame
	var cam := Camera3D.new()
	cam.fov = 50
	play.world.add_child(cam)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Dictionary = SHOTS[s]
		var row = play.cars.add(o.car, 1, AT, 0.0)
		for i in 40:
			await get_tree().physics_frame
		var shape: Dictionary = Models.row(o.car).shape
		var half := float(shape.width) * 0.5
		for b: Array in o.blows:
			var at: Vector3 = {"f": Vector3(b[3], 0.1, shape.nose), "b": Vector3(b[3], 0.1, shape.back), "l": Vector3(-half, 0.1, b[3]), "r": Vector3(half, 0.1, b[3])}[b[0]]
			var way: Vector3 = {"f": Vector3.BACK, "b": Vector3.FORWARD, "l": Vector3.RIGHT, "r": Vector3.LEFT}[b[0]]
			play.cars.bodywork.deal(row, Dents.crash(o.car, at, way, b[1], b[2]))
		for b: Array in o.get("shots", []):
			var g: int = play.cars.bodywork.shape(row).pane_at(b[0], (b[1] as Vector3).normalized())
			play.cars.bodywork.deal(row, Dents.shot(o.car, b[0], b[1], g if g >= 0 else 255))
		for p: int in o.get("lose", []):
			play.cars.bodywork.deal(row, Dents.lose(o.car, p, Dents.Hang.LOOSE if p != 4 else Dents.Hang.OFF))
		for i in 30:
			await get_tree().physics_frame
		get_viewport().disable_3d = false
		for i in 3:
			var here: Vector3 = play.world.from_world(row.at.x, row.at.y - float(shape.ride), row.at.z)
			if o.has("sit"):               # where the driver's head is
				var at: Vector3 = Models.seats(o.car)[0].at
				var eye := here + Vector3(at.x, Models.floor_of(o.car) + 0.86, at.z + 0.02)
				cam.look_at_from_position(eye, eye + Vector3(0.12, -0.12, -1.0))
			else:
				cam.look_at_from_position(here + (o.eye as Vector3), here + (o.get("look", Vector3(0, 0.6, 0)) as Vector3))
			cam.make_current()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print(s, " panes %x parts %x" % [row.shape.panes if row.shape != null else 0, row.shape.parts if row.shape != null else 0])
		get_viewport().disable_3d = true
		play.cars.remove(row.id)
		await get_tree().physics_frame
	get_tree().quit()
