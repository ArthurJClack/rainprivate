extends RefCounted
## What an agency knows: a case per crime, with what witnesses said and officers saw, and the files of old ones. Numbers and
## words only, no world: src/police/police.gd feeds it. Nobody is found by who really did it, only by what is in here.
##
##   heat of a player   the level of the worst open case that has them (seen by an officer) or whose description they fit
##   suspects           player characters an officer has picked out, and everyone in the car with them

const Memory := preload("res://src/pop/memory.gd")
const FIT := 3                     # things that have to be right for a stranger to be taken for the one they want
const FIT_NEAR := 2                # that is enough close to where it happened, soon after

enum State { OPEN, CHASE, SEARCH, CLOSED }

class Case:
	var id := 0                    # the witnesses' number for it, or below 0: ours
	var what := ""
	var level := 1                 # 1 .. 3
	var at := Vector3.ZERO         # where it happened
	var desc: Dictionary = {}
	var car: Dictionary = {}       # {model, color}
	var state := State.OPEN
	var suspects: Dictionary = {}  # person id -> true
	var last := Vector3.ZERO       # where the police think they are
	var vel := Vector3.ZERO        # and which way they were going
	var seen := -1.0               # s, when an officer last saw one of them, -1 never
	var opened := 0.0              # s
	var here := -1.0               # s, when the first officer got there
	var units: Array = []          # who is on it
	var asked: Dictionary = {}     # witnesses who told their part
	var trails: Dictionary = {}    # person id -> PackedVector3Array: where a suspect was seen to go, newest last
	var why := ""                  # how it ended

var agency: Dictionary
var cases: Array[Case] = []        # the open ones
var files: Array                   # [{what, level, desc, car, x, y, z, at (game s)}], part of the save
var _next := -1


func _init(p_agency: Dictionary, p_files: Array) -> void:
	agency = p_agency
	files = p_files


static func level_of(what: String) -> int:
	if what == "officer":
		return 3
	var g := float(Memory.deed(what).get("grave", 2.0))
	return 3 if g >= 5.0 else (2 if g >= 3.0 else 1)


## A report. The same thing from someone else, or something by the same person just before, goes into the same case.
func report(crime: Dictionary, now: float) -> Case:
	var at := Vector3(float(crime.x), float(crime.get("y", 0.0)), float(crime.z))
	var c: Case = null
	for o in cases:
		if int(crime.get("case", 0)) != 0 and o.id == int(crime.case):
			c = o
		elif c == null and now - o.opened < 180.0 and (o.at.distance_to(at) < 140.0 or o.last.distance_to(at) < 90.0) and same(o.desc, crime.get("desc", {})):
			c = o
	if c == null:
		c = Case.new()
		c.id = int(crime.get("case", 0))
		if c.id == 0:
			c.id = _next
			_next -= 1
		c.what = String(crime.what)
		c.at = at
		c.last = at
		c.opened = now
		cases.append(c)
	learn(c, crime)
	var level := level_of(String(crime.what))
	if level > c.level or c.level == 1 and level == 1:
		c.level = level
		c.what = String(crime.what)
	return c


## Adds what a witness knows. What is already there stays: the first who saw it well counts.
func learn(c: Case, crime: Dictionary) -> void:
	for k: String in crime.get("desc", {}):
		if not c.desc.has(k):
			c.desc[k] = crime.desc[k]
	if c.car.is_empty():
		c.car = (crime.get("car", {}) as Dictionary).duplicate()


## Could two descriptions be of one person? Nothing that both have may differ.
static func same(a: Dictionary, b: Dictionary) -> bool:
	for k: String in a:
		if b.has(k) and a[k] != b[k] and k != "bag":      # a bag can be put down
			return false
	return true


## How many things fit between what is wanted and what is seen: -1 = it is somebody else, 99 = that face.
static func fits(wanted: Dictionary, car: Dictionary, says: Dictionary, in_car: Dictionary) -> int:
	if wanted.has("face") and says.has("face"):
		return 99 if wanted.face == says.face else -1
	var n := 0
	for k: String in says:
		if wanted.has(k):
			if wanted[k] != says[k]:
				if k == "bag":         # put down, or another one
					continue
				return -1
			n += 1
	if not car.is_empty() and car == in_car:
		n += 2
	return n


## Does an officer who makes out `says` take them for the one of this case? where: they stand.
func recognized(c: Case, says: Dictionary, in_car: Dictionary, where: Vector3, now: float) -> bool:
	var n := fits(c.desc, c.car, says, in_car)
	var near := where.distance_to(c.last) < 60.0 and now - maxf(c.opened, c.seen) < 90.0
	return n >= (FIT_NEAR if near else FIT)


## The open case this person belongs to, the worst first, or null.
func case_of(id: int) -> Case:
	var best: Case = null
	for c in cases:
		if c.suspects.has(id) and (best == null or c.level > best.level):
			best = c
	return best


## 0 .. 3. looks, car: everything there is to see of them.
func heat(id: int, looks: Dictionary, car: Dictionary) -> int:
	var h := 0
	for c in cases:
		if c.suspects.has(id) or fits(c.desc, c.car, looks, car) >= FIT:
			h = maxi(h, c.level)
	return h


## An officer has them in sight.
func sighted(c: Case, id: int, at: Vector3, vel: Vector3, now: float) -> void:
	c.suspects[id] = true
	c.last = at
	c.vel = vel
	c.seen = now
	c.state = State.CHASE
	var t: PackedVector3Array = c.trails.get(id, PackedVector3Array())
	if t.is_empty() or t[-1].distance_to(at) > 1.2:
		t.append(at)
		if t.size() > 160:
			t = t.slice(40)
		c.trails[id] = t


## Time passes for a case. where: person id -> world, the suspects who are still about. True when it is over.
func step(c: Case, now: float, where: Dictionary) -> bool:
	if c.state == State.CHASE and now - c.seen > 2.5:
		c.state = State.SEARCH
	var i := c.level - 1
	if c.state == State.SEARCH or c.state == State.OPEN and c.here >= 0.0:
		var since := now - maxf(c.seen, c.here)
		if since > float(agency.stay[i]):
			c.why = "nothing found"
			return true
		if c.seen >= 0.0 and since > float(agency.lose[i]):
			for id: int in c.suspects:
				if where.has(id) and (where[id] as Vector3).distance_to(c.last) < float(agency.search[i]):
					return false
			c.why = "lost"
			return true
	return c.state == State.OPEN and c.here < 0.0 and now - c.opened > 400.0


## Into the drawer. keep: they are still wanted for it.
func close(c: Case, keep: bool, game_s: float) -> void:
	c.state = State.CLOSED
	cases.erase(c)
	if keep and (c.desc.size() >= FIT or c.desc.has("face") or not c.car.is_empty()):
		files.append({"what": c.what, "level": c.level, "desc": c.desc.duplicate(), "car": c.car.duplicate(), "x": c.at.x, "y": c.at.y, "z": c.at.z, "at": game_s})
		if files.size() > 60:
			files.pop_front()


func tidy(game_s: float) -> void:
	for k in range(files.size() - 1, -1, -1):
		if game_s - float(files[k].at) > float(agency.files) * Memory.DAY:
			files.remove_at(k)


## The old case someone who looks like that is still wanted for, or {}. A jacket alone won't do after days: a face or the car.
func on_file(says: Dictionary, in_car: Dictionary) -> Dictionary:
	var best := {}
	for f: Dictionary in files:
		var n := fits(f.desc, f.car, says, in_car)
		if n >= 5 and (best.is_empty() or int(f.level) > int(best.level)):
			best = f
	return best


## Everything against somebody is dealt with: they were caught.
func forget(looks: Dictionary) -> void:
	for k in range(files.size() - 1, -1, -1):
		if fits(files[k].desc, files[k].car, looks, {}) >= FIT:
			files.remove_at(k)
