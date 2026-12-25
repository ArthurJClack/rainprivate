extends RefCounted
## Who lives here: 300 people, 2,000 in the whole city, made up from the world's seed. The same seed makes the same people, so nothing about them has to
## be saved but how many times someone new took over a place (`turn`). Numbers and names, no positions.

const Walks := preload("res://src/pop/walks.gd")
const Rng := preload("res://src/core/rng.gd")
const Ids := preload("res://src/core/ids.gd")
const Gen := preload("res://src/pop/generator.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const TABLE := "res://data/pop/templates.json"
const NAMES := "res://data/pop/names.json"
const BRANDS := "res://data/brands.json"
const LIFE := "res://data/pop/lifecycle.json"
const NEAR := 700.0                 # m, the squares nobody looks like anybody else in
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
	var kin := false               # took over from somebody of their family
	var n := 0                     # the number everything about them comes from: src/pop/generator.gd
	var salt := 0                  # how many times they were changed because a neighbor looked just like that
	var mind: Dictionary = {}      # Gen.mind(): hobby, quirk, fear, value, pet
	var likes: Dictionary = {}     # thing to do -> that many times as often
	var regular := ""              # a row of data/pop/gen/regulars.json: one of those everybody knows

var walks: Walks
var world_seed := 0
var all: Array[One] = []           # who lives here, and after them the visitors
var locals := 0                    # how many of those live here
var posts: Array = []              # [slot, slot] who changed places at work, first to last. Part of the save
var stayed: Dictionary = {}        # visitors who are here for good now: slot -> {turn, home, unit}. Part of the save
var _rooms := PackedInt32Array()   # doors of hotels
var staff: Dictionary = {}         # door -> slots of who works there
var hours: Dictionary = {}         # door -> Vector2 opening hours
static var _table: Dictionary = {}
static var _names: Dictionary = {}
static var _brands: Dictionary = {}
static var _life: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_names = JSON.parse_string(FileAccess.get_file_as_string(NAMES))
		_brands = JSON.parse_string(FileAccess.get_file_as_string(BRANDS))
	return _table


## data/pop/lifecycle.json
static func life() -> Dictionary:
	if _life.is_empty():
		_life = JSON.parse_string(FileAccess.get_file_as_string(LIFE))
	return _life


static func id_of(slot: int, turn: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (1 + slot + TURN * turn)


## -1: nobody of ours.
static func slot_of(id: int) -> int:
	var n := Ids.number_of(id)
	return (n - 1) % TURN if Ids.kind_of(id) == Ids.Kind.PERSON and n > 0 and n < 0x800000 else -1


static func turn_of(id: int) -> int:
	return (Ids.number_of(id) - 1) / TURN


## turns: slot -> how many times that life was taken over.
func _init(p_walks: Walks, p_seed: int, turns: Dictionary = {}, p_stayed: Dictionary = {}, p_posts: Array = []) -> void:
	walks = p_walks
	stayed = p_stayed
	posts = p_posts
	world_seed = p_seed
	var t := table()
	var much := walks.doors.size() / float(t.doors)
	var n := mini(int(float(t.people) * (much * float(t.crowd) if much > 1.0 else 1.0)), int(t.most))
	locals = n
	for slot in n:
		all.append(_make(slot, int(turns.get(slot, 0))))
	_jobs()
	_homes()
	_circles()
	_regulars()
	_no_twins()
	for i in walks.doors.size():
		if walks.door_at[i] >= 0 and String(walks.doors[i].use) == "hotel":
			_rooms.append(i)
	for k in int(n * float(life().visitors.pool)):
		all.append(visitor(n + k, int((stayed.get(n + k, {}) as Dictionary).get("turn", 1))))
	for x: Array in posts:
		_trade(int(x[0]), int(x[1]))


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
	o.n = Outfit.number_of(o.id)
	o.mind = Gen.mind(o.n)
	Gen.temper(o.mind, o.traits)
	o.likes = (Gen.row("mind").hobbies[o.mind.hobby].likes as Dictionary).duplicate()
	if o.mind.pet == "dog":            # it has to go out
		o.likes.stroll = float(o.likes.get("stroll", 1.0)) * 2.2
	o.pace = lerpf(float(_table.walk[0]), float(_table.walk[1]), r.randf()) - maxf(o.age - 60, 0) * 0.02
	o.late = r.randf_range(-0.5, 0.9)
	if r.randf() < float(_table.armed):
		o.gun = "harbor_9"
	if turn > 0 and slot < locals and _dice("kin", slot, turn).randf() < float(life().dead.kin):
		o.kin = true
		o.name = "%s %s" % [o.name.get_slice(" ", 0), _make(slot, turn - 1).name.get_slice(" ", 1)]
	return o


## Somebody from out of town. Which one is only a matter of the slot and the turn, so all machines agree without a word.
func visitor(slot: int, turn: int) -> One:
	var o := _make(slot, turn)
	var r := _dice("visit", slot, turn)
	var was: Dictionary = stayed.get(slot, {})
	if was.is_empty():
		o.job = _table.visitor
		o.title = o.job.title[r.randi() % (o.job.title as Array).size()]
		o.home = _rooms[r.randi() % _rooms.size()] if not _rooms.is_empty() else all[r.randi() % locals].home
		o.unit = 100 + slot - locals
	else:
		o.job = _table.settler
		o.title = o.job.title
		o.home = int(was.home)
		o.unit = int(was.unit)
	_money(o)
	return o


func visits(slot: int) -> bool:
	return slot >= locals and not stayed.has(slot)


## They like it here: a room of their own from now on, and the same person tomorrow.
func settle(o: One) -> void:
	var r := _dice("room", o.slot, o.turn)
	for k in 8:                        # upstairs from somebody
		var home := all[r.randi() % locals].home
		if o.home < 0 or String(walks.doors[home].use) != "hotel":
			o.home = home
			break
	o.unit = 50 + o.slot - locals
	o.job = _table.settler
	o.title = o.job.title
	stayed[o.slot] = {"turn": o.turn, "home": o.home, "unit": o.unit}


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


## One gets the other's job, and the other what they did until now: for good, whoever lives there after them.
func trade(a: int, b: int) -> void:
	posts.append([a, b])
	_trade(a, b)


func _trade(a: int, b: int) -> void:
	var x := all[a]
	var y := all[b]
	for k: String in ["work", "job", "title", "shift"]:
		var was: Variant = x.get(k)
		x.set(k, y.get(k))
		y.set(k, was)
	for o: One in [x, y]:
		o.pay = _wage(o, o.job)
		if o.work >= 0:
			var there: Array = staff[o.work]
			there[there.find(b if o == x else a)] = o.slot


## $ a week they would get for that.
func _wage(o: One, job: Dictionary) -> int:
	return int(lerpf(float(job.pay[0]), float(job.pay[1]), pow(_dice("money", o.slot, o.turn).randf(), 1.5)))


# -------------------------------------------------------------------------------------------------------------- work
## Somewhere to sit at four in the morning. The same ones in every world: the sign decides.
func all_night(brand: String, use: String) -> bool:
	var row: Dictionary = _table.all_night
	if brand in row.always:
		return true
	return use == "cafe" and (row.ends as Array).any(func(e: String) -> bool: return brand.ends_with(e)) and float(absi(hash("night" + brand)) % 1000) < float(row.share) * 1000.0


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
			if all_night(String(walks.doors[i].brand), String(row.use)):
				hours[i] = Vector2(6.0, 15.0)
				for s: Array in _table.all_night.shifts:
					places.append([float(row.rank) + r.randf(), i, row, Vector2(float(s[0]), float(s[1]))])
				continue
			var long := float(row.shift)
			if to - from > long * 2.0:     # nobody covers a whole night: open as long as two can manage
				from = maxf(from, 6.0)
				to = minf(to, from + long * 2.0 - 0.5)
			# One that is open for longer takes two, when there are enough people.
			hours[i] = Vector2(from, minf(to, from + long))
			var rank := float(row.rank) + r.randf()
			places.append([rank, i, row, Vector2(from, minf(to, from + long))])
			if bool((walks.doors[i] as Dictionary).get("guard", false)):       # hired right after whoever they watch over
				places.append([rank + 0.0001, i, _table.guard, Vector2(from, minf(to, from + long))])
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
			var titles: Array = (_brands.get(String(walks.doors[o.work].brand), {}) as Dictionary).get("titles", o.job.title) if not o.job.get("guard", false) else o.job.title
			o.title = titles[r.randi() % titles.size()]
			if o.job.get("guard", false):   # nobody hires a timid one
				o.traits.brave = maxf(float(o.traits.brave), 0.6)
				o.traits.calm = maxf(float(o.traits.calm), 0.5)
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
	Gen.told[o.n] = Gen.bits_of(o.age, o.salt)
	var r := _dice("money", o.slot, o.turn)
	o.pay = int(lerpf(float(o.job.pay[0]), float(o.job.pay[1]), pow(r.randf(), 1.5)))
	o.cash = int(o.pay * r.randf_range(0.02, 0.22)) + r.randi() % 20
	o.car = Gen.car(o.n, o.pay) if r.randf() < float(_table.drives) else ""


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


## Those everybody knows have a story somebody wrote for them, and a job it goes with.
func _regulars() -> void:
	var rows := Gen.row("regulars")
	var taken := {}
	for k: String in rows:
		if k == "_schema":
			continue
		var best := -1
		var least := 0
		for i in locals:
			var h := hash("%s %d %d" % [k, i, world_seed])
			if (best < 0 or h < least) and not taken.has(i) and _suits(all[i], rows[k]):
				best = i
				least = h
		if best < 0:
			continue
		taken[best] = true                 # whoever comes after them is nobody special
		if all[best].turn == 0:
			all[best].regular = k
			for part: String in ["hobby", "quirk", "pet"]:
				all[best].mind[part] = rows[k][part]
			all[best].likes = Gen.row("mind").hobbies[rows[k].hobby].likes
			all[best].mind.called = Gen.called(all[best].n, rows[k].pet)


## Was the first one there somebody like that?
func _suits(o: One, want: Dictionary) -> bool:
	if not (want.titles as Array).has(o.title):
		return false
	var age := o.age if o.turn == 0 or o.title in ["retired", "student"] else _make(o.slot, 0).age
	return age >= int(want.age[0]) and age <= int(want.age[1])


## Nobody meets their double in the neighborhood: whoever comes second is made up again.
func _no_twins() -> void:
	Outfit.prepare()
	Gen.prepare()
	var made: Array[String] = []
	made.resize(locals)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: made[i] = combo(all[i]), locals))
	var seen := {}                     # block of town -> combo -> true
	for i in locals:
		var d := walks.door(all[i].home) if all[i].home >= 0 else Vector3.ZERO
		var there: Dictionary = seen.get_or_add(Vector2i(floori(d.x / NEAR), floori(d.z / NEAR)), {})
		while there.has(made[i]) and all[i].salt < 60:
			all[i].salt += 1
			Gen.told[all[i].n] = Gen.bits_of(all[i].age, all[i].salt)
			made[i] = combo(all[i])
		there[made[i]] = true


## How they look on a cool dry day, in short.
func combo(o: One) -> String:
	var use := String(walks.doors[o.work].use) if o.work >= 0 else ""
	return Gen.combo(Outfit.look(o.n, Outfit.dressed(o.n, Outfit.kit_of(o.title, use, o.pay))))


## Is somebody supposed to be there now? h: hour of the day, weekday: Monday = 0.
func on_duty(o: One, weekday: int, h: float) -> bool:
	if o.work < 0:
		return false
	var days: Array = o.job.days
	return (h >= o.shift.x and h < o.shift.y and days.has(float(weekday))) or (h + 24.0 < o.shift.y and days.has(float(posmod(weekday - 1, 7))))
