extends Node
## Dragging somebody who can't walk: by the arms, backwards, as fast as that goes. Body.drags is who (it is part of a
## body's state, so our own hands don't wait for the host), and on the host this node takes them along.
## Whoever sees it, and doesn't know better, thinks what anybody would (data/pop/deeds.json, body_moved).

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Origin := preload("res://src/world/origin.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const DT := 1.0 / 60.0
const REACH := 1.35                # m from the feet of one to the middle of the other
const ARM := 1.12                  # m between them on the way
const LOST := 2.3                  # m at which the hands slip
const SPEED := 1.45                # m/s, and when in a hurry
const HURRY := 2.0
const SEEN := 120                  # steps between looks at who is watching
const LYING := Body.Mode.DOWN

var world: Origin
var players: Players
var minds: Object = null           # src/pop/minds.gd
var _step := 0
var _near: Dictionary = {}         # body -> [step, who]
var _seen: Dictionary = {}         # who drags -> step of the last look


func setup(p_world: Origin, p_players: Players) -> void:
	world = p_world
	players = p_players


func _ready() -> void:
	process_physics_priority = -12     # before anybody who is dragged takes their step
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).hauler = self)
	players.left.connect(func(_peer: int) -> void: _near.clear())
	for b: Body in players.bodies.values():
		b.hauler = self


## Where somebody lies, in the space around us. INF: they don't.
func where(id: int) -> Vector3:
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
	return int(last[1]) if int(last[1]) == 0 or where(int(last[1])) != Vector3.INF else 0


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
	return own


func word(b: Body) -> String:
	return "LET GO" if b.drags != 0 else "DRAG"


## The step of somebody who drags: facing them, going the other way. False: they let go.
func pull(b: Body, c: Cmd, wish: Vector3, pressed: int) -> bool:
	var at := where(b.drags)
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
		if b.drags == 0:
			continue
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
	Cost.end(&"haul", t0)
