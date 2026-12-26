extends Node3D
## Every kind of house of data/homes.json, some of each, without a world: build/shots/houses_<kind>.png. Names after -- take just those,
## `street` = a street as the dice would build it, `count` = only prints how much of each there is to draw.
##   godot --path . res://tools/shots/houses.tscn -- [kind ...]

const Buildings := preload("res://src/bake/buildings.gd")
const City := preload("res://src/bake/city.gd")
const Homes := preload("res://src/bake/homes.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Mats := preload("res://src/view/materials.gd")
const SkyView := preload("res://src/view/sky.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Cells := preload("res://src/world/cells.gd")
const DEEP := 40.0

var _shown: Array = []


func _ready() -> void:
	Mats.prepare()
	var sky := SkyView.new(true)
	add_child(sky)
	var cam := Camera3D.new()
	cam.far = 12000.0
	add_child(cam)
	cam.make_current()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var want := OS.get_cmdline_user_args()
	var only_count := want.has("count")
	if want.is_empty() or only_count:
		want = PackedStringArray(Homes.rows().keys())
	for kind: String in want:
		for q: Node in _shown:
			q.queue_free()
		_shown.clear()
		var flats := kind != "street" and kind != "town" and (Homes.rows()[kind].often as Dictionary).has("flats")
		var broad := 26.0 if flats else 21.0
		var many := 4 if kind in ["street", "town"] else 3
		var tris := _build(kind, many, broad)
		print("%s: %d triangles a house" % [kind, tris / many])
		if only_count:
			continue
		var c := broad * many * 0.5
		for shot: Array in [["", Vector3(-22.0 if not flats else -30.0, 7.0, c + 9.0), Vector3(9.0, 3.0, c)], ["_back", Vector3(36.0, 11.0, c - 16.0), Vector3(10.0, 2.5, c)], ["_near", Vector3(-6.0, 1.75, broad * 0.5 + 8.0), Vector3(5.0, 3.0, broad * 0.5)]]:
			if kind in ["street", "town"] and shot[0] != "" or want.size() > 4 and shot[0] != "":
				continue
			cam.fov = 55 if shot[0] != "_near" else 70
			cam.look_at_from_position(shot[1], shot[2])
			sky.follow(cam.position)
			var t0 := Time.get_ticks_msec()
			while not Textures.poll() and Time.get_ticks_msec() - t0 < 30_000:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for i in 5:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/houses_%s%s.png" % [kind, shot[0]])
			RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _build(kind: String, many: int, broad: float) -> int:
	var s := MapSource.new()
	var city := City.new()
	city.s = s
	city.c = {}
	city._knots = [[-50.0, 0.0], [90.0, 0.0]]
	city.d = {"trees": true, "agency": "city"}
	Buildings._load()
	var seed_ := 11 if kind != "town" else 400
	for i in many:
		var lot := {}
		for tries in 900:
			seed_ += 1
			lot = {"id": "h_%d" % i, "x0": 0.0, "x1": DEEP, "z0": broad * i, "z1": broad * (i + 1), "face": Vector2(-1, 0), "style": "craftsman", "use": "apartments", "floors": 1 + seed_ % 3, "brand": "", "name": "", "inside": "",
				"coarse": false, "corner": 0, "y": 0.0, "seed": seed_ * 7919, "juris": "city", "beat": "", "lawn": true, "wide": 17.0 if broad > 25.0 else 11.0, "homes": "suburb" if kind == "street" or seed_ % 2 == 0 and kind != "town" else "town"}
			Buildings._settle(lot, s.parcels.slice(-2))
			if kind in ["street", "town"] or lot.home.kind == kind:
				break
		s.parcels.append(lot)
		city._yard(lot, true)
	s.pads.append({"xs": [-6.0, DEEP], "ys": [0.0, 0.0], "z0": -6.0, "z1": broad * many + 6.0, "mat": "lawn"})
	s.holes = Buildings.holes(s)
	var cells := {}
	Buildings.new(s, cells, true).bake()
	var tris := 0
	for id: int in cells:
		for part: Dictionary in (cells[id] as Merge).commit():
			var mesh := Merge.mesh_of(part)
			for k in mesh.get_surface_count():
				mesh.surface_set_material(k, Mats.named(part.surfaces[k][0]))
				if part.surfaces[k][0] in ["facade", "roof", "paint", "glow", "planks", "concrete"]:
					tris += mesh.surface_get_array_index_len(k) / 3
			var at := Vector3(Cells.unpack(id).x, 0, Cells.unpack(id).y) * Cells.SIZE
			var multi: PackedFloat32Array = part.multi
			if multi.is_empty():
				var n := MeshInstance3D.new()
				n.mesh = mesh
				n.position = at
				add_child(n)
				_shown.append(n)
			else:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = multi.size() / 12
				mm.buffer = multi
				var n := MultiMeshInstance3D.new()
				n.multimesh = mm
				n.position = at
				add_child(n)
				_shown.append(n)
	return tris
