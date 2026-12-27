extends RefCounted
## What one agency knows: a case per crime, with what witnesses said and officers saw, and a file on every suspect
## (src/police/dossier.gd). Numbers and words only, no world: src/police/police.gd feeds it. Nobody is found by who really
## did it, only by what is in here. No agency reads another one's book: src/police/agencies.gd carries over what was said.
##
##   heat of a player   the level of the worst open case that has them (seen by an officer) or whose description they fit
##   suspects           player characters an officer has picked out, and everyone in the car with them

const Memory := preload("res://src/pop/memory.gd")
const Senses := preload("res://src/pop/senses.gd")
const Dossier := preload("res://src/police/dossier.gd")
const MOST := 6                    # heat goes from 1 to this
const FIT := 3                     # things that have to be right for a stranger to be taken for the one they want
const FIT_NEAR := 2                # that is enough close to where it happened, soon after

const LINKS := 3.0 * Memory.DAY      # game s after which nobody remembers what a stranger wore

enum State { OPEN, CHASE, SEARCH, CLOSED }

class Case:
	var id := 0                    # the witnesses' number for it, or below 0: ours
	var what := ""
	var level := 1                 # 1 .. 6
	var force := 0                 # whose it is: number of the agency
	var at := Vector3.ZERO         # where it happened
	var desc: Dictionary = {}
	var car: Dictionary = {}       # {model, color}
	var plates: Array = []         # that an officer has read
	var state := State.OPEN
	var suspects: Dictionary = {}  # person id -> true
	var last := Vector3.ZERO       # where the police think they are
	var hole: Array = []           # [drain, manhole, down] they were seen to go through: src/police/drains.gd
	var den := ""                  # the building they are in, as far as anybody knows: src/police/indoors.gd
	var den_sure := false          #   seen, or somebody broke in: worth a locked door
	var den_asked := false         #   whether the call came from one is settled
	var looked: Dictionary = {}    #   from where they have looked round in there
	var hides: Dictionary = {}    #   hiding places they passed -> did they look in
	var dens: Array = []           #   and the places they are done with
	var hint := Vector3.INF        #   where somebody in there said they went
	var vel := Vector3.ZERO        # and which way they were going
	var seen := -1.0               # s, when an officer last saw one of them, -1 never
	var opened := 0.0              # s
	var here := -1.0               # s, when the first officer got there
	var units: Array = []          # who is on it
	var asked: Dictionary = {}     # witnesses who told their part
	var trails: Dictionary = {}    # person id -> PackedVector3Array: where a suspect was seen to go, newest last
	var why := ""                  # how it ended
	var from := ""                 # the agency that called it in to this one
	var flagged := false           # an officer got hurt: everyone hears of it
	var out := Vector3.INF         # where it crossed the line of their turf, INF = it hasn't
	var told: Dictionary = {}      # agencies that heard of it, or are about to
	var worst := 0                 # the level of the worst single thing in it
	var counted: Array = []        # numbers of what went into it
	var center := INF              # s when the crime center has put it together

var agency: Dictionary
var cases: Array[Case] = []        # the open ones
var files: Array                   # one per suspect, src/police/dossier.gd, part of the save
var force := 0
var top := MOST                    # as high as this agency goes
var _next := -1


func _init(p_agency: Dictionary, p_files: Array, p_force: int = 0) -> void:
	agency = p_agency
	files = p_files
	force = p_force
	top = int(agency.get("ceiling", MOST))
	_next = -1 - p_force * 1000000


## 1 a threat, a break-in, not stopping; 2 robbery, shots, a carjacking; 3 a killing; 4 one of their own.
static func level_of(what: String) -> int:
	if what == "officer":
		return 4
	var g := float(Memory.deed(what).get("grave", 2.0))
	return 3 if g >= 5.0 else (2 if g >= 3.0 else 1)


## A number of the agency's row that depends on how bad it is.
func by_level(key: String, level: int) -> float:
	var list: Array = agency[key]
	return float(list[clampi(level, 1, list.size()) - 1])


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
		c.force = force
		c.at = at
		c.last = at
		c.opened = now
		cases.append(c)
	learn(c, crime)
	var level := mini(int(crime.get("level", level_of(String(crime.what)))), top)
	if String(crime.what) == "officer":
		c.flagged = true
	# More of the worst makes it worse: a second body, a second officer.
	if level >= 3 and c.level >= 3 and level >= c.worst and not bool(crime.get("again", false)) and not c.counted.has(int(crime.get("victim", crime.get("case", 0)))):
		c.level = mini(maxi(c.level + 1, level), top)
	elif level > c.level or c.level == 1 and level == 1:
		c.level = level
		c.what = String(crime.what)
	c.worst = maxi(c.worst, level)
	c.counted.append(int(crime.get("victim", crime.get("case", 0))))
	return c


## Adds what a witness knows. What is already there stays: the first who saw it well counts.
func learn(c: Case, crime: Dictionary) -> void:
	for k: String in crime.get("desc", {}):
		if not c.desc.has(k):
			c.desc[k] = crime.desc[k]
	if c.car.is_empty():
		c.car = (crime.get("car", {}) as Dictionary).duplicate()
	for p: String in crime.get("plates", []):
		if not c.plates.has(p):
			c.plates.append(p)


## Could two descriptions be of one person? Nothing that both have may differ.
static func same(a: Dictionary, b: Dictionary) -> bool:
	for k: String in a:
		if b.has(k) and a[k] != b[k] and not k in Senses.LOOSE:      # a bag can be put down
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
				if k in Senses.LOOSE:  # put down, or another one
					continue
				return -1
			n += int(not k in Senses.VAGUE)
	if not car.is_empty() and car == in_car:
		n += 2
	return n


## Does an officer who makes out `says` take them for the one of this case? where: they stand. plate: if it can be read.
func recognized(c: Case, says: Dictionary, in_car: Dictionary, where: Vector3, now: float, plate: String = "") -> bool:
	if plate != "" and c.plates.has(plate):
		return true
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


## 0 .. 6. looks, car, plate: everything there is to see of them.
func heat(id: int, looks: Dictionary, car: Dictionary, plate: String = "") -> int:
	var c := worst_for(id, looks, car, plate)
	return c.level if c != null else 0


## The worst open case they would be taken in for.
func worst_for(id: int, looks: Dictionary, car: Dictionary, plate: String = "") -> Case:
	var best: Case = null
	for c in cases:
		if (best == null or c.level > best.level) and (c.suspects.has(id) or plate != "" and c.plates.has(plate) or fits(c.desc, c.car, looks, car) >= FIT):
			best = c
	return best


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
	if c.state == State.SEARCH or c.state == State.OPEN and c.here >= 0.0:
		var since := now - maxf(c.seen, c.here)
		if since > by_level("stay", c.level) * (1.0 if c.den == "" else 2.0):      # a building takes them longer
			c.why = "nothing found"
			return true
		if c.seen >= 0.0 and since > by_level("lose", c.level):
			for id: int in c.suspects:
				if where.has(id) and (where[id] as Vector3).distance_to(c.last) < by_level("search", c.level):
					return false
			c.why = "lost"
			return true
	return c.state == State.OPEN and c.here < 0.0 and now - c.opened > 400.0


## Into the drawer. keep: they are still wanted for it.
func close(c: Case, keep: bool, game_s: float) -> void:
	c.state = State.CLOSED
	cases.erase(c)
	if keep and (c.desc.size() >= FIT or c.desc.has("face") or not c.car.is_empty() or not c.plates.is_empty()):
		put_on_file(c.what, c.level, c.desc, c.car, c.plates, c.at, game_s)


## Whoever fits that: their file, a new one if there is none. Two who did it together know each other: with.
func put_on_file(what: String, level: int, desc: Dictionary, car: Dictionary, plates: Array, at: Vector3, game_s: float, with: Dictionary = {}) -> Dictionary:
	var f := file_of(desc, car, String(plates[0]) if not plates.is_empty() else "")
	if f.is_empty():
		var n := 1
		for o: Dictionary in files:
			n = maxi(n, int(o.n) + 1)
		f = Dossier.blank(n, game_s)
		files.append(f)
		if files.size() > 60:
			files.pop_front()
	Dossier.add(f, desc, car, plates, game_s)
	if what != "":
		Dossier.charge(f, what, mini(level, top), at.x, at.z, game_s)
	if not with.is_empty() and int(with.n) != int(f.n):
		for pair: Array in [[f, with], [with, f]]:
			if not (pair[0].with as Array).has(int(pair[1].n)):
				(pair[0].with as Array).append(int(pair[1].n))
	return f


## The file someone who looks like that belongs into, or {}: the best that fits.
func file_of(says: Dictionary, in_car: Dictionary, plate: String = "") -> Dictionary:
	var best := {}
	var most := Dossier.SURE - 1
	for f: Dictionary in files:
		var n := Dossier.fits(f, says, in_car, plate)
		if n > most:
			most = n
			best = f
	return best


func tidy(game_s: float) -> void:
	for k in range(files.size() - 1, -1, -1):
		if game_s - float(files[k].at) > float(agency.files) * Memory.DAY:
			files.remove_at(k)


## The same, if they are still wanted for something. A jacket alone won't do after days: a face, a plate, or the car as well.
func on_file(says: Dictionary, in_car: Dictionary, plate: String = "") -> Dictionary:
	var best := {}
	for f: Dictionary in files:
		if int(f.warrant) > 0 and Dossier.fits(f, says, in_car, plate) >= Dossier.SURE and (best.is_empty() or int(f.warrant) > int(best.warrant)):
			best = f
	return best


## Somebody shows a face in the clothes of someone they have no name for: now they have. True when that happened.
func link(says: Dictionary, game_s: float) -> bool:
	if not says.has("face"):
		return false
	var any := false
	var top: Variant = says.get("top")
	for i in range(files.size() - 1, -1, -1):
		var f: Dictionary = files[i]
		if f.face != 0 or f.outfits.is_empty() or f.outfits.size() == 1 and f.outfits[0].get("top") != top:      # asked for every pair of eyes
			continue
		if int(f.warrant) > 0 and game_s - float(f.at) < LINKS and Dossier.wears(f, says):
			name_file(f, int(says.face))
			any = true
	for c in cases:
		if not c.desc.has("face") and Dossier.wears({"looks": c.desc, "outfits": [c.desc]}, says):
			c.desc.face = says.face
			any = true
	return any


## That file is about them. If there is one with that face already it is one file from now on.
func name_file(f: Dictionary, face: int) -> void:
	for o: Dictionary in files:
		if o != f and int(o.face) == face:
			Dossier.join(o, f)
			files.erase(f)
			return
	f.face = face


## An old case comes back to life: somebody was recognized.
func reopen(f: Dictionary, at: Vector3, now: float) -> Case:
	var w := Dossier.worst(f)
	var c := report({"what": String(w.what), "level": maxi(int(w.level) - 1, 1), "x": at.x, "y": at.y, "z": at.z, "desc": Dossier.describe(f), "car": f.cars[-1] if not (f.cars as Array).is_empty() else {}, "plates": f.plates}, now)
	f.warrant = 0
	f.crimes = []
	return c


## Another agency caught them, and that settles it here too: nothing open any more. The file itself stays.
func absolve(looks: Dictionary) -> void:
	for f: Dictionary in files:
		if int(f.warrant) > 0 and Dossier.fits(f, looks, {}) >= Dossier.SURE:
			f.warrant = 0
			f.crimes = []


## Everything this agency had against somebody is dealt with: they were caught. How often that makes it.
func forget(looks: Dictionary, game_s: float) -> int:
	var f := file_of(looks, {})
	if f.is_empty():
		f = put_on_file("", 0, looks, {}, [], Vector3.ZERO, game_s)
	else:
		Dossier.add(f, looks, {}, [], game_s)
	Dossier.served(f)
	return int(f.priors)
