extends Node3D
## Rain and snow round the camera, the splashes where drops land, on cars too, and how it all sounds. Knows what is overhead: a few
## looks up a frame keep a map of 32 x 32 m of how high the first thing under the sky is and what it is, so it stays dry under a roof.
## Every shader that gets wet reads the same map (`overhead`, src/render/drops.gdshaderinc). Child of the floating origin. docs/systems/weather.md

const Weather := preload("res://src/world/weather.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Origin := preload("res://src/world/origin.gd")
const RainSound := preload("res://src/view/rain_sound.gd")
const Sea := preload("res://src/world/sea.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Cost := preload("res://src/core/cost.gd")
const Mats := preload("res://src/view/materials.gd")
const SIDE := 32                   # m, one cell each
const LOOKS := 36                  # a frame, at most
const ABOVE := 40.0                # m over the camera a roof still counts
const BELOW := 30.0
const DROPS := 11000
const RINGS := 1500                # half of them spray that stands up, half lie flat
enum {HARD, SOFT, WATER}           # what it lands on: splash.gdshader
const SOFTS := ["grass", "forest_floor", "leaves", "sand", "mud", "snow", "snow_packed", "dirt"]
const HITS := 48                   # splashes on cars at once, as many as splash.gdshader has room for
const HIT_S := 0.26
const CARS_AT := 9.0               # m from which one sees them
const SLOW := 6.0                  # m/s: on a faster one they would hang in the air behind it
const EDGES := 48                  # places it drips from
const DRIPS := 1400
const NOTHING := -1000.0

var world: Origin
var sound := RainSound.new()
var under_roof := false
var fleet: Fleet = null            # whose cars it falls on
var soft := 0.0                    # share of what is round us that swallows the sound
var _heights := PackedFloat32Array()
var _cells := PackedFloat32Array()  # height and kind, one after the other: the picture shaders read
var _hits: Array = []              # [car, where on it, how far the splash has come]
var _next_hit := 0
var _on_cars: MeshInstance3D
var _patter: ShaderMaterial
var _whose: Array[Vector2i] = []
var _next := 0
var _image: Image
var _roofs: ImageTexture
var _drops: MeshInstance3D
var _rings: MeshInstance3D
var _fall: ShaderMaterial
var _land: ShaderMaterial
var _drips: MeshInstance3D
var _drip: ShaderMaterial
var _edges: Array = []             # [x, y, z, runs along z, y below], in the world
var _scan := 0
var _fallen := Vector3.ZERO
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_whose.fill(Vector2i(1 << 30, 0)))
	_heights.resize(SIDE * SIDE)
	_heights.fill(NOTHING)
	_whose.resize(SIDE * SIDE)
	_whose.fill(Vector2i(1 << 30, 0))
	_cells.resize(SIDE * SIDE * 2)
	for i in SIDE * SIDE:
		_cells[i * 2] = NOTHING
	_image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGF, _cells.to_byte_array())
	_roofs = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set(&"overhead", _roofs)
	for i in HITS:
		_hits.append([0, Vector3.ZERO, 1.0])
	_ray.collision_mask = 1
	_fall = _material("res://src/render/rain.gdshader")
	_land = _material("res://src/render/splash.gdshader")
	_drops = _shower(DROPS, _fall)
	_rings = _shower(RINGS, _land)
	_patter = _material("res://src/render/splash.gdshader")
	_patter.set_shader_parameter("given", true)
	_on_cars = _shower(HITS * 2, _patter)
	Mats.lights(_fall)
	_drip = _material("res://src/render/drip.gdshader")
	_drips = _shower(DRIPS, _drip)
	add_child(sound)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"overhead", null)
	Mats.lights(null)


func _material(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("roofs", _roofs)
	return m


## Squares the shader puts where they belong.
func _shower(n: int, m: ShaderMaterial) -> MeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = n
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n:
		var col := Color(r.randf(), r.randf(), r.randf(), (i + 0.5) / n)
		for k in 4:
			at.append(Vector3.ZERO)
			uv.append(Vector2(k & 1, k >> 1))
			c.append(col)
		for k: int in [0, 1, 2, 1, 3, 2]:
			idx.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	# 16-bit colors: with 8 bits the drops would hang in 256 sheets.
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var v := MeshInstance3D.new()
	v.mesh = mesh
	v.material_override = m
	v.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.visible = false
	add_child(v)
	return v


## Every frame. car: where the car we sit in is drawn, half: half its size (zero: on foot).
func update(delta: float, w: Weather, eye: Vector3, tone: Color, car := Transform3D.IDENTITY, half := Vector3.ZERO, inside := false) -> void:
	var t0 := Cost.begin()
	var rain: float = w.values.rain
	var falls := rain > 0.02
	_drops.visible = falls
	if falls or Underfoot.wetness > 0.02:          # wet ground asks for as long as it is wet
		_look_up(eye)
	if falls:
		var at := world.to_world(eye)
		var snow := float(at[1]) > w.snow_line and float(at[1]) > float(w.values.cold)
		var a := deg_to_rad(w.from_deg)
		var blow := Vector3(-sin(a), 0.0, cos(a)) * float(w.values.wind) * (0.55 if not snow else 0.8)
		var speed := blow + Vector3.DOWN * (1.4 if snow else 9.0)
		_fallen += speed * delta
		_fallen = Vector3(fposmod(_fallen.x, 96.0), fposmod(_fallen.y, 48.0), fposmod(_fallen.z, 96.0))      # three times BOX in rain.gdshader
		var light := Vector3(tone.r, tone.g, tone.b) * (1.0 if snow else 0.92) + Vector3.ONE * (0.10 if snow else 0.04)
		var amount := clampf(rain * 0.9 + 0.1, 0.0, 1.0)
		_fall.set_shader_parameter("eye", eye)
		_fall.set_shader_parameter("fallen", _fallen)
		_fall.set_shader_parameter("speed", speed)
		_fall.set_shader_parameter("amount", amount)
		_fall.set_shader_parameter("snow", float(snow))
		_fall.set_shader_parameter("tone", light)
		_fall.set_shader_parameter("car_inv", Projection(car.affine_inverse()))
		_fall.set_shader_parameter("car_half", half)
		_land.set_shader_parameter("eye", eye)
		_land.set_shader_parameter("amount", amount)
		_land.set_shader_parameter("tone", light)
		_rings.visible = not snow
		_patter.set_shader_parameter("eye", eye)
		_patter.set_shader_parameter("tone", light)
		_drum(delta, 0.0 if snow else amount, eye)
		var c := Vector2i(floori(eye.x), floori(eye.z))
		under_roof = _heights[posmod(c.y, SIDE) * SIDE + posmod(c.x, SIDE)] > eye.y + 0.2
		rain *= 0.12 if snow else 1.0
	else:
		_rings.visible = false
		_on_cars.visible = false
		under_roof = false
	_run_off(eye, w, tone, falls)
	sound.update(delta, rain if falls else 0.0, w.values.wind, under_roof, inside, soft)
	Cost.end(&"rain", t0)


## Drops on the cars close by: a few rays a frame find where. Each stays on its car while it splashes.
func _drum(delta: float, amount: float, eye: Vector3) -> void:
	_on_cars.visible = false
	if fleet == null or amount <= 0.0:
		return
	var close: Array = []
	for id: int in fleet.near:
		var v: Node3D = fleet.near[id]
		var r: Object = fleet.cars.rows.get(id)
		if r != null and v.position.distance_squared_to(eye) < CARS_AT * CARS_AT and (r.vel as Vector3).length_squared() < SLOW * SLOW:
			close.append(id)
	if not close.is_empty():
		var space := get_world_3d().direct_space_state
		for n in ceili(amount * minf(delta * 190.0, 5.0)):
			var id: int = close[randi() % close.size()]
			var xf: Transform3D = (fleet.near[id] as Node3D).transform
			var at := xf * Vector3(randf_range(-0.95, 0.95), 0.0, randf_range(-2.4, 2.4))
			var c := posmod(floori(at.z), SIDE) * SIDE + posmod(floori(at.x), SIDE)
			if _heights[c] > at.y + 1.6:   # it stands under a roof
				continue
			_ray.from = at + Vector3.UP * 3.0
			_ray.to = at + Vector3.DOWN
			_ray.collision_mask = Car.LAYER
			var hit := space.intersect_ray(_ray)
			if not hit.is_empty() and (hit.normal as Vector3).y > 0.35:
				_hits[_next_hit] = [id, xf.affine_inverse() * (hit.position as Vector3), 0.0]
				_next_hit = (_next_hit + 1) % HITS
		_ray.collision_mask = 1
	var out := PackedVector4Array()
	out.resize(HITS)
	for i in HITS:
		var h: Array = _hits[i]
		out[i].w = 1.0
		if float(h[2]) >= 1.0 or not fleet.near.has(h[0]):
			continue
		h[2] = float(h[2]) + delta / HIT_S
		var at := (fleet.near[h[0]] as Node3D).transform * (h[1] as Vector3)
		out[i] = Vector4(at.x, at.y, at.z, minf(h[2], 1.0))
		_on_cars.visible = true
	if _on_cars.visible:
		_patter.set_shader_parameter("hits", out)


## Where a roof ends, water comes off it, a while longer than it rains. A few squares a frame are looked at for an edge.
func _run_off(eye: Vector3, w: Weather, tone: Color, falls: bool) -> void:
	var amount := maxf(float(w.values.rain) * 1.2 if falls and _rings.visible else 0.0, clampf((Underfoot.wetness - 0.35) * 0.5, 0.0, 0.3))
	_drips.visible = amount > 0.02 and not _edges.is_empty()
	if amount <= 0.02:
		_edges.clear()
		return
	var off := world.to_world(Vector3.ZERO)
	var ox := int(off[0])
	var oz := int(off[2])
	for i in range(_edges.size() - 1, -1, -1):
		var e: Array = _edges[i]
		if absf(float(e[0]) - ox - eye.x) > 15.0 or absf(float(e[2]) - oz - eye.z) > 15.0:
			_edges.remove_at(i)
	for n in 24:
		_scan = (_scan + 1) % (28 * 28)
		if _edges.size() >= EDGES:
			break
		var x := floori(eye.x) - 14 + _scan % 28
		var z := floori(eye.z) - 14 + _scan / 28
		var a := _height(x, z, ox, oz)
		if a == NOTHING:
			continue
		for along in 2:
			var b := _height(x + 1 - along, z + along, ox, oz)
			if b == NOTHING or absf(a - b) < 1.6 or maxf(a, b) > eye.y + 9.0 or minf(a, b) > eye.y + 2.0:
				continue
			var from := Vector3(x + 0.5, 0, z + 0.5)
			var to := from + (Vector3.BACK if along == 1 else Vector3.RIGHT)
			_edge(from if a > b else to, to if a > b else from, maxf(a, b), minf(a, b), 1.0 - along, ox, oz)
	if _drips.visible:
		var at := PackedVector4Array()
		var below := PackedFloat32Array()
		at.resize(EDGES)
		below.resize(EDGES)
		below.fill(NOTHING)
		for i in _edges.size():
			var e: Array = _edges[i]
			at[i] = Vector4(float(e[0]) - ox, e[1], float(e[2]) - oz, e[3])
			below[i] = e[4]
		_drip.set_shader_parameter("edges", at)
		_drip.set_shader_parameter("lands", below)
		_drip.set_shader_parameter("amount", clampf(amount, 0.0, 1.0))
		_drip.set_shader_parameter("tone", Vector3(tone.r, tone.g, tone.b))


func _height(x: int, z: int, ox: int, oz: int) -> float:
	var i := posmod(z, SIDE) * SIDE + posmod(x, SIDE)
	return _heights[i] if _whose[i] == Vector2i(x + ox, z + oz) else NOTHING


## Exactly where the roof ends between two squares.
func _edge(on: Vector3, out: Vector3, high: float, low: float, runs: float, ox: int, oz: int) -> void:
	for e: Array in _edges:
		if absf(float(e[0]) - ox - on.x) < 1.1 and absf(float(e[2]) - oz - on.z) < 1.1 and is_equal_approx(float(e[3]), runs) \
				and absf((float(e[2]) - oz - on.z) if runs > 0.5 else (float(e[0]) - ox - on.x)) < 0.3:
			return
	var space := get_world_3d().direct_space_state
	for k in 4:
		var mid := (on + out) * 0.5
		_ray.from = Vector3(mid.x, high + 0.5, mid.z)
		_ray.to = Vector3(mid.x, low - 0.5, mid.z)
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty() and (hit.position as Vector3).y > high - 0.4:
			on = mid
		else:
			out = mid
	if _edges.size() < EDGES:
		_edges.append([out.x + ox, high - 0.06, out.z + oz, runs, low])


## How high the first thing under the sky is, over the squares near the camera: new ones first, then round and round.
func _look_up(eye: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var off := world.to_world(Vector3.ZERO)
	var ox := int(off[0])
	var oz := int(off[2])
	var cx := floori(eye.x) - SIDE / 2
	var cz := floori(eye.z) - SIDE / 2
	var left := LOOKS
	var again := LOOKS / 6
	for n in SIDE * SIDE:
		var i := (_next + n) % (SIDE * SIDE)
		var x := cx + posmod(i % SIDE - cx, SIDE)
		var z := cz + posmod(i / SIDE - cz, SIDE)
		var id := Vector2i(x + ox, z + oz)
		if _whose[i] == id:
			if again <= 0:
				continue
			again -= 1
		_whose[i] = id
		_ray.from = Vector3(x + 0.5, eye.y + ABOVE, z + 0.5)
		_ray.to = Vector3(x + 0.5, eye.y - BELOW, z + 0.5)
		var hit := space.intersect_ray(_ray)
		var high := (hit.position as Vector3).y if not hit.is_empty() else NOTHING
		var kind := HARD
		if high < Sea.level and off[1] + high > -60.0:
			high = Sea.level
			kind = WATER
		elif high != NOTHING and SOFTS.has(Underfoot.surface(hit.collider, hit.shape, hit.face_index, hit.position)):
			kind = SOFT
		soft = lerpf(soft, float(kind == SOFT), 0.004)
		_heights[i] = high
		_cells[i * 2] = high
		_cells[i * 2 + 1] = kind
		left -= 1
		if left <= 0:
			_next = (i + 1) % (SIDE * SIDE)
			break
	if left > 0:
		_next = (_next + LOOKS) % (SIDE * SIDE)
	_image.set_data(SIDE, SIDE, false, Image.FORMAT_RGF, _cells.to_byte_array())
	_roofs.update(_image)
