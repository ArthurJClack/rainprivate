extends RefCounted
## The police as several agencies that don't share notes (data/police/agencies.json). Each has its turf, its cars and shifts
## and its own book (src/police/book.gd). What one knows gets to another in two ways only:
##
##   handoff   a chase leaves their turf, or they have nobody left: a while later the neighbors hear what went over the
##             radio, which is the car, the plate if somebody read it, a jacket and a hat. Not a face
##   center    the regional crime center puts files together when two agencies both badly want someone who fits both
##             descriptions, or when an officer was hurt. After that everyone knows everything
##
## Host only, no nodes: src/police/police.gd asks and drives.

const Book := preload("res://src/police/book.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Folk := preload("res://src/pop/folk.gd")
const Memory := preload("res://src/pop/memory.gd")
const Streets := preload("res://src/roads/streets.gd")
const TABLE := "res://data/police/agencies.json"
const RADIOED := ["top", "coat", "hat", "build"]
const HIGH := 4                    # heat at which the crime center looks at it
const PUT_TOGETHER := 40.0         # s it takes them
const LINE := 45.0                 # m past the line before it counts: a street along it belongs to both
const FORGIVES := 12.0             # m of height between a freeway and somebody under it

class Force:
	var n := 0                     # its number, by order in the table
	var key := ""
	var row: Dictionary
	var book: Book
	var calls: Array = []          # [case, s left]: at its dispatcher
	var door := Vector3.INF        # in front of its station
	var door_yaw := 0.0
	var home: Array = []           # [piece, s] beside it
	var beats: Dictionary = {}     # beat -> its lanes
	var short: Array = []          # game time by which each officer killed has been replaced, part of the save
	var lost: Array = []           # s when it lost a car: the budget

	## Cars it has out at this hour, of n.
	func on_duty(of: int, hour: float) -> int:
		var share := 1.0
		for s: Array in row.get("shifts", []):
			if hour >= float(s[0]):
				share = float(s[1])
		return ceili(of * share - 0.001)

	## Cars that stay in for want of somebody to drive them: half the officers killed lately, and never too many.
	func thin(of: int) -> int:
		for i in range(short.size() - 1, -1, -1):
			if float(short[i]) <= Clock.game_s:
				short.remove_at(i)     # somebody new has been hired
		return mini(short.size() / 2, int(of * float(Folk.life().police.most)))

	## s until a lost car is replaced. Past what the budget has for a day it takes three times as long.
	func wait(now_s: float) -> float:
		lost = lost.filter(func(t: float) -> bool: return now_s - t < Memory.DAY)
		return float(row.crew_back) * (3.0 if lost.size() > int(row.get("budget", 99)) else 1.0)

	func has_turf(juris: String) -> bool:
		return (row.turf as Array).has(juris)

	## Has boats for cars, and the water for a beat: src/police/flotilla.gd.
	func afloat() -> bool:
		return bool(row.get("afloat", false))

	## Works anywhere: never on somebody else's ground.
	func anywhere() -> bool:
		return bool(row.get("anywhere", false))

var forces: Array[Force] = []
var graph: RefCounted = null       # src/roads/graph.gd
var police: Node = null
var _due: Array = []               # what is on its way over the radio: [s, case, to]. It gets there even if the chase is over by then
var _seen: Array = []              # what lies at the crime center: [s, case]


## table: agencies.json. files: the police section of the save.
func setup(table: Dictionary, map: String, save: Dictionary, p_graph: RefCounted) -> void:
	graph = p_graph
	var files := saved(save, table)
	for k: String in table:
		if k.begins_with("_"):
			continue
		var row: Dictionary = table[k]
		var more: Dictionary = (row.get("maps", {}) as Dictionary).get(map, {})
		if row.has("only") and not (row.only as Array).has(map):
			continue
		if not more.is_empty():        # a bigger town has more of them
			row = row.duplicate()
			row.merge(more, true)
		var f := Force.new()
		f.n = forces.size()
		f.key = k
		f.row = row
		f.short = (save.get_or_add("short", {}) as Dictionary).get_or_add(k, [])
		f.book = Book.new(row, files.get_or_add(k, []), f.n)
		forces.append(f)


## Nothing on its way any more.
func quiet() -> void:
	_due.clear()
	_seen.clear()


## The files by agency. What an older save has is the city's.
static func saved(save: Dictionary, table: Dictionary) -> Dictionary:
	var x: Variant = save.get_or_add("files", {})
	if x is Array:
		var first := ""
		for k: String in table:
			if first == "" and not k.begins_with("_"):
				first = k
		var list: Array = []
		for c: Dictionary in x:
			list.append(Dossier.from_case(c, list.size() + 1))
		save.files = {first: list}
	return save.files


## Who polices a place: the road's own agency, and the ones around it for what lies between the roads.
func whose(at: Vector3) -> Force:
	if police != null and forces[-1].afloat() and police.flotilla.at_sea(at):
		return forces[-1]
	var on := Streets.nearest(graph, at)
	if on.is_empty():
		return forces[0]
	var e: Dictionary = graph.edges[int(on.edge)]
	if String(e.juris) == "state" and (absf((on.at as Vector3).y - at.y) > FORGIVES * 0.33 or (on.at as Vector3).distance_to(at) > FORGIVES):
		e = _below(at, e)
	return by_juris(String(e.juris))


func by_juris(j: String) -> Force:
	for f in forces:
		if f.has_turf(j):
			return f
	return forces[0]


## Beside or under a state road: whose streets are around it?
func _below(at: Vector3, but: Dictionary) -> Dictionary:
	var best := but
	var least := INF
	for x: float in [-60.0, 60.0]:
		for z: float in [-60.0, 0.0, 60.0]:
			var on := Streets.nearest(graph, at + Vector3(x, 0, z))
			if on.is_empty():
				continue
			var e: Dictionary = graph.edges[int(on.edge)]
			var d := (on.at as Vector3).distance_to(at)
			if String(e.juris) != "state" and d < least:
				least = d
				best = e
	return best


# ------------------------------------------------------------------------------------------------------- over the radio
## What the others get to hear of a case.
static func radioed(c: Book.Case) -> Dictionary:
	var desc := {}
	for k: String in RADIOED:
		if c.desc.has(k):
			desc[k] = c.desc[k]
	return {"what": c.what, "level": c.level, "x": c.last.x, "y": c.last.y, "z": c.last.z, "desc": desc, "car": c.car.duplicate(), "plates": c.plates.duplicate()}


## Four times a second: who has crossed a line, who has to hear of it, what the crime center makes of it all.
func step(now: float, game_s: float) -> void:
	for f in forces:
		for c: Book.Case in f.book.cases.duplicate():
			_lines(f, c, now)
	for k in range(_due.size() - 1, -1, -1):
		var d: Array = _due[k]
		if now >= float(d[0]):
			_due.remove_at(k)
			if (d[1] as Book.Case).why != "caught":
				hand_over(d[1], forces[int(d[2])], now)
	_center(now, game_s)


func _lines(f: Force, c: Book.Case, now: float) -> void:
	if c.state != Book.State.CHASE or c.seen < 0.0:
		return
	var there := whose(c.last)
	if there == f:
		c.out = Vector3.INF
		return
	if c.out == Vector3.INF:
		c.out = c.last
	var past := c.last.distance_to(c.out)
	if (past > LINE or f.afloat()) and not c.told.has(there.n):
		var r: Array = f.row.handoff
		_tell(c, there, now + (police.dice.randf_range(float(r[0]), float(r[1])) if police != null else float(r[0])))
	if not f.anywhere() and past > f.book.by_level("past", c.level):
		c.why = "left"
		if police != null:
			police._end(c, true)
		else:
			f.book.close(c, true, 0.0)


func _tell(c: Book.Case, to: Force, when: float) -> void:
	c.told[to.n] = true
	_due.append([when, c, to.n])


## Tells the other agency, in the few words the radio has for it.
func hand_over(c: Book.Case, to: Force, now: float) -> Book.Case:
	var x := to.book.report(radioed(c), now)
	x.from = String(forces[c.force].row.short)
	x.vel = c.vel
	if x.seen < 0.0:
		x.last = c.last
	if police != null:
		police.radio.handed(c, x, to)
		police._take(x, float((to.row.dispatch as Array)[0]))
	return x


## They have nobody left for something bad: whoever else has a car near.
func ask_for_help(c: Book.Case, now: float) -> void:
	for f in forces:
		if f.n != c.force and not c.told.has(f.n) and police.free_near(f, c.last, float(f.row.get("far", 0.0))):
			_tell(c, f, now + 2.0)
			return


# ---------------------------------------------------------------------------------------------------- the crime center
## One person, as far as two descriptions tell? It takes more than nothing speaking against it.
static func agree(a: Book.Case, b: Book.Case) -> bool:
	if a.plates.any(func(p: String) -> bool: return b.plates.has(p)):
		return true
	if a.desc.has("face") and b.desc.has("face"):
		return a.desc.face == b.desc.face
	return Book.fits(a.desc, a.car, b.desc, b.car) >= Book.FIT


func _center(now: float, game_s: float) -> void:
	for f in forces:
		for c: Book.Case in f.book.cases:
			if c.center != INF or c.level < HIGH and not c.flagged:
				continue
			var both := c.flagged
			for o in forces:
				if o != f and not both:
					both = o.book.cases.any(func(x: Book.Case) -> bool: return x.level >= HIGH and agree(c, x)) \
						or o.book.files.any(func(x: Dictionary) -> bool: return int(x.warrant) >= HIGH and Dossier.fits(x, c.desc, c.car, String(c.plates[0]) if not c.plates.is_empty() else "") >= Dossier.SURE)
			if both:
				c.center = now + PUT_TOGETHER
				_seen.append([c.center, c])
	for k in range(_seen.size() - 1, -1, -1):
		if now >= float(_seen[k][0]):
			bulletin(_seen[k][1], now, game_s)
			_seen.remove_at(k)


## Everything one of them has, to everyone: into the cases that are about the same person, and on file.
func bulletin(c: Book.Case, _now: float, game_s: float) -> void:
	var all := {"desc": c.desc, "car": c.car, "plates": c.plates}
	for f in forces:
		if f.n == c.force:
			continue
		var open := false
		for x: Book.Case in f.book.cases:
			if agree(c, x):
				open = true
				f.book.learn(x, all)
				forces[c.force].book.learn(c, {"desc": x.desc, "car": x.car, "plates": x.plates})
				x.center = 0.0
		if not open and (c.desc.size() >= Book.FIT or c.desc.has("face") or not c.car.is_empty()):
			f.book.put_on_file(c.what, c.level, c.desc, c.car, c.plates, c.at, game_s)
	if police != null:
		police.radio.center(c)
