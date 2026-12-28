extends Node3D
## The lights on the roofs of patrol cars, near or far, their sirens, and the signs over the stations' doors. Child of the
## floating origin. Which car has what on: two bits of its row's `windows` (src/vehicles/cars.gd, BEACON).

const Lamplight := preload("res://src/view/lamplight.gd")
const Origin := preload("res://src/world/origin.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Fleet := preload("res://src/view/fleet.gd")
const FAR := 420.0                 # m
const LIT := 60.0                  # m within which they light up the street
const LAMPS := 3                   # cars that do
const HEARD := 380.0
const RATE := 22050
const WAIL := 4.2                  # s up and down again
const RED := Color(1.0, 0.03, 0.02)
const BLUE := Color(0.04, 0.12, 1.0)
const AMBER := Color(1.0, 0.34, 0.02)      # who works in the street

var world: Origin
var fleet: Fleet
var police: Node = null            # src/police/police.gd
var on: Dictionary = {}            # car -> {left, right, siren}
var _lamps: Array[OmniLight3D] = []
var _glow: Array[StandardMaterial3D] = []
var _quad := QuadMesh.new()
var _time := 0.0
var _may: Array = []                # who has them on, looked up now and then
var _signs: Array = []             # [node, agency]
static var _wail: AudioStreamWAV = null


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_place_sign())
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 64
	g.height = 64
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
	g.gradient = ramp
	for c: Color in [RED, BLUE, AMBER]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = g
		m.albedo_color = c * 1.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glow.append(m)
	for k in LAMPS:
		var l := OmniLight3D.new()
		l.omni_range = 17.0
		l.light_cull_mask = 0xfffff & ~Lamplight.DEEP
		l.omni_attenuation = 1.3
		l.light_specular = 0.4
		l.visible = false
		add_child(l)
		_lamps.append(l)
	_make_sign()


## Which side is lit, 0 .. 1 each: two quick flashes left, two right.
static func flash(t: float) -> Vector2:
	var p := fmod(t, 0.8) / 0.8
	var q := fmod(p * 2.0, 1.0)
	var k := 1.0 if q < 0.28 or q > 0.42 and q < 0.7 else 0.0
	return Vector2(k, 0.0) if p < 0.5 else Vector2(0.0, k)


func update(delta: float, eye: Vector3) -> void:
	_time += delta
	var near: Array = []
	if Engine.get_process_frames() % 8 == 0:
		_may = fleet.cars.about.values().filter(func(r: Cars.Row) -> bool: return r.windows & Cars.BEACON != 0)
	for r: Cars.Row in _may:
		if not fleet.cars.about.has(r.id):
			continue
		var bits := r.windows & Cars.BEACON
		if bits == 0:
			continue
		var xf := fleet.drawn(r.id)
		var d := xf.origin.distance_to(eye)
		if d > FAR:
			continue
		var s: Dictionary = Models.row(r.model).shape
		if not on.has(r.id):
			on[r.id] = _light_up(2 if s.has("amber") else (0 if s.has("medic") or s.has("engine") else 1))
		var o: Dictionary = on[r.id]
		o.seen = true
		var f := flash(_time + float(r.id & 7) * 0.13)
		var y := float(s.height) - float(s.ride) + 0.09
		var z := (float(s.roof[0]) + float(s.roof[1])) * 0.5 - 0.1
		if s.has("slick"):
			y = float(s.height) - float(s.ride) - 0.11
			z = float(s.roof[0]) - 0.10
		var wide := 0.42 if not s.has("bike") else 0.24
		var size := 0.9 + d * 0.012        # still a dot from far away
		for k in 2:
			var n: MeshInstance3D = o[["left", "right"][k]]
			n.visible = f[k] > 0.0
			n.position = xf * Vector3(wide if k == 1 else -wide, y, z)
			n.scale = Vector3.ONE * size
		if d < LIT:
			near.append([d, xf * Vector3(0, y + 0.5, z), f, AMBER if s.has("amber") else (RED if s.has("medic") or s.has("engine") or f.x > 0.0 else BLUE)])
		var a: AudioStreamPlayer3D = o.siren
		a.position = xf.origin + Vector3.UP * 1.2
		var loud := bits & 32 != 0 and d < HEARD
		if loud and not a.playing:
			a.play(fmod(float(r.id & 255) * 0.37, WAIL))
		elif not loud and a.playing:
			a.stop()
	for id: int in on.keys():
		if on[id].seen:
			on[id].seen = false
			continue
		for n: String in ["left", "right", "siren"]:
			(on[id][n] as Node).queue_free()
		on.erase(id)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in LAMPS:
		var l := _lamps[k]
		l.visible = k < near.size() and near[k][2] != Vector2.ZERO
		if l.visible:
			l.position = near[k][1]
			l.light_color = near[k][3]
			l.light_energy = 3.2


## right: which glow the right side has. The left is red, unless both are amber.
func _light_up(right: int) -> Dictionary:
	var o := {"seen": true}
	for k in 2:
		var n := MeshInstance3D.new()
		n.mesh = _quad
		n.material_override = _glow[right if k == 1 or right == 2 else 0]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		o[["left", "right"][k]] = n
	var a := AudioStreamPlayer3D.new()
	a.stream = wail()
	a.unit_size = 22.0
	a.max_distance = HEARD
	a.volume_db = -5.0
	a.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	if AudioServer.get_bus_index(&"Street") >= 0:
		a.bus = &"Street"
	add_child(a)
	o.siren = a
	return o


## Up and down between two notes, a little dirty, and it comes back to where it began.
static func wail() -> AudioStreamWAV:
	if _wail != null:
		return _wail
	var n := int(WAIL * RATE)
	var sum := 0.0
	var turns := PackedFloat64Array()
	turns.resize(n)
	for i in n:
		var p := float(i) / n
		var up := p / 0.38 if p < 0.38 else 1.0 - (p - 0.38) / 0.62
		sum += 640.0 * pow(1420.0 / 640.0, smoothstep(0.0, 1.0, up)) / RATE
		turns[i] = sum
	var fit := roundf(sum) / sum
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n:
		var a := turns[i] * fit * TAU
		var x := tanh((sin(a) + 0.32 * sin(a * 2.0) + 0.22 * sin(a * 3.0)) * 1.7) * 0.62
		b.encode_s16(i * 2, int(x * 32000.0))
	_wail = AudioStreamWAV.new()
	_wail.format = AudioStreamWAV.FORMAT_16_BITS
	_wail.mix_rate = RATE
	_wail.data = b
	_wail.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_wail.loop_end = n
	return _wail


# ------------------------------------------------------------------------------------------------------------- the station
func _make_sign() -> void:
	for f: Object in (police.forces if police != null else []):
		if f.door != Vector3.INF:
			_signs.append([_board(String(f.row.name), bool(f.row.get("board", true))), f])
	_place_sign()


## says on it: only over a door in a house that doesn't have it on its front already.
func _board(says: String, written: bool) -> Node3D:
	var n := Node3D.new()
	if written:
		n.add_child(_writing(says))
	for k: float in [-1.0, 1.0]:           # a blue lamp either side of the door
		var lamp := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.14
		ball.height = 0.28
		ball.radial_segments = 12
		ball.rings = 6
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.05, 0.12, 0.5)
		glass.emission_enabled = true
		glass.emission = Color(0.1, 0.25, 1.0)
		glass.emission_energy_multiplier = 1.6
		ball.material = glass
		lamp.mesh = ball
		lamp.position = Vector3(k * (2.5 if written else 0.95), 0.0 if written else -0.55, 0.0)
		n.add_child(lamp)
	add_child(n)
	return n


func _writing(says: String) -> Node3D:
	var board := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(4.4, 0.62, 0.1)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.05, 0.12)
	m.roughness = 0.45
	box.material = m
	board.mesh = box
	var l := Label3D.new()
	l.text = says.to_upper()
	l.font_size = 72
	l.outline_size = 0
	l.pixel_size = 0.0046
	l.modulate = Color(0.92, 0.94, 1.0)
	l.position.z = 0.056
	board.add_child(l)
	return board


func _place_sign() -> void:
	for s: Array in _signs:
		var yaw: float = s[1].door_yaw
		var door: Vector3 = s[1].door
		var at := door - Vector3(sin(yaw), 0, cos(yaw)) * 0.12 + Vector3.UP * 3.42
		(s[0] as Node3D).rotation.y = yaw
		(s[0] as Node3D).position = world.from_world(at.x, at.y, at.z)
