extends RefCounted
## The people of the story: bodies like any other (players.strays), but nobody can take them out of it. Whoever gets shot or
## run over lies there a while and gets up again. They stand at their place, look at whoever is close, and exist only while a
## player is around. Host only; everyone else sees them like anybody in the street. src/story/intro.gd says where they are.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Combat := preload("res://src/combat/combat.gd")
const Ids := preload("res://src/core/ids.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const FIRST := Outfit.STORY        # person numbers from here to twice that: the group's number and the role say who
const ROLES := 8
const AROUND := 110.0              # m from a player within which they have a body
const LIES := 7.0                  # s before they get up
const SEES := 9.0                  # m at which they look at someone

class Actor:
	var id := 0
	var at := Vector3.ZERO
	var yaw := 0.0
	var body: Body = null
	var said: Array = []
	var down := 0.0
	var waves := false             # until someone comes over

var players: Players
var combat: Combat
var all: Dictionary = {}           # person id -> Actor


static func is_one(id: int) -> bool:
	var n := Ids.number_of(id)
	return Ids.kind_of(id) == Ids.Kind.PERSON and n >= FIRST and n < FIRST * 2


static func id_of(group: int, role: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (FIRST + (group % (FIRST / ROLES)) * ROLES + role)


static func role_of(id: int) -> int:
	return (Ids.number_of(id) - FIRST) % ROLES


static func group_of(id: int) -> int:
	return (Ids.number_of(id) - FIRST) / ROLES


## places: role -> [at, yaw]. Who isn't in it goes away.
func set_scene(group: int, places: Dictionary) -> void:
	for id: int in all.keys():
		if group_of(id) == group and not places.has(role_of(id)):
			_away(all[id])
			all.erase(id)
	for role: int in places:
		var id := id_of(group, role)
		var a: Actor = all.get(id)
		if a == null:
			a = Actor.new()
			a.id = id
			all[id] = a
		var to: Vector3 = places[role][0]
		if a.body != null and a.at.distance_to(to) > 0.5:
			_away(a)                   # they were somewhere else before
		a.at = to
		a.yaw = float(places[role][1])
		a.waves = places[role].size() > 2 and bool(places[role][2])


func clear() -> void:
	for a: Actor in all.values():
		_away(a)
	all.clear()


func near(id: int, p: Vector3) -> float:
	var a: Actor = all.get(id)
	return (a.body.at() if a.body != null else a.at).distance_to(p) if a != null else INF


func _away(a: Actor) -> void:
	if a.body == null:
		return
	players.strays.erase(a.id)
	Game.people.drop(a.id)
	a.body.queue_free()
	a.body = null
	a.said = []


func _off(at: Vector3) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, b.at().distance_to(at))
	return d


## A few times a second.
func look() -> void:
	for a: Actor in all.values():
		var d := _off(a.at)
		if a.body == null and d < AROUND:
			var b := Body.new()
			b.world = players.world
			b.spots = players.spots
			players.world.add_child(b)
			b.put(a.at + Vector3.UP * 0.1)
			b.yaw = a.yaw
			b.look_yaw = a.yaw
			a.body = b
			a.down = 0.0
			players.strays[a.id] = b
			tell(a)
		elif a.body != null and d > AROUND + 25.0:
			_away(a)


## Every physics step.
func step(dt: float) -> void:
	for a: Actor in all.values():
		if a.body == null:
			continue
		var at := a.body.at()
		if players.solids != null and not players.solids.want(at.x, at.z):
			continue
		var cmd := Cmd.new()
		cmd.yaw = a.yaw
		if a.body.stun >= Body.OUT or combat.is_down(a.id) or a.body.mode == Body.Mode.DOWN:
			a.down += dt
			if a.down > LIES:
				_get_up(a)
		elif a.body.mode == Body.Mode.GROUND:
			a.down = 0.0
			cmd.gesture = int(a.waves)
			var least := SEES
			for b: Body in players.bodies.values():
				var to := (b.at() - at) * Vector3(1, 0, 1)
				if to.length() < least and to.length() > 0.3:
					least = to.length()
					cmd.yaw = atan2(-to.x, -to.z)
			var home := (a.at - at) * Vector3(1, 0, 1)
			if home.length() > 0.9:
				cmd.yaw = atan2(-home.x, -home.z)
				cmd.move = Vector2(0, 1)
				cmd.buttons = Cmd.B.WALK
		a.body.step(cmd)
		if at.y < a.at.y - 3.0:        # off the pier
			_get_up(a)


func _get_up(a: Actor) -> void:
	a.down = 0.0
	if combat.wounds.has(a.id):
		(combat.wounds[a.id] as Combat.Wounds).mend()
	combat._down.erase(a.id)
	a.body.rise()
	a.body.velocity = Vector3.ZERO
	a.body.health = 100.0
	if a.body.at().distance_to(a.at) > 6.0:
		a.body.put(a.at + Vector3.UP * 0.1)
	Net.calls.send(&"back", a.id)


func tell(a: Actor) -> void:
	var at := a.body.at()
	var x := Players.looks(a.body)
	if Game.people.has(a.id) and a.said.size() == 2 and a.said[1] == x and (a.said[0] as Vector3).distance_to(at) < 0.03 and Game.people.velocity(a.id).length() < 0.05:
		return
	a.said = [at, x]
	Game.people.set_motion(a.id, at.x, at.y, at.z, a.body.velocity if a.body.velocity.length() > 0.15 else Vector3.ZERO, x, 10.0)


func share() -> void:
	for a: Actor in all.values():
		if a.body != null:
			tell(a)
