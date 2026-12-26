extends Node3D
## Every car, on a plain lot: build/shots/car_<id>.png from the front and the back, and car_all.png.
##   godot --path . res://tools/shots/cars.tscn -- [id ...]

const Models := preload("res://src/vehicles/models.gd")
const CarMesh := preload("res://src/view/car_mesh.gd")
const CarView := preload("res://src/view/car_view.gd")
const Kit := preload("res://src/render/kit_models.gd")
const SkyView := preload("res://src/view/sky.gd")


func _ready() -> void:
	_go.call_deferred()


func _car(id: String, color: int, doors: bool) -> Node3D:
	var n := Node3D.new()
	var p := CarMesh.of(id)
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/car.gdshader")
	var c := Models.color(id, color)
	m.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("more", Vector4(0, 0, 0, 0.2))
	var g := ShaderMaterial.new()
	g.shader = preload("res://src/render/car_glass.gdshader")
	var add := func(mesh: ArrayMesh, at: Transform3D, mat: Material) -> void:
		var i := MeshInstance3D.new()
		i.mesh = mesh
		i.transform = at
		i.material_override = mat
		n.add_child(i)
	add.call(p.body, Transform3D(), m)
	for d: Dictionary in p.doors:
		var at := Transform3D(Basis(Vector3.UP, float(d.side) * (1.0 if doors else 0.0)), d.at)
		add.call(d.mesh, at, m)
		add.call(d.glass, at, g)
	for i in 4:
		var wheel := CarView.wheel_of(id, i / 2)
		if wheel == null:
			add.call(p.wheels[i / 2], CarMesh.wheel_at(Models.spec(id), i, 0.3), m)
		else:
			wheel.transform = CarMesh.wheel_at(Models.spec(id), i, 0.3)
			n.add_child(wheel)
	for lid: String in ["hood", "trunk", "front", "rear"]:
		if p.has(lid):
			add.call(p[lid].mesh, Transform3D(Basis(), p[lid].at), m)
	if Kit.count("cabins", id) > 0:
		n.add_child(Kit.node("cabins", id, 0, {}, false))
	add.call(p.rim.mesh, Transform3D(Basis(Vector3.RIGHT, -float(p.rim.tilt)), p.rim.at), m)
	add.call(p.glass, Transform3D(), g)
	n.position.y = float(Models.row(id).shape.ride)
	add_child(n)
	return n


func _far(id: String, color: int) -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = CarMesh.far_of(id)
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/car.gdshader")
	var c := Models.color(id, color)
	m.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
	n.material_override = m
	n.position.y = float(Models.row(id).shape.ride)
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
	for id: String in Models.ids():
		if not want.is_empty() and not want.has(id):
			continue
		var a := _car(id, 0, false)
		var b := _car(id, 1, true)
		var far_off := maxf(float(Models.row(id).shape.back) - float(Models.row(id).shape.nose), 5.2) / 5.2      # a bus needs room
		a.position.x = -2.4 * far_off
		a.rotation.y = -2.5
		b.position.x = 2.6 * far_off
		b.rotation.y = 0.55
		cam.position = Vector3(0, 2.0, 9.0) * far_off
		cam.look_at(Vector3(0, 0.55, 0))
		sky.follow(cam.position)
		await shoot.call("car_" + id)
		var far := CarMesh.far_of(id)
		print("shot %s, %d triangles far off, a box of %s" % [id, far.surface_get_array_index_len(0) / 3, far.get_aabb()])
		a.queue_free()
		b.queue_free()
	if want.is_empty():
		var i := 0
		for id: String in Models.ids():
			var n: Node3D = _car(id, i, false) if i % 2 == 0 else _far(id, i)
			n.position.x = (i % 6 - 2.5) * 3.2
			n.position.z = -7.0 * (i / 6)
			n.rotation.y = PI - 0.45
			i += 1
		cam.position = Vector3(0, 4.5, 21)
		cam.look_at(Vector3(0, 0.4, -2))
		await shoot.call("car_all")
	get_tree().quit()
