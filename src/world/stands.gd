extends Node
## Food carts and street musicians. Where they stand comes out of the baked map: along the curb, between the lamps, where there
## are doors enough around. Who stands there is somebody who lives here and has no other job: they walk over when it is time and
## go home when it is done. The carts are things in the street like any other (src/props/props.gd): a car can run one over, and
## then there is nothing to buy. Numbers: data/world/stands.json. docs/systems/residents.md
##
## The host decides; everybody is told who stands where and what is in the case (`Stand.who`, `Stand.tips`).

const Residents := preload("res://src/pop/residents.gd")
const Graph := preload("res://src/roads/graph.gd")
const Life := Residents.Life
const M := Residents.M
const Days := preload("res://src/pop/days.gd")
const Props := preload("res://src/props/props.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Rng := preload("res://src/core/rng.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/world/stands.json"
const REACH := 1.9                 # m from where one stands to buy something
const CURB := 0.2                  # m further from the curb than the lamps
const CLEAR := {"stop": 13.0, "shelter": 13.0, "signal": 11.0, "hydrant": 3.4, "lamp": 1.9}      # m from the middle, others 2.2
const HEARD := 46.0                # m from a player within which anybody bothers to stop
const EAT := 15 | 11 << 4          # gestures: src/view/person.gd
const DRINK := 15 | 12 << 4
const BITES := 3.6                 # s

signal bought(n: int, peer: int)   # everywhere
signal tipped(n: int, by: int)     # everywhere: $ that fell into a case, minus: taken out

class Stand:
	var n := 0
	var kind := ""
	var row: Dictionary = {}
	var at := Vector3.ZERO         # the middle of the cart, or the feet of who plays
	var yaw := 0.0                 # its back is to the street
	var prop := -1                 # number in props.list
	var side := 1.0                # which end of the cart they stand at
	var who := 0                   # everywhere: the person who is there and at it, 0 = nobody
	var tips := 0
	# Host:
	var life: Life = null          # who comes, or is there
	var step: Days.Step = null     # that part of their day
	var tries := 0
	var rest := 0.0                # game time before which nobody comes
	var next := 0.0                # s until somebody else stops
	var paid: Dictionary = {}      # person who bought something -> tick of it
	var hello := 0                 # tick before which they don't greet anybody again

	func out() -> Vector3:
		return Vector3(sin(yaw), 0, cos(yaw))

	func along() -> Vector3:
		return Vector3(cos(yaw), 0, -sin(yaw))

	## Where whoever runs it stands.
	func post() -> Vector3:
		return at + along() * 1.28 * side + out() * 0.05 if row.has("prop") else at

	func sells() -> bool:
		return row.has("food")

	## Where one stands to buy something, or to put something into the case.
	func front() -> Vector3:
		return at + out() * (0.75 if row.has("prop") else 1.25)

static var _table: Dictionary = {}

var all: Array[Stand] = []
var players: Players
var props: Props
var residents: Residents
var minds: Node = null
var combat: Node = null
var weather: Node = null
var count := {"sold": 0, "stopped": 0, "came": 0}      # for tests
var sewers: Sewers = null
var loose: Array = []              # of the loose bricks in the drains: where
var _dice: RandomNumberGenerator
var _turn := 0


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


# ---------------------------------------------------------------------------------------------------------- where they stand
## Puts them into what the map says (places.json), before anybody has read it: the carts among its props, the musicians among
## what people walk round. Twice does nothing more. The same on every machine.
static func plan(places: Dictionary) -> Array[Stand]:
	if places.has("stands"):
		return places.stands
	var out_: Array[Stand] = []
	places.stands = out_
	if not places.has("roads") or not places.has("props") or not places.has("doors"):
		return out_
	var t := table()
	var near := float(t.near)
	var doors := _grid((places.doors as Array).map(func(d: Dictionary) -> Array: return [Vector2(float(d.x), float(d.z)), String(d.use)]), near)
	var things := _grid((places.props as Array).filter(func(p: Array) -> bool: return p[0] != "pane" and p[0] != "boards").map(func(p: Array) -> Array: return [Vector2(float(p[1]), float(p[3])), String(p[0])]), 16.0)
	var nodes := _grid((places.roads.nodes as Array).map(func(n: Array) -> Array: return [Vector2(float(n[0]), float(n[2])), ""]), 32.0)
	var spots: Array = []              # [at, yaw, {use: how many near}]
	for p: Array in places.props:
		if p[0] != "lamp":
			continue
		var yaw := float(p[4])
		var side := Vector2(cos(yaw), -sin(yaw))
		var back := Vector2(sin(yaw), cos(yaw))
		for m: float in [-9.0, 9.0]:
			var at := Vector2(float(p[1]), float(p[3])) + side * m + back * CURB
			if not _free(at, things) or _close(at, nodes, 32.0, 17.0):
				continue
			var uses: Dictionary = {}
			for d: Array in _about(at, doors, near):
				var gap := (d[0] as Vector2).distance_to(at)
				if gap < near:
					uses[d[1]] = float(uses.get(d[1], 0.0)) + 1.0 - gap / near * 0.6
			if not uses.is_empty():
				spots.append([Vector3(at.x, float(p[2]), at.y), yaw, uses])
				break
	_take_over(places, out_, doors, things, near)
	var busy := 0
	for d: Dictionary in places.doors:
		busy += int(d.use in ["shop", "cafe", "bar", "offices"])
	var lists: Array = []              # per kind: its spots, the best first
	var most := 0
	for kind: String in t.kinds:
		var row: Dictionary = t.kinds[kind]
		if row.has("below"):
			continue
		var n := maxi(roundi(float(row.per) * busy / 100.0), 1) - out_.filter(func(s: Stand) -> bool: return s.kind == kind).size()
		var rated: Array = []
		for s: Array in spots:
			var sum := 0.0
			for use: String in row.likes:
				sum += float(row.likes[use]) * float((s[2] as Dictionary).get(use, 0.0))
			if sum > 0.0:
				rated.append([sum, s])
		rated.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else (a[1][0] as Vector3).x + (a[1][0] as Vector3).z * 1.37 < (b[1][0] as Vector3).x + (b[1][0] as Vector3).z * 1.37)
		lists.append([kind, n, rated])
		most = maxi(most, n)
	for turn in most:                  # there are lamps in parking lots, too, but nobody walks past those
		for l: Array in lists:
			if turn >= int(l[1]):
				continue
			for r: Array in l[2]:
				var at: Vector3 = r[1][0]
				if out_.any(func(o: Stand) -> bool: return o.at.distance_to(at) < float(t.apart)) or not Graph.on_sidewalk(Vector2(at.x, at.z), places.roads):
					continue
				var s := Stand.new()
				s.n = out_.size()
				s.kind = l[0]
				s.row = t.kinds[s.kind]
				s.at = at
				s.yaw = float(r[1][1])
				out_.append(s)
				break
	_go_below(places, out_)
	for s in out_:
		if s.row.has("prop") and not _free_end(s, things) and _free_end(s, things, -1.0):
			s.side = -1.0
	var blocks: Array = places.get_or_add("blocks", [])
	for s in out_:
		if s.row.has("below"):
			continue
		if s.row.has("prop"):
			if s.prop == -1:
				(places.props as Array).append([s.row.prop, s.at.x, s.at.y, s.at.z, s.yaw])
			blocks.append([s.post().x, s.post().z, 0.3])
		else:
			blocks.append([s.at.x, s.at.z, 0.3])
			blocks.append([(s.at + s.out() * 0.75).x, (s.at + s.out() * 0.75).z, 0.4])
	return out_


## One by every bed in the storm drains, on their bucket.
static func _go_below(places: Dictionary, out_: Array[Stand]) -> void:
	for kind: String in table().kinds:
		var row: Dictionary = table().kinds[kind]
		if not row.has("below"):
			continue
		for r: Dictionary in places.get("sewers", []):
			for k in (r.stops as Array).size():
				var side := Sewers.camp(r, k)
				if side == 0:
					continue
				var s := Stand.new()
				s.n = out_.size()
				s.kind = kind
				s.row = row
				s.at = Vector3(float(r.x) + side * 2.62, float(r.y) + 0.05, float(r.stops[k][0]) - 0.55)
				s.yaw = -side * PI * 0.5
				out_.append(s)


## The empty carts of data/scenes.json: somebody works at those. The kind that fits, and not the same one everywhere.
static func _take_over(places: Dictionary, out_: Array[Stand], doors: Dictionary, things: Dictionary, near: float) -> void:
	var kinds: Dictionary = table().kinds
	var many: Dictionary = {}
	for i in (places.props as Array).size():
		var p: Array = places.props[i]
		if p[0] != "foodcart":
			continue
		var s := Stand.new()
		s.n = out_.size()
		s.at = Vector3(float(p[1]), float(p[2]), float(p[3]))
		s.yaw = float(p[4])
		var best := -1.0
		for kind: String in kinds:
			if not kinds[kind].has("prop"):
				continue
			var sum := 0.1
			for d: Array in _about(Vector2(s.at.x, s.at.z), doors, near):
				if (d[0] as Vector2).distance_to(Vector2(s.at.x, s.at.z)) < near:
					sum += float(kinds[kind].likes.get(d[1], 0.0))
			sum /= 1.0 + 1.5 * float(many.get(kind, 0))
			if out_.any(func(o: Stand) -> bool: return o.kind == kind and o.at.distance_to(s.at) < 70.0):
				sum *= 0.1
			if sum > best:
				best = sum
				s.kind = kind
		many[s.kind] = int(many.get(s.kind, 0)) + 1
		s.row = kinds[s.kind]
		s.prop = i
		places.props[i] = [s.row.prop, s.at.x, s.at.y, s.at.z, s.yaw]
		out_.append(s)


static func _free_end(s: Stand, things: Dictionary, side: float = 1.0) -> bool:
	var p := s.at + s.along() * 1.28 * side
	return not _about(Vector2(p.x, p.z), things, 16.0).any(func(x: Array) -> bool: return (x[0] as Vector2).distance_to(Vector2(p.x, p.z)) < 0.6)


static func _grid(list: Array, cell: float) -> Dictionary:
	var g: Dictionary = {}
	for x: Array in list:
		(g.get_or_add(Vector2i(((x[0] as Vector2) / cell).floor()), []) as Array).append(x)
	return g


static func _about(at: Vector2, grid: Dictionary, cell: float) -> Array:
	var out_: Array = []
	var c := Vector2i((at / cell).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			out_.append_array(grid.get(c + Vector2i(x, y), []))
	return out_


static func _close(at: Vector2, grid: Dictionary, cell: float, m: float) -> bool:
	return _about(at, grid, cell).any(func(x: Array) -> bool: return (x[0] as Vector2).distance_to(at) < m)


static func _free(at: Vector2, things: Dictionary) -> bool:
	return not _about(at, things, 16.0).any(func(x: Array) -> bool: return (x[0] as Vector2).distance_to(at) < float(CLEAR.get(x[1], 2.2)))


# ---------------------------------------------------------------------------------------------------------------- everywhere
func setup(p_players: Players, p_props: Props, p_residents: Residents) -> void:
	players = p_players
	props = p_props
	residents = p_residents
	all = plan(players.spots.data)
	for s in all:
		s.who = 0
		s.prop = -1
		if s.row.has("prop"):
			for i in range(props.spares - 1, -1, -1):
				if props.list[i][0] == s.row.prop and props.home[i].origin.distance_squared_to(s.at) < 0.01:
					s.prop = i
					break


func _ready() -> void:
	Net.calls.on(&"stand", func(_from: int, x: Array) -> void:
		var s := all[int(x[0])]
		s.who = int(x[1])
		s.tips = int(x[2]))
	Net.calls.on(&"stand_got", _got)
	Net.calls.on(&"stand_tip", func(_from: int, x: Array) -> void: tipped.emit(int(x[0]), int(x[1])))
	Net.calls.on(&"stand_buy", _asked, true)
	Net.calls.on(&"stand_take", _takes, true)
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("stands")
	Clock.tick.connect(_tick)
	Net.player_ready.connect(_welcome)


func _exit_tree() -> void:
	for n: StringName in [&"stand", &"stand_got", &"stand_tip", &"stand_buy", &"stand_take"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		Net.player_ready.disconnect(_welcome)
	for s in all:
		s.life = null
		s.step = null


func _welcome(peer: int) -> void:
	for s in all:
		if s.who != 0:
			Net.calls.send(&"stand", [s.n, s.who, s.tips], peer)


## The one somebody at `at` could buy from or put something into the case of. null: none.
func by(at: Vector3) -> Stand:
	for s in all:
		if s.who != 0 and s.at.distance_squared_to(at) < 16.0 and s.front().distance_to(at) < REACH:
			return s
	return null


## Is the cart where it belongs, and in one piece?
func stands(s: Stand) -> bool:
	if s.prop < 0:
		return true
	if props.broken(s.prop):
		return false
	var xf := props.place(s.prop)
	return xf.origin.distance_squared_to(s.at) < 0.25 and xf.basis.y.y > 0.9


func buy(s: Stand) -> void:
	Net.calls.send(&"stand_buy", s.n)


func take(s: Stand) -> void:
	Net.calls.send(&"stand_take", s.n)


func _got(_from: int, x: Array) -> void:
	var s := all[int(x[0])]
	var peer := int(x[1])
	var b: Body = players.bodies.get(peer)
	if b != null and s.row.has("food"):
		b.eats = Clock.tick_count + int(BITES * Clock.TICK_HZ)
		b.meal = int(s.row.food)
		if s.row.has("wakes"):
			b.awake = Clock.tick_count + int(float(s.row.wakes) * Clock.TICK_HZ)
	bought.emit(s.n, peer)


# ----------------------------------------------------------------------------------------------------------------- the host
func _reach(peer: int, n: int) -> Stand:
	var b: Body = players.bodies.get(peer)
	if n < 0 or n >= all.size() or b == null or b.health <= 0.0 or b.mode != Body.Mode.GROUND:
		return null
	var s := all[n]
	return s if s.who != 0 and s.life != null and s.front().distance_to(b.at()) < REACH + 0.8 else null


func _asked(peer: int, n: int) -> void:
	var s := _reach(peer, n)
	if s == null or s.row.has("food") and (players.bodies[peer] as Body).eats > Clock.tick_count:
		return
	if not Wallet.pay(peer, int(s.row.price), &"stand"):
		_say(s, "poor")
		return
	if s.sells():
		count.sold += 1
		s.life.one.cash += int(s.row.price)
		s.next = 9.0
		if s.row.has("heals"):
			var w: RefCounted = combat.wounds.get(Players.id_of(peer))
			if w != null:
				w.eat(float(s.row.heals))
		_say(s, s.kind)
		if s.row.has("below"):
			s.paid[Players.id_of(peer)] = Clock.tick_count
			_brick(s)
	else:
		_tip(s, int(s.row.price))
		_say(s, "tip")
	minds.deed_seen("favor" if not s.sells() or s.row.has("below") else "met", s.life, peer, 1.0)
	Net.calls.send(&"stand_got", [n, peer])


func _takes(peer: int, n: int) -> void:
	var s := _reach(peer, n)
	if s == null or s.sells() or s.tips <= 0:
		return
	var sum := mini(s.tips, Wallet.room(peer))
	if sum <= 0:
		return
	Wallet.change(peer, sum, &"stand")
	s.life.one.cash = maxi(s.life.one.cash - sum, 0)
	_tip(s, -sum)
	_say(s, "took")
	minds.deed("tip_theft", Players.id_of(peer), s.front())


func _tip(s: Stand, sum: int) -> void:
	s.tips += sum
	if sum > 0:
		s.life.one.cash += sum
	_tell(s)
	Net.calls.send(&"stand_tip", [s.n, sum])


func _say(s: Stand, what: String) -> void:
	var list: Array = table().says[what]
	minds.say(s.life, String(list[_dice.randi() % list.size()]))


## Whoever lives down here knows every brick of it.
func _brick(s: Stand) -> void:
	var best := Vector3.INF
	for p: Vector3 in loose:
		if absf(p.x - s.at.x) < 8.0 and (best == Vector3.INF or absf(p.z - s.at.z) < absf(best.z - s.at.z)):
			best = p
	var i := sewers.at(s.at) if sewers != null else -1
	if best == Vector3.INF or i < 0:
		return
	var stops: Array = sewers.list[i].stops
	var k := clampi(Sewers.stop(sewers.list[i], s.at.z) + (1 if best.z > s.at.z else -1), 0, stops.size() - 1)
	var list: Array = table().says.camp_brick
	var text := String(list[_dice.randi() % list.size()]).format({"n": roundi(absf(best.z - s.at.z) * 3.281 / 10.0) * 10, "street": String(stops[k][1])})
	var l := s.life
	Clock.after(3.2, func() -> void:
		if s.life == l and s.who != 0:
			minds.say(l, text))


## An officer after `suspects` comes past a bed: whoever lives there says something. A place to look for them that is wrong,
## INF = that they know nothing. Whoever bought something there lately gets the better lie.
func sent_off(at: Vector3, suspects: Array) -> Array:
	for s in all:
		if s.who == 0 or s.life == null or not s.row.has("below") or s.at.distance_to(at) > 5.5 or s.life.scared > 0.0:
			continue
		if not suspects.any(func(id: int) -> bool: return s.paid.has(id) and Clock.tick_count - int(s.paid[id]) < int(s.row.loyal) * Clock.TICK_HZ):
			_say(s, "camp_shrug")
			return [s, Vector3.INF]
		var r: Dictionary = sewers.list[sewers.at(s.at)]
		var far := 0
		for k in (r.lids as Array).size():
			if absf(float(r.lids[k][0]) - s.at.z) > absf(float(r.lids[far][0]) - s.at.z):
				far = k
		_say(s, "camp_lies")
		return [s, Sewers.hole(r, far)]
	return []


func _tell(s: Stand) -> void:
	Net.calls.send(&"stand", [s.n, s.who, s.tips])


func _tick(dt: float) -> void:
	var t0 := Cost.begin()
	if not all.is_empty():
		_turn = (_turn + 1) % maxi(all.size(), 12)      # each of them about twice a second
		if _turn < all.size():
			_look(all[_turn], dt * maxi(all.size(), 12))
	Cost.end(&"stands", t0)


static func due(s: Stand, game_s: float) -> float:
	var from: float = s.row.hours[0]
	var to: float = s.row.hours[1]
	var h := fposmod(game_s / 3600.0, 24.0)
	if h < from and h + 24.0 < to:
		h += 24.0
	return (to - h) * 3600.0 if h >= from and h < to else 0.0


## s: since the last look.
func _look(s: Stand, dt: float) -> void:
	var now := Clock.game_s
	if s.row.has("below"):
		_look_below(s, dt)
		return
	var wet: bool = weather != null and float(weather.values.rain) > (0.2 if not s.row.has("prop") else 0.85)
	var fine := stands(s)
	var l := s.life
	if l != null:
		var k := l.plan.find(s.step) if l.mode != M.GONE else -1
		if k < l.k:                    # that is over, whatever happened to them
			_over(s)
			return
		if not fine or wet:
			if not fine:
				s.rest = now + 3600.0
				if s.who != 0 and l.scared <= 0.0:
					_say(s, "wreck")
					l.gesture = Residents.HANDS
					residents.halt(l, 2.5, s.at)
			s.step.until = now
			_over(s)
			return
		var there := l.k == k and l.mode == M.OUT and not l.fled and l.scared <= 0.0 and l.at.distance_to(s.post()) < 0.6
		if there != (s.who != 0):
			s.who = l.one.id if there else 0
			count.came += int(there)
			_tell(s)
		if there:
			_at_it(s, dt)
		return
	var left := due(s, now)
	if left < 3600.0 or now < s.rest or wet or not fine:
		return
	s.tries += 1
	if s.tries % 4 == 0:               # not too many at once
		_find(s, now + left)


## Down in the drains. Nobody sees them come or go: how they get in there is their own business.
func _look_below(s: Stand, dt: float) -> void:
	var now := Clock.game_s
	var near := residents._away(s.at) < Residents.UNSEEN + 15.0
	var l := s.life
	if l == null:
		var left := due(s, now)
		if left < 3600.0 or now < s.rest or near or Sewers.depth() > Sewers.LOW - 0.04:
			return
		s.tries += 1
		if s.tries % 4 == 0:
			_find(s, now + left)
		return
	var k := l.plan.find(s.step) if l.mode != M.GONE else -1
	if k < l.k:
		_over(s)
		return
	if near and s.step.until < now + 240.0:
		s.step.until = now + 900.0
	var there := l.k == k and l.mode == M.OUT and l.at.distance_to(s.at) < 0.6
	if there != (s.who != 0):
		s.who = l.one.id if there else 0
		count.came += int(there)
		_tell(s)
	if not there or l.held > 0.0:
		return
	l.pose = 1
	l.gesture = 15 | int(s.row.gesture) << 4
	l.yaw = lerp_angle(l.yaw, s.yaw + PI, minf(dt * 3.0, 1.0))
	if Clock.tick_count < s.hello:
		return
	for b: Body in players.bodies.values():
		if b.health > 0.0 and b.at().distance_to(s.at) < 5.0:
			s.hello = Clock.tick_count + 240 * Clock.TICK_HZ
			_say(s, "camp_wet" if Sewers.depth() > 0.15 else "camp_hello")
			return


func _over(s: Stand) -> void:
	s.life = null
	s.step = null
	if s.who != 0 or s.tips != 0:
		s.who = 0
		s.tips = 0
		_tell(s)


## Somebody without a job who lives not too far away. The same one every day, if they can.
func _find(s: Stand, until: float) -> void:
	var from := absi(Rng.mix(residents.folk.world_seed, "stand %s %d %d" % [s.kind, roundi(s.at.x), roundi(s.at.z)]))
	var n := residents.folk.locals
	for k in n:
		var l := residents.lives[(from + k) % n]
		if l.one.work >= 0 or l.one.age < 18 or l.one.age > 74 or not l.mode in [M.IN, M.WALK] or l.plan.is_empty() or minds.busy.has(l):
			continue
		if s.row.has("below") and l.mode != M.IN and residents._away(l.at) < Residents.UNSEEN + 15.0:
			continue
		if residents.walks.door(l.one.home).distance_to(s.at) > 900.0 or all.any(func(o: Stand) -> bool: return o.life == l):
			continue
		var step := residents.hire(l, residents.walks.nearest(s.at), s.post(), s.post() + s.out(), until, int(s.row.get("gesture", 0)))
		if step != null:
			step.below = s.row.has("below")
			s.life = l
			s.step = step
			return
	s.rest = Clock.game_s + 240.0      # nobody has time


## Those who walk by: one buys something, some stop to listen.
func _at_it(s: Stand, dt: float) -> void:
	var l := s.life
	var g := int(s.row.get("gesture", 0))
	if l.held <= 0.0:
		l.gesture = 15 | g << 4 if g != 0 else (Residents.TALK if s.next > 7.0 else 0)
	s.next -= dt
	if s.next > 0.0 or residents._away(s.at) > HEARD:
		return
	s.next = _dice.randf_range(1.5, 4.0)
	var t := table()
	var here := 0
	var may: Array[Life] = []
	for o: Life in residents.close.values():
		if o == l or o.at.distance_squared_to(s.front()) > 20.0:
			continue
		if o.held > 0.0:
			here += 1
		elif o.mode == M.WALK and not o.fled and o.scared <= 0.0 and o.due == 0 and not minds.busy.has(o) and o.gaze_t <= 0.0:
			may.append(o)
	if may.is_empty() or here >= (int(t.crowd) if not s.row.has("prop") else 1):
		return
	var o := may[_dice.randi() % may.size()]
	if _dice.randf() > 0.3 + 0.4 * float(o.one.traits.get("calm", 0.5)):
		o.gaze = s.at + Vector3.UP * 1.2     # a look is all
		o.gaze_t = 2.0
		return
	var stay := _dice.randf_range(float(t.stay[0]), float(t.stay[1])) if not s.row.has("prop") else 7.0
	if not residents.halt(o, stay, s.at if s.row.has("prop") else s.post()):
		return
	count.stopped += 1
	if s.row.has("prop"):
		o.gesture = EAT if int(s.row.food) == 1 else DRINK
		o.one.cash = maxi(o.one.cash - int(s.row.price), 0)
		l.one.cash += int(s.row.price)
		s.next = 9.0
	else:
		o.gesture = Residents.FILM if _dice.randf() < 0.3 else 0
		if _dice.randf() < 0.6:
			var sum := _dice.randi_range(int(t.gives[0]), int(t.gives[1]))
			o.one.cash = maxi(o.one.cash - sum, 0)
			_tip(s, sum)
