extends Node3D
## What a hit leaves behind: chips, dust and holes by what was hit (data/materials.json), and blood (data/blood.json): drops that
## fly and land, spray on the wall behind, runs, drips off whoever is hurt, smears, prints of shoes that stepped in something.
## Looks only: every machine works its own out of what it sees happen, so no two agree on where a drop lies and nothing may ask.
## Child of src/view/gun_view.gd, whose coordinates it shares. docs/systems/impacts.md

const Marks := preload("res://src/view/marks.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const Liquids := preload("res://src/world/liquids.gd")
const Weather := preload("res://src/world/weather.gd")
const Players := preload("res://src/actors/players.gd")
const Person := preload("res://src/view/person.gd")
const Cost := preload("res://src/core/cost.gd")
const Ring := Marks.Ring
const Cell := Marks.Cell
const TABLE := "res://data/blood.json"
const NEAR := 70.0                 # m from the eye: past that nobody sees a drop
const STRIDE := 0.72               # m
const STRAW := Color(0.42, 0.33, 0.16)
const NINE := 0.64                 # cm2: `wide` in materials.json is for a 9 mm

var guns: Node3D                   # src/view/gun_view.gd, which holds us: preloading it would go in a circle
var liquids: Liquids = null
var weather: Weather = null
var marks := Marks.new()
var row: Dictionary = {}
var bleeding: Dictionary = {}      # person -> [s left, how badly 0 .. 1, s to the next drip, where the last one fell]
var treads: Dictionary = {}        # person -> [color, prints left, left foot next]
var hurt: Dictionary = {}          # person -> [Person.wounds(), s left]: bloody clothes are drawn anew (crowd.gd, redress) and must not heal them
var _walk: Dictionary = {}         # person -> where they last put a foot down
var _fresh := Color()
var _dice := RandomNumberGenerator.new()      # looks only


func _ready() -> void:
	row = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	_fresh = Color(float(row.color[0]), float(row.color[1]), float(row.color[2])).srgb_to_linear()
	marks.tell(row)
	add_child(marks)
	guns.combat.hit.connect(_hit)
	guns.combat.back.connect(_healed)
	guns.people.crowd.made.connect(_made)
	Settings.changed.connect(_setting)


func _exit_tree() -> void:
	Settings.changed.disconnect(_setting)


func watch(p_liquids: Liquids, p_weather: Weather) -> void:
	liquids = p_liquids
	weather = p_weather
	liquids.boomed.connect(_boom)


func _setting(key: String) -> void:
	if key == "game/blood" and not bloody():
		marks.clear_blood()
		bleeding.clear()
		hurt.clear()
		for p: Person in guns.people.shown.values():
			p.mend()


static func bloody() -> bool:
	return bool(Settings.value("game/blood"))


func _r(a: float, b: float) -> float:
	return _dice.randf_range(a, b)


## Only what stands still: marks on a door or a car would stay in the air when it moves. {} or the ray's answer, our coordinates.
func _ray(from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var q := PhysicsRayQueryParameters3D.create(from + guns.position, to + guns.position, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or not h.collider is StaticBody3D or h.collider is AnimatableBody3D or h.normal == Vector3.ZERO:
		return {}
	h.position = (h.position as Vector3) - guns.position
	return h


func _ground(at: Vector3, deep: float = 3.0) -> Dictionary:
	return _ray(at + Vector3.UP * 0.25, at + Vector3.DOWN * deep)


func _open(at: Vector3) -> bool:
	return _ray(at + Vector3.UP * 0.3, at + Vector3.UP * 40.0).is_empty()


func _far(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and (cam.global_position - guns.position).distance_squared_to(at) > NEAR * NEAR


# ------------------------------------------------------------------------------------------------------- things that are hit
## at: our coordinates. dust: linear, the color of the stuff.
func struck(at: Vector3, normal: Vector3, material: String, what: String, bullet: Ballistics.Bullet, dust: Color) -> void:
	if material == "flesh":
		_flesh(at, -normal, what, bullet)
		return
	var m: Dictionary = Ballistics.materials[material]
	var pellet := bullet != null and bullet.pellet > 0
	var few := 0.4 if pellet else 1.0
	if material == "water":
		for i in int(9 * few):
			guns._bit(at, Vector3(_r(-0.7, 0.7), _r(1.5, 4.5), _r(-0.7, 0.7)), 0.09, 0.25, 0.7, Color(0.5, 0.55, 0.57, 0.8), 0.0, 1.0)
		return
	var floor_ := -INF
	if int(m.chips) > 0 and not _far(at):
		var g := _ground(at + normal * 0.15)
		if not g.is_empty():
			floor_ = (g.position as Vector3).y
	for i in int(ceilf(5 * few)):
		guns._bit(at + normal * 0.03, normal * _r(0.4, 2.2) + guns._any() * 0.8, 0.05, 0.5, _r(0.3, 0.9), dust, 0.0, 0.25)
	if float(m.hang) > 0.0 and not pellet:       # and some of it stays in the air
		var c := dust
		c.a = 0.3 * float(m.hang)
		for i in 2:
			guns._bit(at + normal * 0.12, normal * _r(0.5, 1.1) + Vector3(_r(-0.2, 0.2), 0.12, _r(-0.2, 0.2)), 0.08, 0.4 * float(m.hang), _r(1.2, 2.4), c, 0.0, -0.012)
	for i in int(int(m.chips) * few):
		var c := dust * _r(0.6, 1.1)
		c.a = 1.0
		guns._bit(at + normal * 0.02, normal * _r(0.8, 3.4) + guns._any() * 1.3 + Vector3.UP * 0.6, _r(0.012, 0.035), 0.0, _r(2.0, 5.0), c, 0.0, 1.0, floor_)
	var hot := float(m.spark)
	if hot > 0.0 and what != "blow":
		guns._bit(at + normal * 0.03, Vector3.ZERO, 0.10 + 0.08 * hot, 0.0, 0.035, Color(3.0, 2.0, 1.0, 1.0), 1.0, 0.0)
	for i in int(hot * 7.0 * few):
		guns._bit(at + normal * 0.02, normal * _r(1.0, 5.0) + guns._any() * 3.0, 0.018, 0.0, _r(0.12, 0.45), Color(4.0, 2.0, 0.6, 1.0), 1.0, 1.0, floor_)
	if what != "blow" and what != "plate":
		hole(at, normal, m, dust, what == "out", bullet)
		if material == "glass" and floor_ > -INF:
			_splinters(Vector3(at.x, floor_, at.z) + normal * _r(0.1, 0.5), 0.5)


func hole(at: Vector3, n: Vector3, m: Dictionary, dust: Color, out: bool, bullet: Ballistics.Bullet) -> void:
	if String(m.mark) == "" or _ray(at + n * 0.05, at - n * 0.05).is_empty():
		return
	var size := float(m.wide) * _r(0.85, 1.2)
	if bullet != null:
		size *= clampf(sqrt(bullet.area / NINE), 0.7, 1.5)
	if out:                            # it tears more on the way out
		size *= 1.35
	var c := dust * 1.05
	c.a = 1.0
	# Wood splits along the grain, which goes up a wall; the rest any way round.
	marks.put(Ring.HOLES, Marks.HOLES[String(m.mark)], at, n, Vector2(size, size), Vector3.UP if String(m.mark) == "splinter" and absf(n.y) < 0.7 else Vector3.ZERO, c, 0.6 if String(m.mark) in ["metal", "cracks"] else 0.0)


func _splinters(at: Vector3, size: float) -> void:
	marks.put(Ring.MISC, Cell.SHARDS, at, Vector3.UP, Vector2.ONE * size * _r(0.8, 1.3), Vector3.ZERO, Color(0.45, 0.54, 0.56, 0.8), 0.9)


## A bang: burnt ground, soot up the walls near it, bits of whatever it was. at: world.
func _boom(at: Vector3, power: float) -> void:
	var here: Vector3 = guns._local(at)
	var g := _ground(here + Vector3.UP * 0.3, 4.0)
	if g.is_empty():
		return
	var p: Vector3 = g.position
	marks.put(Ring.MISC, Cell.SCORCH, p, g.normal, Vector2.ONE * 6.5 * power, Vector3.ZERO, Color(0.012, 0.011, 0.01, 0.92))
	for k in 3:
		marks.put(Ring.MISC, Cell.GRIT, p + Vector3(_r(-3, 3), 0.0, _r(-3, 3)) * power, g.normal, Vector2.ONE * _r(1.5, 3.0) * power, Vector3.ZERO, Color(0.10, 0.095, 0.09, 0.9))
	for k in 10:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 10.0)
		var w := _ray(here + Vector3.UP * 0.7, here + Vector3.UP * 0.7 + way * 5.5 * power)
		if w.is_empty() or absf((w.normal as Vector3).y) > 0.4:
			continue
		var near := 1.0 - (w.position as Vector3).distance_to(here) / (6.5 * power)
		var tall := (1.6 + 2.2 * near) * power
		var foot: Vector3 = w.position
		foot.y = p.y + tall * 0.47
		marks.put(Ring.MISC, Cell.SOOT_UP, foot, w.normal, Vector2(tall * 0.9, tall), Vector3.UP, Color(0.012, 0.011, 0.01, 0.4 + 0.5 * near))
	for i in 26:
		var v := Vector3(_r(-1, 1), _r(0.5, 1.6), _r(-1, 1)) * _r(3.0, 8.0) * power
		guns._bit(here + Vector3.UP * 0.4, v, _r(0.03, 0.09), 0.0, _r(3.0, 7.0), Color(0.03, 0.03, 0.03, 1.0), 0.0, 1.0, p.y)


# ------------------------------------------------------------------------------------------------------------------- blood
func _dummy(at: Vector3) -> bool:
	return guns._dummies.values().any(func(p: Person) -> bool: return Vector2(p.position.x - at.x, p.position.z - at.z).length() < 1.1 and absf(p.position.y + 0.9 - at.y) < 1.3)


## dir: the way the bullet or the fist went.
func _flesh(at: Vector3, dir: Vector3, what: String, bullet: Ballistics.Bullet) -> void:
	if _far(at):
		return
	if _dummy(at):
		for i in 5:
			guns._bit(at, dir * _r(-1.5, 1.5) + guns._any() * 1.2, _r(0.015, 0.04), 0.0, _r(0.6, 1.6), STRAW, 0.0, 0.7)
		return
	if not bloody() or bullet != null and bullet.pellet % 3 != 0:
		return
	var open := _open(at)
	var mist := Color(_fresh.r * 0.8, _fresh.g, _fresh.b, 0.7)
	if what == "blow":
		_throw(at, dir * 0.8 + Vector3.UP * 0.4, 1.2, int(row.drops.blow), open)
		guns._bit(at, dir * 0.4, 0.03, 0.12, 0.3, mist, 0.0, 0.3)
		return
	for i in 3:                        # a little back at the shooter, most of it on with the bullet
		guns._bit(at, -dir * _r(0.3, 1.2) + guns._any() * 0.4, 0.03, 0.14, _r(0.2, 0.4), mist, 0.0, 0.5)
	for i in 6:
		guns._bit(at + dir * 0.2, dir * _r(1.0, 3.5) + guns._any() * 0.6, 0.04, 0.22, _r(0.25, 0.55), mist, 0.0, 0.6)
	_throw(at + dir * 0.2, dir * 2.6 + Vector3.UP * 0.5, 1.5, int(row.drops.bullet), open)
	var wall := _ray(at, at + (dir + Vector3.DOWN * 0.12).normalized() * float(row.reach))
	if not wall.is_empty():
		spray(wall.position, wall.normal, dir, (wall.position as Vector3).distance_to(at), open)
		return
	var g := _ground(at + dir * 0.9, 2.5)
	if not g.is_empty():
		spray(g.position, g.normal, dir, 1.3, open)


## Drops that fly and leave a mark where they come down.
func _throw(at: Vector3, v: Vector3, wide: float, n: int, open: bool) -> void:
	var g := _ground(at, 4.0)
	var y: float = (g.position as Vector3).y if not g.is_empty() else -INF
	for i in n:
		guns._bit(at, v * _r(0.3, 1.2) + guns._any() * wide, _r(0.012, 0.03), 0.0, 1.6, Color(_fresh, 1.0), 0.0, 1.0, y, 2 if open else 1)


## One of them is down (src/view/gun_view.gd): long the flatter it came in.
func landed(at: Vector3, v: Vector3, size: float, open: bool) -> void:
	if not bloody():
		return
	var flat := Vector3(v.x, 0.0, v.z)
	var long := clampf(v.length() / maxf(absf(v.y), 0.1), 1.0, 3.2)
	var s := size * _r(2.6, 4.4)
	if long < 1.25:
		marks.put(Ring.BLOOD, Cell.ROUND, at, Vector3.UP, Vector2(s, s), Vector3.ZERO, Color(_fresh, 0.95), 0.9, true, open)
	else:
		marks.put(Ring.BLOOD, Cell.DROP, at, Vector3.UP, Vector2(s * 1.5, s * 1.1 * long), flat, Color(_fresh, 0.95), 0.9, true, open)


## Onto a wall or the ground behind whoever was hit: wider and thinner the further it flew.
func spray(at: Vector3, n: Vector3, dir: Vector3, far: float, open: bool) -> void:
	var on := dir - n * dir.dot(n)
	if on.length() < 0.2:              # straight on: it goes every way, and more of it up than one would think
		on = (Vector3.UP if absf(n.y) < 0.7 else Vector3.ZERO) + guns._any() * 0.7
		on -= n * on.dot(n)
	on = on.normalized()
	var s := clampf(0.45 + far * 0.3, 0.45, 1.25)
	var c := Color(_fresh, clampf(1.0 - far * 0.12, 0.6, 1.0))
	var wall := absf(n.y) < 0.5
	marks.put(Ring.BLOOD, Cell.SPRAY + _dice.randi() % 2, at + on * s * 0.36, n, Vector2(s * 0.85, s), on, c, 0.85, true, open)
	marks.put(Ring.BLOOD, Cell.MIST, at + on * s * 0.15, n, Vector2.ONE * s * 1.1, Vector3.ZERO, c, 0.5, true, open)
	if far < 1.1:
		marks.put(Ring.BLOOD, Cell.SPLAT + _dice.randi() % 3, at, n, Vector2.ONE * _r(0.16, 0.3), Vector3.ZERO, c, 0.95, true, open)
	if wall and _dice.randf() < 0.75:
		_run(at + on * s * _r(0.0, 0.25), n, _r(0.4, 1.0) * clampf(1.4 - far * 0.35, 0.5, 1.2), open)


## A run down a wall, never past the floor.
func _run(top: Vector3, n: Vector3, long: float, open: bool) -> void:
	var g := _ground(top + n * 0.1)
	if not g.is_empty():
		long = minf(long, top.y - (g.position as Vector3).y - 0.03)
	if long > 0.15:
		marks.put(Ring.BLOOD, Cell.DRIP + _dice.randi() % 2, top + Vector3.DOWN * long * 0.5, n, Vector2(_r(0.18, 0.34), long), Vector3.UP, Color(_fresh, 0.95), 0.95, true, open)


func _hit(id: int, zone: int, at: Vector3, by: int, took: float, health: float, sure: bool) -> void:
	var p: Person = guns.people.shown.get(id)
	if guns._dummies.has(id) or not bloody() or not sure:
		return
	# A bullet strikes somewhere on them; a car, a fall and the road are said to be at their feet.
	var here: Vector3 = guns._local(at)
	if took >= float(row.bleeds) and not _far(here):
		var b: Array = bleeding.get_or_add(id, [0.0, 0.0, 0.0, here])
		b[0] = float(row["for"])
		b[1] = clampf(float(b[1]) + took / 80.0, 0.0, 1.0)
	if p == null:
		return
	if took >= 8.0:
		p.wound(zone, clampf(took / 45.0, 0.25, 1.0), here.y - p.position.y if here.y > p.position.y + 0.2 else INF)
		hurt[id] = [p.wounds(), float(row.stays)]
	if took > 20.0 and absf(here.y - p.position.y) < 0.3 and by != 0 and not _far(here):
		var open := _open(p.position + Vector3.UP)
		_throw(p.position + Vector3.UP * 0.6, p.going() * 0.6 + Vector3.UP * 1.2, 1.8, int(row.drops.crash), open)
		var g := _ground(p.position)
		if not g.is_empty():
			marks.put(Ring.BLOOD, Cell.SMEAR if p.going().length() > 2.0 else Cell.SPLAT, g.position, g.normal, Vector2(0.35, 0.9), p.going(), Color(_fresh, 0.9), 0.8, true, open)
	if health == 0.0:
		_slide(p)
		if not Players.is_city(id):    # the city's own bleed for real: src/world/liquids.gd
			get_tree().create_timer(1.6).timeout.connect(_pool.bind(id))


func _made(id: int, p: Person) -> void:
	if hurt.has(id):
		p.wounded(hurt[id][0])


func _healed(id: int) -> void:
	bleeding.erase(id)
	hurt.erase(id)
	var p: Person = guns.people.shown.get(id)
	if p != null:
		p.mend()


func _pool(id: int) -> void:
	var p: Person = guns.people.shown.get(id)
	if p == null or not is_inside_tree() or not bloody():
		return
	var at := p.position
	if p.doll != null and not p.doll.p.is_empty():
		at = p.doll.p[0] - guns.position
	var g := _ground(at)
	if not g.is_empty():
		marks.put(Ring.BLOOD, Cell.POOL, g.position, g.normal, Vector2.ONE * _r(1.0, 1.35), Vector3.ZERO, Color(_fresh, 0.97), 1.0, true, _open(at))


## Whoever drops beside a wall goes down along it.
func _slide(p: Person) -> void:
	if not p.on_foot() or _far(p.position) or _dice.randf() * 100.0 > float(row.smears):
		return
	var from := p.position + Vector3.UP * 0.95
	var best := {}
	for k in 8:
		var w := _ray(from, from + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 8.0) * 0.85)
		if not w.is_empty() and absf((w.normal as Vector3).y) < 0.3 and (best.is_empty() or from.distance_to(w.position) < from.distance_to(best.position)):
			best = w
	if best.is_empty():
		return
	var n: Vector3 = best.normal
	var tall := _r(1.05, 1.4)
	var at: Vector3 = best.position
	var open := _open(from)
	marks.put(Ring.BLOOD, Cell.WIPE, Vector3(at.x, p.position.y + tall * 0.5, at.z), n, Vector2(_r(0.4, 0.55), tall), Vector3.UP.rotated(n, _r(-0.1, 0.1)), Color(_fresh, 0.95), 0.9, true, open)
	if _dice.randf() * 100.0 < float(row.hands):
		var aside := n.cross(Vector3.UP) * _r(0.3, 0.5) * (1.0 if _dice.randf() < 0.5 else -1.0)
		var hand := _ray(from + aside, from + aside - n * 1.0)
		if not hand.is_empty():
			marks.put(Ring.BLOOD, Cell.HAND, hand.position, hand.normal, Vector2(0.21, 0.25), Vector3.UP.rotated(n, _r(-0.5, 0.5)), Color(_fresh, 0.9), 0.6, true, open)


# ------------------------------------------------------------------------------------------------------------- every frame
func update(delta: float) -> void:
	var t0 := Cost.begin()
	marks.update(delta, float(weather.values.get("rain", 0.0)) if weather != null else 0.0)
	var on := bloody()
	for id: int in bleeding.keys():
		var p: Person = guns.people.shown.get(id)
		var b: Array = bleeding[id]
		b[0] = float(b[0]) - delta
		if float(b[0]) <= 0.0 or not on:
			bleeding.erase(id)
		elif p != null and p.on_foot():
			_drip(p, b, delta)
	for id: int in hurt.keys():
		var h: Array = hurt[id]
		h[1] = float(h[1]) - delta
		if float(h[1]) <= 0.0:         # dry and gone, like the rest
			hurt.erase(id)
			if guns.people.shown.has(id):
				(guns.people.shown[id] as Person).mend()
	for id: int in guns.people.shown:
		_step(id, guns.people.shown[id])
	if _walk.size() > guns.people.shown.size() + 40:
		for id: int in _walk.keys():
			if not guns.people.shown.has(id):
				_walk.erase(id)
				treads.erase(id)
	Cost.end(&"impacts", t0)


func _drip(p: Person, b: Array, delta: float) -> void:
	b[2] = float(b[2]) - delta
	var way: Vector3 = p.position - (b[3] as Vector3)
	way.y = 0.0
	var moved := way.length()
	if moved < float(row.every) and float(b[2]) > 0.0 or _far(p.position):
		return
	b[2] = float(row.still) * _r(0.7, 1.3)
	b[3] = p.position
	var g := _ground(p.position)
	if g.is_empty():
		return
	var open := _open(p.position + Vector3.UP * 1.5)
	var k := 0.5 + 0.7 * float(b[1])
	if p.prone() and moved > 0.3 and moved < 2.0:
		marks.put(Ring.BLOOD, Cell.SMEAR, (g.position as Vector3) - way * 0.5, g.normal, Vector2(0.34 * k, moved * 1.35), way, Color(_fresh, 0.85), 0.7, true, open)
	elif moved > 0.4 and moved < 3.0:
		marks.put(Ring.BLOOD, Cell.TRAIL, g.position, g.normal, Vector2(0.2, 0.5) * k, way, Color(_fresh, 0.95), 0.9, true, open)
	else:
		marks.put(Ring.BLOOD, Cell.ROUND, (g.position as Vector3) + Vector3(_r(-0.18, 0.18), 0.0, _r(-0.18, 0.18)), g.normal, Vector2.ONE * _r(0.05, 0.13) * k, Vector3.ZERO, Color(_fresh, 0.95), 0.9, true, open)


## Shoes: what they step in they carry on, a little less with every step.
func _step(id: int, p: Person) -> void:
	var at := p.position
	var was: Vector3 = _walk.get_or_add(id, at)
	var way := at - was
	var far := Vector2(way.x, way.z).length_squared()
	if far < STRIDE * STRIDE:
		return
	_walk[id] = at
	if far > 9.0 or not p.on_foot() or p.prone() or liquids == null:
		return
	if not liquids.pools.is_empty():
		var o: PackedFloat64Array = guns.world.to_world(at + guns.position)
		var in_: Array = liquids.under(Vector3(o[0], o[1], o[2]))
		if not in_.is_empty():
			var r: Dictionary = Liquids.table.rows[in_[0]]
			if r.has("treads") and (in_[0] != "blood" or bloody()):
				var c := _fresh if in_[0] == "blood" else Color(float(r.color[0]), float(r.color[1]), float(r.color[2])).srgb_to_linear()
				treads[id] = [Color(c, 1.0 if in_[0] == "blood" else 0.99), int(row.steps), true]
			return                     # in the wet itself a print doesn't show
	if not treads.has(id):
		return
	var t: Array = treads[id]
	var g := _ground(at)
	if not g.is_empty() and not _far(at):
		var left: bool = t[2]
		way.y = 0.0
		way = way.normalized()
		var c: Color = t[0]
		var red := c.a == 1.0
		c.a = 0.95 * sqrt(float(t[1]) / float(row.steps))
		marks.put(Ring.PRINTS, Cell.SOLE, (g.position as Vector3) + way.cross(Vector3.UP) * (-0.1 if left else 0.1), g.normal, Vector2(0.24, 0.31), way.rotated(Vector3.UP, 0.12 if left else -0.12), c, 0.5, red, red and _open(at + Vector3.UP))
	t[1] = int(t[1]) - 1
	t[2] = not bool(t[2])
	if int(t[1]) <= 0:
		treads.erase(id)
