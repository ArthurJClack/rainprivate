extends Node
## Somebody cleans the rooms of a hotel in the morning: from door to door with a cart, a knock, the door open behind them, the bed, the
## bath, and on to the next. In their pocket is a card that opens every room.
##
##   who: a resident without a job, the same one all day. Which room they are at when somebody comes near follows from the clock
##   seen by them: a stranger among somebody's things is a burglar (src/interiors/burglary.gd), in an empty room just in the way
##
## The host decides; where the cart stands comes to everybody with the rooms (`Inn.full`). docs/systems/inn.md

const Inn := preload("res://src/economy/inn.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const EVERY := 15
const STEP := 0.5                  # s between two looks at a round
const CART := Vector3(0.94, 1.0, 0.46)      # m: long, high, deep
const ROLLS := 0.8                 # m/s, the cart
enum P { DOOR, BATH, FOOT, BED, OUT }        # what they are at. Where that is: DEPTH
const DEPTH := [0, 2, 3, 4, 0]     # how many points of the way to the bed past the corridor
const LAST := 5                    # so many points of that way are the room's own

## One hotel's morning.
class Round:
	var r: Rooms.Room
	var l: Life                    # null: over for today, or nobody has come yet
	var day := -1
	var n := 0                     # which room
	var p := P.DOOR
	var t := 0.0                   # s they have been at it
	var over := false
	var came := false              # they have been here
	var told: Dictionary = {}      # peer -> the room they were last told something in

## Every machine: the cart, and what one bumps into.
class Cart:
	var body: AnimatableBody3D
	var hull: CollisionShape3D
	var k := -1                    # the room it stands at
	var at := Vector3.ZERO         # the middle of it on the floor, in meters of the room
	var goal := Vector3.ZERO

var inn: Inn
var vault: Vault
var world: Node3D
var rounds: Dictionary = {}        # host: door of a hotel -> Round
var carts: Dictionary = {}         # door -> Cart


func setup(p_inn: Inn, p_world: Node3D) -> void:
	inn = p_inn
	vault = p_inn.vault
	world = p_world
	inn.maids = self


func _ready() -> void:
	inn.changed.connect(_put_cart)
	vault.burglary.inside.went.connect(_went)
	if Net.is_host() and Game.state != null:
		Clock.tick.connect(_tick)


func _exit_tree() -> void:
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	for door: int in carts:
		(carts[door] as Cart).body.queue_free()


static func numbers() -> Dictionary:
	return Inn.table().maids


## Host: the round that person is on, null: none.
func of(l: Life) -> Round:
	for x: Round in rounds.values():
		if x.l == l and not x.over:
			return x
	return null


## Host: the room the cart stands at, -1: no cart about.
func cart_at(r: Rooms.Room) -> int:
	var x: Round = rounds.get(r.door)
	return x.n if x != null and x.came and not x.over else -1


# ------------------------------------------------------------------------------------------------------------ where they stand
## src/pop/residents.gd: a place in that room as in `beds`: where, which way they face, and the way there from the street.
func place(l: Life) -> Dictionary:
	var x: Round = rounds.get(int(l.nook[0]))
	return _spot(x.r, x.n, x.p) if x != null and x.l == l else {}


static func _way(r: Rooms.Room, k: int) -> Array:
	return r.row.beds[int(Inn.rooms(r)[k].bed)].way


static func _spot(r: Rooms.Room, k: int, p: int) -> Dictionary:
	var way := _way(r, k)
	var i := way.size() - LAST + int(DEPTH[p])
	var q: Dictionary = Inn.rooms(r)[k]
	var to: Array = way[i + 1] if i + 1 < way.size() else []
	match p:
		P.BATH: to = [q.bath[0], q.y, q.bath[1]]
		P.FOOT, P.BED: to = r.row.beds[int(q.bed)].at
	var at: Array = way[i]
	return {"at": at, "face": atan2(float(at[0]) - float(to[0]), float(at[2]) - float(to[2])), "way": way.slice(0, i)}


## From one of those to another, by way of the corridor, and the stairs if need be.
static func _path(r: Rooms.Room, a: int, pa: int, b: int, pb: int) -> PackedVector3Array:
	var from := _way(r, a)
	var to := _way(r, b)
	var i := from.size() - LAST + int(DEPTH[pa])
	var j := to.size() - LAST + int(DEPTH[pb])
	var out: Array = []
	if a == b:
		while i != j:
			out.append(from[i])
			i += signi(j - i)
		out.append(to[j])
	else:
		var same := 0                  # so far both ways are one
		while same < mini(i, j) and from[same] == to[same]:
			same += 1
		var hall := absf(float(Inn.rooms(r)[a].y) - float(Inn.rooms(r)[b].y)) < 0.1
		while i >= (from.size() - LAST if hall else maxi(same - 1, 0)):
			out.append(from[i])
			i -= 1
		out.append_array(to.slice(to.size() - LAST if hall else same, j + 1))
	return PackedVector3Array(out.map(func(p: Array) -> Vector3: return r.spot(p)))


func _go(x: Round, n: int, p: P) -> void:
	var way := _path(x.r, x.n, x.p, n, p)
	way[0] = x.l.at
	x.n = n
	x.p = p
	x.t = 0.0
	vault.residents.clean_on(x.l, way)


# ------------------------------------------------------------------------------------------------------------ the host
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 4:
		return
	var t0 := Cost.begin()
	for r: Rooms.Room in vault.burglary.inside.live:
		if Inn.rooms(r).is_empty():
			continue
		var x: Round = rounds.get(r.door)
		if x == null or x.day != Clock.day():
			if x != null and x.l != null:
				_end(x)
			x = Round.new()
			x.day = Clock.day()
			rounds[r.door] = x
		x.r = r
		if x.l == null and not x.over:
			_call(x)
		if x.l != null and not x.over:
			_work(x)
	Cost.end(&"maids", t0)


## How far they would be by now, -1: not there yet, or done.
static func _by_now(r: Rooms.Room) -> int:
	var h := fposmod(Clock.game_s, Inn.DAY) / Inn.HOUR - float(numbers().from)
	var k := floori(h / float(numbers().each))
	return k if h >= 0.0 and k < Inn.rooms(r).size() else -1


## Whoever does it today. Nobody sees them come unless they are in the house already.
func _call(x: Round) -> void:
	var n := _by_now(x.r)
	if n < 0 or not vault.of_room.has(x.r) or not vault.is_open(vault.of_room[x.r]):
		return
	var unseen := nobody_in(x.r)
	var all := hands(x.r, x.day, unseen)
	var till := x.day * Inn.DAY + (float(numbers().from) + float(numbers().each) * (Inn.rooms(x.r).size() + 1)) * Inn.HOUR
	x.n = n
	x.p = P.DOOR
	for k in mini(all.size(), 8):
		x.l = all[k]
		if vault.residents.clean(x.l, x.r.door, till, unseen):
			return
	x.l = null


func nobody_in(r: Rooms.Room) -> bool:
	return not vault.players.bodies.values().any(func(b: Body) -> bool: return r.holds(b.at()))


## Whoever has the time to work in that house today, the same ones all day.
func hands(r: Rooms.Room, day: int, unseen: bool) -> Array:
	var all: Array = []
	for l: Life in vault.residents.lives:
		if l.one.work < 0 and l.one.age >= 18 and l.one.age < 66 and l.mode in [Residents.M.IN, Residents.M.WALK] and l.away == "" and l.booked.is_empty() and l.one.home != r.door and not l.plan.is_empty() and l.plan[l.k].act != Days.Act.VIGIL and (not unseen or vault.residents.unwatched(l)):
			all.append([hash([l.one.slot, r.door, day]), l])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return all.map(func(a: Array) -> Life: return a[1])


func _work(x: Round) -> void:
	var l := x.l
	var here := not l.nook.is_empty() and int(l.nook[0]) == x.r.door and int(l.nook[1]) == Residents.MAID
	if l.mode in [Residents.M.BODY, Residents.M.GONE] or l.scared > 0.0 or l.fled or not Residents.keeps(l) or l.gesture == Residents.HANDS:
		if l.gesture != Residents.HANDS:
			_end(x)
		return
	if not here:
		return                         # on their way from home
	x.came = true
	var doors: Node = vault.holdup.doors
	var leaf := Inn.leaf(x.r, x.n)
	if x.p != P.DOOR and absf(doors.list[leaf].goal) > 0.3:
		doors.list[leaf].since = 0.0   # a foot in the door
	if x.p != P.DOOR:
		_meets(x)
	if l.mode != Residents.M.OUT or l.held > 0.0 or vault.minds.busy.has(l):
		return
	x.t += STEP
	var takes: Dictionary = numbers().takes
	match x.p:
		P.DOOR:
			if inn.pockets != null and int(inn.pockets.bare.get(l.one.id, 0)) & (1 << (inn.pockets.WHAT as Array).find("keys")) != 0:
				_line(l, "no_keys")      # and no way into the next room
				_end(x)
			elif _wants_rest(x):
				if x.t >= 2.0:
					_line(l, "maid_later")
					_next(x)
			elif x.t <= STEP:
				_line(l, "maid_knock")
			elif x.t >= float(takes.knock):
				doors.let(leaf, l.at)
				_go(x, x.n, P.BATH)
		P.BATH, P.FOOT, P.BED:
			l.gesture = Residents.BAGGING
			if x.t >= float(takes[["", "bath", "foot", "bed"][x.p]]):
				l.gesture = 0
				if absf(doors.list[leaf].goal) < 0.3:
					doors.let(leaf, l.at)      # somebody has shut it on them
				_go(x, x.n, [0, P.FOOT, P.BED, P.OUT][x.p])
		P.OUT:
			if absf(doors.list[leaf].goal) > 0.3:
				doors.use(leaf, l.at)
			if x.t >= 1.0:
				_next(x)


## Not now: whoever has paid for it is in there, or somebody lies in bed.
func _wants_rest(x: Round) -> bool:
	for peer: int in vault.players.bodies:
		if inn.own(peer, x.r) == x.n and Inn.room_at(x.r, (vault.players.bodies[peer] as Body).at()) == x.n:
			return true
	for l: Life in vault.residents.out.values():
		if l != x.l and l.pose == 2 and not l.nook.is_empty() and int(l.nook[0]) == x.r.door and Inn.room_at(x.r, l.at) == x.n:
			return true
	return false


func _next(x: Round) -> void:
	if x.n + 1 >= Inn.rooms(x.r).size():
		_end(x)
		return
	_go(x, x.n + 1, P.DOOR)
	inn._say(x.r)


## A word for whoever comes in meanwhile. Among somebody else's things it is more than a word: burglary.gd.
func _meets(x: Round) -> void:
	if Inn.room_at(x.r, x.l.at) != x.n or inn.taken(x.r, x.n):
		return
	for peer: int in vault.players.bodies:
		var b: Body = vault.players.bodies[peer]
		if int(x.told.get(peer, -1)) != x.n and Inn.room_at(x.r, b.at()) == x.n:
			x.told[peer] = x.n
			_line(x.l, "maid_yours" if inn.own(peer, x.r) == x.n else "maid_not_ready")
			vault.residents.halt(x.l, 2.0, b.at())


func _line(l: Life, what: String) -> void:
	vault.minds.say(l, vault.minds.talk.line(l.one.slot, what))


## That was it for today, for one reason or another.
func _end(x: Round) -> void:
	x.over = true
	if x.l != null and x.l.mode != Residents.M.BODY:
		vault.residents.done(x.l)
	inn._say(x.r)


## With a gun in their face they hand it over. false: they don't clean here.
func asked(peer: int, l: Life) -> bool:
	var x := of(l)
	if x == null or l.nook.is_empty() or int(l.nook[1]) != Residents.MAID:
		return false
	_line(l, "maid_card")
	inn.give_card(peer, x.r)
	return true


# ------------------------------------------------------------------------------------------------------------ the cart
## Beside the door, on the side where the wall is longer.
static func beside(r: Rooms.Room, k: int) -> Vector3:
	var q: Dictionary = Inn.rooms(r)[k]
	var d: Array = r.row.doors[int(q.door)]
	var left := float(d[1]) - float(q.at[0])
	var right := float(q.at[1]) - float(d[1]) - Inn.LEAF
	return Vector3(float(d[1]) - 0.3 - CART.x * 0.5 if left > right else float(d[1]) + Inn.LEAF + 0.2 + CART.x * 0.5, float(q.y), float(d[2]) - 0.12 - CART.z * 0.5)


func _put_cart(door: int) -> void:
	var k := int((inn.full[door] as Array)[3])
	var c: Cart = carts.get(door)
	var r := _room(door)
	if k < 0 or r == null or k >= Inn.rooms(r).size():
		if c != null:
			c.body.queue_free()
			carts.erase(door)
		return
	if c != null and c.k == k:
		return
	var to := beside(r, k)
	if c == null:
		c = _made()
		c.at = to
		carts[door] = c
	elif absf(c.at.y - to.y) > 0.1:    # there is one on every floor
		c.at = to
	c.k = k
	c.goal = to
	_stand(c, r)


func _room(door: int) -> Rooms.Room:
	for r: Rooms.Room in vault.burglary.inside.live:
		if r.door == door:
			return r
	return null


func _went(r: Rooms.Room) -> void:
	if carts.has(r.door):
		(carts[r.door] as Cart).body.queue_free()
		carts.erase(r.door)
	if rounds.has(r.door):
		var x: Round = rounds[r.door]
		if not x.over:                 # whoever comes back finds them as far as the clock says
			if x.l != null:
				vault.residents.done(x.l)
			rounds.erase(r.door)
	inn._sent.erase(r.door)


func _made() -> Cart:
	var c := Cart.new()
	c.body = AnimatableBody3D.new()
	c.body.sync_to_physics = false
	c.body.collision_mask = 0
	c.body.set_meta(&"material", "sheet_metal")
	c.hull = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = CART
	c.hull.shape = box
	c.hull.position.y = CART.y * 0.5
	c.body.add_child(c.hull)
	world.add_child(c.body)
	return c


func _stand(c: Cart, r: Rooms.Room) -> void:
	var at := r.spot([c.at.x, c.at.y, c.at.z])
	c.body.transform = Transform3D(Basis(Vector3.UP, r.yaw), world.from_world(at.x, at.y, at.z))
	c.hull.disabled = c.at != c.goal   # nobody is pushed through a wall by it


func _physics_process(dt: float) -> void:
	if Engine.get_physics_frames() % 40 == 7:
		for door: int in inn.full:         # told before the room was there
			if int((inn.full[door] as Array)[3]) >= 0 and not carts.has(door):
				_put_cart(door)
	for door: int in carts:
		var c: Cart = carts[door]
		if c.at != c.goal:
			var r := _room(door)
			if r != null:
				c.at = c.at.move_toward(c.goal, ROLLS * dt)
				_stand(c, r)
