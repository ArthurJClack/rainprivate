extends "res://tools/tests/test_base.gd"
## Every material has its maps, at its density, tiling without a seam; the small mips come first, the sharp ones stream
## in without a hitch, and it all fits the video memory budget.

const Textures := preload("res://src/render/texture_sets.gd")
const Mats := preload("res://src/view/materials.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const BUDGET_HIGH := 3_000_000_000
const BUDGET_LOW := 1_500_000_000


func _ready() -> void:
	Engine.max_fps = 60
	var density: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(Textures.TABLE)) as Dictionary)._density
	var taken: Dictionary = {}
	for id: String in Textures.rows():
		var r: Dictionary = Textures.rows()[id]
		check(density.has(r.density), "%s has a density class" % id)
		check(r.surface == "" or Surfaces.index(String(r.surface)) >= 0, "%s: surface '%s' exists" % [id, r.surface])
		var place := "%s %d" % [r.set, int(r.layer)]
		check(not taken.has(place), "%s has its place to itself" % id)
		taken[place] = true
		for part: String in ["_c", "_n"]:
			var img := Image.new()
			if img.load_png_from_buffer(FileAccess.get_file_as_bytes(Textures.SOURCE + String(Textures.rows()[id].get("of", id)) + part + ".png")) != OK:
				check(false, "%s has its %s map" % [id, part])
				continue
			var n := img.get_width()
			if r.set == "prints":         # covers and labels: a sheet of pictures, no size in the world and nothing to tile
				check(n == img.get_height() and n == nearest_po2(n), "%s%s is a square sheet" % [id, part])
				continue
			check(n == img.get_height() and n == nearest_po2(n) and is_equal_approx(n / float(r.meters), float(density[r.density])), "%s%s is %d px for %.1f m" % [id, part, n, r.meters])
			check(img.detect_alpha() != Image.ALPHA_NONE or part == "_n" or r.set in Textures.FLAT, "%s%s carries its fourth channel" % [id, part])
			var seam := _seam(img)
			check(seam < 1.25, "%s%s tiles without a seam (%.2f)" % [id, part, seam])
	for s: String in Textures.sets():
		check(not (Textures.sets()[s] as Array).has(""), "set %s has no holes" % s)

	if not Textures.packed():
		check(Textures.pack() == OK, "they pack")
	var t := Time.get_ticks_usec()
	Mats.prepare()
	var first := (Time.get_ticks_usec() - t) / 1000.0
	check(Textures.left_out() == Textures.SMALL, "the small mips come first")
	var small := Textures.bytes()
	Settings.put("video/textures", "low")
	var worst_low := await _bring_in()
	check(Textures.left_out() == 1 and Textures.bytes() < BUDGET_LOW, "low quality is in (%d MB)" % (Textures.bytes() / 1_000_000))
	Settings.put("video/textures", "high")
	var worst := await _bring_in()
	check(Textures.left_out() == 0 and Textures.bytes() < BUDGET_HIGH, "high quality is in (%d MB)" % (Textures.bytes() / 1_000_000))
	note("small mips: %.0f ms, %.1f MB. Sharp: %.1f MB, worst frame while they came in %.1f ms" % [first, small / 1e6, Textures.bytes() / 1e6, maxf(worst, worst_low)])
	check(maxf(worst, worst_low) < 33.0, "no hitch while they stream in (%.1f ms)" % maxf(worst, worst_low))
	check(((Mats.named("facade") as ShaderMaterial).get_shader_parameter("tex_c") as Texture2DArray).get_width() == 512, "materials wear the sharp ones")
	done("TEXTURES")


func _bring_in() -> float:
	await get_tree().process_frame
	Textures.full()
	var worst := 0.0
	var last := Time.get_ticks_usec()
	for i in 600:
		await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
		if Textures.poll():
			break
	return worst


## The step across the tile's edge against the biggest step between any two rows or columns inside it: joints between
## boards may sit on the edge, but nothing may break there that doesn't also break elsewhere.
static func _seam(img: Image) -> float:
	var b := img.get_data()
	var n := img.get_width()
	var ch := b.size() / (n * n)
	var worst := 0.0
	for down: bool in [false, true]:
		var steps := PackedInt32Array()
		var next := (n if down else 1) * ch
		var along := (1 if down else n) * ch
		for at in n:
			var sum := 0
			var here := at * next
			var there := ((at + 1) % n) * next
			for k in range(0, n, 16):
				var o := k * along
				sum += absi(b[here + o] - b[there + o]) + absi(b[here + o + 1] - b[there + o + 1])
			steps.append(sum)
		var edge := steps[n - 1]
		steps.resize(n - 1)
		steps.sort()
		worst = maxf(worst, (edge + 60.0) / (steps[n - 2] + 60.0))
	return worst
