extends Node
## Hotels and their rooms upstairs: build/shots/inn_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/inn.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Inn := preload("res://src/economy/inn.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Plan := preload("res://src/interiors/plan.gd")
## name -> [which house, hour, where: desk arch hall in window bath, which room]
const SHOTS := {"inn_desk": [0, 14, "desk", 0], "inn_arch": [1, 14, "arch", 0], "inn_hall": [1, 23, "hall", 0], "inn_room": [1, 15, "in", 1], "inn_twin": [2, 15, "in", 2], "inn_night": [2, 2, "in", 0], "inn_window": [3, 15, "window", 1], "inn_bath": [3, 15, "bath", 0], "inn_case": [1, 15, "case", 0], "inn_asleep": [2, 3, "bed", 1], "inn_door": [2, 23, "door", 1], "inn_front": [2, 21, "front", 0],
	"inn_maid_hall": [1, 9.55, "cart", 0], "inn_maid_door": [2, 9.55, "open", 0], "inn_maid_bed": [2, 9.55, "makes", 0], "inn_maid_cart": [2, 9.55, "near", 0],
	"inn_breakfast": [1, 7.0, "eats", 0], "inn_buffet": [1, 7.0, "plate", 0],
	"inn_supper_carry": [1, 19.0, "carry", 0], "inn_supper_bed": [1, 19.0, "supper", 0], "inn_supper_tray": [1, 19.0, "tray", 0], "inn_supper_after": [1, 19.0, "after", 0]}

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
	play.weather.hold(20.0)
	var want := OS.get_cmdline_user_args()
	var list: Array = play.vault.all.filter(func(q: Vault.Place) -> bool: return q.kind == Inn.KIND and Plan.climb(q.room.of) > 0.0)
	print("%d hotels" % list.size())
	var cam := Camera3D.new()
	play.world.add_child(cam)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		var p: Vault.Place = list[int(o[0]) % list.size()]
		var r := p.room
		Clock.game_s = 9.0 * Days.DAY + float(o[1]) * Days.H
		me.put(r.spot([float(r.of.door), 7.0]) + Vector3.UP * 0.3)
		for i in 600:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		var all := Inn.rooms(r)
		var q: Dictionary = all[int(o[3]) % all.size()]
		if o[2] == "bed":              # wherever somebody lies
			await _load()
			for l: Object in play.residents.out.values():
				var k := Inn.room_at(r, l.at)
				if k >= 0 and l.pose == 2:
					q = all[k]
		if o[2] in ["cart", "open", "makes", "near"]:
			var phase: int = {"cart": 0, "open": 3, "makes": 3, "near": 0}[o[2]]
			for i in 6000:
				await get_tree().process_frame
				var x: Object = play.inn.maids.rounds.get(r.door)
				if x != null and x.l != null and x.n == 0 and x.p == phase and x.l.mode == 1 and x.t > 0.4:
					break
			play.inn.maids.rounds.get(r.door).l.held = 9999.0      # as long as the picture takes
			print("maid: ", play.inn.maids.rounds.get(r.door).p, " ", play.inn.maids.cart_at(r), " ", Clothes.kits.get(play.inn.maids.rounds.get(r.door).l.one.id), " ", Clothes.look(play.inn.maids.rounds.get(r.door).l.one.id).parts)
		if o[2] in ["eats", "plate"]:
			for i in 6000:
				await get_tree().process_frame
				var there: Array = play.inn.breakfast.meals.filter(func(m: Object) -> bool: return m.r == r and m.l.mode == 1 and m.t > 0.4 and m.p == (2 if o[2] == "eats" else 1))
				if not there.is_empty():
					for m: Object in play.inn.breakfast.meals:
						m.l.held = 9999.0
					break
		if o[2] in ["carry", "supper", "tray", "after"]:
			var ups: Node = play.inn.supper
			for l: Object in play.residents.lives:      # everybody who stays there is in
				if l.one.home == r.door and not l.plan.is_empty():
					l.plan[l.k].act = Days.Act.HOME
					l.plan[l.k].place = r.door
					l.plan[l.k].until = Clock.game_s + Days.DAY
					l.nook = []
					l.pose = 0
					l.mode = 0
					play.residents._vanish(l)
			for i in 16000:
				await get_tree().process_frame
				var x: Object = ups.shifts.get(r.door)
				if x == null or x.l == null:
					continue
				x.l.held = 0.0 if i == 0 else x.l.held
				x.t = maxf(x.t, 0.0) if i == 0 else x.t
				x.next = 0 if x.orders.is_empty() else x.next
				if o[2] == "tray" and x.tray >= 0 and x.t > 1.0:
					x.t = -900.0
					break
				if o[2] == "carry" and x.p == 1 and x.l.mode == 1:
					x.l.held = 9999.0
					q = all[x.n]
					break
				if o[2] == "after":
					ups._outside(r, all.find(q), ups.USED)
					break
				if o[2] == "supper":           # as if it had just been brought
					var d: Object = ups._ask(r, all.find(q), 0)
					if d == null:
						continue
					d.p = 2
					d.t = 6.0
					var on: Array = r.row.beds[q.bed].at
					var to_ := r.spot([on[0], float(on[1]) + 0.66, on[2]])
					ups._lay(ups.FULL, to_ + (r.spot(r.row.beds[q.bed].way[-1]) - to_) * Vector3(1, 0, 1) * 0.22, r.yaw)
					break
			print("supper: ", ups.shifts.get(r.door).p if ups.shifts.has(r.door) else -1, " ", ups.diners.size())
		var up := float(r.row.climb)
		var d: Array = r.row.doors[q.door]
		var bed: Array = r.row.beds[q.bed].at
		var way: Array = r.row.beds[q.bed].way
		var from: Array
		var to: Array
		match String(o[2]):
			"desk":
				from = [float(r.of.door), 1.7, -0.6]
				to = [float(r.row.register[0]), 1.0, float(r.row.back_at)]
			"arch":
				from = [float(way[2][0]), 1.6, float(r.row.back_at) + 3.0]
				to = [float(way[4][0]), 1.2, float(way[4][1]) - 0.6]
			"hall":
				from = [float(way[-6][0]), up + 1.65, float(way[-6][2])]
				to = [-float(way[-6][0]), up + 1.1, float(way[-6][2]) + 0.4]
			"eats", "plate":
				var on: Array = r.row.buffet.top
				var sit: Array = r.row.meals[0].at
				for m: Object in play.inn.breakfast.meals:
					if m.r == r and m.p == 2:
						sit = r.row.meals[m.sit].at
				if o[2] == "eats":
					from = [lerpf(float(sit[0]), float(r.row.meals[0].way[0][0]), 1.6), 1.6, float(sit[1]) + 2.0]
					to = [sit[0], 0.9, sit[1]]
				else:
					from = [lerpf(float(on[0]), float(r.row.buffet.at[0]), 2.6), 1.65, float(on[2]) + 1.5]
					to = [on[0], 0.95, on[2]]
			"tray":
				var on: Array = r.row.buffet.tray
				from = [float(on[0]) + (float(on[0]) - float(r.row.buffet.at[0])) * 0.2, 1.55, float(on[2]) + 0.95]      # past whoever waits there
				to = [on[0], 0.95, on[2]]
			"supper":
				from = [float(way[-3][0]), up + 1.65, float(way[-3][2]) - 0.2]
				to = [float(bed[0]) * 0.7 + float(way[-1][0]) * 0.3, up + 0.75, float(bed[2])]
			"after":
				var c: Vector3 = play.inn.maids.beside(r, all.find(q))
				from = [c.x + (0.9 if c.x < float(d[1]) else -0.9), up + 1.4, float(way[-5][2]) - 0.2]
				to = [c.x, up + 0.1, c.z]
			"carry":
				from = [float(way[-5][0]) + (2.0 if float(d[1]) < 0.0 else -2.0), up + 1.6, float(way[-5][2]) - 0.2]
				to = [float(way[-5][0]), up + 1.05, float(way[-5][2])]
			"cart", "open":
				from = [float(way[-5][0]) + (2.6 if float(d[1]) < 0.0 else -2.6), up + 1.6, float(way[-5][2]) - 0.1]
				to = [float(d[1]) + 0.45, up + 0.95, float(d[2]) - 0.2]
			"near":
				var c: Vector3 = play.inn.maids.beside(r, all.find(q))
				from = [c.x + (0.9 if c.x < float(d[1]) else -0.9), up + 1.5, float(way[-5][2]) - 0.35]
				to = [c.x + (0.25 if c.x < float(d[1]) else -0.25), up + 0.75, c.z]
			"makes":
				from = [float(way[-3][0]), up + 1.65, float(way[-3][2]) - 0.2]
				to = [(float(way[-1][0]) + float(bed[0])) * 0.5, up + 0.75, float(bed[2])]
			"in":
				from = [float(way[-2][0]), up + 1.7, float(way[-2][2]) - 0.5]
				to = [(float(q.at[0]) + float(q.at[1])) * 0.5, up + 0.7, -1.5]
			"window":
				from = [float(way[-1][0]), up + 1.7, -1.0]
				to = [float(way[-2][0]) * 0.6 + float(bed[0]) * 0.4, up + 0.6, float(q.at[3]) + 2.0]
			"bath":
				from = [float(q.bath[0]) + (float(d[1]) + 0.45 - float(q.bath[0])) * 0.35, up + 2.5, float(q.bath[1]) - 0.9]
				to = [q.bath[0], up, float(q.bath[1]) + 0.5]
			"case":
				var c: Array = r.row.loot.filter(func(l: Array) -> bool: return l[3] == "suitcase" and Inn.room_at(r, r.spot([l[0], l[1], l[2]])) == all.find(q))[0]
				var mid := (float(q.at[0]) + float(q.at[1])) * 0.5
				from = [lerpf(float(c[0]), mid, 0.85), up + 1.5, float(c[2]) + 0.9]
				to = [c[0], c[1], c[2]]
			"bed":
				var mid := (float(q.at[0]) + float(q.at[1])) * 0.5
				from = [mid + (mid - float(bed[0])) * 0.6, up + 1.65, float(bed[2]) + 1.3]
				to = [bed[0], up + 0.6, bed[2]]
			"door":
				from = [float(d[1]) + 0.9, up + 1.6, float(d[2]) - 1.25]
				to = [float(d[1]) + 0.45, up + 1.25, d[2]]
			"front":
				from = [float(r.of.door) + 5.0, 2.0, 13.0]
				to = [float(r.of.door), 4.0, 0.0]
		me.put(r.spot([float(r.of.door) + 1.2, 0.1, 0.9 if o[2] != "front" else -1.0]))      # not in the way
		play.inn._sent.clear()
		await _load()
		cam.global_position = play.world.from_world(r.spot(from).x, r.spot(from).y, r.spot(from).z)
		cam.look_at(play.world.from_world(r.spot(to).x, r.spot(to).y, r.spot(to).z))
		cam.fov = 78.0
		cam.make_current()
		me.visible = false
		print("%s: %s %s, %d rooms, full %s, out in there %d" % [s, r.of.name, r.id, all.size(), play.inn.full.get(r.door), play.residents.out.values().filter(func(l: Object) -> bool: return not l.nook.is_empty() and int(l.nook[0]) == r.door).size()])
		get_viewport().disable_3d = false
		for i in 90 if o[2] == "supper" else 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		get_viewport().disable_3d = true
	get_tree().quit()


func _load() -> void:
	for i in 900:
		await get_tree().process_frame
		if i > 40 and Streamer.running() and Streamer.idle() and Textures.poll():
			break
