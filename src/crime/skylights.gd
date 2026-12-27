extends Node
## Roof windows of attics (src/interiors/loft.gd): USE under one climbs out onto the roof, USE beside it out there climbs back in.
## From outside one that is shut has to be smashed, which wakes the house. Whoever goes through in a crouch shuts it behind them;
## one that stands open tells officers up there where to look.
##
##   where they are follows from the shape of the roof and the furniture under it (`of_room`), so nothing is baked, sent or saved
##   on the way through a body is on an ordinary climb (Body.through), which hits nothing
##
## docs/systems/interiors.md

const Interiors := preload("res://src/interiors/interiors.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Loft := preload("res://src/interiors/loft.gd")
const Hideouts := preload("res://src/crime/hideouts.gd")
const HEIGHT := 1.55               # m over the floor the middle of the window is
const LONG := 0.95                 # m along the slope, and across it
const WIDE := 0.7
const APART := 1.2                 # m from a chimney
const REACH := 0.95                # m inside, and out on the roof
const REACH_OUT := 1.35
const SMASH := 1.5                 # how loud that is: a pane, src/interiors/burglary.gd
const LOOKS := 0.3                 # how likely an officer opens one that is shut
const SEES := 18.0                 # m along the roof
const CLIMB := 1.25                # s

signal changed(r: Rooms.Room, how: String)      # every machine: open, shut or smash

var inside: Interiors
var players: Players
var burglary: Node = null
var police: Node = null            # host: src/police/police.gd
var rows: Dictionary = {}          # room -> {in, mid, over, out: in the world, tilt: rad, skin: m through the roof, yaw: of its lower edge, open}


func setup(p_inside: Interiors, p_players: Players) -> void:
	inside = p_inside
	players = p_players


func _ready() -> void:
	players.spots.skies = self
	Net.calls.on(&"skylight", func(_peer: int, x: Array) -> void: _told(int(x[0]), String(x[1])))
	inside.came.connect(_came)
	inside.went.connect(func(r: Rooms.Room) -> void: rows.erase(r))
	for r: Rooms.Room in inside.live:
		_came(r)


func _exit_tree() -> void:
	Net.calls.off(&"skylight")
	players.spots.skies = null


# ------------------------------------------------------------------------------------------------------------ where they are
func _came(r: Rooms.Room) -> void:
	var x := of_room(r.of, r.row)
	if x.is_empty():
		return
	for k: String in ["in", "mid", "over", "out"]:
		var p: Vector3 = x[k]
		x[k] = r.spot([p.x, p.y, p.z])
	x.yaw = wrapf(float(x.yaw) + r.yaw, -PI, PI)
	x.open = false
	rows[r] = x


## Where the window of that house is, in the room's own meters. {} = it has none: no slope, or no place to stand under it.
static func of_room(of: Dictionary, row: Dictionary) -> Dictionary:
	var shape: Dictionary = of.get("loft", {})
	if shape.is_empty() or shape.form == "full" or (row.get("more", []) as Array).is_empty():
		return {}
	var part: Dictionary = row.more[-1]
	var lift := float(part.at[2])
	var l := Loft.new(shape, lift)
	var barn: bool = shape.form == "barn"
	var steep := 1.75 if barn else float(shape.pitch)
	var tilt := atan(steep)
	var d := l.inward(HEIGHT)
	var stand := l.inward(1.85) + 0.45      # with room for the shoulders
	var bend := float(shape.w) * 0.34
	if l.high(l._span()) < 2.1 or barn and d + LONG * 0.5 * cos(tilt) > bend:
		return {}
	var out := bend + 0.55 if barn else minf(d + LONG * 0.5 * cos(tilt) + 0.6, l._span())
	var skin := l._thick()
	# The slopes away from the street first: [u, z] from a place along the ridge and m in from the edge.
	var sides: Array = []
	var deep := float(shape.half) * 2.0
	if l._by_z():
		sides.append([func(a: float, e: float) -> Vector2: return Vector2(a, -deep + e), PI])
	else:
		for s: float in [1.0, -1.0]:
			sides.append([func(a: float, e: float) -> Vector2: return Vector2(s * (float(shape.w) - e), a), s * PI * 0.5])
	var solids: Array = (row.solids as Array).filter(func(b: Array) -> bool: return float(b[1][1]) + float(b[0][1]) * 0.5 > lift - 0.2)
	var stack: Array = shape.get("stack", [])
	var best := {}
	var least := INF
	for side: Array in sides:
		var to: Callable = side[0]
		for c: Array in part.rooms:
			var along: Array = [float(c[1][0]), float(c[1][1])] if l._by_z() else [float(c[1][3]), float(c[1][2])]
			var middle := 0.0 if l._by_z() else -deep * 0.5
			var from := -float(of.w) * 0.5 if l._by_z() else -float(of.deep)
			var long := float(of.w) if l._by_z() else float(of.deep)
			var n := floori(long / 0.8)
			for i in range(1, n):      # between two rafters
				var a := from + i * long / n
				if a < float(along[0]) + 0.5 or a > float(along[1]) - 0.5:
					continue
				var foot: Vector2 = to.call(a, stand)
				var glass: Vector2 = to.call(a, d)
				var in_ := foot.x > float(c[1][0]) + 0.3 and foot.x < float(c[1][1]) - 0.3 and foot.y < float(c[1][2]) - 0.3 and foot.y > float(c[1][3]) + 0.3
				var clear := stack.is_empty() or minf(Vector2(float(stack[0]) - glass.x, float(stack[1]) - glass.y).length(), Vector2(-float(stack[0]) - glass.x, float(stack[1]) - glass.y).length()) > APART
				if in_ and clear and absf(a - middle) < least and Hideouts._stands(solids, Vector3(foot.x, lift, foot.y)) and not _blocked(solids, Vector3(glass.x, lift + HEIGHT, glass.y), Vector3(foot.x, lift, foot.y)):
					least = absf(a - middle)
					var on: Vector2 = to.call(a, out)
					best = {"in": Vector3(foot.x, lift + 0.03, foot.y), "mid": Vector3(glass.x, lift + HEIGHT, glass.y), "skin": skin * cos(tilt),
						"over": Vector3(glass.x, lift + l.high(d) + skin + 0.35, glass.y), "out": Vector3(on.x, lift + l.high(out) + skin + 0.16, on.y), "tilt": tilt, "yaw": side[1]}
	return best


## Something taller than a chest between the one who stands there and the window?
static func _blocked(solids: Array, glass: Vector3, foot: Vector3) -> bool:
	var p := (glass + foot) * 0.5
	for s: Array in solids:
		if absf(float(s[1][0]) - p.x) < float(s[0][0]) * 0.5 + 0.2 and absf(float(s[1][2]) - p.z) < float(s[0][2]) * 0.5 + 0.2:
			var low := float(s[1][1]) - float(s[0][1]) * 0.5 - foot.y
			if low < 1.25 and low + float(s[0][1]) > 1.1:
				return true
	return false


# ---------------------------------------------------------------------------------------------------------------- through it
## What Body asks: {room, out: true from the inside, word, at}, {} = none within reach.
func near(p: Vector3) -> Dictionary:
	for r: Rooms.Room in rows:
		var x: Dictionary = rows[r]
		if absf(x.mid.x - p.x) > 4.0 or absf(x.mid.z - p.z) > 4.0:
			continue
		var in_ := _flat(p, x.in) < REACH and absf(p.y - x.in.y) < 0.6 and r.holds(p)
		if in_ or not r.holds(p) and p.y > x.mid.y - 0.9 and p.y < x.out.y + 1.2 and (_flat(p, x.mid) < REACH_OUT or _flat(p, x.out) < 0.7):
			return {"room": r, "out": in_, "word": "CLIMB OUT" if in_ else "CLIMB IN" if x.open else "SMASH THE WINDOW", "at": x.mid}
	return {}


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Called on every machine that moves that body; only the host says what becomes of the window.
func go(b: Body, one: Dictionary) -> void:
	var r: Rooms.Room = one.room
	var x: Dictionary = rows[r]
	if not one.out and not x.open:
		b.yaw = _toward(b.at(), x.mid)
		if Net.is_host():
			_turn(r, "smash")
			if burglary != null:
				burglary.jolt_by(r, SMASH, b.at())
		return
	var how := "shut" if b.stance == Body.Stance.CROUCH else "open"
	if one.out:
		b.through(x.over, x.out, CLIMB)
	else:
		b.through(x.over, x.in, CLIMB)
	if Net.is_host():
		_turn(r, how)


static func _toward(a: Vector3, to: Vector3) -> float:
	return atan2(a.x - to.x, a.z - to.z)


func _turn(r: Rooms.Room, how: String) -> void:
	if how == ("open" if rows[r].open else "shut"):
		return
	_told(inside.all.find(r), how)
	Net.calls.send(&"skylight", [inside.all.find(r), how])


func _told(n: int, how: String) -> void:
	if n < 0 or n >= inside.all.size() or not rows.has(inside.all[n]):
		return
	rows[inside.all[n]].open = how != "shut"
	changed.emit(inside.all[n], how)


# --------------------------------------------------------------------------------------------------- host: officers who look
## Does this one put their head out of the window up here? INF = no. Otherwise where to stand for that.
func next(o: Object, c: Object, r: Rooms.Room, at: Vector3) -> Vector3:
	var key := "sky " + r.id
	if not rows.has(r) or c.hides.has(key) or absf(at.y - float(rows[r].in.y)) > 1.0:
		return Vector3.INF
	c.hides[key] = bool(rows[r].open) or police.dice.randf() < LOOKS
	if not c.hides[key]:
		return Vector3.INF
	o.sky = r
	o.face = rows[r].mid
	return rows[r].in


## o has got to where they wanted to: if that was under the window, they look out. True: they saw somebody.
func arrived(o: Object, c: Object, at: Vector3) -> bool:
	var r: Rooms.Room = o.sky
	o.sky = null
	if r == null or not rows.has(r) or _flat(at, rows[r].in) > 1.9 or absf(at.y - float(rows[r].in.y)) > 1.0:
		return false
	_turn(r, "open")
	var eye: Vector3 = (rows[r].over as Vector3) + Vector3.UP * 0.5
	var found := false
	for id: int in c.suspects:
		var b: Body = police._body(id)
		if b == null or b.hidden() or b.at().distance_to(eye) > SEES or r.holds(b.at()) or b.at().y < float(rows[r].mid.y) - 3.0:
			continue
		if b._ray(eye, b.at() + Vector3.UP * 1.1).is_empty():
			police._spot(c, id, b, 1.0, 1.0)
			found = true
	if found:
		police._say([null, o], "found")
	return found
