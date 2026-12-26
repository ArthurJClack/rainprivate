extends Node
## Every style of sign on a row of blank fronts, by day and by night: build/shots/signs_*.png.
##   godot --path . res://tools/shots/signs.tscn                      as the map has them
##   godot --path . res://tools/shots/signs.tscn -- fine              as they are from the sidewalk
##   godot --path . res://tools/shots/signs.tscn -- models [close]    those with a model in assets/signs; close = a few at a time

const Merge := preload("res://src/bake/cell_merge.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Materials := preload("res://src/view/materials.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Materials.prepare()
	Signs.load_all()
	var args := OS.get_cmdline_user_args()
	if args.has("models"):
		await _models(args.has("close"))
		return
	var fine := args.has("fine")
	var m := Merge.new()
	var names: Array = Signs.table().styles.keys()
	var made: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/brands.json")) as Dictionary)._made_up
	var called: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trade_names.json"))
	for i in names.size():
		var use: String = (Signs.table().styles[names[i]].use as Dictionary).keys()[0]
		var kinds: Array = made.kinds[use]
		var b := {"text": called[use][kinds[i % kinds.size()]][i % 9], "color": made.colors[i % (made.colors as Array).size()], "sign": names[i]}
		var at := Vector3((i % 6) * 12.0 - 30.0, (i / 6) * -9.5, 0)
		m.box(&"paint", 1, Vector3(11.6, 9.0, 0.2), Transform3D(Basis(), at + Vector3(0, 4.5, -0.1)), [Color(0.25, 0.1, 0.07), Color(0.3, 0.28, 0.24), Color(0.12, 0.16, 0.17)][i % 3])
		var kit := Signs.new(m, Vector3.BACK)
		kit.fine = fine
		kit.hang(at, 5.6, 4.4, 9.0, "shop" if use != "warehouse" else "dock", "made_%d" % i, b, use, i * 31, false)
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			var one := MeshInstance3D.new()
			one.mesh = mesh
			one.material_override = Materials.named(s[0])
			add_child(one)
	if not fine:
		await _take("signs", 4, func(half: int) -> Vector3: return Vector3(-18.0 + (half % 2) * 36.0, -2.0 - (half / 2) * 19.0, 27.0))
	else:
		var tris := 0
		for part: Dictionary in m.commit():
			for s: Array in part.surfaces:
				tris += (s[1][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print("%d triangles a sign" % (tris / names.size()))
		await _take("signs_fine", 12, func(k: int) -> Vector3: return Vector3((k % 3) * 24.0 - 24.0, (k / 3) * -9.5 + 4.9, 10.5))
	get_tree().quit()


func _models(close: bool) -> void:
	var ids: Array = (Kit.table().signs as Dictionary).keys()
	for i in ids.size():
		var at := Vector3((i % 6) * 9.0 - 22.5, (i / 6) * -3.2, 0)
		for k in 2:
			var n := Kit.node("signs", ids[i], k, {}, true, Vector2(100, 200), 0.0, false)
			n.position = at + (Vector3(-0.6, 0, 0) if k == 0 else Vector3(3.6, 0, 0))
			n.rotation.y = -0.9 if k == 1 else 0.0
			add_child(n)
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(80, 50)
	quad.material = StandardMaterial3D.new()
	(quad.material as StandardMaterial3D).albedo_color = Color(0.3, 0.29, 0.27)
	wall.mesh = quad
	wall.position = Vector3(0, -12, -0.02)
	add_child(wall)
	if close:
		await _take("sign_models", 6, func(k: int) -> Vector3: return Vector3((k % 2) * 18.0 - 9.0, (k / 2) * -9.6 - 3.2, 14.5))
	else:
		await _take("sign_models_all", 1, func(_k: int) -> Vector3: return Vector3(0, -12.5, 42.0))
	get_tree().quit()


func _take(file: String, many: int, where: Callable) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.4, 0.5, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.55, 0.6)
	add_child(env)
	var cam := Camera3D.new()
	cam.far = 300.0
	add_child(cam)
	for night: bool in [false, true]:
		Materials.set_night(1.0 if night else 0.0)
		sun.light_energy = 0.05 if night else 1.0
		env.environment.ambient_light_energy = 0.12 if night else 0.6
		for half in many:
			cam.position = where.call(half)
			cam.fov = 40.0
			for k in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/%s_%s_%d.png" % [file, "night" if night else "day", half])
