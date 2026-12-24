extends RefCounted
## Names somebody can go by. Papers with another name on them get one past an officer at the window, as well as they are made,
## and a car can be put on that name. Once the police have caught somebody under a name, or found it behind the plate of a
## car they look for, it is burned: whatever is on it is worth nothing any more. Per character, in the save under
## people.aliases. Rules only; src/identity/identity.gd decides when, data/identity/aliases.json how good and how much.

const Bank := preload("res://src/economy/bank.gd")
const TABLE := "res://data/identity/aliases.json"

static var _rows: Dictionary = {}


static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _rows


static func tier(k: String) -> Dictionary:
	return (rows().tiers as Dictionary).get(k, {})


## {list: [{n, name, tier, ready (game s), burned}], use: n of the one in the wallet, 0 = their own}
static func of(key: String) -> Dictionary:
	var all: Dictionary = Game.state.people.get_or_add("aliases", {})
	return all.get_or_add(key, {"list": [], "use": 0, "next": 1})


static func find(key: String, n: int) -> Dictionary:
	for a: Dictionary in of(key).list:
		if int(a.n) == n:
			return a
	return {}


## The one they show, or {} for their own name.
static func used(key: String) -> Dictionary:
	return find(key, int(of(key).use))


## How likely their papers are believed: 1 with their own, next to nothing with a name that is on every list.
static func passes(a: Dictionary) -> float:
	return 1.0 if a.is_empty() else (0.03 if bool(a.burned) else float(tier(String(a.tier)).passes))


## "" = ordered, or why not.
static func order(key: String, peer: int, k: String, now: float, dice: RandomNumberGenerator, names: Dictionary) -> String:
	var t := tier(k)
	var d := of(key)
	if t.is_empty():
		return "Nobody makes those"
	if (d.list as Array).filter(func(a: Dictionary) -> bool: return not bool(a.burned)).size() >= int(rows().most):
		return "You have enough names"
	if not Bank.pay(peer, int(t.price), "Photo studio"):
		return "Not enough in your account"
	var name_ := "%s %s" % [names.first[dice.randi() % (names.first as Array).size()], names.last[dice.randi() % (names.last as Array).size()]]
	(d.list as Array).append({"n": int(d.next), "name": name_, "tier": k, "ready": now + float(t.hours) * 3600.0, "burned": false})
	d.next = int(d.next) + 1
	return ""


static func use(key: String, n: int, now: float) -> bool:
	var a := find(key, n)
	if n != 0 and (a.is_empty() or bool(a.burned) or float(a.ready) > now):
		return false
	of(key).use = n
	return true


static func burn(key: String, n: int) -> bool:
	var a := find(key, n)
	if a.is_empty() or bool(a.burned):
		return false
	a.burned = true
	if int(of(key).use) == n:
		of(key).use = 0
	return true


## Burned ones into the bin.
static func bin(key: String, n: int) -> void:
	var d := of(key)
	d.list = (d.list as Array).filter(func(a: Dictionary) -> bool: return int(a.n) != n or not bool(a.burned))
