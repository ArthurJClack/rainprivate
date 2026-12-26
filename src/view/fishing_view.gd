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
var _bends: Dictionary = {}        # peer -> material of their rod
var _time := 0.0
var _thread := StandardMaterial3D.new()
static var _ratchet: AudioStreamWAV = null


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
			_on[peer] = _new(peer)
		_one(peer, _on[peer], who, fishing.seen[peer], delta, eye)
	Cost.end(&"fishing_view", t0)


func _new(peer: int) -> Shown:
	var s := Shown.new()
	var plain := Rods.Kit.material("", Color.WHITE, true)
	if not _bends.has(peer):           # each its own, it bends for itself
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/render/rod.gdshader")
		Rods.Kit.Textures.wear(m, "kit")
		Rods.Kit.Textures.wear(m, "prints", "tex_p")
		m.set_shader_parameter("outside", 1.0)
		_bends[peer] = m
	s.bend = _bends[peer]
	s.bend.set_shader_parameter("long_", Rods.LONG)
	s.rod = _mesh(Rods.piece("rod", peer, 0), s.bend)
	s.bob = _mesh(Rods.piece("bobber", peer, 0), plain)
	s.line = _mesh(ImmediateMesh.new(), _thread)
	s.line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.line.extra_cull_margin = 40.0
	s.fish = _mesh(null, plain)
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
			s.fish.mesh = Rods.piece(s.what, int(float(x[6]) * 10.0), 0)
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
