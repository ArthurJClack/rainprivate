extends Node3D
## Furnishes the rooms of data/interiors/window_rooms.json and takes a picture of each from outside its window, one of how it looks
## and one of how deep everything is, for src/render/window_rooms.gdshaderinc: build/windows/<set>_<n>.png and _z.png.
## Then tools/windows/pack.py. docs/systems/windows.md
##   godot --path . res://tools/windows/studio.tscn -- [set ...]

const Plan := preload("res://src/interiors/plan.gd")
const View := preload("res://src/view/interior_view.gd")
const Materials := preload("res://src/view/materials.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const TABLE := "res://data/interiors/window_rooms.json"
const BACK := 1.5                  # the camera stands that many times the room's depth before the window: BACK in the shader
const WIDE := 1536                 # px, scaled down by pack.py
const LOOSE := ["items", "clothes_heap", "poster", "picture_frame", "neon_wall", "books_heap", "cartons", "box_open", "plant", "crates", "canvas", "family", "sale", "pennants", "bottles", "pallet_load", "record_bin", "cat", "wall_shelf", "shelf_small", "arcade"]
const DEEP := "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 far;
void fragment() {
	float z = clamp((-VERTEX.z - far.x) / far.y, 0.0, 1.0);
	ALBEDO = mix(z / vec3(12.92), pow((z + vec3(0.055)) / 1.055, vec3(2.4)), step(0.04045, z));
}"
const GROUND := "shader_type spatial;
#include \"res://src/render/noise.gdshaderinc\"
uniform int kind;                      // carpet, planks, tiles, concrete
uniform vec3 color;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec3 c = color;
	if (kind == 1) {
		float row = floor(at.z / 0.12);
		float along = at.x + h21(vec2(row, 3.0)) * 2.4;
		c *= 0.78 + 0.4 * h21(vec2(row, floor(along / 1.6))) + 0.16 * vnoise(vec2(along * 1.5, at.z * 60.0));
		c *= 1.0 - 0.6 * max(step(0.93, fract(at.z / 0.12)), step(0.994, fract(along / 1.6)));
	} else if (kind == 2) {
		vec2 f = fract(at.xz / 0.33);
		c *= (0.9 + 0.14 * h21(floor(at.xz / 0.33))) * (1.0 - 0.4 * max(step(0.96, f.x), step(0.96, f.y)));
	} else if (kind == 3) {
		c *= 0.75 + 0.45 * vnoise(at.xz * 1.3) + 0.12 * vnoise(at.xz * 9.0);
	} else {
		c *= 0.85 + 0.25 * vnoise(at.xz * 40.0) + 0.1 * vnoise(at.xz * 1.5);
	}
	ALBEDO = c;
	ROUGHNESS = kind == 0 ? 0.95 : 0.5;
	SPECULAR = 0.3;
}"

var Kit: GDScript = load("res://src/render/kit_models.gd") if ResourceLoader.exists("res://src/render/kit_models.gd") else null       # the furniture as models
var ground_look := Shader.new()
var t: Dictionary
var r := RandomNumberGenerator.new()
var view: SubViewport
var cam: Camera3D
var deep_mat := ShaderMaterial.new()
var room: Node3D
var size: Vector3
var look: Dictionary
var name_ := ""
var boxes: Array = []
var stood: Array = []              # AABBs of what is in the room


func _ready() -> void:
	if Kit == null:
		print("no models to furnish them with")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://build/windows")
	Materials.prepare()
	Plan.prepare()
	var s := Shader.new()
	s.code = DEEP
	ground_look.code = GROUND
	deep_mat.shader = s
	t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	view = SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size = 2048
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 1.0, 1.0)
	env.environment.ambient_light_energy = 0.5
	view.add_child(env)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	view.add_child(cam)
	for k in 200:
		Textures.full()
		Textures.poll()
		await get_tree().process_frame
	var want := OS.get_cmdline_user_args()
	for id: String in t.rooms:
		if not want.is_empty() and not id in want:
			continue
		for i in int(t.rooms[id].n):
			_furnish(id, t.rooms[id], i)
			await _shoot("%s_%d" % [id, i])
	for kind: String in (Plan._kits.kinds as Dictionary):
		if not want.is_empty() and not "shops" in want and not kind in want:
			continue
		for pal in (Plan._kits.palettes as Array).size():
			_shop(kind, pal)
			await _shoot("shop_%s_%d" % [kind, pal])
	get_tree().quit()


# ------------------------------------------------------------------------------------------------------------- the pictures
func _shoot(file: String) -> void:
	view.add_child(room)
	view.size = Vector2i(WIDE, roundi(WIDE * size.y / size.x))
	var off := size.z * BACK
	cam.position = Vector3(0, size.y * 0.5, off)
	cam.fov = rad_to_deg(atan(size.y * 0.5 / off)) * 2.0
	cam.near = off - 0.002
	cam.far = off + size.z + 1.0
	cam.make_current()
	(await _take()).save_png("res://build/windows/%s.png" % file)
	deep_mat.set_shader_parameter("far", Vector2(off, size.z))
	for n: Node in room.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = deep_mat
	(await _take()).save_png("res://build/windows/%s_z.png" % file)
	room.queue_free()
	view.remove_child(room)
	print(file)


func _take() -> Image:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func _lamp(at: Vector3, power: float, reach: float, shadow: bool) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.omni_attenuation = 0.9
	l.light_energy = power
	l.light_specular = 0.2
	l.shadow_enabled = shadow
	l.shadow_blur = 2.0
	room.add_child(l)


# ------------------------------------------------------------------------------------------------- shops: the real ones
func _shop(kind: String, pal: int) -> void:
	var kit: Dictionary = Plan._kits.kinds[kind]
	var home := kind == "home"
	size = Vector3(8.4 if home else 10.5, 3.0 if home else 3.4, 11.0)
	var row: Dictionary = {}
	for tries in 200:                  # the walls are the first thing its dice decide
		row = Plan.make({"seed": hash(kind) + pal * 1000 + tries, "use": kit.use[0], "name": kit.words[0] if kit.has("words") else "", "w": size.x, "deep": size.z, "h": size.y, "door": 2.2, "tier": 0, "id": "kit"})
		if int(row.pal) == pal:
			break
	size.z = 8.4 if not home else 4.6  # what is behind that is another room
	room = Node3D.new()
	room.add_child(View._mesh(View._surfaces((row.boxes as Array).filter(func(b: Array) -> bool: return b.size() < 6))))
	room.add_child(View._mesh(View._surfaces(View._unmodeled(row.lamps))))
	for lamp: Node3D in View.fixtures(row.lamps):
		room.add_child(lamp)
	var colors := {}
	for c: String in row.colors:
		colors[c] = Color(row.colors[c][0], row.colors[c][1], row.colors[c][2])
	for m: Array in row.models:
		var piece: Node3D = Kit.node(m[4], m[0], int(m[1]), colors, false, Vector2(100, 200))
		piece.transform = Transform3D(Basis(Vector3.UP, float(m[3])).scaled(Vector3.ONE * float(m[5])), Vector3(m[2][0], m[2][1], m[2][2]))
		room.add_child(piece)
	for p: Array in (row.lights as Array).slice(0, 5):
		_lamp(Vector3(p[0], p[1], p[2]), 0.8, 9.0, false)
	_lamp(Vector3(0, 2.2, 1.0), 0.35, 9.0, false)


# ------------------------------------------------------------------------------------------------------------ all others
func _furnish(id: String, row: Dictionary, i: int) -> void:
	name_ = id
	r.seed = hash([id, i, int(row.get("dice", 0))])
	var looks: Array = t.looks[row.get("looks", "home")]
	look = looks[i % looks.size()]
	size = Vector3(row.size[0], row.size[1], row.size[2])
	room = Node3D.new()
	boxes = []
	stood = []
	var wall := _color(row.get("wall", look.wall))
	wall = wall * r.randf_range(0.9, 1.08)
	var pattern := float(row.get("walls", look.get("walls", 0)))
	var floor_: Array = t.floors[row.get("floor", look.floor)]
	var h := size.y
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x, size.z)
	ground.mesh = plane
	ground.position.z = -size.z * 0.5
	var wears := ShaderMaterial.new()
	wears.shader = ground_look
	wears.set_shader_parameter("kind", ["carpet", "planks", "tiles", "concrete"].find(floor_[0]))
	wears.set_shader_parameter("color", Color(floor_[1][0], floor_[1][1], floor_[1][2]))
	ground.material_override = wears
	room.add_child(ground)
	boxes.append(["inner", [size.x, 0.1, size.z], [0, h + 0.05, -size.z * 0.5], row.get("ceiling_color", [0.72, 0.71, 0.67]), 0.0])
	boxes.append(["inner", [size.x, h, 0.1], [0, h * 0.5, -size.z - 0.05], [wall.r, wall.g, wall.b], pattern])
	for k: float in [-1.0, 1.0]:
		boxes.append(["inner", [0.1, h, size.z], [(size.x * 0.5 + 0.05) * k, h * 0.5, -size.z * 0.5], [wall.r, wall.g, wall.b], pattern])
	if row.has("door"):
		_stand("room_door", Vector3(float(row.door), 0, -size.z + 0.04), 0.0)
	_ceiling(String(row.get("ceiling", "home")))
	for b: Array in row.get("boxes", []):
		boxes.append(b)
	for p: Array in row.get("mid", []):
		if p.size() > 4 and r.randf() > float(p[4]):
			continue
		_stand(String(p[0]), Vector3(p[1], 0, -float(p[2])), deg_to_rad(float(p[3]) if p.size() > 3 else 0.0) + (r.randf_range(-0.12, 0.12) if String(p[0]).begins_with("chair") else 0.0))
	for g: Array in row.get("grid", []):       # [what, columns, rows, x step, z step, z of the first, degrees]
		for a in int(g[1]):
			for b in int(g[2]):
				_stand(String(g[0]), Vector3((a - (int(g[1]) - 1) * 0.5) * float(g[3]), 0, -float(g[5]) - b * float(g[4])), deg_to_rad(float(g[6])))
	_line(row.get("back", ""), "back")
	_line(row.get("left", ""), "left")
	_line(row.get("right", ""), "right")
	_line(row.get("sill", ""), "sill")
	for side: String in row.get("hang", {}):
		_hang(row.hang[side], side)
	for n in int(row.get("mess", 0)):
		_stand(["clothes_heap", "papers", "pizza_box", "bottles_floor", "books_heap", "items/litter", "shoes", "box_open"][r.randi() % 8], Vector3(r.randf_range(-0.42, 0.42) * size.x, 0, -r.randf_range(0.12, 0.8) * size.z), r.randf() * TAU)
	room.add_child(View._mesh(View._surfaces(boxes)))


func _color(c: Variant) -> Color:
	if c is Array:
		return Color(c[0], c[1], c[2])
	return Color(String(c)).srgb_to_linear()


func _ceiling(kind: String) -> void:
	var h := size.y
	var white := [1.0, 0.98, 0.94]
	match kind:
		"home":
			boxes.append(["glow", [0.42, 0.1, 0.42], [0, h - 0.05, -size.z * 0.5], white, 2.6])
			_lamp(Vector3(0, h - 0.45, -size.z * 0.5), 0.5, size.length() * 1.4, true)
		"shade":
			boxes.append(["paint", [0.02, 0.6, 0.02], [0, h - 0.3, -size.z * 0.5], [0.05, 0.05, 0.05], 0.0])
			boxes.append(["glow", [0.46, 0.26, 0.46], [0, h - 0.7, -size.z * 0.5], white, 1.8])
			_lamp(Vector3(0, h - 0.95, -size.z * 0.5), 0.8, size.length() * 1.4, true)
		"bulb":
			boxes.append(["paint", [0.015, 0.5, 0.015], [0, h - 0.25, -size.z * 0.5], [0.05, 0.05, 0.05], 0.0])
			boxes.append(["glow", [0.09, 0.13, 0.09], [0, h - 0.55, -size.z * 0.5], white, 4.0])
			_lamp(Vector3(0, h - 0.6, -size.z * 0.5), 0.5, size.length() * 1.4, true)
		"tube", "panel":
			var nx := maxi(roundi(size.x / 2.6), 1)
			var nz := maxi(roundi(size.z / 2.4), 1)
			for a in nx:
				for b in nz:
					var at := [((a + 0.5) / nx - 0.5) * size.x, h - 0.02, -(b + 0.5) / nz * size.z]
					boxes.append(["glow", [1.2, 0.05, 0.16] if kind == "tube" else [1.15, 0.03, 0.56], at, white, 3.0])
			if kind == "panel":            # the grid of a hung ceiling
				for a in int(size.x / 0.6):
					boxes.append(["paint", [0.025, 0.012, size.z], [(a + 0.5) * 0.6 - size.x * 0.5, h - 0.004, -size.z * 0.5], [0.42, 0.42, 0.40], 0.0])
				for b in int(size.z / 0.6):
					boxes.append(["paint", [size.x, 0.012, 0.025], [0, h - 0.004, -(b + 0.5) * 0.6], [0.42, 0.42, 0.40], 0.0])
			_lamp(Vector3(-size.x * 0.22, h - 0.3, -size.z * 0.4), 0.5, size.length() * 1.4, true)
			_lamp(Vector3(size.x * 0.22, h - 0.3, -size.z * 0.65), 0.5, size.length() * 1.4, false)
		"high":                            # lamps on cords under the beams of a hall
			for b in 5:
				boxes.append(["paint", [size.x, 0.26, 0.16], [0, h - 0.13, -(b + 0.5) / 5.0 * size.z], [0.10, 0.075, 0.05], 0.0])
			for a: float in [-0.25, 0.25]:
				boxes.append(["paint", [0.5, 0.2, 0.5], [a * size.x, h - 0.75, -size.z * 0.45], [0.05, 0.09, 0.07], 0.0])
				boxes.append(["glow", [0.36, 0.06, 0.36], [a * size.x, h - 0.87, -size.z * 0.45], white, 3.0])
				_lamp(Vector3(a * size.x, h - 1.0, -size.z * 0.45), 0.7, size.length() * 1.4, a > 0.0)
		"dark":
			_lamp(Vector3(0, h - 0.6, -size.z * 0.3), 0.45, size.length() * 1.3, true)
	_lamp(Vector3(0, h * 0.6, 0.6), 0.22, size.length() * 1.3, false)      # what comes in from the street


## "a|b" = one of them, "?a" = maybe, "a*3" = three, "a+items/cup+items/book" = things on top of it.
func _words(s: String) -> Array:
	var out: Array = []
	for w: String in s.split(",", false):
		var p := w.strip_edges()
		if p.begins_with("?"):
			if r.randf() < 0.5:
				continue
			p = p.trim_prefix("?")
		var many := 1
		if p.contains("*"):
			many = int(p.get_slice("*", 1))
			p = p.get_slice("*", 0)
		for k in many:
			var or_ := p.split("|")
			out.append(or_[r.randi() % or_.size()])
	return out


func _box_of(id: String, at_random: int) -> Array:
	var of := id.split("/") if id.contains("/") else PackedStringArray(["furniture", id])
	var n: int = Kit.count(of[0], of[1])
	if n == 0:
		push_error("no model " + id)
		return []
	var look_ := (at_random if of[0] == "items" or of[1] in LOOSE else hash([name_, r.seed, id])) % n
	return [of[0], of[1], absi(look_), Kit.box(of[0], of[1], absi(look_))]


func _stand(what: String, at: Vector3, turn: float) -> void:
	var parts := what.split("+")
	var m := _box_of(parts[0], r.randi() % 997)
	if m.is_empty():
		return
	var b: AABB = m[3]
	_node(m, at, turn)
	stood.append(Transform3D(Basis(Vector3.UP, turn), at) * b)
	if parts.size() < 2:
		return
	var top: float = float(t.tops.get(String(m[1]), b.end.y))
	for k in range(1, parts.size()):
		var it := _box_of(parts[k], r.randi() % 997)
		if it.is_empty():
			continue
		var x := ((k - 0.5) / (parts.size() - 1) - 0.5) * (b.size.x - 0.2)
		var p := Vector3(b.get_center().x + x + r.randf_range(-0.04, 0.04), top - (it[3] as AABB).position.y, b.get_center().z + r.randf_range(-0.05, 0.12))
		_node(it, at + Basis(Vector3.UP, turn) * p, turn + r.randf_range(-0.35, 0.35))


func _node(m: Array, at: Vector3, turn: float) -> void:
	var colors := {"a": _color(look.a), "b": _color(look.b), "cloth": _color(look.cloth), "wood": _color(look.wood)}
	var n: Node3D = Kit.node(m[0], m[1], m[2], colors, false, Vector2(100, 200))
	n.transform = Transform3D(Basis(Vector3.UP, turn), at)
	room.add_child(n)


## Pieces along a wall with whatever room is left spread between them.
func _line(s: String, side: String) -> void:
	var along := size.x if side in ["back", "sill"] else size.z - 0.5
	var list: Array = []
	var long := 0.0
	for w: String in _words(s):
		var m := _box_of(w.get_slice("+", 0), 0)
		if m.is_empty():
			continue
		var wide := (m[3] as AABB).size.x + 0.08
		if long + wide > along - 0.1:
			continue
		long += wide
		list.append([w, m[3], wide])
	var spare := along - 0.1 - long
	var u := -along * 0.5 + 0.05
	var shares: Array = []
	var sum := 0.0
	for k in list.size() + 1:
		shares.append(r.randf_range(0.2, 1.0))
		sum += float(shares[k])
	for k in list.size():
		u += spare * float(shares[k]) / sum
		var b: AABB = list[k][1]
		var mid := u + float(list[k][2]) * 0.5
		var cx := b.get_center().x
		match side:
			"back": _stand(list[k][0], Vector3(mid - cx, 0, -size.z + 0.02 - b.position.z), 0.0)
			"left": _stand(list[k][0], Vector3(-size.x * 0.5 + 0.02 - b.position.z, 0, -size.z * 0.5 - 0.2 - mid + cx), PI * 0.5)
			"right": _stand(list[k][0], Vector3(size.x * 0.5 - 0.02 + b.position.z, 0, -size.z * 0.5 - 0.2 + mid - cx), -PI * 0.5)
			"sill": _node(_box_of(list[k][0], r.randi() % 997), Vector3(mid - cx, 0.72, -0.14), r.randf_range(-0.4, 0.4))
		u += float(list[k][2])


## Things on a wall where nothing stands before them.
func _hang(s: String, side: String) -> void:
	var along := size.x if side == "back" else size.z - 0.6
	var hung: Array = []
	for w: String in _words(s):
		var id := w.get_slice("@", 0)
		var m := _box_of(id, r.randi() % 997)
		if m.is_empty():
			continue
		var b: AABB = m[3]
		var y := float(w.get_slice("@", 1)) if w.contains("@") else 1.62 + r.randf_range(-0.06, 0.1)
		for tries in 14:
			var u := r.randf_range(-0.5, 0.5) * (along - b.size.x - 0.1)
			var turn: float = {"back": 0.0, "left": PI * 0.5, "right": -PI * 0.5}[side]
			var at: Vector3 = {"back": Vector3(u, y, -size.z + 0.015 - minf(b.position.z, 0.0)), "left": Vector3(-size.x * 0.5 + 0.015 - minf(b.position.z, 0.0), y, -size.z * 0.5 - 0.2 - u),
				"right": Vector3(size.x * 0.5 - 0.015 + minf(b.position.z, 0.0), y, -size.z * 0.5 - 0.2 + u)}[side]
			var here := (Transform3D(Basis(Vector3.UP, turn), at) * b).grow(0.04)
			if stood.any(func(o: AABB) -> bool: return o.intersects(here)):
				continue
			_node(m, at, turn)
			stood.append(here)
			break
