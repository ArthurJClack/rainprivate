extends Node3D
## The kinds of trees and bushes, near and far, side by side: build/shots/trees.png, and their bark up close (bark_*.png). Needs no world.
##   godot --path . res://tools/shots/trees.tscn

const Structures := preload("res://src/bake/structure_bake.gd")
const Garden := preload("res://src/bake/garden.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Mats := preload("res://src/view/materials.gd")
const SkyView := preload("res://src/view/sky.gd")


func _ready() -> void:
	var sky := SkyView.new(true)
	add_child(sky)
	var x := -40.0
	var only_far := OS.get_cmdline_user_args().has("far")
	for kind in Structures.KEYS.size():
		for k in 3:
			var parts: Array = Structures.tree_parts(kind) if k < 2 and not only_far else Structures.tree_of(kind)[1]
			_put(parts, Vector3(x, 0, -k * 9.0), 0.05 + 0.31 * k + kind * 0.017)
		x += 9.0
	x = -5.0
	for which: String in ["bush", "bloom0", "hedge"]:
		_put(Garden._kit(which), Vector3(x, 0, 9.0), 0.3)
		x += 2.0
	var floor_ := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(120, 120)
	floor_.mesh = p
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.27, 0.2)
	floor_.material_override = m
	add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 55
	cam.far = 12000.0
	add_child(cam)
	cam.look_at_from_position(Vector3(-4, 3.4, 37), Vector3(-4, 5.4, -4))
	sky.follow(cam.position)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().get_texture().get_image().save_png("res://build/shots/trees.png")
	for shot: Array in [["bark_maple", Vector3(-31, 1.5, 0)], ["bark_birch", Vector3(-13, 1.5, 0)], ["bark_fir", Vector3(-40, 1.5, 0)], ["bark_madrona", Vector3(-3.7, 1.5, 0)], ["bark_alder", Vector3(5, 1.5, 0)], ["bark_cedar", Vector3(14, 1.2, 0)], ["bark_snag", Vector3(32, 2.4, 0)]]:
		var at: Vector3 = shot[1]
		cam.look_at_from_position(at + Vector3(1.5, 0.2, 2.2), at)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % shot[0])
	get_tree().quit()


func _put(parts: Array, at: Vector3, salt: float) -> void:
	for part: Array in parts:
		var a: Array = (part[1] as Array).duplicate(true)
		var w := PackedVector2Array()
		var given: Variant = a[Mesh.ARRAY_TEX_UV2]
		for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			w.append(Vector2((given as PackedVector2Array)[i].x if given != null else 0.0, salt))
		a[Mesh.ARRAY_TEX_UV2] = w
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0, Mats.named(part[0]))
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.position = at
		add_child(n)
