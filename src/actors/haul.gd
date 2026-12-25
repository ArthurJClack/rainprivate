extends Node
## Dragging somebody who can't walk: by the arms, backwards, as fast as that goes. Body.drags is who (it is part of a
## body's state, so our own hands don't wait for the host), and on the host this node takes them along.
## And taking hold of somebody who stands, to throw them: fists up (src/actors/body.gd guards), then the use button.
## Whoever sees it, and doesn't know better, thinks what anybody would (data/pop/deeds.json, body_moved).

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Origin := preload("res://src/world/origin.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const Strays := preload("res://src/pop/strays.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Persist := preload("res://src/core/persist.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const DT := 1.0 / 60.0
const TRUNK := 1.7                 # m to the spot behind a car
const REACH := 1.35                # m from the feet of one to the middle of the other
const ARM := 1.12                  # m between them on the way
const LOST := 2.3                  # m at which the hands slip
const SPEED := 1.45                # m/s, and when in a hurry
const HURRY := 2.0
const SEEN := 120                  # steps between looks at who is watching
const GRAB := 1.15                 # m to somebody one can get by the collar
const AGAIN := 70                  # steps between two throws
const LYING := Body.Mode.DOWN

var world: Origin
var players: Players
var minds: Object = null           # src/pop/minds.gd
var strays: Strays = null          # with these four the dead go into trunks as well
var loads: Loads = null
var left: Persist = null
var cars: Cars = null
var combat: Node = null            # src/combat/combat.gd: host, for throwing people
var _step := 0
var _up: Dictionary = {}           # body -> [frame, who stands there]
var _threw: Dictionary = {}        # who threw -> step
var _wait: Dictionary = {}         # body -> steps since it asked for what is in a trunk
var _near: Dictionary = {}         # body -> [step, who]
var _seen: Dictionary = {}         # who drags -> step of the last look


func setup(p_world: Origin, p_players: Players) -> void:
	world = p_world
	players = p_players


func _ready() -> void:
	process_physics_priority = -12     # before anybody who is dragged takes their step
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).hauler = self)
	players.left.connect(func(_peer: int) -> void:
		_near.clear()
		_up.clear())
	for b: Body in players.bodies.values():
		b.hauler = self
	Net.calls.on(&"trunk", func(_from: int, x: Array) -> void: _heard(int(x[0]), int(x[1])))
	if not Net.is_host() or loads == null or left == null:
		return
	loads.evidence = func(car: int) -> void:
		for n in _in(car):
			left.drop(n, "found")
	left.went.connect(func(_n: int, t: Dictionary, _why: String) -> void:
		if t.has("trunk"):
			_count(int(t.trunk)))
	Net.player_ready.connect(func(peer: int) -> void:
		for car: int in loads.bodies:
			Net.calls.send(&"trunk", [car, loads.bodies[car]], peer))
	for t: Dictionary in left.things.values():
		if t.has("trunk"):
			_count(int(t.trunk))


func _exit_tree() -> void:
	Net.calls.off(&"trunk")


# --------------------------------------------------------------------------------------------------------------- trunks
## Host: the dead in that car, by their number in persist.gd.
func _in(car: int) -> Array[int]:
	var out: Array[int] = []
	for n: int in left.things:
		if int((left.things[n] as Dictionary).get("trunk", 0)) == car:
			out.append(n)
	return out


func _count(car: int) -> void:
	var many := _in(car).size()
	_heard(car, many)
	for peer: int in Net.players:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"trunk", [car, many], peer)


func _heard(car: int, many: int) -> void:
	if loads == null:
		return
	if many > 0:
		loads.bodies[car] = many
	else:
		loads.bodies.erase(car)


## The car behind which `b` stands, its lid not locked: with room for one more, or with somebody in it. 0: none.
func trunk(b: Body, full: bool) -> int:
	if loads == null or cars == null:
		return 0
	var best := 0
	var least := TRUNK
	for r: Cars.Row in cars.near_:
		if r.at.distance_squared_to(b.at()) > 36.0 or r.trip != null or r.npc or r.vel.length() > 0.7 or Basis(r.q).y.y < 0.5 or Cars.Models.bike(r.model):
			continue
		if full and not loads.bodies.has(r.id) or not full and loads.used(r.id) + float(Loads.BODY[0]) > float(Cars.Models.row(r.model).get("room", 300)):
			continue
		if r.sec & Lock.LOCKED and not b.keys.has(r.id) and not Loads.in_the_open(r.model):
			continue
		var p := Loads.reach_at(r, b.at())
		var d := Vector2(p.x - b.at().x, p.z - b.at().z).length()
		if d < least and absf(p.y - b.at().y) < (1.2 if not Cars.Models.boat(r.model) else 2.0):
			least = d
			best = r.id
	return best


func _dead(id: int) -> bool:
	var b: Body = players.strays.get(id)
	if b != null:
		return b.stun >= Body.OUT
	return not Net.is_host()           # only for the word on the prompt; the host knows


## Where somebody lies, in the space around us. INF: they don't.
func where(id: int) -> Vector3:
	if Ids.kind_of(id) == Ids.Kind.CAR:
		return loads.handle(id) if loads != null and cars.rows.has(id) else Vector3.INF
	var b: Body = players.strays.get(id)
	if b == null:
		b = players.bodies.get(Players.peer_of(id)) if not Players.is_city(id) else null
	if b != null:
		return b.at() if b.mode == LYING else Vector3.INF
	if Net.is_host() or not Game.people.has(id):
		return Vector3.INF
	var x := Game.people.extra(id)
	if x.size() != Players.LOOKS or x[3] & 15 != LYING:
		return Vector3.INF
	var p := Game.people.position(id, players.view_tick())
	return world.from_world(p[0], p[1], p[2])


## Who lies in front of `b`, still enough to take hold of. 0: nobody.
func near(b: Body) -> int:
	var now := Engine.get_physics_frames()
	var last: Array = _near.get(b, [-99, 0])
	if now - int(last[0]) >= 6:        # asked every frame, for the prompt
		last = [now, _find(b)]
		_near[b] = last
	return int(last[1]) if int(last[1]) == 0 or Ids.kind_of(int(last[1])) == Ids.Kind.CAR or where(int(last[1])) != Vector3.INF else 0


func _find(b: Body) -> int:
	var own := 0
	var best := REACH
	var ids: Array = players.everyone().keys() if Net.is_host() else Game.people.ids()
	for id: int in ids:
		if Ids.kind_of(id) != Ids.Kind.PERSON:
			continue
		var at := where(id)
		if at == Vector3.INF or at.distance_to(b.at()) > best or absf(at.y - b.at().y) > 0.7:
			continue
		if (at - b.at()).dot(b.forward()) < -0.35 or b == players.strays.get(id):
			continue
		best = at.distance_to(b.at())
		own = id
	return own if own != 0 else trunk(b, true)


## Who stands right in front of `b`. 0: nobody.
func upright(b: Body) -> int:
	var now := Engine.get_physics_frames()
	var last: Array = _up.get(b, [-99, 0])
	if now - int(last[0]) < 4:
		return int(last[1])
	var own := 0
	var best := GRAB
	var everyone := players.everyone()
	var ids: Array = everyone.keys()
	for id: int in Game.people.ids():
		if not everyone.has(id):
			ids.append(id)
	for id: int in ids:
		if Ids.kind_of(id) != Ids.Kind.PERSON:
			continue
		var at := Vector3.INF
		var mode := 0
		var o: Body = everyone.get(id)
		if o != null:
			at = o.at()
			mode = o.mode
		else:
			var x := Game.people.extra(id)
			if x.size() != Players.LOOKS:
				continue
			var p := Game.people.position(id, players.view_tick() if not Net.is_host() else Clock.tick_count)
			at = Vector3(p[0], p[1], p[2])
			mode = x[3] & 15
		var to := (at - b.at()) * Vector3(1, 0, 1)
		if o == b or not mode in [Body.Mode.GROUND, Body.Mode.REEL, Body.Mode.COVER] or absf(at.y - b.at().y) > 0.6 or to.length() > best or to.normalized().dot(b.forward()) < 0.6:
			continue
		best = to.length()
		own = id
	_up[b] = [now, own]
	return own


## Host: round once, and off they go.
func _throw(peer: int, b: Body) -> void:
	var id := b.throws
	b.throws = 0
	if combat == null or not b.guards() or upright(b) != id or _step - int(_threw.get(peer, -AGAIN)) < AGAIN:
		return
	_threw[peer] = _step
	b.stamina = maxf(b.stamina - 0.12, 0.0)
	combat.call(&"heave", Players.id_of(peer), id, (b.forward() + b.wants.limit_length(3.0) * 0.12).normalized())


## Somebody dead at the feet of `b`, for src/items/stashes.gd to dig a hole for. 0: nobody.
func grave(b: Body) -> int:
	var id := near(b)
	return id if id != 0 and Ids.kind_of(id) == Ids.Kind.PERSON and _dead(id) else 0


## Host: down there with them. The number of their row, 0 = no.
func bury(id: int) -> int:
	return strays.pack(id, -1) if strays != null else 0


## Host: and up again, wherever that is.
func dig_up(n: int, at: Vector3, yaw: float) -> void:
	if strays != null and left != null and left.things.has(n):
		strays.unpack(n, at, yaw)


func seen(b: Body) -> void:
	if minds != null and players.bodies.values().has(b):
		minds.call(&"deed", "body_moved", Players.id_of(int(players.bodies.find_key(b))), b.at(), 0.0)


func word(b: Body) -> String:
	if b.drags != 0:
		return "LET GO" if not _dead(b.drags) or trunk(b, false) == 0 else "PUT THEM IN"
	return "DRAG" if Ids.kind_of(near(b)) == Ids.Kind.PERSON else "PULL THEM OUT"


## The step of somebody who drags: facing them, going the other way. False: they let go.
func pull(b: Body, c: Cmd, wish: Vector3, pressed: int) -> bool:
	if Ids.kind_of(b.drags) == Ids.Kind.CAR:       # out of its trunk: the host's word is on the way
		b.velocity = Vector3(0.0, b.velocity.y, 0.0)
		_wait[b] = int(_wait.get(b, 0)) + 1
		if int(_wait[b]) < 45:
			return true
		_wait.erase(b)
		return false
	_wait.erase(b)
	var at := where(b.drags)
	if pressed & Cmd.B.USE and Net.is_host() and not b.again and strays != null and _dead(b.drags):
		var car := trunk(b, false)
		if car != 0 and strays.pack(b.drags, car) != 0:
			_count(car)
			loads.open_lid(car, Loads.OPEN_FOR)
			return false
	if at == Vector3.INF or at.distance_to(b.at()) > LOST or b.stun > 0.0 or b.mode != Body.Mode.GROUND \
			or pressed & (Cmd.B.USE | Cmd.B.JUMP | Cmd.B.ENTER) or c.buttons & Cmd.B.AIM or c.hands & Cmd.H.FIRE:
		return false
	var to := (at - b.at()) * Vector3(1, 0, 1)
	if to.length() > 0.2:
		b.yaw = lerp_angle(b.yaw, atan2(-to.x, -to.z), 1.0 - exp(-7.0 * DT))
	var want := wish * (HURRY if c.buttons & Cmd.B.SPRINT and not b.winded else SPEED) * b.legs
	# Over them it doesn't go, and a full arm's length holds back.
	var ahead := to.normalized()
	if to.length() < ARM * 0.9 and want.dot(ahead) > 0.0:
		want -= ahead * want.dot(ahead)
	if to.length() > ARM + 0.3 and want.dot(ahead) < 0.0:
		want *= 0.35
	b.velocity = Vector3(move_toward(b.velocity.x, want.x, 14.0 * DT), b.velocity.y, move_toward(b.velocity.z, want.z, 14.0 * DT))
	return true


func _physics_process(_dt: float) -> void:
	if not Net.is_host():
		return
	var t0 := Cost.begin()
	_step += 1
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.throws != 0:
			_throw(peer, b)
		if b.drags == 0:
			continue
		if Ids.kind_of(b.drags) == Ids.Kind.CAR:
			_out_of(b)
			continue
		if _step % 6 == 0 and loads != null and _dead(b.drags):
			var car := trunk(b, false)
			if car != 0:
				loads.open_lid(car, 0.6)
		var t: Body = players.strays.get(b.drags, players.bodies.get(Players.peer_of(b.drags)) if not Players.is_city(b.drags) else null)
		if t == null or t.mode != LYING:
			continue                   # pull() lets go
		var d := (b.at() + b.forward() * ARM - t.at()) * Vector3(1, 0, 1)
		var v := (d * 7.0).limit_length(HURRY * 1.35)
		if d.length() < 0.04:
			v = Vector3.ZERO
		t.velocity = Vector3(v.x, t.velocity.y, v.z)
		if d.length() > 0.28 and t.is_on_wall() and t.is_on_floor():
			t.velocity.y = 2.1         # up a curb, up a step
		if v.length() > 0.5 and _step - int(_seen.get(peer, -SEEN)) >= SEEN:
			_seen[peer] = _step
			if minds != null and t.stun >= Body.OUT:
				minds.call(&"deed", "body_moved", Players.id_of(peer), b.at(), 0.0)
	if _step % 60 == 0 and loads != null and not loads.bodies.is_empty():
		for car: int in loads.bodies.keys():
			if not cars.rows.has(car):
				for n in _in(car):
					left.drop(n, "gone")
	Cost.end(&"haul", t0)


func _out_of(b: Body) -> void:
	var car := b.drags
	b.drags = 0
	var there := _in(car)
	if there.is_empty() or not cars.rows.has(car) or trunk(b, true) != car:
		return
	var n := there[-1]
	var id := int(left.things[n].id)
	var r: Cars.Row = cars.rows[car]
	var out := Basis(r.q).z * Vector3(1, 0, 1)
	b.yaw = atan2(out.x, out.z)        # to the car; they come out between the two
	strays.unpack(n, b.at() + b.forward() * 0.45, b.yaw)
	_count(car)
	loads.open_lid(car, Loads.OPEN_FOR)
	b.drags = id
