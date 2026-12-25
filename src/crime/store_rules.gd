extends RefCounted
## How well a shop is guarded, and what that means in numbers: data/crime/store_security.json. Static and without the Game,
## so the baker, plan.gd on its threads and every machine get the same answers for the same address.

const TABLE := "res://data/crime/store_security.json"

enum T { LOW, MEDIUM, HIGH }

static var _t: Dictionary = {}


## Before anything is asked on a thread.
static func prepare() -> void:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


static func table() -> Dictionary:
	prepare()
	return _t


## 0 .. 1 for a question about an address, always the same.
static func share(id: String, what: String) -> float:
	return float(hash(["store", what, id]) % 1000) / 1000.0


## kind: of data/interiors/kits.json. beat: of the lot.
static func tier(id: String, kind: String, beat: String) -> T:
	prepare()
	var odds: Array = (_t.kinds as Dictionary).get(kind, [0.3, 0.0])
	var more: Array = (_t.districts as Dictionary).get(beat, [0.0, 0.0])
	var x := share(id, "tier")
	var high := float(odds[1]) + (float(more[1]) if float(odds[1]) > 0.0 else 0.0)
	if x < high:
		return T.HIGH
	return T.MEDIUM if x < high + float(odds[0]) + float(more[0]) else T.LOW


static func row(t: int) -> Dictionary:
	prepare()
	return _t.tiers[t]


## Somebody in a uniform stands in there while it is open.
static func guarded(id: String, kind: String, beat: String) -> bool:
	return table().kinds.has(kind) and bool(row(tier(id, kind, beat)).guard)


static func safe(t: int) -> Dictionary:
	return _t.safes[String(row(t).safe)]


## Does it have a camera inside, an alarm? Medium and high ones always do.
static func has(id: String, t: int, what: String) -> bool:
	return share(id, what) < float(row(t)[what])


## s from the alarm going off until the police hear of it, INF = nobody calls them. roll 0 .. 1.
static func call_after(t: int, beat: String, roll: float) -> float:
	var c: Variant = row(t).call
	return lerpf(float(c[0]), float(c[1]), roll) * float((_t.faster as Dictionary).get(beat, 1.0)) if c is Array else INF


## Its alarm code, the same every day until it is changed (n = how often it was).
static func code(id: String, t: int, n: int) -> String:
	var digits := int(row(t).code)
	return "" if digits == 0 else str(absi(hash(["code", id, n])) % int(pow(10, digits))).pad_zeros(digits)


## What the safe holds: what the shop took in since the last trip to the bank, which is every so many days in the morning.
## hours: [from, to] it is open on that day of the week, or [] when it isn't. since: when it was emptied last.
static func takings(id: String, t: int, now: float, since: float, hours: Callable) -> int:
	var s := safe(t)
	var from := maxf(bank(id, now - bank_every() * 86400.0), since)
	var h := 0.0
	for day in range(int(from / 86400.0) - 1, int(now / 86400.0) + 1):
		var o: Array = hours.call(posmod(day, 7))
		if not o.is_empty():
			h += maxf(minf(now, (day * 24.0 + float(o[1])) * 3600.0) - maxf(from, (day * 24.0 + float(o[0])) * 3600.0), 0.0) / 3600.0
	return int(minf(h * float(s.day) * lerpf(0.75, 1.25, share(id, "busy")), float(s.most)))


static func bank_every() -> int:
	prepare()
	return int(_t.bank)


## The next time after `now` that somebody takes it all to the bank.
static func bank(id: String, now: float) -> float:
	var every := bank_every()
	var day := int(now / 86400.0)
	for k in every + 1:
		var at := (day + k) * 86400.0 + float(_t.at) * 3600.0
		if posmod(day + k + int(share(id, "bank") * 100.0), every) == 0 and at > now:
			return at
	return now + every * 86400.0


## What stands on shelf i of that shop today: [what, $].
static func goods(id: String, kind: String, i: int, day: int) -> Array:
	prepare()
	var list: Array = (_t.shelves as Dictionary).get(kind, _t.shelves.shop)
	return list[absi(hash([id, i, day / 4])) % list.size()]


## Where the green is for number k of a lock or a dial, 0 .. 1 of the needle's way, and how wide it is. Another place for every lock.
static func green(id: String, what: String, k: int, wide: float) -> float:
	return lerpf(0.28, 0.95 - wide * 0.5, share(id, "%s %d" % [what, k]))
