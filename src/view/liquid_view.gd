extends Node3D
## Puddles, soot, flames, and what a bang looks and sounds like (src/world/liquids.gd). Child of the floating origin.

const EVERYWHERE := AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)      # for MultiMeshes: or the engine works out their box anew each time one moves
const Origin := preload("res://src/world/origin.gd")
const Liquids := preload("res://src/world/liquids.gd")
const Spill := preload("res://src/world/spill.gd")
const GunView := preload("res://src/view/gun_view.gd")
const People := preload("res://src/view/people.gd")
const Eyes := preload("res://src/view/eyes.gd")
const Bone := preload("res://src/view/person_mesh.gd").B
const CLOTHES: Array[int] = [Bone.CHEST, Bone.HIPS, Bone.FORE_R, Bone.SHIN_L]      # where somebody on fire burns
const TONGUES := 260
const LAMPS := 3
const FAR := 130.0                 # m
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const OVER := 0.007                # m a puddle's picture lies over the road

var world: Origin
var liquids: Liquids
var guns: GunView
var people: People
var _shown: Dictionary = {}        # number of a pool -> [MeshInstance3D, its `changed` when last drawn, s, corner it is drawn from]
var _looks: Dictionary = {}        # kind -> material
var _fire: MultiMeshInstance3D
var _lamps: Array[OmniLight3D] = []
var _flash := 0.0
var _flash_at := Vector3.ZERO
var _time := 0.0
var _say := 0.0
var _puff := 0.0
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 1.0)
	quad.center_offset = Vector3(0, 0.46, 0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/render/flame.gdshader")
	mat.render_priority = 2            # over the puddle it stands in
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.custom_aabb = EVERYWHERE
	mm.instance_count = TONGUES
	mm.visible_instance_count = 0
	_fire = MultiMeshInstance3D.new()
	_fire.multimesh = mm
	_fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 200, 800))
	add_child(_fire)
	for i in LAMPS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.52, 0.17)
		l.omni_range = 13.0
		l.visible = false
		add_child(l)
		_lamps.append(l)
	liquids.boomed.connect(_boom)
	liquids.lighted.connect(func(at: Vector3) -> void: guns.sound.say("whoosh", at, -4.0, 5.0))
	liquids.dropped.connect(_drip)
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for s: Array in _shown.values():
			(s[0] as Node3D).position = _here(s[3]))


func _here(at: Vector3) -> Vector3:
	return world.from_world(at.x, at.y, at.z)


func update(delta: float, eye: Vector3) -> void:
	_time += delta
	for n: int in _shown.keys():
		if not liquids.pools.has(n):
			(_shown[n][0] as Node).queue_free()
			_shown.erase(n)
	var worst := 0.12                  # s: one puddle a frame gets a new picture, and none too often
	var next: Spill = null
	for p: Spill in liquids.pools.values():
		var s: Array = _shown.get(p.id, [])
		if s.is_empty():
			next = p if not p.squares.is_empty() else next
			worst = INF if next == p else worst
		elif int(s[1]) != p.changed and _time - float(s[2]) > worst:
			worst = _time - float(s[2])
			next = p
	if next != null:
		_draw(next)
	_burn(delta, eye)


func _look(kind: String) -> ShaderMaterial:
	if not _looks.has(kind):
		var row: Dictionary = Liquids.table.rows[kind]
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/render/liquid.gdshader")
		var c := Color(float(row.color[0]), float(row.color[1]), float(row.color[2])).srgb_to_linear()
		m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
		m.set_shader_parameter("clearness", float(row.clear))
		m.set_shader_parameter("oily", 1.0 if kind in ["gas", "diesel", "oil"] else 0.0)
		m.render_priority = 1
		_looks[kind] = m
	return _looks[kind]


static func _put(corners: Dictionary, q: Vector2i, wet: float, soot: float, h: float) -> void:
	for k in 4:
		var c := q + Vector2i(k & 1, k >> 1)
		var x: Array = corners.get(c, [])
		if x.is_empty():
			corners[c] = [wet, soot, h, 1]
		else:
			x[0] += wet
			x[1] += soot
			x[2] += h
			x[3] += 1


## A square of the grid is two triangles; what lies at a corner is the mean of the four around it.
func _draw(p: Spill) -> void:
	var s: Array = _shown.get(p.id, [])
	if s.is_empty():
		var m := MeshInstance3D.new()
		m.mesh = ArrayMesh.new()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = FAR
		add_child(m)
		var zero := Vector3(p.squares[0].x * Spill.SIDE, p.high[0] / 1000.0, p.squares[0].y * Spill.SIDE)
		m.position = _here(zero)
		s = [m, 0, 0.0, zero]
		_shown[p.id] = s
	s[1] = p.changed
	s[2] = _time
	var from: Vector3 = s[3]
	var full := float(p.film) * 0.75
	var corners: Dictionary = {}       # corner -> [what lies there, soot, height, how many]
	var all: Array[Vector2i] = []
	var rim: Dictionary = {}           # squares around it that it never looked at: the picture runs out over them
	for i in p.squares.size():
		var q := p.squares[i]
		var h := p.high[i] / 1000.0
		_put(corners, q, minf(p.ml[i] / full, 1.0), float(p.burnt[i]), h)
		all.append(q)
		if p.ml[i] > 0 or p.burnt[i]:
			for d in AROUND:
				if not p.index.has(q + d) and not rim.has(q + d):
					rim[q + d] = h
	for q: Vector2i in rim:
		_put(corners, q, 0.0, 0.0, rim[q])
		all.append(q)
	# Once more over the neighbors, or its edge goes in steps.
	var soft: Dictionary = {}
	for c: Vector2i in corners:
		var a := float(corners[c][0]) * 0.75
		for d: Vector2i in Spill.NEXT:
			if corners.has(c + d):
				a += float(corners[c + d][0]) * 0.25
		soft[c] = a / 7.0
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var num: Dictionary = {}
	for c: Vector2i in corners:
		var x: Array = corners[c]
		num[c] = at.size()
		at.append(Vector3(c.x * Spill.SIDE - from.x, x[2] / x[3] - from.y + OVER, c.y * Spill.SIDE - from.z))
		uv.append(Vector2(fposmod(c.x * Spill.SIDE, 256.0), fposmod(c.y * Spill.SIDE, 256.0)))
		col.append(Color(soft[c], x[1] / 4.0, 0))
	var tri := PackedInt32Array()
	for q in all:
		var a: int = num[q]
		var b: int = num[q + Vector2i(1, 0)]
		var c: int = num[q + Vector2i(0, 1)]
		var d: int = num[q + Vector2i(1, 1)]
		if col[a].r + col[b].r + col[c].r + col[d].r + col[a].g + col[b].g + col[c].g + col[d].g > 0.01:
			tri.append_array([a, b, c, b, d, c])
	var mesh: ArrayMesh = (s[0] as MeshInstance3D).mesh
	mesh.clear_surfaces()
	if tri.is_empty():
		return
	var up := PackedVector3Array()
	up.resize(at.size())
	up.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = tri
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _look(p.kind))


# ------------------------------------------------------------------------------------------------------------------- fire
func _burn(delta: float, eye: Vector3) -> void:
	var mm := _fire.multimesh
	var n := 0
	var many := liquids.flames.size() > 24     # a big fire needs fewer, larger tongues
	var groups: Dictionary = {}        # 4 m of the world -> [sum of places, how many]
	for c: Vector2i in liquids.flames:
		if n >= TONGUES:
			break
		var f: Array = liquids.flames[c]
		var p: Spill = f[0]
		var i := int(f[1])
		var h := hash(c)
		if many and (c.x + c.y) & 1:
			continue
		var at := Vector3((c.x + 0.25 + (h & 255) / 510.0) * Spill.SIDE, p.high[i] / 1000.0, (c.y + 0.25 + (h >> 8 & 255) / 510.0) * Spill.SIDE)
		var here := _here(at)
		if here.distance_squared_to(eye) > FAR * FAR:
			continue
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, here))
		mm.set_instance_custom_data(n, Color((h >> 16 & 255) / 255.0, clampf(p.ml[i] / 500.0 + (0.5 if many else 0.0) + (h >> 24 & 63) / 160.0, 0.0, 1.6), 0, 0))
		n += 1
		var g: Array = groups.get_or_add(Vector2i(c.x >> 3, c.y >> 3), [Vector3.ZERO, 0])
		g[0] += here
		g[1] += 1
	for id: int in people.shown:
		(people.shown[id] as People.Person).burns = false
	for id: int in liquids.torches:
		var who: People.Person = people.shown.get(id)
		if who == null:
			continue
		who.burns = true
		for k in CLOTHES.size():
			if n < TONGUES:
				var on := who.transform * who.skel.get_bone_global_pose(CLOTHES[k]).origin
				mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, on + Vector3(_wave(id + k), 0.0, _wave(id + k + 9)) * 0.3 + Vector3.DOWN * 0.08))
				mm.set_instance_custom_data(n, Color(fmod(id * 0.37 + k * 0.31, 1.0), 0.1, 0, 0))
				n += 1
	mm.visible_instance_count = n
	var list := groups.values()
	list.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	_flash = maxf(_flash - delta * 3.2, 0.0)
	for k in LAMPS:
		var l := _lamps[k]
		var g: Array = list[k] if k < list.size() else []
		if k == 0 and _flash > 0.02:
			l.position = _here(_flash_at) + Vector3.UP * 1.5
			l.omni_range = 34.0
			l.light_energy = 9.0 * _flash
			l.visible = true
			continue
		l.visible = not g.is_empty()
		if l.visible:
			l.omni_range = 13.0
			l.position = (g[0] as Vector3) / float(g[1]) + Vector3.UP * 0.9
			l.light_energy = minf(0.9 + int(g[1]) * 0.13, 2.8) * (0.84 + 0.16 * sin(_time * 17.0 + k * 2.0) * sin(_time * 7.3 + k))
	_puff -= delta
	_say -= delta
	if list.is_empty():
		return
	if _puff <= 0.0:
		_puff = 0.11
		var g: Array = list[_dice.randi() % list.size()]
		var at := (g[0] as Vector3) / float(g[1]) + Vector3(_dice.randf_range(-0.9, 0.9), 1.1, _dice.randf_range(-0.9, 0.9))
		guns._bit(at, Vector3(_dice.randf_range(-0.3, 0.3), _dice.randf_range(1.6, 2.6), _dice.randf_range(-0.3, 0.3)), 0.7, 2.6 + minf(int(g[1]) * 0.05, 1.2), _dice.randf_range(3.6, 5.6), Color(0.075, 0.071, 0.068, 0.5), 0.0, _dice.randf_range(-1.1, -0.6))
		guns._bit(at, Vector3(_dice.randf_range(-0.8, 0.8), _dice.randf_range(1.5, 3.5), _dice.randf_range(-0.8, 0.8)), 0.02, 0.0, 0.9, Color(4.0, 1.5, 0.3, 1.0), 1.0, -0.05)
	if _say <= 0.0:
		_say = _dice.randf_range(0.22, 0.4)
		var g: Array = list[0]
		var w := world.to_world((g[0] as Vector3) / float(g[1]))
		guns.sound.say("fire", Vector3(w[0], w[1], w[2]), -13.0 + minf(int(g[1]) * 0.3, 9.0), 3.0, _dice.randf_range(0.8, 1.2))


func _wave(k: int) -> float:
	return sin(_time * 5.0 + k * 1.7) * 0.12


func _boom(at: Vector3, power: float) -> void:
	_flash = 1.0
	_flash_at = at
	var here := _here(at)
	for i in 26:
		var way := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(0.1, 1.2), _dice.randf_range(-1, 1)).normalized()
		guns._bit(here + way * 0.5, way * _dice.randf_range(3.0, 8.0) * power, 1.2 * power, 3.6 * power, _dice.randf_range(0.7, 1.4), Color(1.5, 0.36, 0.03, 1.0), 1.0, -0.45)
	for i in 22:
		var way := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(0.2, 1.4), _dice.randf_range(-1, 1)).normalized()
		var gray := _dice.randf_range(0.035, 0.13)      # all of one black would be a ball without folds
		guns._bit(here + way * 0.8, way * _dice.randf_range(1.5, 5.5) * power, 0.9 * power, 3.2 * power, _dice.randf_range(2.6, 6.5), Color(gray, gray * 0.95, gray * 0.9, 0.58), 0.0, -0.6, -INF, 0, _dice.randf_range(0.2, 0.7))
	for i in 34:
		var way := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(0.2, 1.5), _dice.randf_range(-1, 1)).normalized()
		guns._bit(here, way * _dice.randf_range(8.0, 19.0) * power, 0.05, 0.0, _dice.randf_range(0.7, 1.8), Color(3.0, 1.0, 0.12, 1.0), 1.0, 1.0)
	guns.sound.say("boom", at, 3.0, 46.0 * power, 1.0 if power >= 1.0 else 1.25)
	guns.sound.say("tail_" + guns.sound.place(at), at, 0.0, 40.0, 0.6)
	var cam := get_viewport().get_camera_3d() as Eyes
	if cam != null:
		cam.shake = maxf(cam.shake, clampf(26.0 * power / maxf(cam.position.distance_to(here), 4.0), 0.0, 4.0))


func _drip(kind: String, at: Vector3, high: float) -> void:
	var here := _here(at)
	if here.distance_squared_to(_eye()) > 2500.0:
		return
	var c: Array = Liquids.table.rows[kind].color
	for i in 3:
		guns._bit(here + Vector3(_dice.randf_range(-0.04, 0.04), high * _dice.randf_range(0.3, 1.0), _dice.randf_range(-0.04, 0.04)), Vector3(_dice.randf_range(-0.2, 0.2), -0.6, _dice.randf_range(-0.2, 0.2)), 0.035, 0.0, 0.3, Color(float(c[0]), float(c[1]), float(c[2]), 0.9), 0.0, 1.0)


func _eye() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.position if cam != null else Vector3.INF
