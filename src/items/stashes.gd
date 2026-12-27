extends Node
## Hiding places. Crouch and press USE: on soft ground what is in the hands gets buried, and some walls and floors have a loose
## brick, board or vent with room behind it. What went in last comes out first, then the cash. There are no owners: whoever
## finds the spot can empty it. Rows: data/items/stashes.json. docs/systems/persist.md
##
## What is in one is a thing of src/core/persist.gd: "hole", or "nook" with the `key` of its spot. The contents ("_in") stay
## with the host; everybody near sees that there is a patch of fresh earth, not what is under it.
##
## Which walls and floors: worked out from the map, the same on every machine.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Persist := preload("res://src/core/persist.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/items/stashes.json"
const REACH := 1.35
const SHOWN := 45.0                # m at which a spot is looked up
const DIG := 1 << 30               # what near() says for a new hole
const GRAVE := 1 << 27             # and for a hole that somebody dead goes into
const WALL := 1 << 28              # and for a wall: this + the building's number
const BELOW := 1 << 24             # added to WALL for those in the storm drains
const FLOOR := 1 << 29             # and for a floor: this + the door's number
const EVERY := 3                   # ticks

signal noted(text: String)         # our own player
signal dug(at: Vector3, what: String)      # everywhere: heard. what: a row of the table

class Spot:
	var row := ""                  # of the table
	var key := ""
	var at := Vector3.ZERO
	var out := Vector3.UP          # away from the wall

static var table: Dictionary = {}

var left: Persist
var players: Players
var loads: Loads
var inside: Interiors = null
var home: Rooms.Room = null
var spots: Dictionary = {}         # number -> Spot, the ones near somebody
var me := {"doing": "", "part": 0.0}
var _walls: Dictionary = {}        # 64 m square -> [[number, point, direction out, row, key], ...]
var _bad: Dictionary = {}          # no wall there after all
var _work: Dictionary = {}         # host: peer -> [number, s, where they stood, s it takes]


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		table.erase("_schema")


func setup(p_left: Persist, p_loads: Loads, places: Dictionary) -> void:
	prepare()
	left = p_left
	players = left.players
	loads = p_loads
	_find_walls(places)


## Walls that face neither the street door nor the neighbor.
func _find_walls(places: Dictionary) -> void:
	var fronts := {}
	for d: Dictionary in places.get("doors", []):
		fronts[String(d.id).trim_suffix("_door")] = float(d.yaw)
	var by := {}
	var all: Array = places.get("parcels", [])
	for i in all.size():
		var c := Vector2i(floori(float(all[i].x0) / 64.0), floori(float(all[i].z0) / 64.0))
		(by.get_or_add(c, []) as Array).append(i)
	for i in all.size():
		var p: Dictionary = all[i]
		var h := hash(String(p.id))
		if h % int(table.walls.every) != 0 or not table.walls.has(p.style):
			continue
		var x0 := float(p.x0)
		var x1 := float(p.x1)
		var z0 := float(p.z0)
		var z1 := float(p.z1)
		var part := 0.25 + float(h / 7 % 50) * 0.01
		for k in 4:
			var out: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][(k + h / 400) % 4]
			if fronts.has(p.id) and out.dot(Vector3(-sin(fronts[p.id]), 0, -cos(fronts[p.id]))) < -0.5 or fronts.has(p.id) and out.dot(Vector3(sin(fronts[p.id]), 0, cos(fronts[p.id]))) < -0.5:
				continue               # front and back: porches, yards and shop windows
			var at := Vector3(lerpf(x0, x1, part), float(p.y), lerpf(z0, z1, part))
			at.x = (x0 if out.x < 0.0 else x1) if out.x != 0.0 else at.x
			at.z = (z0 if out.z < 0.0 else z1) if out.z != 0.0 else at.z
			var step := at + out * 1.2
			var free := true
			for a in range(-1, 2):
				for b in range(-1, 2):
					for j: int in by.get(Vector2i(floori(step.x / 64.0) + a, floori(step.z / 64.0) + b), []):
						var o: Dictionary = all[j]
						free = free and not (step.x > float(o.x0) - 0.1 and step.x < float(o.x1) + 0.1 and step.z > float(o.z0) - 0.1 and step.z < float(o.z1) + 0.1)
			if free:
				(_walls.get_or_add(Vector2i(floori(at.x / 64.0), floori(at.z / 64.0)), []) as Array).append([WALL + i, at, out, String(table.walls[p.style]), "w_" + String(p.id)])
				break


## A loose brick here and there in the storm drains: one for every other manhole, somewhere in its block.
func below(rows: Array) -> Array:
	var all: Array = []
	var n := 0
	for r: Dictionary in rows:
		for k in (r.lids as Array).size():
			n += 1
			var h := hash([int(float(r.x) * 10.0), k, "brick"])
			if h % 2 == 0:
				continue
			var side := 1.0 if h / 2 % 2 == 0 else -1.0
			var at := Vector3(float(r.x) + side * Sewers.HALF, float(r.y) - 2.0, float(r.lids[k][0]) + float(h / 4 % 34) - 17.0)      # the look starts 3 m over it: under the roof
			(_walls.get_or_add(Vector2i(floori(at.x / 64.0), floori(at.z / 64.0)), []) as Array).append([WALL + BELOW + n, at, Vector3(-side, 0, 0), "brick", "d_%d_%d" % [int(float(r.x) * 10.0), int(float(r.lids[k][0]))]])
			all.append(at)
	return all


func _ready() -> void:
	Net.calls.on(&"stash_me", func(_from: int, x: Array) -> void: me = {"doing": String(x[0]), "part": float(x[1])})
	Net.calls.on(&"stash_note", func(_from: int, t: String) -> void: noted.emit(t))
	Net.calls.on(&"dug", func(_from: int, x: Array) -> void: dug.emit(Vector3(x[0], x[1], x[2]), String(x[3])))
	Clock.tick.connect(_tick)
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).nooks = self)
	for b: Body in players.bodies.values():
		b.nooks = self
	if inside != null:
		inside.came.connect(_room_came)
		inside.went.connect(func(r: Rooms.Room) -> void: spots.erase(FLOOR + r.door))
	if home != null:
		_board(FLOOR + home.door, home.id, home.spot(home.row.start.at))
	if Net.is_host():
		left.went.connect(_lost)


func _exit_tree() -> void:
	for c: StringName in [&"stash_me", &"stash_note", &"dug"]:
		Net.calls.off(c)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


## In some homes there is one in front of a bed.
func _room_came(r: Rooms.Room) -> void:
	if String(r.of.use) != "apartments" or int(r.of.seed) % int(table.floor.every) != 0 or (r.row.get("beds", []) as Array).is_empty():
		return
	var way: Array = r.row.beds[0].way
	if not way.is_empty():
		_board(FLOOR + r.door, r.id, r.spot(way[-1]))


func _board(n: int, id: String, at: Vector3) -> void:
	var s := Spot.new()
	s.row = "floor"
	s.key = "f_" + id
	s.at = at
	spots[n] = s


# ------------------------------------------------------------------------------------------------ asked by the body, anywhere
func near(b: Body) -> int:
	if b.mode != Body.Mode.GROUND or b.stun > 0.0 or b.stance != Body.Stance.CROUCH:
		return 0
	var at := b.at()
	var best := 0
	var least := REACH
	for n in left.near(at, REACH, "hole"):
		var d := at.distance_to(left.things[n].at)
		if d < least:
			least = d
			best = n
	for n: int in spots:
		var s: Spot = spots[n]
		var d := Vector2(s.at.x - at.x, s.at.z - at.z).length()
		if d < least and absf(s.at.y - at.y) < 1.4:
			least = d
			best = n
	if best == 0 and (b.holds != 0 and _is_load(b) or b.holds == 0 and b.arms.cur != Arms.Slot.FISTS) and soft(b):
		return DIG
	if best == 0 and b.holds == 0 and b.arms.cur == Arms.Slot.FISTS and b.hauler != null and int(b.hauler.call(&"grave", b)) != 0 and soft(b):
		return GRAVE
	return best


func _is_load(b: Body) -> bool:
	return loads != null and loads._goods(b.holds) != ""


## Something to dig in under their feet?
func soft(b: Body) -> bool:
	var hit := b._ray(b.at() + Vector3.UP * 0.4, b.at() + Vector3.DOWN * 0.4)
	return not hit.is_empty() and (table.soft as Array).has(Underfoot.surface(hit.collider, int(hit.shape), int(hit.face_index), hit.position))


func _row(n: int) -> Dictionary:
	if n == GRAVE:
		return table.grave
	return table[(spots[n] as Spot).row] if spots.has(n) else table.hole


## The number of what is in there, in persist.gd, or 0.
func thing_at(n: int) -> int:
	if n == DIG or n == GRAVE:
		return 0
	if not spots.has(n):
		return n
	var s: Spot = spots[n]
	for k in left.near(s.at, 2.0, "nook"):
		if left.things[k].key == s.key:
			return k
	return 0


func word(b: Body, n: int) -> String:
	if players.mine() == b and String(me.doing) != "":
		return "%s %d%%" % [me.doing, roundi(float(me.part) * 100.0)]
	if n == GRAVE:
		return "BURY THEM"
	var what := _hands(b)
	if n == DIG:
		return "BURY " + what
	var name_ := String(_row(n).name)
	if what != "":
		return "PUT %s IN %s" % [what, name_] if not spots.has(n) else "HIDE %s: %s" % [what, name_.trim_prefix("THE ")]
	return ("DIG UP " if not spots.has(n) else "LOOK BEHIND " if (spots[n] as Spot).row != "floor" else "LOOK UNDER ") + name_ if thing_at(n) != 0 else "HIDE YOUR CASH: " + name_.trim_prefix("THE ")


func _hands(b: Body) -> String:
	if b.holds != 0:
		return "THE " + String(players.mine().loose.call(&"called", b.holds)) if players.mine() != null else "IT"
	return "THE " + String(b.arms.row().name) if b.arms.cur != Arms.Slot.FISTS else ""


func handle(n: int) -> Vector3:
	if n == DIG or not spots.has(n) and not left.things.has(n):
		return Vector3.INF
	return (spots[n] as Spot).at if spots.has(n) else (left.things[n].at as Vector3) + Vector3.UP * 0.1


func use(b: Body, n: int) -> void:
	if not Net.is_host() or b.again:
		return
	var peer := int(players.bodies.find_key(b)) if players.bodies.values().has(b) else 0
	if peer == 0 or _work.has(peer):
		return
	var row := _row(n)
	_work[peer] = [n, 0.0, b.at(), float(row.dig if n == DIG or n == GRAVE else row.s)]
	if n == GRAVE:
		b.hauler.call(&"seen", b)
	var at := b.at()
	Net.calls.send(&"dug", [at.x, at.y, at.z, "hole" if not spots.has(n) else (spots[n] as Spot).row])


# ------------------------------------------------------------------------------------------------------------------- host
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 0:
		return
	var t0 := Cost.begin()
	if Clock.tick_count % 15 == 0:
		_look_up()
	if Net.is_host():
		for peer: int in _work.keys():
			_go_on(peer)
	Cost.end(&"persist", t0)


## Walls near somebody: is there really one, and how high is the ground?
func _look_up() -> void:
	var eyes: Array[Body] = []
	for peer: int in players.bodies:
		if Net.is_host() or peer == Net.my_peer():
			eyes.append(players.bodies[peer])
	for n: int in spots.keys():
		if n & WALL and n < FLOOR and eyes.all(func(b: Body) -> bool: return b.at().distance_to((spots[n] as Spot).at) > SHOWN + 10.0):
			spots.erase(n)
	for b in eyes:
		var c := Vector2i(floori(b.at().x / 64.0), floori(b.at().z / 64.0))
		for x in range(-1, 2):
			for y in range(-1, 2):
				for w: Array in _walls.get(c + Vector2i(x, y), []):
					if spots.has(w[0]) or _bad.has(w[0]) or (w[1] as Vector3).distance_to(b.at()) > SHOWN:
						continue
					var at: Vector3 = w[1]
					var out: Vector3 = w[2]
					if players.solids != null and not players.solids.ready_at(at.x, at.z):
						continue
					var down := b._ray(at + out * 0.6 + Vector3.UP * 3.0, at + out * 0.6 + Vector3.DOWN * 6.0)
					if down.is_empty():
						continue
					var from: Vector3 = (down.position as Vector3) + Vector3.UP * 0.75
					var hit := b._ray(from, from - out * 1.6)
					if hit.is_empty() or (hit.normal as Vector3).dot(out) < 0.9 or not hit.collider is StaticBody3D:
						_bad[w[0]] = true
						continue
					var s := Spot.new()
					s.row = w[3]
					s.key = w[4]
					s.at = hit.position
					s.out = out
					spots[w[0]] = s


func _go_on(peer: int) -> void:
	var w: Array = _work[peer]
	var b: Body = players.bodies.get(peer)
	var n := int(w[0])
	if b == null or b.stun > 0.0 or b.mode != Body.Mode.GROUND or b.at().distance_to(w[2]) > 0.5 or near(b) != n:
		_stop(peer)
		return
	w[1] = float(w[1]) + EVERY / float(Clock.TICK_HZ)
	if float(w[1]) < float(w[3]):
		Net.calls.send(&"stash_me", ["DIGGING" if not spots.has(n) else "OPENING IT", float(w[1]) / float(w[3])], peer)
		return
	_stop(peer)
	if n == GRAVE:
		_bury(peer, b)
	else:
		_swap(peer, b, n)


func _stop(peer: int) -> void:
	_work.erase(peer)
	Net.calls.send(&"stash_me", ["", 0.0], peer)


func _note(peer: int, t: String) -> void:
	Net.calls.send(&"stash_note", t, peer)


## Somebody dead, into the ground where they lie.
func _bury(peer: int, b: Body) -> void:
	var id := int(b.hauler.call(&"grave", b))
	if id == 0:
		return
	var at: Vector3 = b.hauler.call(&"where", id)
	var k := left.put("hole", at, b.yaw, {"_in": {"guns": [], "cash": 0, "loads": [], "dead": 0}})
	if k == 0:
		_note(peer, "TOO MUCH HAS BEEN DUG UP AROUND HERE")
		return
	var n := int(b.hauler.call(&"bury", id))
	if n == 0:
		left.drop(k, "emptied")
		return
	left.things[k]["_in"].dead = n
	_note(peer, "BURIED")


## Something in, or something out.
func _swap(peer: int, b: Body, n: int) -> void:
	var row := _row(n)
	var k := thing_at(n)
	var had: Dictionary = left.things[k]["_in"] if k != 0 else {"guns": [], "cash": 0, "loads": []}
	var gives_gun := b.holds == 0 and b.arms.cur != Arms.Slot.FISTS
	if b.holds == 0 and not gives_gun and k != 0:
		_out(peer, b, k, had)
		return
	var l: Loads.Load = loads.held(peer) if loads != null else null
	if b.holds != 0 and (l == null or (had.loads as Array).size() >= int(row.bags) or float(Loads.row_of(l.goods).get("liters", Loads.row_of(l.goods).get("holds", 0.0))) > float(row.big)):
		_note(peer, "THAT DOESN'T FIT IN THERE")
		return
	if gives_gun and (had.guns as Array).size() >= int(row.guns):
		_note(peer, "NO ROOM IN THERE")
		return
	var cash := Wallet.has(peer) if b.holds == 0 and not gives_gun else 0
	if b.holds == 0 and not gives_gun and cash <= 0:
		_note(peer, "NOTHING IN THERE, AND NOTHING TO HIDE")
		return
	if k == 0:
		if n == DIG:
			var at := b.at() + b.forward() * 0.55
			var hit := b._ray(at + Vector3.UP * 0.8, at + Vector3.DOWN * 1.2)
			at = hit.position if not hit.is_empty() else b.at()
			k = left.put("hole", at, b.yaw, {"_in": had})
		else:
			var s: Spot = spots[n]
			k = left.put("nook", s.at, 0.0, {"key": s.key, "_in": had})
		if k == 0:
			_note(peer, "TOO MUCH HAS BEEN DUG UP AROUND HERE")
			return
	if b.holds != 0:
		had.loads.append(l.id)
		loads.hide(l, k, left.things[k].at)
		_note(peer, "HIDDEN")
	elif gives_gun:
		had.guns.append(b.arms.let_go())
		_note(peer, "HIDDEN")
	else:
		had.cash = int(had.cash) + cash
		Wallet.change(peer, -cash, &"stash")
		_note(peer, "HID $%d" % cash)


func _out(peer: int, b: Body, k: int, had: Dictionary) -> void:
	if int(had.get("dead", 0)) != 0:
		b.hauler.call(&"dig_up", int(had.dead), left.things[k].at, b.yaw)
		had.dead = 0
		_note(peer, "DUG UP")
	elif not (had.loads as Array).is_empty():
		var l: Loads.Load = loads.all.get(int((had.loads as Array).pop_back()))
		if l != null:
			loads.unhide(l, b)
			_note(peer, "TOOK THE " + String(Loads.row_of(l.goods).get("name", "BAG")).to_upper())
	elif not (had.guns as Array).is_empty():
		var g: Dictionary = (had.guns as Array).pop_back()
		var old: Dictionary = b.arms.take(String(g.gun), int(g.get("mag", -1)), int(g.get("spare", -1)), g.get("kit", PackedByteArray()))[1]
		if not old.is_empty():
			(had.guns as Array).push_front(old)
		_note(peer, "TOOK THE " + String(Arms.Guns.row(String(g.gun)).name))
	elif int(had.cash) > 0:
		Wallet.change(peer, int(had.cash), &"stash")
		_note(peer, "TOOK $%d" % int(had.cash))
		had.cash = 0
	if int(had.get("dead", 0)) == 0 and (had.loads as Array).is_empty() and (had.guns as Array).is_empty() and int(had.cash) == 0:
		left.drop(k, "emptied")


## Somebody else came across a hole, or it was one too many.
func _lost(_n: int, t: Dictionary, why: String) -> void:
	if why != "emptied" and t.has("_in"):
		var dead: Dictionary = left.things.get(int(t["_in"].get("dead", 0)), {})
		if not dead.is_empty():        # a dog, a gardener: from here on they lie in the open, and the police hear of it
			dead.erase("trunk")
			dead["_put"] = 0.0
	if why != "emptied" and t.has("_in") and loads != null:
		for id: int in t["_in"].loads:
			if loads.all.has(id):
				loads.destroy(loads.all[id], "found")
