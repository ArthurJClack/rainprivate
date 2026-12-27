extends Node
## What is behind the front doors, as the player sees it: build/shots/inside_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/inside.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")
## name -> [kind of place, which one, hour, where one stands from the front (x from the door), looking at the back turned by]
const SHOTS := {
	"inside_street": ["home", 3, 15.0, [2.0, 5.0], 0.3], "inside_shopfront": ["books", 0, 14.0, [1.5, 4.5], 0.2],
	"inside_books": ["books", 0, 14.0, [0.0, -1.2], 0.6], "inside_clothes": ["clothes", 0, 14.0, [0.0, -1.2], 0.6], "inside_clothes2": ["clothes", 0, 14.0, [0.0, -1.2], -0.6], "inside_clothes3": ["clothes", 1, 14.0, [0.0, -1.2], 0.2], "inside_grocer": ["grocer", 1, 14.0, [0.0, -1.2], -0.5], "inside_pawn": ["pawn", 0, 14.0, [0.0, -1.2], 0.6],
	"inside_bar": ["bar", 0, 21.0, [0.0, -1.2], 0.6], "inside_diner": ["diner", 0, 14.0, [0.0, -1.2], 0.6], "inside_laundry": ["laundry", 0, 14.0, [0.0, -1.2], -0.6],
	"inside_hotel": ["hotel", 0, 21.0, [0.0, -1.2], 0.6], "inside_office": ["offices", 0, 14.0, [0.0, -1.2], 0.6], "inside_warehouse": ["warehouse", 0, 14.0, [0.0, -1.2], 0.6],
	"inside_home": ["home", 3, 20.0, [0.0, -1.2], 0.5], "inside_home2": ["home", 40, 20.0, [0.0, -1.0], -0.5], "inside_night": ["home", 3, 2.0, [0.0, -1.2], 0.5], "inside_bed": ["home", 3, 2.0, "bed", 0.0], "inside_looks": ["home", 3, 2.0, "looks", 0.0],
	"over_stairs": ["up shop", 0, 14.0, ["way", 6], 0.0], "over_hall": ["up shop", 0, 14.0, ["way", 99], 0.0],
	"over_a": ["up shop", 0, 14.0, ["door", 0], 0.0], "over_b": ["up bar", 0, 21.0, ["door", 1], 0.0], "over_c": ["up offices", 0, 14.0, ["door", 0], 0.0], "over_d": ["up cafe", 0, 14.0, ["door", 1], 0.0],
	"below_store": ["down shop", 1, 14.0, ["way", 3], 0.0], "below_stairs": ["down shop", 1, 14.0, ["way", 6], 0.0], "below_foot": ["down shop", 1, 14.0, ["way", 99], 0.0],
	"below_a": ["down shop", 1, 14.0, ["door", 0], 0.0], "below_b": ["down shop", 1, 14.0, ["door", 1], 0.0], "below_c": ["down shop", 4, 14.0, ["door", 0], 0.0], "below_d": ["down bar", 0, 21.0, ["door", 0], 0.0],
	"below_e": ["down bar", 1, 21.0, ["door", 1], 0.0], "below_f": ["down offices", 0, 14.0, ["door", 0], 0.0], "below_g": ["down cafe", 0, 14.0, ["door", 1], 0.0],
	"rear_way": ["rear shop", 0, 14.0, ["way", 4], 0.0], "rear_in": ["rear shop", 0, 14.0, ["way", 99], 0.0], "rear_a": ["rear bar", 0, 21.0, ["way", 99], 0.0], "rear_b": ["rear cafe", 0, 14.0, ["way", 99], 0.0],
	"rear_c": ["rear offices", 0, 14.0, ["way", 99], 0.0], "rear_d": ["rear shop", 2, 14.0, ["door", 0], 0.0], "rear_e": ["rear bar", 1, 21.0, ["door", 0], 0.0], "rear_f": ["rear offices", 1, 14.0, ["door", 0], 0.0],
	"third_flight": ["up2 shop", 0, 14.0, ["way", 9], 0.0], "third_stairs": ["up2 shop", 0, 14.0, ["way", 11], 0.0], "third_top": ["up2 shop", 0, 14.0, ["way", 99], 0.0], "third_street": ["up2 shop", 0, 14.0, [2.0, 14.0], 0.0],
	"third_attic": ["up2 any", 0, 14.0, ["room", "attic"], 0.0], "third_painter": ["up2 any", 0, 14.0, ["room", "painter"], 0.0], "third_flat": ["up2 any", 0, 20.0, ["room", "flat"], 0.0], "third_sewing": ["up2 any", 0, 14.0, ["room", "sewing"], 0.0],
	"third_grow": ["up2 any", 0, 14.0, ["room", "grow"], 0.0], "third_count": ["up2 any", 0, 23.0, ["room", "count"], 0.0], "third_hotel": ["up2 hotel", 0, 21.0, ["way", 99], 0.6],
	"cellar_boiler": ["down any", 0, 14.0, ["room", "boiler"], 0.0], "cellar_wine": ["down any", 0, 14.0, ["room", "wine"], 0.0], "cellar_caged": ["down any", 0, 14.0, ["room", "caged"], 0.0], "cellar_archive": ["down any", 0, 14.0, ["room", "archive"], 0.0], "cellar_gym": ["down any", 0, 14.0, ["room", "gym"], 0.0], "cellar_band": ["down any", 0, 14.0, ["room", "band"], 0.0], "cellar_darkroom": ["down any", 0, 14.0, ["room", "darkroom"], 0.0], "cellar_cold": ["down any", 0, 14.0, ["room", "cold"], 0.0], "cellar_workshop": ["down any", 0, 14.0, ["room", "workshop"], 0.0],
	"behind_kegs": ["rear any", 0, 14.0, ["room", "kegs"], 0.0], "behind_print": ["rear any", 0, 14.0, ["room", "print"], 0.0], "behind_games": ["rear any", 0, 14.0, ["room", "games"], 0.0], "behind_lockers": ["rear any", 0, 14.0, ["room", "lockers"], 0.0],
	"below_street": ["down shop", 1, 14.0, [2.0, 8.0], 0.0], "over_street": ["up shop", 0, 14.0, [2.0, 8.0], 0.0],
	"inside_stairs": ["tall", 0, 20.0, 2, 0.0], "inside_landing": ["tall", 0, 20.0, 7, 0.0], "inside_upstairs": ["tall", 0, 20.0, 12, 0.35], "inside_up_bed": ["tall", 0, 20.0, -1, 0.5], "inside_up_hall": ["tall", 1, 20.0, 11, 0.0]}

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var x: Array = SHOTS[s]
		var word := String(x[0]).split(" ")
		var of_kind: Array = play.interiors.all.filter(func(r: Rooms.Room) -> bool:
			if word.size() > 1:            # that part of a place of that use
				if x[3][0] is String and x[3][0] == "room":
					return (word[0] != "up2" or Plan.floors(r.of) == 2) and (word[0] != "down" or r.of.has("below")) and (word[0] != "rear" or r.of.has("rear")) and _room_in(Plan.make(r.of), word[0], x[3][1]) != []
				return r.of.use == word[1] and (Plan.climb(r.of) > 0.0 if word[0] == "up" else Plan.floors(r.of) == 2 if word[0] == "up2" else r.of.has("below" if word[0] == "down" else "rear"))
			return Plan.climb(r.of) > 0.0 and r.of.use == "apartments" if x[0] == "tall" else Plan.kind_of(r.of.use, r.of.name) == x[0])
		if of_kind.is_empty():
			print("none: ", x[0])
			continue
		var r: Rooms.Room = of_kind[int(x[1]) % of_kind.size()]
		play.weather.hold(float(x[2]))
		Clock.game_s = 9.0 * Days.DAY + float(x[2]) * Days.H
		me.put(r.at + Basis(Vector3.UP, r.yaw).z * 3.0 + Vector3.UP * 0.3)
		for i in 200:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		var turn := float(x[4])
		var spot: Vector3
		if x[3] is String and x[3] == "looks":           # out of bed because of a noise, at their front door
			_put(r, Days.Act.HOME)
			var l: Object = play.residents.lives[5]
			l.one.gun = ""
			play.residents.prowl(l)
			for i in 1500:
				await get_tree().process_frame
				if l.prowl == 2:
					break
			l.held = 60.0
			l.gaze_t = 60.0
			play.burglary.state(r).seen[l] = true         # they leave us alone for the picture
			play.speech.say(l.one.id, "Hello? Is somebody down there?", 60.0)
			var way: Array = r.row.beds[0].way
			spot = r.spot([(float(way[0][0]) + float(way[1][0])) * 0.5, 0.1, (float(way[0][1]) + float(way[1][1])) * 0.5 - 0.4])
			var to: Vector3 = l.at - spot
			turn = atan2(-to.x, -to.z) - r.yaw
		elif x[3] is int:              # a home's stairs: at that point of the way to a bed up there, looking on along it
			_put(r, Days.Act.HOME)
			var way: Array = (r.row.beds as Array).filter(func(b: Dictionary) -> bool: return b.has("floor"))[0].way
			var k := int(x[3]) if int(x[3]) >= 0 else way.size() - 1
			var w: Array = way[k] if k != 12 else [way[1][0], r.row.climb, float(way[1][1]) - 0.3]
			spot = r.spot(w) + Vector3.UP * 0.1
			var to := r.spot([way[1][0], r.row.climb, -1.0] if k == 12 else (way[k + 1] if k + 1 < way.size() else (r.row.beds as Array).filter(func(b: Dictionary) -> bool: return b.has("floor"))[0].at)) - spot
			turn = atan2(-to.x, -to.z) - r.yaw + turn
		elif x[3] is String:
			_put(r, Days.Act.HOME)
			var bed: Dictionary = r.row.beds[int(play.residents.lives[5].nook[1]) - 100]
			var way: Array = bed.way[-1]
			spot = r.spot([way[0], 0.1, way[1]])
			var to := r.spot(bed.at) - spot
			turn = atan2(-to.x, -to.z) - r.yaw
		elif x[3][0] is String and x[3][0] == "way":         # on the way there from the front door
			var way: Array = r.row.ways[word[0]]
			var k := mini(int(x[3][1]), way.size() - 1)
			spot = r.spot(way[k]) + Vector3.UP * 0.1
			var part: Dictionary = (r.row.more as Array).filter(func(m: Dictionary) -> bool: return m.name == word[0])[0]
			var to := r.spot(way[k + 1] if k < way.size() - 1 else [(float(part.at[0]) + float(part.at[1])) * 0.5, part.at[2], (float(part.at[4]) + float(part.at[5])) * 0.5]) - spot
			turn += atan2(-to.x, -to.z) - r.yaw
			_put(r, Days.Act.WORK)
		elif x[3][0] is String and x[3][0] == "room":        # just inside the door of a room of that kind
			var q: Array = _room_in(r.row, word[0], x[3][1])
			spot = r.spot(q[0])
			turn += q[1]
			_put(r, Days.Act.WORK)
		elif x[3][0] is String:        # through one of the doors there
			var part: Dictionary = (r.row.more as Array).filter(func(m: Dictionary) -> bool: return m.name == word[0])[0]
			var ways: Array = (r.row.doors as Array).filter(func(d: Array) -> bool: return d.size() > 4 and absf(float(d[4]) - float(part.at[2])) < 0.1)
			if ways.is_empty():
				print("no doors: ", s)
				continue
			var d: Array = ways[int(x[3][1]) % ways.size()]
			var out := Basis(Vector3.UP, float(d[3]))
			var n := out.z if word[0] == "up" or word[0] == "down" else -out.z
			var at := Vector3(d[1], float(d[4]) + 0.1, d[2]) + out.x * 0.57 + n * 0.6
			spot = r.spot([at.x, at.y, at.z])
			turn += atan2(-n.x, -n.z)
			_put(r, Days.Act.WORK)
		else:
			spot = r.spot([float(r.of.door) + float(x[3][0]), 0.1, x[3][1]])
			_put(r, Days.Act.HOME if x[0] == "home" else Days.Act.WORK)
		me.put(spot)
		await _load()
		await _aim(cmd, r.yaw + turn)
		await _wait(0.8)
		for i in 240:                  # the furniture comes one piece a frame
			await get_tree().process_frame
		await _take(s)
	Game.close_world()
	get_tree().quit()


## [where to stand, which way to look] in a room of that kind on that floor, [] = there is none.
static func _room_in(row: Dictionary, floor_: String, what: String) -> Array:
	for m: Dictionary in row.more:
		for q: Array in m.get("rooms", []) if m.name == floor_ else []:
			for d: Array in row.doors if q[0] == what else []:
				if d.size() < 5 or absf(float(d[4]) - float(m.at[2])) > 0.1:
					continue
				var out := Basis(Vector3.UP, float(d[3]))
				for k: float in [-1.0, 1.0]:
					var at := Vector3(d[1], float(d[4]) + 0.1, d[2]) + out.x * 0.57 + out.z * 0.6 * k
					if at.x > float(q[1][0]) and at.x < float(q[1][1]) and at.z < float(q[1][2]) and at.z > float(q[1][3]):
						var to := Vector3((float(q[1][0]) + float(q[1][1])) * 0.5, 0, (float(q[1][2]) + float(q[1][3])) * 0.5) - at
						return [[at.x, at.y, at.z], atan2(-to.x, -to.z)]
	return []


## Somebody who belongs there.
func _put(r: Rooms.Room, act: int) -> void:
	var folk: Node = play.residents
	var l: Object = folk.lives[5]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	var s := Days.Step.new()
	s.act = act
	s.place = r.door
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.one.unit = 0
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _take(s: String) -> void:
	get_viewport().disable_3d = false
	Engine.time_scale = 0.05
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
	Engine.time_scale = 1.0
	get_viewport().disable_3d = true
	print(s)


func _aim(cmd: Cmd, yaw: float) -> void:
	cmd.yaw = yaw
	cmd.aim_yaw = yaw
	play.controls.yaw = yaw
	play.controls.pitch = -0.08
	await _wait(0.4)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
