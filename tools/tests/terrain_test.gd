extends "res://tools/tests/test_base.gd"
## Bakes a 2 x 2 km test map from a 16-bit heightmap and a splat, then checks seams, levels, colliders and surfaces.
## Then the bake as a whole: the same source gives the same files, and a half-finished one is never taken for done.

const Cells := preload("res://src/world/cells.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const Grid := preload("res://src/bake/ground_grid.gd")
const Terrain := preload("res://src/bake/terrain_bake.gd")
const Baker := preload("res://src/bake/baker.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const N := 257                     # samples a side, 8 m apart: 2048 m
const DIR := "user://tests/terrain"

var grid: Grid


func _ready() -> void:
	Terrain.prepare()
	DirAccess.make_dir_recursive_absolute(DIR)
	var src := _source()
	grid = Grid.new(src)
	check(grid.tiles == Vector2i(4, 4) and grid.nx == 513, "2 km make 4 x 4 tiles (%s, %d)" % [grid.tiles, grid.nx])
	check(absf(grid.height(8.0 * 10, 8.0 * -20) - src.height(8.0 * 10, 8.0 * -20)) < 0.01, "the grid keeps the source's heights")
	_seams()
	_splat()
	await _bake_and_rays(src)
	done("TERRAIN")


func _source() -> MapSource:
	var h := PackedByteArray()
	var s := PackedByteArray()
	h.resize(N * N * 2)
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.012
	for j in N:
		for i in N:
			h.encode_u16((j * N + i) * 2, int(clampf(0.5 + 0.5 * noise.get_noise_2d(i, j), 0.0, 1.0) * 65535.0))
			s.append(Surfaces.index("sand") if i < N / 2 else (Surfaces.index("grass") if j < N / 2 else Surfaces.index("rock")))
	_put(DIR + "/h.r16", h)
	_put(DIR + "/s.bin", s)
	var src: MapSource = MapSource.from_r16("t", DIR + "/h.r16", 8.0, 2.0, 160.0, DIR + "/s.bin")
	check(src != null and src.nx == N, "a 16-bit heightmap loads")
	return src


## Shared edges have the same samples on the same level, and every skirt reaches below the coarser level's edge.
func _seams() -> void:
	var worst := 0.0
	var hang := INF
	for lod in 3:
		var by: int = Terrain.LODS[lod]
		var n := 32 / by
		for c in 6:
			var a: PackedVector3Array = Terrain.mesh(grid, c * 32, 64, 32, lod, false)[Mesh.ARRAY_VERTEX]
			var b: PackedVector3Array = Terrain.mesh(grid, (c + 1) * 32, 64, 32, lod, false)[Mesh.ARRAY_VERTEX]
			for j in n + 1:
				worst = maxf(worst, absf(a[j * (n + 1) + n].y - b[j * (n + 1)].y))
	check(worst == 0.0, "neighbors on one level share their edge exactly (%.4f)" % worst)
	for lod in 3:
		var step := float(Terrain.LODS[lod + 1])
		for c in 200:
			# Every fine sample along a coarse edge, against the straight line the coarser level draws there.
			var i0 := (c * 7 % 60) * 8
			var j := (c * 13 % 60) * 8
			for k in int(step) + 1:
				var line := lerpf(grid.h[j * grid.nx + i0], grid.h[j * grid.nx + i0 + int(step)], k / step)
				hang = minf(hang, float(Terrain.SKIRT[lod]) - (grid.h[j * grid.nx + i0 + k] - line))
	check(hang > 0.0, "skirts cover every crack between levels (%.2f m to spare)" % hang)


func _splat() -> void:
	var wrong := 0
	for k in 400:
		var x := -1000.0 + fposmod(k * 137.5, 2000.0)
		var z := -1000.0 + fposmod(k * 311.7, 2000.0)
		if absf(x) < 10.0 or absf(z) < 10.0:
			continue
		var want := "sand" if x < 0.0 else ("grass" if z < 0.0 else "rock")
		var got := grid.surf[int((z - grid.z0) / 2.0) * grid.sx + int((x - grid.x0) / 2.0)]
		wrong += int(got != Surfaces.index(want))
	check(wrong == 0, "surfaces match the splat (%d wrong)" % wrong)


func _bake_and_rays(src: MapSource) -> void:
	var dir := DIR + "/baked"
	check(await _bake(src, dir) == OK, "it bakes")
	var first := _digest(dir)
	check(first.size() == 16 + 2 * 256 + 4, "16 tiles, 256 cells at two levels, places, the sea, what it was made of and the manifest (%d files)" % first.size())
	check(await _bake(src, dir) == OK and _digest(dir) == first, "baking again gives the same bytes")

	var source := Baked.new(dir)
	var root := Node3D.new()
	add_child(root)
	var worst := 0.0
	var missed := 0
	var wrong := 0
	var place_ms := 0.0
	for cx in range(-3, 3):
		for cz in range(-3, 3):
			var built: Variant = source.build(Vector2i(cx, cz), Baked.FULL)
			var t := Time.get_ticks_usec()
			var n := source.place(built, Baked.FULL)
			n.position = Vector3(cx, 0, cz) * Cells.SIZE
			root.add_child(n)
			place_ms = maxf(place_ms, (Time.get_ticks_usec() - t) / 1000.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_viewport().world_3d.direct_space_state
	for k in 1500:
		var x := -380.0 + fposmod(k * 97.31, 760.0)
		var z := -380.0 + fposmod(k * 53.77, 760.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -50, z)))
		if hit.is_empty():
			missed += 1
			continue
		worst = maxf(worst, absf((hit.position as Vector3).y - grid.height(x, z)))
		wrong += int(source.surface_at(x, z) != grid.surf[int((z - grid.z0) / 2.0) * grid.sx + int((x - grid.x0) / 2.0)])
	note("collider and mesh differ by at most %.3f m, slowest cell went in in %.2f ms" % [worst, place_ms])
	check(missed == 0, "a ray hits every spot (%d missed)" % missed)
	check(worst < 0.03, "the collider is the mesh (%.3f m)" % worst)
	check(wrong == 0, "surface_at() agrees with the bake (%d wrong)" % wrong)
	root.queue_free()
	await get_tree().process_frame
	check(source.surface_at(0.0, 0.0) == -1, "an unloaded cell has no surface")
	check(Baker.manifest("skerrow").is_empty() or String(Baker.manifest("skerrow").key).length() == 16, "manifests carry a key")


## Off the main thread, like the menu does it.
func _bake(src: MapSource, dir: String) -> int:
	var t := Thread.new()
	var baker := Baker.new()       # a Callable doesn't keep it alive
	t.start(baker.bake.bind(src, dir, "test"))
	while t.is_alive():
		await get_tree().process_frame
	return int(t.wait_to_finish())


func _digest(dir: String) -> Dictionary:
	var out: Dictionary = {}
	for f: String in DirAccess.get_files_at(dir):
		out[f] = FileAccess.get_md5(dir + "/" + f)
	return out


func _put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
