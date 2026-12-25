extends "res://tools/shots/cars.gd"
## Every trailer on a plain lot: build/shots/trailer_<id>.png from the front and the back, and trailer_far.png.
##   godot --path . res://tools/shots/trailers.tscn

const UP := 14.0                   # m: out of the sea that comes with the sky
const TrailerMesh := preload("res://src/view/trailer_mesh.gd")


func _trailer(id: String, color: int, far: bool = false) -> Node3D:
	var n := Node3D.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/car.gdshader")
	var c := Models.color(id, color)
	m.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("more", Vector4(0, 0, 0, 0.25))
	var add := func(mesh: ArrayMesh, at: Transform3D) -> void:
		var i := MeshInstance3D.new()
		i.mesh = mesh
		i.transform = at
		i.material_override = m
		n.add_child(i)
	if far:
		add.call(TrailerMesh.far_trailer(id), Transform3D())
	else:
		var p := TrailerMesh.trailer_of(id)
		add.call(p.body, Transform3D())
		add.call(p.jack.mesh, Transform3D(Basis(), p.jack.at))
		if p.has("ramps"):
			add.call(p.ramps.mesh, Transform3D(Basis(Vector3.RIGHT, 2.1 if color == 0 else -0.1), p.ramps.at))
		for i in 4 if int(Models.row(id).trailer.axles) > 1 else 2:
			add.call(p.wheel, CarMesh.wheel_at(Models.spec(id), i, 0.4))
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
	cam.fov = 40.0
	add_child(cam)
	cam.make_current()
	for far: bool in [false, true]:
		for id: String in Models.trailers():
			var a := _trailer(id, 0, far)
			var b := _trailer(id, 1, far)
			a.position.x = -2.6
			a.rotation.y = 0.75
			b.position.x = 2.9
			b.rotation.y = PI + 0.75
			cam.position = Vector3(0, UP + 2.9, 11.5)
			cam.look_at(Vector3(0, UP + 0.8, 0))
			sky.follow(cam.position)
			for i in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/trailer_%s%s.png" % [id, "_far" if far else ""])
			a.queue_free()
			b.queue_free()
			var p := TrailerMesh.trailer_of(id)
			print("shot %s, %d triangles, %d far off" % [id, (p.body as ArrayMesh).surface_get_array_index_len(0) / 3, TrailerMesh.far_trailer(id).surface_get_array_index_len(0) / 3])
	get_tree().quit()
