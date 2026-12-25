extends RefCounted
## Things from the street strapped down in the back of a pickup or on an open trailer: crates, pallets, barrels, whatever
## isn't bolted to the ground. Once tied they have no body of their own: they are where the car is, and weigh on it. A hard
## crash or a roll and they are in the street again. The host decides; everyone knows what is tied where, so nobody has to
## send where it is. Numbers in data/vehicles/towing.json, `freight`.

const Body := preload("res://src/actors/body.gd")
const Models := preload("res://src/vehicles/models.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const GAP := 0.03
const STEP := 0.08                 # m between two places that are tried
const LOOSE := 2                   # props.gd, F: torn off its bolts
const LATE := 0.35                 # s a guest leaves something where it was tied until the host's word on it is there

signal changed(car: int)           # what is tied there, on any machine

var on: Dictionary = {}            # number -> [car, where in its space]
var of: Dictionary = {}            # car -> [numbers], the last one tied last
var room := Callable()             # (car) -> how far back from the cab there is room, src/smuggling/loads.gd
var _props                         # src/props/props.gd
var _late: Dictionary = {}         # guest: number -> s
var _lost: Dictionary = {}         # host: number -> s its car has been missing


func setup(props: Object) -> void:
	_props = props
	Net.calls.on(&"tied", func(_from: int, x: Array) -> void: _heard(x))
	if Net.is_host():
		Net.player_ready.connect(_welcome)
		if _props.cars != null:
			_props.cars.hit.connect(_crashed)
		var saved: Dictionary = Game.state.props.get("tied", {}) if Game.state != null else {}
		for i: int in saved:
			var x: Array = saved[i]
			if x.size() == 2 and takes(i) and _props.moved.has(i):
				_put(i, int(x[0]), x[1])
		if Game.state != null:
			Game.state.props["tied"] = on


func _crashed(r: Object, dv: float, _at: Vector3) -> void:
	if dv > float(_table().holds):
		spill(r.id)


func close() -> void:
	if _props != null and is_instance_valid(_props.cars) and _props.cars.hit.is_connected(_crashed):
		_props.cars.hit.disconnect(_crashed)
	Net.calls.off(&"tied")
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	_props = null


static func _table() -> Dictionary:
	return Pull.table().freight


func _welcome(peer: int) -> void:
	for i: int in on:
		Net.calls.send(&"tied", [i, on[i][0], on[i][1]], peer)


func _heard(x: Array) -> void:
	var i := int(x[0])
	if i < 0 or i >= _props.list.size():
		return
	if int(x[1]) != 0:
		_put(i, int(x[1]), x[2])
	elif on.has(i):
		_late[i] = LATE
		var car := int(on[i][0])
		(of.get(car, []) as Array).erase(i)
		changed.emit(car)


func _tell(i: int) -> void:
	for peer: int in Net.players:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"tied", [i, on[i][0], on[i][1]] if on.has(i) else [i, 0], peer)


func _put(i: int, car: int, at: Transform3D) -> void:
	_take(i)
	if _props.live.has(i):
		_props._drop(i)
	_props._guess.erase(i)
	on[i] = [car, at]
	(of.get_or_add(car, []) as Array).append(i)
	changed.emit(car)


func _take(i: int) -> void:
	_late.erase(i)
	_lost.erase(i)
	if not on.has(i):
		return
	var car := int(on[i][0])
	on.erase(i)
	if of.has(car):                    # on a guest it was off the list before
		(of[car] as Array).erase(i)
		if (of[car] as Array).is_empty():
			of.erase(car)
	changed.emit(car)


# ------------------------------------------------------------------------------------------------------------ what and where
## Is that something one can tie down at all?
func takes(i: int) -> bool:
	if i < 0 or i >= _props.spares and i < _props.pool or _props.broken(i):
		return false
	var row: Dictionary = _props.row_of(i)
	return float(row.mass) <= float(_table().kg) and not row.has("fixed") and (float(row.hold) <= 0.0 or _props.flags(i) & LOOSE != 0) and size_of(row).y < float(_table().high)


static func size_of(row: Dictionary) -> Vector3:
	if row.has("round"):
		return Vector3(float(row.round[0]) * 2.0, float(row.round[1]), float(row.round[0]) * 2.0)
	return Vector3(float(row.box[0][0]), float(row.box[0][1]), float(row.box[0][2])) if row.has("box") else Vector3.ONE * 9.0


func kg(car: int) -> float:
	var sum := 0.0
	for i: int in of.get(car, []):
		sum += _props.weight(i + 1)
	return sum


func any(car: int) -> bool:
	return not (of.get(car, []) as Array).is_empty()


## Half as wide as the floor of a bed is.
static func half_of(shape: Dictionary) -> float:
	return float(shape.width) * 0.5 - (0.24 if not shape.has("flat") else 0.12)


## Where in that car's bed it would go: from the cab back, side by side, and one on top of another. Null: nowhere.
func slot(car: int, i: int) -> Variant:
	var r = _props.cars.rows.get(car)
	if r == null or not takes(i) or r.decked != 0:
		return null
	var s: Dictionary = Models.row(r.model).shape
	if not s.has("bed"):
		return null
	var row: Dictionary = _props.row_of(i)
	var size := size_of(row)
	var low := Towing.floor_of(s) - float(s.ride)
	var half := half_of(s)
	var until := float(s.bed[1]) - 0.05
	if room.is_valid():
		until = minf(until, float(room.call(car)))
	var had: Array = []                # [x, z, half wide, half long, top, may something stand on it, kind]
	for n: int in of.get(car, []):
		var at: Vector3 = (on[n][1] as Transform3D).origin
		var o: Dictionary = _props.row_of(n)
		var b := size_of(o)
		had.append([at.x, at.z, b.x * 0.5, b.z * 0.5, at.y + b.y, o.has("stacks") or o.has("bears"), at.y])
	var free := func(x: float, z: float, y: float) -> bool:
		for h: Array in had:
			if absf(x - float(h[0])) < float(h[2]) + size.x * 0.5 + GAP and absf(z - float(h[1])) < float(h[3]) + size.z * 0.5 + GAP and y < float(h[4]) - 0.01 and y + size.y > float(h[6]) + 0.01:
				return false
		return true
	# [from x, to x, from z, to z, how high]: the floor, then the tops of what bears something.
	var floors: Array = [[-half, half, float(s.bed[0]) + 0.08, until, low]]
	for h: Array in had:
		if bool(h[5]) and float(h[4]) + size.y - low < float(_table().high):
			var over := 0.06
			floors.append([float(h[0]) - float(h[2]) - over, float(h[0]) + float(h[2]) + over, float(h[1]) - float(h[3]) - over, float(h[1]) + float(h[3]) + over, h[4]])
	for f: Array in floors:
		var z := float(f[2]) + size.z * 0.5
		while z + size.z * 0.5 <= float(f[3]) + 0.001:
			var x := float(f[0]) + size.x * 0.5
			while x + size.x * 0.5 <= float(f[1]) + 0.001:
				if free.call(x, z, float(f[4])):
					return Transform3D(Basis(), Vector3(x, float(f[4]), z))
				x += STEP
			z += STEP
	return null


## How far to the back the things in there reach, in the car's space.
func reach(car: int) -> float:
	var out := -INF
	for i: int in of.get(car, []):
		out = maxf(out, (on[i][1] as Transform3D).origin.z + size_of(_props.row_of(i)).z * 0.5)
	return out


## World.
func place(i: int) -> Transform3D:
	var r = _props.cars.rows.get(int(on[i][0])) if _props.cars != null else null
	return r.xf() * (on[i][1] as Transform3D) if r != null else _props._last(i)


## As it is drawn: with the car it is on, between two steps too. Local. Null: that car has no body here.
func drawn(i: int) -> Variant:
	var r = _props.cars.rows.get(int(on[i][0])) if _props.cars != null else null
	if r == null or r.car == null or not r.car.is_inside_tree():
		return null
	return (r.car.get_global_transform_interpolated() as Transform3D) * (on[i][1] as Transform3D)


# ------------------------------------------------------------------------------------------------------------------ hands
## Something heavy nobody carries, on the ground at the tail of a bed with room for it: [number, car] or [].
func heavy_near(at: Vector3) -> Array:
	if _props.cars == null:
		return []
	var least := float(_table().reach)
	var out: Array = []
	for i: int in _props.about(at, 1.6):
		var l = _props.live.get(i)
		if l == null or l.row.has("carry") or l.holder != 0 or not l.still or not takes(i):
			continue
		var p: Vector3 = _props.place(i).origin
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d >= least or absf(p.y - at.y) > 1.0:
			continue
		for r in _props.cars.near_:
			var s: Dictionary = Models.row(r.model).shape
			if not s.has("bed") or r.npc or r.trip != null or r.vel.length() > 0.5 or Basis(r.q).y.y < 0.8:
				continue
			var t: Vector3 = r.xf() * Vector3(0, 0, float(s.back) + 0.5)
			if Vector2(t.x - p.x, t.z - p.z).length() < float(_table().tail) and absf(t.y - p.y) < 1.6 and slot(r.id, i) != null:
				least = d
				out = [i, r.id]
				break
	return out


## Host.
func tie(i: int, car: int) -> bool:
	var at: Variant = slot(car, i)
	if at == null:
		return false
	if not _props.moved.has(i):
		var was: Transform3D = _props.place(i)
		_props.moved[i] = [was.origin, was.basis.get_rotation_quaternion(), 0, 0.0]
	_put(i, car, at)
	_tell(i)
	return true


## Host: the last one that went in comes out again, into somebody's hands or on the ground behind.
func untie(car: int, b: Body) -> void:
	if not any(car):
		return
	var i: int = (of[car] as Array)[-1]
	var r = _props.cars.rows[car]
	var s: Dictionary = Models.row(r.model).shape
	var held: bool = _props.row_of(i).has("carry")
	var at := b.at() + b.forward() * 0.6 + Vector3.UP * 0.9
	if not held:
		at = r.xf() * Vector3(0, -float(s.ride) + 0.06, float(s.back) + 0.5)
	free_(i, Transform3D(Basis(Vector3.UP, b.yaw if held else 0.0), at))
	_props._make(i)
	if held:
		b.holds = i + 1


func free_(i: int, at: Transform3D) -> void:
	_take(i)
	var m: Array = _props.moved.get(i, [at.origin, Quaternion(), 0, 0.0])
	m[0] = at.origin
	m[1] = at.basis.get_rotation_quaternion()
	m[3] = 0.0
	_props.moved[i] = m
	_props._sort_in(i, at.origin)
	_props._tell(i, Vector3.ZERO)
	_tell(i)


## Host: every strap goes at once.
func spill(car: int) -> void:
	var r = _props.cars.rows.get(car)
	for i: int in (of.get(car, []) as Array).duplicate():
		var at := place(i)
		at.origin += Vector3.UP * 0.35
		free_(i, at)
		if r != null and r.car != null:
			var l = _props._make(i)
			l.quiet = 4
			l.body.freeze = false
			l.body.sleeping = false
			l.still = false
			l.body.linear_velocity = r.vel + Vector3(sin(i * 2.4), 1.6, cos(i * 1.7)) * 1.5
			l.body.angular_velocity = Vector3(cos(i * 1.3), sin(i * 0.7), sin(i * 2.1)) * 3.0
			l.was = l.body.linear_velocity


## Every step.
func step(dt: float) -> void:
	if on.is_empty() or _props.cars == null:
		return
	for i: int in on.keys():
		if not on.has(i):
			continue
		if _late.has(i):               # its car has let go of it already
			_late[i] = float(_late[i]) - dt
			if float(_late[i]) <= 0.0:
				_take(i)
				continue
		var r = _props.cars.rows.get(int(on[i][0]))
		if r == null:
			if Net.is_host():
				_lost[i] = float(_lost.get(i, 0.0)) + dt
				if float(_lost[i]) > 1.0:      # sold, sunk, towed away: so are they
					_take(i)
					_tell(i)
					_props.put_back(i)
			continue
		var at: Transform3D = r.xf() * (on[i][1] as Transform3D)
		_props._sort_in(i, at.origin)
		if r.car != null:
			_props.stirring[i] = true
		if not Net.is_host():
			continue
		var m: Array = _props.moved[i]
		m[0] = at.origin
		m[1] = at.basis.get_rotation_quaternion()
		m[3] = 0.0
		if Basis(r.q).y.y < 0.2:
			spill(r.id)
