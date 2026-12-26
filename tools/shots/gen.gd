extends Node3D
## Who the generator makes. godot --path . res://tools/shots/gen.tscn -> build/shots/gen_*.png

const Gen := preload("res://src/pop/generator.gd")
const Person := preload("res://src/view/person.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Dogs := preload("res://src/view/dogs.gd")
const SkyView := preload("res://src/view/sky.gd")

var cam := Camera3D.new()


func _ready() -> void:
	Outfit.prepare()
	add_child(SkyView.new(false))
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.3)
	floor_.material_override = fm
	add_child(floor_)
	add_child(cam)
	cam.fov = 40.0
	for i in 200:
		Gen.told[i] = Gen.bits_of([22, 45, 72][i % 3], 0)
	var cuts: Array = Gen.row("look").cuts.keys()
	var row: Array = []
	for c: String in cuts:                 # the same person at every barber
		var o := Outfit.look(9, _bare_head(Outfit.dressed(9)))
		o.cut = c
		o.scalp = o.skin if c == "bald" else o.hair
		o.habit = {}
		row.append(o)
	await _line(row, "gen_cuts", 0.0, false, 2.4)
	await _line(row, "gen_cuts_back", PI, false, 2.4)
	row = []
	for b: Dictionary in Gen.row("look").builds:
		var o := Outfit.look(9, _bare_head(Outfit.dressed(9, "street", 0)))
		for k: String in ["belly", "chest", "hips"]:
			o[k] = float(b[k])
		o.bulk = lerpf(float(b.bulk[0]), float(b.bulk[1]), 0.6)
		o.tall = lerpf(float(b.tall[0]), float(b.tall[1]), 0.5)
		o.ink = true
		o.habit = {}
		row.append(o)
	await _line(row, "gen_builds", 0.5)
	row = []
	for h: Dictionary in Gen.row("look").habits.slice(1):
		var o := Outfit.look(20 + row.size(), Outfit.dressed(20 + row.size(), "student", 0))
		o.habit = h.duplicate()
		o.habit.every = 0.0001 if h.has("every") else 0.0
		o.habit.hold = true
		row.append(o)
	await _line(row, "gen_habits")
	row = []
	for w: Dictionary in Gen.row("look").walks:
		var o := Outfit.look(40 + row.size(), Outfit.dressed(40 + row.size(), "street"))
		o.walk = w
		row.append(o)
	await _line(row, "gen_walks", 1.1, true)
	for k in 3:
		await _line(range(12).map(func(i: int) -> Dictionary: return Outfit.look(60 + k * 12 + i, Outfit.dressed(60 + k * 12 + i, ["street", "smart", "old", "student", "broke", "counter"][i % 6]))), "gen_corner_%d" % k)
	var dogs := Dogs.new()
	add_child(dogs)
	for i in Dogs.DogMesh.KINDS.size():
		var none: Array[Node3D] = []
		var d := Dogs.DogMesh.build(Dogs.DogMesh.KINDS[i], Dogs.FURS[i % 6], Dogs.FURS[(i + 3) % 6], i == 0, none, i * 5)
		add_child(d)
		d.scale = Vector3.ONE * float(Dogs.DogMesh.KINDS[i].size[1])
		d.position = Vector3((i % 7 - 3) * 0.8 + (0.4 if i > 6 else 0.0), 0, -1.6 if i < 7 else 0.0)
		d.rotation.y = 2.2
	cam.position = Vector3(0, 1.9, 4.6)
	cam.look_at(Vector3(0, 0.40, -0.6))
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/gen_kennel.png")
	for c: Node in get_children().slice(-Dogs.DogMesh.KINDS.size()):
		c.queue_free()
	row = range(5).map(func(i: int) -> Dictionary: return Outfit.look(110 + i, Outfit.dressed(110 + i)))
	await _line(row.slice(0, 5), "gen_dogs", 0.9, true, 4.0, dogs)

	get_tree().quit()


func _bare_head(w: PackedByteArray) -> PackedByteArray:
	Outfit.take_off(w, Outfit.HEAD)
	Outfit.take_off(w, Outfit.EYES)
	return w


func _line(row: Array, name_: String, yaw: float = 0.0, walk: bool = false, near: float = 0.0, dogs: Dogs = null) -> void:
	var all: Array[Person] = []
	var n := row.size()
	var gap := 0.95 if dogs == null else 1.7
	for i in n:
		var p := Person.new()
		add_child(p)
		p.dress(row[i])
		p.enter(i * 0.13, true)
		all.append(p)
	var wide := n * gap
	if near > 0.0 and dogs == null:        # two rows of heads
		cam.position = Vector3(0, 1.75, wide * 0.5 / tan(deg_to_rad(20.0) ) / 1.78 + 0.5)
		cam.look_at(Vector3(0, 1.5, 0))
	else:
		cam.position = Vector3(0, 1.45, wide * 0.5 / tan(deg_to_rad(20.0)) / 1.78 + 0.6)
		cam.look_at(Vector3(0, 0.95, 0))
	for f in 150:
		if dogs != null:
			dogs.begin()
		for i in n:
			var x := (i - (n - 1) * 0.5) * gap
			var v := Vector3(0, 0, -1.4).rotated(Vector3.UP, PI + yaw) if walk else Vector3.ZERO
			all[i].pose(1.0 / 60.0, {"at": Vector3(x, 0, 0), "yaw": PI + yaw, "look_yaw": PI + yaw, "pitch": 0.0, "vel": v, "mode": 0, "stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0})
			if dogs != null:
				dogs.show_one(i * 7 + 1, Vector3(x, 0, 0), PI + yaw, v * 0.4, all[i].position + all[i].basis * all[i].hand_at(0), 1.0 / 60.0)
		if dogs != null:
			dogs.finish(1.0 / 60.0, func(_id: int) -> bool: return true)
	for i in 3:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % name_)
	print("shot ", name_)
	for p in all:
		p.queue_free()
	await get_tree().process_frame
