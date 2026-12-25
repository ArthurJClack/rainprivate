extends Node3D
## Every gun as it came and in its ready-made builds, on a sheet each: build/shots/kit_*.png.
##   godot --path . res://tools/shots/kits.tscn -- [gun ...]

const Guns := preload("res://src/combat/guns.gd")
const Kit := preload("res://src/combat/kit.gd")
const GunMesh := preload("res://src/view/gun_mesh.gd")


func _ready() -> void:
	Guns.prepare()
	Kit.prepare()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.30, 0.32, 0.34)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.8, 1.0)
	env.environment.ambient_light_energy = 2.2
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment.tonemap_exposure = 1.6
	add_child(env)
	for d: Array in [[Vector3(-50, 40, 0), 3.0], [Vector3(-10, -130, 0), 2.0]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = d[0]
		l.light_energy = d[1]
		add_child(l)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	var want := OS.get_cmdline_user_args()
	for id: String in Kit.guns:
		if not want.is_empty() and not want.has(id):
			continue
		var shown: Array[Node3D] = []
		var names: Array = [""] + (Kit.guns[id].kits as Dictionary).keys()
		var long: bool = Guns.row(id).slot == "long"
		var step := 0.3 if long else 0.2
		for i in names.size():
			var m := MeshInstance3D.new()
			m.mesh = GunMesh.of(id, Kit.named(id, names[i]))
			m.rotation = Vector3(0.0, 0.0, 0.0)
			m.position = Vector3(0, -step * i, 0)
			add_child(m)
			shown.append(m)
		cam.size = step * names.size() + 0.03
		cam.position = Vector3(3, -step * (names.size() - 1) * 0.5 - 0.0, -0.22 if long else -0.08)
		cam.look_at(cam.position + Vector3(-1, 0, 0))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/kit_%s.png" % id)
		for n in shown:
			n.queue_free()
	get_tree().quit()
