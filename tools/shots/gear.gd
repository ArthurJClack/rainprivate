extends Node3D
## What people wear that is a model (src/view/gear.gd), from the front and from behind, and four officers.
## godot --path . res://tools/shots/gear.tscn -> build/shots/gear_*.png

const Person := preload("res://src/view/person.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const SkyView := preload("res://src/view/sky.gd")
const SETS := [["tee", ["plate_carrier", "tan"], "cargos", "work_boots"], ["thermal", "puffer", ["plate_carrier", "olive"], "cargos", "work_boots", "beanie"], ["thermal", "wool_coat", "slacks", "dress_shoes", ["scarf", "maroon"]], ["thermal", "sweater", "jeans", "sneakers", ["scarf", "cream"]],
	["undershirt", "blazer", "slacks", "dress_shoes", "necktie"], ["undershirt", "slacks", "dress_shoes", "glasses", ["necktie", "maroon"]], ["scrub_top", "scrub_pants", "sneakers", ["stethoscope", "maroon"]], ["undershirt", "white_coat", "slacks", "dress_shoes", "stethoscope"],
	["tee", "hoodie", "jeans", "sneakers", ["headphones", "red"]], ["tee", "jeans", "sneakers", "chain"], ["thermal", "overshirt", "work_pants", "work_boots", "hard_hat", "work_gloves", "tool_belt"], ["tee", "polo", "slacks", "sneakers", ["lanyard", "blue"]],
	["tee", "hoodie", "jeans", "sneakers", ["day_pack", "teal"]], ["thermal", "rain_shell", "jeans", "work_boots", "beanie", ["day_pack", "olive"]], ["tee", "windbreaker", "track_pants", "sneakers", "cap", ["hip_pack", "orange"]], ["ringer", "denim_jacket", "jeans", "sneakers", ["day_pack", "copper"]]]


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
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	var row: Array = []
	for i in SETS.size():
		var wear := Outfit.empty()
		for x: Variant in SETS[i]:
			if x is Array:
				Outfit.put(wear, x[0], x[1])
			else:
				Outfit.put(wear, x)
		row.append(Outfit.look(i * 7 + 3, wear))
	for i in 4:
		row.append(Outfit.uniform(i + 11, Outfit.UNIFORMS.keys()[i]))
	for i in 5:
		await _line(cam, row.slice(i * 4, i * 4 + 4), "gear_%d" % i, PI)
		await _line(cam, row.slice(i * 4, i * 4 + 4), "gear_%d_back" % i, 0.0)
	await _line(cam, row.slice(12, 20), "gear_walk", PI - 0.7, true)
	# Every haircut, close.
	var cuts: Array = ["short", "short", "short", "buzz", "crop", "crop", "curly", "curly", "afro", "long", "long", "long", "bob", "bob", "bob", "pony", "pony", "pony", "bun", "bun", "bun", "mohawk", "mohawk", "locs", "locs", "locs", "receding", "receding"]
	row = []
	for i in cuts.size():
		var n := i * 5 + 2
		var many := cuts.slice(0, i).count(cuts[i])
		while absi(hash(n * 11 + 5)) % Person.Kit.count("hair", cuts[i]) != many % Person.Kit.count("hair", cuts[i]):
			n += 1
		var o: Dictionary = Outfit.look(n, Outfit.dressed(n, "smart", 0)).duplicate()
		o.cut = cuts[i]
		o.hat = ""
		o.seed = n
		row.append(o)
	near = true
	for i in 7:
		await _line(cam, row.slice(i * 4, i * 4 + 4), "hair_%d" % i, PI)
		await _line(cam, row.slice(i * 4, i * 4 + 4), "hair_%d_back" % i, 0.5)
	get_tree().quit()


var near := false


func _line(cam: Camera3D, looks: Array, file: String, turn: float, moves: bool = false) -> void:
	var all: Array = []
	for i in looks.size():
		var p := Person.new()
		add_child(p)
		p.dress(looks[i])
		all.append(p)
	for t in 36:
		for i in all.size():
			var yaw := turn + (0.3 if i % 2 == 0 else -0.3)
			(all[i] as Person).pose(1.0 / 30.0, {"at": Vector3((i % 4) * (0.42 if near else 0.8) - (0.63 if near else 1.2), 0, -1.6 * (i / 4)), "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": Basis(Vector3.UP, yaw) * Vector3(0, 0, -2.0 if moves else 0.0), "mode": 0,
				"stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0})
	cam.position = Vector3(0, 1.45, 2.9)
	cam.look_at(Vector3(0, 0.98, 0))
	if near:
		cam.position = Vector3(0, 1.75, 1.45)
		cam.look_at(Vector3(0, 1.62, 0))
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
	print("shot ", file)
	for p: Person in all:
		p.queue_free()
