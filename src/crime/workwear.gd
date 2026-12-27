extends Node
## Dressed for the job: somebody in the clothes of those who work there gets past them, into back rooms, upstairs, along the corridors of a
## hotel. For a while: whoever sees them looks twice, the longer the more, and asks. A friendly word (hold T, greet) settles that once.
##
##   lets()   host: asked by everybody who would throw a stranger out (store_security.gd, counting.gd, burglary.gd), at every look
##   fools()  the same for officers who are after us, if we changed where they didn't see it (police.gd)
##   blown    by a gun, blood, a covered face, hands on what isn't theirs, or because somebody was sure. That place then knows
##   a hook   in the back room of some places hangs a set of such clothes, one every few hours
##
## Which clothes, where, how long: data/crime/workwear.json. docs/systems/identity.md

const Vault := preload("res://src/crime/store_security.gd")
const Hideouts := preload("res://src/crime/hideouts.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Residents := preload("res://src/pop/residents.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Social := preload("res://src/pop/social.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const TABLE := "res://data/crime/workwear.json"
const HOOK := 100                  # what near() says: between the machines and cases (40 on) and the hotel (110 on)
const REACH := 0.95                # m
const HIGH := 1.72                 # m over the floor, the hook
const SET := Vector3(0.56, 1.05, 0.17)      # m, what hangs on it
const COVERED := 0.5               # that much of the face hidden, and nobody believes anything
const RUNS := 4.6                  # m/s

## What one of them thinks of one player.
class Look:
	var p: Vault.Place
	var l: Life
	var doubt := 0.0               # 1 = sure
	var asked := false
	var answered := false

static var _t: Dictionary = {}

var vault: Vault
var clothes: Clothes
var social: Social
var count := {"passed": 0, "asked": 0, "blown": 0, "taken": 0}
var empty: Dictionary = {}         # every machine: number in vault.all -> true: nothing on the hook
var looks: Dictionary = {}         # host: peer -> {slot of a resident: Look}
var cops: Dictionary = {}          # host: "officer peer" -> [doubt, asked, answered, tick they last looked]
var _hooks: Dictionary = {}        # number -> [where in the room, the way it faces], [] = no room for one
var _state: Dictionary = {}        # Game.state.stores.workwear: burned {who@where@role: until}, taken {where: until}


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func setup(p_vault: Vault, p_clothes: Clothes, p_social: Social) -> void:
	table()
	vault = p_vault
	clothes = p_clothes
	social = p_social
	vault.workwear = self
	if vault.police != null:
		vault.police.workwear = self


func _ready() -> void:
	Net.calls.on(&"work_hooks", func(_from: int, x: Array) -> void:
		empty.clear()
		for i: int in x:
			empty[i] = true)
	if not Net.is_host() or Game.state == null:
		return
	_state = Game.state.stores.get_or_add("workwear", {})
	for k: String in ["burned", "taken"]:
		if not _state.has(k):
			_state[k] = {}
	Net.player_ready.connect(func(peer: int) -> void: Net.calls.send(&"work_hooks", _gone(), peer))
	vault.players.left.connect(func(peer: int) -> void:
		looks.erase(peer)
		for k: String in cops.keys():
			if k.ends_with(" %d" % peer):
				cops.erase(k))
	if social != null:
		social.answered.connect(_answered)
	_say()
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"work_hooks")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# --------------------------------------------------------------------------------------------------------------- what they look like
## How much of what counts for a role shows in these clothes. What is under a closed coat counts for nothing.
static func fits(wear: PackedByteArray, role: Dictionary) -> float:
	var sum := 0.0
	if wear.is_empty():
		return sum
	var coat := Outfit.at(wear, Outfit.OUTER)
	for slot in Outfit.SLOTS.size():
		if slot == Outfit.BASE or slot == Outfit.MID and not coat.is_empty() and not bool(coat.get("open", false)):
			continue
		sum += float((role.pieces as Dictionary).get(String(Outfit.at(wear, slot).get("id", "")), 0.0))
	return sum


## What somebody in these clothes is taken for in a place of that kind: [role, how well it fits], ["", 0] = a stranger.
static func passes_for(wear: PackedByteArray, kind: String) -> Array:
	var best := ["", 0.0]
	for name_: String in table().roles:
		var r: Dictionary = table().roles[name_]
		if bool(r.any) and not kind == "jail" or (r.kinds as Array).has(kind):
			var k := fits(wear, r)
			if k >= 0.99 and k > float(best[1]):
				best = [name_, k]
	return best


## Nobody who works there looks like that.
func _spoiled(peer: int, b: Body) -> bool:
	var id := Players.id_of(peer)
	return b.arms.armed() or b.back != "" or Clothes.soil_of(id, Clothes.BLOOD) >= Clothes.SHOWS or Clothes.soil_of(id, Clothes.DYE) >= Clothes.SHOWS \
		or Masks.cover(id) > COVERED or vault.burglary != null and vault.burglary._work.has(peer) or vault._work.has(peer) or vault._dials.has(peer)


static func _key(peer: int, p: Vault.Place, role: String) -> String:
	return "%s@%s@%s" % [Wallet.key_of(peer), p.id, role]


## Host: somebody who belongs there sees them where strangers have no business, for `dt` s more. true: one of ours, never mind.
func lets(peer: int, l: Life, p: Vault.Place, dt: float) -> bool:
	var as_ := passes_for(Clothes.wear(Players.id_of(peer)), p.kind)
	var role := String(as_[0])
	if role == "" or float((_state.burned as Dictionary).get(_key(peer, p, role), 0.0)) > Clock.game_s:
		return false
	var row: Dictionary = table().roles[role]
	var guest := not vault._staff(l, p) and (vault.inn == null or vault.inn.maids == null or vault.inn.maids.of(l) == null)
	if guest and not bool(row.guests):
		return false
	var b: Body = vault.players.bodies[peer]
	var mine: Dictionary = looks.get_or_add(peer, {})
	var k: Look = mine.get(l.one.slot)
	if k == null or k.p != p:
		k = Look.new()
		k.p = p
		k.l = l
		mine[l.one.slot] = k
		if mine.values().all(func(o: Look) -> bool: return o == k or o.p != p) and not _spoiled(peer, b):
			count.passed += 1
			vault.note(peer, "THEY TAKE YOU FOR STAFF")
		if guest and not _spoiled(peer, b):
			_line(l, "cover_guest")
	if _spoiled(peer, b):
		_blown(peer, k, role)
		return false
	var how := clampf(vault.minds.sees(l, b, true), 0.25, 1.0)
	var fast := 1.0
	if Residents.guards(l) or Residents.heavy(l):
		fast *= float(table().guard)
	var h := fposmod(Clock.game_s / 3600.0, 24.0)
	if h < float(row.hours[0]) or h >= float(row.hours[1]):
		fast *= float(table().late)
	if b.stance != Body.Stance.STAND:
		fast *= float(table().crouch)
	elif Vector2(b.velocity.x, b.velocity.z).length() > RUNS:
		fast *= float(table().runs)
	k.doubt += how * fast * dt / (float(row.s) * float(as_[1]))
	if k.doubt >= 1.0:
		_blown(peer, k, role)
		return false
	if k.doubt >= float(table().asks) and not k.asked:
		k.asked = true
		count.asked += 1
		vault.residents.halt(l, 3.0, b.at())
		_line(l, "cover_ask_" + role)
		vault.note(peer, "THEY LOOK TWICE")
	return true


## Host: steps in the next room are no riddle when it is housekeeping.
func expected(peer: int, p: Vault.Place) -> bool:
	var role := String(passes_for(Clothes.wear(Players.id_of(peer)), p.kind)[0])
	return role != "" and bool(table().roles[role].guests) and not (_state.burned as Dictionary).has(_key(peer, p, role))


func _blown(peer: int, k: Look, role: String) -> void:
	count.blown += 1
	(_state.burned as Dictionary)[_key(peer, k.p, role)] = Clock.game_s + float(table().burned)
	for slot: int in (looks[peer] as Dictionary).keys():
		if looks[peer][slot].p == k.p:
			(looks[peer] as Dictionary).erase(slot)
	vault.residents.halt(k.l, 1.5, (vault.players.bodies[peer] as Body).at())
	_line(k.l, "cover_blown")
	vault.note(peer, "THEY DON'T BUY IT")


# --------------------------------------------------------------------------------------------------------------------- officers
## What somebody looks like where they are, to somebody who doesn't work there. Out in the street and on a roof: a repair crew or nothing.
func _seems(peer: int, b: Body) -> Array:
	var r: Rooms.Room = vault.burglary.inside.at(b.at()) if vault.burglary != null else null
	return passes_for(Clothes.wear(Players.id_of(peer)), (vault.of_room[r] as Vault.Place).kind if vault.of_room.has(r) else "")


## Host: this officer has one of case c in sight, `dt` s more. true: and doesn't know it.
func fools(o: Object, c: Object, id: int, b: Body, how: float, dt: float) -> bool:
	var peer := Players.peer_of(id)
	var key := "%d %d" % [o.id, peer]
	var row: Dictionary = table().cops
	var x: Array = cops.get(key, [])
	if b.mode != Body.Mode.GROUND or Clock.tick_count * Clock.DT - float(vault.police._saw.get(id, -99.0)) < float(row.unseen):
		cops.erase(key)
		return false
	var as_ := _seems(peer, b)
	var now_: Dictionary = Clothes.says(id)
	if String(as_[0]) == "" or (c.desc as Dictionary).get("top", "") == now_.get("top", "-") and (c.desc as Dictionary).get("coat", "") == now_.get("coat", ""):
		return false                   # in what they were seen in
	if x.is_empty():
		x = [0.0, false, false, 0]
		cops[key] = x
		if not _spoiled(peer, b):
			vault.note(peer, "THEY TAKE YOU FOR STAFF")
	var fast := 1.0
	if (c.desc as Dictionary).has("face") and now_.has("face"):
		fast *= float(row.face)
	if o.body != null and (o.body as Body).at().distance_to(b.at()) < float(row.near):
		fast *= 2.0
	if b.stance != Body.Stance.STAND:
		fast *= float(table().crouch)
	elif Vector2(b.velocity.x, b.velocity.z).length() > RUNS:
		fast *= float(table().runs)
	x[0] = float(x[0]) + clampf(how, 0.15, 1.0) * fast * dt / (float(row.s) * float(as_[1]))
	x[3] = Clock.tick_count
	if _spoiled(peer, b) or float(x[0]) >= 1.0:
		cops.erase(key)
		count.blown += 1
		vault.police._say([null, o], "cover_blown")
		vault.note(peer, "THEY DON'T BUY IT")
		return false
	if float(x[0]) >= float(table().asks) and not bool(x[1]):
		x[1] = true
		vault.police._say([null, o], "cover_ask")
		vault.note(peer, "THEY LOOK TWICE")
	return true


## Host: does this officer take them for somebody else right now?
func fooled(officer: int, peer: int) -> bool:
	var x: Array = cops.get("%d %d" % [officer, peer], [])
	return not x.is_empty() and Clock.tick_count - int(x[3]) < 2 * Clock.TICK_HZ


## Host: somebody whose work is up there.
func roofer(peer: int, b: Body) -> bool:
	var h := fposmod(Clock.game_s / 3600.0, 24.0)
	return h >= float(table().roof[0]) and h < float(table().roof[1]) and String(passes_for(Clothes.wear(Players.id_of(peer)), "")[0]) == "repair" and not _spoiled(peer, b)


## A friendly word, and an answer to what they asked.
func _answered(id: int, peer: int, way: String, how: String) -> void:
	if way != "greet" or how != "greets":
		return
	if fooled(id, peer):
		var x: Array = cops["%d %d" % [id, peer]]
		if not bool(x[2]):
			x[2] = x[1]
			x[0] = minf(float(x[0]), float(table().answered)) if bool(x[1]) else float(x[0]) * 0.7
		return
	for k: Look in (looks.get(peer, {}) as Dictionary).values():
		if k.l.one.id == id and not k.answered and vault.minds.sees(k.l, vault.players.bodies[peer], true) > 0.0:
			k.answered = k.asked       # said before anybody asked it only helps a bit
			k.doubt = minf(k.doubt, float(table().answered)) if k.asked else k.doubt * 0.7
			if k.asked:
				_line(k.l, "cover_fine")
			return


func _line(l: Life, what: String) -> void:
	vault.minds.say(l, vault.minds.talk.line(l.one.slot, what))


func _tick(_dt: float) -> void:
	if Clock.tick_count % Clock.TICK_HZ != 11:
		return
	var t0 := Cost.begin()
	for peer: int in looks:
		var mine: Dictionary = looks[peer]
		var b: Body = vault.players.bodies.get(peer)
		for slot: int in mine.keys():
			var k: Look = mine[slot]
			k.doubt = maxf(k.doubt - float(table().forgets), 0.0)
			if b == null or b.health <= 0.0 or not k.p.room.holds(b.at()) and k.doubt <= 0.0:
				mine.erase(slot)
	for k: String in cops.keys():      # out of sight: next time they start from what is left of it
		if Clock.tick_count - int(cops[k][3]) > Clock.TICK_HZ:
			cops[k][0] = float(cops[k][0]) - float(table().forgets)
			if float(cops[k][0]) <= 0.0:
				cops.erase(k)
	for k: String in ["burned", "taken"]:
		for what: String in (_state[k] as Dictionary).keys():
			if float(_state[k][what]) <= Clock.game_s:
				_state[k].erase(what)
				if k == "taken":
					_say()
	Cost.end(&"workwear", t0)


# --------------------------------------------------------------------------------------------------------------------- the hook
## What hangs in the back room of a place of that kind, "" = nothing.
static func hung(kind: String) -> String:
	for name_: String in table().roles:
		if (table().roles[name_].hangs as Array).has(kind):
			return name_
	return ""


func _gone() -> Array:
	return vault.all.filter(func(p: Vault.Place) -> bool: return (_state.taken as Dictionary).has(p.id)).map(func(p: Vault.Place) -> int: return p.i)


func _say() -> void:
	Net.calls.send(&"work_hooks", _gone())


## Every machine: where the hook is: [in the room's own meters, turn], [] = none there. The room has to be built.
func hook(p: Vault.Place) -> Array:
	if not _hooks.has(p.i):
		if hung(p.kind) == "":
			_hooks[p.i] = []
		elif not p.room.ready or not p.room.row.has("back_at"):
			return []
		else:
			_hooks[p.i] = free_wall(p.room)
	return _hooks[p.i]


## A free bit of wall in the back room that one can stand in front of. Best away from its doors.
static func free_wall(r: Rooms.Room) -> Array:
	var row := r.row
	var wide := float(row.size[0]) * 0.5
	var solids: Array = row.solids
	var things: Array[AABB] = []
	for m: Array in row.get("models", []):
		if String(m[4]) == "furniture":
			var s := float(m[5]) if m.size() > 5 else 1.0
			things.append(Transform3D(Basis(Vector3.UP, float(m[3])).scaled(Vector3.ONE * s), Vector3(m[2][0], m[2][1], m[2][2])) * Kit.box("furniture", String(m[0]), int(m[1])))
	var long := float(row.size[2])
	var back := float(row.back_at)
	var walls: Array = [[Vector3(0, 0, back - 0.12), PI, wide], [Vector3(0, 0, 0.12 - long), 0.0, wide],      # [a point of its face, turn of what hangs there, half its length]
		[Vector3(0.12 - wide, 0, (back - long) * 0.5), PI * 0.5, (long + back) * 0.5], [Vector3(wide - 0.12, 0, (back - long) * 0.5), -PI * 0.5, (long + back) * 0.5]]
	if float(row.get("staffed", 0.0)) != 0.0:                 # a hotel: the room behind the desk, and its own wall
		var x := float(row.staffed)
		for face: float in [0.0, 0.06, 0.12]:
			walls.append([Vector3(x + signf(x) * face, 0, (back - long) * 0.5), signf(x) * PI * 0.5, (long + back) * 0.5])
	for door: float in [0.95, 0.3]:
		for w: Array in walls:
			var t := Transform3D(Basis(Vector3.UP, float(w[1])), w[0])
			var u := 0.4 - float(w[2])
			while u < float(w[2]) - 0.4:
				u += 0.1
				var foot := t * Vector3(u, 0, 0.6)
				if not r.behind(r.spot([foot.x, 0.05, foot.z])) or not Hideouts._stands(solids, foot):
					continue
				var hangs := t * AABB(Vector3(u - SET.x * 0.5, HIGH + 0.05 - SET.y, 0.012), SET)
				if things.any(func(o: AABB) -> bool: return o.intersects(hangs)) or solids.any(func(o: Array) -> bool: return _solid(o).intersects(hangs)):
					continue
				if [-door, -0.25, 0.25, door].all(func(d: float) -> bool: return [0.9, 1.7].all(func(y: float) -> bool: return _wall(solids, t * Vector3(u + d, y, -0.03)))):
					return [t * Vector3(u, HIGH, 0), float(w[1])]
	return []


static func _solid(s: Array) -> AABB:
	var size := Vector3(s[0][0], s[0][1], s[0][2])
	return AABB(Vector3(s[1][0], s[1][1], s[1][2]) - size * 0.5, size)


static func _wall(solids: Array, at: Vector3) -> bool:
	return solids.any(func(s: Array) -> bool: return _solid(s).has_point(at))


## Any machine: HOOK when there is something on it within reach, else 0.
func near(b: Body, p: Vault.Place) -> int:
	if empty.has(p.i) or hook(p).is_empty():
		return 0
	return HOOK if Holdup._off(where(p), b) < REACH else 0


func where(p: Vault.Place) -> Vector3:
	var h := hook(p)
	if h.is_empty():
		return p.room.at
	var at: Vector3 = h[0]
	return p.room.spot([at.x, at.y - 0.4, at.z])


func word(_p: Vault.Place) -> String:
	return "PUT THE WORK CLOTHES ON"


func use(peer: int, b: Body, p: Vault.Place) -> void:
	if near(b, p) == 0:
		return
	(_state.taken as Dictionary)[p.id] = Clock.game_s + float(table().new)
	var list: Array = []
	for g: Array in table().roles[hung(p.kind)].gives:
		var row: Dictionary = Outfit.pieces[g[0]]
		list.append([int(row.n), int(Outfit.colors[String(g[1]) if (row.colors as Array).has(g[1]) else String(row.colors[0])][0]), Outfit.PATTERNS.find(String(row.pats[0]))])
	clothes.change(peer, list)
	count.taken += 1
	_say()
	for l: Life in vault.residents.close.values():      # changing right in front of them is no way to start
		if vault._staff(l, p) and l.mode == Residents.M.OUT and vault.minds.sees(l, b) > 0.3:
			(_state.burned as Dictionary)[_key(peer, p, hung(p.kind))] = Clock.game_s + float(table().burned)
			_line(l, "cover_blown")
			vault.note(peer, "THEY DON'T BUY IT")
			return
