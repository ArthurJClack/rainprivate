extends Node
## Every bullet in the air and everyone who can be hurt by one.
##
##   shooter's machine   their body fires (src/combat/arms.gd): flash, kick, tracer and a guess at the hit, at once
##   host                the same body fires from the same command; the bullet is judged against where people were on the
##                       shooter's screen (targets.gd), and what it did goes out as `hurt`
##   everyone else       hears of the shot and flies the same bullets for show
##
## The view listens to the signals. Bullets travel, so a far target has to be led.

const Sea := preload("res://src/world/sea.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Smith := preload("res://src/combat/smith.gd")
const Guns := preload("res://src/combat/guns.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const Targets := preload("res://src/combat/targets.gd")
const Wounds := preload("res://src/combat/wounds.gd")
const Persist := preload("res://src/core/persist.gd")
const Alley := preload("res://src/combat/range.gd")
const Origin := preload("res://src/world/origin.gd")
const Cost := preload("res://src/core/cost.gd")
const Tumble := preload("res://src/actors/tumble.gd")
const Hull := preload("res://src/vehicles/hull.gd")
const BAR_LANDS := 9                # steps from the shoulder to whoever it is meant for
const REACTIONS := "res://data/anim/reactions.json"
const DT := 1.0 / 60.0
const DROWN := 11.0                # health a second under water without air
const SOLID := 1 | 16 | 32 | 64    # world, vehicles, props, what fell off cars
const HEAR := 1500.0               # m; nobody further away is told about a shot
const AHEAD := 2.0                 # ticks a client knows people past what is on screen
const DOWN_FOR := 5.0              # s a player lies there before they are back at the start. Hospitals come with 2.x
const NEAR := 1.3                  # m to pick something up
const WAIT := 1.0                  # s a bullet hangs where the host still has to load the walls

signal shot(id: int, gun: String, from: Vector3, rays: PackedVector3Array, mine: bool)     # someone fired; world
signal swung(id: int, gun: String)
signal struck(at: Vector3, normal: Vector3, material: String, what: String, bullet: Ballistics.Bullet)     # what: in, out, skip, blow, plate (armor somebody wears)
var wakes := Callable()             # (id, where they went down) -> where they get up again, as in places.json `spawns`: src/pop/ward.gd
signal hit(id: int, zone: int, at: Vector3, by: int, took: float, health: float, sure: bool)     # sure: the host's word, not our guess
signal out_cold(id: int, by: int)    # host: knocked out by a fist
signal heaved(id: int)             # somebody threw somebody
signal back(id: int)               # on their feet again
signal passed(at: Vector3, speed: float)       # a bullet went by close to the camera

class Flight:
	var b: Ballistics.Bullet
	var seen := 0.0                # tick on the shooter's screen when it left
	var real := false              # it can hurt: only on the host
	var mine := false
	var waited := 0.0
	var done: Dictionary = {}      # ids it already went through, and the shooter

var plates := Callable()            # (person, zone, flying where in their own space, bullet, for real) -> what a plate made of it, {} without one: src/crime/gun_store.gd
var armor := Callable()             # host: (person, zone) -> the share of a hit that stays outside: src/clothing/clothes.gd
var helmet := Callable()            # (person) -> share of a fall that what is on their head takes
var softer: Dictionary = {}         # host: person -> how much of their guns' harm players take, for fights that last
var world: Origin
var players: Players
var targets := Targets.new()
var wounds: Dictionary = {}        # host: id -> Wounds
var left: Persist = null           # where dropped guns are
var drops: Dictionary:             # number -> {gun, mag, spare, at, yaw}: all of them on the host, the ones near us on a client
	get:
		var out := {}
		for n: int in left.things if left != null else {}:
			if left.things[n].k == "gun":
				out[n] = left.things[n]
		return out
var range_: Alley = null
var ear := Vector3.INF             # where bullets are heard passing, world; the view sets it
var flying: Array[Flight] = []
var _down: Dictionary = {}         # host: id -> s left
var _react: Dictionary = {}        # data/anim/reactions.json
var _kicks: Array = []              # feet and pry bars on their way: [steps left, by, who, dir, ours, and for a bar: its row, tick]
var _rows: Dictionary = {}         # id -> [which blow of a row, tick]
var _steady: Dictionary = {}       # host: id -> physics frame until which nothing makes them reel again


func setup(p_world: Origin, p_players: Players, map: String) -> void:
	world = p_world
	players = p_players
	Guns.prepare()
	Ballistics.prepare()
	_react = JSON.parse_string(FileAccess.get_file_as_string(REACTIONS))
	range_ = Alley.load_map(map)


func _ready() -> void:
	process_physics_priority = -5      # after everyone has moved
	Net.quick.on(&"shot", _heard)
	Net.calls.on(&"hurt", _told)
	Net.calls.on(&"heave", func(_from: int, id: int) -> void: heaved.emit(id))
	Net.calls.on(&"back", func(_from: int, id: int) -> void: _is_back(id))
	Net.player_ready.connect(_welcome)
	Clock.tick.connect(_remember)
	players.fired.connect(_fired)
	players.entered.connect(_enter)
	players.left.connect(func(peer: int) -> void:
		var id := Players.id_of(peer)
		targets.drop(id)
		wounds.erase(id)
		_down.erase(id))
	if range_ != null:
		range_.build(world)
		for id: int in range_.dummies:
			if Net.is_host():
				wounds[id] = Wounds.new()
	for peer: int in players.bodies:
		_enter(peer)


func _exit_tree() -> void:
	Net.quick.off(&"shot")
	for n: StringName in [&"hurt", &"back", &"heave"]:
		Net.calls.off(n)


func _enter(peer: int) -> void:
	var b: Body = players.bodies[peer]
	b.offers = near
	if Net.is_host():
		b.gives = _give
		wounds[Players.id_of(peer)] = Wounds.new()
		if range_ != null:
			for g: String in range_.start:
				b.arms.take(g)


func _welcome(peer: int) -> void:
	for id: int in _down:
		Net.calls.send(&"hurt", [id, 0, 0, 0.0, 0.0, Vector3.ZERO], peer)


# ------------------------------------------------------------------------------------------------- things to pick up
## The gun someone at this spot could take: {gun, mag, spare, id}, id 0 = the range's table, which never runs out.
func near(at: Vector3) -> Dictionary:
	var best := {}
	var d := NEAR
	for n in left.near(at, NEAR, "gun"):
		var g: Dictionary = left.things[n]
		var far := at.distance_to(g.at)
		if far < d:
			d = far
			best = {"gun": g.gun, "mag": g.mag, "spare": g.spare, "id": n}
			if g.has("kit"):
				best.kit = g.kit
	if range_ != null and best.is_empty():
		for g: Dictionary in range_.guns:
			var far := Vector2(at.x - float(g.x), at.z - float(g.z)).length()
			if far < d and absf(at.y - range_.y) < 1.5:
				d = far
				best = {"gun": g.gun, "mag": -1, "spare": -1, "id": 0}
	return best


## Host: someone took something, dropped something, or both.
func _give(b: Body, taken: Dictionary, left_: Dictionary) -> void:
	if int(taken.get("id", 0)) != 0:
		left.drop(int(taken.id))
	if not left_.is_empty():
		var p := b.at() + b.forward() * 0.45
		var hit_ := _wall(p + Vector3.UP * 0.9, p + Vector3.DOWN * 4.0)
		if not hit_.is_empty():
			p = hit_.at
		var what := {"gun": left_.gun, "mag": left_.mag, "spare": left_.spare}
		if left_.has("kit"):
			what.kit = left_.kit
		left.put("gun", p, b.yaw, what)


# ----------------------------------------------------------------------------------------------------------- shooting
func _fired(peer: int, s: Arms.Shot, seen: float) -> void:
	var b: Body = players.bodies[peer]
	var id := Players.id_of(peer)
	var g := s.row if not s.row.is_empty() else Guns.row(s.gun)
	var from := b.barrel()
	var seed_ := hash([peer, s.count, s.gun])
	if s.melee:
		_swing(id, b, g, seen, peer == Net.my_peer())
		if Net.is_host():
			_tell(id, s.gun, from, b.aim_dir(), 0.0, 0, peer)
		return
	_loose(id, s.gun, g, from, b.aim_dir(), s.cone, seed_, seen, Net.is_host(), peer == Net.my_peer())
	if Net.is_host():
		_tell(id, s.gun, from, b.aim_dir(), s.cone, seed_, peer)
		Events.post(&"shot_fired", [{"by": id, "gun": s.gun, "x": from.x, "y": from.y, "z": from.z, "loud": float(g.loud), "tick": Clock.tick_count}])


## Host: a shot by someone who isn't a player.
func fire(id: int, b: Body, s: Arms.Shot) -> void:
	var from := b.barrel()
	if s.melee:
		_swing(id, b, s.row, Clock.tick_count + Clock.alpha(), false)
		_tell(id, s.gun, from, b.aim_dir(), 0.0, 0, 0)
		return
	var seed_ := hash([id, s.count, s.gun])
	_loose(id, s.gun, s.row if not s.row.is_empty() else Guns.row(s.gun), from, b.aim_dir(), s.cone, seed_, Clock.tick_count + Clock.alpha(), true, false)
	_tell(id, s.gun, from, b.aim_dir(), s.cone, seed_, 0)


## Host: somebody without a body of their own, on a boat for one. cone: degrees.
func fire_from(id: int, gun: String, from: Vector3, dir: Vector3, cone: float) -> void:
	var seed_ := hash([id, Clock.tick_count, gun])
	_loose(id, gun, Guns.row(gun), from, dir, cone, seed_, Clock.tick_count + Clock.alpha(), true, false)
	_tell(id, gun, from, dir, cone, seed_, 0)


func _loose(id: int, gun: String, g: Dictionary, from: Vector3, dir: Vector3, cone: float, seed_: int, seen: float, real: bool, mine: bool) -> void:
	var rays := Guns.rays(g, dir, cone, seed_)
	shot.emit(id, gun, from, rays, mine)
	for i in rays.size():
		var f := Flight.new()
		f.b = Ballistics.bullet(g.cal, from, rays[i], float(g.v0))
		f.b.harm = float(g.get("harm", 1.0))
		f.b.shooter = id
		f.b.gun = gun
		f.b.pellet = i
		f.b.seed_ = seed_ + i
		f.seen = seen
		f.real = real
		f.mine = mine
		f.done[id] = true
		flying.append(f)
		_fly(f)                        # the first step at once: whatever is close is hit on this frame


## Everyone but the shooter, who already saw it.
func _tell(id: int, gun: String, from: Vector3, dir: Vector3, cone: float, seed_: int, shooter: int) -> void:
	var out := PackedByteArray()
	out.resize(37)
	out.encode_s64(0, id)
	out.encode_u8(8, Guns.number(gun))
	for i in 3:
		out.encode_float(9 + i * 4, from[i])
		out.encode_half(21 + i * 2, dir[i])
	out.encode_half(27, cone)
	out.encode_s64(29, seed_)
	for peer: int in Net.players:
		var near_ := Net.interest_of(peer)
		if peer != shooter and peer != Net.my_peer() and Net.is_ready(peer) and near_ != null and near_.distance(from.x, from.z) < HEAR:
			Net.quick.send(&"shot", out, peer)


func _heard(_from: int, b: PackedByteArray) -> void:
	if b.size() != 37:
		return
	var id := b.decode_s64(0)
	var gun := Guns.id_of(b.decode_u8(8))
	var g := Guns.row(gun, Smith.kit_of(id, gun))
	if g.is_empty():
		return
	if not g.has("caliber"):
		var dir_ := Vector3(b.decode_half(21), 0.0, b.decode_half(25)).normalized()
		var under := _under(id, Vector3(b.decode_float(9), b.decode_float(13), b.decode_float(17)), dir_, players.view_tick()) if gun == "fists" else 0
		swung.emit(id, gun if under == 0 else "kick")
		return
	var from := Vector3(b.decode_float(9), b.decode_float(13), b.decode_float(17))
	var dir := Vector3(b.decode_half(21), b.decode_half(23), b.decode_half(25)).normalized()
	_loose(id, gun, g, from, dir, b.decode_half(27), b.decode_s64(29), players.view_tick(), false, false)


func _swing(id: int, b: Body, g: Dictionary, seen: float, mine: bool) -> void:
	var bar := b.arms.cur != Arms.Slot.FISTS      # a blow with something in the hand
	if not bar:
		var flat := (b.aim_dir() * Vector3(1, 0, 1)).normalized()
		var who := _under(id, b.barrel(), flat, seen)
		if who != 0:
			_kick(id, who, flat, mine)
			return
	swung.emit(id, "" if g.is_empty() else b.arms.gun())
	if bar:                            # that takes a moment to come round
		_kicks.append([BAR_LANDS, id, 0, Vector3.ZERO, mine, g, seen + BAR_LANDS * 0.5])
		return
	_connects(id, b, g, seen, mine)


func _connects(id: int, b: Body, g: Dictionary, seen: float, mine: bool) -> void:
	var bar := b.arms.cur != Arms.Slot.FISTS
	if bar and b.aim_dir().y > -0.5:         # with something in hand one bends down for whoever lies there
		var low := _under(id, b.barrel(), (b.aim_dir() * Vector3(1, 0, 1)).normalized(), seen)
		if low != 0:
			var there := (targets.when(low, seen)[0] as Vector3) + Vector3.UP * 0.2
			_land(id, low, Targets.Zone.CHEST, there, float(g.harm), Net.is_host(), mine)
			struck.emit(there, Vector3.UP, "flesh", "blow", null)
			return
	var hook := not bar and _in_a_row(id) % 3 == 2
	var from := b.barrel()
	var dir := b.aim_dir()
	var side := dir.cross(Vector3.UP).normalized()
	for a: float in [0.0, 0.22, -0.22, 0.45, -0.45]:
		var to := from + (dir + side * a + Vector3.DOWN * absf(a) * 0.3).normalized() * float(g.reach)
		var wall := _wall(from, to)
		var t := targets.trace(from, to if wall.is_empty() else wall.at, seen, {id: true})
		if not t.is_empty():
			var harm := float(g.harm) * (1.8 if int(t.zone) == Targets.Zone.HEAD else 1.0)
			if bar:
				_land(id, int(t.id), int(t.zone), t.at, harm, Net.is_host(), mine)
			else:
				_punch(id, int(t.id), int(t.zone), t.at, harm, hook, dir, mine)
			struck.emit(t.at, -dir, "flesh", "blow", null)
			return
		if a == 0.0 and not wall.is_empty():
			struck.emit(wall.at, wall.normal, wall.material, "blow", null)


## Host: an arm goes out because a button said so, and not at anybody (a glass case, src/crime/cases.gd).
func swat(id: int, b: Body, peer: int) -> void:
	swung.emit(id, b.arms.gun())
	_tell(id, b.arms.gun() if b.arms.gun() != "" else "fists", b.barrel(), b.aim_dir(), 0.0, 0, 0 if peer != Net.my_peer() else peer)


## Who lies right in front of somebody's feet, with nobody on their feet in between. from: their hands. 0: nobody.
func _under(id: int, from: Vector3, dir: Vector3, seen: float) -> int:
	var best := 0
	var least := float(_react.kick.reach)
	for o: int in targets.ids():
		if o == id:
			continue
		var w := targets.when(o, seen)
		var to := (w[0] as Vector3) - from
		var high := to.y
		to.y = 0.0
		var d := to.length()
		if d > 1.6 or high < -2.2 or high > 0.0 or to.normalized().dot(dir) < 0.35 and d > 0.5:
			continue
		if int(w[2]) != 2:
			if to.normalized().dot(dir) > 0.8 and d < 1.3 and int(w[2]) == 0:
				return 0
		elif d < least:
			least = d
			best = o
	return best


func _kick(id: int, who: int, dir: Vector3, mine: bool) -> void:
	swung.emit(id, "kick")
	_kicks.append([14, id, who, dir, mine])


## The foot is there.
func _lands(id: int, who: int, dir: Vector3, mine: bool) -> void:
	var by := _body(id)
	if by == null or by.mode != Body.Mode.GROUND or not targets.ids().has(who):
		return
	var at := (targets.when(who, INF)[0] as Vector3) + Vector3.UP * 0.2
	if (at - by.at()).length() > float(_react.kick.reach) + 0.5:
		return
	_land(id, who, Targets.Zone.BELLY if hash(Clock.tick_count) % 3 != 0 else Targets.Zone.CHEST, at, float(_react.kick.harm), Net.is_host(), mine)
	struck.emit(at, -dir, "flesh", "blow", null)
	var b := _body(who)
	if Net.is_host() and b != null and b.mode == Body.Mode.DOWN:
		b.velocity += dir * float(_react.kick.push)
		b.stun = maxf(b.stun, float(_react.kick.down))


## Which blow of a row this is, from 0. Every screen counts the same way (person.gd swing()).
func _in_a_row(id: int) -> int:
	var was: Array = _rows.get(id, [-1, -100000])
	var n := int(was[0]) + 1 if Clock.tick_count - int(was[1]) < float(_react.fists.row) / Clock.DT else 0
	_rows[id] = [n, Clock.tick_count]
	return n


## A fist. Held up fists take most of one that comes from the front, and nobody is beaten to death on their feet: they go
## out cold first.
func _punch(by: int, id: int, zone: int, at: Vector3, amount: float, hook: bool, dir: Vector3, mine: bool) -> void:
	var f: Dictionary = _react.fists
	if hook:
		amount *= float(f.hook)
	var b := _body(id)
	if b != null and b.guards() and -dir.dot(b.forward()) > float(f.front):
		amount *= float(f.guard)
		zone = Targets.Zone.ARM_L if zone == Targets.Zone.HEAD or zone == Targets.Zone.CHEST else zone
	var w: Wounds = wounds.get(id)
	var up := b != null and b.mode != Body.Mode.DOWN and b.mode != Body.Mode.RISE and b.mode != Body.Mode.RIDE
	if not Net.is_host() or not up or w != null and w.down():
		_land(by, id, zone, at, amount, Net.is_host(), mine)
		return
	if not hook:                       # only that one sends somebody reeling, or nobody would ever get to the third
		_steady[id] = maxi(int(_steady.get(id, 0)), Engine.get_physics_frames() + 1)
	var have := w.health if w != null else Wounds.FULL
	_land(by, id, zone, at, minf(amount, maxf(have - float(f.least), 0.5)), true, mine)
	w = wounds.get(id)
	if w == null or w.down() or w.health >= float(f.cold):
		return
	w.spent()
	var push := dir * Vector3(1, 0, 1)
	if b.mode != Body.Mode.DOWN:
		b.fall(push.normalized() * 1.5 + Vector3.UP * 0.4, float(f.out))
	else:
		b.stun = maxf(b.stun, float(f.out))
	out_cold.emit(id, by)


# ------------------------------------------------------------------------------------------------------------ flight
func _physics_process(_delta: float) -> void:
	var t0 := Cost.begin()
	if not Net.is_host():
		_see()
	for i in range(flying.size() - 1, -1, -1):
		if not _fly(flying[i]):
			flying[i] = flying[-1]
			flying.pop_back()
	for i in range(_kicks.size() - 1, -1, -1):
		var k: Array = _kicks[i]
		k[0] -= 1
		if int(k[0]) <= 0:
			_kicks.remove_at(i)
			if int(k[2]) != 0:
				_lands(k[1], k[2], k[3], k[4])
			else:
				var b := _body(k[1])
				if b != null and b.arms.cur == Arms.Slot.MELEE and b.mode in [Body.Mode.GROUND, Body.Mode.AIR]:
					_connects(k[1], b, k[5], k[6], k[4])
	if Net.is_host():
		_care()
	Cost.end(&"combat", t0)


## Host, every tick: where everyone is.
func _remember(_dt: float) -> void:
	if not Net.is_host():
		return
	var people := players.everyone()
	var crowd: Array = players.crowd.call(&"marks") if players.crowd != null else []
	for m: Array in crowd:
		targets.put(m[0], Clock.tick_count, m[1], m[2], m[3])
	if Clock.tick_count % 30 == 0:
		for id: int in targets.ids():
			if Players.is_city(id) and not people.has(id) and not (players.crowd != null and bool(players.crowd.call(&"has", id))):
				targets.drop(id)
				wounds.erase(id)
				_down.erase(id)
				_steady.erase(id)
				_rows.erase(id)
	for id: int in people:
		var b: Body = people[id]
		if not wounds.has(id):
			wounds[id] = Wounds.new()
		targets.put(id, Clock.tick_count, b.at_tick(Clock.tick_count), b.yaw, Targets.shape_of(b.mode, b.stance))
	if range_ != null:
		for id: int in range_.dummies:
			var d: Dictionary = range_.dummies[id]
			targets.put(id, Clock.tick_count, d.at, d.yaw, 2 if _down.has(id) else int(d.shape))


## Client: where everyone is on this screen.
func _see() -> void:
	var tick := players.view_tick()
	var here: Dictionary = {}
	for id: int in Game.people.ids():
		var x := Game.people.extra(id)
		if x.size() != Players.LOOKS or id == Players.id_of(Net.my_peer()):
			continue
		var p := Game.people.position(id, tick)
		var yaw := x[0] / 256.0 * TAU
		var shape := Targets.shape_of(x[3] & 15, x[3] >> 4)
		targets.put(id, tick, Vector3(p[0], p[1], p[2]), yaw, shape)
		# And a moment on, for a shot fired before the next look. The next look replaces it.
		p = Game.people.position(id, tick + AHEAD)
		targets.put(id, tick + AHEAD, Vector3(p[0], p[1], p[2]), yaw, shape)
		here[id] = true
	var me := players.mine()
	if me != null:
		here[Players.id_of(Net.my_peer())] = true
		targets.put(Players.id_of(Net.my_peer()), tick, me.at(), me.yaw, Targets.shape_of(me.mode, me.stance))
	if range_ != null:
		for id: int in range_.dummies:
			var d: Dictionary = range_.dummies[id]
			here[id] = true
			targets.put(id, tick, d.at, d.yaw, 2 if _down.has(id) else int(d.shape))
	for id: int in targets.ids():
		if not here.has(id):
			targets.drop(id)


## False when it is over.
func _fly(f: Flight) -> bool:
	if f.waited < 0.0:
		return false
	if f.real and players.solids != null and f.waited < WAIT and not players.solids.want(f.b.at.x, f.b.at.z):
		f.waited += DT
		return true
	var on := Ballistics.step(f.b, DT, _wall, _struck, _visit.bind(f))
	if not on:
		f.waited = -1.0
	return on


func _struck(b: Ballistics.Bullet, at: Vector3, normal: Vector3, material: String, what: String) -> void:
	struck.emit(at, normal, material, what, b)


## Whoever is on this stretch, in order. True if one of them stopped it.
func _visit(b: Ballistics.Bullet, from: Vector3, to: Vector3, f: Flight) -> bool:
	if ear != Vector3.INF and not f.mine and to != from:
		var near_ := Geometry3D.get_closest_point_to_segment(ear, from, to)
		if near_.distance_to(ear) < 4.0 and near_ != from and near_ != to:
			passed.emit(near_, b.vel.length())
	for n in 4:
		var t := targets.trace(from, to, f.seen + b.age * Clock.TICK_HZ, f.done)
		if t.is_empty():
			return false
		f.done[t.id] = true
		b.at = t.at
		var plate: Dictionary = plates.call(int(t.id), int(t.zone), Basis(Vector3.UP, -float(targets.when(int(t.id), f.seen + b.age * Clock.TICK_HZ)[1])) * b.vel, b, f.real) if plates.is_valid() else {}
		if not plate.is_empty():
			struck.emit(t.at, -b.vel.normalized(), plate.material, "plate", b)
			_land(b.shooter, int(t.id), int(t.zone), t.at, Wounds.harm(int(t.zone), b.energy()) * b.harm * float(plate.harm), f.real, f.mine)
			if float(plate.left) <= 0.0:
				return true
			b.vel *= sqrt(float(plate.left))
		else:
			_land(b.shooter, int(t.id), int(t.zone), t.at, Wounds.harm(int(t.zone), b.energy()) * b.harm, f.real, f.mine)
		struck.emit(t.at, -b.vel.normalized(), "flesh", "in", b)
		var cost := Ballistics.through(Ballistics.materials.flesh, b.area)
		var e := b.energy()
		if cost >= e:
			return true
		b.vel *= sqrt((e - cost) / e)
		from = t.at
	return true


## World coordinates in, {} or {at, normal, material} out.
func _wall(from: Vector3, to: Vector3, but: Array[RID] = []) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var q := PhysicsRayQueryParameters3D.create(world.from_world(from.x, from.y, from.z), world.from_world(to.x, to.y, to.z), SOLID)
	q.exclude = but
	q.hit_back_faces = false
	q.hit_from_inside = false
	var h := world.get_world_3d().direct_space_state.intersect_ray(q)
	var out := {}
	if not h.is_empty():
		var p: Vector3 = h.position
		out = {"at": Vector3(p.x + world.offset_x, p.y, p.z + world.offset_z), "normal": h.normal, "material": material_of(h)}
	if from.y > Sea.level and to.y < Sea.level and (out.is_empty() or (out.at as Vector3).y < Sea.level):
		out = {"at": from.lerp(to, (from.y - Sea.level) / (from.y - to.y)), "normal": Vector3.UP, "material": "water"}
	return out


## What a ray hit is made of: the thing's own word, or the cell's list.
static func material_of(h: Dictionary) -> String:
	var c := h.collider as Object
	if c == null:
		return "concrete"
	if c.has_meta(&"shapes"):
		var each: Array = c.get_meta(&"shapes")
		return String(each[int(h.shape)]) if int(h.shape) < each.size() else "sheet_metal"
	if c.has_meta(&"material"):
		return String(c.get_meta(&"material"))
	if not c.has_meta(&"kinds"):
		return "concrete"
	if int(h.shape) != int(c.get_meta(&"solid")):
		return "dirt"
	var kinds: PackedByteArray = c.get_meta(&"kinds")
	var i := int(h.face_index)
	return Ballistics.face_name(kinds[i]) if i >= 0 and i < kinds.size() else "concrete"


# ------------------------------------------------------------------------------------------------------- who is hurt
func _land(by: int, id: int, zone: int, at: Vector3, amount: float, real: bool, mine: bool) -> void:
	if not real:
		if mine:
			hit.emit(id, zone, at, by, amount, -1.0, false)
		return
	var w: Wounds = wounds.get(id)
	if w == null and Players.is_city(id):
		w = Wounds.new()
		wounds[id] = w
	if w == null or w.down() or players.strays.has(id) and (players.strays[id] as Body).stun >= Body.OUT:
		return
	amount *= float(softer.get(by, 1.0)) if Players.peer_of(id) > 0 else 1.0
	if armor.is_valid():
		amount *= 1.0 - float(armor.call(id, zone))
	w.hurt(zone, amount, float(_react.knock_s))
	_push(id, zone, amount, w, at, by)
	_report(id, zone, by, amount, w, at)


## Host: a dog.
func bite(id: int, amount: float) -> void:
	var b := _body(id)
	if b != null:
		_land(0, id, Targets.Zone.ARM_L, b.at() + Vector3.UP, amount, true, false)


## Host: fire, or the air of a bang. Vests and helmets don't help. who: whose fire it is, 0 = nobody's.
func burn(id: int, amount: float, who: int) -> void:
	var b := _body(id)
	if b == null or b.stun >= Body.OUT:
		return
	var w: Wounds = wounds.get(id)
	if w == null and Players.is_city(id):
		w = Wounds.new()
		wounds[id] = w
	if w == null or w.down():
		return
	w.hurt(Targets.Zone.BELLY, amount)
	_report(id, Targets.Zone.BELLY, who if who != 0 else id, amount, w, b.at() + Vector3.UP * 0.9)


## Bullets shove, a lot at once throws someone on their back, and a leg shot from under a runner trips them.
func _push(id: int, zone: int, amount: float, w: Wounds, at: Vector3, by: int) -> void:
	var b := _body(id)
	var from := _body(by)
	if b == null or b.mode in [Body.Mode.DOWN, Body.Mode.LADDER, Body.Mode.CLIMB, Body.Mode.REST, Body.Mode.RIDE]:
		return
	var dir := (at - from.at()) * Vector3(1, 0, 1) if from != null and from != b else Vector3.ZERO
	dir = dir.normalized()
	b.velocity += dir * float(_react.push) * minf(amount / 40.0, 1.6)
	if w.down() or b.mode == Body.Mode.SWIM:
		return
	var leg := zone == Targets.Zone.LEG_L or zone == Targets.Zone.LEG_R
	var running := Vector2(b.velocity.x, b.velocity.z).length() > float(_react.trip_v)
	if w.blow() >= float(_react.knock) or (leg and running and w.blow() >= float(_react.trip)):
		w.spent()
		knock(id, dir * 2.2 + Vector3.UP * 1.2 if not leg else Vector3.UP * 0.8, amount / 60.0)
		return
	# Whoever is played keeps their feet longer: taking the controls away for every bullet is no fun.
	var harder := 1.0 if Players.is_city(id) else float(_react.reel.played)
	if dir != Vector3.ZERO and (w.blow() >= float(_react.reel.blow) * harder or zone == Targets.Zone.HEAD and w.blow() >= float(_react.reel.head) * harder):
		stagger(id, dir * float(_react.reel.push), float(_react.reel.for))


## Host: a few steps nobody meant to take, and whatever comes of those (src/actors/tumble.gd). Not again right away: nobody
## is shoved about without getting a word in. False: they stand, or lie, as before.
func stagger(id: int, push: Vector3, seconds: float) -> bool:
	var b := _body(id)
	if b == null or b.health <= 0.0 or Engine.get_physics_frames() < int(_steady.get(id, 0)):
		return false
	if not Tumble.stagger(b, push, seconds):
		return false
	_steady[id] = Engine.get_physics_frames() + roundi((seconds + float(_react.reel.rest)) * 60.0)
	return true


## Host: something that isn't a bullet hit them there. by: whose doing it was, 0 = nobody's.
func strike(id: int, zone: int, at: Vector3, amount: float, by: int) -> void:
	_land(by, id, zone, at, amount, true, false)


## Host: off their feet for a moment, alive. For anything that hits people: cars, doors, crowds. how: 0 .. 1. Whoever lies
## there already, dead or not, is thrown again.
func knock(id: int, push: Vector3, how: float) -> void:
	var b := _body(id)
	if b != null and b.mode == Body.Mode.DOWN:
		if push.length() > 3.0:
			b.velocity = (b.velocity + push).limit_length(Body.THROWN)
			b.stun = maxf(b.stun, 0.8)
	elif b != null:
		b.fall(push, lerpf(float(_react.down[0]), float(_react.down[1]), clampf(how, 0.0, 1.0)))


## Host: `by` has them by the collar and lets go of them that way.
func heave(by: int, id: int, dir: Vector3) -> void:
	var b := _body(id)
	if b == null or b.mode == Body.Mode.DOWN:
		return
	strike(id, Targets.Zone.CHEST, b.at() + Vector3.UP * 1.2, float(_react.heave.harm), by)
	knock(id, dir * float(_react.heave.push) + Vector3.UP * float(_react.heave.up), 0.45)
	heaved.emit(by)
	for peer: int in Net.players:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"heave", by, peer)


## Host: a car hit someone. push: m/s of the car where it hit them.
func run_over(id: int, push: Vector3, by: int) -> void:
	var w: Wounds = wounds.get(id)
	var b := _body(id)
	if w == null and b != null and Players.is_city(id):
		w = Wounds.new()
		wounds[id] = w
	if w == null or w.down() or b == null or b.stun >= Body.OUT:
		return
	var v := push.length()
	var amount := maxf(v - 3.0, 0.0) * float(_react.car)
	w.hurt(Targets.Zone.LEG_L if v < 9.0 else Targets.Zone.CHEST, amount)
	if v < float(_react.reel.car) and not w.down():
		stagger(id, push * 0.85, 0.7)  # a bumper at walking speed: out of the way, and that hurt
	else:
		Tumble.hit_by_car(b, push, lerpf(float(_react.down[0]), float(_react.down[1]), clampf(v / 14.0, 0.0, 1.0)))
	_report(id, Targets.Zone.BELLY, by if by != 0 else id, amount, w, b.at())


## Host: someone came off a bike at `vel`. A slide costs skin; what stops them costs more, and most of it the head,
## unless there is a helmet on it. why "glass": through the windshield of a car, over its hood.
func came_off(row: RefCounted, who: int, vel: Vector3, why: String) -> void:
	var id := Players.id_of(who) if who != 0 else preload("res://src/pop/strays.gd").id_of(int(row.get("id")))
	var b := _body(id)
	if b == null or b.stun >= Body.OUT:
		return
	if who != 0:
		b.velocity = vel
		b.fall(Vector3.ZERO, lerpf(float(_react.down[0]), float(_react.down[1]) + 0.8, clampf(vel.length() / 22.0, 0.0, 1.0)))
	if why == "glass" and b.mode == Body.Mode.DOWN:
		var car: Object = row
		var s: Dictionary = Hull.Models.row(car.model).shape
		var z := float(s.cowl[0]) - 0.25
		b.put((car.xf() as Transform3D) * Vector3(-0.35, Hull.top(s, z) - float(s.ride) + 0.12, z))
		b.velocity = vel
	var w: Wounds = wounds.get(id)
	if w == null and Players.is_city(id):
		w = Wounds.new()
		wounds[id] = w
	if w == null or w.down():
		return
	var o: Dictionary = _react.off
	var amount := maxf(vel.length() - float(o.from), 0.0) * float(o.cost) * float(o[why])
	if amount < 1.0:
		return
	var head := amount * float(o.head) * (1.0 - (float(helmet.call(id)) if helmet.is_valid() else 0.0))
	w.hurt(Targets.Zone.LEG_L if why != "over" else Targets.Zone.ARM_L, amount * (1.0 - float(o.head)))
	w.hurt(Targets.Zone.HEAD, head)
	_report(id, Targets.Zone.HEAD if head > amount * 0.3 else Targets.Zone.LEG_L, id, amount * (1.0 - float(o.head)) + head, w, b.at())


## Host: to everyone, itself included.
func _report(id: int, zone: int, by: int, amount: float, w: Wounds, at: Vector3) -> void:
	if w.down():
		_fall(id)
	Net.calls.send(&"hurt", [id, zone, by, amount, w.health, at])


func _told(_from: int, d: Array) -> void:
	if float(d[4]) <= 0.0 and not Net.is_host():
		_down[int(d[0])] = 0.0
	if int(d[2]) != 0:
		hit.emit(int(d[0]), int(d[1]), d[5], int(d[2]), float(d[3]), float(d[4]), true)


func _fall(id: int) -> void:
	_down[id] = Alley.DOWN_FOR if range_ != null and range_.dummies.has(id) else DOWN_FOR
	var b := _body(id)
	if b != null:
		if b.arms.cur != 0:
			_give(b, {}, b.arms.let_go())
		b.fall()


func _body(id: int) -> Body:
	if players.strays.has(id):
		return players.strays[id]
	if Players.is_city(id):            # one of the residents: from here on they need one
		return players.crowd.call(&"flesh", id) if players.crowd != null else null
	return players.bodies.get(Players.peer_of(id))


## Host, every step: bleeding, healing, getting up, and walls ahead of far shooters.
func _care() -> void:
	for id: int in wounds:
		var w: Wounds = wounds[id]
		if w.down():
			continue
		w.step(DT)
		# A resident who has calmed down walks on without a body, and keeps their wounds.
		var b := _body(id) if not Players.is_city(id) or players.strays.has(id) else null
		if b != null:
			if b.landed > float(_react.fall.hurt):
				_drop_hurts(id, b, w)
			if not w.safe and b.breath <= 0.0 and (b.drowned or b.mode == Body.Mode.SWIM and b.at().y < b.water() - 1.9):
				w.health -= DROWN * DT
			b.health = w.health
			b.legs = w.legs()
		if w.down():
			_report(id, Targets.Zone.CHEST, id, 0.0, w, b.at() if b != null else Vector3.ZERO)
	for id: int in _down.keys():
		if Players.is_city(id):
			continue                   # they don't get another go
		_down[id] = float(_down[id]) - DT
		if float(_down[id]) > 0.0:
			continue
		(wounds[id] as Wounds).mend()
		var b := _body(id)
		if b != null:
			var s: Dictionary = wakes.call(id, b.at()) if wakes.is_valid() else {}
			if s.is_empty():
				s = players.spawns[0]
			b.rise()
			b.velocity = Vector3.ZERO
			b.put(Vector3(float(s.x), float(s.y) + 0.1, float(s.z)))
		Net.calls.send(&"back", id)
	if Engine.get_physics_frames() % 10 == 0:
		_look_ahead()


func _drop_hurts(id: int, b: Body, w: Wounds) -> void:
	var over := b.landed - float(_react.fall.hurt)
	var cost := over * float(_react.fall.cost)
	w.hurt(Targets.Zone.LEG_L, cost)
	if not w.down():
		if b.landed > float(_react.fall.roll):
			knock(id, Vector3.ZERO, over / 5.0)
		_report(id, Targets.Zone.LEG_L, id, cost, w, b.at())


func _look_ahead() -> void:
	if players.solids == null:
		return
	for b: Body in players.bodies.values():
		if b.arms.armed() and b.ready_to_fire():
			for d in range(60, 301, 60):
				var p := b.barrel() + b.aim_dir() * d
				players.solids.want(p.x, p.z)


## Host: well again, without having been down.
func nurse(id: int) -> void:
	if wounds.has(id) and not _down.has(id):
		(wounds[id] as Wounds).mend()
		Net.calls.send(&"back", id)


func _is_back(id: int) -> void:
	_down.erase(id)
	back.emit(id)


func is_down(id: int) -> bool:
	return _down.has(id)
