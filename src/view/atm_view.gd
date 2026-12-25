extends Node3D
## The cash machines beside the doors (src/economy/cash.gd): a steel box against the wall with a lit screen, keys, a slot and
## an eye above it, and what lies where somebody died: bills and a wallet. Only the nearest; each machine is one mesh for the
## body and one for what glows. Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Cash := preload("res://src/economy/cash.gd")
const Persist := preload("res://src/core/persist.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const MOST := 10
const FAR := 90.0                  # m
const TEAL := Color(0.02, 0.17, 0.16)
const GREY := Color(0.17, 0.18, 0.18)
const DARK := Color(0.02, 0.022, 0.025)

var world: Origin
var cash: Cash
var left: Persist
var night := 0.0
var _nodes: Array[Node3D] = []
var _screens: Array[Label3D] = []
var _of: Array[int] = []           # which machine each is, -1: none
var _money: Dictionary = {}        # number of a thing -> Node3D
var _wait := 0.0
var _keys: AudioStreamPlayer3D
var _bills: AudioStreamPlayer3D
static var _body: ArrayMesh
static var _glow: ArrayMesh


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _body == null:
		_make()
	for k in MOST:
		var n := MeshInstance3D.new()
		n.mesh = _body
		var g := MeshInstance3D.new()
		g.mesh = _glow
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(g)
		n.add_child(_text("CASH", 64, 0.0021, Vector3(0, 1.455, 0.206), Color(0.9, 0.93, 0.88)))
		n.add_child(_text("CEDAR FEDERAL", 30, 0.0011, Vector3(0, 0.62, 0.251), Color(0.45, 0.6, 0.56)))
		var s := _text("", 34, 0.00105, Vector3(0, 1.19, 0.157), Color(0.75, 0.95, 0.85))
		n.add_child(s)
		var light := OmniLight3D.new()
		light.light_color = Color(0.7, 0.95, 0.9)
		light.light_energy = 0.5
		light.omni_range = 2.2
		light.position = Vector3(0, 1.3, 0.55)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 22.0
		light.distance_fade_length = 8.0
		n.add_child(light)
		n.visible = false
		add_child(n)
		_nodes.append(n)
		_screens.append(s)
		_of.append(-1)
	_keys = _speaker(Locks._wav(0.09, func(t: float, _d: RandomNumberGenerator) -> float: return sin(t * TAU * 1240.0) * 0.4 * clampf((0.07 - t) * 60.0, 0.0, 1.0)))
	_bills = _speaker(Locks._wav(0.9, func(t: float, d: RandomNumberGenerator) -> float: return d.randf_range(-0.35, 0.35) * absf(sin(t * TAU * 9.0)) * clampf((0.85 - t) * 8.0, 0.0, 1.0)))
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_wait = 0.0
		for n: int in _money:
			(_money[n] as Node3D).position = _local(left.things[n].at))
	cash.used.connect(func(n: int) -> void:
		_wait = 0.0
		_say(_keys, cash.all[n].at))
	cash.noted.connect(func(t: String) -> void:
		if t.begins_with("$") and (t.ends_with(" OUT") or t.contains(" IN")) and not cash.board.is_empty():
			_say(_bills, cash.players.mine().at()))


func _text(t: String, size: int, pixel: float, at: Vector3, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = size
	l.outline_size = 0
	l.pixel_size = pixel
	l.position = at
	l.modulate = c
	l.visibility_range_end = 30.0
	return l


func _speaker(of: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = of
	p.bus = &"SFX"
	p.unit_size = 1.5
	p.max_distance = 16.0
	add_child(p)
	return p


func _say(p: AudioStreamPlayer3D, at: Vector3) -> void:
	p.position = _local(at + Vector3.UP)
	p.play()


func _local(at: Vector3) -> Vector3:
	return world.from_world(at.x, at.y, at.z)


## `eye` in world coordinates.
func update(delta: float, eye: Vector3) -> void:
	var t0 := Cost.begin()
	_lying()
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		var near: Array = []
		for a in cash.all:
			var d := a.at.distance_squared_to(eye)
			if d < FAR * FAR:
				near.append([d, a.n])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for k in MOST:
			_nodes[k].visible = k < near.size()
			_of[k] = -1
			if k >= near.size():
				continue
			var a := cash.all[int(near[k][1])]
			_of[k] = a.n
			_nodes[k].transform = Transform3D(Basis(Vector3.UP, a.yaw), _local(a.at))
			_screens[k].text = "ONE MOMENT" if cash.busy.has(a.n) else ("INSERT CARD\n\n%s" % ("NO FEE" if a.branch else "$%d FEE" % int(Cash.table().atm.fee)))
	Cost.end(&"atm_view", t0)


## What lies about.
func _lying() -> void:
	for n: int in _money.keys():
		if not left.things.has(n):
			(_money[n] as Node).queue_free()
			_money.erase(n)
	if left.things.size() == 0:
		return
	for n: int in left.things:
		if left.things[n].k == "money" and not _money.has(n):
			_money[n] = _spread(n, left.things[n])


func _spread(n: int, t: Dictionary) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = _local(t.at)
	root.rotation.y = float(t.yaw)
	var dice := RandomNumberGenerator.new()
	dice.seed = n
	Locks._box(root, Vector3(0.11, 0.022, 0.09), Vector3(0, 0.012, 0), Color(0.07, 0.035, 0.018))
	for k in clampi(int(t.sum) / 60, 1, 26):
		var far := sqrt(dice.randf()) * 0.62
		var a := dice.randf() * TAU
		var bill := Locks._box(root, Vector3(0.156, 0.0015, 0.066), Vector3(cos(a) * far, 0.004 + k * 0.0009, sin(a) * far), Color(0.30, 0.38, 0.27).darkened(dice.randf_range(0.0, 0.3)))
		bill.rotation = Vector3(dice.randf_range(-0.06, 0.06), dice.randf() * TAU, dice.randf_range(-0.06, 0.06))
	for k in mini(int(t.get("things", 0)), 6):
		var a := dice.randf() * TAU
		Locks._box(root, Vector3(dice.randf_range(0.06, 0.16), 0.05, dice.randf_range(0.06, 0.13)), Vector3(cos(a) * 0.4, 0.027, sin(a) * 0.4), Color.from_hsv(dice.randf(), 0.35, 0.25)).rotation.y = a
	return root


static func _make() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add(st, Vector3(0.62, 0.92, 0.50), Vector3(0, 0.46, 0), GREY)                       # the safe it is
	_add(st, Vector3(0.64, 0.06, 0.52), Vector3(0, 0.03, 0), DARK)
	_add(st, Vector3(0.62, 0.62, 0.36), Vector3(0, 1.24, -0.07), TEAL)
	_add(st, Vector3(0.05, 0.62, 0.14), Vector3(-0.285, 1.24, 0.16), TEAL)                # cheeks, against looks from the side
	_add(st, Vector3(0.05, 0.62, 0.14), Vector3(0.285, 1.24, 0.16), TEAL)
	_add(st, Vector3(0.62, 0.05, 0.16), Vector3(0, 1.545, 0.15), TEAL)
	_add(st, Vector3(0.40, 0.29, 0.02), Vector3(0, 1.19, 0.115), DARK)                    # round the screen
	_add(st, Vector3(0.05, 0.035, 0.03), Vector3(0.18, 1.375, 0.115), DARK)               # the eye
	# The desk with the keys on it, tilted to whoever stands there.
	var tilt := Basis(Vector3.RIGHT, 0.42)
	_add(st, Vector3(0.54, 0.03, 0.22), Vector3(0, 0.945, 0.17), Color(0.10, 0.11, 0.11), tilt)
	for y in 4:
		for x in 3:
			_add(st, Vector3(0.026, 0.012, 0.022), Vector3(-0.15 + x * 0.034, 0.945, 0.17) + tilt * Vector3(0, 0.02, -0.055 + y * 0.032), Color(0.42, 0.43, 0.42), tilt)
	for y in 3:
		_add(st, Vector3(0.04, 0.012, 0.022), Vector3(-0.035, 0.945, 0.17) + tilt * Vector3(0, 0.02, -0.055 + y * 0.032), [Color(0.45, 0.04, 0.03), Color(0.5, 0.38, 0.04), Color(0.04, 0.32, 0.07)][y], tilt)
	_add(st, Vector3(0.20, 0.022, 0.03), Vector3(0.12, 0.945, 0.17) + tilt * Vector3(0, 0.014, 0.05), DARK, tilt)       # bills come out here
	_add(st, Vector3(0.09, 0.03, 0.03), Vector3(0.185, 1.0, 0.115), Color(0.05, 0.30, 0.10))                               # the card goes in here
	_add(st, Vector3(0.40, 0.18, 0.004), Vector3(0, 0.62, 0.251), Color(0.05, 0.09, 0.085))
	_body = st.commit()
	_body.surface_set_material(0, _look(0.0))
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add(st, Vector3(0.36, 0.25, 0.01), Vector3(0, 1.19, 0.125), Color(0.03, 0.16, 0.20))
	_add(st, Vector3(0.50, 0.12, 0.01), Vector3(0, 1.455, 0.125), Color(0.04, 0.42, 0.36))
	_glow = st.commit()
	_glow.surface_set_material(0, _look(1.0))


static func _look(shine: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.45
	m.metallic = 0.3 if shine == 0.0 else 0.0
	if shine > 0.0:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _add(st: SurfaceTool, size: Vector3, at: Vector3, c: Color, turn: Basis = Basis.IDENTITY) -> void:
	for f in 6:
		var n := Vector3.ZERO
		n[f / 2] = 1.0 if f % 2 == 0 else -1.0
		var u := Vector3(n.y, n.z, n.x)
		var v := n.cross(u)
		var p: Array[Vector3] = []
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(at + turn * ((n + u * k.x + v * k.y) * size * 0.5))
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(c)
			st.set_normal(turn * n)
			st.add_vertex(p[i])
