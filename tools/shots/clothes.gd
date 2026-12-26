extends Node3D
## What people can wear, day light, for looking at. godot --path . res://tools/shots/clothes.tscn -> build/shots/clothes_*.png

const Clothes := preload("res://src/clothing/clothes.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Person := preload("res://src/view/person.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const SkyView := preload("res://src/view/sky.gd")
## One of each: [base, mid, outer, armor, legs, feet, head, eyes, hands, extra], piece or [piece, color, pattern].
const SETS := [["tee", "", "", "", "track_pants", "sneakers"], ["tank", "", "", "", "shorts", "sneakers", "cap"], ["thermal", "flannel", "", "", "jeans", "work_boots", "beanie"], ["tee", "hoodie", "", "", "cargos", "sneakers", "", "glasses"],
	["undershirt", "sweater", "", "", "slacks", "dress_shoes", "", "sunglasses"], ["tee", "polo", "", "", ["cargos", "olive", "camo"], "trail_shoes", "bucket_hat"], ["tee", "hoodie", "rain_shell", "", "rain_pants", "rain_boots"], ["thermal", "", "puffer", "", "jeans", "work_boots", "beanie", "", "", "scarf"],
	["ringer", "", "denim_jacket", "", "jeans", "sneakers", "", "", "", "chain"], ["tee", "", "leather_jacket", "", "jeans", "work_boots", "", "sunglasses", "leather_gloves"], ["undershirt", "", "trench", "", "slacks", "dress_shoes", "felt_hat"], ["undershirt", "cardigan", "wool_coat", "", "slacks", "dress_shoes", "", "glasses", "", "scarf"],
	["undershirt", "", ["blazer", "gray", "check"], "", "slacks", "dress_shoes"], ["thermal", "overshirt", "hi_vis", "", "work_pants", "work_boots", "hard_hat", "", "work_gloves"], ["thermal", "", "duster", "", "work_pants", "work_boots", "felt_hat"], ["tee", "", "", "plate_carrier", "cargos", "work_boots", "cap", "sunglasses", "leather_gloves"]]


func _ready() -> void:
	Outfit.prepare()
	add_child(SkyView.new(false))
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.3)
	floor_.material_override = fm
	add_child(floor_)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	var row: Array = []
	for i in SETS.size():
		var wear := Outfit.empty()
		for x: Variant in SETS[i]:
			if x is Array:
				Outfit.put(wear, x[0], x[1], x[2])
			elif x != "":
				var c: Array = Outfit.pieces[x].colors
				Outfit.put(wear, x, c[i % c.size()])
		row.append(Outfit.look(i + 3, wear))
	await _line(cam, row.slice(0, 8), "clothes_light")
	await _line(cam, row.slice(8), "clothes_heavy")
	await _line(cam, row.slice(8), "clothes_back", 0.35)
	row = []
	for kit: String in ["dock", "smart", "counter", "old", "student", "broke", "street", "street"]:
		row.append(Outfit.look(row.size() + 40, Outfit.dressed(row.size() + 40, kit, 1, row.size() % 2 == 0)))
	await _line(cam, row, "clothes_kits")
	await _line(cam, row.slice(4) + row.slice(0, 4), "clothes_walk", 2.2, true)
	for c: Node in get_children():
		c.queue_free()
	_in_game.call_deferred()


## The wardrobe at home, a shop, a rifle on the back and people in the rain.
func _in_game() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * 86400.0 + 14.0 * 3600.0
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	play.weather.hold(14.0)
	var clothes: Clothes = play.clothes
	Game.state.cash["?"] = 400
	var on := func(ids: Array) -> void:
		var w := Outfit.empty()
		for x: Array in ids:
			Outfit.put(w, x[0], x[1])
		clothes._of(1).wear = Array(w)
		clothes._tell(1)
	on.call([["tee", "white"], ["rain_shell", "olive"], ["jeans", "blue"], ["sneakers", "gray"]])
	clothes._of(1).saved[0] = clothes._of(1).wear.duplicate()
	me.put(play.home.room.spot([-0.42, 0.25, -7.0]))
	await _wait(2.0)
	await _grab("clothes_rail")
	play.hud.wardrobe.open(Clothes.Place.HOME, "WARDROBE", [])
	play.hud.wardrobe._step_tab(3)
	play.hud.wardrobe._move(2)
	await _wait(1.5)
	await _grab("clothes_wardrobe")
	play.hud.wardrobe.shut()
	for r: Rooms.Room in play.interiors.all:
		if Plan.kind_of(r.of.use, r.of.name) == "clothes":
			me.put(r.at + Basis(Vector3.UP, r.yaw).z * 3.0 + Vector3.UP * 0.2)
			while not r.ready:
				await get_tree().process_frame
			play.residents.open[r.door] = true
			me.put(r.spot([float(r.of.door), 0.1, -1.6]))
			me.yaw = r.yaw
			await _wait(1.5)
			play.hud.wardrobe.turn = play.cam.best_mirror(me, play.people.own().position)
			play.hud.wardrobe.open(Clothes.Place.SHOP, r.of.name, Clothes.stock(r))
			play.hud.wardrobe.tab = Outfit.OUTER
			play.hud.wardrobe.again()
			play.hud.wardrobe._move(3)
			await _wait(1.5)
			await _grab("clothes_shop")
			play.hud.wardrobe.shut()
			break
	me.arms.take("foundry_15", 30, 60)
	me.put(play.home.room.spot([1.6, 0.2, 7.0]))
	play.weather.turn("rain", true)
	clothes._wash(Players.id_of(1), [0.6, 0.5, 0.7, 0.3, 0.0])
	play.controls.yaw = play.home.room.yaw + 1.2
	cmd.yaw = play.controls.yaw
	await _wait(3.0)
	await _grab("clothes_rifle")
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _grab(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
	print("shot ", file)


func _line(cam: Camera3D, looks: Array, file: String, turn: float = PI, moves: bool = false) -> void:
	var all: Array = []
	for i in looks.size():
		var p := Person.new()
		add_child(p)
		p.dress(looks[i])
		if file == "clothes_walk":
			p.soil(0.8 if i % 3 == 0 else 0.0, 0.9 if i % 3 == 1 else 0.0, 0.8 if i % 3 == 2 else 0.0)
		all.append(p)
	for t in 30:
		for i in all.size():
			var yaw := turn + (0.25 if i % 2 == 0 else -0.25)
			(all[i] as Person).pose(1.0 / 30.0, {"at": Vector3((i % 8) * 0.95 - 3.32, 0, 0), "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": Basis(Vector3.UP, yaw) * Vector3(0, 0, -2.0 if moves else 0.0), "mode": 0,
				"stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0})
	cam.position = Vector3(0, 1.45, 6.6)
	cam.look_at(Vector3(0, 0.92, 0))
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
	print("shot ", file)
	for p: Person in all:
		p.queue_free()
