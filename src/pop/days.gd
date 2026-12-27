extends RefCounted
## What someone does with a day: a list of steps, each a thing to do at a real place until some hour. Made when they get up,
## from the same seed always the same. Times are game seconds since the world began (Clock.game_s).

const Folk := preload("res://src/pop/folk.gd")
const Walks := preload("res://src/pop/walks.gd")
const Rng := preload("res://src/core/rng.gd")
const H := 3600.0
const DAY := 86400.0

enum Act { HOME, WORK, CAFE, SHOP, BAR, FRONT, BENCH, RAIL, MEET, STROLL, VIGIL }     # up to BAR indoors
const FUN := {"cafe": Act.CAFE, "shop": Act.SHOP, "bar": Act.BAR, "bench": Act.BENCH, "rail": Act.RAIL, "meet": Act.MEET, "stroll": Act.STROLL}

class Step:
	var act := Act.HOME
	var at := 0.0                  # when they want to be there
	var until := 0.0
	var place := -1                # a door; BENCH and RAIL: a seat; STROLL, VIGIL: a point; MEET: the door they meet at
	var with := -1                 # MEET: who
	var to := Vector3.ZERO         # VIGIL: where they stand,
	var face := Vector3.ZERO       #   and what they look at
	var below := false             # VIGIL: down in a storm drain, src/world/stands.gd
	var pose := -1                 #   the gesture they have there, -1 = hands folded

var folk: Folk
var walks: Walks
var rate := 30.0                   # game seconds a real one takes: a walk eats that much of the day
var _by_use: Dictionary = {}       # use -> doors
var _seats: Dictionary = {Act.BENCH: [], Act.RAIL: []}


func _init(p_folk: Folk) -> void:
	folk = p_folk
	walks = folk.walks
	for i in walks.doors.size():
		if walks.door_at[i] >= 0 and folk.staff.has(i):
			var use := String(walks.doors[i].use)
			if not _by_use.has(use):
				_by_use[use] = []
			(_by_use[use] as Array).append(i)
	for i in walks.seats.size():
		if walks.seat_at[i] >= 0:
			(_seats[Act.RAIL if String((walks.seats[i] as Dictionary).get("kind", "")) == "lean" else Act.BENCH] as Array).append(i)


static func indoors(act: int) -> bool:
	return act <= Act.BAR


## Where a step is, on the ground.
func spot(s: Step) -> Vector3:
	match s.act:
		Act.BENCH, Act.RAIL: return walks.seat(s.place)
		Act.STROLL: return walks.at[s.place]
		Act.VIGIL: return s.to
	return walks.door(s.place)


## Game seconds from one place to another at their pace: along the blocks, and a wait at a light now and then.
func trip(o: Folk.One, a: Vector3, b: Vector3) -> float:
	return ((absf(a.x - b.x) + absf(a.z - b.z)) * 1.06 + 8.0) / o.pace * rate


## The day that starts with getting up on day `day`, and ends in bed. The last step runs until they get up again.
func plan(o: Folk.One, day: int) -> Array[Step]:
	var out: Array[Step] = []
	var r := RandomNumberGenerator.new()
	r.seed = Rng.mix(folk.world_seed, "day %d %d %d" % [o.slot, o.turn, day])
	var d0 := day * DAY
	var up := wakes(o, day)
	var bed := up + (24.0 - float(Folk.table().sleep)) * H + r.randf_range(-0.8, 0.8) * H
	var here := walks.door(o.home)
	_home(out, o, d0, up)
	if works(o, day):
		var from := d0 + o.shift.x * H
		var to := d0 + o.shift.y * H
		var go := from - trip(o, here, walks.door(o.work)) - 0.15 * H
		if go - up > 3.2 * H:
			_free(out, o, r, up + 0.9 * H, go - 0.6 * H, 2, day)
		_work(out, o, r, from, to)
		var t := to
		if bed - to > 1.4 * H:
			_free(out, o, r, to, bed, 1 + int(r.randf() < 0.6) + int(r.randf() < 0.25), day)
			t = out[-1].until
		_home(out, o, t, maxf(wakes(o, day + 1), t + 1.0))
	else:
		_free(out, o, r, up + r.randf_range(0.7, 2.0) * H, bed, int(o.job.get("outings", 3)) + r.randi_range(0, 1), day)
		_home(out, o, out[-1].until, maxf(wakes(o, day + 1), out[-1].until + 1.0))
	return out


func works(o: Folk.One, day: int) -> bool:
	return o.work >= 0 and (o.job.days as Array).has(float(posmod(day, 7)))


## When they get up that day. Whoever works till late sleeps till late, on their days off as well.
func wakes(o: Folk.One, day: int) -> float:
	var h := 7.2 + o.late * 1.3
	if o.work >= 0:
		h = minf(o.shift.x - trip(o, walks.door(o.home), walks.door(o.work)) / H - 1.1 - absf(o.late) * 0.4, 9.5 + o.late)
		if o.shift.y > 24.0:
			h = maxf(h, o.shift.y - 24.0 + 7.5)
		if not works(o, day):
			h = maxf(h, 6.8 + o.late)
	return day * DAY + h * H


func _home(out: Array[Step], o: Folk.One, at: float, until: float) -> void:
	_add(out, Act.HOME, o.home, at, until)


func _add(out: Array[Step], act: int, place: int, at: float, until: float) -> Step:
	var s := Step.new()
	s.act = act
	s.place = place
	s.at = at
	s.until = until
	out.append(s)
	return s


## A shift: breaks out front, lunch round the corner for those who can leave.
func _work(out: Array[Step], o: Folk.One, r: RandomNumberGenerator, from: float, to: float) -> void:
	var off: Array = []                # [from, to, act, place]
	if bool(o.job.leave) and r.randf() < 0.65:
		var c := _pick(o, "cafe", walks.door(o.work), r, from + (to - from) * 0.45, 260.0)
		if c >= 0:
			var t := from + (to - from) * r.randf_range(0.42, 0.52)
			off.append([t + trip(o, walks.door(o.work), walks.door(c)), 0.7 * H, Act.CAFE, c])
	var n := int(o.job.smoke)
	for k in n:
		var t := lerpf(from, to, (k + r.randf_range(0.25, 0.75)) / n)
		if off.is_empty() or absf(t - float(off[0][0])) > 1.8 * H:
			off.append([t, r.randf_range(0.35, 0.7) * H, Act.FRONT, o.work])
	off.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var t := from
	for b: Array in off:
		_add(out, Act.WORK, o.work, t, float(b[0]))
		_add(out, int(b[2]), int(b[3]), float(b[0]), float(b[0]) + float(b[1]))
		t = float(b[0]) + float(b[1])
	_add(out, Act.WORK, o.work, t, to)


## Up to n things they feel like between two times, near where they are and home.
func _free(out: Array[Step], o: Folk.One, r: RandomNumberGenerator, from: float, to: float, n: int, _day: int) -> void:
	var t := from
	var here := spot(out[-1])
	var fun: Dictionary = Folk.table().fun
	var last := ""
	for k in n:
		var sum := 0.0
		var like: Dictionary = {}
		for f: String in fun:
			var row: Dictionary = fun[f]
			var h := fposmod(t, DAY) / H
			if h < float(row.hours[0]) or h > float(row.hours[1]) or f == last:
				continue
			like[f] = float(row.like) * float(o.likes.get(f, 1.0)) * (0.25 + 1.5 * float(o.traits.get(String(row.mood), 0.5)))
			sum += float(like[f])
		var x := r.randf() * sum
		var what := ""
		for f: String in like:
			x -= float(like[f])
			what = f
			if x <= 0.0:
				break
		if what == "":
			break
		last = what
		var stay := r.randf_range(float(fun[what].stay[0]), float(fun[what].stay[1])) * H
		var place := -1
		match what:
			"bench", "rail": place = _seat(FUN[what], here, r)
			"stroll": place = _corner(here, r)
			"meet": place = _pick(o, "cafe", here, r, -1.0, 320.0)
			_: place = _pick(o, what, here, r, t, 420.0)
		if place < 0:
			continue
		var s := _add(out, FUN[what], place, 0.0, 0.0)
		s.at = t + trip(o, here, spot(s))
		s.until = s.at + stay
		var back := trip(o, spot(s), walks.door(o.home))
		if s.until + back > to:
			if s.at + 0.35 * H + back > to:
				out.pop_back()
				break
			s.until = to - back
		if what == "meet":
			s.with = o.knows[r.randi() % o.knows.size()] if not o.knows.is_empty() else -1
		here = spot(s)
		t = s.until
		if r.randf() < 0.3 and to - t > 3.0 * H:     # home for a while in between
			t += back
			_home(out, o, t, t + r.randf_range(0.8, 2.2) * H)
			t = out[-1].until
			here = walks.door(o.home)


## One of the closest places of a kind that is open then. when < 0: open or not.
func _pick(_o: Folk.One, use: String, here: Vector3, r: RandomNumberGenerator, when: float, far: float) -> int:
	var near: Array = []
	for i: int in _by_use.get(use, []):
		var d := walks.door(i)
		var m := absf(d.x - here.x) + absf(d.z - here.z)
		if m < far and (when < 0.0 or open_at(i, when + m * 0.8 * rate)):
			near.append([m * r.randf_range(0.5, 1.5), i])
	if near.is_empty():
		return -1
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return int(near[0][1])


func open_at(door: int, when: float) -> bool:
	var h := fposmod(when, DAY) / H
	var day := int(when / DAY)
	var w: Vector2 = folk.hours.get(door, Vector2.ZERO)
	var days: Array = (folk.all[int(folk.staff[door][0])].job as Dictionary).get("days", [])      # who gave it up has none
	return (h >= w.x and h < w.y - 0.6 and days.has(float(day % 7))) or (h + 24.0 < w.y - 0.6 and days.has(float(posmod(day - 1, 7))))


func _seat(act: int, here: Vector3, r: RandomNumberGenerator) -> int:
	var best := -1
	var least := 520.0
	for i: int in _seats[act]:
		var p := walks.seat(i)
		var m := (absf(p.x - here.x) + absf(p.z - here.z)) * r.randf_range(0.5, 1.5)
		if m < least:
			least = m
			best = i
	return best


func _corner(here: Vector3, r: RandomNumberGenerator) -> int:
	if walks.corners > 1200:           # the whole city: round the block, wherever that is
		return walks.corner_by(here, 90.0, 260.0, r)
	for k in 12:
		var i := r.randi() % walks.corners
		var m := walks.at[i].distance_to(here)
		if m > 90.0 and m < 260.0 and absf(walks.at[i].z) < 430.0 and walks.at[i].x < 430.0:
			return i
	return -1
