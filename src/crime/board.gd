extends Node
## What a shop knows of thieves, whoever works there today: pictures by the till, from its camera or in somebody's own words. Up when
## somebody who works there saw it, or when a tape shows it, and after some hours in every other shop of the same chain.
##
##   known as a shoplifter: they say so. Pay for it at the register, or leave before they lose their patience
##   known for worse:       they smile, and press the button under the counter
##   to get off it:         pay, wait some days, change clothes and cover the face, take the picture down while nobody looks, or get arrested
##
## The records are those of src/pop/memory.gd, by shop instead of by person. Host only, but for `shown` and `owe`. docs/systems/store_security.md

const Vault := preload("res://src/crime/store_security.gd")
const Memory := preload("res://src/pop/memory.gd")
const Senses := preload("res://src/pop/senses.gd")
const Minds := preload("res://src/pop/minds.gd")
const Residents := preload("res://src/pop/residents.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Police := preload("res://src/police/police.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const TABLE := "res://data/crime/board.json"
const EVERY := 10
const STEP := EVERY / 30.0

## Somebody they know, in one shop, on one visit.
class Known:
	var rec: Dictionary
	var by: Life
	var t := 0.0                   # s since they were told
	var talk := 0.0                # s they stood at the counter since
	var done := false              # shown out, or the button is pressed

static var _t: Dictionary = {}

var vault: Vault
var shown: Dictionary = {}         # every machine: number in vault.all -> [[top, pants, head, covered, from a camera], ...]
var owe: Dictionary = {}           # our own: number -> $ to settle it there
var knows: Dictionary = {}         # peer -> {number: Known}
var _state: Dictionary = {}        # Game.state.stores.boards: id -> [record, ...]
var _due := INF                    # game s the next one goes up


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func setup(p_vault: Vault) -> void:
	table()
	vault = p_vault
	vault.board = self
	vault.minds.board = self


func _ready() -> void:
	Net.calls.on(&"thieves", _told)
	Net.calls.on(&"board_owe", func(_from: int, x: Array) -> void:
		if int(x[1]) > 0:
			owe[int(x[0])] = int(x[1])
		else:
			owe.erase(int(x[0])))
	if not Net.is_host() or Game.state == null:
		return
	_state = Game.state.stores.get_or_add("boards", {})
	Net.player_ready.connect(func(peer: int) -> void:
		for i: int in shown:
			Net.calls.send(&"thieves", [i, shown[i]], peer))
	vault.players.left.connect(func(peer: int) -> void: knows.erase(peer))
	if vault.police != null:
		vault.police.freed.connect(func(id: int) -> void: clear(Players.peer_of(id)))
	for p in vault.all:
		if _state.has(p.id):
			_say(p)
	_plan()
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"thieves", &"board_owe"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# ------------------------------------------------------------------------------------------------------------- what they have
## Those that hang there by now.
func of(p: Vault.Place) -> Array:
	return (_state.get(p.id, []) as Array).filter(func(r: Dictionary) -> bool: return float(r.up) <= Clock.game_s and Memory.left(r, Clock.game_s) > 0.08)


## Somebody who works there saw it, or their tape did. desc: what could be made out, worth: $ of what is gone.
func put(p: Vault.Place, what: String, peer: int, desc: Dictionary, worth: int, taped: bool) -> void:
	if not (table().what as Dictionary).has(what) or not desc.has("top"):
		return
	if vault.players.bodies.has(peer) and vault.owned(vault.players.bodies[peer], p):
		return
	var look := Clothes.look(Players.id_of(peer)) if vault.players.bodies.has(peer) else {}
	var rec := {"what": what, "who": "", "desc": desc.duplicate(), "car": {}, "by_ear": false, "at": Clock.game_s, "sure": 1.0, "worth": worth, "by": Wallet.key_of(peer),
		"look": [_hex(look, "top", desc.has("top")), _hex(look, "pants", desc.has("pants")), _hex(look, "hat_color", desc.has("hat")), String(desc.get("mask", "")) != "", taped]}
	for q in vault.all:
		if q == p or _chain(p, q):
			var list: Array = _state.get_or_add(q.id, [])
			var mine := rec.duplicate(true)
			mine.up = Clock.game_s + float(table().up if q == p else table().chain)
			for r: Dictionary in list:
				if r.by == rec.by and r.what == what:      # the same one again: one picture, and all of it on the bill
					mine.worth = int(mine.worth) + int(r.worth)
					mine.up = minf(float(mine.up), maxf(float(r.up), Clock.game_s))
					list.erase(r)
					break
			list.append(mine)
			while list.size() > int(table().most):
				list.pop_front()
	_plan()


static func _hex(look: Dictionary, part: String, seen: bool) -> int:
	return (look[part] as Color).to_rgba32() if seen and look.has(part) else 0x5a5a5aff


static func _chain(p: Vault.Place, q: Vault.Place) -> bool:
	return not p.room.of.is_empty() and not q.room.of.is_empty() and p.kind == q.kind and p.room.of.name == q.room.of.name


## Nobody has anything on them any more: they paid, or did their time.
func clear(peer: int, only: Dictionary = {}) -> void:
	var key := Wallet.key_of(peer)
	for id: String in _state.keys():
		_state[id] = (_state[id] as Array).filter(func(r: Dictionary) -> bool: return r.by != key or not only.is_empty() and (r.what != only.what))
		if (_state[id] as Array).is_empty():
			_state.erase(id)
	for i: int in (knows.get(peer, {}) as Dictionary).keys():
		if only.is_empty() or knows[peer][i].rec.what == only.what:
			_forget(peer, i)
	_all()


func _all() -> void:
	for p in vault.all:
		if shown.has(p.i) or _state.has(p.id):
			_say(p)
	_plan()


## When the next picture goes up or comes down by itself.
func _plan() -> void:
	_due = INF
	for id: String in _state:
		for r: Dictionary in _state[id]:
			_due = minf(_due, float(r.up) if float(r.up) > Clock.game_s else float(r.at) + float(Memory.deed(String(r.what)).days) * Memory.DAY * 0.92)


func _say(p: Vault.Place) -> void:
	var list := of(p).map(func(r: Dictionary) -> Array: return r.look)
	if list != shown.get(p.i, []):
		Net.calls.send(&"thieves", [p.i, list])


func _told(_from: int, x: Array) -> void:
	if (x[1] as Array).is_empty():
		shown.erase(int(x[0]))
	else:
		shown[int(x[0])] = x[1]


# --------------------------------------------------------------------------------------------------------- what they do about it
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 3:
		return
	var t0 := Cost.begin()
	if Clock.game_s > _due:
		for id: String in _state.keys():
			_state[id] = (_state[id] as Array).filter(func(r: Dictionary) -> bool: return Memory.left(r, Clock.game_s) > 0.08)
			if (_state[id] as Array).is_empty():
				_state.erase(id)
		_all()
	for peer: int in vault.players.bodies:
		_visit(peer, vault.players.bodies[peer])
	Cost.end(&"board", t0)


func _visit(peer: int, b: Body) -> void:
	var on: Dictionary = knows.get_or_add(peer, {})
	for i: int in on.keys():
		if not vault.all[i].room.holds(b.at()) or b.health <= 0.0:
			_forget(peer, i)
	for i in vault.holdup.active:
		var p := vault.all[i]
		if not _state.has(p.id) or not p.room.holds(b.at()) or not vault.is_open(p) or vault.holdup.stores[i].phase != Holdup.P.QUIET or vault.owned(b, p):
			continue
		if on.has(i):
			_deal(peer, b, p, on[i])
			continue
		var list := of(p)
		if list.is_empty():
			continue
		var says := Minds.worn(Players.id_of(peer))
		for l: Life in vault.residents.close.values():
			if not vault._staff(l, p) or Residents.heavy(l) or l.mode != Residents.M.OUT or l.held > 0.0:
				continue
			var how := vault.minds.sees(l, b)
			if how < float(table().sees):
				continue
			var rec := Memory.new({0: list}).recognizes(0, Senses.made_out(says, how), Clock.game_s)
			if not rec.is_empty():
				_recognized(peer, b, p, l, rec)
				break


func _recognized(peer: int, b: Body, p: Vault.Place, l: Life, rec: Dictionary) -> void:
	var k := Known.new()
	k.rec = rec
	k.by = l
	knows[peer][p.i] = k
	vault.residents.halt(l, 2.0, b.at())
	if bool(table().what[rec.what]):
		vault.minds.say(l, vault.minds.talk.line(l.one.slot, "board_owe"))
		vault.note(peer, "THEY KNOW YOU HERE")
		Net.calls.send(&"board_owe", [p.i, price(rec)], peer)
	else:
		vault.minds.say(l, vault.minds.talk.line(l.one.slot, "board_smile"))      # nothing tells one but how friendly they are


func price(rec: Dictionary) -> int:
	return maxi(int(float(rec.worth) * float(table().fine)), int(table().least))


func _deal(peer: int, b: Body, p: Vault.Place, k: Known) -> void:
	if k.done:
		return
	if k.by.mode != Residents.M.OUT or not vault._staff(k.by, p):      # they went home, or worse
		_forget(peer, p.i)
		return
	k.t += STEP
	if not bool(table().what[k.rec.what]):
		if k.t >= float(table().button) and k.by.held <= 0.0:
			k.done = true
			_press(peer, b, p, k)
		return
	if Holdup._off(p.room.spot(p.room.row.register), b) < Vault.DESK + 0.6 and k.talk < float(table().talk):
		k.talk += STEP                 # they are about to pay
		k.t -= STEP
	elif k.t >= float(table().patience):
		k.done = true
		vault._shown_out(p, peer, k.by, b, false)


## The silent one, with a description of who stands there now.
func _press(_peer: int, b: Body, p: Vault.Place, k: Known) -> void:
	var police: Police = vault.police
	if police == null:
		return
	var f := police.agencies.whose(p.room.at)
	var how := vault.minds.sees(k.by, b, true)
	var case := f.book.report({"what": k.rec.what, "x": b.at().x, "y": b.at().y, "z": b.at().z, "case": 0, "desc": Senses.made_out(Minds.worn(Players.id_of(_peer)), how), "car": {}, "plates": []}, Police.now())
	police._take(case, 2.0)


func _forget(peer: int, i: int) -> void:
	(knows[peer] as Dictionary).erase(i)
	if peer == Net.my_peer() or Net.is_ready(peer):
		Net.calls.send(&"board_owe", [i, 0], peer)


## src/pop/minds.gd: somebody at work remembers that. Taken care of here, no need to scream and run.
func deals(l: Life, rec: Dictionary) -> bool:
	if l.nook.is_empty() or not (table().what as Dictionary).has(rec.what):
		return false
	for i in vault.holdup.active:
		if vault._staff(l, vault.all[i]):
			return of(vault.all[i]).any(func(r: Dictionary) -> bool: return r.what == rec.what)
	return false


# ------------------------------------------------------------------------------------------------------------------ by hand
## Where picture n stands: on the counter, left and right of the register, for whoever is in front of it. [its foot, the way it looks]
static func where(p: Vault.Place, n: int) -> Array:
	var r := p.room
	var till: Array = r.row.register
	var to := signf(float(till[0]) - float(r.row.clerk.at[0])) if r.row.has("clerk") else 1.0
	return [r.spot([float(till[0]) + to * 0.12, float(till[1]) - 0.08, float(till[2]) + (0.3 if n == 0 else -0.3)]), r.yaw + PI * 0.5 * to]


## Any machine: is there something to do for that body at the register?
func near(b: Body, p: Vault.Place) -> bool:
	if not shown.has(p.i) or not p.room.row.has("register"):
		return false
	var d := Holdup._off(where(p, 0)[0], b)
	return d < Vault.DESK if owe.has(p.i) and vault.staffed(p) else d < Vault.REACH


func handle(p: Vault.Place) -> Vector3:
	return p.room.spot(p.room.row.register) if owe.has(p.i) else where(p, 0)[0] + Vector3.UP * 0.12


func word(p: Vault.Place) -> String:
	return "SETTLE IT FOR $%d" % int(owe[p.i]) if owe.has(p.i) and vault.staffed(p) else "TAKE THE PICTURE DOWN"


func use(peer: int, b: Body, p: Vault.Place) -> void:
	var k: Known = (knows.get(peer, {}) as Dictionary).get(p.i)
	if k != null and bool(table().what[k.rec.what]) and vault.staffed(p):
		var sum := price(k.rec)
		if not Wallet.pay(peer, sum, &"shop"):
			vault.note(peer, "YOU ONLY HAVE $%d" % Wallet.has(peer))
			return
		vault.minds.say(k.by, vault.minds.talk.line(k.by.one.slot, "board_even"))
		if String(k.rec.by) == Wallet.key_of(peer):
			clear(peer, k.rec)
		else:                          # somebody who looked like them: that one goes free
			for id: String in _state.keys():
				_state[id] = (_state[id] as Array).filter(func(r: Dictionary) -> bool: return r.by != k.rec.by or r.what != k.rec.what)
			_forget(peer, p.i)
			_all()
		for l: Life in vault.residents.close.values():      # and whoever saw it lets it go
			if vault._staff(l, p):
				vault.minds.memory.store[l.one.slot] = vault.minds.memory.of(l.one.slot).filter(func(r: Dictionary) -> bool: return r.what != "shoplifting" or r.who != Minds.who(Players.id_of(peer)))
		return
	if of(p).is_empty():
		return
	_state[p.id] = (_state[p.id] as Array).filter(func(r: Dictionary) -> bool: return float(r.up) > Clock.game_s)
	for l: Life in vault.residents.close.values():
		if vault._staff(l, p) and l.mode == Residents.M.OUT and vault.minds.sees(l, b) > float(Vault.Rules.table().seen):
			vault.minds.say(l, vault.minds.talk.line(l.one.slot, "board_hey"))
			vault._shown_out(p, peer, l, b, false)
			break
	_all()
