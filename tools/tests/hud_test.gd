extends "res://tools/tests/test_base.gd"
## The HUD (docs/systems/hud.md): finding the way over the streets, every state of every panel at every text size, what the map
## may show and what not, what the police know in words, the radio, and a crew that sees each other's marks.
## `-- only <part ...>` runs just those: streets symbols panels pad map police guest.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Graph := preload("res://src/roads/graph.gd")
const Streets := preload("res://src/roads/streets.gd")
const Hud := preload("res://src/ui/hud.gd")
const Symbols := preload("res://src/ui/symbols.gd")
const Icons := preload("res://src/ui/icons.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Status := preload("res://src/ui/status.gd")
const Notices := preload("res://src/ui/notices.gd")
const PoliceHud := preload("res://src/ui/police_hud.gd")
const Hints := preload("res://src/ui/hints.gd")
const Controls := preload("res://src/view/controls.gd")
const Look := preload("res://src/ui/look.gd")
const Chart := preload("res://src/ui/chart.gd")
const Radio := preload("res://src/police/radio.gd")
const Police := preload("res://src/police/police.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Cost := preload("res://src/core/cost.gd")
const Days := preload("res://src/pop/days.gd")
const OUT := "user://tests/hud.json"
const HOME := Vector3(-79.0, 5.3, 200.0)

var play: Node
var me: Body
var cmd := Cmd.new()
var heard: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var parts := Array(OS.get_cmdline_user_args())
	parts.erase("only")
	for p: Array in [["streets", _streets], ["symbols", _symbols], ["panels", _panels], ["pad", _pad], ["map", _map], ["police", _police], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			if play == null and not p[0] in ["streets", "symbols", "panels"]:
				await _enter()
			await (p[1] as Callable).call()
	if play != null:
		note("lookout %.3f ms a frame, hud %.3f" % [Cost.avg(&"lookout"), Cost.avg(&"hud")])
		Game.to_menu()
		await get_tree().process_frame
	done("HUD")


func _places() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("waterfront") + "/places.json"))


func _enter() -> void:
	Game.to_play("waterfront")
	Game.state.police.clear()
	Game.state.smuggling.clear()          # a job would have a way of its own
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	await _wait(0.4)
	for u: Police.Unit in play.police.units:      # they went with the traffic
		for n in 80:
			var p: Object = play.police._on_beat(u) if u.row == null else null
			if p != null and p.length > 30.0 and (p.at(p.length * 0.5)[0] as Vector3).distance_to(HOME) > 120.0 and play.police._man(u, play.town.send_out("patrol", p, p.length * 0.5, 120.0)):
				break
	me.put(HOME)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.5)


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	if play.police != null:
		play.police.heard.connect(func(who: String, text: String) -> void: heard.append([who, text]))


# ---------------------------------------------------------------------------------------------------------------- parts
func _streets() -> void:
	var g: Graph = Graph.from_data(_places().roads)
	check(Streets.street(g, Vector3(-70, 5, 70)) == "1st Avenue", "1st Avenue is 1st Avenue (%s)" % Streets.street(g, Vector3(-70, 5, 70)))
	var corner := Streets.place(g, Vector3(-68, 5, 278))
	check(Look.words("4 UNTAXED SMOKES TO 1ST AND JUNIPER") == "4 untaxed smokes to 1st and Juniper", "streets keep their capital: %s" % Look.words("4 UNTAXED SMOKES TO 1ST AND JUNIPER"))
	check(corner.begins_with("1st Avenue and ") or corner.ends_with(" and 1st Avenue"), "a corner has two names (%s)" % corner)
	check(Streets.place(g, Vector3(-70, 5, 205)).contains(" near "), "between two corners it is near one (%s)" % Streets.place(g, Vector3(-70, 5, 205)))
	check(Streets.street(g, Vector3(-3000, 0, 0)) == "", "the open sea has no address")
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var bad := 0
	var stray := 0.0
	var longest := 0.0
	var us := Time.get_ticks_usec()
	for i in 60:
		var a := Vector3(r.randf_range(-200, 380), 0, r.randf_range(-400, 400))
		var b := Vector3(r.randf_range(-200, 380), 0, r.randf_range(-400, 400))
		a.y = float(Streets.nearest(g, a).at.y)
		b.y = float(Streets.nearest(g, b).at.y)
		var w := Streets.way(g, a, b)
		if w.size() < 2:
			bad += 1
			continue
		var from := Streets.nearest(g, a)
		var to := Streets.nearest(g, b)
		if w[0].distance_to(from.at) > 0.5 or w[-1].distance_to(to.at) > 0.5:
			bad += 1
		var long := Graph.length_of(w)
		if long < w[0].distance_to(w[-1]) - 0.1:
			bad += 1
		if g.edges[int(from.edge)].cls != "freeway" and g.edges[int(to.edge)].cls != "freeway":      # from up there it is far to the next ramp
			longest = maxf(longest, long - a.distance_to(b) * 1.5)
		for k in w.size() - 1:
			stray = maxf(stray, float(Streets.nearest(g, w[k].lerp(w[k + 1], 0.5)).off))
	us = Time.get_ticks_usec() - us
	check(bad == 0, "a way from anywhere to anywhere (%d of 60 wrong)" % bad)
	check(stray < 6.0, "along the streets (%.1f m off at worst)" % stray)
	check(longest < 450.0, "without going round in circles (%.0f m more than round the corner at worst)" % longest)
	note("a way with the checks takes %.1f ms" % (us / 60000.0))
	var p := Streets.progress(PackedVector3Array([Vector3.ZERO, Vector3(100, 0, 0), Vector3(100, 0, 50)]), Vector3(40, 3, 5))
	check(p.is_equal_approx(Vector2(5, 110)), "how far off, how much is left (%s)" % p)
	check(Radio.toward(Vector3(0, 0, -9)) == "north" and Radio.toward(Vector3(5, 0, 5)) == "southeast" and Radio.toward(Vector3.ZERO) == "", "which way they go")
	check(Chart.clock(8.0 * 3600.0 + 14.0 * 60.0) == "MON 8:14 AM" and Chart.clock(86400.0 * 8.0) == "TUE 12:00 AM" and Chart.clock(12.5 * 3600.0) == "MON 12:30 PM", "the clock")
	check(Chart.edge(Rect2(0, 0, 100, 50), Vector2(500, 25)) == Vector2(100, 25) and Chart.edge(Rect2(0, 0, 100, 50), Vector2(50, -900)) == Vector2(50, 0), "marks wait at the edge")


## Words to symbols: every row of data/ui.json leads to a symbol there is, and things come and go when they should.
func _symbols() -> void:
	Symbols.prepare()
	Icons.prepare()
	Hints.prepare()
	Controls.prepare()
	var gone: Array = []
	for r: Array in Symbols.table.notices:
		if not Icons.has(r[1]) or not r[2] in Symbols.TONES:
			gone.append(r)
	for r: Array in Symbols.table.prompts:
		if r.size() > 2 and not Icons.has(r[2]) or r.size() < 3 and r[1] == "" or String(r[1]).split(" ").size() > 4:
			gone.append(r)
	for e: String in Symbols.table.events:
		if not Icons.has(Symbols.table.events[e][0]):
			gone.append(e)
	for h: String in Hints.hints:
		if (Hints.hints[h] as Dictionary).has("icon") and not Icons.has(Hints.hints[h].icon):
			gone.append(h)
	for g: String in Runs.table.get("goods", {}) if not Runs.table.is_empty() else {}:
		if not Icons.has(String(Loads.row_of(g).get("icon", ""))):
			gone.append(g)
	for k: String in PoliceHud.KINDS:
		if not Icons.has(PoliceHud.KINDS[k]):
			gone.append(k)
	check(gone.is_empty(), "every symbol asked for is there (%s)" % [gone])
	for t: Array in [["YOUR HANDS ARE FULL", "hands", ""], ["SOLD ALL 3 FOR $120", "cash", "$120"], ["$45 IN CASH", "cash", "$45"], ["YOUR CAR: 120 FT NORTH", "car", "120 FT NORTH"],
			["OUT OF GAS. A CAN OR ROADSIDE HELP GETS IT GOING", "fuel", ""], ["THAT IS $80, AND YOU HAVE $12", "cash_bad", "$80"], ["4 OF 5 PINS", "unlock", "4/5"], ["CHARGED TO 80%, $12", "battery", "80%"], ["2.4 GAL IN", "fuel", ""], ["2 TRACKERS OUT OF IT", "tracker", ""]]:
		var n := Symbols.notice(t[0])
		check(n.get("icon") == t[1] and n.get("label") == t[2], "\"%s\" is %s %s (%s)" % [t[0], t[1], t[2], n])
	check(Symbols.notice("SOMETHING NOBODY HAS DRAWN YET").is_empty(), "and what has no symbol says so")
	for t: Array in [["LOCKED: WORK A SLIM JIM IN", "Slim Jim", ""], ["LOCKED", "", "lock"], ["SEARCHING 40%", "Search", ""], ["SLIP THEM $200", "Bribe $200", ""], ["TALK", "Talk", ""], ["TAKE HARBOR 9", "Take Harbor 9", ""], ["SOMETHING NEW, AND A LONG STORY ABOUT IT", "Something New", ""], ["REAR DOOR 2ND FLOOR", "Rear Door 2nd Floor", ""]]:
		var p := Symbols.prompt(t[0])
		check(Look.words(p[0]) == t[1] and p[1] == t[2], "\"%s\" on a button is \"%s\" (%s)" % [t[0], t[1], p])
	check(is_equal_approx(Symbols.share("SEARCHING 40%"), 0.4) and Symbols.share("PAY $40") < 0.0, "a percentage fills the frame")
	var b := Prompts.new()
	add_child(b)
	var one := [{"act": "enter", "text": "GET OUT", "hold": false, "at": Vector2.INF}]
	for n in 5:
		Input.action_press(&"p_enter")
		Input.flush_buffered_events()
		await get_tree().process_frame
		for i in 10:
			b.tell(0.1, one)
		Input.action_release(&"p_enter")
		Input.flush_buffered_events()
		await get_tree().process_frame
	for i in 10:
		b.tell(0.1, one)
	check(int(b.learned.get("GET OUT", 0)) == int(Symbols.table.learned["GET OUT"]) and b.shown().is_empty(), "getting out is learned after a few times (%s, %s)" % [b.learned, b.shown()])
	b.help = [["sprint", "Run"], ["use", "Use"]]
	b.tell(0.1, [{"act": "use", "text": "TALK", "hold": false, "at": Vector2(50, 50)}])
	check(b.shown().size() == 2 and b.shown()[1][1] == "Talk", "help doesn't say twice what a button does (%s)" % [b.shown()])
	for i in 10:
		b.tell(0.1, [])
	b.help = []
	for i in 10:
		b.tell(0.1, [])
	check(b.shown().is_empty(), "nothing to do, nothing on screen")
	b.queue_free()
	var s := Status.new()
	add_child(s)
	s.put("health", "heart", 1.0, Look.INK, false)
	s._process(6.0)
	check(not s.shows("health"), "a full heart goes away")
	s.put("health", "heart", 0.6, Look.INK, false)
	check(s.shows("health"), "a hit brings it back")
	s._process(6.0)
	check(not s.shows("health"), "for a moment")
	s.peek = true
	check(s.shows("health"), "or as long as we ask for it")
	s.peek = false
	s.put("health", "heart", 0.2, Look.LOW, true)
	s._process(60.0)
	check(s.shows("health"), "and nearly dead it stays")
	s.queue_free()
	var n := Notices.new()
	add_child(n)
	n.say("YOUR HANDS ARE FULL")
	n.say("YOUR HANDS ARE FULL")
	n.event("paid", 280)
	n.say("SOMETHING NOBODY HAS DRAWN YET")
	check(n.shown().size() == 3 and n.shown()[1].label == "$280" and n.shown()[2].label == "Something nobody has drawn yet", "what just happened (%s)" % [n.shown()])
	check(n.lately == ["SOMETHING NOBODY HAS DRAWN YET", "PAID, $280", "YOUR HANDS ARE FULL"], "in words in the pause menu (%s)" % [n.lately])
	for i in 80:
		n._process(0.1)
	check(n.shown().is_empty(), "and gone again")
	n.queue_free()
	var k := PoliceHud.known([["A", 1, [["olive jacket", false, "top"], ["your face", true, "face"]], "", ""], ["B", 1, [["olive jacket", true, "top"]], "", ""]])
	check(k == [["shirt", true], ["face", true]], "what one agency still looks for counts (%s)" % [k])


## Draws all of it, in every size: a script error or a panel off the screen fails.
func _panels() -> void:
	Loads.prepare()
	Runs.prepare()
	var places := _places()
	var g: Graph = Graph.from_data(places.roads)
	var hud := Hud.new()
	add_child(hud)
	var fake := FakePolice.new()
	add_child(fake)
	hud.police.police = fake
	hud.small.sheet.places = places
	hud.small.sheet.graph = g
	hud.big.setup(places, g)
	var loads := Loads.new()           # not in the tree: only what it says is aboard
	hud.cargo.loads = loads
	var goods: Array = Loads.rows.keys()
	var marks: Array = [{"kind": "search", "at": Vector2(-60, 180), "r": 90.0, "color": Look.BLUE}, {"kind": "cop", "at": Vector2(-70, 210), "color": Look.BLUE},
		{"kind": "cop_car", "at": Vector2(-60, 230), "yaw": 1.0, "color": Look.LOW}, {"kind": "goal", "at": Vector2(300, -300), "color": Look.GO},
		{"kind": "pin", "at": Vector2(-90, 190), "color": Look.INK}, {"kind": "mate", "at": Vector2(-80, 215), "yaw": 2.0, "color": Chart.color_of(2)}, {"kind": "me", "at": Vector2(-79, 200), "yaw": 0.4, "color": Look.INK}]
	var n := 0
	for s: float in [Look.LEAST, 1.0, Look.MOST]:
		Settings.put("hud/size", s)
		for state in 5:
			fake.me = {"heat": mini(state, 3), "seen": state == 3, "x": 0.0, "z": 0.0, "r": 90.0, "cuff": 0.4 if state == 4 else 0.0, "left": state / 5.0}
			fake.knows = [[], [["PHPB", 1, [], "break-in", "look different"]], [["PHPB", 2, [["olive jacket", true, "top"], ["blue beanie", false, "hat"]], "robbery", "get out of sight"]], [["PHPB", 3, [["your face", true, "face"], ["heavyset", true, "build"], ["olive jacket", false, "top"], ["black jeans", true, "pants"], ["brown beanie", true, "hat"], ["dark hair", true, "hair"], ["a gray Tamuro Plover", false, "car"]], "homicide", "stay out of sight"], ["HCSO", 2, [["olive jacket", false, "top"], ["a gray Tamuro Plover", false, "car"], ["plate KRD 417", false, "plate"]], "homicide, from PHPB", "900 ft more and they turn back"]], []][state]
			loads.manifest = {} if state == 0 else {7: range(state * 3).map(func(i: int) -> Array: return [goods[i % goods.size()], 0.5 + i * 0.05])}
			if state in [1, 3]:
				hud.radio.hear("DISPATCH", "Caller says robbery, 1st Avenue near Cedar Street. They're looking for somebody heavyset in an olive jacket and black jeans, brown beanie.")
			hud.cargo.tell(7, ["marquess", "packmule"][state % 2])
			hud.small.marks = marks
			hud.small.needed = true
			hud.small.night = state == 2
			hud.small.limit = 13.4
			hud.small.left = 800.0 if state > 1 else 0.0
			hud.small.next = {"kind": ["left", "sharp_right", "ramp", "arrive", "back"][state], "street": "Cedar Street", "far": 90.0, "then": "right"}
			for speed: float in [-1.0, 25.0]:
				hud.small.device = "" if speed < 0.0 else ["clip", "nav", "tablet", "moto", "rally"][state]
				hud.small.tell(0.5, Vector2(-79, 200), state * 1.3, speed)
			await get_tree().process_frame
			await get_tree().process_frame
			n += 1
		var r := hud.small.rect()
		var all := Rect2(Vector2.ZERO, hud.small.size)
		check(all.encloses(r) and r.size.x > 60.0, "the map fits at %d%% (%s)" % [roundi(s * 100), r])
		for z: float in [0.5, 1.2, 3.0]:
			hud.big.open(Vector2(-79, 200))
			hud.big.marks = marks
			hud.big.zoom = z
			hud.big.tell(g)
			await get_tree().process_frame
			n += 1
		hud.big.shut()
	Settings.put("hud/size", 1.0)
	# Up on the small map is the way we look.
	hud.small.needed = true
	hud.small.tell(10.0, Vector2(0, 0), 0.0, -1.0)
	var mid := hud.small.to_map(Vector2.ZERO)
	check(hud.small.to_map(Vector2(0, -10)).y < mid.y - 5.0, "facing north, north is up")
	hud.small.tell(10.0, Vector2(0, 0), PI * 0.5, -1.0)
	check(hud.small.to_map(Vector2(-10, 0)).y < mid.y - 5.0 and absf(hud.small.to_map(Vector2(-10, 0)).x - mid.x) < 0.5, "facing west, west is up")
	check((hud.small.sheet.get_transform() * Vector2(-10, 0)).distance_to(hud.small.to_map(Vector2(-10, 0))) < 0.5, "and the streets lie under the marks")
	hud.small.needed = false
	for i in 3:
		hud.small.tell(10.0, Vector2.ZERO, 0.0, -1.0)
	check(hud.small.rect() == Rect2(), "on foot with nowhere to go there is no map")
	hud.big.cross = Vector2(100, 50)
	check(hud.big.to_map(Vector2(100, 50)).is_equal_approx(hud.big.size * 0.5), "the cross is in the middle of the big map")
	for want: Array in [["less", false, true], ["none", false, false], ["full", true, true]]:
		hud.next()
		check(String(Settings.value("hud/show")) == want[0] and hud.small.visible == want[1] and hud.radio.visible == want[1] and hud.prompts.visible == want[2] and hud.police.visible == want[2], "U: %s" % want[0])
	note("%d states drawn" % n)
	loads.free()
	hud.queue_free()
	fake.queue_free()
	await get_tree().process_frame


class FakePolice extends Node:
	var me := {}
	var knows: Array = []


func _of(kind: String) -> Array:
	return play.lookout.marks.filter(func(m: Dictionary) -> bool: return m.kind == kind)


func _button(b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = down
	Input.parse_input_event(e)
	await _wait(0.12)


func _tap(b: int) -> void:
	await _button(b, true)
	await _button(b, false)


## A controller in the real game: what opens, what closes, and what doesn't.
func _pad() -> void:
	var h: Hud = play.hud
	await _tap(1)
	check(not h.pause.visible and play.controls.stance == 1, "B crouches, and that is all")
	await _tap(1)
	check(play.controls.stance == 0, "and gets up again")
	await _tap(6)
	check(h.big.visible and not h.pause.visible, "MENU is the map")
	await _tap(1)
	check(not h.big.visible and play.controls.stance == 0, "B shuts it, without crouching")
	await _tap(6)
	await _tap(6)
	check(h.pause.visible and not h.big.visible, "MENU twice is the menu")
	await _tap(1)
	check(not h.pause.visible and play.controls.stance == 0, "B shuts that too (%s, %s, stance %d)" % [h.pause.visible, h.pause.page, play.controls.stance])
	await _tap(6)
	await _tap(6)
	await _tap(6)
	check(not h.pause.visible and not h.big.visible, "and so does MENU (%s %s)" % [h.pause.visible, h.big.visible])
	me.put(HOME + Vector3(0, 0, 6.0))      # nothing within reach there
	await _wait(0.5)
	# LB held: the other half of the buttons, and what they are.
	await _button(9, true)
	await _wait(0.4)
	var acts: Array = h.prompts.shown().map(func(s: Array) -> String: return s[0])
	check(["social", "stash", "outer", "call_car", "hud"].all(func(a: String) -> bool: return acts.has(a)), "LB shows what else there is (%s)" % [h.prompts.shown()])
	await _tap(0)
	await _button(9, false)
	check(not (play.pockets.board() as Dictionary).is_empty(), "LB and A are our pockets")
	var slung: bool = play.controls.command().hands & Cmd.H.SLING != 0
	await _button(12, true)
	check(not slung and play.controls.command().hands & Cmd.H.SLING == 0, "the d-pad picks from them and slings nothing")
	await _button(12, false)
	await _button(9, true)
	await _tap(0)
	await _button(9, false)
	Controls.pad = false


func _map() -> void:
	check(_of("me").size() == 1 and (_of("me")[0].at as Vector2).distance_to(Vector2(me.at().x, me.at().z)) < 0.5, "we are on the map")
	check(play.lookout.street == "1st Avenue", "and it says where (%s)" % play.lookout.street)
	# Police: only those in sight.
	var car: RefCounted = null
	for u: Police.Unit in play.police.units:
		if u.row != null:
			car = u.row
			break
	check(car != null, "there is a patrol car")
	if car != null:
		var row: Object = car
		var hidden := _of("cop_car").all(func(m: Dictionary) -> bool: return (m.at as Vector2).distance_to(Vector2(me.at().x, me.at().z)) < 172.0)
		check(hidden, "none that we couldn't see")
		var wall: Dictionary = play.combat._wall(me.at() + Vector3.UP * 1.6, row.at + Vector3.UP * 1.6)
		me.put(row.at + Vector3(0, 0.4, 0) + Basis(row.q).x * 5.0)
		await _until(func() -> bool: return not _of("cop_car").is_empty(), 6.0)
		check(not _of("cop_car").is_empty(), "one next to us is on it")
		if not wall.is_empty():
			me.put(HOME)
			await _wait(4.5)
			check(_of("cop_car").all(func(m: Dictionary) -> bool: return (m.at as Vector2).distance_to(Vector2(row.at.x, row.at.z)) > 1.0) or play.combat._wall(play._eye(), row.at + Vector3.UP * 1.6).is_empty(), "and gone again behind the houses")
	me.put(HOME)
	await _wait(1.0)
	# Our own mark and the way to it.
	var to := Vector3(170, 21.5, -250)
	play.crew.put(to)
	await _wait(1.6)
	check(play.crew.own() == to and _of("pin").size() == 1, "our mark is on the map")
	check(play.lookout.way.size() > 2 and play.lookout.left > 400.0, "with a way to it (%.0f m)" % play.lookout.left)
	check((play.hud.small.sheet.way.points as PackedVector2Array).size() == play.lookout.way.size(), "drawn on the map")
	var before: float = play.lookout.left
	me.put(play.lookout.way[2] + Vector3.UP * 0.3)
	await _wait(1.5)
	check(play.lookout.left < before - 1.0, "that gets shorter")
	me.put(to + Vector3(4, 0.5, 0))
	await _until(func() -> bool: return play.crew.own() == Vector3.INF and play.lookout.way.is_empty(), 6.0)
	check(play.crew.own() == Vector3.INF and play.lookout.way.is_empty(), "and is over once we are there (we are at %s, %s, %d points)" % [me.at(), play.crew.own(), play.lookout.way.size()])
	play.crew.put(Vector3(NAN, 0, 0))
	play.crew.put(Vector3(9e9, 0, 0))
	check(play.crew.marks.is_empty(), "nonsense is no place")
	# The big map takes the hands, not the feet.
	play.controls.mapping = true
	Input.action_press(&"p_fire")
	Input.action_press(&"p_forward")
	Input.flush_buffered_events()
	var c: Cmd = play.controls.command()
	check(c.hands == 0 and c.move.y > 0.5, "with the map open we walk but don't shoot")
	play.controls.mouse(Vector2(30, -10), 1.0)
	check(play.controls.cross == Vector2(30, -10), "and the mouse moves the cross")
	play.controls.cross = Vector2.ZERO
	Input.action_release(&"p_fire")
	Input.action_release(&"p_forward")
	play.controls.mapping = false
	me.put(HOME)
	await _wait(1.0)


func _police() -> void:
	var police: Police = play.police
	heard.clear()
	var says: Dictionary = Police.Minds.worn(Players.id_of(1))
	check(police.knows.is_empty(), "nobody knows anything")
	var at := me.at() + Vector3(30, 0, 0)
	var desc := {"top": says.top, "pants": says.pants, "hair": says.hair, "build": says.build}
	var c := police.book.report({"what": "robbery", "x": at.x, "y": at.y, "z": at.z, "desc": desc, "car": {}}, Police.now())
	police._take(c, 0.0)
	await _until(func() -> bool: return not police.knows.is_empty(), 3.0)
	check(police.knows.size() == 1 and police.knows[0][0] == "PHPB" and (police.knows[0][2] as Array).size() >= 3, "they know what the caller saw (%s)" % [police.knows])
	check(not police.knows.is_empty() and (police.knows[0][2] as Array).all(func(r: Array) -> bool: return r[1]), "and it all fits us")
	await _until(func() -> bool: return heard.size() >= 2, 5.0)
	check(heard.size() >= 2 and String(heard[0][0]) == "DISPATCH" and String(heard[0][1]).contains("robbery") and String(heard[0][1]).contains("1st Avenue"), "the dispatcher says what and where (%s)" % [heard.slice(0, 2)])
	check(heard.any(func(x: Array) -> bool: return String(x[0]).begins_with("UNIT ")), "and a car answers")
	for x: Array in heard:
		check(not String(x[1]).contains("{") and not String(x[1]).contains("  "), "whole sentences: %s" % x[1])
	c.desc.hat = "purple top hat"
	c.suspects[Players.id_of(1)] = true
	await _until(func() -> bool: return not police.knows.is_empty() and (police.knows[0][2] as Array).any(func(r: Array) -> bool: return not r[1]), 2.0)
	check(not police.knows.is_empty() and (police.knows[0][2] as Array).any(func(r: Array) -> bool: return r[0] == "purple top hat" and not r[1]), "what we no longer wear is struck out")
	# Someone else's trouble far away is not for our ears.
	c.why = "lost"
	police._end(c, false)
	await _wait(1.0)
	check(police.knows.is_empty(), "over: they know nothing")
	check(heard.any(func(x: Array) -> bool: return x[0] == "DISPATCH"), "and say so")
	heard.clear()
	var far := police.book.report({"what": "assault", "x": 300.0, "y": 25.0, "z": -300.0, "desc": {"top": "plaid"}, "car": {}}, Police.now())
	police._take(far, 0.0)
	police.radio.said.clear()
	await _wait(1.5)
	check(not police.radio.said.is_empty(), "the radio talks")
	check(heard.is_empty() or not _nobody_near(), "but not to us")
	if not far.units.is_empty():       # beside an officer it is
		var o: Object = (far.units[0] as Police.Unit).crew[0]
		var there := Body.new() if o.body == null else o.body as Body
		check(o.body == null or police.radio.hears(1, far) == (there.at().distance_to(me.at()) < Radio.EAR), "unless an officer stands beside us")
		if o.body == null:
			there.free()
	police._end(far, false)
	me.put(HOME)
	await _wait(0.5)


func _nobody_near() -> bool:
	for u: Police.Unit in play.police.units:
		for o: Object in u.crew:
			if o.body != null and o.body.at().distance_to(me.at()) < Radio.EAR:
				return false
	return true


func _guest_sees() -> void:
	me.put(HOME)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/hud_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	(play.players.bodies[2] as Body).put(Vector3(380, 45.0, -680))      # as far as it goes
	play.crew.put(Vector3(50, 13, 100))
	var id := Players.id_of(2)
	var c: Police.Case = play.police.book.report({"what": "robbery", "x": 170.0, "y": 21.0, "z": -300.0, "desc": Police.Minds.worn(id).duplicate(), "car": {}}, Police.now())
	c.suspects[id] = true
	await _until(func() -> bool: return play.crew.marks.has(2), 30.0)
	check(play.crew.marks.get(2) == Vector3(1, 2, 3), "the guest's mark is on our map")
	check(play.police.knows.is_empty(), "their trouble isn't ours")
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 20.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if not x is Dictionary:
		OS.kill(pid)
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(bool(x.pin), "the guest sees our mark")
	check(float(x.mate) < 3.0, "and us, a long way off (%.1f m wrong)" % float(x.mate))
	check(int(x.knows) >= 4, "and what the police know about them (%d things)" % int(x.knows))
	await _until(func() -> bool: return not play.crew.marks.has(2), 12.0)
	OS.kill(pid)
	check(not play.crew.marks.has(2), "their mark goes when they do")


func _guest() -> void:
	get_tree().current_scene = null
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	await _wait(4.0)
	play.crew.put(Vector3(1, 2, 3))
	await _until(func() -> bool: return play.crew.marks.has(1) and play.crew.far.has(1) and not play.police.knows.is_empty(), 15.0)
	await _wait(1.0)
	var mates := _of("mate")
	var x := {"pin": play.crew.marks.get(1) == Vector3(50, 13, 100) and _of("pin").size() == 2, "mate": (mates[0].at as Vector2).distance_to(Vector2(HOME.x, HOME.z)) if mates.size() == 1 else 999.0,
		"knows": (play.police.knows[0][2] as Array).size() if not play.police.knows.is_empty() else 0}
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await _wait(1.0)
	Game.to_menu()
	await _wait(2.0)
	get_tree().quit()


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
