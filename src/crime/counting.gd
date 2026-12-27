extends Node
## The counting room on the top floor of some bars, while the bar is open: the money of the night on a table, more of it every hour, and
## somebody hired for the evening who stands inside the door and minds it.
##
##   past them: wait until they go and look down the stairs (every now and then, or because of a bang), pay them to get some air,
##   a gun in their face, or fists. Whoever they find in there is told once, and then thrown out
##   nobody calls the police about that money. Whoever minds it looks for the thief alone
##
## Where they stand is `watch` in the plan of the room (src/interiors/suite.gd). Host only, but for `money`: what lies there comes to
## everybody who is near. docs/systems/store_security.md

const Vault := preload("res://src/crime/store_security.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Residents := preload("res://src/pop/residents.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const TABLE := "res://data/crime/counting.json"
const KIND := "count"              # what loot.json calls the table
const EVERY := 15
const STEP := 0.5                  # s between two looks
const HOUR := 3600.0
const DAY := 86400.0
enum P { POST, STAIRS }

## One evening over one bar.
class Watch:
	var p: Vault.Place
	var l: Life                    # null: nobody, or not any more
	var night := -1
	var over := false              # nobody else comes tonight
	var came := false
	var at := P.POST
	var t := 0.0                   # s they have been there
	var next := 45.0               # s until they go and look
	var look := 11.0               # s they stay at the stairs
	var paid := 0.0                # s they are still paid for
	var alert := 0.0               # s they are still on their toes
	var shy := 0.0                 # s until the next bang gets them there
	var knew := 0                  # $ there were the last time they looked
	var warned: Dictionary = {}    # peer -> s since the first word
	var foes: Dictionary = {}      # peer -> true: no more words

static var _t: Dictionary = {}

var vault: Vault
var watches: Dictionary = {}       # number in vault.all -> Watch
var full: Dictionary = {}          # every machine: the same number -> $ on the table, while they are open
var count := {"rounds": 0, "bangs": 0, "paid": 0, "caught": 0, "taken": 0, "missed": 0}
var _state: Dictionary = {}        # Game.state.stores.counts: id -> [night, $ taken so far]
var _dice: RandomNumberGenerator


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func setup(p_vault: Vault) -> void:
	table()
	vault = p_vault
	vault.counting = self
	vault.residents.counting = self
	vault.holdup.minds.counting = self


func _ready() -> void:
	Net.calls.on(&"counting", _told)
	if not Net.is_host() or Game.state == null:
		return
	_state = Game.state.stores.get_or_add("counts", {})
	_dice = Game.state.rng.stream("counting")
	Net.player_ready.connect(func(peer: int) -> void:
		for i: int in full:
			Net.calls.send(&"counting", [i, full[i]], peer))
	vault.players.left.connect(func(peer: int) -> void:
		for w: Watch in watches.values():
			w.foes.erase(peer)
			w.warned.erase(peer))
	Events.shot_fired.connect(_shot)
	vault.burglary.props.broke.connect(func(_i: int, at: Vector3, _vel: Vector3) -> void: bang(at, 9.0))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"counting")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	if Events.shot_fired.is_connected(_shot):
		Events.shot_fired.disconnect(_shot)


# ------------------------------------------------------------------------------------------------------------------ the money
## Any machine: $ on the table in there, 0 = they are closed, or there is no such room.
func money(r: Rooms.Room) -> int:
	return int(full.get((vault.of_room[r] as Vault.Place).i, 0)) if vault.of_room.has(r) else 0


## [which night it is, h since they opened, h until they close], [] = closed.
func evening(p: Vault.Place) -> Array:
	var folk := vault.residents.folk
	if folk == null or not vault.is_open(p) or not folk.hours.has(p.room.door):
		return []
	var h: Vector2 = folk.hours[p.room.door]
	var past := Clock.game_s / HOUR - h.x
	var night := floori(past / 24.0)
	past -= night * 24.0
	return [night, past, h.y - h.x - past] if past < h.y - h.x + 0.5 else []


## Host: what there is by now.
func pile(p: Vault.Place) -> int:
	var e := evening(p)
	if e.is_empty():
		return 0
	var k := clampi(p.tier, 0, 2)
	var got: Array = _state.get(p.id, [-1, 0])
	return maxi(int(float(table().base[k]) + float(table().rate[k]) * float(e[1])) - (int(got[1]) if int(got[0]) == int(e[0]) else 0), 0)


## Host, src/interiors/burglary.gd: somebody has their hands on it. What doesn't fit stays.
func take(peer: int, r: Rooms.Room) -> void:
	var p: Vault.Place = vault.of_room[r]
	var sum := mini(pile(p), Wallet.room(peer))
	if sum <= 0:
		vault.note(peer, "POCKETS FULL. BRING A BAG")
		return
	var night := int(evening(p)[0])
	var got: Array = _state.get(p.id, [-1, 0])
	_state[p.id] = [night, sum + (int(got[1]) if int(got[0]) == night else 0)]
	Wallet.change(peer, sum, &"burglary")
	vault.note(peer, "$%d OFF THE TABLE" % sum)
	count.taken += 1
	_say(p)


## Everybody who is near hears of it when it is another sum: whole fifties, or nothing.
func _say(p: Vault.Place) -> void:
	var sum := pile(p) if p.room.ready and not _table_of(p.room).is_empty() else 0
	sum = sum / 50 * 50 if sum >= 50 else 0
	if int(full.get(p.i, 0)) != sum:
		Net.calls.send(&"counting", [p.i, sum])


func _told(_from: int, x: Array) -> void:
	if int(x[1]) > 0:
		full[int(x[0])] = int(x[1])
	else:
		full.erase(int(x[0]))


static func _table_of(r: Rooms.Room) -> Array:
	for l: Array in r.row.get("loot", []):
		if l[3] == KIND:
			return l
	return []


# ---------------------------------------------------------------------------------------------------------------- where they stand
## Host: the evening that person is hired for, null = none.
func of(l: Life) -> Watch:
	for w: Watch in watches.values():
		if w.l == l and not w.over:
			return w
	return null


## src/pop/residents.gd: a place in that room as in `staff`: inside the door, or at the head of the stairs with their eyes on them.
func place(l: Life) -> Dictionary:
	var w := of(l)
	if w == null or not w.p.room.row.has("watch"):
		return {}
	var post: Dictionary = w.p.room.row.watch
	if w.at == P.POST:
		return post
	var way: Array = post.way
	var k := int(post.head)
	var at := _p3(way[k])
	var down := _p3(way[k - 1])
	return {"at": [at.x, at.y, at.z], "face": atan2(at.x - down.x, at.z - down.z), "way": way.slice(0, k)}


static func _p3(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2]) if p.size() > 2 else Vector3(p[0], 0.0, p[1])


## In the room with the money, or so close to it.
func near_money(r: Rooms.Room, at: Vector3) -> bool:
	if not r.row.has("watch"):
		return false
	var p := r.spot_of(at)
	var post: Dictionary = r.row.watch
	if absf(p.y - float(post.at[1])) > 1.0:
		return false
	for m: Dictionary in r.row.get("more", []):
		for q: Array in m.get("rooms", []):
			if q[0] == KIND and p.x > float(q[1][0]) and p.x < float(q[1][1]) and p.z < float(q[1][2]) and p.z > float(q[1][3]) and float(post.at[0]) > float(q[1][0]) and float(post.at[0]) < float(q[1][1]):
				return true
	return false


# ---------------------------------------------------------------------------------------------------------------- the host
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 9:
		return
	var t0 := Cost.begin()
	for i in vault.holdup.active:
		var p := vault.all[i]
		if not p.room.ready or not p.room.row.has("watch"):
			continue
		_say(p)
		var e := evening(p)
		var w: Watch = watches.get(i)
		if w != null and (e.is_empty() or w.night != int(e[0])):
			if w.l != null and not w.over:
				_end(w)
			watches.erase(i)
			w = null
		if e.is_empty():
			continue
		if w == null:
			w = Watch.new()
			w.p = p
			w.night = int(e[0])
			w.next = _dice.randf_range(float(table().round[0]), float(table().round[1]))
			watches[i] = w
		if w.over:
			continue
		if w.l == null:
			_call(w, float(e[2]))
		else:
			_work(w)
	for i: int in full.keys():
		if not vault.all[i].room.ready:
			full.erase(i)
	Cost.end(&"counting", t0)


## Whoever has the nerve and nothing else to do tonight. Nobody sees them come unless they are in the house already.
func _call(w: Watch, left: float) -> void:
	if left < 0.3:
		w.over = true
		return
	var r := w.p.room
	var res := vault.residents
	var unseen := not vault.players.bodies.values().any(func(b: Body) -> bool: return r.holds(b.at()))
	var all: Array = []
	for l: Life in res.lives:
		if l.one.work < 0 and l.one.age >= int(table().age[0]) and l.one.age <= int(table().age[1]) and float(l.one.traits.brave) >= float(table().brave) and l.mode in [Residents.M.IN, Residents.M.WALK] and l.away == "" and l.booked.is_empty() \
				and l.one.home != r.door and not l.plan.is_empty() and l.plan[l.k].act != Days.Act.VIGIL and (not unseen or res.unwatched(l)):
			all.append([hash([l.one.slot, r.door, w.night]), l])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in mini(all.size(), 8):
		w.l = all[k][1]
		if res.mind(w.l, r.door, Clock.game_s + left * HOUR, unseen):
			w.knew = pile(w.p)
			return
	w.l = null


## Is that one upstairs, on their feet and able to do their job?
func _able(w: Watch) -> bool:
	var l := w.l
	return l.mode == Residents.M.OUT and not l.fled and l.scared <= 0.0 and l.gesture != Residents.HANDS and not l.nook.is_empty() and int(l.nook[0]) == w.p.room.door


func _work(w: Watch) -> void:
	var l := w.l
	if l.mode == Residents.M.BODY:     # in a fight, or on the floor
		return
	if l.mode == Residents.M.GONE or l.fled or l.scared > 0.0 or not Residents.keeps(l):
		_end(w)
		return
	if l.nook.is_empty() or int(l.nook[0]) != w.p.room.door:
		return                         # on their way from home
	w.came = true
	w.alert = maxf(w.alert - STEP, 0.0)
	w.shy = maxf(w.shy - STEP, 0.0)
	w.paid = maxf(w.paid - STEP, 0.0)
	_opens(w)
	if l.gesture == Residents.HANDS or l.held > 0.0 and w.foes.is_empty():
		_eyes(w)
		return
	_eyes(w)
	if not _able(w) or l.prowl != 0:
		return
	w.t += STEP
	if w.at == P.POST:
		if w.t <= STEP:
			_counts(w)
		else:
			w.knew = pile(w.p)
		if w.t >= (float(table().quick) if w.alert > 0.0 else w.next):
			count.rounds += 1
			_go(w, P.STAIRS, float(table().look) if w.alert <= 0.0 else 4.0)
	elif w.t >= w.look and w.paid <= 0.0:
		w.next = _dice.randf_range(float(table().round[0]), float(table().round[1]))
		_go(w, P.POST, 0.0)


## Back at the table: is it all there?
func _counts(w: Watch) -> void:
	var now := pile(w.p)
	if now >= w.knew - int(table().keep):
		return
	count.missed += 1
	w.alert = float(table().alert)
	_line(w.l, "count_gone")
	for peer: int in vault.players.bodies:        # whoever is still up here did it, as far as they are concerned
		if w.p.room.behind((vault.players.bodies[peer] as Body).at()) and (vault.players.bodies[peer] as Body).at().y > w.l.at.y - 1.5:
			w.foes[peer] = true


func _go(w: Watch, to: P, look: float) -> void:
	var post: Dictionary = w.p.room.row.watch
	var way: Array = (post.way as Array).slice(int(post.head))
	way.append(post.at)
	if to == P.STAIRS:
		way.reverse()
	var pts := PackedVector3Array(way.map(func(p: Array) -> Vector3: return w.p.room.spot(p)))
	pts[0] = w.l.at
	w.at = to
	w.t = 0.0
	w.look = look
	vault.residents.clean_on(w.l, pts)


## Doors on their way.
func _opens(w: Watch) -> void:
	if w.l.vel == Vector3.ZERO:
		return
	var doors: Node = vault.holdup.doors
	for i: int in w.p.room.doors:
		if i != w.p.room.leaf and absf(doors.list[i].goal) < 0.3 and not doors.locked(i) and doors.handle(i).distance_to(w.l.at + Vector3.UP) < 1.4:
			doors.let(i, w.l.at)


## Whoever has no business there. The first word comes from here as well: in store_security.gd it is for the rest of the house.
func _eyes(w: Watch) -> void:
	var l := w.l
	if l.gesture == Residents.HANDS or l.mode != Residents.M.OUT and l.prowl == 0 or w.paid > 0.0:
		return
	for peer: int in vault.players.bodies:
		var b: Body = vault.players.bodies[peer]
		if b.health <= 0.0 or not w.p.room.behind(b.at()) or absf(b.at().y - l.at.y) > 1.2 or vault.owned(b, w.p):
			w.warned.erase(peer)
			continue
		var inside_ := near_money(w.p.room, b.at())
		if not inside_ and not w.foes.has(peer) and vault.cards != null and vault.cards.lets_in(peer, w.p):
			continue                   # up here for a game
		if vault.holdup.minds.sees(l, b, w.warned.has(peer) or w.foes.has(peer)) <= 0.12:
			continue
		if not inside_ and not w.foes.has(peer) and not w.warned.has(peer) and vault.workwear != null and vault.workwear.lets(peer, l, w.p, STEP):
			continue
		var since := float(w.warned.get(peer, 0.0))
		w.warned[peer] = since + STEP
		if w.foes.has(peer) or since >= float(table().warn) or inside_ and vault.burglary._work.has(peer):      # their hands on it: no more words
			_caught(w, peer, b)
			return
		vault.residents.halt(l, 1.0, b.at())
		if since == 0.0:
			_line(l, "count_out" if inside_ else "staff_only")


func _caught(w: Watch, peer: int, b: Body) -> void:
	var id := Players.id_of(peer)
	count.caught += 1
	w.foes[peer] = true
	_line(w.l, "count_caught")
	vault.holdup.minds.deed_seen("trespass", w.l, peer, 0.8)
	if b.arms.armed() and vault.holdup.fight(w.l, peer, String(table().gun)):
		return
	if vault.tempers != null:
		vault.tempers.chase(w.l, id)


# ------------------------------------------------------------------------------------------------------------ past them
func _shot(s: Dictionary) -> void:
	bang(Vector3(s.x, s.y, s.z), float(table().hears))


## Something loud there: whoever hears it goes to the stairs and listens.
func bang(at: Vector3, far: float) -> void:
	for w: Watch in watches.values():
		if w.l == null or w.over or not _able(w) or w.shy > 0.0 or w.l.prowl != 0 or w.at != P.POST or near_money(w.p.room, at) or w.l.at.distance_to(at) > far:
			continue
		count.bangs += 1
		w.shy = float(table().shy)
		_line(w.l, "count_bang")
		_go(w, P.STAIRS, float(table().noise))


## src/pop/minds.gd: money for them. false: that isn't what they are here for. Not a word about it to anybody.
func bribed(l: Life, peer: int) -> bool:
	var w := of(l)
	if w == null or not _able(w) or not Residents.heavy(l):
		return false
	var x: Array = table().pay
	var cost := clampi(roundi(pile(w.p) * float(x[0]) / 10.0) * 10, int(x[1]), int(x[2]))
	if w.paid > 0.0:
		return true
	if float(l.one.traits.honest) > float(table().honest) or w.foes.has(peer) or w.alert > 0.0:
		_line(l, "bribe_no")
		return true
	if Wallet.has(peer) < cost:
		_line(l, "broke")
		return true
	Wallet.pay(peer, cost, &"bribe")
	l.one.cash += cost
	count.paid += 1
	w.warned.clear()
	w.paid = float(table().air)
	_line(l, "count_air")
	vault.residents.let_go(l)
	if w.at == P.POST:
		_go(w, P.STAIRS, w.paid)
	return true


func _line(l: Life, what: String) -> void:
	vault.holdup.minds.say(l, vault.holdup.minds.talk.line(l.one.slot, what))


func _end(w: Watch) -> void:
	w.over = true
	if w.l != null and w.l.mode != Residents.M.BODY:
		vault.residents.done(w.l)
