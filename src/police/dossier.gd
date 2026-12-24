extends RefCounted
## What an agency keeps about one suspect, a plain dictionary so that it goes into the save as it is:
##
##   n         its number, within the agency
##   face      who it is, once an officer has seen it: 0 = nobody has
##   looks     what doesn't come off: {build, hair, beard}
##   outfits   what they wore, newest last: [{top, coat, pants, hat, bag}]
##   cars      what they drove: [{model, color}], and plates, what was on those
##   with      numbers of the ones who were in it with them
##   crimes    [{what, level, x, z, at}], at in game seconds
##   warrant   the level they are wanted at, 0 = nothing open
##   priors    how often this agency has had them in its cells
##   at        when anything was last added, game seconds
##
## It is found the way an officer would: by a face, a plate, or enough that fits. Never by which player it is.

const Senses := preload("res://src/pop/senses.gd")
const BODY := ["build", "hair", "beard"]
const WORN := ["top", "coat", "pants", "hat", "bag"]
const SURE := 5                    # things that have to fit, days later
const OUTFITS := 4
const CARS := 4
const CRIMES := 12


static func blank(n: int, at: float) -> Dictionary:
	return {"n": n, "face": 0, "looks": {}, "outfits": [], "cars": [], "plates": [], "with": [], "crimes": [], "warrant": 0, "priors": 0, "at": at}


## How well somebody fits it: -1 = it is somebody else, 99 = there is no doubt. car: {model, color} they are in, or {}.
static func fits(f: Dictionary, says: Dictionary, car: Dictionary, plate: String = "") -> int:
	if int(f.face) != 0 and says.has("face"):
		return 99 if int(f.face) == int(says.face) else -1
	if plate != "" and (f.plates as Array).has(plate):
		return 99
	var n := 0
	for k: String in BODY:
		if says.has(k) and (f.looks as Dictionary).has(k):
			if says[k] != f.looks[k]:
				return -1
			n += 1
	var most := 0
	for o: Dictionary in f.outfits:
		var m := 0
		for k: String in WORN:
			if says.has(k) and o.has(k):
				if says[k] == o[k]:
					m += int(not k in Senses.VAGUE)
				elif k != "bag":
					m = -9
		most = maxi(most, m)
	n += most
	if not car.is_empty() and (f.cars as Array).any(func(c: Dictionary) -> bool: return same_car(c, car)):
		n += 2
	return n


## Would somebody who sees that bare face say: that's the one? The same build, jacket and pants, and nothing that speaks
## against it. A hat, a bag or a mask can be put away, a jacket is what gives people up.
static func wears(f: Dictionary, says: Dictionary) -> bool:
	var fits := false
	for o: Dictionary in f.outfits:
		if o.has("top") and o.top == says.get("top", 0) and o.has("pants") and o.pants == says.get("pants", 0) and o.get("coat", says.get("coat")) == says.get("coat"):
			fits = true
			break
	if not fits:
		return false
	for k: String in BODY:
		if says.has(k) and (f.looks as Dictionary).has(k) and says[k] != f.looks[k]:
			return false
	return true


## Two files that turn out to be about one person: all of b goes into a.
static func join(a: Dictionary, b: Dictionary) -> void:
	for k: String in ["outfits", "cars", "plates", "with", "crimes"]:
		for x: Variant in b[k]:
			if not (a[k] as Array).has(x):
				(a[k] as Array).append(x)
		var most: int = CRIMES if k == "crimes" else CARS
		if (a[k] as Array).size() > most:
			a[k] = (a[k] as Array).slice(-most)
	(a.looks as Dictionary).merge(b.looks)
	a.warrant = maxi(int(a.warrant), int(b.warrant))
	a.priors = maxi(int(a.priors), int(b.priors))
	a.at = maxf(float(a.at), float(b.at))


static func same_car(a: Dictionary, b: Dictionary) -> bool:
	return a.get("model", "") == b.get("model", "?") and int(a.get("color", -1)) == int(b.get("color", -2))      # after a save numbers are floats


static var bare: Dictionary = {}      # cars without a plate on them
static var other: Dictionary = {}     # car -> the number its plate is made from now: another VIN, plate and title (src/economy/garage.gd)


## What it says on a car, for good unless somebody pays for it: three letters and three digits from its number.
static func plate(car: int) -> String:
	return "" if bare.has(car) else plate_of(int(other.get(car, car)))


static func plate_of(number: int) -> String:
	var n := (number & 0xffffff) * 7919 % 17576000
	var a := n / 1000
	return "%s%s%s %03d" % [char(65 + a / 676), char(65 + a / 26 % 26), char(65 + a % 26), n % 1000]


## Everything that is in a description, a car and its plate goes in.
static func add(f: Dictionary, desc: Dictionary, car: Dictionary, plates: Array, at: float) -> void:
	f.at = maxf(float(f.at), at)
	if desc.has("face"):
		f.face = int(desc.face)
	var worn := {}
	for k: String in desc:
		if k in BODY:
			f.looks[k] = desc[k]
		elif k in WORN:
			worn[k] = desc[k]
	if worn.has("top") or worn.size() > 1:
		var list: Array = f.outfits
		var known := false
		for o: Dictionary in list:
			if not known and (o as Dictionary).keys().all(func(k: String) -> bool: return not worn.has(k) or worn[k] == o[k]) and o.get("top", "") == worn.get("top", ""):
				o.merge(worn)
				known = true
		if not known:
			list.append(worn)
			if list.size() > OUTFITS:
				list.pop_front()
	if not car.is_empty() and not (f.cars as Array).any(func(c: Dictionary) -> bool: return same_car(c, car)):
		(f.cars as Array).append(car.duplicate())
		if (f.cars as Array).size() > CARS:
			(f.cars as Array).pop_front()
	for p: String in plates:
		if not (f.plates as Array).has(p):
			(f.plates as Array).append(p)
			if (f.plates as Array).size() > CARS:
				(f.plates as Array).pop_front()


static func charge(f: Dictionary, what: String, level: int, x: float, z: float, at: float) -> void:
	(f.crimes as Array).append({"what": what, "level": level, "x": x, "z": z, "at": at})
	if (f.crimes as Array).size() > CRIMES:
		(f.crimes as Array).pop_front()
	f.warrant = maxi(int(f.warrant), level)
	f.at = maxf(float(f.at), at)


## The worst thing they are wanted for, or {}.
static func worst(f: Dictionary) -> Dictionary:
	var best := {}
	if int(f.warrant) > 0:
		for c: Dictionary in f.crimes:
			if best.is_empty() or int(c.level) >= int(best.level):
				best = c
	return best


## As a description again: what they wore last.
static func describe(f: Dictionary) -> Dictionary:
	var d: Dictionary = (f.looks as Dictionary).duplicate()
	if not (f.outfits as Array).is_empty():
		d.merge((f.outfits as Array)[-1])
	if int(f.face) != 0:
		d.face = int(f.face)
	return d


## Caught, tried and paid for. The face stays in the drawer.
static func served(f: Dictionary) -> void:
	f.warrant = 0
	f.crimes = []
	f.priors = int(f.priors) + 1


## The files as they were before there were agencies: a list of old cases.
static func from_case(c: Dictionary, n: int) -> Dictionary:
	var f := blank(n, float(c.get("at", 0.0)))
	add(f, c.get("desc", {}), c.get("car", {}), [], float(c.get("at", 0.0)))
	charge(f, String(c.get("what", "threat")), int(c.get("level", 1)), float(c.get("x", 0.0)), float(c.get("z", 0.0)), float(c.get("at", 0.0)))
	return f
