extends Node
## Two kinds of eyes on the city (data/police/cameras.json), and one that only reads plates:
##
##   shop     over a door, looks at the sidewalk. It tells nobody: an officer has to come and ask for the recording. It can be
##            shot, or looped at the box by the door, which also clears what it has
##   cloud    a dome over a big crossing that sees all round, or a small one on a wall (`wall`). What it sees goes up over the
##            air and is with the police a few seconds later, so breaking it only helps from then on
##   reader   over a road, or on a thin post with a solar panel beside a small one (`solar`). Only sees plates, and tells at
##            once about one that is wanted. Its shutter is only so quick: a car fast enough goes by as a smear. A car
##            without a plate is still a car of some model and color
##
## A bullet breaks any of them, and a car takes the thin posts down.
##
## Where they are follows from the baked map, the same on every machine. The host does the looking. What a camera knows is what
## can be seen from up there (Senses.made_out): a covered face stays covered, a jacket doesn't. It never knows which player it
## was, so all of it goes to whoever's case or file it fits. docs/systems/cameras.md.

const Life := preload("res://src/vehicles/life/life.gd")
const Senses := preload("res://src/pop/senses.gd")
const Minds := preload("res://src/pop/minds.gd")
const Memory := preload("res://src/pop/memory.gd")
const Police := preload("res://src/police/police.gd")
const Book := preload("res://src/police/book.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Combat := preload("res://src/combat/combat.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Origin := preload("res://src/world/origin.gd")
const Graph := preload("res://src/roads/graph.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/police/cameras.json"
const EVERY := 6                   # ticks between two looks at the same player
const CELL := 48.0                 # m, the squares they are sorted into
const SHARP := 1.25                # how much better than an eye at the same share of its reach
const NIGHT := 0.55                # they see at least that well in the dark
const REACH := 1.15                # m to a box
const BIG := 0.24                  # m around its middle a bullet does it
const TAPE := 24                   # recordings it keeps
const SHOWN := 3                   # as many of the ones that see somebody are told to them
const KNOCK := 4.0                 # m/s at which a car takes a thin post down
const HOUR := 3600.0

signal turned(c: Cam)              # on every machine: broken, looped, back again

enum K { SHOP, CLOUD, READER }
enum St { ON, LOOPED, BROKEN, DOWN }      # DOWN: the post lies in the road
enum Read { NONE, YES, FAST, BLANK }      # what a reader made of a car: its plate, a smear, no plate to read

class Cam:
	var n := 0
	var id := ""                   # stays the same as long as the map does
	var kind := K.SHOP
	var at := Vector3.ZERO         # the lens
	var foot := Vector3.ZERO       # what it hangs on: the ground under a post, the wall behind a bracket
	var yaw := 0.0                 # where it looks, as Body.yaw
	var turn := 0.0                # how the post or the wall stands
	var arm := 0.0                 # m from the post to the lens
	var wide := PI                 # to either side
	var far := 20.0
	var box := Vector3.INF         # where its recorder is
	var box_turn := INF            #   and how it hangs, INF: like the camera
	var state := St.ON
	var until := 0.0               # game s: when that is over
	var room: Rooms.Room = null    # the shop it hangs in
	var cloud := false             # and its pictures are somewhere else already
	var wall := false              # a city camera on a wall instead of a dome
	var solar := false             # a reader on a thin post beside the road
	var quick := INF               # m/s up to which it can read a plate
	var tape: Array = []           # [{case, what, desc, car, plates, at, t}], newest last

var row: Dictionary
var list: Array[Cam] = []
var world: Origin
var players: Players
var cars: Cars
var combat: Combat
var minds: Minds
var police: Police
var mine := 0                      # on every machine: which kinds see our own player, one bit each
var on_me := PackedInt32Array()    #   the numbers of the ones that do, the clearest picture first
var read := Read.NONE              #   and what the last reader we came by made of us
var read_by := -1                  #   its number
var work: Dictionary = {}          # host: peer -> [camera, s, of how many]
var busy := 0.0                    # our own work at a box, 0 .. 1
var inside: Dictionary = {}        # number of a door -> the cameras in the shop behind it
var _saves: Dictionary = {}
var _by: Dictionary = {}           # Vector2i -> the cameras that may see something there
var _boxes: Dictionary = {}        # Vector2i -> cameras whose box is around there
var _sees: Dictionary = {}         # peer -> [tick each kind saw them last]
var _told: Dictionary = {}         # peer -> [bits, numbers, Read, reader]
var _reads: Dictionary = {}        # peer -> [reader, Read, tick]
var _feet: Dictionary = {}         # camera number -> what one bumps into
var _thin: Dictionary = {}         # Vector2i -> thin posts around there
var _soft: Dictionary = {}         # camera number -> s it gives way for
var _due: Array = []               # what is on its way: [s, Callable]
var _recent: Array = []            # what was done lately: {id, case, what, at, t}
var _sent: Dictionary = {}         # "camera case" -> how much of it was sent already
var _again: Dictionary = {}        # "force case or file" -> s until which nothing more is said about it
var _posts: Node3D


func setup(p_police: Police, places: Dictionary, insides: Array) -> void:
	police = p_police
	minds = police.minds
	combat = police.combat
	players = police.players
	cars = police.cars
	world = combat.world
	row = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	_over_doors(places.doors, insides)
	_in_shops(insides)
	_over_crossings(police.town.graph, places.get("props", []))
	_over_roads(police.town.graph)
	_beside_roads(police.town.graph)
	for c in list:
		var r := ceili(c.far / CELL)
		var m := Vector2i((Vector2(c.at.x, c.at.z) / CELL).floor())
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				(_by.get_or_add(m + Vector2i(x, y), []) as Array).append(c)
		if c.solar:
			for x in range(-1, 2):
				for y in range(-1, 2):
					(_thin.get_or_add(m + Vector2i(x, y), []) as Array).append(c)
		if c.box != Vector3.INF:
			var b := Vector2i((Vector2(c.box.x, c.box.z) / CELL).floor())
			for x in range(-1, 2):
				for y in range(-1, 2):
					(_boxes.get_or_add(b + Vector2i(x, y), []) as Array).append(c)


# ------------------------------------------------------------------------------------------------------- where they are
func _new(kind: K, id: String) -> Cam:
	var c := Cam.new()
	var r: Dictionary = row[["shop", "cloud", "reader"][kind]]
	c.n = list.size()
	c.id = id
	c.kind = kind
	c.wide = deg_to_rad(float(r.wide))
	c.far = float(r.far)
	list.append(c)
	return c


## 0 .. 1 out of a name, always the same.
static func _share(id: String) -> float:
	return float(hash("camera " + id) % 1000) / 1000.0


## A bracket beside the door, its box on the other side at the height of a hand.
func _over_doors(doors: Array, insides: Array) -> void:
	var rooms := {}
	var own := {}                      # shops with cameras of their own, which go where the shop's do
	for r: Rooms.Room in insides:
		if r.kind != "plan":
			rooms[r.door] = r
		if not r.camera.is_empty():
			own[r.door] = true
	var uses: Dictionary = row.shop.uses
	for i in doors.size():
		var d: Dictionary = doors[i]
		var r: Rooms.Room = rooms.get(i)
		var store := r != null and r.row.has("camera")
		if _share(String(d.id)) >= float(uses.get(String(d.use), 0.0)) and not store or r != null and not store:
			continue
		var yaw := float(d.yaw)
		var way := Basis(Vector3.UP, yaw)
		var door := Vector3(float(d.x), float(d.y), float(d.z))
		var side := 1.0 if _share(String(d.id) + "side") < 0.5 else -1.0
		var up := not store and not own.has(i) and _share(String(d.id) + "up") < float(row.shop.uploads)
		var c := _new(K.CLOUD if up else K.SHOP, String(d.id))
		c.wall = up
		if up:
			c.wide = deg_to_rad(float(row.cloud.wall[0]))
			c.far = float(row.cloud.wall[1])
		c.quick = float(row.cloud.quick)
		c.turn = yaw
		c.foot = door + way * Vector3(side * 1.5, float(row.shop.high), 0.0)
		c.at = c.foot + way * Vector3(0.0, -0.08, 0.42)
		c.yaw = wrapf(yaw + PI - side * 0.62, -PI, PI)       # across the door and down the sidewalk
		if up:
			continue                   # no box: there is nothing in the building
		c.box = door + way * Vector3(-side * 1.35, 1.45, 0.06)
		if store:
			var x: Dictionary = r.row.camera
			var in_ := _new(K.SHOP, String(d.id) + "_in")
			in_.turn = r.yaw + float(x.wall)
			in_.foot = r.spot(x.at)
			in_.at = in_.foot + Basis(Vector3.UP, in_.turn) * Vector3(0.0, -0.08, 0.42)
			in_.yaw = r.yaw + float(x.face)
			in_.box = r.spot(x.box)
			c.box = in_.box            # one recorder for both, in the back
			in_.room = r
			inside[r.door] = [in_]


## In every shop that has one (src/crime/store_rules.gd): in a corner of it, and a recorder or a router somewhere in there.
func _in_shops(insides: Array) -> void:
	for r: Rooms.Room in insides:
		if r.camera.is_empty() or r.door < 0:
			continue
		var c := _new(K.SHOP, r.id + "_in")
		c.room = r
		c.cloud = bool(r.camera.cloud)
		c.turn = r.yaw + float(r.camera.wall)
		c.foot = r.spot(r.camera.at)
		c.at = c.foot + Basis(Vector3.UP, c.turn) * (Vector3(0.0, -0.2, 0.25) if c.cloud else Vector3(0.0, -0.08, 0.42))
		c.yaw = r.yaw + float(r.camera.face)
		c.box = r.spot(r.camera.box)
		c.box_turn = r.yaw + float(r.camera.turn)
		inside[r.door] = [c]


## A post of its own at a corner of every so manieth crossing with lights.
func _over_crossings(g: Graph, props: Array) -> void:
	var done := {}
	for p: Array in props:
		if String(p[0]) != "signal":
			continue
		var at := Vector3(float(p[1]), float(p[2]), float(p[3]))
		var n := -1
		var least := 26.0
		for k in g.nodes.size():
			var d := (g.nodes[k].pos as Vector3).distance_to(at)
			if d < least and not (g.nodes[k].signal as Dictionary).is_empty():
				least = d
				n = k
		if n < 0 or done.has(n):
			continue
		done[n] = true
		if done.size() % int(row.cloud.every) != 1:
			continue
		var yaw := float(p[4])
		var c := _new(K.CLOUD, "x%d" % n)
		c.turn = yaw
		c.quick = float(row.cloud.quick)
		c.foot = at + Basis(Vector3.UP, yaw) * Vector3(0.95, 0.0, 0.0)
		c.arm = -0.9
		c.at = c.foot + Basis(Vector3.UP, yaw) * Vector3(c.arm, float(row.cloud.high), 0.0)


## A post beside the road with its arm over it.
func _over_roads(g: Graph) -> void:
	var count := {}
	for i in g.edges.size():
		var e: Dictionary = g.edges[i]
		var every := int((row.reader.every as Dictionary).get(String(e.cls), 0))
		if every == 0 or float(e.length) < float(row.reader.long) or String(e.deck) in Graph.HIDDEN:
			continue
		count[e.cls] = int(count.get(e.cls, 0)) + 1
		if int(count[e.cls]) % every != 1:
			continue
		var pts: PackedVector3Array = e.points
		var k := maxi(pts.size() / 2, 1)
		var dir := ((pts[k] - pts[k - 1]) * Vector3(1, 0, 1)).normalized()
		var right := Vector3(-dir.z, 0.0, dir.x)
		var c := _new(K.READER, "r%d" % i)
		var half := float(e.width) * 0.5 + (0.5 if String(e.cls) == "freeway" else 0.9)
		c.foot = (pts[k] + pts[k - 1]) * 0.5 + right * half
		c.turn = atan2(-right.z, right.x)          # its x points away from the road
		c.arm = -half * 0.75
		c.at = c.foot - right * half * 0.75 + Vector3.UP * float(row.reader.high)
		c.quick = float((row.reader.quick as Dictionary)[String(e.cls)])


## Thin posts at the curb of smaller streets, a panel on top and one lens that looks at the cars that have gone by.
func _beside_roads(g: Graph) -> void:
	var x: Dictionary = row.reader.solar
	var k := 0
	for i in g.edges.size():
		var e: Dictionary = g.edges[i]
		if not (x.on as Array).has(String(e.cls)) or float(e.length) < float(x.long) or String(e.deck) != "":
			continue
		k += 1
		if k % int(x.every) != 1:
			continue
		var pts: PackedVector3Array = e.points
		var n := maxi(pts.size() / 2, 1)
		var dir := ((pts[n] - pts[n - 1]) * Vector3(1, 0, 1)).normalized()
		if _share("post %d" % i) < 0.5:
			dir = -dir
		var right := Vector3(-dir.z, 0.0, dir.x)
		var c := _new(K.READER, "s%d" % i)
		c.solar = true
		c.foot = (pts[n] + pts[n - 1]) * 0.5 + right * (float(e.width) * 0.5 + 0.55)
		c.turn = atan2(-dir.x, -dir.z)             # its -z goes along with the traffic
		c.at = c.foot + dir * 0.2 + Vector3.UP * float(x.high)
		c.yaw = atan2(-(dir - right * 0.35).x, -(dir - right * 0.35).z)
		c.wide = deg_to_rad(float(x.wide))
		c.far = float(x.far)
		c.quick = float(x.quick)


# --------------------------------------------------------------------------------------------------------------- the game
func _ready() -> void:
	_stand()
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).wires = self)
	for b: Body in players.bodies.values():
		b.wires = self
	Net.calls.on(&"camera", _hear)
	Net.calls.on(&"watched", func(_from: int, x: Array) -> void:
		mine = int(x[0])
		on_me = x[1]
		read = int(x[2]) as Read
		read_by = int(x[3]))
	Net.calls.on(&"camera_work", func(_from: int, k: float) -> void: busy = k)
	if not Net.is_host() or Game.state == null:
		return
	_saves = Game.state.police.get_or_add("cameras", {})
	for c in list:
		if _saves.has(c.id):
			c.state = int(_saves[c.id][0]) as St
			c.until = float(_saves[c.id][1])
			_foot(c)
	minds.done.connect(_done)
	combat.shot.connect(_shot)
	players.left.connect(func(peer: int) -> void:
		_sees.erase(peer)
		_told.erase(peer)
		_reads.erase(peer)
		work.erase(peer))
	Net.player_ready.connect(func(peer: int) -> void:
		for c in list:
			if c.state != St.ON:
				Net.calls.send(&"camera", [c.n, c.state], peer))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"camera", &"watched", &"camera_work"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	_due.clear()


## The posts can be walked and driven into.
func _stand() -> void:
	_posts = Node3D.new()
	_posts.position = world.from_world(0.0, 0.0, 0.0)
	world.add_child(_posts)
	for c in list:
		if c.kind == K.SHOP or c.wall:
			continue
		var b := StaticBody3D.new()
		b.set_meta(&"material", "sheet_metal")
		var s := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = Vector3(0.22, 7.0, 0.22) if not c.solar else Vector3(0.12, 4.2, 0.12)
		s.shape = x
		b.add_child(s)
		b.position = c.foot + Vector3.UP * x.size.y * 0.5
		_posts.add_child(b)
		_feet[c.n] = s


## Nothing to bump into any more once it lies there.
func _foot(c: Cam) -> void:
	if c.solar and _feet.has(c.n):
		(_feet[c.n] as CollisionShape3D).set_deferred(&"disabled", c.state == St.DOWN)


func _hear(_from: int, x: Array) -> void:
	if int(x[0]) < list.size():
		list[int(x[0])].state = int(x[1]) as St
		_foot(list[int(x[0])])
		turned.emit(list[int(x[0])])


func turn(c: Cam, s: St, hours: float) -> void:
	c.state = s
	c.until = Clock.game_s + hours * HOUR
	_foot(c)
	turned.emit(c)
	if s == St.ON:
		_saves.erase(c.id)
	else:
		_saves[c.id] = [s, c.until]
	for peer: int in players.bodies:
		if peer != Net.my_peer():
			Net.calls.send(&"camera", [c.n, s], peer)


func near_to(at: Vector3) -> Array:
	return _by.get(Vector2i((Vector2(at.x, at.z) / CELL).floor()), [])


# --------------------------------------------------------------------------------------------------------------- looking
## m/s up to which this one reads a plate. Rain on the glass and in the air makes it slower.
func quick(c: Cam) -> float:
	return c.quick * lerpf(float(row.reader.rain), 1.0, clampf(Senses.air, 0.0, 1.0))


## What a camera gets of the plate on that car.
func reads(c: Cam, r: Cars.Row) -> Read:
	if r == null or Cars.Models.pedal(r.model):
		return Read.NONE
	if Vector2(r.vel.x, r.vel.z).length() > quick(c):
		return Read.FAST
	return Read.YES if Life.legible(r) else Read.BLANK


## The next reader on the way somebody drives, for the machine of whoever does: {cam, d (m), quick (m/s)} or {}.
func ahead(r: Cars.Row, most: float = 110.0) -> Dictionary:
	var flat := Vector3(r.vel.x, 0, r.vel.z)
	if flat.length() < 4.0:
		return {}
	var dir := flat.normalized()
	var best := {}
	for c in list:
		if c.kind != K.READER or c.state != St.ON:
			continue
		var to := (c.at - r.at) * Vector3(1, 0, 1)
		var along := to.dot(dir)
		if along < -2.0 or along > most or (to - dir * along).length() > 7.0 + along * 0.09 or absf(c.foot.y - r.at.y) > 5.0:
			continue
		if best.is_empty() or along < float(best.d):
			best = {"cam": c, "d": maxf(along, 0.0), "quick": quick(c)}
	return best


## 0 .. 1: how much a camera makes out of somebody, walls and all.
func sees(c: Cam, b: Body) -> float:
	if c.state != St.ON:
		return 0.0
	var riding := b.mode == Body.Mode.RIDE and cars.rows.has(b.ride)
	if c.kind == K.READER and not riding:
		return 0.0
	var at := b.at() + Vector3.UP * (0.95 if riding else (1.45 if b.stance == Body.Stance.STAND else 0.6))
	var to := at - c.at
	var d := to.length()
	if d > c.far or b.health <= 0.0 or c.room != null and not c.room.holds(b.at()):
		return 0.0
	if c.wide < PI and Vector2(to.x, to.z).length() > 0.8 and absf(angle_difference(c.yaw, atan2(-to.x, -to.z))) > c.wide:
		return 0.0
	var skip: Array[RID] = []
	if riding and (cars.rows[b.ride] as Cars.Row).car != null:
		skip.append((cars.rows[b.ride] as Cars.Row).car.get_rid())
	if not combat._wall(c.at, at, skip).is_empty():
		return 0.0
	var how := SHARP * (1.0 - d / c.far) * maxf(minds._light(b.at()), NIGHT) * clampf(Senses.air + 0.25, 0.0, 1.0)
	return clampf(how * (0.45 * Life.through(cars.rows[b.ride]) if riding else 1.0), 0.03, 1.0)


func _tick(dt: float) -> void:
	var t0 := Cost.begin()
	var now := Police.now()
	var k := 0
	for peer: int in players.bodies:
		k += 1
		if (Clock.tick_count + k) % EVERY == 0:
			_look(peer, now)
	_work(dt)
	for i in range(_due.size() - 1, -1, -1):
		if now >= float(_due[i][0]):
			var f: Callable = _due[i][1]
			_due.remove_at(i)
			f.call()
	if Clock.tick_count % 30 == 11:
		_recent = _recent.filter(func(r: Dictionary) -> bool: return now - float(r.t) < float(row.flight[0]))
		_pull(now)
		for c in list:
			if c.state != St.ON and Clock.game_s >= c.until:
				turn(c, St.ON, 0.0)
	Cost.end(&"cameras", t0)


func _look(peer: int, now: float) -> void:
	var b: Body = players.bodies[peer]
	var id := Players.id_of(peer)
	var ticks: Array = _sees.get_or_add(peer, [-999, -999, -999])
	var got: Array = []                # [how, number]
	if not police._jail.has(id):
		for c: Cam in near_to(b.at()):
			var how := sees(c, b)
			if how <= 0.0:
				continue
			got.append([how, c.n])
			var x := _shows(c, id, b, how)
			if c.kind == K.READER:
				var what := reads(c, cars.rows.get(b.ride))
				var was: Array = _reads.get(peer, [-1, Read.NONE, -999])
				# One clear look is enough for it, however fast they were before or after.
				if int(was[0]) != c.n or Clock.tick_count - int(was[2]) > 90 or int(was[1]) != Read.YES:
					_reads[peer] = [c.n, what, Clock.tick_count]
				else:
					was[2] = Clock.tick_count
				if what == Read.FAST:
					continue               # nothing but a smear
				if what == Read.BLANK:
					_nameless(c, cars.rows.get(b.ride), now)
			ticks[c.kind] = Clock.tick_count
			for r: Dictionary in _recent:
				if int(r.id) == id and b.at().distance_to(r.at) < float(row.flight[1]):
					_record(c, r, x)
			if c.kind != K.SHOP:
				_compare(c, x, b.at(), now)
	var bits := 0
	for k in 3:
		bits |= int(Clock.tick_count - int(ticks[k]) < (40 if k == K.READER else EVERY * 2)) << k
	got.sort_custom(func(a: Array, o: Array) -> bool: return a[0] > o[0])
	var was_read: Array = _reads.get(peer, [-1, Read.NONE, -999])
	var fresh: bool = Clock.tick_count - int(was_read[2]) < 75
	# In the order they were in while it is the same ones, so that no picture jumps.
	var nums := PackedInt32Array()
	for g: Array in got.slice(0, SHOWN):
		nums.append(int(g[1]))
	var tell := [bits, nums, int(was_read[1]) if fresh else Read.NONE, int(was_read[0]) if fresh else -1]
	var old: Array = _told.get(peer, [0, PackedInt32Array(), 0, -1])
	if old[0] == tell[0] and old[2] == tell[2] and old[3] == tell[3] and _same_ones(old[1], nums):
		return
	_told[peer] = tell
	Net.calls.send(&"watched", tell, peer)


static func _same_ones(a: PackedInt32Array, b: PackedInt32Array) -> bool:
	if a.size() != b.size():
		return false
	for n in a:
		if not b.has(n):
			return false
	return true


## A car without a plate went by a reader: a model and a color, and officers around keep an eye out for it. If one like it is
## on the run right now that is enough to look there.
func _nameless(c: Cam, r: Cars.Row, now: float) -> void:
	police.stops.flag(r.id, now + float(row.reader.flag))
	var f := police.agencies.whose(c.at)
	for case: Book.Case in f.book.cases:
		if case.state in [Book.State.CHASE, Book.State.CLOSED] or case.car.is_empty() or not Dossier.same_car(case.car, {"model": r.model, "color": r.color}) or now - maxf(case.opened, case.seen) > float(row.reader.fresh):
			continue
		var key := "n%d %d" % [f.n, case.id]
		if now < float(_again.get(key, 0.0)):
			return
		_again[key] = now + 9.0
		var at := r.at
		_later(c, func() -> void: _spotted(f, case, {"desc": {}, "car": {"model": r.model, "color": r.color}, "plates": []}, at, c.kind))
		return


## What is in the picture: {desc, car, plates}.
func _shows(c: Cam, id: int, b: Body, how: float) -> Dictionary:
	var plate := police.plate_of(b)
	var d := b.at().distance_to(c.at)
	var what := reads(c, cars.rows.get(b.ride)) if b.mode == Body.Mode.RIDE else Read.NONE
	return {"desc": Senses.made_out(Minds.worn(id), how) if c.kind != K.READER else {}, "car": police._car_of(b) if c.kind != K.READER or what != Read.FAST else {},
		"plates": [plate] if plate != "" and what == Read.YES and (c.kind == K.READER or d < c.far * 0.45) else []}


## Somebody did something: every camera around that has them in view has it too.
func _done(what: String, by: int, at: Vector3, case: int, _loud: float) -> void:
	if float(Memory.deed(what).grave) < 2.0 or Police.Officer.is_one(minds.victim):
		return
	var b := police._body(by)
	if b == null or what == "shots" and minds._at_the_range(at):
		return
	_recent.append({"id": by, "case": case, "what": what, "at": at, "t": Police.now()})
	for c: Cam in near_to(b.at()):
		var how := sees(c, b)
		if how > 0.0:
			_record(c, _recent[-1], _shows(c, by, b, how))


## Into the recorder, or off to the police if that is where it is wired to. Only what is new.
func _record(c: Cam, r: Dictionary, x: Dictionary) -> void:
	if c.kind == K.SHOP:
		for t: Dictionary in c.tape:
			if int(t.case) == int(r.case):
				(t.desc as Dictionary).merge(x.desc)
				if (t.car as Dictionary).is_empty():
					t.car = x.car
				for p: String in x.plates:
					if not (t.plates as Array).has(p):
						(t.plates as Array).append(p)
				return
		c.tape.append({"case": r.case, "what": r.what, "desc": (x.desc as Dictionary).duplicate(), "car": x.car, "plates": (x.plates as Array).duplicate(), "at": r.at, "t": r.t, "place": x.get("place", -1), "by": Players.peer_of(int(r.id))})
		if c.tape.size() > TAPE:
			c.tape.pop_front()
		return
	var key := "%d" % int(r.case)
	var much := (x.desc as Dictionary).size() + (x.plates as Array).size() * 3 + int(not (x.car as Dictionary).is_empty())
	if much <= int(_sent.get(key, 0)):
		return
	_sent[key] = much
	var f := police.agencies.whose(r.at)
	_later(c, func() -> void:
		var known := f.book.cases.any(func(o: Book.Case) -> bool: return o.id == int(r.case))
		var case := f.book.report({"what": r.what, "x": r.at.x, "y": r.at.y, "z": r.at.z, "case": r.case, "desc": x.desc, "car": x.car, "plates": x.plates}, Police.now())
		if not known:
			police.radio._say(case, "", "radio_cam_call")
		police._take(case, 1.0))


func _later(c: Cam, f: Callable) -> void:
	var r: Array = row.cloud.delay if c.kind == K.CLOUD else row.reader.delay
	_due.append([Police.now() + police.dice.randf_range(float(r[0]), float(r[1])), f])


# --------------------------------------------------------------------------------------------- whoever is wanted already
func _compare(c: Cam, x: Dictionary, at: Vector3, now: float) -> void:
	var f := police.agencies.whose(c.at)
	var plate := String(x.plates[0]) if not (x.plates as Array).is_empty() else ""
	if (x.desc as Dictionary).is_empty() and plate == "":
		return
	if police.identity != null:
		police.identity.seen(f, x.desc)
	for case: Book.Case in f.book.cases:
		if case.state == Book.State.CHASE or not f.book.recognized(case, x.desc, x.car, at, now, plate):
			continue
		var key := "c%d %d" % [f.n, case.id]
		if now < float(_again.get(key, 0.0)):
			return
		_again[key] = now + 9.0
		_later(c, func() -> void: _spotted(f, case, x, at, c.kind))
		return
	var key := "f%d %s" % [f.n, plate if plate != "" else str(x.desc)]
	if now < float(_again.get(key, 0.0)):
		return
	_again[key] = now + 12.0
	if _again.size() > 200:
		_again.clear()
	var file := f.book.on_file(x.desc, x.car, plate)
	if not file.is_empty():
		_later(c, func() -> void:
			Dossier.add(file, x.desc, x.car, x.plates, Clock.game_s)
			if int(file.warrant) >= int(row.file):
				var case := f.book.reopen(file, at, Police.now())
				f.book.learn(case, x)
				police.radio._say(case, "", "radio_plate" if c.kind == K.READER else "radio_cam")
				police._take(case, 2.0))


## They were seen there a moment ago: the search moves, and lasts a little longer, but nobody has eyes on them.
func _spotted(f: Police.Force, case: Book.Case, x: Dictionary, at: Vector3, kind: K) -> void:
	if case.state == Book.State.CHASE or case.state == Book.State.CLOSED:
		return
	for k: String in x.desc:           # what they wear now
		case.desc[k] = x.desc[k]
	f.book.learn(case, x)
	case.last = at
	case.vel = Vector3.ZERO
	if case.seen >= 0.0:
		case.seen = maxf(case.seen, Police.now() - f.book.by_level("lose", case.level) * 0.5)
	police.radio._say(case, "", "radio_plate" if kind == K.READER else "radio_cam")
	if case.units.is_empty():
		police._take(case, 1.0)


## Officers on the scene ask the shops around for what they have.
func _pull(now: float) -> void:
	for case in police.cases():
		if case.here < 0.0 or now - case.here < float(row.shop.pulled) or case.asked.has(&"tapes"):
			continue
		case.asked[&"tapes"] = true
		for c: Cam in near_to(case.at):
			if c.kind != K.SHOP or c.at.distance_to(case.at) > float(row.shop.near):
				continue
			for t: Dictionary in c.tape:
				if int(t.case) == case.id or (t.at as Vector3).distance_to(case.at) < 25.0 and absf(float(t.t) - case.opened) < 90.0 and Book.same(t.desc, case.desc):
					police.forces[case.force].book.learn(case, t)
					police.radio._say(case, "", "radio_tape")
					return


# ------------------------------------------------------------------------------------------------- what can be done to one
## Whoever breaks one that sends its pictures away is in the last of them.
func _shot(id: int, _gun: String, from: Vector3, rays: PackedVector3Array, _mine: bool) -> void:
	var seen := {}
	for ray in rays:
		for m in 3:                    # the squares along the way
			var at := from + ray * (m * CELL * 0.5)
			for c: Cam in near_to(at):
				if c.state in [St.BROKEN, St.DOWN] or seen.has([c.n, ray]):
					continue
				seen[[c.n, ray]] = true
				var to := c.at - from
				var s := to.dot(ray)
				if s < 0.0 or s > 90.0 or (to - ray * s).length() > BIG or not combat._wall(from, c.at - ray * 0.15).is_empty():
					continue
				_smash(c, St.BROKEN, id)


func _smash(c: Cam, s: St, by: int) -> void:
	if by != 0 and police._body(by) != null:
		minds.deed("tampering", by, (police._body(by) as Body).at())
	turn(c, s, float((row[["shop", "cloud", "reader"][c.kind]] as Dictionary).fixed))


## A car into a thin post: it gives way to anything that comes fast, on every machine at once, and the host says that it lies.
func _physics_process(dt: float) -> void:
	for n: int in _soft.keys():
		_soft[n] = float(_soft[n]) - dt
		if float(_soft[n]) <= 0.0:
			_soft.erase(n)
			(_feet[n] as CollisionShape3D).disabled = list[n].state == St.DOWN
	for r: Cars.Row in cars.near_:
		var v := Vector2(r.vel.x, r.vel.z).length()
		if v < KNOCK:
			continue
		var m := Vector2i((Vector2(r.at.x, r.at.z) / CELL).floor())
		for c: Cam in _thin.get(m, []):
			if c.state == St.DOWN or c.foot.distance_squared_to(r.at) > pow(4.5 + v * 0.1, 2.0):
				continue
			(_feet[c.n] as CollisionShape3D).disabled = true
			_soft[c.n] = 0.4
			if not Net.is_host():
				continue
			var s: Dictionary = Cars.Models.row(r.model).shape
			var p := r.xf().affine_inverse() * (c.foot + Vector3.UP * 0.5)
			if absf(p.x) < float(s.width) * 0.5 + 0.12 and p.z > float(s.get("nose", -1.0)) - 0.2 and p.z < float(s.get("back", 1.0)) + 0.2:
				_smash(c, St.DOWN, Players.id_of(int(r.riders[0])) if r.riders.has(0) else 0)
				if r.car != null:
					r.car.linear_velocity *= 0.95


## Body asks here, as it does for tills: the box within reach, 1 + its camera's number, 0 = none.
func near(b: Body) -> int:
	if b.mode != Body.Mode.GROUND or b.holds != 0 or b.stun > 0.0:
		return 0
	var at := b.at()
	for c: Cam in _boxes.get(Vector2i((Vector2(at.x, at.z) / CELL).floor()), []):
		var to := c.box - at
		if absf(to.x) < REACH and absf(to.z) < REACH and to.y > 0.2 and to.y < 2.2 and Vector2(to.x, to.z).length() < REACH \
				and (to * Vector3(1, 0, 1)).normalized().dot(Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw))) > 0.2 and c.state == St.ON:
			return c.n + 1
	return 0


func handle(n: int) -> Vector3:
	return list[n - 1].box


func word(_b: Body, _n: int) -> String:
	if busy > 0.0:
		return "STAY THERE  %d%%" % roundi(busy * 100.0)
	var c := list[_n - 1]
	return "LOOP THE CAMERA" if c.room == null else ("UNPLUG THE CAMERA" if c.cloud else "CLEAR THE TAPE")


## Everything on the recorder this box belongs to.
func _same_box(c: Cam) -> Array:
	return (_boxes.get(Vector2i((Vector2(c.box.x, c.box.z) / CELL).floor()), []) as Array).filter(func(o: Cam) -> bool: return o.box == c.box)


func use(b: Body, n: int) -> void:
	if not Net.is_host() or b.again:
		return
	var peer: Variant = players.bodies.find_key(b)
	var c := list[n - 1]
	if peer == null or work.has(peer) or c.state != St.ON:
		return
	var has := _same_box(c).any(func(o: Cam) -> bool: return not o.tape.is_empty())
	work[peer] = [c, 0.0, float(row.shop.work) + (float(row.shop.wipe) if has else 0.0) if c.room == null else float(Rules.row(int(c.room.of.get("tier", 0))).wipe)]
	minds.deed("tampering", Players.id_of(peer), b.at())


func _work(dt: float) -> void:
	for peer: int in work.keys():
		var w: Array = work[peer]
		var c: Cam = w[0]
		var b: Body = players.bodies.get(peer)
		w[1] = float(w[1]) + dt
		var over := b == null or b.health <= 0.0 or near(b) != c.n + 1
		if not over and float(w[1]) >= float(w[2]):
			over = true
			for o: Cam in _same_box(c):
				if not o.cloud:
					o.tape.clear()
				if o.state == St.ON:
					turn(o, St.LOOPED, float(row.shop.loop))
		if over:
			work.erase(peer)
		if over or Clock.tick_count % 6 == 0:
			Net.calls.send(&"camera_work", 0.0 if over else clampf(float(w[1]) / float(w[2]), 0.01, 1.0), peer)
