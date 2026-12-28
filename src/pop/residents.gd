extends Node
## Everybody who lives here, all day long: 300 in the waterfront, 2,000 in the whole city. Host only; everyone sees them through Game.people like any player, and a
## client knows from `open` which shops have someone in them.
##
## How much one of them costs depends on who is near (m from the closest player):
##   real      under 80: moves every tick, steps round people, waits for cars, looks at who passes
##   light     under 400: moves six times a second, waits for lights
##   abstract  beyond, or indoors: looked at every other second, goes along its way in one go
## The way across town and what tomorrow brings are worked out on another thread (src/pop/thinker.gd).
## None of them has a body to bump into. Who gets shot, run down or has to jump gets one from src/pop/strays.gd, and comes
## back here once they have calmed down.

const Folk := preload("res://src/pop/folk.gd")
const Days := preload("res://src/pop/days.gd")
const Walks := preload("res://src/pop/walks.gd")
const Thinker := preload("res://src/pop/thinker.gd")
const Strays := preload("res://src/pop/strays.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Weather := preload("res://src/world/weather.gd")
const Town := preload("res://src/traffic/town.gd")
const Riders := preload("res://src/pop/riders.gd")
const Models := preload("res://src/vehicles/models.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const REAL := 80.0
const LIGHT := 400.0
const SQUARE := 7.0                # m, twice as far as anyone looks for somebody to step round
const SLACK := 8.0                 # m past a border before someone changes back
const EVERY := 5                   # ticks between two moves of a light one
const LOOKS_ROUND := 6.0           # s
const RUN := 5.4                   # m/s, scared
const PATIENCE := 75               # ticks they wait for somebody who stands in their way
const HEAR := 55.0                 # m a shot sends people running
const CLOSES := 450                # ticks without anyone at work before the sign turns
const TALK := 6                    # gestures nobody else makes: src/view/person.gd
const SMOKE := 7
const PHONE := 8
const HANDS := 9
const BAGGING := 10
const POINT := 2
const FILM := 15 | 1 << 4          # 15 and which: a byte more of how they look (looks())
const SHOVE := 15 | 2 << 4
const COWER := 15 | 3 << 4
const FISTS := 15 | 4 << 4
const HURT := 15 | 5 << 4          # down on a knee, holding where it hurts
const MOURN := 15 | 6 << 4         # hands folded, eyes down
const DRUM := 15 | 10 << 4         # sitting, two sticks on a row of buckets
const TRAY := 15 | 14 << 4         # carrying dinner
const SLEEP := 15 | 13 << 4        # in bed, on their back
const UNSEEN := 130.0              # m from a player at which nobody notices somebody who wasn't there before
const DESKS := 50                  # and from here to there desks upstairs in a shop
const TABLES := 70                 # and from here to there chairs at card tables, four to each: src/economy/cards.gd
const MAID := -3                   # goes from room to room in a hotel: src/economy/maids.gd says where they are
const PORTER := -4                 # carries dinner upstairs in one: src/economy/supper.gd
const HEAVY := -5                  # minds the money over a bar: src/crime/counting.gd
const GUEST := 99                  # has breakfast in a hotel: src/economy/breakfast.gd
const BEDS := 100                  # places in a room from here on are beds

enum Tier { REAL, LIGHT, ABSTRACT }
enum M { IN, OUT, WALK, BODY, GONE }

class Life:
	var one: Folk.One
	var mode := M.IN
	var tier := Tier.ABSTRACT
	var plan: Array[Days.Step] = []
	var day := 0                   # the day the plan is for
	var k := 0                     # the step they are at, or on their way to
	var at := Vector3.ZERO
	var yaw := 0.0
	var look := 0.0                # yaw of the head
	var vel := Vector3.ZERO
	# On the way:
	var pts := PackedVector3Array()
	var over: Array = []           # per stretch: the crossing it is, or null
	var i := 0                     # which stretch
	var s := 0.0                   # m along it
	var clear := false             # may cross this one
	var wait := 0.0                # s they have stood here
	var aside := 0.0               # m right of the line, stepping round someone
	var want := 0.0
	var slow := 1.0
	var blocked := 0               # the tick somebody began to stand right in their way
	var due := 0                   # not 0: stands there until the thinker has found the way with this number
	var head := PackedVector3Array()       # how that begins: out of a door
	var tomorrow: Array[Days.Step] = []    # the plan for day + 1, once it is made
	var off := 0.0                 # game time they leave home for the next step,
	var off_k := -1                #   worked out while at step k; -1 = not yet
	var asked := -1                # the day that was asked for last
	var fled := false              # this way leads away from something, not to the next step
	var scared := 0.0              # s left of running
	var nerve := -1.0              # s until it sinks in what just happened
	var wave := 0                  # how many others ran before them
	var fright := Vector3.ZERO     # where that was
	var seat := -1
	var nook: Array = []           # [door, which place in there (-1 = behind the counter, from BEDS on a bed)] in a room one can walk into
	var booked: Array = []         # [door, place in there] somebody keeps for them: a chair at a card table
	var pose := 0                  # in there: 1 sits, 2 lies
	var prowl := 0                 # out of bed because of a noise: 1 on the way to the front door, 2 looks round there, 3 on the way back, 4 at work from room to room
	# What src/pop/minds.gd has them do:
	var held := 0.0                # s they stand still for something
	var gaze := Vector3.INF        # what they look at,
	var gaze_t := 0.0              #   for that many more s
	var brisk := false             #   not on tiptoe: somebody knocks
	var post := -1                 # the door they are counted at as being at work
	var gesture := 0
	var last := 0                  # tick they were moved
	var told: Array = []           # [tick, at, vel, yaw, bytes]
	var back := 0.0                # GONE: game time someone new comes, or they do:
	var away := ""                 #   why they aren't here, if it is still them (src/pop/lifecycle.gd). "" = they are dead
	var fit := 1.0                 # how much of their pace a bad leg leaves them

signal looked(l: Life)                           # host: they are at their front door because of a noise
signal opened(door: int, on: bool)
signal died(l: Life)                 # for good. Whoever hears it may still change when somebody new comes (`back`)
signal calmed(l: Life)               # they are over it and on their way again
signal returned(l: Life, why: String)      # the same person is here again
signal moved_in(l: Life)             # somebody new
signal settled(l: Life)              # in a room where others see them, at the place they came for
signal steps_out(l: Life)            # and off again, out of that room
signal dodged(l: Life, by: int)      # had to jump out of the way of the car that person drives

var players: Players
var cars: Cars
var strays: Strays
var town: Town = null
var weather: Weather = null
var inn: Node = null               # src/economy/inn.gd: which bed in a hotel is whose
var counting: Node = null          # src/crime/counting.gd
var wanted := Callable()           # (Life) -> does this visitor come today? src/pop/lifecycle.gd. None: nobody visits
var walks: Walks
var folk: Folk
var days: Days
var lives: Array[Life] = []
var out: Dictionary = {}           # person id -> Life, everyone on the street
var close: Dictionary = {}         # those of them near enough to a player to be seen: real and light
var open: Dictionary = {}          # door -> true, those with someone at work; the same on a client
var seats: Dictionary = {}         # seat -> slot
var rooms: Dictionary = {}         # door -> its room (src/crime/rooms.gd): who goes in there is still to be seen
var stats := {"real": 0, "light": 0, "abstract": 0}
var panic: Dictionary = {}         # data/pop/tempers.json: how running spreads; empty = it doesn't
var dice: RandomNumberGenerator = null
var riders := Riders.new(self)     # who takes the bus
var steady: Dictionary = {}        # Life -> tick until which nothing makes them run
var _fear: Array = []              # [who began to run, how often that was passed on, for how many more looks]
var _in: Dictionary = {}           # door -> how many are at work there
var _eyes := PackedVector3Array()
var _real: Array[Life] = []
var _round := 0
var _turn := 0
var _ticket := 0
var _thinker: Thinker
var _news: Dictionary = {}         # doors that changed
var _soon: Dictionary = {}         # doors whose rooms are on their way -> who has something to do there: expect()
var _sought := 0
const SEEK := 4                    # ticks to look for them, less than interiors.gd takes to bring a room
const NOBODY: Array = []
var _by_car: Array = []
var _squares: Dictionary = {}      # Vector2i of SQUARE m -> the real ones in it


func setup(p_players: Players, p_cars: Cars, p_strays: Strays, p_walks: Walks) -> void:
	players = p_players
	cars = p_cars
	strays = p_strays
	walks = p_walks


func _ready() -> void:
	Net.calls.on(&"shops", _told_shops)
	if not Net.is_host():
		return
	players.crowd = self
	strays.calm.connect(_calm)
	strays.ended.connect(_ended)
	strays.laid.connect(func(id: int) -> void:
		if out.has(id):
			_gone_for_good(out[id]))
	players.fired.connect(func(peer: int, _s: Variant, _seen: float) -> void:
		if players.bodies.has(peer):
			scare((players.bodies[peer] as Body).at(), HEAR))
	Events.car_taken.connect(func(car: int, _by: int, _from: int) -> void:
		var r: Cars.Row = cars.rows.get(car)
		if r != null:
			scare(r.at, 16.0))
	Net.player_ready.connect(func(peer: int) -> void:
		if peer != Net.my_peer():
			Net.calls.send(&"shops", [open.keys(), []], peer))
	var kept: Dictionary = Game.state.people
	folk = Folk.new(walks, Game.state.rng.world_seed, kept.get("turns", {}), kept.get_or_add("stayed", {}), kept.get_or_add("posts", []))
	days = Days.new(folk)
	_look()
	for o in folk.all:
		lives.append(Life.new())
		lives[-1].one = o
	_thinker = Thinker.new(walks, days)
	days.rate = _rate()
	var today := Clock.day()
	var made := WorkerThreadPool.add_group_task(func(i: int) -> void:
		if folk.visits(i):
			return
		lives[i].plan = days.plan(lives[i].one, today - 1)
		lives[i].tomorrow = days.plan(lives[i].one, today), lives.size())
	WorkerThreadPool.wait_for_group_task_completion(made)
	for l in lives:
		l.day = today - 1
	for l in lives:
		var o := l.one
		var gone: Dictionary = kept.get("gone", {})
		if gone.has(o.slot):
			l.mode = M.GONE
			l.back = float(gone[o.slot])
			l.away = String((kept.get("away", {}) as Dictionary).get(o.slot, ""))
		elif folk.visits(o.slot):
			l.mode = M.GONE
		else:
			_settle(l)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"shops")
	if _thinker != null:
		_thinker.close()
	if players.crowd == self:
		players.crowd = null
	for l in lives:
		Game.people.drop(l.one.id)


# ---------------------------------------------------------------------------------------------------------- where they are
## Wherever their day has them right now: after loading, or when someone new comes.
func _settle(l: Life) -> void:
	var now := Clock.game_s
	if l.day != Clock.day() - 1 or l.plan.is_empty():
		l.day = Clock.day() - 1
		l.plan = days.plan(l.one, l.day)
		l.tomorrow = []
		l.off_k = -1
	if now >= l.plan[-1].until:
		_next_day(l)
	l.k = 0
	while l.k < l.plan.size() - 1 and l.plan[l.k + 1].at <= now:
		l.k += 1
	var go := _leaves(l)
	if l.k < l.plan.size() - 1 and now >= go:
		var from := l.plan[l.k]
		l.at = days.spot(from)
		l.k += 1
		_set_out(l, from, true)
		_advance(l, (now - go) / _rate() * l.one.pace)
	else:
		_arrive(l)


## The same for somebody who wasn't here until now: never out of thin air in front of a player.
func _appear(l: Life) -> void:
	l.plan = []
	_settle(l)
	if l.mode != M.IN and _away(l.at) < UNSEEN:
		_work(l, -1)
		_leave_seat(l)
		_vanish(l)
		l.pose = 0
		l.due = 0
		l.k = 0                        # still at home then, and off to wherever they should be
		l.mode = M.IN
		l.at = walks.door(l.one.home)


func _next_day(l: Life) -> void:
	l.day += 1
	l.plan = l.tomorrow if not l.tomorrow.is_empty() else days.plan(l.one, l.day)
	l.tomorrow = []
	l.off_k = -1


## Game seconds in a real one.
static func _rate() -> float:
	return float(Clock.snapshot().per_tick) * Clock.TICK_HZ


## When they go on to the next step: at the end of this one, except that nobody leaves home before they have to.
func _leaves(l: Life) -> float:
	var s := l.plan[l.k]
	if l.k >= l.plan.size() - 1:
		return s.until
	var n := l.plan[l.k + 1]
	if n.place == s.place and n.act != Days.Act.FRONT and s.act != Days.Act.FRONT:
		return maxf(s.until, n.at)
	if s.act == Days.Act.HOME:
		if l.off_k != l.k:             # where most people are most of the time, so it is worked out once
			l.off_k = l.k
			l.off = n.at - days.trip(l.one, days.spot(s), days.spot(n))
		return l.off
	return s.until


## Off to step k, from step `was` or, without one, from where they stand.
## now: don't wait for the thinker.
func _set_out(l: Life, was: Days.Step = null, now: bool = false) -> void:
	var s := l.plan[l.k]
	if wet_out(l, s.act):               # not in this: home, until it is time for the next thing
		s.act = Days.Act.HOME
		s.place = l.one.home
		s.with = -1
	var inside := _way_out(l)
	if not inside.is_empty():
		steps_out.emit(l)
	_leave_seat(l)
	_work(l, -1)
	if s.act == Days.Act.MEET:
		_invite(l, s)
	if s.act == Days.Act.BENCH or s.act == Days.Act.RAIL:
		if not _seat_free(s.place):
			s.place = _other_seat(s)
		seats[s.place] = l.one.slot
		l.seat = s.place
	var head := PackedVector3Array()
	var from := -1
	if was != null and (Days.indoors(was.act) or was.act == Days.Act.FRONT or was.act == Days.Act.MEET):
		from = walks.door_at[was.place]
		if not inside.is_empty():
			head.append_array(inside)
		elif Days.indoors(was.act):
			head.append_array([walks.before(was.place, -Walks.DEEP), walks.before(was.place, 0.5)])
		else:
			head.append(l.at)
	elif was != null and was.act in [Days.Act.STROLL, Days.Act.VIGIL]:
		from = was.place
		head.append(l.at)
	elif was != null:
		from = walks.seat_at[was.place]
		head.append(l.at)
	else:
		from = walks.nearest(l.at if inside.is_empty() else inside[-1])
		head.append(l.at)
		head.append_array(inside.slice(1))
	var to := -1
	match s.act:
		Days.Act.BENCH, Days.Act.RAIL: to = walks.seat_at[s.place]
		Days.Act.STROLL, Days.Act.VIGIL: to = s.place
		_: to = walks.door_at[s.place]
	if was != null and was.place == s.place and from == to:
		_follow(l, head, PackedInt64Array(), _tail(l, s))     # only out of the door and to the side
	elif now:
		_follow(l, head, walks.route(from, to), _tail(l, s))
	else:
		_follow(l, PackedVector3Array([head[0]]), PackedInt64Array(), PackedVector3Array())
		_ticket += 1
		l.due = _ticket
		l.head = head
		_thinker.way(l, _ticket, from, to)


## The last few steps: to the seat, beside the door, or in.
func _tail(l: Life, s: Days.Step) -> PackedVector3Array:
	match s.act:
		Days.Act.BENCH, Days.Act.RAIL: return PackedVector3Array([walks.seat(s.place)])
		Days.Act.STROLL: return PackedVector3Array()
		Days.Act.VIGIL: return PackedVector3Array([s.to])
		Days.Act.FRONT, Days.Act.MEET: return PackedVector3Array([_beside(l, s)])
	var tail := PackedVector3Array([walks.before(s.place, 0.5)])
	_find_nook(l, s)
	if l.nook.is_empty():
		tail.append(walks.before(s.place, -Walks.DEEP))
	else:
		tail.append_array(_way_in(l))
	return tail


## What the thinker has come up with.
func _hear(j: Thinker.Job) -> void:
	var l: Life = j.who
	if j.one != null:
		if j.one == l.one and j.day == l.day + 1:
			l.tomorrow = j.plan
	elif l.due == j.ticket and l.mode == M.WALK:
		_follow(l, l.head, j.ids, _tail(l, l.plan[l.k]))


func _follow(l: Life, head: PackedVector3Array, ids: PackedInt64Array, tail: PackedVector3Array) -> void:
	# Everybody keeps a little to one side, always the same, so two who walk together don't walk inside each other.
	var own := Vector3(fposmod(l.one.slot * 0.618, 1.0) - 0.5, 0, fposmod(l.one.slot * 0.382 + 0.3, 1.0) - 0.5) * 0.5
	l.pts = head
	l.over.clear()
	for k in maxi(head.size() - 1, 0):
		l.over.append(null)
	for k in ids.size():
		if not l.pts.is_empty():
			l.over.append(walks.crossing(ids[k - 1], ids[k]) if k > 0 else null)
		l.pts.append(walks.at[ids[k]] + own)
	for p in tail:
		l.over.append(null)
		l.pts.append(p)
	l.prowl = 0
	l.due = 0
	l.i = 0
	l.s = 0.0
	l.clear = false
	l.wait = 0.0
	l.slow = 1.0
	l.gesture = 0
	l.pose = 0
	l.at = l.pts[0]
	l.mode = M.WALK
	l.last = Clock.tick_count
	if not out.has(l.one.id):
		out[l.one.id] = l
		l.aside = 0.0
		l.want = 0.0
		l.told = []
		_rank(l)


## They are where step k is.
func _arrive(l: Life) -> void:
	if riders.waits(l):
		return
	if l.fled:                         # out of breath and round the corner: back to what they were doing
		l.fled = false
		l.scared = 0.0
		if Clock.game_s < l.plan[l.k].until or l.k >= l.plan.size() - 1:
			_set_out(l)
		else:
			l.k += 1
			_set_out(l)
		return
	var s := l.plan[l.k]
	l.vel = Vector3.ZERO
	l.aside = 0.0
	l.want = 0.0
	if l.prowl == 1:
		l.prowl = 2
		l.mode = M.OUT
		l.held = LOOKS_ROUND
		l.gaze = l.pts[maxi(l.pts.size() - 2, 0)]      # over the room they came through
		l.gaze_t = LOOKS_ROUND
		looked.emit(l)
		return
	l.prowl = 0
	if Days.indoors(s.act) and l.nook.is_empty():
		_find_nook(l, s)
	if Days.indoors(s.act) and not l.nook.is_empty():
		var place := _nook_of(l)
		l.mode = M.OUT
		l.at = rooms[s.place].spot(place.at)
		l.yaw = rooms[s.place].yaw_of(place)
		l.look = l.yaw
		l.gesture = 0
		if s.act == Days.Act.HOME:
			l.pose = 2 if int(l.nook[1]) >= BEDS else 1
			if l.pose == 2:
				l.at.y += 0.62
		elif int(l.nook[1]) >= TABLES:
			l.pose = int(int(l.nook[1]) != GUEST or place.has("sits"))
		if s.act == Days.Act.WORK:
			if int(l.nook[1]) >= DESKS:
				l.pose = 1
			_work(l, s.place)
		elif s.act != Days.Act.HOME and not open.has(s.place) and Clock.tick_count > 60 and l.k < l.plan.size() - 1:
			s.until = Clock.game_s
		if not out.has(l.one.id):
			out[l.one.id] = l
			l.told = []
			_rank(l)
		settled.emit(l)
		return
	if Days.indoors(s.act):
		l.mode = M.IN
		l.at = walks.door(s.place)
		_vanish(l)
		if s.act == Days.Act.WORK:
			_work(l, s.place)
		elif s.act != Days.Act.HOME and not open.has(s.place) and Clock.tick_count > 60 and l.k < l.plan.size() - 1:
			s.until = Clock.game_s         # closed: turned round on the threshold
		return
	l.mode = M.OUT
	match s.act:
		Days.Act.BENCH, Days.Act.RAIL:
			l.at = walks.seat(s.place)
			l.yaw = float(walks.seats[s.place].yaw)
			l.seat = s.place
			seats[s.place] = l.one.slot
		Days.Act.FRONT:
			l.at = _beside(l, s)
			l.yaw = float(walks.doors[s.place].yaw) + PI
			l.gesture = SMOKE if float(l.one.traits.restless) > 0.45 else 0
			_work(l, s.place)
		Days.Act.MEET:
			l.at = _beside(l, s)
			var along := l.at - walks.before(s.place, 0.7)
			l.yaw = atan2(along.x, along.z) if along.length() > 2.0 else atan2(-along.x, -along.z)
		Days.Act.VIGIL:
			l.at = s.to
			l.yaw = atan2(s.to.x - s.face.x, s.to.z - s.face.z)
			l.gesture = MOURN if s.pose < 0 else s.pose
			l.pose = int(s.pose == DRUM)
		Days.Act.STROLL:
			s.until = minf(s.until, Clock.game_s + 600.0)
	l.look = l.yaw
	if not out.has(l.one.id):
		out[l.one.id] = l
		l.told = []
		_rank(l)


## A place to stand by a door: whoever works there right beside it, two who meet a bit further, face to face.
func _beside(l: Life, s: Days.Step) -> Vector3:
	var yaw := float(walks.doors[s.place].yaw)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	if s.act == Days.Act.FRONT:
		var side := 1.0 if l.one.slot % 2 == 0 else -1.0
		return walks.before(s.place, 0.5) + right * side * (0.95 + 0.45 * float(l.one.slot / 2 % 2))
	var first := s.with < 0 or l.one.slot < s.with
	return walks.before(s.place, 0.7) + right * (1.95 if first else 2.85)


## The same for whoever has something to do there: gesture as in src/view/person.gd (MORE and on). They are there at once when
## nobody could see it. The step in their day, null: they can't.
func hire(l: Life, point: int, to: Vector3, face: Vector3, until: float, gesture: int) -> Days.Step:
	var walked := l.mode == M.WALK
	var k := l.k + int(not walked)
	if not summon(l, point, to, face, until):
		return null
	var s := l.plan[k]
	s.pose = 15 | gesture << 4 if gesture != 0 else 0
	if _away(to) > UNSEEN and (l.mode == M.IN or _away(l.at) > UNSEEN):
		_way_out(l)
		l.nook = []
		_leave_seat(l)
		_work(l, -1)
		l.k = k
		l.off_k = -1
		l.due = 0
		_vanish(l)
		_arrive(l)
	return s


## To a chair at a card table until then: they sit there at once when nobody could see them come, else they walk over. false:
## they can't.
func deal_in(l: Life, door: int, k: int, until: float, unseen: bool) -> bool:
	return _book(l, door, TABLES + k, until, unseen)


## The same to clean a hotel. src/economy/maids.gd takes it from there.
func clean(l: Life, door: int, until: float, unseen: bool) -> bool:
	return _book(l, door, MAID, until, unseen)


## And to carry trays in one: src/economy/supper.gd.
func wait_on(l: Life, door: int, until: float, unseen: bool) -> bool:
	return _book(l, door, PORTER, until, unseen)


## And to mind the money over a bar: src/crime/counting.gd.
func mind(l: Life, door: int, until: float, unseen: bool) -> bool:
	return _book(l, door, HEAVY, until, unseen)


## On to the next thing in there.
func clean_on(l: Life, way: PackedVector3Array) -> void:
	_follow(l, way, [], [])
	l.prowl = 4


## Out of their bed upstairs, or from behind their door, to breakfast. false: they have to be somewhere, or aren't there.
func come_down(l: Life, door: int, until: float) -> bool:
	var lies := l.mode == M.OUT and l.pose == 2 and not l.nook.is_empty() and int(l.nook[0]) == door
	if l.plan.is_empty() or l.plan[l.k].act != Days.Act.HOME or l.mode != M.IN and not lies:
		return false
	if lies:
		l.nook = []
		l.pose = 0
		l.mode = M.IN
		_vanish(l)
	return _book(l, door, GUEST, until, true)


## Back in their room, and the door is shut: nobody sees them any more until their day goes on.
func gone_up(l: Life) -> void:
	done(l)
	l.nook = []
	l.pose = 0
	l.gesture = 0
	l.mode = M.IN
	l.at = walks.door(l.one.home)
	_vanish(l)
	if l.k < l.plan.size() - 1:
		l.k += 1
		l.off_k = -1


## Nothing more to do there: back to their day.
func done(l: Life) -> void:
	l.booked = []
	if l.mode in [M.IN, M.OUT, M.WALK] and not l.plan.is_empty() and l.plan[l.k].act == Days.Act.BAR:
		l.plan[l.k].until = minf(l.plan[l.k].until, Clock.game_s)


## Could they be somewhere else in a moment without anybody noticing?
func unwatched(l: Life) -> bool:
	return l.mode == M.IN or _away(l.at) > UNSEEN


func _book(l: Life, door: int, nook: int, until: float, unseen: bool) -> bool:
	var n := l.k + int(l.mode != M.WALK)
	if not rooms.has(door) or l.mode == M.OUT and not l.nook.is_empty() and int(l.nook[0]) == door:
		return false
	l.booked = [door, nook]
	if not summon(l, door, Vector3.ZERO, Vector3.ZERO, until, Days.Act.BAR):
		l.booked = []
		return false
	if unseen and unwatched(l):
		_way_out(l)
		l.nook = []
		_leave_seat(l)
		_work(l, -1)
		l.k = n
		l.off_k = -1
		l.due = 0
		_vanish(l)
		_arrive(l)
	return true


## Are they on their way to a chair kept for them, or in it? Their day may have taken another turn since: then it is free again.
static func keeps(l: Life) -> bool:
	if l.booked.is_empty():
		return false
	for k in range(l.k, mini(l.k + 2, l.plan.size())):
		if l.plan[k].act == Days.Act.BAR and l.plan[k].place == int(l.booked[0]) and (k == l.k or l.plan[l.k].until <= Clock.game_s):
			return true
	l.booked = []
	return false


## Somewhere else until then, for a reason of their own: a step in their day that wasn't planned. false: they can't.
func summon(l: Life, point: int, to: Vector3, face: Vector3, until: float, act: int = Days.Act.VIGIL) -> bool:
	if not l.mode in [M.IN, M.OUT, M.WALK] or l.fled or l.held > 0.0 or l.scared > 0.0 or l.plan.is_empty() or l.plan[l.k].act == Days.Act.WORK:
		return false
	for k in range(l.k, l.plan.size()):
		if l.plan[k].act == Days.Act.WORK and l.plan[k].at < until:
			return false
	var here := l.plan[l.k]
	var go := Days.Step.new()
	go.act = act as Days.Act
	go.place = point
	go.to = to
	go.face = face
	go.at = Clock.game_s
	go.until = until
	var again := Days.Step.new()
	again.act = Days.Act.HOME
	again.place = l.one.home
	again.at = until
	again.until = maxf(here.until, until + 60.0)
	if l.mode == M.WALK:               # turns round
		l.plan.insert(l.k, go)
		l.plan.insert(l.k + 1, again)
		l.off_k = -1
		_set_out(l)
		return true
	here.until = minf(here.until, Clock.game_s)
	l.plan.insert(l.k + 1, go)
	l.plan.insert(l.k + 2, again)
	l.off_k = l.k
	l.off = Clock.game_s
	return true


## a gets the job b has, from now on. Whoever is in the middle of it goes home, and the new one starts right away.
func trade(a: Life, b: Life) -> void:
	folk.trade(a.one.slot, b.one.slot)
	for l: Life in [a, b]:
		l.tomorrow = []
		l.asked = -1
	if not b.plan.is_empty():
		_day_off(b, a.one.work)
	if not a.plan.is_empty() and a.mode in [M.IN, M.OUT, M.WALK] and days.works(a.one, a.day):
		_start_work(a)


func _step(act: int, place: int, at: float, until: float) -> Days.Step:
	var s := Days.Step.new()
	s.act = act as Days.Act
	s.place = place
	s.at = at
	s.until = until
	return s


## Nothing at that door for the rest of the day.
func _day_off(l: Life, door: int) -> void:
	var there := func(s: Days.Step) -> bool: return s.place == door and s.act in [Days.Act.WORK, Days.Act.FRONT]
	var here := l.plan[l.k]
	var rest: Array[Days.Step] = []
	for s in l.plan.slice(l.k + 1):
		if not there.call(s):
			rest.append(s)
	var end := l.plan[-1].until
	var list: Array[Days.Step] = [here]
	var walked: bool = l.mode == M.WALK and there.call(here)
	if there.call(here):
		var home := _step(Days.Act.HOME, l.one.home, Clock.game_s, rest[0].at if not rest.is_empty() else end)
		if walked:
			list = [home]
		else:
			here.until = Clock.game_s
			list.append(home)
	list.append_array(rest)
	l.plan = list
	l.k = 0
	l.off_k = -1
	if walked and not l.fled:
		_set_out(l)


func _start_work(l: Life) -> void:
	var now := Clock.game_s
	var from := l.day * Days.DAY + l.one.shift.x * Days.H
	var to := l.day * Days.DAY + l.one.shift.y * Days.H
	if now > to - Days.H:
		return                         # tomorrow, then
	from = maxf(from, now)
	var here := l.plan[l.k]
	var end := maxf(l.plan[-1].until, to + 60.0)
	var list: Array[Days.Step] = [here]
	if from > now + Days.H:            # what they were up to until then
		for s in l.plan.slice(l.k + 1):
			if s.until < from:
				list.append(s)
		if list[-1].act != Days.Act.HOME:
			list.append(_step(Days.Act.HOME, l.one.home, minf(list[-1].until, from), from))
		list[-1].until = minf(list[-1].until, from)
	else:
		here.until = now
	var walked := l.mode == M.WALK and list.size() == 1 and from <= now + Days.H
	list.append(_step(Days.Act.WORK, l.one.work, from, to))
	list.append(_step(Days.Act.HOME, l.one.home, to, end))
	l.plan = list
	l.k = int(walked)
	l.off_k = -1
	if walked:
		_set_out(l)


func _vanish(l: Life) -> void:
	close.erase(l.one.id)
	l.prowl = 0
	if out.erase(l.one.id):
		_real.erase(l)
		Game.people.drop(l.one.id)
	l.told = []


## Sitting about in the rain is not for everybody. Some don't mind a drizzle; nobody stays for a downpour.
func wet_out(l: Life, act: int) -> bool:
	return weather != null and act in [Days.Act.BENCH, Days.Act.RAIL, Days.Act.MEET, Days.Act.STROLL] \
		and float(weather.values.rain) + maxf(float(weather.values.wind) - 9.0, 0.0) * 0.05 > 0.12 + 0.45 * fposmod(l.one.slot * 0.618, 1.0)


## People walk faster in the rain.
func hurry() -> float:
	return 1.0 + 0.22 * float(weather.values.rain) if weather != null else 1.0


# ------------------------------------------------------------------------------------------------ rooms one can look into
## A place in there for them, if it is such a room and one is free: one at the counter, a few at the shelves. Nobody else
## is seen: they are in the back, as behind every other door.
func _find_nook(l: Life, s: Days.Step) -> void:
	l.nook = []
	if not rooms.has(s.place) or s.act == Days.Act.HOME and not rooms[s.place].row.has("inn") and (l.one.unit > (1 if rooms[s.place].row.has("climb") else 0) or not rooms[s.place].row.has("beds")):
		return                         # upstairs
	var row: Dictionary = rooms[s.place].row
	if row.has("inn") and s.act == Days.Act.HOME:      # by day they are out, or behind a door that is shut
		var bed: int = inn.bed_for(l, rooms[s.place]) if inn != null and sleeps(l) else -1
		if bed >= 0:
			l.nook = [s.place, BEDS + bed]
		return
	if not l.booked.is_empty() and s.act == Days.Act.BAR:
		if int(l.booked[0]) == s.place and (int(l.booked[1]) == GUEST or (int(l.booked[1]) - TABLES) / 4 < (row.get("tables", []) as Array).size()):
			l.nook = l.booked.duplicate()
			return
		l.booked = []
	if s.act == Days.Act.WORK and not row.has("clerk"):
		return
	var free := [-1] if s.act == Days.Act.WORK else range((row.browse as Array).size())
	if s.act == Days.Act.WORK:         # behind the counter first: that is who opens up
		free.append_array(range(DESKS, DESKS + (row.get("staff", []) as Array).size()))
	if s.act == Days.Act.WORK and guards(l):
		if not row.has("guard"):
			return
		free = [-2]
	if s.act == Days.Act.HOME and sleeps(l):
		free = range(BEDS, BEDS + (row.beds as Array).size())
	if s.act == Days.Act.HOME and row.has("climb"):       # everybody on their own floor
		free = free.filter(func(k: int) -> bool: return int((row.beds[k - BEDS] if k >= BEDS else row.browse[k]).get("floor", 0)) == l.one.unit)
	for o in lives:
		if not o.nook.is_empty() and int(o.nook[0]) == s.place:
			free.erase(int(o.nook[1]))
	if s.act == Days.Act.WORK and free.has(-1):
		free = [-1]
	if not free.is_empty():
		l.nook = [s.place, free[(l.one.slot + l.k) % free.size()]]


func _nook_of(l: Life) -> Dictionary:
	var row: Dictionary = rooms[l.nook[0]].row
	if int(l.nook[1]) >= BEDS:
		return row.beds[int(l.nook[1]) - BEDS]
	if int(l.nook[1]) == GUEST:
		var here: Dictionary = inn.breakfast.place(l)
		if here.is_empty():            # awake in their room: somebody has brought them something
			here = inn.supper.place(l)
		return here if not here.is_empty() else row.clerk
	if int(l.nook[1]) >= TABLES:
		return row.tables[(int(l.nook[1]) - TABLES) / 4].sits[(int(l.nook[1]) - TABLES) % 4]
	if int(l.nook[1]) >= DESKS:
		return row.staff[int(l.nook[1]) - DESKS]
	if int(l.nook[1]) == -2:
		return row.guard
	if int(l.nook[1]) == MAID and inn != null:
		var here: Dictionary = inn.maids.place(l)
		if not here.is_empty():
			return here
	if int(l.nook[1]) == PORTER and inn != null:
		var here: Dictionary = inn.supper.place(l)
		if not here.is_empty():
			return here
	if int(l.nook[1]) == HEAVY and counting != null:
		var here: Dictionary = counting.place(l)
		if not here.is_empty():
			return here
	return row.clerk if int(l.nook[1]) < 0 else row.browse[l.nook[1]]


## Paid to stand in a shop and look at people.
static func guards(l: Life) -> bool:
	return bool((l.one.job as Dictionary).get("guard", false))


## Hired for the evening to mind the money over a bar.
static func heavy(l: Life) -> bool:
	return l.nook.size() > 1 and int(l.nook[1]) == HEAVY


## At home at this hour.
static func sleeps(l: Life) -> bool:
	var h := fposmod(Clock.game_s / Days.H - l.one.late, 24.0)
	return h > 22.8 or h < 6.3


## A room is there now (src/interiors/interiors.gd): whoever is behind that door is somewhere in it.
func let_in(door: int, room: Object) -> void:
	rooms[door] = room
	var who: Array[Life] = lives
	if _soon.has(door):
		if _sought >= SEEK:
			who = _soon[door]
		_soon.erase(door)
	for l in who:
		if l.plan.is_empty() or l.plan[l.k].place != door or not Days.indoors(l.plan[l.k].act) or l.fled:
			continue
		if l.mode == M.IN:
			_arrive(l)
		elif l.mode == M.WALK and l.nook.is_empty() and l.due == 0:
			_find_nook(l, l.plan[l.k])
			if not l.nook.is_empty() and l.i < l.pts.size() - 1:
				l.pts.remove_at(l.pts.size() - 1)
				for p in _way_in(l):
					l.pts.append(p)
					l.over.append(null)
				l.over.resize(l.pts.size() - 1)


## The room behind that door is on its way: who has something to do there is looked up in the ticks until then, a part of all of
## them each, so that nobody has to go through 3,000 people when it arrives.
func expect(door: int) -> void:
	if _sought > 0:                    # asked for in a tick of its own
		_soon.clear()
		_sought = 0
	_soon[door] = [] as Array[Life]


func _seek() -> void:
	if _soon.is_empty() or _sought >= SEEK:
		return
	for n in range(_sought * lives.size() / SEEK, (_sought + 1) * lives.size() / SEEK):
		var l := lives[n]
		for k in range(l.k, mini(l.k + 2, l.plan.size())):
			var there: Array = _soon.get(l.plan[k].place, NOBODY)
			if not there.is_read_only() and (there.is_empty() or there[-1] != l):
				there.append(l)
	_sought += 1


## Somebody who is away lies in there meanwhile, in bed k of that room (src/pop/ward.gd), or stands beside it (jail.gd). They
## stay `away`.
func lay(l: Life, door: int, k: int, up: bool = false) -> void:
	if l.mode != M.GONE or l.away == "" or not rooms.has(door):
		return
	l.nook = [door, BEDS + k]
	var place := _nook_of(l)
	l.mode = M.OUT
	l.pose = 0 if up else 2
	l.at = rooms[door].spot(place.up) if up else rooms[door].spot(place.at) + Vector3.UP * 0.62
	l.yaw = rooms[door].yaw_of(place)
	l.look = l.yaw
	l.vel = Vector3.ZERO
	l.gesture = 0
	out[l.one.id] = l
	l.told = []
	_rank(l)


## They are here after all: on their feet, and whatever their day holds is what they go on with.
func _up(l: Life) -> void:
	if l.away == "":
		return
	l.away = ""
	(Game.state.people.get_or_add("away", {}) as Dictionary).erase(l.one.slot)
	(Game.state.people.get_or_add("gone", {}) as Dictionary).erase(l.one.slot)
	l.pose = 0
	l.day = Clock.day()
	l.plan = days.plan(l.one, l.day)
	l.tomorrow = []
	l.off_k = -1
	l.k = 0
	while l.k < l.plan.size() - 1 and l.plan[l.k].until <= Clock.game_s + 600.0:
		l.k += 1


## Nobody is near any more: they are somewhere behind that door again.
func shut_out(door: int) -> void:
	for l in lives:
		if l.nook.is_empty() or int(l.nook[0]) != door:
			continue
		if l.away != "":
			_off_the_street(l)
			continue
		l.nook = []
		l.pose = 0
		if l.mode == M.OUT:
			l.mode = M.IN
			l.at = walks.door(door)
			_vanish(l)
	rooms.erase(door)


func _way_in(l: Life) -> PackedVector3Array:
	var room: Object = rooms[l.nook[0]]
	var out_ := PackedVector3Array([walks.before(l.nook[0], -0.9)])
	var place := _nook_of(l)
	for p: Array in place.way:
		out_.append(room.spot(p))
	out_.append(room.spot(place.at))
	return out_


## From where they stand in there to the street, empty for anyone who isn't in such a room.
func _way_out(l: Life) -> PackedVector3Array:
	if l.nook.is_empty() or not rooms.has(l.nook[0]) or not rooms[l.nook[0]].holds(l.at):
		return PackedVector3Array()
	var way := _way_in(l)
	way.reverse()
	way[0] = l.at
	if l.mode == M.WALK:               # on the way in or out: the shortest rest of it
		var k := 0
		for i in way.size():
			if i > 0 and way[i].distance_to(l.at) < way[k].distance_to(l.at) or k == 0:
				k = maxi(i, 1)
		way = PackedVector3Array([l.at]) + way.slice(k)
	way.append(walks.before(l.nook[0], 0.5))
	return way


## Out of the door they are behind and over to `to`, then back to their day. false: they aren't indoors.
func call_out(l: Life, to: Vector3) -> bool:
	if l.mode != M.IN or l.plan.is_empty() or not Days.indoors(l.plan[l.k].act):
		return false
	var door := l.plan[l.k].place
	_work(l, -1)
	l.fled = true
	l.nook = []
	_follow(l, PackedVector3Array([walks.before(door, -Walks.DEEP), walks.before(door, 0.5)]), walks.route(walks.door_at[door], walks.nearest(to)), PackedVector3Array([to]))
	return true


## They heard something: from where they sit or lie to the front door, a look round, and back again. false: not in a room one can walk into.
## fast: somebody knocks.
func prowl(l: Life, fast: bool = false) -> bool:
	l.brisk = fast
	return l.mode == M.OUT and l.prowl == 0 and l.away == "" and _prowls(l, 1)


func _prowls(l: Life, how: int) -> bool:
	if l.nook.is_empty() or not rooms.has(l.nook[0]):
		return false
	var way := _way_in(l)              # from the street
	way.remove_at(0)
	if how == 1:
		way.reverse()
	if way.size() < 2:
		return false
	_follow(l, way, [], [])
	l.prowl = how
	return true


## Gives them a fright they run from. false: not in the middle of something worse.
func nerve_of(l: Life, from: Vector3) -> bool:
	if l.mode == M.BODY:
		return false
	l.fright = from
	l.nerve = 0.35 + 0.5 * float(l.one.traits.brave)
	return true


# ------------------------------------------------------------------------------------------------------------------ shops
## They are at work at that door from now on, -1: at none.
func _work(l: Life, door: int) -> void:
	if guards(l):                      # it takes somebody else to open up
		door = -1
	if l.post == door:                 # on another chair in there
		return
	for d: int in [l.post, door]:
		if d >= 0:
			_in[d] = int(_in.get(d, 0)) + (1 if d == door else -1)
			_news[d] = Clock.tick_count
	l.post = door


func _open_up() -> void:
	var on: Array = []
	var off: Array = []
	for d: int in _news.keys():
		var now := int(_in[d]) > 0
		if not now and Clock.tick_count - int(_news[d]) < CLOSES:
			continue                   # only on the way out for some air, or back in
		_news.erase(d)
		if now != open.has(d):
			(on if now else off).append(d)
	if not on.is_empty() or not off.is_empty():
		Net.calls.send(&"shops", [on, off])


func _told_shops(_from: int, x: Array) -> void:
	for d: int in x[0]:
		open[d] = true
		opened.emit(d, true)
	for d: int in x[1]:
		open.erase(d)
		opened.emit(d, false)


# ----------------------------------------------------------------------------------------------------------- seats, friends
func _seat_free(i: int) -> bool:
	if seats.has(i):
		return false
	var p := walks.seat(i)
	if players.spots != null and players.spots.seats.size() > i and players.spots.seat(p) != i:
		return false                   # the bench is gone
	for b: Body in players.bodies.values():
		if b.mode == Body.Mode.REST and b.spot == i:
			return false
	return true


func _other_seat(s: Days.Step) -> int:
	var here := walks.seat(s.place)
	var kind := String((walks.seats[s.place] as Dictionary).get("kind", ""))
	var best := s.place
	var least := INF
	for i in walks.seats.size():
		var d := walks.seat(i).distance_to(here)
		if d < least and walks.seat_at[i] >= 0 and String((walks.seats[i] as Dictionary).get("kind", "")) == kind and _seat_free(i):
			least = d
			best = i
	return best


func _leave_seat(l: Life) -> void:
	l.nook = []
	if l.seat >= 0:
		seats.erase(l.seat)
		l.seat = -1


## Calls the friend they mean to see. Whoever sits at home with nothing on comes too.
func _invite(l: Life, s: Days.Step) -> void:
	for k: int in ([s.with] if s.with >= 0 else []) + (l.one.knows as Array):
		var f := lives[k]
		if f.plan.is_empty() or f.mode != M.IN or f.plan[f.k].act != Days.Act.HOME or f.k == 0 and Clock.game_s < f.plan[0].until - 1800.0:
			continue
		var home := f.plan[f.k]
		if home.until < s.until + 5400.0 or f.k == f.plan.size() - 1 and fposmod(home.until - s.until, 1e9) < 28000.0:
			continue
		s.with = k
		var go := Days.Step.new()
		go.act = Days.Act.MEET
		go.place = s.place
		go.with = l.one.slot
		go.at = Clock.game_s + days.trip(f.one, walks.door(f.one.home), days.spot(s))
		go.until = maxf(s.until, go.at + 1500.0)
		s.until = go.until
		var again := Days.Step.new()
		again.act = Days.Act.HOME
		again.place = f.one.home
		again.at = go.until
		again.until = home.until
		home.until = minf(home.until, Clock.game_s)
		f.plan.insert(f.k + 1, go)
		f.plan.insert(f.k + 2, again)
		f.off_k = -1
		return
	s.with = -1


# --------------------------------------------------------------------------------------------------------------- every tick
func _look() -> void:
	_eyes.clear()
	for b: Body in players.bodies.values():
		_eyes.append(b.at())


func _away(p: Vector3) -> float:
	var d := INF
	for e in _eyes:
		d = minf(d, Vector2(e.x - p.x, e.z - p.z).length_squared())
	return sqrt(d)


func _rank(l: Life) -> void:
	var d := _away(l.at)
	var was := l.tier
	l.tier = Tier.REAL if d < REAL + (SLACK if was == Tier.REAL else 0.0) else (Tier.LIGHT if d < LIGHT + (SLACK if was != Tier.ABSTRACT else 0.0) else Tier.ABSTRACT)
	if l.tier != Tier.ABSTRACT and out.has(l.one.id):
		close[l.one.id] = l
	else:
		close.erase(l.one.id)
	if l.tier == Tier.REAL:
		if not _real.has(l):
			_real.append(l)
	else:
		if was == Tier.REAL:
			_real.erase(l)
		if l.tier == Tier.ABSTRACT:
			l.held = 0.0
		if l.tier == Tier.ABSTRACT and not l.told.is_empty():
			l.told = []
			Game.people.drop(l.one.id)


func _tick(_dt: float) -> void:
	if Game.state == null:
		return
	var t0 := Cost.begin()
	_seek()
	var tick := Clock.tick_count
	_look()
	for j in _thinker.ready(tick, _rate()):
		_hear(j)
	# Is it time to go, and how near is a player? Those in sight once a second, everyone else every other.
	if not close.is_empty():
		var near: Array = close.values()
		for k in ceili(near.size() / float(Clock.TICK_HZ)):
			_turn = (_turn + 1) % near.size()
			_check(near[_turn])
	for k in ceili(lives.size() / float(Clock.TICK_HZ * 2)):
		_round = (_round + 1) % lives.size()
		if not close.has(lives[_round].one.id):
			_check(lives[_round])
	if tick % EVERY == 0:
		_sort()
	if tick % 6 == 0:
		_by_car.clear()
		for r: Cars.Row in cars.near_:
			if r.trip == null and Vector2(r.vel.x, r.vel.z).length() > 3.0:
				_by_car.append(r)
	for l: Life in close.values():
		if l.mode == M.BODY or not close.has(l.one.id):
			continue
		var real := l.tier == Tier.REAL
		if not real and (tick + l.one.slot) % EVERY != 0:
			continue
		var dt := minf((tick - l.last) * Clock.DT, 1.0)
		l.last = tick
		if real and (tick + l.one.slot) % EVERY == 0:
			_mind(l)
			if l.mode == M.BODY:
				continue
		if l.nerve >= 0.0:
			l.nerve -= dt
			if l.nerve < 0.0:
				_flee(l, l.wave)
				l.wave = 0
		l.gaze_t -= dt
		if l.held > 0.0:
			_stand(l, dt)
		elif l.mode == M.WALK:
			_walk(l, dt)
		elif l.prowl == 2:
			_prowls(l, 3)
		if l.gaze_t > 0.0:
			l.look = l.yaw + clampf(angle_difference(l.yaw, atan2(l.at.x - l.gaze.x, l.at.z - l.gaze.z)), -1.3, 1.3)
		if out.has(l.one.id):
			_share(l)
	if not _fear.is_empty() and tick % 12 == 0:
		_catch()
	if town != null and town.traffic != null and tick % 6 == 0:
		riders.step(6.0 * Clock.DT)
	if not _news.is_empty():
		_open_up()
	Cost.end(&"residents", t0)


func _check(l: Life) -> void:
	var now := Clock.game_s
	match l.mode:
		M.BODY: return
		M.GONE:
			if now < l.back:
				return
			if l.away != "":           # out of the hospital, or out of jail
				var why := l.away
				l.away = ""
				(Game.state.people.get_or_add("away", {}) as Dictionary).erase(l.one.slot)
				(Game.state.people.get_or_add("gone", {}) as Dictionary).erase(l.one.slot)
				_appear(l)
				returned.emit(l, why)
			elif l.one.slot >= folk.locals:
				(Game.state.people.get_or_add("gone", {}) as Dictionary).erase(l.one.slot)
				if not wanted.is_valid() or not wanted.call(l):
					l.back = now + 1800.0
					return
				(Game.state.people.get_or_add("minds", {}) as Dictionary).erase(l.one.slot)
				l.one = folk.visitor(l.one.slot, 1 + Clock.day() % 1900)
				folk.all[l.one.slot] = l.one
				_appear(l)
				moved_in.emit(l)
			else:
				_thinker.finish()
				l.one = folk.replace(l.one.slot)
				l.plan = []
				(Game.state.people.get_or_add("minds", {}) as Dictionary).erase(l.one.slot)
				(Game.state.people.get_or_add("turns", {}) as Dictionary)[l.one.slot] = l.one.turn
				(Game.state.people.get_or_add("gone", {}) as Dictionary).erase(l.one.slot)
				_appear(l)
				moved_in.emit(l)
			return
		M.WALK:
			_rank(l)
			if not l.fled and l.scared <= 0.0 and l.nook.is_empty() and wet_out(l, l.plan[l.k].act):
				_set_out(l)            # turns round
				return
			if l.tier == Tier.ABSTRACT:
				var s := (Clock.tick_count - l.last) * Clock.DT
				l.last = Clock.tick_count
				_advance(l, s * l.one.pace * l.fit * hurry())
			return
	if l.mode == M.OUT and l.away != "":
		_rank(l)
		if now >= l.back:              # well enough to walk out of there
			var why := l.away
			_up(l)
			_set_out(l)
			returned.emit(l, why)
		return
	if l.mode == M.OUT:
		_rank(l)
		if l.held > 0.0:
			return
	if l.mode == M.OUT and l.k < l.plan.size() - 1 and wet_out(l, l.plan[l.k].act):
		l.plan[l.k].until = minf(l.plan[l.k].until, now)       # here it comes
		if l.plan[l.k + 1].place == l.plan[l.k].place:         # met at the door: in they go
			l.plan[l.k + 1].at = minf(l.plan[l.k + 1].at, now)
	# Several steps can end at once when a day was short.
	if l.k >= l.plan.size() - 1 and l.asked != l.day + 1:
		l.asked = l.day + 1            # asleep: time to think about tomorrow
		if l.tomorrow.is_empty():
			_thinker.day(l, l.one, l.day + 1)
	if now < _leaves(l):
		return
	if l.k >= l.plan.size() - 1:
		_next_day(l)
		l.k = 0                        # up, but not out of the door yet
		if now < _leaves(l):
			return
	var was := l.plan[l.k]
	if l.k >= l.plan.size() - 1:
		return
	l.k += 1
	while l.k < l.plan.size() - 1 and l.plan[l.k].until < now + 600.0 and l.plan[l.k].act != Days.Act.WORK:
		l.k += 1                       # not worth going any more
	if l.plan[l.k].place == was.place and Days.indoors(was.act) and Days.indoors(l.plan[l.k].act):
		_work(l, -1)
		_arrive(l)                     # upstairs, or down
		return
	_set_out(l, was)


# --------------------------------------------------------------------------------------------------------------- on the way
## m metres further, whatever stands or drives there.
func _advance(l: Life, m: float) -> void:
	if l.due != 0:
		return
	while l.mode == M.WALK:
		if l.i >= l.pts.size() - 1:
			_arrive(l)
			return
		var long := l.pts[l.i].distance_to(l.pts[l.i + 1])
		if l.s + m < long:
			l.s += m
			l.at = l.pts[l.i].lerp(l.pts[l.i + 1], l.s / long)
			return
		m -= long - l.s
		l.i += 1
		l.s = 0.0
		l.clear = false


## Stops them for a while, facing something. false: not in the middle of the road.
func halt(l: Life, s: float, face: Vector3) -> bool:
	l.gaze = face
	l.gaze_t = maxf(l.gaze_t, s)
	if l.mode == M.BODY or l.scared > 0.0 or l.mode == M.WALK and l.i < l.over.size() and l.over[l.i] != null and l.clear:
		return false
	l.held = maxf(l.held, s)
	return true


func let_go(l: Life) -> void:
	l.held = 0.0
	l.gesture = 0
	if l.mode == M.OUT and l.plan[l.k].act == Days.Act.FRONT and float(l.one.traits.restless) > 0.45:
		l.gesture = SMOKE
	if l.mode == M.OUT and l.plan[l.k].act == Days.Act.VIGIL:
		l.gesture = maxi(l.plan[l.k].pose, 0)
	if l.mode == M.OUT and l.prowl == 0 and l.away == "" and not l.nook.is_empty() and rooms.has(l.nook[0]):
		l.yaw = rooms[l.nook[0]].yaw_of(_nook_of(l))       # back to what they were doing


func _stand(l: Life, dt: float) -> void:
	l.vel = Vector3.ZERO
	l.held -= dt
	if l.gesture == COWER and l.held <= 0.0:
		l.held = 0.0
		if below(l):
			let_go(l)
			return
		l.scared = 0.01                # now they do
		_flee(l)
		return
	if l.seat < 0 and l.gaze != Vector3.INF:
		l.yaw = lerp_angle(l.yaw, atan2(l.at.x - l.gaze.x, l.at.z - l.gaze.z), 1.0 - exp(-6.0 * dt))
	l.look = l.yaw
	if l.held <= 0.0:
		let_go(l)


func _walk(l: Life, dt: float) -> void:
	if l.due != 0:
		l.vel = Vector3.ZERO
		return
	if l.i >= l.pts.size() - 1:
		_arrive(l)
		return
	var a := l.pts[l.i]
	var b := l.pts[l.i + 1]
	var long := maxf(a.distance_to(b), 0.001)
	if l.tier != Tier.REAL:
		l.slow = 1.0
	var v := l.one.pace * l.slow * l.fit * hurry()
	l.scared = maxf(l.scared - dt, 0.0)
	if l.prowl != 0:                   # in socks, in the dark
		v *= (0.6 if not l.brisk else 1.2) if l.prowl < 4 else 0.8
	if l.scared > 0.0:
		v = RUN * clampf(l.slow + 0.3, 0.5, 1.0) * l.fit
	var link: Walks.Link = l.over[l.i]
	if link != null and l.s <= 0.01 and not l.clear:
		if l.scared > 0.0 or _may_cross(l, link, long / l.one.pace):
			l.clear = true
			l.wait = 0.0
		else:
			l.wait += dt
			v = 0.0
			l.yaw = lerp_angle(l.yaw, atan2(a.x - b.x, a.z - b.z), minf(dt * 5.0, 1.0))
			l.look = l.yaw
	var left := v * dt
	while left > 0.0 and l.s + left >= long:
		left -= long - l.s
		l.i += 1
		l.s = 0.0
		l.clear = false
		if l.i >= l.pts.size() - 1:
			l.at = b
			_arrive(l)
			return
		a = l.pts[l.i]
		b = l.pts[l.i + 1]
		long = maxf(a.distance_to(b), 0.001)
		if l.over[l.i] != null:        # at the curb: look first
			left = 0.0
	l.s += left
	var dir := (b - a) / long
	var flat := (dir * Vector3(1, 0, 1)).normalized()
	l.aside = move_toward(l.aside, l.want if long > 1.2 else l.want * 0.5, dt * 1.1)
	var to := a + dir * l.s + Vector3(-flat.z, 0, flat.x) * l.aside
	# Round a corner in a curve, not on the spot.
	var was := l.at
	l.at = to if l.at.distance_to(to) > 1.5 or l.tier != Tier.REAL else l.at.lerp(to, 1.0 - exp(-9.0 * dt)) + dir * v * dt * exp(-9.0 * dt)
	l.vel = dir * v
	if v > 0.05:
		var go := (l.at - was) * Vector3(1, 0, 1)
		var yaw := atan2(-go.x, -go.z) if go.length() > 0.01 else atan2(-flat.x, -flat.z)
		l.yaw = lerp_angle(l.yaw, yaw, 1.0 - exp(-7.0 * dt))
		l.look = l.yaw


func _may_cross(l: Life, link: Walks.Link, s: float) -> bool:
	if l.tier == Tier.ABSTRACT:
		return true
	if walks.graph.phased(link.node):
		return walks.walk_sign(link, Town.now(), s)
	if town == null or town.traffic == null:
		return true
	# No lights: wait for a gap, and after a while step out where a driver can still stop.
	var mid := (walks.at[link.a] + walks.at[link.b]) * 0.5
	for t in town.traffic.trips:
		if t.v < 1.0 or absf(t.at.x - mid.x) > 60.0 or absf(t.at.z - mid.z) > 60.0:
			continue
		var ahead := (mid - t.at).dot(t.dir)
		if ahead > -2.0 and ahead < (t.v * 3.6 if l.wait < 5.0 else t.v * t.v * 0.2) + 4.0 and absf((mid - t.at).dot(Vector3(-t.dir.z, 0, t.dir.x))) < 6.0:
			return false
	return true


## Six times a second, near a player: who is in the way, what is coming, who is worth a look.
func _mind(l: Life) -> void:
	for r: Cars.Row in _by_car:
		var to := (l.at - r.at) * Vector3(1, 0, 1)
		var way := r.vel * Vector3(1, 0, 1)
		var v := way.length()
		way /= maxf(v, 0.1)
		var ahead := to.dot(way)
		var off := to.dot(Vector3(-way.z, 0, way.x))
		if absf(l.at.y - r.at.y) < 3.0 and ahead > -1.0 and ahead < 4.0 + v * 1.0 and absf(off) < float(Models.row(r.model).shape.width) * 0.5 + 0.7:
			var side := Vector3(-way.z, 0, way.x) * (1.0 if off >= 0.0 else -1.0)
			flesh(l.one.id, l.at - side * 3.0)
			if r.riders.has(0):
				dodged.emit(l, Players.id_of(int(r.riders[0])))
			return
	var see := INF
	var who := Vector3.ZERO
	for b: Body in players.bodies.values():
		var d := b.at().distance_to(l.at)
		if d < see and b.mode != Body.Mode.RIDE:
			see = d
			who = b.at()
	if l.held > 0.0:
		return
	if l.mode != M.WALK:
		var s := l.plan[l.k]
		if s.act == Days.Act.MEET:
			var other: Life = lives[s.with] if s.with >= 0 else null
			var there := other != null and other.mode == M.OUT and other.plan[other.k].act == Days.Act.MEET and other.at.distance_to(l.at) < 3.0
			if there:
				l.yaw = atan2(l.at.x - other.at.x, l.at.z - other.at.z)
				# One talks, then the other.
				var turn := int(Clock.tick_count / 110 + mini(l.one.slot, s.with)) % 2 == 0
				l.gesture = TALK if turn == (l.one.slot < s.with) else 0
			else:
				l.gesture = 0
			l.look = l.yaw
		elif see < 5.0 and l.seat < 0:
			l.look = l.yaw + clampf(angle_difference(l.yaw, atan2(l.at.x - who.x, l.at.z - who.z)), -1.2, 1.2)
		else:
			l.look = l.yaw
		return
	# Round whoever comes the other way or stands there.
	var dir := l.vel.normalized() if l.vel.length() > 0.1 else Vector3(-sin(l.yaw), 0, -cos(l.yaw))
	var right := Vector3(-dir.z, 0, dir.x)
	var goal := 0.0
	var slow := 1.0
	var near := 3.2
	for o: Life in _around(l.at):
		if o == l:
			continue
		var by := o.at - l.at
		if absf(by.x) < 3.2 and absf(by.z) < 3.2:
			var ahead := by.dot(dir)
			if ahead > 0.15 and ahead < near:
				var off := by.dot(right)
				if absf(off) < 0.62:
					if o.vel.dot(dir) > 0.5 * l.one.pace:
						slow = minf(slow, 1.0 if ahead > 1.1 else 0.85)     # behind someone who goes the same way
						if o.one.pace >= l.one.pace * 0.93:
							continue
					near = ahead
					goal = l.aside + (off - 0.72 if off > -0.06 else off + 0.72)
	if see < 3.2:
		var by := who - l.at
		var ahead := by.dot(dir)
		var off := by.dot(right)
		if ahead > 0.1 and absf(off) < 0.7 and absf(by.y) < 1.5:
			goal = l.aside + (off - 0.85 if off > 0.0 else off + 0.85)
			slow = 0.25 if ahead < 0.95 else 0.7
			if ahead < 0.8 and absf(off) < 0.45:       # not through them, and not forever either
				if l.blocked == 0:
					l.blocked = Clock.tick_count
				slow = 0.0 if Clock.tick_count - l.blocked < PATIENCE else 0.25
		if ahead < 0.0 or absf(off) > 0.6:
			l.blocked = 0
	else:
		l.blocked = 0
	l.want = clampf(goal, -1.0, 1.0)
	l.slow = slow


## The real ones within a few steps, and some more. Where they were up to six ticks ago is good enough.
func _around(at: Vector3) -> Array:
	var x := floori(at.x / SQUARE - 0.5)
	var z := floori(at.z / SQUARE - 0.5)
	var list: Array = _squares.get(Vector2i(x, z), [])
	for c: Vector2i in [Vector2i(x + 1, z), Vector2i(x, z + 1), Vector2i(x + 1, z + 1)]:
		if _squares.has(c):
			list = list + _squares[c]
	return list


func _sort() -> void:
	_squares.clear()
	for l in _real:
		var c := Vector2i(floori(l.at.x / SQUARE), floori(l.at.z / SQUARE))
		if _squares.has(c):
			(_squares[c] as Array).append(l)
		else:
			_squares[c] = [l]


# --------------------------------------------------------------------------------------------------------------- what scares
## Something bad at a spot: whoever is that near runs, once it has sunk in.
func scare(at: Vector3, r: float) -> void:
	for l: Life in close.values():
		if l.mode != M.BODY and l.at.distance_squared_to(at) < r * r and int(steady.get(l, 0)) < Clock.tick_count:
			if l.nerve < 0.0 and l.scared < 6.0:
				l.nerve = 0.12 + l.at.distance_to(at) * 0.012 + 0.35 * float(l.one.traits.brave)
			l.fright = at


## Somebody who runs past makes others run, who only then look what from.
func _catch() -> void:
	var fear := _fear
	_fear = []
	for f: Array in fear:
		var l: Life = f[0]
		if l.scared <= 0.0 or l.mode == M.BODY:
			continue
		if int(f[2]) > 0:
			_fear.append([l, f[1], int(f[2]) - 1])       # and whoever they run past
		for o: Life in _around(l.at):
			if o == l or o.scared > 0.0 or o.nerve >= 0.0 or o.mode == M.BODY or not o.nook.is_empty() or o.gesture in [HANDS, COWER] or int(steady.get(o, 0)) >= Clock.tick_count \
					or o.at.distance_to(l.at) > float(panic.near) or float(o.one.traits.brave) > float(panic.least) or dice.randf() < float(o.one.traits.calm) * 0.55:
				continue
			o.fright = l.fright
			o.nerve = 0.25 + 0.5 * dice.randf()
			o.wave = int(f[1]) + 1


func _flee(l: Life, wave: int = 0) -> void:
	l.nerve = -1.0
	if below(l):                       # there is nowhere to run to
		if halt(l, 6.0, l.fright):
			l.gesture = COWER
		return
	_up(l)
	if not panic.is_empty() and dice != null:
		var c: Dictionary = panic.cower
		if l.scared <= 0.0 and l.gesture != COWER and l.mode != M.IN and l.seat < 0 and l.pose == 0 and float(l.one.traits.brave) < float(c.brave) and float(l.one.traits.calm) < float(c.calm) \
				and l.at.distance_to(l.fright) < float(c.near) and halt(l, dice.randf_range(float(panic["for"][0]), float(panic["for"][1])), l.fright):
			l.gesture = COWER          # their legs won't
			return
		if wave < int(panic.waves):
			_fear.append([l, wave, 6])
	l.held = 0.0
	l.gesture = 0
	var inside := _way_out(l)
	_work(l, -1)
	_leave_seat(l)
	var away := ((l.at - l.fright) * Vector3(1, 0, 1)).normalized()
	var best := -1
	var most := -INF
	for i in walks.corners_by(l.at):
		var to := walks.at[i] - l.at
		var d := absf(to.x) + absf(to.z)
		if d > 45.0 and d < 170.0:
			var good := (to * Vector3(1, 0, 1)).normalized().dot(away) * 60.0 - absf(d - 80.0) * 0.3 + (l.one.slot * 7 + i * 13) % 17
			if good > most:
				most = good
				best = i
	if best < 0:
		return
	l.fled = true
	l.scared = 9.0 + 6.0 * (1.0 - float(l.one.traits.brave))
	if inside.is_empty():
		_follow(l, PackedVector3Array([l.at]), walks.route(walks.nearest(l.at + away * 5.0), best), PackedVector3Array())
	else:
		_follow(l, inside, walks.route(walks.nearest(inside[-1]), best), PackedVector3Array())


## Is the place they are at down in a storm drain?
static func below(l: Life) -> bool:
	return l.mode == M.OUT and not l.plan.is_empty() and l.plan[l.k].below


## Round somebody they would rather not walk past: across the street, or back round the corner, and on to where they were
## going. false: not now.
func detour(l: Life, from: Vector3) -> bool:
	if l.mode != M.WALK or l.due != 0 or l.scared > 0.0 or not l.nook.is_empty() or l.i >= l.pts.size() - 2 or l.over[l.i] != null:
		return false
	var away := ((l.at - from) * Vector3(1, 0, 1)).normalized()
	var here := walks.nearest(l.at + away * 2.0)
	var best := -1
	var most := -INF
	for i in walks.corners_by(l.at):
		var to := (walks.at[i] - l.at) * Vector3(1, 0, 1)
		var d := to.length()
		if d > 9.0 and d < 80.0 and i != here:
			var good := to.normalized().dot(away) * 30.0 - absf(d - 28.0) * 0.4
			if good > most:
				most = good
				best = i
	if best < 0:
		return false
	var s := l.plan[l.k]
	var to := -1
	match s.act:
		Days.Act.BENCH, Days.Act.RAIL: to = walks.seat_at[s.place]
		Days.Act.STROLL, Days.Act.VIGIL: to = s.place
		_: to = walks.door_at[s.place]
	var ids := walks.route(here, best)
	if ids.is_empty():
		return false
	ids.append_array(walks.route(best, to).slice(1))
	_follow(l, PackedVector3Array([l.at]), ids, _tail(l, s))
	return true


# --------------------------------------------------------------------------------------------------------------- in the flesh
## Who can be hit: [id, at, yaw, shape as in targets.gd].
func marks() -> Array:
	var list: Array = []
	for l: Life in close.values():
		if l.mode != M.BODY:
			list.append([l.one.id, l.at, l.yaw, 0 if l.seat < 0 else 1])
	return list


## Who is out in the road: [at, velocity].
func crossing() -> Array:
	var list: Array = []
	for l: Life in close.values():
		if l.mode == M.WALK and l.clear and l.i < l.over.size() and l.over[l.i] != null:
			list.append([l.at, l.vel])
	return list


func has(id: int) -> bool:
	return out.has(id)


## Gives one of them a body of their own from now on, running from `from`. null: they aren't out there.
func flesh(id: int, from: Vector3 = Vector3.INF) -> Body:
	var l: Life = out.get(id)
	if l == null or l.tier == Tier.ABSTRACT:
		return null
	if l.mode == M.BODY:
		return players.strays.get(id)
	_up(l)
	_work(l, -1)
	_leave_seat(l)
	l.pose = 0
	l.mode = M.BODY
	_real.erase(l)
	return strays.lend(id, l.at, l.yaw, l.vel, from if from != Vector3.INF else l.at)


## strays.gd: they have got over it.
func _calm(id: int, at: Vector3) -> void:
	var l: Life = out.get(id)
	if l == null or l.mode != M.BODY:
		return
	l.at = at
	l.fled = false
	l.told = []
	l.mode = M.WALK
	if not l.plan.is_empty() and l.plan[l.k].below and l.plan[l.k].until > Clock.game_s:
		_follow(l, PackedVector3Array([at]), PackedInt64Array(), PackedVector3Array([l.plan[l.k].to]))      # back to their bed: up on the street they'd have to come through the ground
		_rank(l)
		calmed.emit(l)
		return
	for d: int in rooms:
		if rooms[d].holds(at):
			l.nook = [d, -1 if rooms[d].row.has("clerk") else 0]           # out the way everyone goes
	while l.k < l.plan.size() - 1 and l.plan[l.k].until < Clock.game_s + 600.0:
		l.k += 1
	_set_out(l)
	_rank(l)
	calmed.emit(l)


## They didn't. Someone else moves in the morning after next.
func _ended(id: int) -> void:
	var l: Life = out.get(id)
	if l == null:
		return
	_vanish(l)
	l.mode = M.GONE
	_gone_for_good(l)


func _gone_for_good(l: Life) -> void:
	var gone: Dictionary = Game.state.people.get_or_add("gone", {})
	if gone.has(l.one.slot) and l.away == "":
		return                         # they were dead already when they were laid out
	l.away = ""
	(Game.state.people.get_or_add("away", {}) as Dictionary).erase(l.one.slot)
	comes(l, (Clock.day() + 2) * Days.DAY + 5.0 * Days.H)
	died.emit(l)


## Anybody who lives here right now, for whoever needs a name: not the dead, not somebody up for the weekend.
func anybody(dice: RandomNumberGenerator) -> Life:
	var l: Life = lives[dice.randi() % folk.locals]
	for n in 20:
		if l.mode != M.GONE:
			break
		l = lives[dice.randi() % folk.locals]
	return l


## When somebody new takes the place of the dead.
func comes(l: Life, when: float) -> void:
	l.back = when
	(Game.state.people.get_or_add("gone", {}) as Dictionary)[l.one.slot] = when


## They are taken somewhere, and are here again then: the same person, with everything they know.
func send_away(l: Life, why: String, until: float) -> void:
	if l.mode == M.BODY:
		strays.send_off(l.one.id)
	if l.mode == M.BODY or l.mode == M.GONE:
		return
	comes(l, until)
	l.away = why
	(Game.state.people.get_or_add("away", {}) as Dictionary)[l.one.slot] = why
	_off_the_street(l)


## A visitor whose stay is over, or who hasn't come yet.
func leaves(l: Life, back: float) -> void:
	_off_the_street(l)
	l.back = back


func _off_the_street(l: Life) -> void:
	_work(l, -1)
	_leave_seat(l)
	l.held = 0.0
	l.scared = 0.0
	l.nerve = -1.0
	l.fled = false
	l.due = 0
	l.pose = 0
	l.gesture = 0
	l.vel = Vector3.ZERO
	_vanish(l)
	l.mode = M.GONE


# ------------------------------------------------------------------------------------------------------------ what others see
## Only what can't be worked out from the last word.
func _share(l: Life) -> void:
	if l.mode == M.BODY or l.tier == Tier.ABSTRACT:
		return
	var loose := 0.07 if l.tier == Tier.REAL else 0.3
	var mode := Body.Mode.REST if (l.seat >= 0 or l.pose == 1) and l.mode == M.OUT else (Body.Mode.DOWN if l.pose == 2 else Body.Mode.GROUND)
	var gesture := SLEEP if l.pose == 2 else l.gesture
	var key := mode | gesture << 4 | (l.seat + 1 if l.mode == M.OUT else 0) << 12
	if not l.told.is_empty():
		var ago := (Clock.tick_count - int(l.told[0])) * Clock.DT
		if int(l.told[4]) == key and ((l.told[1] as Vector3) + (l.told[2] as Vector3) * ago).distance_squared_to(l.at) < loose * loose \
				and absf(angle_difference(float(l.told[3]), l.yaw)) < 0.12 and absf(angle_difference(float(l.told[5]), l.look)) < 0.3 \
				and (l.told[2] as Vector3).distance_squared_to(l.vel) < (0.16 if l.vel != Vector3.ZERO else 0.0001):
			return
	l.told = [Clock.tick_count, l.at, l.vel, l.yaw, key, l.look]
	Game.people.set_motion(l.one.id, l.at.x, l.at.y, l.at.z, l.vel, looks(l.yaw, l.look, mode, gesture, l.seat, with_dog(l)), 3.0 if l.tier == Tier.REAL else 1.0)


## From home out for a walk and back, the dog comes along. Not when something is up.
func with_dog(l: Life) -> bool:
	if l.one.mind.pet != "dog" or l.mode == M.BODY or l.scared > 0.0 or l.gesture in [HANDS, HURT, COWER] or l.k < 1 or l.k >= l.plan.size():
		return false
	var walks_: Array = [Days.Act.STROLL, Days.Act.BENCH, Days.Act.RAIL]
	var before := l.plan[l.k - 1].act
	return l.plan[l.k].act in walks_ and before == Days.Act.HOME or l.plan[l.k].act == Days.Act.HOME and before in walks_ and l.k > 1 and l.plan[l.k - 2].act == Days.Act.HOME


static func looks(yaw: float, look: float, mode: int, gesture: int, seat: int, dog: bool = false) -> PackedByteArray:
	var x := PackedByteArray()
	x.resize(Players.LOOKS)
	x.encode_u8(0, roundi(fposmod(yaw, TAU) / TAU * 256.0) & 255)
	x.encode_u8(1, roundi(fposmod(look, TAU) / TAU * 256.0) & 255)
	x.encode_s8(2, -34 if gesture == MOURN else (-24 if gesture == HURT else 0))
	x.encode_u8(3, mode | (Body.Stance.CROUCH << 4 if gesture in [COWER, HURT] else 0))
	x.encode_u8(4, Players.WITH_DOG if dog else 0)
	x.encode_u8(5, gesture & 15)
	x.encode_u8(6, gesture >> 4)
	x.encode_s16(7, seat)
	return x
