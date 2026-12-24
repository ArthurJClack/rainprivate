extends "res://tools/shots/cars.gd"
## Everything on two wheels, on a plain lot: build/shots/bike_<id>.png from both sides, bike_all.png, and bike_far.png with
## the ones for further off.
##   godot --path . res://tools/shots/bikes.tscn -- [id ...]

const UP := 14.0                   # m: out of the sea that comes with the sky
const BikeMesh := preload("res://src/view/bike_mesh.gd")


func _bike(id: String, color: int, steer: float = 0.0) -> Node3D:
	var n := Node3D.new()
	var p := BikeMesh.parts_of(id)
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/car.gdshader")
	var c := Models.color(id, color)
	m.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("more", Vector4(0, 0, 0, 0.15))
	if Models.row(id).shape.has("police"):
		m.set_shader_parameter("stripe", Vector3(0.62, 0.62, 0.60))
	var add := func(mesh: ArrayMesh, at: Transform3D) -> void:
		var i := MeshInstance3D.new()
		i.mesh = mesh
		i.transform = at
		i.material_override = m
		n.add_child(i)
	add.call(p.body, Transform3D())
	var turn := Transform3D(Basis(p.axis as Vector3, steer), p.head)
	add.call(p.front, turn)
	add.call(p.wheels[0], turn * Transform3D(Basis(), (p.axle[0] as Vector3) - (p.head as Vector3)))
	add.call(p.arm, Transform3D(Basis(), p.pivot))
	add.call(p.wheels[1], Transform3D(Basis(), p.axle[1]))
	if p.has("cranks"):
		add.call(p.cranks, Transform3D(Basis(Vector3.RIGHT, 0.8), p.crank))
	n.position.y = UP + float(Models.row(id).shape.ride)
	add_child(n)
	return n


func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var sky := SkyView.new()
	add_child(sky)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.22, 0.22, 0.23)
	gm.roughness = 0.6
	ground.material_override = gm
	ground.position.y = UP
	add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 35.0
	add_child(cam)
	cam.make_current()
	var want := OS.get_cmdline_user_args()
	var shoot := func(name: String) -> void:
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % name)
	for id: String in Models.bikes():
		if not want.is_empty() and not want.has(id):
			continue
		var a := _bike(id, 0)
		var b := _bike(id, 1, 0.3)
		a.position.x = -1.15
		a.rotation.y = -PI * 0.5 - 0.15
		b.position.x = 1.3
		b.rotation.y = PI - 0.7
		cam.position = Vector3(0, UP + 1.35, 5.6)
		cam.look_at(Vector3(0, UP + 0.55, 0))
		sky.follow(cam.position)
		await shoot.call("bike_" + id)
		var p := BikeMesh.parts_of(id)
		var n := 0
		for x: ArrayMesh in [p.body, p.front, p.arm, p.wheels[0], p.wheels[1]]:
			n += x.surface_get_array_index_len(0) / 3
		print("shot %s, %d triangles, %d far off" % [id, n, BikeMesh.far_bike(id, true).surface_get_array_index_len(0) / 3])
		a.queue_free()
		b.queue_free()
	if want.is_empty():
		for far: bool in [false, true]:
			var i := 0
			var all: Array = []
			for id: String in Models.bikes():
				var n: Node3D
				if far:
					var one := MeshInstance3D.new()
					one.mesh = BikeMesh.far_bike(id, i % 2 == 0)
					var m := ShaderMaterial.new()
					m.shader = preload("res://src/render/car.gdshader")
					var c := Models.color(id, i)
					m.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
					one.material_override = m
					one.position.y = UP + float(Models.row(id).shape.ride)
					add_child(one)
					n = one
				else:
					n = _bike(id, i, 0.2)
				n.position.x = (i % 7 - 3.0) * 1.55
				n.position.z = -2.6 * (i / 7)
				n.rotation.y = PI - 0.75
				all.append(n)
				i += 1
			cam.position = Vector3(0, UP + 3.6, 11.0)
			cam.look_at(Vector3(0, UP + 0.3, -1.6))
			await shoot.call("bike_far" if far else "bike_all")
			for n: Node3D in all:
				n.queue_free()
	get_tree().quit()
