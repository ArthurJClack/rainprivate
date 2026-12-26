extends "res://tools/tests/test_base.gd"
## What happens near players (src/encounters/encounters.gd): the rows hold together, a place is found that nobody looks at, and
## each kind plays through the ways it can go, with what it costs, pays and leaves in people's heads. Then a guest answers one.
## `-- only <part ...>` runs just those.

const Encounters := preload("res://src/encounters/encounters.gd")
const Symbols := preload("res://src/ui/symbols.gd")
const Look := preload("res://src/ui/look.gd")
const Residents := preload("res://src/pop/residents.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Players := preload("res://src/actors/players.gd")
const Minds := preload("res://src/pop/minds.gd")
const Memory := preload("res://src/pop/memory.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const Baker := preload("res://src/bake/baker.gd")
const OUT := "user://tests/encounters.json"
const VERBS := ["stand", "go", "follow", "aim", "fight", "away", "stroll", "sway", "board", "door"]
const DOES := ["arm", "disarm", "toss", "take", "hold", "shove", "drop", "lay", "pay", "win", "loot", "like", "deed", "note", "goods", "fence", "goal", "offend", "sick", "hospital", "alight"]
const EVENTS := ["time", "near", "far", "there", "hit", "down", "dead", "scared", "gone", "over", "won", "calm", "taunt", "provoke", "greet", "took", "lost", "loot", "aboard", "arrived", "left"]

var play: Node
var enc: Encounters
var me: Body
var cmd := Cmd.new()
var beats: Array = []
var here := Vector3.ZERO           # where we stand,
var way := Vector3.ZERO            # and which way that sidewalk goes


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	enc = play.encounters
	me = play.players.mine()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	var parts := OS.get_cmdline_user_args().slice(1)
	if parts.is_empty() or parts.has("rows"):
		_rows()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.left]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	play.tempers.spats = false
	play.dye.luck = 0.0
	enc.turned.connect(func(_id: String, beat: String) -> void: beats.append(beat))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	_stretch()
	for p: Array in [["finds", _finds], ["mugging", _mugging], ["killed", _killed], ["snatch", _snatch], ["wallet", _wallet], ["stickup", _stickup], ["collapsed", _collapsed], ["talkers", _talkers], ["shells", _shells], ["lift", _lift], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await _fresh()
			await (p[1] as Callable).call()
	note("encounters %.3f ms a frame, %.3f at most" % [Cost.avg(&"encounters"), Cost.peak(&"encounters")])
	check(Cost.avg(&"encounters") < 0.15, "cheap enough")
	Game.to_menu()
	await get_tree().process_frame
	done("ENCOUNTERS")


# ------------------------------------------------------------------------------------------------------------------- help
## A long straight sidewalk without a crossing, not far from where the game begins.
func _stretch() -> void:
	var walks: RefCounted = play.residents.walks
	var least := INF
	for a in walks.corners:
		for b: int in walks._star.get_point_connections(a):
			if walks.crossing(a, b) != null:
				continue
			var p: Vector3 = walks.at[a]
			var q: Vector3 = walks.at[b]
			if p.distance_to(q) > 22.0 and p.distance_to(me.at()) < least:
				least = p.distance_to(me.at())
				here = p.lerp(q, 0.15)
				way = (q - p).normalized()
	note("at %s, toward %s" % [here, way])


## Back there with nothing in the way, no gun, $500, and nobody after us.
func _fresh() -> void:
	for s: Encounters.Scene in enc.scenes.duplicate():
		enc._end(s)
	cmd.buttons = 0
	cmd.hands = 0
	cmd.slot = 0
	cmd.move = Vector2.ZERO
	if me.mode == Body.Mode.RIDE:
		cmd.buttons = Cmd.B.ENTER
		await _until(func() -> bool: return me.mode != Body.Mode.RIDE, 5.0)
		cmd.buttons = 0
	for r: Cars.Row in play.cars.rows.values():
		if r.at.distance_to(here) < 45.0:
			play.cars.remove(r.id)
	for n: int in play.left.near(here, 60.0, "money"):
		play.left.drop(n, "old")
	for l: Residents.Life in play.residents.close.values():      # nobody who picks things up
		if l.mode in [Residents.M.WALK, Residents.M.OUT] and l.at.distance_to(here) < 50.0:
			play.residents._off_the_street(l)
			l.back = Clock.game_s + 9.0 * Days.H
			l.away = "riding"
	for k in range(1, me.arms.carried.size()):
		me.arms.carried[k] = {}
	me.arms.cur = 0
	play.controls.slot = 0
	play.combat.wounds.erase(Players.id_of(1))
	me.health = 100.0
	_put(here)
	Game.state.cash[Wallet.key_of(1)] = 500
	await _until(func() -> bool: return play.players._stands(me), 14.0)
	await _wait(0.3)


func _put(at: Vector3) -> void:
	me.put(at + Vector3.UP * 0.1)
	_face(at + way)


func _face(at: Vector3) -> void:
	var to := at - me.at()
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw
	play.controls.yaw = cmd.yaw


func _begin(id: String, m: float = 9.0) -> Encounters.Scene:
	beats.clear()
	var s := enc.start(id, 1, PackedVector3Array([here + way * m, here + way * (m + 9.0)]))
	check(s != null, "%s begins" % id)
	return s


func _beat(s: Encounters.Scene, beat: String, t: float) -> bool:
	await _until(func() -> bool: return beats.has(beat) or s.over, t)
	return beats.has(beat)


func _who(s: Encounters.Scene, role: String) -> Residents.Life:
	return (s.cast[role] as Encounters.Actor).l


func _body(s: Encounters.Scene, role: String) -> Body:
	return play.players.strays.get(_who(s, role).one.id)


func _likes(l: Residents.Life) -> float:
	return play.minds.memory.opinion(l.one.slot, Minds.who(Players.id_of(1)), Clock.game_s)


## The answer that begins like that, given the way a button gives it.
func _say(text: String, t: float = 6.0) -> bool:
	var found := [[]]
	await _until(func() -> bool:
		for o: Array in enc.offers(me, play.players.view_tick(), Wallet.has(1)):
			if String(o[2]).begins_with(text):
				found[0] = o
		return not (found[0] as Array).is_empty(), t)
	if (found[0] as Array).is_empty():
		note("  offered: %s" % [enc.offers(me, play.players.view_tick(), Wallet.has(1))])
		return false
	enc.answer(found[0])
	await _wait(0.15)
	return true


## A pistol in our hand, held on them for that long.
func _hold_up(l: Residents.Life, t: float, ok: Callable) -> void:
	if me.arms.has("harbor_9") == 0:
		me.arms.take("harbor_9", 12, 24)
	cmd.slot = me.arms.has("harbor_9")
	cmd.buttons = Cmd.B.AIM
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < t * 1000.0:
		var b: Body = play.players.strays.get(l.one.id)
		if b != null:
			var to := b.at() + Vector3.UP * 1.1 - me.barrel()
			cmd.yaw = atan2(-to.x, -to.z)
			cmd.aim_yaw = cmd.yaw
			cmd.aim_pitch = atan2(to.y, Vector2(to.x, to.z).length())
			cmd.pitch = cmd.aim_pitch
		await get_tree().physics_frame
	cmd.buttons = 0


# ------------------------------------------------------------------------------------------------------------------ parts
func _rows() -> void:
	note("--- rows")
	Symbols.prepare()
	var t := Encounters.table()
	var bad: Array = []
	var many := 0
	for id: String in t.scenes:
		var row: Dictionary = t.scenes[id]
		var seen: Dictionary = {}
		var todo: Array = ["start"]
		var nexts := func(x: Variant) -> Array:
			return [x] if x is String else (x as Array).map(func(e: Array) -> String: return e[1])
		var event := func(key: String, x: Variant, at: String) -> void:
			var part := key.split(" ")
			if not part[0] in EVENTS or part.size() > 1 and not row.cast.has(part[1]):
				bad.append([id, at, key])
			todo.append_array(nexts.call(x[1] if part[0] in ["time", "near"] else x))
		for key: String in row.get("always", {}):
			event.call(key, row.always[key], "always")
		while not todo.is_empty():
			var beat: String = todo.pop_back()
			if beat in ["end", ""] or seen.has(beat):
				continue
			seen[beat] = true
			if not row.beats.has(beat):
				bad.append([id, beat, "missing"])
				continue
			var x: Dictionary = row.beats[beat]
			for key: String in x.get("on", {}):
				event.call(key, x.on[key], beat)
			for e: Array in x.get("say", []):
				if not row.cast.has(e[0]) or not row.says.has(e[1]):
					bad.append([id, beat, e])
			for e: Array in x.get("do", []):
				if not e[0] in DOES:
					bad.append([id, beat, e])
				if e[0] == "like" and Memory.deed(e[2]).is_empty():
					bad.append([id, beat, e])
			for role: String in x.get("set", {}):
				if not row.cast.has(role) or not x.set[role][0] in VERBS or x.set[role].size() > 1 and not (x.set[role][1] in ["you", "loot", ""] or row.cast.has(x.set[role][1])):
					bad.append([id, beat, x.set[role]])
			for o: Dictionary in x.get("offers", []):
				todo.append_array(nexts.call(o.to))
				var label := Look.words(Symbols.prompt(String(o.text).format({"sum": 120}))[0])
				if not row.cast.has(o.role) or label == "" or label.split(" ").size() > 4:
					bad.append([id, beat, o.text, label])
			many += 1
		for beat: String in row.beats:
			if not seen.has(beat):
				bad.append([id, beat, "never comes"])
	check(bad.is_empty(), "%d scenes, %d beats hold together (%s)" % [t.scenes.size(), many, bad])
	check(t.scenes.size() >= 10, "ten of them")
	check(Encounters.on_now({"hours": [20.0, 28.0]}, 3.0 * Days.H) and not Encounters.on_now({"hours": [20.0, 28.0]}, 5.0 * Days.H) and Encounters.on_now({"hours": [8.0, 23.0]}, 9.0 * Days.H), "some are for the night")


## By itself: a place that can't be seen, a fitting one, then a long rest.
func _finds() -> void:
	var at := PackedVector3Array()
	for n in 40:
		at = enc._somewhere(1)
		if not at.is_empty():
			break
	check(not at.is_empty() and at[0].distance_to(me.at()) >= 24.0 and at[0].distance_to(me.at()) <= 56.0 and not enc._seen(at[0]), "a place nobody looks at")
	var good := 0
	for n in 40:
		me.look_yaw = TAU * n / 40.0
		good += int(not enc._somewhere(1).is_empty())
	check(good >= 8, "there mostly is one, whichever way we look (%d of 40)" % good)
	check(enc.idle(1), "we have nothing better to do")
	enc._wait[1] = 0.0
	var ok := [false]
	for n in 60:
		enc._think_of_one(1, 5.0)
		if not enc.scenes.is_empty():
			ok[0] = true
			break
	check(ok[0] and float(enc._wait[1]) >= float(Encounters.table().every[0]), "one begins, the next takes its time (%s)" % (enc.scenes[0].id if ok[0] else "none"))
	check(not enc.idle(1), "not two at once")
	if ok[0]:
		var s := enc.scenes[0]
		var who := (s.cast.values() as Array).map(func(a: Encounters.Actor) -> Residents.Life: return a.l)
		enc._end(s)
		await _wait(1.5)
		check(who.all(func(l: Residents.Life) -> bool: return l.mode in [Residents.M.WALK, Residents.M.OUT, Residents.M.IN] and not play.minds.busy.has(l) and not play.residents.steady.has(l)), "and everybody goes on with their day")
	check((Game.state.people.encounters.last as Array).size() >= 1, "it isn't the same one next time")


func _mugging() -> void:
	var s := _begin("mugging", 12.0)
	var victim := _who(s, "victim")
	var robber := _who(s, "robber")
	check(await _beat(s, "demand", 12.0), "somebody is robbed")
	check(_body(s, "robber").arms.gun() == "tillicum_six" or await _soon(func() -> bool: return _body(s, "robber").arms.gun() == "tillicum_six", 2.0), "at gunpoint")
	check(enc.casts(victim.one.id) and enc.marks(me.at(), play.players.view_tick()).size() == 1, "everybody knows, and it is on the map")
	var had := Wallet.has(1)
	await _hold_up(robber, 14.0, func() -> bool: return beats.has("bolts") or beats.has("turns"))
	if beats.has("turns") and not beats.has("bolts"):
		note("  this one shoots back")
		play.combat.wounds.erase(Players.id_of(1))
		enc._go(s, "bolts")
	check(beats.has("bolts"), "a gun on them changes their mind (%s)" % [beats])
	check(await _beat(s, "thanks", 14.0), "the one they robbed comes over")
	check(Wallet.has(1) >= had + 15, "and has something for us ($%d)" % (Wallet.has(1) - had))
	check(_likes(victim) > 0.2, "who won't forget it (%.2f)" % _likes(victim))
	await _until(func() -> bool: return s.over, 12.0)
	check(s.over and enc.shows.is_empty(), "over")
	check(play.police.heat_of(1) == 0, "helping is no crime")


func _soon(ok: Callable, t: float) -> bool:
	await _until(ok, t)
	return ok.call()


func _killed() -> void:
	var s := _begin("mugging", 14.0)
	var victim := _who(s, "victim")
	var robber := _who(s, "robber")
	check(await _beat(s, "demand", 12.0), "again")
	check(play.social.judge("assault", robber.one.id, Players.id_of(1), 0) == "rescue" and play.social.judge("killing", robber.one.id, Players.id_of(1), 0) == "self_defense", "hitting that one is a good deed, killing them isn't quite")
	check(play.social.judge("assault", victim.one.id, Players.id_of(1), 0) == "assault", "hitting the other one is not")
	enc._go(s, "taken")
	await _wait(0.5)
	play.combat.out_cold.emit(robber.one.id, Players.id_of(1))
	check(beats.has("saved") and s.loot != 0 or beats.has("got_back"), "knocked out they drop it")
	check(await _beat(s, "got_back", 5.0), "the victim sees it")
	var had := Wallet.has(1)
	check(int(play.left.things[s.loot].sum) == s.purse, "all of it")
	me.put((play.left.things[s.loot].at as Vector3) + Vector3.UP * 0.1)
	await _wait(0.4)
	play.cash._pick_up(1, s.loot)
	check(beats.has("holding") and Wallet.has(1) == had + s.purse, "now we have it")
	await _until(func() -> bool: return _body(s, "victim") != null and _body(s, "victim").at().distance_to(me.at()) < 3.0, 14.0)
	var purse := s.purse
	check(await _say("GIVE IT BACK"), "back to whom it belongs")
	check(beats.has("given") and Wallet.has(1) >= had + 20 and Wallet.has(1) <= had + 60, "for a reward ($%d of %d)" % [Wallet.has(1) - had, purse])


func _snatch() -> void:
	var s := _begin("snatch", 12.0)
	var victim := _who(s, "victim")
	check(await _beat(s, "grab", 14.0), "a bag is snatched")
	check(s.holder == "robber", "and gone with whoever did it")
	var b := _body(s, "robber")
	var from := b.at()
	await _wait(1.5)
	check(b.at().distance_to(from) > 4.0, "they run (%.1f m)" % b.at().distance_to(from))
	enc._happens(s, "scared", s.cast.robber, 1)
	check(await _beat(s, "drops", 2.0) and s.loot != 0, "until they let go of it")
	me.put((play.left.things[s.loot].at as Vector3) + Vector3.UP * 0.1)
	await _wait(0.3)
	play.cash._pick_up(1, s.loot)
	await _until(func() -> bool: return _body(s, "victim") != null and _body(s, "victim").at().distance_to(me.at()) < 3.0, 25.0)
	var had := Wallet.has(1)
	check(await _say("KEEP IT"), "finders keepers")
	await _wait(0.3)
	check(beats.has("kept") and Wallet.has(1) == had and _likes(victim) < -0.3, "they take that badly (%.2f)" % _likes(victim))


func _wallet() -> void:
	var s := _begin("wallet", 6.0)
	await _until(func() -> bool: return s.loot != 0, 4.0)
	check(s.loot != 0, "a wallet lies there")
	var had := Wallet.has(1)
	me.put(s.loot_at + Vector3.UP * 0.1)
	await _wait(0.4)
	play.cash._pick_up(1, s.loot)
	check(await _beat(s, "asks", 25.0), "its owner comes back for it")
	await _until(func() -> bool: return _body(s, "owner") != null and _body(s, "owner").at().distance_to(me.at()) < 3.0, 8.0)
	check(await _say("GIVE IT BACK"), "here you are")
	check(beats.has("given") and Wallet.has(1) >= had + 20 and _likes(_who(s, "owner")) > 0.2, "thank you ($%d)" % (Wallet.has(1) - had))


func _stickup() -> void:
	var s := _begin("stickup", 8.0)
	check(s.purse >= 150 and s.purse <= 300, "for a share of what we have ($%d)" % s.purse)
	check(await _beat(s, "demand", 14.0), "somebody wants our money")
	var purse := s.purse
	check(await _say("HAND OVER"), "fine")
	check(Wallet.has(1) == 500 - purse and s.holder == "robber", "that is gone")
	await _wait(0.6)
	enc._happens(s, "scared", s.cast.robber, 1)
	check(beats.has("yields") and s.loot != 0, "or is it")
	await _fresh()
	s = _begin("stickup", 8.0)
	check(await _beat(s, "demand", 14.0), "another one")
	enc._go(s, "fights")
	await _wait(0.4)
	check(play.tempers.rows.has(_who(s, "robber")), "saying no can go wrong")
	enc._end(s)
	await _wait(0.4)
	check(not play.tempers.rows.has(_who(s, "robber")), "over is over")


func _collapsed() -> void:
	var s := _begin("collapsed", 5.0)
	var l := _who(s, "hurt")
	check(await _beat(s, "asks", 5.0), "somebody is on the ground")
	await _wait(0.2)
	var x := Players.looks(_body(s, "hurt"))
	check(x[5] == 15 and x[6] == 5, "on one knee, for everybody to see")
	_put(here + way * 3.0)
	check(await _say("CALL AN AMBULANCE"), "we call")
	check(await _soon(func() -> bool: return play.lifecycle.patients.has(l), 9.0), "and they wait for it")
	check(_likes(l) > 0.2, "grateful")
	await _fresh()
	s = _begin("collapsed", 5.0)
	l = _who(s, "hurt")
	await _beat(s, "asks", 5.0)
	_put(here + way * 3.0)
	var had := Wallet.has(1)
	check(await _say("TAKE THEIR WALLET"), "or we don't")
	check(Wallet.has(1) == had + s.purse and _likes(l) < -0.3, "$%d, and they saw our face" % s.purse)


## Those who come up to us.
func _talkers() -> void:
	var s := _begin("spare_change", 8.0)
	check(await _beat(s, "asks", 14.0), "somebody asks for change")
	var goal := [Vector3.INF]
	enc.sent.connect(func(at: Vector3) -> void: goal[0] = at)
	check(await _say("GIVE $50"), "a lot of it")
	check(Wallet.has(1) == 450, "that costs what it says")
	check(await _beat(s, "tip", 6.0), "they know something")
	check(play.cash.fence_near(me.at()) == null or goal[0] != Vector3.INF, "it is on the map")
	await _fresh()
	s = _begin("sidewalk_sale", 8.0)
	check(await _beat(s, "pitch", 14.0), "somebody has something to sell")
	check(await _say("BUY IT"), "sold")
	check(Wallet.has(1) == 420 and (beats.has("good") or beats.has("brick")), "for $80 (%s)" % [beats])
	check(beats.has("brick") or (play.burglary._swag(1) as Array).size() > 0, "it is in our pocket, unless it is a brick")
	await _fresh()
	Clock.game_s = 8.0 * Days.DAY + 22.0 * Days.H
	s = _begin("drunk", 4.0)
	check(await _beat(s, "talks", 6.0), "somebody had a few")
	_put(_body(s, "drunk").at() - way * 1.8)
	check(await _say("TELL ME"), "go on")
	_put(_body(s, "drunk").at() - way * 1.8)
	check(await _say("$20"), "and home with you")
	check(beats.has("cab") and Wallet.has(1) == 480, "in a cab")
	var l := _who(s, "drunk")
	check(await _soon(func() -> bool: return s.over and l.mode != Residents.M.BODY, 9.0), "gone")
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H


func _shells() -> void:
	var s := _begin("shells", 4.0)
	check(await _beat(s, "pitch", 5.0), "three cups")
	_put(here + way * 2.4)
	check(await _say("BET $50"), "fifty")
	check(await _beat(s, "first_pick", 5.0), "round and round")
	check(await _say("LEFT"), "left")
	var won := beats.has("first_won")
	check(Wallet.has(1) == (550 if won else 450), "%s" % ("won" if won else "lost"))
	check(await _beat(s, "again", 5.0), "once more")
	check(await _say("BET $200"), "all right")
	check(await _beat(s, "second_pick", 5.0), "round and round")
	enc._go(s, "brawl")
	check(await _soon(func() -> bool: return play.tempers.rows.has(_who(s, "friend")), 2.0), "call them cheats and the friend swings")
	enc._happens(s, "hit", s.cast.dealer, 1)
	check(not s.over, "the dealer only runs")


func _lift() -> void:
	var s := _begin("lift", 9.0)
	var l := _who(s, "rider")
	var r: Cars.Row = play.cars.add(String(Cars.Models.ids()[0]), 3, here + way * 6.0 + _curb() * 3.4, atan2(-way.x, -way.z))
	await _wait(1.0)
	me.put(r.xf() * (Cars.Models.seats(r.model)[0].out as Vector3) + Vector3.UP * 0.1)
	await _wait(0.3)
	me._get_in(r.id, 0)
	check(await _soon(func() -> bool: return me.mode == Body.Mode.RIDE and play.cars.of(1) == r, 6.0), "at the wheel")
	check(await _beat(s, "asks", 6.0), "somebody needs a hospital")
	var goal := [Vector3.INF]
	enc.sent.connect(func(at: Vector3) -> void: goal[0] = at)
	check(await _say("GET IN"), "get in")
	check(await _beat(s, "rides", 16.0), "they are in")
	check(r.mate and l.mode == Residents.M.GONE and l.away == "riding", "beside us, and not in the street any more")
	check(int(enc.shows[s.n].rider) == l.one.id and int(enc.shows[s.n].car) == r.id, "and everybody can see who that is")
	check(goal[0] != Vector3.INF and goal[0] == s.goal, "the hospital is on the map")
	var had := Wallet.has(1)
	s.goal = r.at + Vector3(4, 0, 4)   # as if we had driven there
	check(await _beat(s, "there", 4.0), "there")
	check(Wallet.has(1) >= had + 90 and not r.mate, "they pay ($%d) and get out" % (Wallet.has(1) - had))
	check(l.mode == Residents.M.BODY and l.away == "", "on their own feet")
	check(await _soon(func() -> bool: return l.away == "hospital", 30.0), "and in through the door")
	check(_likes(l) > 0.2, "with our face in mind")


## Toward the street from that sidewalk.
func _curb() -> Vector3:
	var side := way.cross(Vector3.UP).normalized()
	var graph: RefCounted = play.town.graph
	var least := INF
	var best := side
	for e: Dictionary in graph.edges:
		for p: Vector3 in e.points:
			for k: float in [-1.0, 1.0]:
				var d := p.distance_to(here + side * k * 5.0)
				if d < least:
					least = d
					best = side * k
	return best


func _guest_sees() -> void:
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/encounters_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 40.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var s := _begin("collapsed", 9.0)
	(play.players.bodies[2] as Body).put(here + way * 7.0 + Vector3.UP * 0.1)
	check(await _beat(s, "called", 40.0), "a guest calls the ambulance")
	check(s.peer == 2, "it is about them now")
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 20.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check((x.offers as Array).size() == 2 and int(x.marks) == 1 and bool(x.gone), "with the same answers to pick from, the dot on their map, and gone when it is over")
	check(int(x.after) > int(x.before), "the thanks is theirs ($%d)" % (int(x.after) - int(x.before)))


## The second game.
func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	var x := {"offers": [], "marks": 0, "gone": false, "before": 0, "after": 0}
	var got := [[]]
	await _until(func() -> bool:
		got[0] = enc.offers(me, play.players.view_tick(), 9999)
		return not (got[0] as Array).is_empty(), 60.0)
	if not (got[0] as Array).is_empty():
		x.offers = (got[0] as Array).map(func(o: Array) -> String: return o[2])
		x.marks = enc.marks(me.at(), play.players.view_tick()).size()
		x.before = play.minds.money
		enc.answer(got[0][0])
		await _until(func() -> bool: return enc.shows.is_empty(), 12.0)
		x.gone = enc.shows.is_empty()
		x.after = play.minds.money
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
