extends RefCounted
## A bank account several players share: anyone puts in, anyone takes a little out, and for more than that somebody else in the crew
## has to say yes. By character like src/economy/bank.gd, so it doesn't matter who is there. Host only.
##
## A crew, in the save under `people.crews`: {id, names: {key: name}, sum, log: [[game s, what, dollars], ...], ask: {} or
## {by: key, sum, till: game s}}.

const Wallet := preload("res://src/economy/wallet.gd")
const Bank := preload("res://src/economy/bank.gd")
const TABLE := "res://data/economy/cash.json"
const ROWS := 24                   # lines of its log that are kept

static var _row: Dictionary = {}


static func row() -> Dictionary:
	if _row.is_empty():
		_row = JSON.parse_string(FileAccess.get_file_as_string(TABLE)).crew
	return _row


static func all() -> Array:
	return Game.state.people.get_or_add("crews", [])


## {}: they are in none.
static func of(key: String) -> Dictionary:
	for c: Dictionary in all():
		if (c.names as Dictionary).has(key):
			return c
	return {}


static func found(key: String, name: String) -> Dictionary:
	if not of(key).is_empty():
		return of(key)
	var next := 1
	for c: Dictionary in all():
		next = maxi(next, int(c.id) + 1)
	var c := {"id": next, "names": {key: name}, "sum": 0, "log": [], "ask": {}}
	all().append(c)
	_write(c, "%s opened the account" % name, 0)
	return c


## "" = they are in, or what is wrong.
static func join(c: Dictionary, key: String, name: String) -> String:
	if not of(key).is_empty():
		return "They are in a crew already"
	if (c.names as Dictionary).size() >= int(row().most):
		return "The crew is full"
	c.names[key] = name
	_write(c, "%s joined" % name, 0)
	return ""


## Out of it. The last one takes what is left along.
static func leave(key: String) -> void:
	var c := of(key)
	if c.is_empty():
		return
	var name := String(c.names[key])
	(c.names as Dictionary).erase(key)
	if String((c.ask as Dictionary).get("by", "")) == key:
		c.ask = {}
	if (c.names as Dictionary).is_empty():
		if int(c.sum) > 0:
			Bank.book(key, int(c.sum), "Crew account closed")
		all().erase(c)
	else:
		_write(c, "%s left" % name, 0)


static func put(peer: int, sum: int) -> String:
	var key := Wallet.key_of(peer)
	var c := of(key)
	if c.is_empty() or sum <= 0:
		return "No crew"
	if not Bank.pay(peer, sum, "To the crew"):
		return "Not that much in your account"
	c.sum = int(c.sum) + sum
	_write(c, String(c.names[key]), sum)
	return ""


## "" = done, "?" = somebody else has to say yes first, or what is wrong.
static func take(key: String, sum: int) -> String:
	var c := of(key)
	if c.is_empty() or sum <= 0:
		return "No crew"
	if int(c.sum) < sum:
		return "Not that much in the crew's account"
	# A little at a time adds up to the same thing.
	var lately := 0
	for x: Array in c.log:
		if String(x[1]) == String(c.names[key]) and int(x[2]) < 0 and Clock.game_s - float(x[0]) < float(row().hours) * 3600.0:
			lately -= int(x[2])
	if (c.names as Dictionary).size() > 1 and lately + sum > int(row().alone):
		c.ask = {"by": key, "sum": sum, "till": Clock.game_s + float(row().hours) * 3600.0}
		return "?"
	_pay_out(c, key, sum)
	return ""


static func _pay_out(c: Dictionary, key: String, sum: int) -> void:
	c.sum = int(c.sum) - sum
	_write(c, String(c.names[key]), -sum)
	Bank.book(key, sum, "From the crew")


## Somebody else's word on what was asked for. Returns who asked, "" = there was nothing to say yes to.
static func answer(key: String, yes: bool) -> String:
	var c := of(key)
	if c.is_empty() or (c.ask as Dictionary).is_empty():
		return ""
	var ask: Dictionary = c.ask
	var by := String(ask.by)
	if by == key and yes:
		return ""                      # not their own
	c.ask = {}
	if yes and Clock.game_s < float(ask.till) and int(c.sum) >= int(ask.sum) and (c.names as Dictionary).has(by):
		_pay_out(c, by, int(ask.sum))
		return by
	return "" if yes else by


static func _write(c: Dictionary, what: String, sum: int) -> void:
	(c.log as Array).push_front([Clock.game_s, what, sum])
	(c.log as Array).resize(mini((c.log as Array).size(), ROWS))
