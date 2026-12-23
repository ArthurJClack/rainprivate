extends "res://tools/tests/test_base.gd"
## A cell of 2,000 props, merged: draw calls, bounds and triangles, and (where there is a screen to draw on) the same
## picture as the unmerged version.

const Merge := preload("res://src/bake/cell_merge.gd")
const Baker := preload("res://src/bake/baker.gd")
const COUNT := 2000

var mats: Dictionary = {}


func _ready() -> void:
	for n: String in ["red", "gray", "green"]:
		var m := StandardMaterial3D.new()
		m.albedo_color = {"red": Color(0.6, 0.2, 0.15), "gray": Color(0.5, 0.5, 0.5), "green": Color(0.2, 0.45, 0.2)}[n]
		mats[n] = m
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var kinds: Array = []
	for k in 12:                       # nine kinds with few copies each get merged, three common ones become MultiMeshes
		var b := BoxMesh.new()
		b.size = Vector3(r.randf_range(0.4, 2.0), r.randf_range(0.4, 3.0), r.randf_range(0.4, 2.0))
		kinds.append([StringName("kind%d" % k), StringName(["red", "gray", "green"][k % 3]), b, b.get_mesh_arrays()])
	var merge := Merge.new()
	var loose := Node3D.new()
	var tris := 0
	var box := AABB()
	for i in COUNT:
		var k := i % 3 if i < 1960 else 3 + i % 9
		var kind: Array = kinds[k]
		var xf := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.3)), Vector3(r.randf() * 128.0, r.randf() * 4.0, r.randf() * 128.0))
		if k < 3:
			merge.copy(kind[0], Merge.Class.PROPS, [[kind[1], kind[3]]], xf)
		else:
			merge.add(kind[1], Merge.Class.BUILDINGS if k % 2 == 0 else Merge.Class.PROPS, kind[3], xf)
		var mi := MeshInstance3D.new()
		mi.mesh = kind[2]
		mi.material_override = mats[String(kind[1])]
		mi.transform = xf
		loose.add_child(mi)
		tris += 12
		var a: AABB = xf * (kind[2] as BoxMesh).get_aabb()
		box = a if i == 0 else box.merge(a)
	var parts := merge.commit()
	var merged := Node3D.new()
	var draws := 0
	var got := 0
	var got_box := AABB()
	for p: Dictionary in parts:
		var mesh := Merge.mesh_of(p)
		draws += mesh.get_surface_count()
		var t := 0
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, mats[mesh.surface_get_name(s)])
			t += mesh.surface_get_array_index_len(s) / 3
		var multi: PackedFloat32Array = p.multi
		var g: GeometryInstance3D
		if multi.is_empty():
			g = MeshInstance3D.new()
			(g as MeshInstance3D).mesh = mesh
		else:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = multi.size() / 12
			mm.buffer = multi
			t *= mm.instance_count
			g = MultiMeshInstance3D.new()
			(g as MultiMeshInstance3D).multimesh = mm
		got += t
		merged.add_child(g)
		var a: AABB = g.get_aabb() if multi.is_empty() else _multi_box(mesh.get_aabb(), multi)
		got_box = a if got == t else got_box.merge(a)
		check(float(p.reach) == Merge.REACH[Merge.Class.PROPS] or float(p.reach) == Merge.REACH[Merge.Class.BUILDINGS], "every part has its class's reach")
	note("%d props: %d draws" % [COUNT, draws])
	check(draws < 40, "a dense cell takes under 40 draw calls (%d)" % draws)
	check(got == tris, "no triangle is lost or doubled (%d of %d)" % [got, tris])
	check(got_box.position.distance_to(box.position) < 0.01 and got_box.end.distance_to(box.end) < 0.01, "the bounds are the same")
	await _picture(loose, merged)
	done("MERGE")


static func _multi_box(a: AABB, m: PackedFloat32Array) -> AABB:
	var out := AABB()
	for i in range(0, m.size(), 12):
		var b := Basis(Vector3(m[i], m[i + 4], m[i + 8]), Vector3(m[i + 1], m[i + 5], m[i + 9]), Vector3(m[i + 2], m[i + 6], m[i + 10]))
		var t: AABB = Transform3D(b, Vector3(m[i + 3], m[i + 7], m[i + 11])) * a
		out = t if i == 0 else out.merge(t)
	return out


func _picture(loose: Node3D, merged: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		note("no screen: the picture comparison was skipped")
		loose.free()
		merged.free()
		return
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(20, 18, 150), Vector3(64, 0, 64))
	var shots: Array[Image] = []
	for n: Node3D in [loose, merged]:
		add_child(n)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		shots.append(get_viewport().get_texture().get_image())
		remove_child(n)
	var a := shots[0].get_data()
	var b := shots[1].get_data()
	var off := 0
	var drawn: Dictionary = {}
	for i in range(0, a.size(), 4 if shots[0].get_format() == Image.FORMAT_RGBA8 else 3):
		off += int(absi(a[i] - b[i]) > 6 or absi(a[i + 1] - b[i + 1]) > 6)
		drawn[a[i]] = true
	var share := off / float(shots[0].get_width() * shots[0].get_height())
	note("%.3f%% of the picture differs" % (share * 100.0))
	check(drawn.size() > 10, "the picture shows something")
	check(share < 0.002, "merged and loose look the same (%.3f%%)" % (share * 100.0))
	loose.free()
	merged.free()
