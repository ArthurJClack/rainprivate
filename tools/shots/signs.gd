extends Node
## Every style of sign on a row of blank fronts, by day and by night: build/shots/signs_*.png.
##   godot --path . res://tools/shots/signs.tscn

const Merge := preload("res://src/bake/cell_merge.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const Materials := preload("res://src/view/materials.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Materials.prepare()
	Signs.load_all()
	var m := Merge.new()
	var names: Array = Signs.table().styles.keys()
	var made: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/brands.json")) as Dictionary)._made_up
	for i in names.size():
		var use: String = (Signs.table().styles[names[i]].use as Dictionary).keys()[0]
		var kinds: Array = made.kinds[use]
		var b := {"text": "%s %s" % [made.words[i * 5 % (made.words as Array).size()], kinds[i % kinds.size()]], "color": made.colors[i % (made.colors as Array).size()], "sign": names[i]}
		var at := Vector3((i % 6) * 12.0 - 30.0, (i / 6) * -9.5, 0)
		m.box(&"paint", 1, Vector3(11.6, 9.0, 0.2), Transform3D(Basis(), at + Vector3(0, 4.5, -0.1)), [Color(0.25, 0.1, 0.07), Color(0.3, 0.28, 0.24), Color(0.12, 0.16, 0.17)][i % 3])
		Signs.new(m, Vector3.BACK).hang(at, 5.6, 4.4, 9.0, "shop" if use != "warehouse" else "dock", "made_%d" % i, b, use, i * 31, false)
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			var one := MeshInstance3D.new()
			one.mesh = mesh
			one.material_override = Materials.named(s[0])
			add_child(one)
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
		for half in 4:
			cam.position = Vector3(-18.0 + (half % 2) * 36.0, -2.0 - (half / 2) * 19.0, 27.0)
			cam.fov = 40.0
			for k in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/signs_%s_%d.png" % ["night" if night else "day", half])
	get_tree().quit()
