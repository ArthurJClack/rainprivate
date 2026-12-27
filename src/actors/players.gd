extends Node
## Everyone who plays, on foot. The machine a player sits at moves their body at once; the host moves it again from the
## same buttons and has the last word.
##
##   client, 60 Hz   steps its own body, remembers the command and where it ended up
##   client, 30 Hz   sends the commands the host hasn't confirmed yet (up to 8, so a lost packet costs nothing)
##   host, 60 Hz     steps every body with the commands that came in, one a step, at most two when some piled up
##   host, 20 Hz     tells each client the last command it used and the state after it
##   client          compares that with what it remembered; if it differs, goes back there and redoes the rest
##
## Everybody else sees a body through Game.people, 100 ms in the past (src/view/people.gd).

const Origin := preload("res://src/world/origin.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Spots := preload("res://src/actors/spots.gd")
const Solids := preload("res://src/world/solids.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const Replay := preload("res://src/core/replay.gd")
const Arms := preload("res://src/combat/arms.gd")
const BEHIND := 0.1                # s in the past that others are shown
const REWIND := 0.5                # s the host goes back at most to judge a shot: what is shown late, 200 ms of line and the wait for its turn

signal fired(peer: int, shot: Arms.Shot, seen: float)      # seen: the tick of the world the shooter had on screen
signal entered(peer: int)
signal left(peer: int)
const NUMBERS := 0xffffff00        # ids no person of the city gets
const HEAD := 13                   # bytes before the commands: the first one's number, how many, the tick on screen now
const EACH := Cmd.SIZE + 1         # a command, and how many 1/32 ticks before that it was given
const RESEND := 8                  # commands in a packet
const QUEUE := 24                  # commands a client may be ahead before the oldest go
const KEEP := 120                  # steps a client can go back
const SAME := 0.012                # m between the host's result and ours that count as equal
const SNAP := 1.0                  # m of correction that is shown at once
const TUG := 5                     # a gesture nobody chooses: pulling a driver out
const JIMMY := 11                  # at a lock with a slim jim
const ELBOW := 12                  # through a window
const DIP := 5                     # in somebody's pocket
const MEAL := 10                   # and 11 eats, 12 drinks
const CARDS := 20                   # the same: src/economy/cards.gd G.TABLE
const HAULS := 7                    # gesture 15, this in the byte for the climb: dragging somebody
const WIRES := 13                  # under the dash
const WITH_DOG := 128              # in byte 4 of looks(): a dog is along
const LOOKS := 12                  # bytes of looks()
const RATE := 66.0                 # commands a second one client may use up

var world: Origin
var spots: Spots
var solids: Solids
var spawns: Array = [{"x": 0.0, "y": 1.0, "z": 0.0, "yaw": 0.0}]
var read_input := Callable()       # () -> Cmd, for the local player; the view sets it
var bodies: Dictionary = {}        # player -> Body; only our own on a client
var crowd: Object = null           # host: src/pop/residents.gd, the people without a body
var strays: Dictionary = {}        # host: id -> Body of people who are nobody's player: src/pop/strays.gd
var start_of := Callable()         # a server's: (peer) -> {x, y, z, yaw}, where they left off
var slip := Vector3.ZERO           # what the last corrections still have to give back; the view adds it to our body
var corrections := 0
var worst := 0.0                   # m, the biggest correction so far
var _in: Dictionary = {}           # host: player -> {next, queue: seq -> bytes, may, last}
var _said: Dictionary = {}         # host: player -> [position, extra] last shared
var _past: Array = []              # client: [seq, cmd bytes, position after, mode after]
var _seq := 0
var _step := 0
var _news := PackedByteArray()     # client: the newest word from the host


static func id_of(peer: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (NUMBERS + peer)


## Someone who lives in the city, or drives through: nobody's player.
static func is_city(id: int) -> bool:
	return Ids.kind_of(id) == Ids.Kind.PERSON and Ids.number_of(id) < NUMBERS


static func peer_of(id: int) -> int:
	return Ids.number_of(id) - NUMBERS


## Before it enters the tree. `source` may be null in tests that bring their own floor.
func setup(p_world: Origin, p_spots: Spots, source: Baked) -> void:
	world = p_world
	spots = p_spots
	if source != null:
		solids = Solids.new()
		solids.world = world
		solids.source = source
	var starts: Array = spots.data.get("spawns", [])
	if not starts.is_empty():
		spawns = starts


func _ready() -> void:
	process_physics_priority = -10
	if solids != null:
		add_child(solids)
	Net.quick.on(&"cmds", _on_cmds, true)
	Net.quick.on(&"you", func(_from: int, b: PackedByteArray) -> void: _news = b)
	Net.player_ready.connect(_enter)
	Net.player_left.connect(_leave)
	Clock.tick.connect(_share)
	if Net.is_host():
		for n: int in Net.players:
			if Net.is_ready(n):
				_enter(n)
	if not Net.dedicated:
		_enter(Net.my_peer())


func _exit_tree() -> void:
	_probe.free()
	Net.quick.off(&"cmds")
	Net.quick.off(&"you")
	if Net.is_host():
		for id: int in Game.people.ids():
			Game.people.drop(id)


## The tick others are drawn at.
func view_tick() -> float:
	return Clock.tick_count + Clock.alpha() - (BEHIND if Net.is_host() else maxf(BEHIND, Net.clock.view_delay(2.0 * Clock.DT))) * Clock.TICK_HZ


## Everyone with a body here, by id.
func everyone() -> Dictionary:
	var out := strays.duplicate()
	for peer: int in bodies:
		out[id_of(peer)] = bodies[peer]
	return out


func mine() -> Body:
	return bodies.get(Net.my_peer())


func _enter(peer: int) -> void:
	if bodies.has(peer) or world == null:
		return
	var b := Body.new()
	b.name = "Body%d" % peer
	b.world = world
	b.spots = spots
	world.add_child(b)
	var s: Dictionary = spawns[0]
	var side := (peer - 1) * 1.1 if not bool(Net.info.get("dedicated", false)) else 0.0
	b.yaw = float(s.yaw)
	b.look_yaw = b.yaw
	b.put(Vector3(float(s.x) + side * cos(b.yaw), float(s.y) + 0.1, float(s.z) - side * sin(b.yaw)))
	if Net.is_host() and peer != Net.my_peer() and mine() != null:
		b.put(_beside(mine(), b))
	if start_of.is_valid():
		var at: Dictionary = start_of.call(peer)
		b.put(Vector3(float(at.x), float(at.y), float(at.z)))
		b.yaw = float(at.yaw)
		b.look_yaw = b.yaw
	bodies[peer] = b
	if Net.is_host() and peer != Net.my_peer():
		_in[peer] = {"next": 1, "queue": {}, "may": RATE * 0.5, "last": 0, "fresh": false}
	entered.emit(peer)


## Whoever joins turns up at the host's side: right, left, behind or in front of them, wherever one can stand.
func _beside(host: Body, b: Body) -> Vector3:
	var from := host.at()
	var out := 1.2 if host.mode != Body.Mode.RIDE else 2.4      # not in the car with them
	for turn: float in [0.0, PI, PI * 0.5, -PI * 0.5]:
		for far: float in [out, out + 1.2]:
			var a := host.yaw + turn
			var to := from + Vector3(cos(a), 0, -sin(a)) * far
			if not host._ray(from + Vector3.UP, to + Vector3.UP).is_empty():
				continue                 # a wall in between
			var floor_ := host._ray(to + Vector3.UP, to + Vector3.DOWN * 1.5)
			if floor_.is_empty():
				continue
			to.y = (floor_.position as Vector3).y + 0.05
			if b._fits(to, 0.34, 1.8):
				return to
	return from + Vector3.UP * 0.1


func _leave(peer: int) -> void:
	if bodies.has(peer):
		(bodies[peer] as Body).queue_free()
		bodies.erase(peer)
	left.emit(peer)
	_in.erase(peer)
	_said.erase(peer)
	Game.people.drop(id_of(peer))


# ------------------------------------------------------------------------------------------------------- every step
func _physics_process(_delta: float) -> void:
	var t0 := Cost.begin()
	_step += 1
	var me := mine()
	if me != null:
		if not Net.is_host() and not _news.is_empty():
			_check(me)
		if (_stands(me) if Replay.now == null else Replay.now.stands(_stands(me))):
			var seen := view_tick()
			var bytes := ((read_input.call() if read_input.is_valid() else Cmd.new()) as Cmd).pack()
			if Replay.now != null:
				bytes = Replay.now.cmd(bytes)
			me.step(Cmd.unpack(bytes))
			if me.shot != null:
				fired.emit(Net.my_peer(), me.shot, seen)
			if not Net.is_host():
				_seq += 1
				_past.append([_seq, bytes, me.mark(), me.mode, me.hands_key(), seen])
				if _past.size() > KEEP:
					_past.pop_front()
		if not Net.is_host() and _step % 2 == 0:
			_send_cmds()
	slip *= exp(-12.0 / 60.0)
	if slip.length() < 0.001:
		slip = Vector3.ZERO
	if Net.is_host():
		for peer: int in _in:
			_follow(peer)
	Cost.end(&"players", t0)


## Nobody moves before there is ground under them.
func _stands(b: Body) -> bool:
	if solids == null:
		return true
	var p := b.at()
	return solids.ready_at(p.x, p.z)


# --------------------------------------------------------------------------------------------------------- the host
func _on_cmds(from: int, b: PackedByteArray) -> void:
	if not _in.has(from) or b.size() < HEAD:
		return
	var h: Dictionary = _in[from]
	var first := b.decode_u32(0)
	var n := mini(b.decode_u8(4), RESEND)
	if b.size() != HEAD + n * EACH:
		return
	var q: Dictionary = h.queue
	var seen := b.decode_double(5)
	if not is_finite(seen):
		return
	for i in n:
		var seq := first + i
		if seq >= int(h.next) and seq < int(h.next) + 600 and not q.has(seq):
			q[seq] = [b.slice(HEAD + i * EACH, HEAD + i * EACH + Cmd.SIZE), seen - b.decode_u8(HEAD + i * EACH + Cmd.SIZE) / 32.0]


func _follow(peer: int) -> void:
	var b: Body = bodies[peer]
	var h: Dictionary = _in[peer]
	var p := b.at()
	h.may = minf(float(h.may) + RATE / 60.0, RATE * 0.5)
	if solids != null and not solids.want(p.x, p.z):
		return
	var q: Dictionary = h.queue
	var steps := 1 if q.size() < 6 else 2
	while steps > 0 and not q.is_empty() and float(h.may) >= 1.0:
		steps -= 1
		if not q.has(h.next):
			# Eight copies got lost. Skip to what there is.
			if q.size() < 4:
				break
			h.next = q.keys().min()
		b.step(Cmd.unpack((q[h.next] as Array)[0]))
		if b.shot != null:
			var now := float(Clock.tick_count) + Clock.alpha()
			fired.emit(peer, b.shot, clampf((q[h.next] as Array)[1], now - REWIND * Clock.TICK_HZ, now))
		q.erase(h.next)
		h.last = h.next
		h.next = int(h.next) + 1
		h.may = float(h.may) - 1.0
		h.fresh = true
	while q.size() > QUEUE:
		h.next = q.keys().min()
		q.erase(h.next)
		h.next = int(h.next) + 1
	if (_step + peer) % 3 == 0 and bool(h.fresh):
		h.fresh = false
		var out := PackedByteArray([0, 0, 0, 0])
		out.encode_u32(0, int(h.last))
		out.append(clampi(ceili(b.health), 0, 100))
		out.append_array(b.snapshot())
		Net.quick.send(&"you", out, peer)


## 15 times a second: every body into the shared list, if it isn't where its last course says.
func _share(_dt: float) -> void:
	if not Net.is_host() or Clock.tick_count % 2 != 0:
		return
	for peer: int in bodies:
		var b: Body = bodies[peer]
		var at := b.at_tick(Clock.tick_count)
		var x := looks(b)
		var id := id_of(peer)
		if Game.people.has(id):
			var on := Game.people.position(id, Clock.tick_count)
			if Vector3(on[0], on[1], on[2]).distance_to(at) < 0.03 and x == _said.get(peer) and Game.people.velocity(id).distance_to(b.speed()) < 0.3:
				continue
		_said[peer] = x
		Game.people.set_motion(id, at.x, at.y, at.z, b.speed(), x, 10.0)


## The gesture, or what else the hands do that is drawn like one.
static func doing(b: Body) -> int:
	if b.mode == Body.Mode.BREAK:
		return [TUG, JIMMY, ELBOW, JIMMY, WIRES, WIRES][b.task]
	if b.pick > 0.0:
		return JIMMY
	if b.dip:
		return DIP
	if b.drags != 0 or snacks(b) or _deals(b):
		return 15
	return TUG if b.mode == Body.Mode.RIDE and b.way_t < 0.0 else WIRES if b.mode == Body.Mode.RIDE and b.wire > 0.0 else b.gesture & 15


## In a chair at a card table, hands on the felt.
static func _deals(b: Body) -> bool:
	return b.mode == Body.Mode.REST and b.spot >= Body.Spots.CHAIR and b.spot < Body.Spots.HIDE and b.gesture == 0


## At something from a food cart, with a hand free for it.
static func snacks(b: Body) -> bool:
	return b.eats > Clock.tick_count and b.mode in [Body.Mode.GROUND, Body.Mode.AIR, Body.Mode.REST] and not b.arms.armed() and not b.arms_full() and b.gesture == 0


## What goes with gesture 15: which one, 0 .. 255. Residents with a body have gestures like 15 | 5 << 4 (src/pop/residents.gd).
static func which(b: Body) -> int:
	if b.gesture > 15:
		return b.gesture >> 4
	if _deals(b):
		return CARDS
	return HAULS if b.drags != 0 else (MEAL + b.meal if snacks(b) else roundi(maxf(b.way_t, 0.0) * 255.0))


static func _no(gun: String) -> int:
	return maxi(Arms.Guns.number(gun), 0) & 31 if gun != "" else 0


## Those two bytes read back: [in hand, on the back, the other one there, is there a pistol at the belt].
static func guns_of(x: PackedByteArray) -> Array:
	var n := x.decode_u16(10)
	return [Arms.Guns.id_of(n & 31), Arms.Guns.id_of(n >> 5 & 31) if n >> 5 & 31 != 0 else "", Arms.Guns.id_of(n >> 10 & 31) if n >> 10 & 31 != 0 else "", n >> 15 == 1]


## What others need to draw a body: [yaw, look yaw, look pitch, mode | stance, flags, gesture, climb, spot, wall, gun, gun on the back].
static func looks(b: Body) -> PackedByteArray:
	var x := PackedByteArray()
	x.resize(LOOKS)
	x.encode_u8(0, roundi(fposmod(b.yaw, TAU) / TAU * 256.0) & 255)
	x.encode_u8(1, roundi(fposmod(b.look_yaw, TAU) / TAU * 256.0) & 255)
	x.encode_s8(2, clampi(roundi(b.look_pitch * 80.0), -127, 127))
	x.encode_u8(3, b.mode | b.stance << 4)
	x.encode_u8(4, int(b.aiming) | int(b.arms.lit and bool(b.arms.row().get("light", false))) << 1 | int(b.way_high) << 2 | int(b.stun > 0.0) << 3 | int(b.arms.raised > 0.0) << 4 | int(b.arms.loading > 0.0) << 5 | int(b.arms_full()) << 6)
	x.encode_u8(5, doing(b) | roundi(b.strike / Body.KICK_FOR * 15.0) << 4)
	x.encode_u8(6, which(b))
	x.encode_s16(7, b.spot)
	x.encode_u8(9, roundi(fposmod(atan2(-b.wall.x, -b.wall.z), TAU) / TAU * 256.0) & 255 if b.mode == Body.Mode.COVER else 0)
	# Five bits each for the gun in hand and the two on the back, one for a grip that shows at the belt.
	x.encode_u16(10, maxi(Arms.Guns.number(b.arms.gun()), 0) | _no(b.back) << 5 | _no(b.back_two) << 10 | int(b.hip) << 15)
	return x


# ------------------------------------------------------------------------------------------------------- the client
func _send_cmds() -> void:
	var n := mini(_past.size(), RESEND)
	if n == 0:
		return
	var b := PackedByteArray([0, 0, 0, 0, n, 0, 0, 0, 0, 0, 0, 0, 0])
	var now := view_tick()
	b.encode_double(5, now)   # a float loses the fractions once the world has been up for days
	b.encode_u32(0, int((_past[_past.size() - n] as Array)[0]))
	for i in range(_past.size() - n, _past.size()):
		b.append_array((_past[i] as Array)[1] as PackedByteArray)
		b.append(clampi(roundi((now - float((_past[i] as Array)[5])) * 32.0), 0, 255))
	Net.quick.send(&"cmds", b)


## The host says where command `seq` left us.
func _check(me: Body) -> void:
	var news := _news
	_news = PackedByteArray()
	if news.size() < 20:
		return
	me.health = news[4]
	news.remove_at(4)
	var seq := news.decode_u32(0)
	while not _past.is_empty() and int((_past[0] as Array)[0]) < seq:
		_past.pop_front()
	if _past.is_empty() or int((_past[0] as Array)[0]) != seq:
		if _past.is_empty() and seq >= _seq:
			me.restore(news.slice(4))  # nothing of our own to go by
		return
	var was: Array = _past[0]
	var theirs := Vector3(news.decode_float(8), news.decode_float(12), news.decode_float(16))
	if news.decode_u8(4) & 15 == Body.Mode.RIDE and int(was[3]) == Body.Mode.RIDE and me.mode == Body.Mode.RIDE and _same_ride(news, me):
		return                         # carried by a car, and the car has its own way of agreeing (src/vehicles/cars.gd)
	var off := theirs.distance_to(was[2])
	if off < SAME and news.decode_u8(4) & 15 == int(was[3]) and _same_arms(news, int(was[4])):
		return
	var before := me.at()
	if not me.restore(news.slice(4)):
		return
	was[2] = me.mark()
	was[3] = me.mode
	was[4] = me.hands_key()
	me.again = true
	for i in range(1, _past.size()):
		var p: Array = _past[i]
		me.step(Cmd.unpack(p[1]))
		p[2] = me.mark()
		p[3] = me.mode
		p[4] = me.hands_key()
	me.again = false
	corrections += 1
	worst = maxf(worst, off)
	slip += before - me.at()
	if slip.length() > SNAP:
		slip = Vector3.ZERO
	me.reset_physics_interpolation()


var _probe := Body.new()               # somewhere to unpack a state without touching ours


func _same_ride(news: PackedByteArray, me: Body) -> bool:
	_probe.world = world
	return _probe.restore(news.slice(4)) and _probe.ride == me.ride and _probe.spot == me.spot and _probe.way_high == me.way_high


func _same_arms(news: PackedByteArray, key: int) -> bool:
	_probe.world = world
	return _probe.restore(news.slice(4)) and _probe.hands_key() == key and is_equal_approx(_probe.legs, mine().legs)
