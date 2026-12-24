extends RefCounted
## Who lives here: 300 people, 2,000 in the whole city, made up from the world's seed. The same seed makes the same people, so nothing about them has to
## be saved but how many times someone new took over a place (`turn`). Numbers and names, no positions.

const Walks := preload("res://src/pop/walks.gd")
const Rng := preload("res://src/core/rng.gd")
const Ids := preload("res://src/core/ids.gd")
const TABLE := "res://data/pop/templates.json"
const NAMES := "res://data/pop/names.json"
const BRANDS := "res://data/brands.json"
const TURN := 4096                 # person numbers are 1 + slot + TURN * turn: a new one is somebody else
const TRAITS := ["social", "thirsty", "greedy", "calm", "restless", "brave", "honest"]

class One:
	var slot := 0                  # which of the lives this is
	var turn := 0                  # how many had it before
	var id := 0
	var name := ""
	var age := 40
	var home := -1                 # door
	var unit := 0
	var work := -1                 # door, -1 = none
	var job: Dictionary = {}       # the row of data/pop/templates.json
	var title := ""
	var shift := Vector2.ZERO      # h of the day: from, to (past 24 = into the night)
	var pay := 0                   # dollars a week
	var cash := 0                  # on them
	var car := ""                  # model, "" = none
	var gun := ""
	var traits: Dictionary = {}    # name -> 0 .. 1
	var knows: Array[int] = []     # slots of friends
	var partner := -1              # who they live with
	var pace := 1.4                # m/s
	var late := 0.0                # h after everyone else they get up

var walks: Walks
var world_seed := 0
var all: Array[One] = []
var staff: Dictionary = {}         # door -> slots of who works there
var hours: Dictionary = {}         # door -> Vector2 opening hours
static var _table: Dictionary = {}
static var _names: Dictionary = {}
static var _brands: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_names = JSON.parse_string(FileAccess.get_file_as_string(NAMES))
		_brands = JSON.parse_string(FileAccess.get_file_as_string(BRANDS))
	return _table


static func id_of(slot: int, turn: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (1 + slot + TURN * turn)


## -1: nobody of ours.
static func slot_of(id: int) -> int:
	var n := Ids.number_of(id)
	return (n - 1) % TURN if Ids.kind_of(id) == Ids.Kind.PERSON and n > 0 and n < 0x800000 else -1


static func turn_of(id: int) -> int:
	return (Ids.number_of(id) - 1) / TURN


## turns: slot -> how many times that life was taken over.
func _init(p_walks: Walks, p_seed: int, turns: Dictionary = {}) -> void:
	walks = p_walks
	world_seed = p_seed
	var t := table()
	var n := mini(int(float(t.people) * maxf(walks.doors.size() / float(t.doors), 1.0)), int(t.most))
	for slot in n:
		all.append(_make(slot, int(turns.get(slot, 0))))
	_jobs()
	_homes()
	_circles()


func _dice(what: String, slot: int, turn: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(world_seed, "%s %d %d" % [what, slot, turn])
	return r


func _make(slot: int, turn: int) -> One:
	var o := One.new()
	o.slot = slot
	o.turn = turn
	o.id = id_of(slot, turn)
	var r := _dice("folk", slot, turn)
	o.name = "%s %s" % [_names.first[r.randi() % (_names.first as Array).size()], _names.last[r.randi() % (_names.last as Array).size()]]
	o.age = 18 + int(52.0 * pow(r.randf(), 1.3))
	for t: String in TRAITS:
		o.traits[t] = clampf(r.randfn(0.5, 0.22), 0.0, 1.0)
	o.pace = lerpf(float(_table.walk[0]), float(_table.walk[1]), r.randf()) - maxf(o.age - 60, 0) * 0.02
	o.late = r.randf_range(-0.5, 0.9)
	if r.randf() < float(_table.armed):
		o.gun = "harbor_9"
	return o


## Somebody new gets the place of whoever is gone: the same job, the same rooms.
func replace(slot: int) -> One:
	var was := all[slot]
	var o := _make(slot, was.turn + 1)
	for k: String in ["home", "unit", "work", "job", "title", "shift"]:
		o.set(k, was.get(k))
	_money(o)
	all[slot] = o
	for other in all:
		other.knows.erase(slot)
		if other.partner == slot:
			other.partner = -1
	return o


# -------------------------------------------------------------------------------------------------------------- work
func _jobs() -> void:
	var places: Array = []             # [rank, dice, door, row, from, to]
	for i in walks.doors.size():
		if walks.door_at[i] < 0:
			continue
		for row: Dictionary in _table.jobs:
			if row.use != walks.doors[i].use:
				continue
			var open: Array = (_brands.get(String(walks.doors[i].brand), {}) as Dictionary).get("open", row.hours)
			var from := float(open[0])
			var to := float(open[1])
			if to <= from:
				to += 24.0
			var r := _dice("post", i, 0)
			var long := float(row.shift)
			if to - from > long * 2.0:     # nobody covers a whole night: open as long as two can manage
				from = maxf(from, 6.0)
				to = minf(to, from + long * 2.0 - 0.5)
			# One that is open for longer takes two, when there are enough people.
			hours[i] = Vector2(from, minf(to, from + long))
			places.append([float(row.rank) + r.randf(), i, row, Vector2(from, minf(to, from + long))])
			if to - from > long + 3.0:
				places.append([1.5 + r.randf(), i, row, Vector2(maxf(to - long, from + long - 0.5), to)])
	places.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var idle := 0.0
	for k: Dictionary in _table.idle:
		idle += float(k.share)
	var working := int(all.size() * (1.0 - idle))
	for k in all.size():
		var o := all[k]
		var r := _dice("job", k, 0)
		if k < working and k < places.size():
			var p: Array = places[k]
			o.work = int(p[1])
			o.job = p[2]
			o.shift = p[3]
			o.title = o.job.title[r.randi() % (o.job.title as Array).size()]
			if not staff.has(o.work):
				staff[o.work] = []
			(staff[o.work] as Array).append(k)
			hours[o.work] = Vector2(minf(hours[o.work].x, o.shift.x), maxf(hours[o.work].y, o.shift.y))
		else:
			var x := r.randf() * idle
			for i: Dictionary in _table.idle:
				o.job = i
				x -= float(i.share)
				if x <= 0.0:
					break
			o.title = o.job.title
			o.age = r.randi_range(63, 84) if o.title == "retired" else (r.randi_range(18, 26) if o.title == "student" else o.age)
		_money(o)


func _money(o: One) -> void:
	var r := _dice("money", o.slot, o.turn)
	o.pay = int(lerpf(float(o.job.pay[0]), float(o.job.pay[1]), pow(r.randf(), 1.5)))
	o.cash = int(o.pay * r.randf_range(0.02, 0.22)) + r.randi() % 20
	var models: Array = ["plover", "wren", "estate22", "timberline", "overlook", "marquess"] if o.pay < 1400 else ["sleet", "raijin", "sorano160", "marquess"]
	o.car = models[r.randi() % models.size()] if r.randf() < float(_table.drives) else ""


## The closest rooms that are free, or upstairs.
func _homes() -> void:
	var room: Dictionary = {}          # door -> how many more it takes
	var where: Dictionary = {}         # door -> Vector3
	var reach := float(_table.far)
	for i in walks.doors.size():
		var n := int((_table.home as Dictionary).get(String(walks.doors[i].use), 0))
		if n > 0 and walks.door_at[i] >= 0:
			room[i] = n
			where[i] = walks.door(i)
	var full: Dictionary = {}
	for o in all:
		var r := _dice("home", o.slot, 0)
		var best := -1
		var least := INF
		var from := walks.door(o.work) if o.work >= 0 else (Vector3(r.randf_range(-60.0, 400.0), 0.0, r.randf_range(-400.0, 400.0)) if walks.doors.size() <= int(_table.doors) else walks.door(r.randi() % walks.doors.size()))
		for i: int in room:
			var d: Vector3 = where[i]
			var far := absf(d.x - from.x) + absf(d.z - from.z)
			if o.work >= 0 and far > reach:
				continue
			far *= r.randf_range(0.6, 1.5)         # not everybody next door to work
			if far < least:
				least = far
				best = i
		if best < 0:
			best = o.work
		else:
			room[best] = int(room[best]) - 1
			if int(room[best]) == 0:
				room.erase(best)
		o.home = best
		full[best] = int(full.get(best, 0)) + 1
		o.unit = int(full[best])


## Friends from the same house, the same work, and by chance. Some who share a house share more.
func _circles() -> void:
	var house: Dictionary = {}
	for o in all:
		if not house.has(o.home):
			house[o.home] = []
		(house[o.home] as Array).append(o.slot)
	for o in all:
		var r := _dice("friends", o.slot, 0)
		var near: Array = (house[o.home] as Array).duplicate()
		near.append_array(staff.get(o.work, []))
		for k in 3:
			near.append(r.randi() % all.size())
		for k: int in near:
			if walks.door(all[k].home).distance_squared_to(walks.door(o.home)) > 900.0 * 900.0:
				continue               # the other end of town
			if k != o.slot and not o.knows.has(k) and o.knows.size() < 6 and r.randf() < 0.75:
				o.knows.append(k)
				if not all[k].knows.has(o.slot):
					all[k].knows.append(o.slot)
		if o.partner < 0 and r.randf() < 0.3:
			for k: int in house[o.home]:
				if k != o.slot and all[k].partner < 0 and absi(all[k].age - o.age) < 14:
					o.partner = k
					all[k].partner = o.slot
					all[k].unit = o.unit
					break


## Is somebody supposed to be there now? h: hour of the day, weekday: Monday = 0.
func on_duty(o: One, weekday: int, h: float) -> bool:
	if o.work < 0:
		return false
	var days: Array = o.job.days
	return (h >= o.shift.x and h < o.shift.y and days.has(float(weekday))) or (h + 24.0 < o.shift.y and days.has(float(posmod(weekday - 1, 7))))
