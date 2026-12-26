extends Node3D
## What cars do to the road and the air: rubber and tracks, smoke off a sliding tire, dust, spray from wet streets, breath
## from the exhaust, steam from under a wrecked hood, sparks. Reads the cars near by (src/view/fleet.gd `near`), changes
## nothing. Child of the floating origin, so what lies here moves along when it shifts. docs/systems/cars.md

const EVERYWHERE := AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)      # for MultiMeshes: or the engine works out their box anew each time one moves
const Origin := preload("res://src/world/origin.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const CarView := preload("res://src/view/car_view.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Cost := preload("res://src/core/cost.gd")
const PUFFS := 640
const STRIPS := 900
const STEP := 0.45                 # m, how long one strip gets
const SLIDES := 1.8                # m/s of slip from which rubber stays on the road
const SMOKES := 4.0                #   and from which it smokes
const GRAVITY := 9.8

var world: Origin
var fleet: Fleet
var air := 14.0                    # C: breath shows in the cold
var puffs := 0                     # how many float about,
var strips := 0                    #   and how many strips were laid so far
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _n := PackedFloat32Array()     # NUMBERS a puff: age, life, size, grow, fall, glow, seed, hard
var _many := MultiMesh.new()
var _marks := MultiMesh.new()
var _ink := ShaderMaterial.new()
var _next := 0
var _time := 0.0
var _trails: Dictionary = {}       # car -> [[where, how much, laid] of each wheel]
var _debt: Dictionary = {}         # car -> puffs owed: 4 wheels, exhaust, steam
var _dice := RandomNumberGenerator.new()      # only to look at, so not from the state

const NUMBERS := 8


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_p.resize(PUFFS)
	_v.resize(PUFFS)
	_c.resize(PUFFS)
	_n.resize(PUFFS * NUMBERS)
	var cloud := ShaderMaterial.new()
	cloud.shader = preload("res://src/render/puff.gdshader")
	cloud.render_priority = 2
	_ink.shader = preload("res://src/render/skid.gdshader")
	var quad := QuadMesh.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE
	_field(_many, quad, PUFFS, cloud)
	_field(_marks, flat, STRIPS, _ink)
	_marks.visible_instance_count = 0
	_many.visible_instance_count = 0
	fleet.cars.hit.connect(_hit)


func _exit_tree() -> void:
	if fleet.cars.hit.is_connected(_hit):
		fleet.cars.hit.disconnect(_hit)


func _field(m: MultiMesh, mesh: Mesh, n: int, mat: Material) -> void:
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.custom_aabb = EVERYWHERE
	m.instance_count = n
	m.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	var i := MultiMeshInstance3D.new()
	i.multimesh = m
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(i)


func update(delta: float, cam: Camera3D) -> void:
	var t0 := Cost.begin()
	_time += delta
	_ink.set_shader_parameter("now", _time)
	for id: int in fleet.near:
		var r: Cars.Row = fleet.cars.rows.get(id)
		if r != null and r.car != null and not Cars.Models.boat(r.model):
			_car(delta, r, fleet.near[id])
	for id: int in _trails.keys():
		if not fleet.near.has(id):
			_trails.erase(id)
			_debt.erase(id)
	_drift(delta, cam)
	Cost.end(&"tire_fx", t0)


func _car(delta: float, r: Cars.Row, view: CarView) -> void:
	var car := r.car
	var fast := r.vel.length()
	var on := r.look.size() > 16 and r.look[16] & Cars.F.RUNNING != 0
	if fast < 0.4 and not on and car.fluids.steam <= 0.05:
		_trails.erase(r.id)
		return
	var trail: Array = _trails.get_or_add(r.id, [[], [], [], []])
	var debt: PackedFloat32Array = _debt.get_or_add(r.id, PackedFloat32Array([0, 0, 0, 0, 0, 0]))
	var xf := view.global_transform
	for i in car.wheels.size():
		var w := car.wheels[i]
		var at := w.contact_point
		var slip := 0.0
		var press := 1.0
		var touches := true
		if car.freeze:                 # someone else works it out, or it runs on rails
			at = xf * Vector3(w.position.x, w.position.y - w.susp_length - w.radius, w.position.z)
			slip = absf(r.vel.dot(xf.basis.x)) if not w.front else 0.0
		else:
			slip = w.slip_speed()
			press = clampf(w.load / maxf(w.nominal_load, 1.0), 0.0, 2.0)
			touches = w.contact
		if not touches or press < 0.12:
			trail[i] = []
			continue
		var on_ := Surfaces.get_def(w.surface)
		var loose := on_.has("loose_depth")
		var wet: float = Underfoot.wetness if not loose else Underfoot.wetness * 0.8
		var up: Vector3 = w.contact_normal if not car.freeze else xf.basis.y
		_mark(trail, i, at, up, w.width, slip, press, fast, on_, loose, wet)
		_wheel_dust(delta, debt, i, at, r.vel, slip, press, fast, on_, loose, wet, w.feature_water, w.flat)
	_breath(delta, debt, r, car, xf, fast, on)
	_debt[r.id] = debt


## A strip from where this wheel was to where it is, once it is long enough.
func _mark(trail: Array, i: int, at: Vector3, up: Vector3, wide: float, slip: float, press: float, fast: float, on_: Dictionary, loose: bool, wet: float) -> void:
	var k := 0.0
	if loose:
		k = clampf(0.25 + slip * 0.12, 0.0, 0.7) * minf(press, 1.2) * smoothstep(0.4, 2.0, fast + slip)
	else:
		k = clampf((slip - SLIDES) / 5.0, 0.0, 1.0) * float(on_.get("mark", 0.5)) * minf(press, 1.3) * (1.0 - 0.75 * smoothstep(0.35, 0.8, wet))
	var was: Array = trail[i]
	var here := to_local(at)
	if k < 0.03 and (was.is_empty() or float(was[1]) < 0.03):
		trail[i] = [here, 0.0]
		return
	if was.is_empty():
		trail[i] = [here, k]
		return
	var from: Vector3 = was[0]
	var run := here - from
	var long := run.length()
	if long > 4.0:                     # it was put somewhere else
		trail[i] = [here, k]
		return
	if long < STEP and k >= 0.03:
		return
	if long > 0.05:
		var c := Color(0.012, 0.012, 0.013)
		if on_.has("mark_color"):
			c = Color(on_.mark_color[0], on_.mark_color[1], on_.mark_color[2]).srgb_to_linear()
		elif loose:
			c = Color(on_.base_color[0], on_.base_color[1], on_.base_color[2]).srgb_to_linear() * 0.62
		c.a = 0.85
		var ahead := run / long
		var side := ahead.cross(up).normalized()
		var top := side.cross(ahead).normalized()
		# A plane's V runs towards +z, so +z is the way it went. A tire that goes sideways leaves its whole length.
		_marks.set_instance_transform(_next, Transform3D(Basis(side * wide * 1.05, top, ahead * (long + 0.03)), from + run * 0.5 + top * (0.012 + 0.004 * float(_next % 5) * 0.25)))
		_marks.set_instance_color(_next, c)
		_marks.set_instance_custom_data(_next, Color(_time, _dice.randf(), float(was[1]), k))
		_next = (_next + 1) % STRIPS
		strips += 1
		_marks.visible_instance_count = mini(strips, STRIPS)
	trail[i] = [here, k]


func _wheel_dust(delta: float, debt: PackedFloat32Array, i: int, at: Vector3, vel: Vector3, slip: float, press: float, fast: float, on_: Dictionary, loose: bool, wet: float, water: float, flat: bool) -> void:
	var rate := 0.0
	var kind := 0
	var hard := clampf((slip - SMOKES) / 8.0, 0.0, 1.0) * minf(press, 1.3)
	if water > 0.002 and fast > 3.0:
		kind = 1
		rate = 26.0 * clampf(fast / 14.0, 0.2, 1.4)
	elif not loose and wet > 0.45 and (fast > 7.0 or hard > 0.0):
		kind = 2
		rate = clampf((fast - 6.0) / 16.0, 0.0, 1.0) * 15.0 * smoothstep(0.45, 0.8, wet) + hard * 14.0
	elif loose:
		kind = 3 if wet < 0.6 else 4
		rate = clampf(fast / 16.0, 0.0, 1.0) * 12.0 + clampf(slip / 7.0, 0.0, 1.0) * 22.0
	elif hard > 0.0:
		kind = 5
		rate = 8.0 + 17.0 * hard
	if flat and not loose and fast > 6.0 and _dice.randf() < delta * 40.0:
		_spark(at, vel * 0.5, 2)
	if rate <= 0.0:
		return
	debt[i] += rate * delta
	while debt[i] >= 1.0:
		debt[i] -= 1.0
		var off := Vector3(_dice.randf_range(-0.12, 0.12), _dice.randf_range(0.0, 0.08), _dice.randf_range(-0.12, 0.12))
		var dust: Array = on_.dust
		match kind:
			1:                             # thrown out of a puddle
				_puff(at + off, vel * 0.35 + _any(1.0) * Vector3(2.4, 0, 2.4) + Vector3.UP * _dice.randf_range(1.2, 3.4), Color(0.62, 0.67, 0.70, 0.5), 0.12, 0.8, 0.55, 0.55)
			2:                             # hangs behind the car as mist
				_puff(at + off + Vector3.UP * 0.1, vel * 0.42 + _any(0.5) + Vector3.UP * _dice.randf_range(0.3, 1.1), Color(0.60, 0.64, 0.67, 0.12 + 0.1 * minf(fast / 25.0, 1.0)), 0.25, 1.5, 0.8, 0.06)
			3:
				var c := Color(dust[0], dust[1], dust[2]).srgb_to_linear()
				c.a = float(dust[3]) * clampf(0.35 + fast / 30.0 + slip / 14.0, 0.0, 1.0) * 0.8
				_puff(at + off, vel * 0.25 + _any(0.6) + Vector3.UP * _dice.randf_range(0.3, 1.0), c, 0.25, 1.9, _dice.randf_range(0.9, 1.9), -0.01)
			4:                             # clods
				var c := Color(dust[0], dust[1], dust[2]).srgb_to_linear() * 0.35
				c.a = 1.0
				_puff(at + off, vel * 0.3 + _any(1.0) + Vector3.UP * _dice.randf_range(1.5, 3.5), c, _dice.randf_range(0.02, 0.06), 0.0, 0.8, 1.0, 0.0, 1.0)
			5:
				_puff(at + off, vel * 0.22 + _any(0.5) + Vector3.UP * _dice.randf_range(0.25, 0.8), Color(0.46, 0.47, 0.49, 0.09 + 0.20 * hard), 0.3, 2.2, _dice.randf_range(1.0, 2.1), -0.03)


## The exhaust: a little steam in the cold, more on the gas, blue when the engine is worn. And a radiator that boils.
func _breath(delta: float, debt: PackedFloat32Array, r: Cars.Row, car: Car, xf: Transform3D, fast: float, on: bool) -> void:
	var shape: Dictionary = Cars.Models.row(r.model).shape
	if on and car.motor.is_empty() and shape.has("back") and not Cars.Models.pedal(r.model):
		var gas: float = car.throttle_input if not car.freeze else 0.2
		var worn := clampf(car.fluids.wear, 0.0, 1.0)
		var cold := smoothstep(22.0, 8.0, air)
		debt[4] += delta * (1.0 - smoothstep(6.0, 22.0, fast)) * (2.5 + 9.0 * gas) * maxf(cold, worn)
		while debt[4] >= 1.0:
			debt[4] -= 1.0
			var at := xf * Vector3(float(shape.width) * 0.28, 0.27, float(shape.back) + 0.03)
			var c := Color(0.55, 0.57, 0.60, 0.10 + 0.09 * gas).lerp(Color(0.18, 0.19, 0.23, 0.45), worn)
			_puff(at, r.vel * 0.55 + xf.basis.z * (0.8 + 1.6 * gas) + _any(0.15) + Vector3.UP * 0.15, c, 0.07, 0.65, _dice.randf_range(0.7, 1.3), -0.02)
	var boil := maxf(car.fluids.steam, 0.7 * smoothstep(0.75, 1.0, car.fluids.wear) if on else 0.0)
	if boil > 0.05 and shape.has("nose"):
		debt[5] += delta * 16.0 * boil
		while debt[5] >= 1.0:
			debt[5] -= 1.0
			var at := xf * Vector3(_dice.randf_range(-0.4, 0.4) * float(shape.width), float((shape.get("hood", [0.8, 0.8]) as Array)[1]) if shape.get("hood") is Array else 0.8, float(shape.nose) * _dice.randf_range(0.6, 0.95))
			var black := smoothstep(0.7, 1.0, car.fluids.wear)
			_puff(at, r.vel * 0.5 + Vector3.UP * _dice.randf_range(0.8, 1.7) + _any(0.3), Color(0.7, 0.72, 0.74, 0.3).lerp(Color(0.05, 0.05, 0.055, 0.6), black), 0.25, 1.9, _dice.randf_range(1.2, 2.4), -0.05)


func _hit(r: Cars.Row, dv: float, at: Vector3) -> void:
	if dv < 2.0 or fleet.near.get(r.id) == null:
		return
	var p := world.from_world(at.x, at.y, at.z)
	var here := world.global_transform * p
	if not Cars.Models.boat(r.model):
		_spark(here, r.vel * 0.4, clampi(int(dv * 2.0), 3, 26))
	for i in clampi(int(dv * 0.8), 1, 9):
		_puff(here + _any(0.3), r.vel * 0.2 + _any(1.2) + Vector3.UP * 0.4, Color(0.34, 0.33, 0.31, 0.3), 0.25, 1.3, _dice.randf_range(0.6, 1.2), 0.0)


func _spark(at: Vector3, vel: Vector3, n: int) -> void:
	for i in n:
		_puff(at, vel + _any(3.5) + Vector3.UP * _dice.randf_range(0.5, 3.0), Color(4.5, 2.3, 0.7, 1.0), _dice.randf_range(0.015, 0.032), 0.0, _dice.randf_range(0.2, 0.6), 1.0, 1.0, 1.0)


func _any(k: float) -> Vector3:
	return Vector3(_dice.randf_range(-k, k), _dice.randf_range(-k, k) * 0.5, _dice.randf_range(-k, k))


## For whoever else throws something up: src/view/skiffs_view.gd.
func puff(at: Vector3, vel: Vector3, c: Color, size: float, grow: float, life: float, fall: float, hard: float = 0.0) -> void:
	_puff(at, vel, c, size, grow, life, fall, 0.0, hard)


## at, vel: global. grow: m it gets wider by, life: s, fall: share of gravity, less than 0 rises.
func _puff(at: Vector3, vel: Vector3, c: Color, size: float, grow: float, life: float, fall: float, glow: float = 0.0, hard: float = 0.0) -> void:
	var i := puffs
	if i >= PUFFS:
		if hard == 0.0:
			return
		i = _dice.randi() % PUFFS
	else:
		puffs += 1
	_p[i] = to_local(at)
	_v[i] = vel
	_c[i] = c
	var o := i * NUMBERS
	_n[o] = 0.0
	_n[o + 1] = life
	_n[o + 2] = size
	_n[o + 3] = grow
	_n[o + 4] = fall
	_n[o + 5] = glow
	_n[o + 6] = _dice.randf()
	_n[o + 7] = hard


func _drift(delta: float, cam: Camera3D) -> void:
	var i := 0
	while i < puffs:
		var o := i * NUMBERS
		_n[o] += delta
		if _n[o] < _n[o + 1]:
			i += 1
			continue
		puffs -= 1                     # the last one takes its place
		_p[i] = _p[puffs]
		_v[i] = _v[puffs]
		_c[i] = _c[puffs]
		for k in NUMBERS:
			_n[o + k] = _n[puffs * NUMBERS + k]
	var face := cam.global_basis.orthonormalized()
	var drag := exp(-2.6 * delta)
	for j in puffs:
		var o := j * NUMBERS
		var v := _v[j]
		v.y -= GRAVITY * _n[o + 4] * delta
		if _n[o + 7] == 0.0:
			v *= drag
		_v[j] = v
		var p := _p[j] + v * delta
		_p[j] = p
		var k := _n[o] / _n[o + 1]
		var size := _n[o + 2] + _n[o + 3] * sqrt(k)
		_many.set_instance_transform(j, Transform3D(face.scaled(Vector3.ONE * size), p))
		var c := _c[j]
		c.a *= (1.0 - k) * minf(k * 12.0 + 0.3, 1.0) if _n[o + 7] == 0.0 else 1.0 - k * k
		_many.set_instance_color(j, c)
		_many.set_instance_custom_data(j, Color(_n[o + 5], _n[o + 6], _n[o + 7], 0.0))
	_many.visible_instance_count = puffs
