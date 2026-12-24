extends Node3D
## Rain and snow round the camera, the rings where drops land, and how it all sounds. Knows what is overhead: a few looks up
## a frame keep a map of 32 x 32 m, so it stays dry under a roof. Child of the floating origin. docs/systems/weather.md

const Weather := preload("res://src/world/weather.gd")
const Origin := preload("res://src/world/origin.gd")
const RainSound := preload("res://src/view/rain_sound.gd")
const Cost := preload("res://src/core/cost.gd")
const SIDE := 32                   # m, one cell each
const LOOKS := 36                  # a frame, at most
const ABOVE := 40.0                # m over the camera a roof still counts
const BELOW := 30.0
const DROPS := 9000
const RINGS := 700
const NOTHING := -1000.0

var world: Origin
var sound := RainSound.new()
var under_roof := false
var _heights := PackedFloat32Array()
var _whose: Array[Vector2i] = []
var _next := 0
var _image: Image
var _roofs: ImageTexture
var _drops: MeshInstance3D
var _rings: MeshInstance3D
var _fall: ShaderMaterial
var _land: ShaderMaterial
var _fallen := Vector3.ZERO
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_heights.resize(SIDE * SIDE)
	_heights.fill(NOTHING)
	_whose.resize(SIDE * SIDE)
	_whose.fill(Vector2i(1 << 30, 0))
	_image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RF, _heights.to_byte_array())
	_roofs = ImageTexture.create_from_image(_image)
	_ray.collision_mask = 1
	_fall = _material("res://src/render/rain.gdshader")
	_land = _material("res://src/render/splash.gdshader")
	_drops = _shower(DROPS, _fall)
	_rings = _shower(RINGS, _land)
	add_child(sound)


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
	if falls:
		_look_up(eye)
		var at := world.to_world(eye)
		var snow := float(at[1]) > w.snow_line and float(at[1]) > float(w.values.cold)
		var a := deg_to_rad(w.from_deg)
		var blow := Vector3(-sin(a), 0.0, cos(a)) * float(w.values.wind) * (0.55 if not snow else 0.8)
		var speed := blow + Vector3.DOWN * (1.4 if snow else 9.0)
		_fallen += speed * delta
		_fallen = Vector3(fposmod(_fallen.x, 32.0), fposmod(_fallen.y, 16.0), fposmod(_fallen.z, 32.0))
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
		var c := Vector2i(floori(eye.x), floori(eye.z))
		under_roof = _heights[posmod(c.y, SIDE) * SIDE + posmod(c.x, SIDE)] > eye.y + 0.2
		rain *= 0.12 if snow else 1.0
	else:
		_rings.visible = false
		under_roof = false
	sound.update(delta, rain if falls else 0.0, w.values.wind, under_roof, inside)
	Cost.end(&"rain", t0)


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
		_heights[i] = (hit.position as Vector3).y if not hit.is_empty() else NOTHING
		left -= 1
		if left <= 0:
			_next = (i + 1) % (SIDE * SIDE)
			break
	if left > 0:
		_next = (_next + LOOKS) % (SIDE * SIDE)
	_image.set_data(SIDE, SIDE, false, Image.FORMAT_RF, _heights.to_byte_array())
	_roofs.update(_image)
