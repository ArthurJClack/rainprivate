extends Node
## Dogs and the animals of src/view/wildlife.gd, in the city. godot --path . res://tools/shots/wildlife.tscn -> build/shots/wild_*.png

const Cmd := preload("res://src/actors/cmd.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const DogMesh := preload("res://src/view/dog_mesh.gd")
const Wildlife := preload("res://src/view/wildlife.gd")
const Sea := preload("res://src/world/sea.gd")


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 12.5 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var cam := Camera3D.new()
	cam.fov = 42
	cam.far = 12000.0
	play.world.add_child(cam)
	var w: Wildlife = play.wildlife
	for kind: String in w._rows:
		w._rows[kind].shy = 0.0
	var want := OS.get_cmdline_user_args()
	for place: Array in [["yard", Vector3(909, 34.3, 60), 12.5], ["woods", Vector3(416.6, 39.2, 100), 15.0], ["shore", Vector3.ZERO, 14.0]]:
		if not want.is_empty() and not want.has(place[0]):
			continue
		Clock.game_s = 9.0 * Days.DAY + float(place[2]) * Days.H
		play.weather.turn("clear", true)
		play.weather.hold(float(place[2]))
		var at: Vector3 = place[1]
		if place[0] == "shore":
			at = _beach()
			print("beach at ", at)
		play.players.mine().put(at)
		await get_tree().create_timer(1.0).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		w._new = 999.0
		w.all.map(func(a: Wildlife.Animal) -> void: a.node.queue_free())
		w.all.clear()
		var kinds: Array = {"yard": ["cat", "raccoon", "opossum", "rat", "dogs", "dogs2"], "woods": ["deer", "coyote"], "shore": ["seal", "seal_swim", "heron"]}[place[0]]
		for kind: String in kinds:
			var here: Vector3 = play.world.from_world(at.x, at.y, at.z)
			var nodes: Array = []
			if kind.begins_with("dogs"):
				var legs: Array = []
				for i in 9:
					var n := (i + (9 if kind == "dogs2" else 0))
					var d := DogMesh.build(DogMesh.KINDS[n / 3], Color.WHITE, Color.WHITE, n == 0, legs, n % 3)
					play.world.add_child(d)
					nodes.append(d)
					d.position = w._ground(here + Vector3((i % 5 - 2) * 0.85, 2.0, 3.0 + (i / 5) * 1.0), 6.0)
					d.rotation.y = -0.9
				here = here + Vector3(0, 0, 3.4)
			else:
				var spot := Vector3.INF
				for k in 900:
					var a := k * 2.4
					spot = w.place(kind, here + Vector3(cos(a), 0, sin(a)) * (4.0 + k * (0.05 if place[0] != "yard" else 0.02)))
					if spot != Vector3.INF:
						break
				if spot == Vector3.INF:
					print("no place for ", kind)
					continue
				while not w._read(kind):
					await get_tree().process_frame
				var got: Array = w.settle(kind, spot, 4 if kind in ["cat", "raccoon", "rat"] else 3)
				for i in got.size():
					var a: Wildlife.Animal = got[i]
					a.left = 99.0
					a.look = i + (1 if kind == "cat" else 0)
					a.yaw = 0.8 + 0.5 * i
					if i > 0 and not a.row.has("one"):
						var poses: Array = (a.row.poses as Dictionary).keys()
						if i <= poses.size():
							w._pose(a, poses[i - 1])
				here = spot
			var far: float = {"cat": 1.9, "raccoon": 2.4, "opossum": 1.6, "rat": 0.9, "deer": 6.0, "coyote": 3.6, "seal": 5.5, "seal_swim": 3.2, "heron": 3.0}.get(kind, 4.2)
			for i in 30:
				cam.look_at_from_position(here + Vector3(far * 0.45, far * 0.42 + 0.15, far) if not kind.begins_with("dogs") else here + Vector3(-1.0, 1.7, far), here + Vector3.UP * (0.6 if kind == "heron" else 0.7 if kind == "deer" else 0.25))
				cam.make_current()
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/wild_%s.png" % kind)
			for n: Node in nodes:
				n.queue_free()
			for a: Wildlife.Animal in w.all:
				a.node.queue_free()
			w.all.clear()
	Game.close_world()
	get_tree().quit()


## Somewhere low by the water that is no wall.
func _beach() -> Vector3:
	var best := Vector3(-57, 5.2, -935)
	var most := 0
	for k in 160000:
		var x := -3000.0 + 16.0 * (k % 400)
		var z := -4000.0 + 16.0 * (k / 400)
		var g := Sea.ground(x, z)
		if g < Sea.level + 0.2 or g > Sea.level + 0.8:
			continue
		var n := 0
		for i in 48:
			var a := i * 2.4
			var h := Sea.ground(x + cos(a) * i, z + sin(a) * i)
			n += int(h > Sea.level + 0.12 and h < Sea.level + 0.9) + int(h < Sea.level - 0.3 and i < 24)
		if n > most:
			most = n
			best = Vector3(x, g + 0.5, z)
	print("sea at %.2f, %d of 72" % [Sea.level, most])
	return best
