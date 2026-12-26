extends "res://tools/tests/test_base.gd"
## Posts that bend (src/props/poles.gd): the shape itself, then cars at all speeds and from all sides into lamps, traffic
## lights, signs and meters; walls behind them, saving, and the bytes somebody else gets.

const Sea := preload("res://src/world/sea.gd")
const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Props := preload("res://src/props/props.gd")
const Bend := preload("res://src/props/bend.gd")
const BentMesh := preload("res://src/view/bent_mesh.gd")
const Things := preload("res://src/view/things.gd")
const GunView := preload("res://src/view/gun_view.gd")
const PowerView := preload("res://src/view/power_view.gd")
const Under := preload("res://src/world/underfoot.gd")

## Sparks and sounds, without anybody shooting.
class Quiet extends GunView:
	func _ready() -> void:
		sound = Sound.new()
		sound.world = world
		add_child(sound)
		for n in BITS:
			_b.append({})

var world: Origin
var players: Players
var cars: Cars
var props: Props


func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	Game.open_world("poles_test", 1)
	Game.state.props.clear()
	_go()


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _box(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = at
	b.set_meta(&"surface", "tarmac")
	world.add_child(b)


func _set_up(things: Array) -> void:
	Sea.level = -50.0
	world = Origin.new()
	add_child(world)
	world.focus = Node3D.new()
	world.add_child(world.focus)
	_box(Vector3(800, 2, 800), Vector3(0, -1, 0))
	players = Players.new()
	players.setup(world, Spots.new(), null)
	players.read_input = func() -> Cmd: return Cmd.new()
	add_child(players)
	cars = Cars.new()
	cars.setup(world, players)
	add_child(cars)
	props = Props.new()
	props.setup(world, players, cars, things)
	add_child(props)
	players.mine().put(Vector3(0, 0.05, 6))
	await _steps(10)


func _clear() -> void:
	for n: Node in [props, cars, players, world]:
		n.queue_free()
	await _steps(2)


func _go() -> void:
	_shape()
	_mesh()
	await _drive()
	await _sides()
	await _wall()
	await _kept()
	await _wires()
	Game.close_world()
	done("POLES")


func _shape() -> void:
	var none := Bend.line(PackedByteArray())
	check(Bend.spot(none, Vector3(0.2, 6.9, -2.1)).origin.distance_to(Vector3(0.2, 6.9, -2.1)) < 0.001, "without a bend everything is where it was")
	for a: float in [0.0, 1.0, 2.5, 4.4]:
		var way := Vector3(cos(a), 0, sin(a))
		var b := Bend.pack(a, 0.8, 0.6, 0.5, 0.0)
		check(Bend.way(b).dot(way) > 0.9999 and absf(Bend.lean(b) - 0.6) < 0.001, "the bytes keep the direction (%.1f)" % a)
		var l := Bend.line(b)
		var top := Bend.spot(l, Vector3(0, 7, 0))
		check(top.origin.dot(way) > 3.0 and absf(top.origin.dot(Vector3.UP.cross(way))) < 0.01, "it leans that way, not another (%s)" % top.origin)
		check(top.basis.y.angle_to(Vector3.UP) - 0.6 < 0.01, "as far as it says")
		var long := 0.0
		for n in 70:
			long += Bend.spot(l, Vector3(0, n * 0.1, 0)).origin.distance_to(Bend.spot(l, Vector3(0, n * 0.1 + 0.1, 0)).origin)
		check(absf(long - 7.0) < 0.03, "and is no longer or shorter than it was (%.3f m)" % long)
	for f: float in [0.1, 0.7, 1.4]:
		check(absf(Bend.foot_of(Bend.push_of(f, 0.5), 0.5) - f) < 0.001, "push and lean are the same thing")


func _mesh() -> void:
	Props.prepare()
	for id: String in Props.rows:
		if not Props.rows[id].has("bend"):
			continue
		var worst := 0.0
		var n := 0
		var usec := 0
		for p: Array in Things.pieces_of(Props.rows[id]):
			var was: ArrayMesh = p[0]
			var part := BentMesh.cut(was)
			var out := ArrayMesh.new()
			BentMesh.bend(part, Bend.line(PackedByteArray()), out)
			worst = maxf(worst, absf(_area(out) - _area(was)))
			n += part.low.size() + part.high.size()
			var t0 := Time.get_ticks_usec()
			BentMesh.bend(part, Bend.line(Bend.pack(1.0, 0.8, 0.6, 0.5, 0.2)), out)
			usec += Time.get_ticks_usec() - t0
			check(absf(_area(out) - _area(was)) < _area(was) * 0.35, "%s: bent, it still has its skin" % id)
		check(worst < 0.002, "%s: cut up it looks the same (%.4f m2 off)" % [id, worst])
		note("%s: %d points, %.2f ms to bend" % [id, n, usec / 1000.0])


static func _area(m: ArrayMesh) -> float:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var out := 0.0
	for k in range(0, idx.size(), 3):
		out += (v[idx[k + 1]] - v[idx[k]]).cross(v[idx[k + 2]] - v[idx[k]]).length() * 0.5
	return out


## A car into thing i from `from`, m/s. What came of it.
func _ram(i: int, from: Vector3, v: Vector3, model: String = "overlook", steps: int = 100) -> Dictionary:
	var at := props.home[i].origin
	players.mine().put(at + Vector3(3.5, 0.05, 3.5))
	await _steps(2)
	var r := cars.add(model, 0, at + from + Vector3.UP * 0.45, atan2(-v.x, -v.z))
	await _steps(12)
	r.car.driven = true
	r.car.wake()
	r.car.drivetrain.gear = 0
	r.car.linear_velocity = v
	var least := INF
	var worst := 0.0
	var was := r.car.linear_velocity
	for n in steps:
		await _steps(1)
		least = minf(least, r.car.linear_velocity.dot(v.normalized()))
		worst = maxf(worst, (r.car.linear_velocity - was).length())
		was = r.car.linear_velocity
	var out := {"left": least, "worst": worst, "lean": props.lean(i), "loose": props.flags(i) & Props.F.LOOSE != 0, "dent": r.shape != null and r.shape.number > 0, "at": r.at - at}
	if props.bent(i).size() == Bend.SIZE:
		out["way"] = props.home[i].basis * Bend.way(props.bent(i))
	cars.remove(r.id)
	await _steps(3)
	return out


func _drive() -> void:
	var things: Array = []
	for n in 12:
		things.append([["lamp", "lamp", "lamp", "lamp", "stop", "stop", "stop", "signal", "signal", "meter", "bollard", "stop"][n], n * 14.0, 0.0, -20.0, 0.7 * n, 0.0, 0.0])
	await _set_up(things)
	var back := Vector3(0, 0, 3.4)
	var go := Vector3(0, 0, -1)
	var a := await _ram(0, back, go * 1.0)
	note("lamp 1 m/s %s" % a)
	check(a.lean < 0.09 and not a.loose, "a nudge hardly bends a lamp post")
	var last := 0.0
	for t: Array in [[1, 4.0], [2, 7.0]]:
		var b := await _ram(t[0], back, go * float(t[1]))
		note("lamp %.0f m/s %s" % [t[1], b])
		check(not b.loose and b.lean > last + 0.1 and (b.way as Vector3).dot(go) > 0.97, "%.0f m/s bends it, away from the car (%.0f degrees)" % [t[1], rad_to_deg(b.lean)])
		check(b.left < 1.0, "and it stops the car (%.1f m/s left)" % b.left)
		check(b.at.z > 0.5, "which is still on its side of it (%.1f m)" % b.at.z)
		last = b.lean
	check(props.place(2).basis.y.y > 0.99, "the bolts hold")
	var c := await _ram(3, back, go * 18.0)
	note("lamp 18 m/s %s" % c)
	check(c.loose and c.lean > 0.3 and c.left > 6.0 and c.dent, "18 m/s takes it off its bolts, with a kink in it, and goes on")
	for t: Array in [[4, 6.0], [5, 11.0]]:
		var b := await _ram(t[0], back, go * float(t[1]))
		note("stop sign %.0f m/s %s" % [t[1], b])
		check(not b.loose and b.lean > 1.2 and (b.way as Vector3).dot(go) > 0.95, "a stop sign goes down flat, the way the car went (%.0f degrees at %.0f m/s)" % [rad_to_deg(b.lean), t[1]])
		check(b.at.z < -1.0 and b.worst < 1.6, "and the car goes over it (%.1f m/s left)" % b.left)
		check(props.spot(t[0], Vector3(0, 2.3, 0)).origin.y < 0.6, "its face is on the ground")
	var d := await _ram(6, back, go * 25.0)
	check(d.loose, "at 25 m/s it flies")
	var e := await _ram(7, back, go * 8.0)
	note("signal 8 m/s %s" % e)
	check(not e.loose and e.lean > 0.2 and e.dent, "a traffic light bends, and the car has a dent")
	var f := await _ram(8, back, go * 20.0)
	check(f.loose, "or comes off")
	var g := await _ram(9, back, go * 5.0)
	check(not g.loose and g.lean > 0.7, "a parking meter lies down (%.0f degrees)" % rad_to_deg(g.lean))
	var h := await _ram(10, back, go * 7.0)
	note("bollard 7 m/s %s" % h)
	check(not h.loose and h.lean > 0.1 and h.left < 1.0, "a bollard leans and holds")
	# A gentle push with the engine.
	await _clear()


func _sides() -> void:
	Game.state.props.clear()
	var things: Array = []
	for n in 8:
		things.append(["stop", n * 14.0, 0.0, 0.0, 0.9 * n])
	things.append(["stop", 0.0, 0.0, 40.0, 0.0])
	things.append(["lamp", 20.0, 0.0, 40.0, 1.0, 0.0, 0.0])
	await _set_up(things)
	for n in 8:
		var a := TAU * n / 8.0
		var v := Vector3(cos(a), 0, sin(a)) * 7.0
		var b := await _ram(n, v * -0.5, v)
		var face := props.spot(n, Vector3(0, 2.3, 0)).basis.z
		check(absf(face.y) > 0.97, "with its face flat on the ground (%.2f)" % face.y)
		check(b.lean > 1.1 and (b.way as Vector3).dot(v.normalized()) > 0.95, "from %d degrees it goes down along the car's way (%.2f)" % [roundi(rad_to_deg(a)), (b.way as Vector3).dot(v.normalized())])
	# Twice: one that lies there comes up again under a car from the other side, or stays down; never a wall.
	var one := await _ram(8, Vector3(0, 0, 3.5), Vector3(0, 0, -7))
	var two := await _ram(8, Vector3(0, 0, -5.5), Vector3(0, 0, 7))
	note("lying: %s then %s" % [one, two])
	check(one.lean > 1.1 and two.left > 3.0, "one that lies there stops nobody (%.1f m/s left)" % two.left)
	# Clipped with a corner, and backwards.
	var c := await _ram(9, Vector3(0.75, 0, 3.4), Vector3(0, 0, -7))
	note("lamp with the corner %s" % c)
	check(c.lean > 0.1 and c.at.length() > 0.8, "a corner bends it too")
	await _clear()


## With a house behind it, it leans against that and no further.
func _wall() -> void:
	Game.state.props.clear()
	await _set_up([["lamp", 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], ["lamp", 20.0, 0.0, 0.0, 0.0, 0.0, 0.0]])
	_box(Vector3(20, 20, 2), Vector3(0, 10, -3.5))
	await _steps(5)
	var a := await _ram(0, Vector3(0, 0, 3.4), Vector3(0, 0, -7.5))
	var top := props.spot(0, Vector3(0, 7.0, 0)).origin
	check(a.lean > 0.05 and top.z > -2.6, "a lamp post leans against the wall behind it, not through it (z %.2f)" % top.z)
	var l: Props.Live = props.live[1]
	props.shove(1, Vector3(90, 0, 0))
	check(l != null and props.lean(1) == 0.0 and props.poles.sways.has(1), "a bat only makes it sing")
	await _steps(5)
	check(props.spot(1, Vector3(0, 7, 0)).origin.distance_to(Vector3(20, 7, 0)) > 0.01, "which one can see")
	await _steps(400)
	check(not props.poles.sways.has(1) and props.moved.get(1) == null, "and then it stands as before")
	props.shove(1, Vector3(900, 0, 0))
	check(props.lean(1) > 0.02 and props.flags(1) & Props.F.LOOSE == 0, "a bang bends it (%.2f)" % props.lean(1))
	props.shove(1, Vector3(5000, 300, 0))
	check(props.flags(1) & Props.F.LOOSE != 0, "a big one takes it along")


func _kept() -> void:
	var was: PackedByteArray = props.bent(0)
	var line := Bend.line(was)
	var hit := 0
	for y: float in [0.4, 1.0, 3.0, 5.0]:
		var at := props.home[0] * Bend.spot(line, Vector3(0, y, 0)).origin
		hit += int(Props._inside(props.live[0], props.live[0].body.transform.affine_inverse() * world.from_world(at.x, at.y, at.z), 0.05))
	check(hit == 4, "a bullet hits it where it is now (%d of 4)" % hit)
	var x := Game.props.extra(1)
	check(x.size() == Props.EXTRA + Bend.SIZE and x.slice(Props.EXTRA) == was, "others are told")
	var file := Game.state.save.capture(Game.state.meta())
	var data: Dictionary = bytes_to_var(var_to_bytes(file.sections.props.data))
	var things := props.list.duplicate(true)
	await _clear()
	Game.state.props.assign(data)
	await _set_up(things)
	check(was.size() == Bend.SIZE and props.bent(0) == was, "it is bent the same after loading")
	props.put_back(0)
	check(props.bent(0).is_empty() and props.spot(0, Vector3(0, 7, 0)).origin.distance_to(Vector3(0, 7, 0)) < 0.001, "put back, it is straight")
	await _clear()
	Game.state.props.clear()


## Wooden poles, and what hangs between them.
func _wires() -> void:
	await _set_up([["powerpole", 0, 0, 0, 0.0, 0], ["powerpole_can", 0, 0, 36, 0.0, 1], ["powerpole", 0, 0, 72, 0.0, 1], ["powerpole", 0, 0, 200, 0.0, 0],
		["lamp", 1.0, 0, 48, 0.0, 0.0, 0.0], ["lamp", 1.0, 0, 190, 0.0, 0.0, 0.0]])
	var guns := Quiet.new()
	guns.world = world
	world.add_child(guns)
	var things := Things.new()
	things.world = world
	things.props = props
	things.guns = guns
	var lamps := Things.Lamps.new()
	lamps.setup(props, null, null)
	add_child(lamps)
	things.lamps = lamps
	world.add_child(things)
	var power := PowerView.new()
	power.world = world
	power.props = props
	power.things = things
	power.guns = guns
	world.add_child(power)
	power.update(0.1, Vector3(0, 2, 30))
	check(power.spans.size() == 2 and power.multimesh.visible_instance_count == 2 * PowerView.EACH, "two spans between three poles, none to the one far off")
	check(absf(power.spans[0].low - 5.65) < 0.1, "they hang (%.2f m up)" % power.spans[0].low)
	check(things.stands(4) and power.spans[0].parted == 0, "and there is power")
	var out := await _ram(1, Vector3(-6, 0, 0), Vector3(7, 0, 0))
	for n in 4:
		power.update(0.1, Vector3(0, 2, 30))
	check(props.flags(1) & Props.F.LOOSE == 0 and props.lean(1) > 0.02, "a slow car only pushes it askew (%.2f rad, %s)" % [props.lean(1), out])
	check(power.spans[0].parted == 0 and things.stands(4), "the wires hold")
	await _ram(1, Vector3(-9, 0, 0), Vector3(26, 0, 0), "overlook", 260)
	for n in 4:
		power.update(0.1, Vector3(0, 2, 30))
	check(props.flags(1) & Props.F.LOOSE != 0, "a fast one breaks it off")
	check(props.place(1).basis.y.y < 0.5, "it falls (%.2f)" % props.place(1).basis.y.y)
	check(absf(props.place(1).origin.y) < 0.4 and (props.place(1) * Vector3(0, 9, 0)).y > -0.1, "onto the street, not into it (%.2f and %.2f)" % [props.place(1).origin.y, (props.place(1) * Vector3(0, 9, 0)).y])
	check(power.spans[0].parted != 0 and power.spans[0].sparks > 0.0 and power._stumps.visible_instance_count == 1, "the wires part and spark, a stump stays")
	var low := power.spans[0].low
	check(low > -0.05 and low < 0.2, "and lie on the ground (%.2f)" % low)
	check(lamps.out.has(4) and lamps.out.size() == 1,  "and the rules know it: nobody sees by that light")
	check(not things.stands(4) and things.stands(5), "the lamp beside it is out, the one far off isn't")
	props.put_back(1)
	await _steps(6)
	for n in 4:
		power.update(0.1, Vector3(0, 2, 30))
	check(power.spans[0].parted == 0 and things.stands(4), "put up again, everything is as it was")
	lamps.queue_free()
	await _clear()
