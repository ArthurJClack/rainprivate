extends Node3D
## What boats one steers do to the water: the sea stays out of their open hulls, foam trails behind them, spray flies from the
## bow and when they come down hard. The boats themselves are src/view/boat_view.gd's. Child of the floating origin.
## docs/systems/skiffs.md

const Origin := preload("res://src/world/origin.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Models := preload("res://src/vehicles/models.gd")
const Sea := preload("res://src/world/sea.gd")
const SeaView := preload("res://src/view/sea_view.gd")
const BoatsView := preload("res://src/view/boats_view.gd")
const BoatMesh := preload("res://src/view/boat_mesh.gd")
const TireFx := preload("res://src/view/tire_fx.gd")
const Cost := preload("res://src/core/cost.gd")
const DRY := 8                       # hulls the sea keeps out of, the nearest ones
const INSIDE := 220.0                # m one can still see water in them from
const FAR := 450.0                   # m a wake is seen from
const KEEPS := 11.0                  # s foam lasts
const EVERY := 0.09                  # s between two points of it
const MOST := 90
const SHEETS := 120.0                # m one sees the water a bow throws aside from
# Foam by how far off it is: [up to m, drawn again every so many frames, every so many points, the waves under each edge]
const LEVELS := [[70.0, 1, 1, true], [180.0, 3, 2, false], [1e9, 9, 3, false]]

var world: Origin
var fleet: Fleet
var sea: SeaView
var fx: TireFx
var _trails: Dictionary = {}         # boat -> its foam, a MeshInstance3D with an ImmediateMesh
var _frame := 0
var _again := false                  # the origin moved: all of it anew
var _foam := ShaderMaterial.new()
var _ran: Dictionary = {}            # boat -> [[x, z, way x, way z, how strong, when, m so far, m wide, which one], ...]
var _throws: Dictionary = {}         # boat -> [how far off, its row, where it is], those close enough
var _owed: Dictionary = {}           # boat -> puffs
var _heard: Dictionary = {}          # boat -> its body, whose slams we listen to
var _time := 0.0
var _dice := RandomNumberGenerator.new()      # only to look at


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_again = true)
	_foam.shader = preload("res://src/render/foam.gdshader")


func update(delta: float, eye: Vector3) -> void:
	var t0 := Cost.begin()
	_time += delta
	var close: Array = []
	for id: int in fleet.cars.boats:       # never all the cars there are: this runs every frame, in the middle of town too
		if not fleet.cars.about.has(id):
			continue
		var r: Cars.Row = fleet.cars.boats[id]
		var xf := fleet.drawn(id)
		var d := xf.origin.distance_to(eye)
		if d < FAR:
			close.append([d, r, xf])
			_run(delta, r, xf, d)
	for id: int in _ran.keys():
		var list: Array = _ran[id]
		while not list.is_empty() and _time - float(list[0][5]) > KEEPS:
			list.pop_front()
		if list.is_empty() and not fleet.cars.about.has(id):
			_ran.erase(id)
			_owed.erase(id)
			_heard.erase(id)
			if _trails.has(id):
				(_trails[id] as Node).queue_free()
				_trails.erase(id)
	close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_keep_dry(close)
	_throws.clear()
	for c: Array in close:
		if float(c[0]) < SHEETS:
			_throws[(c[1] as Cars.Row).id] = c
	_draw(eye)
	Cost.end(&"skiffs_view", t0)


## Tells src/render/sea.gdshader where not to draw any water: inside these.
func _keep_dry(close: Array) -> void:
	if close.is_empty() or float(close[0][0]) > INSIDE:
		sea.hulls(0)
		return
	var rows := PackedVector4Array()
	var sizes := PackedVector4Array()
	var rails := PackedVector4Array()
	rows.resize(DRY * 3)
	sizes.resize(DRY)
	rails.resize(DRY)
	var n := 0
	for c: Array in close:
		if n >= DRY or float(c[0]) > INSIDE:
			break
		var r: Cars.Row = c[1]
		if r.look.size() > 22 and r.look[22] > 235:      # full to the rail: it is all sea
			continue
		var row := Models.row(r.model)
		var s: Dictionary = row.shape
		var into := (c[2] as Transform3D).affine_inverse()
		var b := into.basis
		rows[n * 3] = Vector4(b.x.x, b.y.x, b.z.x, into.origin.x)
		rows[n * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, into.origin.y + float(s.ride))
		rows[n * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, into.origin.z)
		sizes[n] = Vector4(float(s.width) * (0.5 if not row.boat.has("deck") else -0.5), s.nose, s.back, s.ride)
		var g := BoatMesh.girth(r.model)
		rails[n] = Vector4(row.boat.bow, s.belt, g.x, g.y)
		n += 1
	sea.hulls(n, rows, sizes, rails)


func _run(delta: float, r: Cars.Row, xf: Transform3D, away: float) -> void:
	if r.pulled != null:                 # on a trailer
		return
	var row := Models.row(r.model)
	var s: Dictionary = row.shape
	var v := Vector3(r.vel.x, 0.0, r.vel.z)
	var fast := v.length()
	var wide := float(s.width)
	var top := Sea.height(r.at.x, r.at.z)
	if r.at.y > top + 1.6 or r.at.y < top - 2.5:
		return
	var ahead := -xf.basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	var strong := clampf(fast / 9.0, 0.0, 1.0)
	if away < 60.0 and fast > 0.4:
		sea.stir(r.at + ahead * float(s.back) * -1.15, wide * 1.3, strong)
		if fast > 3.0:
			sea.stir(r.at + ahead * absf(float(s.nose)) * 0.4, wide * 1.6, strong * 0.55)
	var list: Array = _ran.get_or_add(r.id, [])
	if fast > 0.7 and (list.is_empty() or _time - float(list[-1][5]) >= EVERY):
		var stern := r.at - ahead * (float(s.back) + 0.1)
		var last := Vector2(stern.x, stern.z)
		var far := float(list[-1][6]) + last.distance_to(Vector2(list[-1][0], list[-1][1])) if not list.is_empty() else 0.0
		if not list.is_empty() and _time - float(list[-1][5]) > 0.6:
			list.clear()                 # it stood still in between
		list.append([stern.x, stern.z, ahead.x, ahead.z, strong * (0.25 if float(row.boat.planes) <= 0.0 else 1.0), _time, far, wide, int(list[-1][8]) + 1 if not list.is_empty() else 0])
		if list.size() > MOST:
			list.pop_front()
	if r.car == null or away > 90.0:
		return
	var b := r.car as Boat
	if _heard.get(r.id) != b:
		_heard[r.id] = b
		b.struck.connect(func(dv: float) -> void: splash(r, dv))
	if b.freeze and not b.tied and fast > 6.0 and _dice.randf() < delta * 0.7 * Sea.rough:      # somebody else's: that it slams we can only guess
		splash(r, 3.0)
	# What the bow throws aside, off the chines, and the plume the screws raise.
	var owed: PackedFloat32Array = _owed.get_or_add(r.id, PackedFloat32Array([0, 0]))
	if fast > 2.5 and float(row.boat.planes) > 0.0:
		var k := clampf(fast / float(row.boat.top), 0.0, 1.0)
		owed[0] += delta * lerpf(12.0, 46.0, k)
		while owed[0] >= 1.0:
			owed[0] -= 1.0
			var e := -1.0 if _dice.randf() < 0.5 else 1.0
			var z := lerpf(float(s.nose) * 0.45, float(s.back) * 0.35, clampf(b.planing + _dice.randf_range(-0.25, 0.1), 0.0, 1.0))
			var at := xf * Vector3(e * wide * 0.47, 0.0, z)
			at.y = world.from_world(0, Sea.height(r.at.x, r.at.z), 0).y + 0.05
			_spray(at, r.vel * 0.45 + side * e * _dice.randf_range(1.2, 2.4 + 2.6 * k) + Vector3.UP * _dice.randf_range(0.5, 1.2 + 1.3 * k), 0.7 + 0.7 * k)
		owed[1] += delta * absf(b.screw) * lerpf(6.0, 26.0, k)
		while owed[1] >= 1.0:
			owed[1] -= 1.0
			var at := xf * Vector3(_dice.randf_range(-0.3, 0.3) * wide * 0.5, 0.0, float(s.back) + 0.7)
			at.y = world.from_world(0, Sea.height(r.at.x, r.at.z), 0).y
			_spray(at, r.vel * 0.2 + Vector3(_dice.randf_range(-0.7, 0.7), _dice.randf_range(0.8, 1.6 + 2.2 * k), _dice.randf_range(-0.7, 0.7)), 0.8 + 0.8 * k)
	elif b.oars() and absf(b.pull) > 0.3 and sin(b.stroke) > 0.55:
		owed[0] += delta * 9.0
		while owed[0] >= 1.0:
			owed[0] -= 1.0
			var e := -1.0 if _dice.randf() < 0.5 else 1.0
			var at := xf * Vector3(e * (wide * 0.5 + 1.35), 0.0, float(row.boat.helm[2]) - 0.5 * cos(b.stroke))
			at.y = world.from_world(0, Sea.height(r.at.x, r.at.z), 0).y + 0.02
			_spray(at, Vector3(_dice.randf_range(-0.6, 0.6), _dice.randf_range(0.5, 1.3), _dice.randf_range(-0.6, 0.6)), 0.3)
	_owed[r.id] = owed


## A handful of drops, and the mist round them.
func _spray(at: Vector3, vel: Vector3, big: float) -> void:
	for i in 3:
		fx.puff(at + Vector3(_dice.randf_range(-0.1, 0.1), 0.0, _dice.randf_range(-0.1, 0.1)) * big, vel * _dice.randf_range(0.7, 1.25) + Vector3(_dice.randf_range(-0.4, 0.4), _dice.randf_range(0.0, 0.7), _dice.randf_range(-0.4, 0.4)), Color(0.66, 0.72, 0.73, 0.75), _dice.randf_range(0.02, 0.055), 0.0, _dice.randf_range(0.35, 0.7), 1.0, 0.5)
	fx.puff(at, vel * 0.8, Color(0.60, 0.65, 0.66, 0.26), 0.14 * big + 0.05, 1.0 * big, _dice.randf_range(0.4, 0.8), 0.4)


## It came down on the water.
func splash(r: Cars.Row, dv: float) -> void:
	if r.car == null or not is_inside_tree():
		return
	var s: Dictionary = Models.row(r.model).shape
	var xf := fleet.drawn(r.id)
	for i in clampi(int(dv * 5.0), 6, 34):
		var e := -1.0 if i % 2 == 0 else 1.0
		var at := xf * Vector3(e * float(s.width) * 0.45, -0.1, _dice.randf_range(float(s.nose) * 0.7, float(s.back) * 0.3))
		_spray(at, r.vel * 0.5 + xf.basis.x * e * _dice.randf_range(1.5, 1.5 + dv) + Vector3.UP * _dice.randf_range(0.6, 0.8 + dv * 0.55), 1.3)


## Something heavy goes in: a ring of drops, and one jet from the middle a moment later. at: local.
func plunge(at: Vector3) -> void:
	for i in 14:
		var a := TAU * i / 14.0
		var out := Vector3(cos(a), 0, sin(a))
		_spray(at + out * 0.3, out * _dice.randf_range(0.9, 1.7) + Vector3.UP * _dice.randf_range(1.4, 2.6), 1.1)
	for i in 5:
		_spray(at, Vector3(_dice.randf_range(-0.3, 0.3), _dice.randf_range(2.6, 3.9), _dice.randf_range(-0.3, 0.3)), 1.4)


## The foam behind them: the wash in the middle, and the two arms that run out from the stern. What is far off is drawn more
## seldom and coarser: a harbor full of boats must not cost more than the one beside us.
func _draw(eye: Vector3) -> void:
	_frame += 1
	for id: int in _ran:
		var list: Array = _ran[id]
		var n: MeshInstance3D = _trails.get(id)
		if n == null:
			if list.size() < 3:
				continue
			n = MeshInstance3D.new()
			n.mesh = ImmediateMesh.new()
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.extra_cull_margin = 30.0
			add_child(n)
			_trails[id] = n
		var trail := n.mesh as ImmediateMesh
		if list.size() < 3:
			trail.clear_surfaces()
			continue
		var level: Array = LEVELS[0]
		var away := minf(eye.distance_to(world.from_world(list[-1][0], 0.0, list[-1][1])), eye.distance_to(world.from_world(list[0][0], 0.0, list[0][1])))
		for l: Array in LEVELS:
			level = l
			if away < float(l[0]):
				break
		if not _again and (_frame + id) % int(level[1]) != 0:
			continue
		trail.clear_surfaces()
		var wide := float(list[-1][7])
		for way: Array in [[0.0, 0.0, wide * 0.46, 0.16, 1.0], [wide * 0.42, 1.0, 0.30, 0.12, 0.8], [-wide * 0.42, -1.0, 0.30, 0.12, 0.8]]:
			_ribbon(trail, list, way, int(level[2]), bool(level[3]))
		if _throws.has(id):
			_sheets(trail, _throws[id][1], _throws[id][2])
	_again = false


## Four points across, the outer two clear: thin toward its edges.
func _ribbon(trail: ImmediateMesh, list: Array, way: Array, step: int, fine: bool) -> void:
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var clear := PackedFloat32Array()
	var last := list.size() - 1
	for i in range(last, -1, -1):
		var x: Array = list[i]
		if i != last and i != 0 and int(x[8]) % step != 0:
			continue
		var ago := _time - float(x[5])
		var side := Vector3(-float(x[3]), 0.0, float(x[2]))
		var mid := Vector3(x[0], 0.0, x[1]) + side * (float(way[0]) + float(way[1]) * minf(ago * 0.85, 7.0))
		var half := float(way[2]) + float(way[3]) * ago
		var y := Sea.height(mid.x, mid.z) + (0.04 if fine else 0.09)
		for k: float in [-1.0, -0.45, 0.45, 1.0]:
			var q := mid + side * half * k
			at.append(world.from_world(q.x, Sea.height(q.x, q.z) + 0.04 if fine and half > 0.7 else y, q.z))
			uv.append(Vector2(k * half + float(way[1]) * 7.0, float(x[6])))
		clear.append(float(way[4]) * float(x[4]) * smoothstep(KEEPS, 1.0, ago) * smoothstep(0.0, 0.1, ago + 0.06))
	for part in 3:
		trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
		trail.surface_set_normal(Vector3.UP)
		for i in clear.size():
			for e in 2:
				var k := part + e
				trail.surface_set_color(Color(0.8, 0.86, 0.86, clear[i] if k == 1 or k == 2 else 0.0))
				trail.surface_set_uv(uv[i * 4 + k])
				trail.surface_add_vertex(at[i * 4 + k])
		trail.surface_end()


## The water a hull pushes out of its way: a sheet from where it meets the sea back past the stern on either side, that rises, curls
## over and falls apart. The more it planes, the further back it starts.
func _sheets(trail: ImmediateMesh, r: Cars.Row, xf: Transform3D) -> void:
	var row := Models.row(r.model)
	var fast := Vector2(r.vel.x, r.vel.z).length()
	if r.pulled != null or fast < 2.0 or float(row.boat.planes) <= 0.0:
		return
	var sea_y := Sea.height(r.at.x, r.at.z)
	var s: Dictionary = row.shape
	if r.at.y > sea_y + 0.9 or r.at.y < sea_y - 2.0:      # it flies, or it sinks
		return
	var k := clampf(fast / float(row.boat.top), 0.0, 1.0)
	var nose := float(s.nose)
	var back := float(s.back)
	var half := float(s.width) * 0.47
	var from := lerpf(nose * 0.72, nose * 0.05, smoothstep(0.15, 0.75, k))
	var to := back + 0.6 + 2.2 * k
	var size := half * lerpf(0.35, 1.25, k)
	var strong := smoothstep(2.0, 6.0, fast)
	for e: float in [-1.0, 1.0]:
		var at := PackedVector3Array()
		var uv := PackedVector2Array()
		var thick := PackedFloat32Array()
		for i in 13:
			var u := i / 12.0
			var z := lerpf(from, to, u)
			var hull := half * clampf(sqrt(clampf((z - nose) / ((back - nose) * 0.42), 0.0, 1.0)), 0.25, 1.0)
			var flap := 0.85 + 0.3 * sin(_time * 11.0 + z * 2.3 + e) * sin(_time * 5.3 + z * 1.1)
			var up := size * smoothstep(0.0, 0.35, u) * (1.0 - 0.75 * smoothstep(0.45, 1.0, u)) * flap
			var out := size * (0.25 + 1.5 * u)
			for c: Array in [[0.0, -0.06], [0.30, 0.55], [0.68, 0.62], [1.0, 0.05]]:
				var q := xf * Vector3(e * (hull + out * float(c[0])), 0.0, z)
				q.y = world.from_world(0.0, sea_y, 0.0).y + up * float(c[1])
				at.append(q)
				uv.append(Vector2(float(c[0]) * out * 1.4 + e * 9.0, z * 0.55 - _time * fast * 0.35))
			thick.append(strong * smoothstep(0.0, 0.08, u) * smoothstep(1.0, 0.45, u))
		for part in 3:
			trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
			trail.surface_set_normal(Vector3.UP)
			for i in thick.size():
				for x in 2:
					var c := part + x
					trail.surface_set_color(Color(0.8, 0.86, 0.86, thick[i] * [1.0, 0.95, 0.7, 0.0][c]))
					trail.surface_set_uv(uv[i * 4 + c])
					trail.surface_set_uv2(Vector2.ONE)
					trail.surface_add_vertex(at[i * 4 + c])
			trail.surface_end()
