extends Node3D
## Lines in the water as one sees and hears them: the rod in their hands and how it bends, the line, the float that dips, and
## what comes up on the hook. Rules: src/world/fishing.gd.

const Origin := preload("res://src/world/origin.gd")
const Fishing := preload("res://src/world/fishing.gd")
const People := preload("res://src/view/people.gd")
const Person := preload("res://src/view/person.gd")
const Players := preload("res://src/actors/players.gd")
const Sea := preload("res://src/world/sea.gd")
const SeaView := preload("res://src/view/sea_view.gd")
const Steps := preload("res://src/view/steps.gd")
const Skiffs := preload("res://src/view/skiffs_view.gd")
const Rods := preload("res://src/view/rods.gd")
const LocksView := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const SIDES := 9

class Shown:
	var rod: MeshInstance3D
	var bend: ShaderMaterial
	var bob: MeshInstance3D
	var line: MeshInstance3D
	var fish: MeshInstance3D
	var what := ""
	var bow := 0.0
	var at := Vector3.INF          # the float, world, eased between two words from the host
	var flew := 0.0                # 0 .. 1 of the cast
	var dip := 0.0
	var up := 0.0                  # s it hangs there
	var click: AudioStreamPlayer3D

var world: Origin
var people: People
var fishing: Fishing = null
var sea: SeaView
var steps: Steps
var skiffs: Skiffs
var _on: Dictionary = {}           # peer -> Shown
var _time := 0.0
var _thread := StandardMaterial3D.new()
static var _ratchet: AudioStreamWAV = null
static var _made: Dictionary = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void: position = Vector3.ZERO)
	_thread.albedo_color = Color(0.75, 0.78, 0.78, 0.7)
	_thread.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_thread.cull_mode = BaseMaterial3D.CULL_DISABLED
	_thread.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _ratchet == null:
		_ratchet = LocksView._wav(0.24, func(t: float, d: RandomNumberGenerator) -> float:      # four teeth of a reel
			var k := fposmod(t, 0.06)
			return exp(-k * 420.0) * (0.5 * sin(k * TAU * 3100.0) + 0.3 * d.randf_range(-1.0, 1.0)))
		_ratchet.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_ratchet.loop_end = _ratchet.data.size() / 2


## The part comes with the world.
func watch(f: Fishing) -> void:
	fishing = f
	f.pulled.connect(_pulled)


func _pulled(peer: int, what: int) -> void:
	var s: Shown = _on.get(peer)
	if s == null or s.at == Vector3.INF:
		return
	var here := world.from_world(s.at.x, Sea.height(s.at.x, s.at.z), s.at.z)
	match what:
		1:
			s.dip = 1.0
			steps._play("splash", here, -13.0, 1.5)
			sea.stir(s.at, 1.0, 0.7)
		2:
			skiffs.plunge(here)
			steps._play("splash", here, -5.0, 1.2)
		3:
			steps._play("splash", here, -8.0, 1.3)


func update(delta: float, eye: Vector3) -> void:
	if fishing == null or fishing.seen.is_empty() and _on.is_empty():
		return
	var t0 := Cost.begin()
	_time += delta
	people.rods = fishing.seen
	for peer: int in _on.keys():
		if not fishing.seen.has(peer):
			var s: Shown = _on[peer]
			for n: Node in [s.rod, s.bob, s.line, s.fish]:
				n.queue_free()
			_on.erase(peer)
	for peer: int in fishing.seen:
		var who: Person = people.shown.get(Players.id_of(peer))
		if who == null:
			continue
		if not _on.has(peer):
			_on[peer] = _new()
		_one(peer, _on[peer], who, fishing.seen[peer], delta, eye)
	Cost.end(&"fishing_view", t0)


func _new() -> Shown:
	var s := Shown.new()
	s.bend = ShaderMaterial.new()
	s.bend.shader = preload("res://src/render/rod.gdshader")
	s.bend.set_shader_parameter("long_", Rods.LONG)
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.roughness = 0.35
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.rod = _mesh(Rods._pole(), s.bend)
	s.bob = _mesh(Rods._bob(), plain)
	s.line = _mesh(ImmediateMesh.new(), _thread)
	s.line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.line.extra_cull_margin = 40.0
	s.fish = _mesh(null, plain)
	s.fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # so thin, it would only shade itself
	s.click = AudioStreamPlayer3D.new()
	s.click.stream = _ratchet
	s.click.unit_size = 2.5
	s.click.volume_db = -9.0
	s.rod.add_child(s.click)
	return s


func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	add_child(n)
	return n


## x: what src/world/fishing.gd shares of it.
func _one(peer: int, s: Shown, who: Person, x: Array, delta: float, eye: Vector3) -> void:
	var state := int(x[2])
	var to := Vector3(x[0], 0.0, x[1])
	s.at = to if s.at == Vector3.INF else s.at.lerp(to, 1.0 - exp(-9.0 * delta))
	s.flew = minf(s.flew + delta / 0.65, 1.0)
	s.dip = move_toward(s.dip, 1.0 if state == Fishing.S.BITE else 0.55 if bool(x[7]) else 0.0, delta * 7.0)
	var bob := world.from_world(s.at.x, Sea.height(s.at.x, s.at.z), s.at.z)
	var hand := who.global_transform * who.hand_at(1) - global_position
	var flat := Vector3(bob.x - hand.x, 0.0, bob.z - hand.z)
	flat = flat.normalized() if flat.length() > 0.1 else -who.global_basis.z
	# The rod: up over the shoulder for the throw, then out over the water, up again with a fish on.
	var lift := lerpf(1.9, 0.62, smoothstep(0.0, 0.45, s.flew))
	if state == Fishing.S.FIGHT:
		lift = 0.95 + 0.06 * sin(_time * 9.0) * float(x[3])
	elif state == Fishing.S.UP:
		lift = 1.12
	if peer == Net.my_peer() and bool(people.first.get("first", false)):      # low enough to have it in view
		lift *= 0.62
	var way := (flat * cos(lift) + Vector3.UP * sin(lift)).normalized()
	var side := flat.cross(Vector3.UP).normalized()
	var basis_ := Basis(side, way, side.cross(way))
	s.rod.transform = Transform3D(basis_, hand)
	var want := 0.05 + 0.75 * float(x[3]) if state == Fishing.S.FIGHT else 0.30 if state == Fishing.S.UP else 0.12 * s.dip
	s.bow = lerpf(s.bow, want, 1.0 - exp(-12.0 * delta))
	s.bend.set_shader_parameter("bow", s.bow)
	var tip := s.rod.transform * Vector3(0.0, Rods.LONG - s.bow * 0.28, -s.bow)
	var end := bob + Vector3(0.0, -0.14 * s.dip, 0.0)
	if s.flew < 1.0:                   # through the air
		var k := smoothstep(0.25, 1.0, s.flew)
		end = tip.lerp(bob, k) + Vector3.UP * sin(k * PI) * 1.8
		if s.flew + delta / 0.65 >= 1.0:
			steps._play("splash", bob, -15.0, 1.7)
			sea.stir(s.at, 0.8, 0.5)
	s.bob.visible = state < Fishing.S.UP
	s.bob.transform = Transform3D(Basis(Vector3.RIGHT, 0.12 * sin(_time * 1.7)) if state < Fishing.S.FIGHT else Basis(flat.cross(Vector3.UP), 0.9), end)
	if state == Fishing.S.FIGHT:
		sea.stir(s.at, 1.1, 0.35 + 0.5 * float(x[3]))
	# What is on the hook.
	s.fish.visible = state == Fishing.S.UP and String(x[5]) != ""
	if s.fish.visible:
		if s.what != String(x[5]):
			s.what = x[5]
			s.fish.mesh = _body(s.what)
		s.up += delta
		var row: Dictionary = Fishing.table.fish[s.what]
		var big := pow(clampf(float(x[6]) / float(row.lb[1]), 0.02, 1.0), 1.0 / 3.0)
		end = tip + Vector3.DOWN * lerpf(2.3, clampf(tip.y - hand.y - 0.75, 0.4, 1.35), smoothstep(0.0, 0.7, s.up))      # clear of the floor of a boat
		var flap := sin(_time * 21.0) * 0.35 * exp(-s.up * 0.9) if float(row.price) > 0.0 else 0.0
		s.fish.transform = Transform3D(Basis(Vector3.UP, _time * 0.7 + flap).scaled(Vector3.ONE * big), end)
	_string(s.line.mesh as ImmediateMesh, tip, end, 0.0 if state == Fishing.S.FIGHT or state == Fishing.S.UP else 0.16, eye)
	var winds := state == Fishing.S.FIGHT
	if winds != s.click.playing:
		s.click.playing = winds
	s.click.pitch_scale = 0.75 + 0.9 * float(x[3])


## A thread that always shows its broad side: thinner than a pixel it would only flicker.
func _string(m: ImmediateMesh, from: Vector3, to: Vector3, sag: float, eye: Vector3) -> void:
	m.clear_surfaces()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := from
	for i in SIDES + 1:
		var t := float(i) / SIDES
		var p := from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var along := (to - from if i == 0 else p - last).normalized()
		var out := along.cross(eye - p).normalized() * clampf((eye - p).length() * 0.0006, 0.0011, 0.012)
		m.surface_add_vertex(p - out)
		m.surface_add_vertex(p + out)
		last = p
	m.surface_end()


# ------------------------------------------------------------------------------------------------- what hangs on the hook
## At its heaviest, hung by the mouth: that is at zero, and the rest below.
static func _body(what: String) -> ArrayMesh:
	if _made.has(what):
		return _made[what]
	var row: Dictionary = Fishing.table.fish[what]
	var long := float(row.long)
	var back := Color(row.color[0][0], row.color[0][1], row.color[0][2])
	var belly := Color(row.color[1][0], row.color[1][1], row.color[1][2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match what:
		"kelp":
			for k in 5:
				var turn := Basis(Vector3.UP, k * 1.26)
				for i in 6:
					var a := turn * Vector3(0.03 + 0.05 * sin(i * 1.7 + k), -long * i / 6.0, 0.02)
					var b := turn * Vector3(0.03 + 0.05 * sin((i + 1) * 1.7 + k), -long * (i + 1) / 6.0, 0.02)
					var w := turn * Vector3(0.0, 0.0, 0.035 * (1.0 - i / 7.0))
					_quad(st, a - w, a + w, b + w, b - w, back.lerp(belly, (i + k) % 3 / 2.0))
		"boot":
			_ring(st, [[0.0, 0.055, 0.055, 0.0], [-0.10, 0.052, 0.052, 0.0], [-0.20, 0.050, 0.056, 0.0], [-0.27, 0.046, 0.10, -0.05], [-0.31, 0.046, 0.13, -0.08], [-0.315, 0.0, 0.0, -0.08]], back, belly)
		_:
			var flat := what == "flounder"
			var tall := 0.145 if not flat else 0.30          # half as high as it is long, and how thick
			var thick := 0.075 if not flat else 0.028
			if what == "dogfish":
				tall = 0.075
				thick = 0.062
			elif what in ["perch", "rockfish"]:
				tall = 0.19
			_ring(st, [[0.0, 0.0, 0.0, 0.0], [-0.03 * long, thick * 0.35 * long, tall * 0.33 * long, 0.0], [-0.14 * long, thick * 0.85 * long, tall * 0.78 * long, 0.0], [-0.32 * long, thick * long, tall * long, 0.0],
				[-0.55 * long, thick * 0.8 * long, tall * 0.78 * long, 0.0], [-0.78 * long, thick * 0.34 * long, tall * 0.34 * long, 0.0], [-0.88 * long, thick * 0.16 * long, tall * 0.24 * long, 0.0]], back, belly)
			var fin := back.lerp(belly, 0.25)
			var y := -0.86 * long
			_tri(st, Vector3(0, y, 0), Vector3(0, y - 0.15 * long, -0.13 * long), Vector3(0, y - 0.09 * long, 0), fin)      # the tail
			_tri(st, Vector3(0, y, 0), Vector3(0, y - 0.09 * long, 0), Vector3(0, y - 0.15 * long, 0.11 * long), fin)
			var spiny := 0.07 if what in ["rockfish", "lingcod", "perch"] else 0.055
			_tri(st, Vector3(0, -0.26 * long, -tall * 0.9 * long), Vector3(0, -0.42 * long, -(tall + spiny) * long), Vector3(0, (-0.66 if spiny > 0.06 else -0.50) * long, -tall * 0.6 * long), fin)
			_tri(st, Vector3(0, -0.60 * long, tall * 0.65 * long), Vector3(0, -0.72 * long, (tall * 0.5 + 0.05) * long), Vector3(0, -0.74 * long, tall * 0.4 * long), fin)
			for e: float in [-1.0, 1.0]:
				_tri(st, Vector3(e * thick * 0.8 * long, -0.20 * long, tall * 0.25 * long), Vector3(e * (thick + 0.07) * long, -0.34 * long, tall * 0.5 * long), Vector3(e * thick * 0.9 * long, -0.27 * long, tall * 0.5 * long), fin)
				var o := Vector3(e * thick * 0.62 * long, -0.075 * long, -tall * 0.18 * long)      # an eye
				var r := 0.013 * long + 0.002
				_quad(st, o + Vector3(e * 0.002, r, -r), o + Vector3(e * 0.002, r, r), o + Vector3(e * 0.002, -r, r), o + Vector3(e * 0.002, -r, -r), Color(0.005, 0.005, 0.005))
	st.generate_normals()
	_made[what] = st.commit()
	return _made[what]


## Rings from the mouth down: [y, half wide, half high, z]. The back is at minus z, the belly at plus z.
static func _ring(st: SurfaceTool, rows: Array, back: Color, belly: Color) -> void:
	st.set_smooth_group(0)
	var n := 10
	for i in rows.size() - 1:
		for k in n:
			var q: Array = []
			var tint: Array = []
			for c: Vector2i in [Vector2i(i, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1), Vector2i(i + 1, k)]:
				var r: Array = rows[c.x]
				var a := TAU * c.y / n
				q.append(Vector3(sin(a) * float(r[1]), float(r[0]), -cos(a) * float(r[2]) + float(r[3])))
				tint.append(back.lerp(belly, smoothstep(0.15, -0.35, cos(a))))
			for t: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(tint[t])
				st.add_vertex(q[t])
	st.set_smooth_group(-1)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(color)
		st.add_vertex(p)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(st, a, b, c, color)
	_tri(st, a, c, d, color)
