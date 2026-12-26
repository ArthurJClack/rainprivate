extends Node
## Room service in the evening: somebody takes a tray from the buffet, carries it up, knocks, and the door opens for them. An hour later
## what is left of it stands on the carpet outside.
##
##   whoever brings a tray is let in, whoever they are: take one off the buffet before it goes up, knock, and for a while nobody minds
##   one's own: ordered and paid for at the desk. It comes to the door, or stands before it when nobody opens
##
## Trays are props like any other (src/props/props.gd), the last of its spares. The host decides. docs/systems/inn.md

const Inn := preload("res://src/economy/inn.gd")
const Maids := preload("res://src/economy/maids.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Props := preload("res://src/props/props.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const EVERY := 15
const STEP := 0.5                  # s between two looks
const EACH := 10                   # trays of each kind there can be at once
const FULL := "dinner_tray"
const USED := "dinner_tray__used"
const HIDES := 0.35                # that much of a face covered, and nobody opens
const EAT := 15 | 11 << 4          # gestures: src/view/person.gd
const DRINK := 15 | 12 << 4
enum P { WAITS, DOOR, IN, OUT }    # whoever carries it: at the buffet, before a door, by the bed, at the door again
enum G { ASKS, LETS, EATS, LEAVES }        # whoever gets it: at the door, has let somebody in, at it, done

## One hotel's evening.
class Shift:
	var r: Rooms.Room
	var day := -1
	var l: Life                    # who carries, null: nobody yet
	var over := false
	var p := P.WAITS
	var n := 0                     # which room they are at or on their way to
	var t := 0.0                   # s at it
	var tray := -1                 # the one on the buffet
	var carries := false
	var next := 0                  # tick of the next order from somebody of the town
	var orders: Array = []         # [room, peer (0 = somebody of the town)]

## Somebody in their room with a visitor or a dinner.
class Diner:
	var l: Life
	var r: Rooms.Room
	var k := 0
	var p := G.ASKS
	var t := 0.0
	var peer := 0                  # the player who knocked, 0: whoever works here
	var opens := true
	var told := false
	var tray := -1

var inn: Inn
var vault: Vault
var props: Props
var first := 0                     # number of our first tray in props.list
var shifts: Dictionary = {}        # host: door of a hotel -> Shift
var diners: Array[Diner] = []
var _fed: Dictionary = {}          # slot -> day they had dinner
var _lets: Dictionary = {}         # peer -> [door, room, tick until which nobody minds them there]
var _dice: RandomNumberGenerator


## The rows props.gd keeps for us, after everybody else's.
static func spares() -> Array:
	var out: Array = []
	for what: String in [FULL, USED]:
		for k in EACH:
			out.append([what, 0.0, -400.0, 0.0, 0.0])
	return out


func setup(p_inn: Inn, p_props: Props) -> void:
	inn = p_inn
	vault = p_inn.vault
	props = p_props
	first = props.pool - 2 * EACH
	inn.supper = self


func _ready() -> void:
	vault.burglary.inside.went.connect(_went)
	if Net.is_host() and Game.state != null:
		_dice = Game.state.rng.stream("supper")
		Clock.tick.connect(_tick)


func _exit_tree() -> void:
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


static func numbers() -> Dictionary:
	return Inn.table().supper


## Every machine: does the kitchen send anything up, now?
static func served() -> bool:
	var h := fposmod(Clock.game_s, Inn.DAY) / Inn.HOUR
	return h >= float(numbers().from) and h < float(numbers().to)


## Host: the evening that person works, null: none.
func of(l: Life) -> Shift:
	for x: Shift in shifts.values():
		if x.l == l and not x.over:
			return x
	return null


## Host, src/pop/residents.gd: where they stand, as in `beds`.
func place(l: Life) -> Dictionary:
	var x := of(l)
	if x != null:
		return _spot(x, x.p)
	for d in diners:
		if d.l == l:
			return Maids._spot(d.r, d.k, Maids.P.BED)
	return {}


static func _spot(x: Shift, p: int) -> Dictionary:
	return x.r.row.buffet if p == P.WAITS else Maids._spot(x.r, x.n, Maids.P.FOOT if p == P.IN else Maids.P.DOOR)


func _go(x: Shift, p: P, n: int) -> void:
	var pts := PackedVector3Array()
	if x.p != P.WAITS and p != P.WAITS:
		pts = Maids._path(x.r, x.n, Maids.P.FOOT if x.p == P.IN else Maids.P.DOOR, n, Maids.P.FOOT if p == P.IN else Maids.P.DOOR)
	else:                              # by way of the front of the lobby, like whoever comes down to breakfast
		var from := _spot(x, x.p)
		x.n = n
		var to := _spot(x, p)
		var a: Array = (from.way as Array).duplicate()
		a.append(from.at)
		a.reverse()
		pts = PackedVector3Array((a + (to.way as Array) + [to.at]).map(func(q: Array) -> Vector3: return x.r.spot(q)))
	pts[0] = x.l.at
	x.p = p
	x.n = n
	x.t = 0.0
	vault.residents.clean_on(x.l, pts)
	if x.carries:
		x.l.gesture = Residents.TRAY


# ------------------------------------------------------------------------------------------------------------ the trays
func _ours(i: int, what: String = "") -> bool:
	return i >= first and i < first + 2 * EACH and (what == "" or props.list[i][0] == what)


## Host: one that is nowhere, else the one nobody is close to. -1: none.
func _spare(what: String) -> int:
	var best := -1
	var far := 40.0
	for i in range(first + (EACH if what == USED else 0), first + (2 * EACH if what == USED else EACH)):
		if not props.moved.has(i):
			return i
		if _held(i):
			continue
		var d := 1e9
		for b: Body in vault.players.bodies.values():
			d = minf(d, b.at().distance_to(props.place(i).origin))
		if d > far:
			far = d
			best = i
	if best >= 0:
		props.take_away(best)
	return best


func _held(i: int) -> bool:
	return vault.players.bodies.values().any(func(b: Body) -> bool: return b.holds == i + 1 or b.slung == i + 1)


func _lay(what: String, at: Vector3, yaw: float) -> int:
	var i := _spare(what)
	if i >= 0:
		props.lay(i, at, yaw)
	return i


## Beside a door, on the carpet.
func _outside(r: Rooms.Room, k: int, what: String) -> void:
	var by := Maids.beside(r, k)
	var at := r.spot([by.x, by.y + 0.03, by.z + 0.12])
	for i in range(first, first + 2 * EACH):       # the last one is still there: only one stands beside a door
		if props.moved.has(i) and not _held(i) and props.place(i).origin.distance_to(at) < 0.5:
			props.take_away(i)
	_lay(what, at, r.yaw + 0.15 * sin(k * 7.0))


## Every machine: a tray with dinner on it in that room, -1 = none. b: within their reach, null: anywhere in there.
func dish(b: Body, r: Rooms.Room, k: int) -> int:
	for i in range(first, first + EACH):
		if props.broken(i) or _held(i):
			continue
		var at := props.place(i).origin
		if Inn.room_at(r, at) == k and (b == null or b.at().distance_to(at) < 1.9):
			return i
	return -1


# ------------------------------------------------------------------------------------------------------------ the host
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 14:
		return
	var t0 := Cost.begin()
	for r: Rooms.Room in vault.burglary.inside.live:
		if Inn.rooms(r).is_empty() or not r.row.has("buffet") or not vault.of_room.has(r):
			continue
		var x: Shift = shifts.get(r.door)
		if x == null or x.day != Clock.day():
			if x != null:
				_end(x)
			x = Shift.new()
			x.day = Clock.day()
			shifts[r.door] = x
		x.r = r
		if x.l == null and not x.over:
			_call(x)
		if x.l != null and not x.over:
			_work(x)
	for d: Diner in diners.duplicate():
		_dine(d)
	Cost.end(&"supper", t0)


## Whoever carries it tonight.
func _call(x: Shift) -> void:
	if not served() or not vault.is_open(vault.of_room[x.r]):
		return
	var unseen: bool = inn.maids.nobody_in(x.r)
	var till := x.day * Inn.DAY + (float(numbers().to) + 0.4) * Inn.HOUR
	var all: Array = inn.maids.hands(x.r, x.day + 1000, unseen)
	for k in mini(all.size(), 8):
		x.l = all[k]
		if vault.residents.wait_on(x.l, x.r.door, till, unseen):
			x.next = Clock.tick_count + 6 * Clock.TICK_HZ
			if unseen and fposmod(Clock.game_s, Inn.DAY) / Inn.HOUR > float(numbers().from) + 0.8:      # some have eaten already
				for n in Inn.rooms(x.r).size():
					if inn.taken(x.r, n) and _dice.randf() < 0.4:
						_outside(x.r, n, USED)
			return
	x.l = null


func _work(x: Shift) -> void:
	var l := x.l
	if l.mode in [Residents.M.BODY, Residents.M.GONE] or l.scared > 0.0 or l.fled or not Residents.keeps(l) or l.gesture == Residents.HANDS:
		if x.carries:
			x.carries = false
			_lay(FULL, l.at + Vector3(0, 0.8, 0) + Vector3(-sin(l.yaw), 0, -cos(l.yaw)) * 0.4, l.yaw)
		if l.gesture != Residents.HANDS:
			_end(x)
		return
	if l.nook.is_empty() or int(l.nook[0]) != x.r.door or int(l.nook[1]) != Residents.PORTER:
		return                         # on their way from home
	if x.carries:
		l.gesture = Residents.TRAY
	if l.mode != Residents.M.OUT or l.held > 0.0 or vault.minds.busy.has(l):
		return
	x.t += STEP
	var doors: Node = vault.holdup.doors
	var leaf := Inn.leaf(x.r, x.n)
	match x.p:
		P.WAITS:
			_waits(x)
		P.DOOR:
			var d := _diner(x.r, x.n)
			var peer := int(x.orders[0][1]) if not x.orders.is_empty() else 0
			if x.t <= STEP:
				_line(l, "supper_knock")
				if peer == 0 and d == null:
					d = _ask(x.r, x.n, 0)
			elif absf(doors.list[leaf].goal) > 0.3 and (peer != 0 or d != null and d.p == G.LETS) and x.t >= 1.5:
				_go(x, P.IN, x.n)
			elif x.t >= float(numbers().opens) or peer == 0 and d == null and x.t >= 3.0:
				_line(l, "supper_left")
				_put_down(x, Vector3.INF)
				_go(x, P.WAITS, x.n)
		P.IN:
			doors.list[leaf].since = 0.0
			if x.t >= 1.0:
				var bed: Array = x.r.row.beds[int(Inn.rooms(x.r)[x.n].bed)].at
				var on := x.r.spot([bed[0], float(bed[1]) + 0.66, bed[2]])
				_put_down(x, on + (x.r.spot(Maids._way(x.r, x.n)[-1]) - on) * Vector3(1, 0, 1) * 0.22)      # nearer to the side they stand at
				_line(l, "supper_enjoy")
				_go(x, P.OUT, x.n)
		P.OUT:
			if absf(doors.list[leaf].goal) > 0.3:
				doors.use(leaf, l.at)
			_go(x, P.WAITS, x.n)


## By the buffet: a tray comes out of the kitchen, stands there for a moment, and goes up.
func _waits(x: Shift) -> void:
	if x.orders.is_empty():
		if x.tray < 0 and served() and Clock.tick_count >= x.next:
			x.next = Clock.tick_count + int(_dice.randf_range(0.7, 1.4) * float(numbers().every) * Clock.TICK_HZ)
			var k := _hungry(x.r)
			if k >= 0:
				x.orders.append([k, 0])
				x.t = 0.0
		return
	if x.tray < 0:
		if x.t >= 2.0:
			x.tray = _lay(FULL, x.r.spot(x.r.row.buffet.tray), x.r.yaw_of(x.r.row.buffet))
			x.t = 0.0
		return
	var there: bool = props.moved.has(x.tray) and not _held(x.tray) and props.place(x.tray).origin.distance_to(x.r.spot(x.r.row.buffet.tray)) < 0.5
	if not there:
		_line(x.l, "supper_gone")
		x.tray = -1
		x.t = -8.0
		if int(x.orders[0][1]) == 0:
			x.orders.pop_front()
	elif x.t >= float(numbers().waits):
		props.take_away(x.tray)
		x.tray = -1
		x.carries = true
		_go(x, P.DOOR, int(x.orders[0][0]))


## at: where in the room, INF: outside the door.
func _put_down(x: Shift, at: Vector3) -> void:
	x.carries = false
	x.l.gesture = 0
	x.orders.pop_front()
	if at == Vector3.INF:
		_outside(x.r, x.n, FULL)
	else:
		_lay(FULL, at, x.r.yaw_of(Maids._spot(x.r, x.n, Maids.P.FOOT)))


## A room whose guest is in and hasn't eaten, -1 = none.
func _hungry(r: Rooms.Room) -> int:
	var all := range(Inn.rooms(r).size()).filter(func(k: int) -> bool:
		var l := _guest(r, k)
		return l != null and int(_fed.get(l.one.slot, -1)) != Clock.day())
	return all[_dice.randi() % all.size()] if not all.is_empty() else -1


## Whoever of the town has that room and is in it, awake. null: nobody would open.
func _guest(r: Rooms.Room, k: int) -> Life:
	if inn._renter(r, k) != "" or _diner(r, k) != null:
		return null
	for l: Life in vault.residents.lives:
		if l.one.home == r.door and l.mode == Residents.M.IN and l.booked.is_empty() and not l.plan.is_empty() and l.plan[l.k].act == Days.Act.HOME and inn.room_of(l) == k:
			return l
	return null


func _diner(r: Rooms.Room, k: int) -> Diner:
	for d in diners:
		if d.r == r and d.k == k:
			return d
	return null


## A knock at their door. null: nobody is in.
func _ask(r: Rooms.Room, k: int, peer: int) -> Diner:
	var l := _guest(r, k)
	if l == null:
		return null
	var d := Diner.new()
	d.l = l
	d.r = r
	d.k = k
	d.peer = peer
	diners.append(d)
	if not vault.residents.come_down(l, r.door, Clock.game_s + 7200.0):
		diners.erase(d)
		return null
	return d


func _dine(d: Diner) -> void:
	var l := d.l
	if l.mode in [Residents.M.BODY, Residents.M.GONE] or l.scared > 0.0 or l.fled or not Residents.keeps(l) or l.nook.is_empty() or int(l.nook[1]) != Residents.GUEST:
		diners.erase(d)
		_lets.erase(d.peer)
		if l.mode != Residents.M.BODY and l.mode != Residents.M.GONE:
			vault.residents.done(l)
		return
	if l.mode != Residents.M.OUT or l.held > 0.0 or vault.minds.busy.has(l) or l.gesture == Residents.HANDS:
		return
	d.t += STEP
	var doors: Node = vault.holdup.doors
	var leaf := Inn.leaf(d.r, d.k)
	var watched := _watched(d.r, d.k)
	match d.p:
		G.ASKS:
			if d.t >= 1.5 and d.opens:
				_line(l, "supper_yes" if d.peer == 0 else "supper_in")
				doors.let(leaf, d.r.spot(Maids._spot(d.r, d.k, Maids.P.DOOR).at))
				_let(d, float(numbers().lets))
				_turn(d, G.LETS)
			elif d.t >= 4.0:
				_turn(d, G.LEAVES)
		G.LETS:
			var i := dish(null, d.r, d.k)
			if i >= 0:
				d.tray = i
				_fed[l.one.slot] = Clock.day()
				if d.peer != 0:
					_line(l, "supper_thanks")
					var tip: Array = numbers().tip
					Wallet.change(d.peer, _dice.randi_range(int(tip[0]), int(tip[1])), &"tip")
					_let(d, 9.0)
				_turn(d, G.EATS)
			elif d.t >= float(numbers().lets) + (20.0 if d.peer == 0 else 0.0):
				_turn(d, G.LEAVES)
		G.EATS:
			l.gesture = 0 if d.t < 5.0 else (DRINK if fmod(d.t, 16.0) > 11.0 else EAT)
			_goodnight(d, watched)
			if d.t >= float(numbers().eats):
				l.gesture = 0
				_turn(d, G.LEAVES)
		G.LEAVES:
			_goodnight(d, watched)
			if not watched and absf(doors.list[leaf].goal) < 0.3:
				diners.erase(d)
				vault.residents.gone_up(l)
				if d.tray >= 0 and dish(null, d.r, d.k) == d.tray:
					props.take_away(d.tray)
					_outside(d.r, d.k, USED)


## Out, and the door shut behind them.
func _goodnight(d: Diner, watched: bool) -> void:
	var doors: Node = vault.holdup.doors
	var leaf := Inn.leaf(d.r, d.k)
	if watched:
		if d.peer != 0 and not d.told and _lets.has(d.peer) and Clock.tick_count > int(_lets[d.peer][2]) - 3 * Clock.TICK_HZ:
			d.told = true
			_line(d.l, "supper_out")
	elif d.t >= 4.0 and absf(doors.list[leaf].goal) > 0.3:
		doors.use(leaf, d.l.at)


func _turn(d: Diner, p: G) -> void:
	d.p = p
	d.t = 0.0


func _let(d: Diner, s: float) -> void:
	if d.peer != 0:
		_lets[d.peer] = [d.r.door, d.k, Clock.tick_count + int(s * Clock.TICK_HZ)]


func _watched(r: Rooms.Room, k: int) -> bool:
	return vault.players.bodies.values().any(func(b: Body) -> bool: return Inn.room_at(r, b.at()) == k)


func _line(l: Life, what: String) -> void:
	vault.minds.say(l, vault.minds.talk.line(l.one.slot, what))


func _end(x: Shift) -> void:
	x.over = true
	if x.tray >= 0 and props.moved.has(x.tray) and not _held(x.tray):
		props.take_away(x.tray)
	x.tray = -1
	if x.l != null and x.l.mode != Residents.M.BODY:
		vault.residents.done(x.l)


## Nobody is there any more: whoever comes back finds a new evening.
func _went(r: Rooms.Room) -> void:
	if not Net.is_host() or _dice == null:
		return
	if shifts.has(r.door):
		_end(shifts[r.door])
		shifts.erase(r.door)
	for d: Diner in diners.duplicate():
		if d.r == r:
			diners.erase(d)
			vault.residents.done(d.l)
	for i in range(first, first + 2 * EACH):
		if props.moved.has(i) and not _held(i) and r.holds(props.place(i).origin):
			props.take_away(i)


# ------------------------------------------------------------------------------------------------------------ players
## Every machine: has that player a dinner in their hands?
func brings(b: Body) -> bool:
	return b.holds != 0 and _ours(b.holds - 1, FULL)


## The room whose door they stand before in the corridor, -1 = none.
func door_by(b: Body, r: Rooms.Room) -> int:
	if Inn.rooms(r).is_empty() or Inn.room_at(r, b.at()) >= 0:
		return -1
	for k in Inn.rooms(r).size():
		var leaf := Inn.leaf(r, k)
		if vault.holdup.doors.locked(leaf) and Vault.Holdup._off(vault.holdup.doors.handle(leaf), b) < 1.5 and absf(b.at().y - r.at.y - float(Inn.rooms(r)[k].y)) < 1.0:
			return k
	return -1


func where(r: Rooms.Room, knock_: bool, k: int) -> Vector3:
	var b: Body = vault.players.mine()
	if knock_:
		var n := door_by(b, r) if b != null else -1
		return vault.holdup.doors.handle(Inn.leaf(r, n)) if n >= 0 else r.at
	var i := dish(b, r, k) if b != null else -1
	return props.place(i).origin + Vector3.UP * 0.12 if i >= 0 else r.at


## Does nobody mind them in that room for now?
func lets(peer: int, r: Rooms.Room, k: int) -> bool:
	var x: Array = _lets.get(peer, [])
	return not x.is_empty() and int(x[0]) == r.door and int(x[1]) == k and Clock.tick_count < int(x[2])


## Host: with a tray in their hands.
func knock(peer: int, r: Rooms.Room, k: int) -> void:
	if k < 0 or not brings(vault.players.bodies[peer]):
		return
	var d := _ask(r, k, peer)
	if d == null:
		return                         # nobody answers
	if Masks.cover(Players.id_of(peer)) > HIDES:
		d.opens = false
		_line(d.l, "supper_mask")
	elif int(_fed.get(d.l.one.slot, -1)) == Clock.day():
		d.opens = false
		_line(d.l, "supper_have")


func price(r: Rooms.Room) -> int:
	return int((numbers().price as Array)[clampi(int(r.of.get("tier", 0)), 0, 2)])


## Host: at the desk.
func order(peer: int, r: Rooms.Room) -> void:
	var x: Shift = shifts.get(r.door)
	var k := inn.own(peer, r)
	if x == null or x.over or x.l == null or k < 0 or x.orders.any(func(o: Array) -> bool: return int(o[1]) == peer):
		return
	if not Wallet.pay(peer, price(r), &"food"):
		vault.note(peer, "NOT ENOUGH CASH")
		return
	x.orders.append([k, peer])
	vault.note(peer, "ON ITS WAY UP")


## Host.
func dine(peer: int, r: Rooms.Room) -> void:
	var b: Body = vault.players.bodies[peer]
	var i := dish(b, r, inn.own(peer, r))
	if i < 0 or b.eats > Clock.tick_count:
		return
	var at := props.place(i)
	props.take_away(i)
	_lay(USED, at.origin + Vector3.UP * 0.02, at.basis.get_euler().y)
	Net.calls.send(&"inn_meal", peer)
