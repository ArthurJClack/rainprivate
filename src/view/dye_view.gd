extends Node3D
## A dye pack ticking (src/economy/dye.gd), faster and faster, and going off: a dull bang, a hiss, red smoke that rolls out of
## the bag, a pocket or the windows of a car, and red on the ground where that was.

const Origin := preload("res://src/world/origin.gd")
const Dye := preload("res://src/economy/dye.gd")
const Players := preload("res://src/actors/players.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Impacts := preload("res://src/view/impacts.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const RED := Color(0.6, 0.012, 0.1)

var world: Origin
var dye: Dye
var guns: GunView
var _next: Dictionary = {}         # key -> s until it ticks again
var _smokes: Array = []            # [world, car, s left, s until the next puff]
var _tock: AudioStreamPlayer3D
var _hiss: AudioStreamPlayer3D


func _ready() -> void:
	world.shifted.connect(func(_by: Vector3) -> void: position = Vector3.ZERO)
	_tock = _speaker(Locks._wav(0.05, func(t: float, _d: RandomNumberGenerator) -> float: return sin(t * TAU * 2650.0) * 0.35 * clampf((0.04 - t) * 120.0, 0.0, 1.0)), 1.5, 14.0)
	_hiss = _speaker(Locks._wav(2.6, func(t: float, d: RandomNumberGenerator) -> float: return d.randf_range(-0.5, 0.5) * minf(t * 30.0, 1.0) * pow(1.0 - t / 2.6, 1.6)), 3.0, 40.0)
	dye.popped.connect(_popped)


func _speaker(of: AudioStream, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = of
	p.bus = &"SFX"
	p.unit_size = unit
	p.max_distance = far
	add_child(p)
	return p


## Where that one is by now, world.
func _where(x: Array) -> Vector3:
	var said := Vector3(x[3], x[4], x[5])
	if int(x[2]) != 0 and dye.cars.rows.has(int(x[2])):
		return (dye.cars.rows[int(x[2])] as Dye.Cars.Row).at
	if int(x[1]) == Net.my_peer() and dye.players.mine() != null:
		return dye.players.mine().at() + Vector3.UP * 0.8
	return said


func _process(delta: float) -> void:
	var t0 := Cost.begin()
	for key: int in dye.packs:
		var x: Array = dye.packs[key]
		var left := float(x[6]) - (Clock.play_s - float(x[7]))
		_next[key] = float(_next.get(key, 0.0)) - delta
		if float(_next[key]) <= 0.0 and left > -1.0:
			_next[key] = clampf(left * 0.09, 0.09, 1.0)
			var at := _where(x)
			_tock.position = world.from_world(at.x, at.y, at.z)
			_tock.pitch_scale = 1.0 + 0.25 * clampf(1.0 - left / 6.0, 0.0, 1.0)
			_tock.play()
	for key: int in _next.keys():
		if not dye.packs.has(key):
			_next.erase(key)
	for i in range(_smokes.size() - 1, -1, -1):
		var s: Array = _smokes[i]
		s[2] = float(s[2]) - delta
		s[3] = float(s[3]) - delta
		if float(s[2]) <= 0.0:
			_smokes.remove_at(i)
		elif float(s[3]) <= 0.0:
			var k := float(s[2]) / float(Dye.table().wide)
			s[3] = lerpf(0.22, 0.05, k)
			_puff(s, k)
	Cost.end(&"dye_view", t0)


func _puff(s: Array, k: float) -> void:
	var at: Vector3 = s[0]
	var v := Vector3.ZERO
	var r: Dye.Cars.Row = dye.cars.rows.get(int(s[1]))
	if r != null:
		at = r.xf() * Vector3(0.75 if randf() < 0.5 else -0.75, 0.65, randf_range(-0.6, 0.6))
		v = r.vel * 0.25
	guns._bit(world.from_world(at.x, at.y, at.z) - guns.global_position, v + Vector3(randf_range(-0.7, 0.7), randf_range(0.3, 1.1), randf_range(-0.7, 0.7)), 0.12, 1.5, randf_range(1.6, 3.0), Color(RED * randf_range(0.7, 1.3), 0.45 + 0.35 * k), 0.0, -0.03)


func _popped(at: Vector3, car: int) -> void:
	_smokes.append([at, car, float(Dye.table().wide), 0.0])
	_hiss.position = world.from_world(at.x, at.y, at.z)
	_hiss.play()
	guns.sound.say("blow", at, 6.0, 12.0, 0.6)
	guns.sound.say("draw", at, 4.0, 10.0, 0.5)
	var here := world.from_world(at.x, at.y, at.z) - guns.global_position
	for n in 26:
		var v := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.2), randf_range(-1, 1)).normalized() * randf_range(1.0, 5.0)
		guns._bit(here, v, 0.1, randf_range(0.7, 1.5), randf_range(0.7, 1.9), Color(RED * randf_range(0.8, 1.6), 0.7), 0.0, 0.02)
	if car == 0:
		var g := guns.impacts._ground(here, 4.0)
		if not g.is_empty():
			for n in 7:
				guns.impacts.marks.put(Impacts.Ring.MISC, Impacts.Cell.GRIT, (g.position as Vector3) + Vector3(randf_range(-1.1, 1.1), 0.0, randf_range(-1.1, 1.1)), g.normal, Vector2.ONE * randf_range(0.7, 1.7), Vector3.ZERO, Color(RED * 0.55, 0.9))
			for n in 24:               # and a few twenties
				guns._bit(here, Vector3(randf_range(-1.6, 1.6), randf_range(1.0, 3.2), randf_range(-1.6, 1.6)), 0.05, 0.0, randf_range(4.0, 9.0), Color(0.25, 0.32, 0.2, 1.0) if n % 3 else Color(RED * 0.6, 1.0), 0.0, 0.25, (g.position as Vector3).y)
