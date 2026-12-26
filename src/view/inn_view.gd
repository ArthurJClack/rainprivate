extends Node3D
## What tells the rooms of a hotel apart (src/economy/inn.gd): a number beside every door, a card on the handle of those who sleep, and a
## suitcase on the rack where somebody stays, open once somebody has been through it. And the cart of whoever cleans (src/economy/maids.gd).

const Origin := preload("res://src/world/origin.gd")
const Inn := preload("res://src/economy/inn.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Materials := preload("res://src/view/materials.gd")
const Cost := preload("res://src/core/cost.gd")
const SEES := 26.0                 # m
const BRASS := Color(0.42, 0.33, 0.14)
const HIDES := [Color(0.16, 0.06, 0.03), Color(0.03, 0.05, 0.09), Color(0.05, 0.05, 0.05), Color(0.2, 0.13, 0.06), Color(0.05, 0.1, 0.06), Color(0.24, 0.03, 0.03)]

var world: Origin
var inn: Inn
var tags: Array = []               # the cards on the handles
var _on: Dictionary = {}           # Room -> {node, looks}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Materials.prepare()
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for r: Rooms.Room in _on:
			_stand(r))


func _stand(r: Rooms.Room) -> void:
	(_on[r].node as Node3D).transform = Transform3D(Basis(Vector3.UP, r.yaw), world.from_world(r.at.x, r.at.y, r.at.z))


func _process(_delta: float) -> void:
	var t0 := Cost.begin()
	var eye := get_viewport().get_camera_3d()
	if eye == null or Engine.get_process_frames() % 6 != 0:
		return
	var w := world.to_world(eye.global_position)
	var from := Vector3(w[0], w[1], w[2])
	var inside: Dictionary = inn.vault.burglary.inside.live
	for r: Rooms.Room in _on.keys():
		if not inside.has(r) or not r.holds(from):
			(_on[r].node as Node).queue_free()
			_on.erase(r)
	for r: Rooms.Room in inside:
		if Inn.rooms(r).is_empty() or not r.holds(from):
			continue
		var s: Object = inn.vault.burglary.state(r)
		var night := Clock.hour() >= 22 or Clock.hour() < 9
		var looks := [inn.full.get(r.door, [0])[0], s.taken if s != null else 0, night]
		if _on.has(r) and _on[r].looks == looks:
			continue
		if _on.has(r):
			(_on[r].node as Node).queue_free()
		_on[r] = {"node": _made(r, int(looks[1]), night), "looks": looks}
		_stand(r)
	for c: Object in inn.maids.carts.values():
		var body: Node3D = c.body
		if not body.has_meta(&"drawn"):
			body.set_meta(&"drawn", true)
			body.add_child(_cart())
	for t: Variant in tags:            # it swings with its door, so it is gone while that is open
		if is_instance_valid(t):
			(t as Node3D).visible = absf(inn.vault.holdup.doors.list[int((t as Node).get_meta("leaf"))].angle) < 0.03
	Cost.end(&"inn_view", t0)


func _made(r: Rooms.Room, gone: int, night: bool) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var m := Merge.new()
	tags = tags.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not (t as Node).is_queued_for_deletion())
	var all := Inn.rooms(r)
	for k in all.size():
		var d: Array = r.row.doors[all[k].door]
		var at := Vector3(float(d[1]) - 0.17, float(d[4]) + 1.55, float(d[2]) - 0.066)
		_box(m, Vector3(0.2, 0.12, 0.012), at, BRASS)
		var l := Label3D.new()
		l.text = str(int(all[k].no))
		l.font_size = 40
		l.outline_size = 0
		l.pixel_size = 0.0021
		l.modulate = Color(0.03, 0.025, 0.02)
		l.shaded = true
		l.position = at + Vector3.FORWARD * 0.008
		l.rotation.y = PI
		l.visibility_range_end = SEES
		n.add_child(l)
		if not inn.taken(r, k):
			continue
		if night:                      # do not disturb, from the handle
			var tag := Merge.new()
			_box(tag, Vector3(0.085, 0.2, 0.004), Vector3.DOWN * 0.1, Color(0.35, 0.03, 0.03))
			_box(tag, Vector3(0.06, 0.022, 0.005), Vector3(0, -0.13, -0.001), Color(0.7, 0.68, 0.6))
			_box(tag, Vector3(0.045, 0.012, 0.005), Vector3(0, -0.16, -0.001), Color(0.7, 0.68, 0.6))
			var h := _drawn(tag)
			h.position = Basis(Vector3.UP, -r.yaw) * ((inn.vault.holdup.doors.handle(Inn.leaf(r, k)) as Vector3) - r.at) + Vector3(0, 0.02, -0.085)
			h.position.y = float(d[4]) + 1.0
			h.set_meta("leaf", Inn.leaf(r, k))
			n.add_child(h)
			tags.append(h)
	for i in (r.row.loot as Array).size():
		var x: Array = r.row.loot[i]
		if x[3] != "suitcase":
			continue
		var k := Inn.room_at(r, r.spot([x[0], x[1], x[2]]))
		if k >= 0 and inn.taken(r, k):
			_case(m, Vector3(x[0], float(x[1]) - 0.15, x[2]), hash([r.id, k]), gone & (1 << i) != 0, signf(float(x[0]) - (float(all[k].at[0]) + float(all[k].at[1])) * 0.5))
	n.add_child(_drawn(m))
	return n


static func _drawn(m: Merge) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for part: Dictionary in m.commit():
		for x: Array in part.surfaces:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x[1])
			mesh.surface_set_material(mesh.get_surface_count() - 1, Materials.named(x[0]))
	var q := MeshInstance3D.new()
	q.mesh = mesh
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.visibility_range_end = SEES
	return q


static func _box(m: Merge, size: Vector3, at: Vector3, c: Color) -> void:
	m.box(&"paint", Merge.Class.PROPS, size, Transform3D(Basis(), at), c)


## Clean towels on it, a sack for the others at one end, bottles, rolls, and everything else a room runs out of.
static func _cart() -> MeshInstance3D:
	var m := Merge.new()
	var steel := Color(0.34, 0.35, 0.37)
	var white := Color(0.78, 0.77, 0.73)
	for x: float in [-0.30, 0.44]:
		for z: float in [-0.2, 0.2]:
			_box(m, Vector3(0.025, 0.9, 0.025), Vector3(x, 0.55, z), steel)
			_box(m, Vector3(0.09, 0.09, 0.035), Vector3(x, 0.05, z), Color(0.04, 0.04, 0.04))
	for y: float in [0.14, 0.46, 0.8]:
		_box(m, Vector3(0.78, 0.025, 0.43), Vector3(0.07, y, 0), Color(0.42, 0.40, 0.36))
	for y: float in [0.9, 0.98]:       # a rail round the top
		for z: float in [-0.21, 0.21]:
			_box(m, Vector3(0.76, 0.014, 0.014), Vector3(0.07, y, z), steel)
	_box(m, Vector3(0.03, 0.03, 0.4), Vector3(0.5, 0.93, 0), steel)
	# The sack hangs at the end, over a hoop.
	_box(m, Vector3(0.2, 0.62, 0.38), Vector3(-0.42, 0.5, 0), Color(0.10, 0.16, 0.24))
	_box(m, Vector3(0.22, 0.03, 0.4), Vector3(-0.42, 0.82, 0), steel)
	_box(m, Vector3(0.16, 0.06, 0.3), Vector3(-0.42, 0.85, 0.01), white * 0.85)
	m.box(&"paint", Merge.Class.PROPS, Vector3(0.12, 0.05, 0.2), Transform3D(Basis(Vector3(0, 1, 0.3).normalized(), 0.7), Vector3(-0.4, 0.88, -0.05)), white * 0.9)
	# Sheets below, bath towels in the middle, small ones on top.
	for k in 5:
		_box(m, Vector3(0.34, 0.045, 0.36), Vector3(-0.1, 0.177 + k * 0.05, 0), white * (1.0 - 0.05 * (k % 2)))
		_box(m, Vector3(0.32, 0.045, 0.34), Vector3(0.27, 0.177 + k * 0.05, 0), Color(0.62, 0.57, 0.46) * (1.0 - 0.06 * (k % 2)))
	for x: float in [-0.14, 0.12, 0.35]:
		for k in 4 if x < 0.3 else 2:
			_box(m, Vector3(0.22, 0.055, 0.34), Vector3(x, 0.502 + k * 0.06, 0), white * (1.0 - 0.06 * (k % 2)))
	for k in 6:                        # rolls
		m.box(&"paint", Merge.Class.PROPS, Vector3(0.09, 0.1, 0.09), Transform3D(Basis(Vector3.UP, k * 0.4), Vector3(0.36 - 0.1 * (k % 2), 0.865, -0.12 + 0.11 * (k / 2))), white)
	for k in 4:
		var c: Color = [Color(0.08, 0.30, 0.45), Color(0.52, 0.36, 0.05), Color(0.10, 0.36, 0.14), Color(0.50, 0.10, 0.12)][k]
		_box(m, Vector3(0.055, 0.15, 0.055), Vector3(-0.22 + 0.085 * k, 0.888, -0.14), c)
		_box(m, Vector3(0.025, 0.05, 0.045), Vector3(-0.22 + 0.085 * k, 0.985, -0.145), white)
	for k in 8:                        # little soaps
		_box(m, Vector3(0.05, 0.02, 0.035), Vector3(-0.22 + 0.075 * (k % 4), 0.823 + 0.02 * (k / 4), 0.1), [Color(0.62, 0.36, 0.30), Color(0.40, 0.52, 0.42)][k / 4])
	_box(m, Vector3(0.02, 1.15, 0.02), Vector3(0.49, 0.75, 0.17), Color(0.42, 0.28, 0.12))      # a broom
	_box(m, Vector3(0.05, 0.12, 0.24), Vector3(0.49, 0.2, 0.12), Color(0.50, 0.42, 0.20))
	return _drawn(m)


## On its rack, long side to the wall. wall: which way that is. Open, everything lies about.
static func _case(m: Merge, at: Vector3, seed_: int, open: bool, wall: float) -> void:
	var c: Color = HIDES[absi(seed_) % HIDES.size()]
	var trim := Color(0.45, 0.4, 0.3)
	if not open:
		_box(m, Vector3(0.4, 0.2, 0.62), at + Vector3(0, 0.1, 0), c)
		for k: float in [-0.19, 0.19]:
			_box(m, Vector3(0.408, 0.208, 0.035), at + Vector3(0, 0.1, k), c * 0.5)
		_box(m, Vector3(0.03, 0.03, 0.14), at + Vector3(-wall * 0.21, 0.12, 0), trim)
		for k: float in [-0.12, 0.12]:
			_box(m, Vector3(0.012, 0.03, 0.025), at + Vector3(-wall * 0.203, 0.15, k), trim)
		return
	_box(m, Vector3(0.4, 0.1, 0.62), at + Vector3(0, 0.05, 0), c)
	_box(m, Vector3(0.06, 0.4, 0.62), at + Vector3(wall * 0.19, 0.28, 0), c)
	_box(m, Vector3(0.36, 0.02, 0.58), at + Vector3(0, 0.1, 0), Color(0.3, 0.27, 0.22))
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	for k in 7:
		var cloth := Color.from_hsv(dice.randf(), dice.randf_range(0.1, 0.5), dice.randf_range(0.12, 0.6))
		m.box(&"paint", Merge.Class.PROPS, Vector3(0.18, 0.025, 0.22), Transform3D(Basis(Vector3.UP, dice.randf() * 3.0), at + Vector3(dice.randf_range(-0.22, 0.08), 0.12 + 0.012 * k, dice.randf_range(-0.22, 0.22))), cloth)
