extends Node
## Glass cases in shops: smashing one and taking what is in it. Where they stand comes out of src/interiors/plan.gd
## (`row.cases`, pieces with `smash` in data/interiors/pieces.json), what lies in them follows from the address, so only what
## changed is sent: which glass is gone, and which trays.
##
##   a blow or a bullet -> the glass is gone -> trays, one after the other, as long as one stands there
##   open:   it is a robbery, the clerk and the guard know it at once, and so do the police a moment later
##   closed: the alarm doesn't wait for its code any more. And what is worth the most lies in the safe at night
##
## src/crime/holdup.gd and store_security.gd ask here, as Body asks them. docs/systems/jewelers.md

const Holdup := preload("res://src/crime/holdup.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Combat := preload("res://src/combat/combat.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/crime/cases.json"
const GLASS := 1 << 16            # in Shop.gone: the glass itself
const FIRST := 40                  # what near() says for case 0: behind store_security.gd's shelves
const REACH := 1.3                 # m to the glass
const EVERY := 3
const DT := EVERY / 30.0
const DAY := 86400.0

signal broke(i: int, k: int)       # every machine: that glass, just now

class Shop:
	var p: Vault.Place
	var n := 0                     # how often everything was new again
	var gone: Dictionary = {}      # case -> trays that are missing, bits, and GLASS
	var at := 0.0                  # game s of the first one
	var cracks: Dictionary = {}    # host: case -> blows so far
	var call := -1.0               # host: s until the police hear of it

static var _t: Dictionary = {}

var vault: Vault
var holdup: Holdup
var combat: Combat
var me: Array = ["", 0.0]          # our own hands
var shops: Dictionary = {}         # number in holdup.stores -> Shop, those with something to tell
var _work: Dictionary = {}         # host: peer -> [Shop, case, s, where they stood, does it still have to break]
var _kept: Dictionary = {}         # Game.state.stores.cases


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func setup(p_vault: Vault, p_combat: Combat) -> void:
	table()
	vault = p_vault
	holdup = vault.holdup
	combat = p_combat
	vault.cases = self


func _ready() -> void:
	Net.calls.on(&"cases", _told)
	Net.calls.on(&"cases_me", func(_from: int, x: Array) -> void: me = [String(x[0]), float(x[1])])
	if not Net.is_host() or Game.state == null:
		return
	_kept = Game.state.stores.get_or_add("cases", {})
	for p in vault.all:
		if _kept.has(p.id):
			var s := Shop.new()
			s.p = p
			s.n = int(_kept[p.id].n)
			s.at = float(_kept[p.id].at)
			for k: String in _kept[p.id].gone:
				s.gone[int(k)] = int(_kept[p.id].gone[k])
			shops[p.i] = s
	holdup.players.fired.connect(_swung)
	combat.shot.connect(_shot)
	Net.player_ready.connect(func(peer: int) -> void:
		for i: int in shops:
			Net.calls.send(&"cases", _word_of(shops[i], -1), peer))
	holdup.players.left.connect(func(peer: int) -> void: _work.erase(peer))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"cases", &"cases_me"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# ---------------------------------------------------------------------------------------------------------- what is in them
static func of(p: Vault.Place) -> Array:
	return p.room.row.get("cases", [])


## The trays of case k: [[name, $, look, color, model], ...]. The same everywhere until they are new again.
func goods(p: Vault.Place, k: int) -> Array:
	var list: Array = (table().goods as Dictionary).get(p.kind, table().goods.pawn)
	var sum := 0.0
	for g: Array in list:
		sum += float(g[0])
	var n := (shops[p.i] as Shop).n if shops.has(p.i) else 0
	var out: Array = []
	for j in int(table().each):
		var h := absi(hash(["case", p.id, n, k, j]))
		var roll := float(h % 1000) / 1000.0 * sum
		for g: Array in list:
			roll -= float(g[0])
			if roll <= 0.0:
				var worth := roundi(lerpf(float(g[2]), float(g[3]), float(h / 1000 % 1000) / 1000.0) / 10.0) * 10
				out.append([String(g[1]), worth, String(g[4]), g[5], g[6] if g.size() > 6 else []])
				break
	return out


func broken(p: Vault.Place, k: int) -> bool:
	return shops.has(p.i) and int((shops[p.i] as Shop).gone.get(k, 0)) & GLASS != 0


## Bits: the trays that lie in there right now. At night a jeweler's best ones don't.
func left(p: Vault.Place, k: int) -> int:
	var out := (1 << int(table().each)) - 1
	if shops.has(p.i):
		out &= ~int((shops[p.i] as Shop).gone.get(k, 0))
	return out & ~_away(p, k) if p.kind == "jeweler" and not vault.is_open(p) else out


func _away(p: Vault.Place, k: int) -> int:
	var out := 0
	var list := goods(p, k)
	for j in list.size():
		out |= int(int(list[j][1]) >= int(table().away)) << j
	return out


## What of it is in the safe now: [[name, $, case, tray], ...].
func in_safe(p: Vault.Place) -> Array:
	var out: Array = []
	if p.kind != "jeweler" or vault.is_open(p):
		return out
	for k in of(p).size():
		var bits := _away(p, k) & ~(int((shops[p.i] as Shop).gone.get(k, 0)) if shops.has(p.i) else 0)
		var list := goods(p, k)
		for j in list.size():
			if bits & (1 << j):
				out.append([list[j][0], list[j][1], k, j])
	return out


## Host: as much of that as they can carry. How many trays.
func empty_safe(peer: int, p: Vault.Place, b: Body) -> int:
	var n := 0
	var list := in_safe(p)
	list.sort_custom(func(a: Array, c: Array) -> bool: return int(a[1]) > int(c[1]))
	for g: Array in list:
		if vault.burglary == null or vault.burglary._swag(peer).size() >= vault.burglary._room_for(b):
			break
		var s := _shop(p)
		s.gone[int(g[2])] = int(s.gone.get(int(g[2]), 0)) | 1 << int(g[3])
		vault.burglary._swag(peer).append([g[0], g[1]])
		n += 1
	if n > 0:
		vault.burglary._tell_swag(peer)
		_keep(_shop(p))
		_say(_shop(p), -1)
	return n


func _shop(p: Vault.Place) -> Shop:
	if not shops.has(p.i):
		var s := Shop.new()
		s.p = p
		s.at = Clock.game_s
		shops[p.i] = s
	return shops[p.i]


# --------------------------------------------------------------------------------------------------- by hand: Body asks here
## The middle of its glass, world.
static func where(p: Vault.Place, k: int) -> Vector3:
	var c: Array = of(p)[k]
	return p.room.spot([c[0], c[1], c[2]])


## m from somebody's chest to the closest edge of it, INF: not in front of them.
static func off(p: Vault.Place, k: int, b: Body) -> float:
	var c: Array = of(p)[k]
	var turn := Basis(Vector3.UP, p.room.yaw + float(c[3]))
	var l := turn.inverse() * (b.at() - where(p, k))
	if absf(l.y) > 1.9:
		return INF
	var near_ := Vector3(clampf(l.x, -float(c[4]) * 0.5, float(c[4]) * 0.5), 0.0, clampf(l.z, -float(c[6]) * 0.5, float(c[6]) * 0.5))
	var to := turn * (near_ - Vector3(l.x, 0, l.z))
	var look := Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw))
	return to.length() if to.length() < 0.25 or to.normalized().dot(look) > 0.45 else INF


func _closest(b: Body, p: Vault.Place, far: float, wants: Callable) -> int:
	var best := -1
	var least := far
	for k in of(p).size():
		if wants.call(k):
			var d := off(p, k, b)
			if d < least:
				least = d
				best = k
	return best


## FIRST + a case, 0 = none. Nobody is asked to smash glass with empty hands in front of the clerk.
func near(b: Body, p: Vault.Place) -> int:
	if of(p).is_empty() or not p.room.holds(b.at()):
		return 0
	var k := _closest(b, p, 0.75, func(c: int) -> bool: return broken(p, c) and left(p, c) != 0)
	if k < 0 and (not vault.is_open(p) or b.arms.cur != Arms.Slot.FISTS or holdup.stores[p.i].phase != Holdup.P.QUIET):
		k = _closest(b, p, 0.75, func(c: int) -> bool: return not broken(p, c) and left(p, c) != 0)
	return FIRST + k if k >= 0 else 0


func word(b: Body, p: Vault.Place, k: int) -> String:
	if b == holdup.players.mine() and String(me[0]) != "":
		return "%s %d%%" % [me[0], roundi(float(me[1]) * 100.0)]
	return "EMPTY THE CASE" if broken(p, k) else "SMASH THE GLASS"


func use(peer: int, b: Body, p: Vault.Place, k: int) -> void:
	if k < 0 or k >= of(p).size() or _work.has(peer) or left(p, k) == 0:
		return
	_work[peer] = [p, k, 0.0, b.at(), not broken(p, k)]
	if not broken(p, k):
		combat.swat(Players.id_of(peer), b, peer)


# ----------------------------------------------------------------------------------------------------------- how it breaks
func _swung(peer: int, s: Arms.Shot, _seen: float) -> void:
	var b: Body = holdup.players.bodies.get(peer)
	if not s.melee or b == null:
		return
	for i in holdup.active:
		var p := vault.all[i]
		if p.room.holds(b.at()):
			var k := _closest(b, p, REACH - 0.35, func(c: int) -> bool: return not broken(p, c))
			if k >= 0:
				_blow(peer, b, p, k)


func _blow(peer: int, b: Body, p: Vault.Place, k: int) -> void:
	var bare := b.arms.cur == Arms.Slot.FISTS
	var s := _shop(p)
	s.cracks[k] = int(s.cracks.get(k, 0)) + (1 if bare else int(table().hits[0]))
	if int(s.cracks[k]) < int(table().hits[0]):
		combat.struck.emit(where(p, k), Vector3.UP, "glass", "blow", null)
		return
	if bare:
		combat.strike(Players.id_of(peer), Combat.Targets.Zone.ARM_R, where(p, k), float(table().cut), Players.id_of(peer))
	_smash(p, k, peer)


## A bullet that goes through it.
func _shot(id: int, _gun: String, from: Vector3, rays: PackedVector3Array, _mine: bool) -> void:
	for i in holdup.active:
		var p := vault.all[i]
		if of(p).is_empty() or p.room.off(from) > 30.0:
			continue
		for k in of(p).size():
			if broken(p, k):
				continue
			var c: Array = of(p)[k]
			var at := where(p, k)
			var turn := Basis(Vector3.UP, p.room.yaw + float(c[3])).inverse()
			var box := AABB(Vector3(float(c[4]), float(c[5]), float(c[6])) * -0.5, Vector3(float(c[4]), float(c[5]), float(c[6])))
			for r in rays:
				var hit: Variant = box.intersects_segment(turn * (from - at), turn * (from + r.normalized() * 40.0 - at))
				if hit == null:
					continue
				var there: Vector3 = at + turn.inverse() * (hit as Vector3)
				var wall := combat._wall(from, there)
				if wall.is_empty() or (wall.at as Vector3).distance_to(there) < 0.25:
					_smash(p, k, Players.peer_of(id) if not Players.is_city(id) else 0)
					break


## Host. peer: whose doing it was, 0 = nobody's we care about.
func _smash(p: Vault.Place, k: int, peer: int) -> void:
	var s := _shop(p)
	if s.gone.is_empty():
		s.at = Clock.game_s
	s.gone[k] = int(s.gone.get(k, 0)) | GLASS
	s.cracks.erase(k)
	_keep(s)
	vault.leave(p, "cases")
	_say(s, k)
	broke.emit(p.i, k)
	Events.post(&"case_smashed", [p.id, k, Players.id_of(peer) if peer != 0 else 0])
	if vault.is_open(p):
		if peer != 0:
			holdup.raid(p.i, peer)
			if s.call < 0.0 and not p.cut and bool(p.row.guard):
				s.call = float(table().sensor)
		return
	if peer != 0:
		holdup.minds.deed("burglary", Players.id_of(peer), where(p, k))
	if vault.burglary != null:
		vault.burglary.jolt(p.room)


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 1:
		return
	var t0 := Cost.begin()
	for peer: int in _work.keys():
		_go_on(peer)
	for i: int in shops.keys():
		var s: Shop = shops[i]
		if s.call >= 0.0:
			s.call -= DT
			if s.call < 0.0 and vault.police != null and not holdup.stores[i].button:
				holdup.stores[i].button = true
				vault.police.alarm("robbery", s.p.room.at)
		if Clock.game_s - s.at > float(table().mend) * DAY and not s.gone.is_empty() and Clock.tick_count % 90 == 1:
			s.gone = {}
			s.cracks = {}
			s.n += 1
			_keep(s)
			_say(s, -1)
	Cost.end(&"cases", t0)


func _go_on(peer: int) -> void:
	var w: Array = _work[peer]
	var b: Body = holdup.players.bodies.get(peer)
	var p: Vault.Place = w[0]
	var k := int(w[1])
	if b == null or b.health <= 0.0 or b.mode != Body.Mode.GROUND or b.stun > 0.0 or b.at().distance_to(w[3]) > 0.7 or left(p, k) == 0:
		_stop(peer)
		return
	w[2] = float(w[2]) + DT
	if bool(w[4]):
		if broken(p, k):
			w[4] = false
			w[2] = 0.0
		elif float(w[2]) >= float(table().swing):
			w[2] = 0.0
			_blow(peer, b, p, k)
			if not broken(p, k):
				combat.swat(Players.id_of(peer), b, peer)
		return
	var n := int(table().each)
	var has := left(p, k)
	var none := range(n).filter(func(j: int) -> bool: return has & (1 << j) == 0).size()
	if float(w[2]) >= float(table().grab):
		w[2] = 0.0
		none += 1
		if vault.burglary == null or vault.burglary._swag(peer).size() >= vault.burglary._room_for(b):
			vault.note(peer, "YOU CAN'T CARRY ANY MORE" if b.slung != 0 or b.holds != 0 else "POCKETS FULL. BRING A BAG")
			_stop(peer)
			return
		for j in n:
			if has & (1 << j):
				_take(peer, b, p, k, j)
				break
		if left(p, k) == 0:
			_stop(peer)
			return
	Net.calls.send(&"cases_me", ["EMPTYING THE CASE", (none + float(w[2]) / float(table().grab)) / n], peer)


func _take(peer: int, b: Body, p: Vault.Place, k: int, j: int) -> void:
	var s := _shop(p)
	var g: Array = goods(p, k)[j]
	s.gone[k] = int(s.gone.get(k, 0)) | 1 << j
	_keep(s)
	vault.burglary._swag(peer).append([g[0], g[1]])
	vault.burglary._tell_swag(peer)
	if vault.is_open(p):
		holdup.raid(p.i, peer)
	else:
		holdup.minds.deed("burglary", Players.id_of(peer), b.at())
	_say(s, -1)


func _stop(peer: int) -> void:
	_work.erase(peer)
	Net.calls.send(&"cases_me", ["", 0.0], peer)


# ------------------------------------------------------------------------------------------------------- kept, and the network
func _keep(s: Shop) -> void:
	var gone := {}
	for k: int in s.gone:
		gone[str(k)] = s.gone[k]
	_kept[s.p.id] = {"n": s.n, "at": s.at, "gone": gone}


## just: the case whose glass goes right now, -1 = none.
func _word_of(s: Shop, just: int) -> Array:
	var out := PackedInt32Array()
	for k: int in s.gone:
		out.append_array([k, s.gone[k]])
	return [s.p.i, s.n, out, just]


func _say(s: Shop, just: int) -> void:
	for peer: int in holdup.players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"cases", _word_of(s, just), peer)


func _told(_from: int, x: Array) -> void:
	if Net.is_host() or int(x[0]) >= vault.all.size():
		return
	var s := _shop(vault.all[int(x[0])])
	s.n = int(x[1])
	s.gone = {}
	var list: PackedInt32Array = x[2]
	for i in range(0, list.size(), 2):
		s.gone[list[i]] = list[i + 1]
	if int(x[3]) >= 0:
		broke.emit(int(x[0]), int(x[3]))
