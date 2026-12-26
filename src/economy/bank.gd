extends RefCounted
## What each player has at Cedar Federal, whole dollars, by character like the cash in src/economy/wallet.gd. Host only; whoever
## it belongs to hears of it through `money_changed` (kind bank) and the app, src/phone/apps/cedar/app.gd.

const Wallet := preload("res://src/economy/wallet.gd")
const Trades := preload("res://src/core/trades.gd")
const TABLE := "res://data/phone/cedar.json"
const DAY := 86400.0

static var _row: Dictionary = {}


static func row() -> Dictionary:
	if _row.is_empty():
		_row = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _row


## {sum, log: [[game s, what, dollars], ...] newest first, day, cash: put in that day, sent: that day, flags: reports written,
## and from src/economy/cash.gd: atm_in, atm_out: at machines that day, uses: [what each camera there saw, ...]}
static func account(peer: int) -> Dictionary:
	return of(Wallet.key_of(peer))


## By character, whether they are here or not.
static func of(key: String) -> Dictionary:
	var all: Dictionary = Game.state.people.get_or_add("bank", {})
	if not all.has(key):
		all[key] = {"sum": int(row().start), "log": [[Clock.game_s, "Welcome to Cedar Federal", int(row().start)]], "day": 0, "cash": 0, "sent": 0, "flags": 0}
	var a: Dictionary = all[key]
	var today := int(Clock.game_s / DAY)
	if int(a.day) != today:
		a.day = today
		a.cash = 0
		a.sent = 0
		a.atm_in = 0
		a.atm_out = 0
	return a


static func has(peer: int) -> int:
	return int(account(peer).sum)


static func change(peer: int, by: int, what: String) -> void:
	book(Wallet.key_of(peer), by, what)
	Events.post(&"money_changed", [peer, &"bank", by, StringName(what)])


## For somebody who may not be here.
static func book(key: String, by: int, what: String) -> void:
	var a := of(key)
	a.sum = maxi(int(a.sum) + by, 0)
	(a.log as Array).push_front([Clock.game_s, what, by])
	(a.log as Array).resize(mini((a.log as Array).size(), int(row().rows)))


## false: not enough, nothing happens.
static func pay(peer: int, sum: int, what: String) -> bool:
	if sum < 0 or has(peer) < sum:
		return false
	change(peer, -sum, what)
	return true


## Cash over the counter. below 0: out. "" = done, or what they say.
static func counter(peer: int, sum: int, what: String = "Deposit") -> String:
	var a := account(peer)
	if sum > 0:
		if not Wallet.pay(peer, sum, &"bank"):
			return "You don't have that on you"
		change(peer, sum, what)
		a.cash = int(a.cash) + sum
		if int(a.cash) >= int(row().flag) and int(a.cash) - sum < int(row().flag):
			a.flags = int(a.flags) + 1       # the police read them when they ask: cash.gd _pull
			return "A lot of cash today. The bank has to write that down"
	elif sum < 0:
		if has(peer) < -sum:
			return "Not that much in the account"
		change(peer, sum, "Withdrawal")
		Wallet.change(peer, -sum, &"bank")
	return ""


static func send(from: int, to: int, sum: int, from_name: String, to_name: String) -> String:
	var a := account(from)
	if sum <= 0 or int(a.sent) + sum > int(row().more_than):
		return "That's over what you can send in a day"
	if not pay(from, sum, "To %s" % to_name):
		return "Not that much in the account"
	a.sent = int(a.sent) + sum
	change(to, sum, "From %s" % from_name)
	return ""


static func is_branch(place: String) -> bool:
	var says := Trades.words(place)
	return (row().branch as Array).any(func(w: String) -> bool: return says.contains(w))


static func is_open() -> bool:
	var h := fposmod(Clock.game_s, DAY) / 3600.0
	return h >= float(row().hours[0]) and h < float(row().hours[1]) and (row().days as Array).has(float(posmod(int(Clock.game_s / DAY), 7)))
