extends "res://tools/shots/inside.gd"
## Gun stores and armor plates: build/shots/armor_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/armor.tscn -- [name ...]

const GunStore := preload("res://src/crime/gun_store.gd")
const Plates := preload("res://src/combat/plates.gd")
const Players := preload("res://src/actors/players.gd")
## name -> [which store, hour, from its door, looking at the back turned by, row of the counter or -1, tile]
const STORE := {"armor_street": [1, 21.0, [3.5, 8.0], 0.3, -1, 0], "armor_room": [1, 14.0, [0.0, -1.2], 0.5, -1, 0], "armor_room2": [0, 14.0, [0.0, -1.2], -0.5, -1, 0], "armor_guns": [1, 14.0, [0.0, -1.2], 0.5, 0, 5], "armor_rounds": [1, 14.0, [0.0, -1.2], 0.5, 1, 1],
	"armor_vests": [1, 14.0, [0.0, -1.2], 0.5, 2, 1], "armor_plates": [1, 14.0, [0.0, -1.2], 0.5, 3, 2], "armor_sides": [1, 14.0, [0.0, -1.2], 0.5, 5, 1], "armor_hit": [1, 14.0, [0.0, -1.2], 0.5, -2, 0]}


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
	var id := Players.id_of(1)
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	Game.state.cash[play.gun_store.Wallet.key_of(1)] = 1240
	play.gun_store.Wallet.change(1, 0, &"test")
	var want := OS.get_cmdline_user_args()
	var all: Array = play.interiors.all.filter(func(r: Rooms.Room) -> bool: return Rooms.kit(r).get("guns", false))
	for s: String in STORE:
		if not want.is_empty() and not want.has(s):
			continue
		var x: Array = STORE[s]
		var r: Rooms.Room = all[int(x[0])]
		play.weather.hold(float(x[1]))
		Clock.game_s = 9.0 * Days.DAY + float(x[1]) * Days.H
		me.put(r.at + Basis(Vector3.UP, r.yaw).z * 3.0 + Vector3.UP * 0.3)
		for i in 200:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		play.residents.open[r.door] = true
		_put(r, Days.Act.WORK)
		me.put(r.spot([float(r.of.door) + float(x[2][0]), 0.1, x[2][1]]))
		await _load()
		await _aim(cmd, r.yaw + float(x[3]))
		if me.arms.has("foundry_15") == 0:
			me.arms.take("harbor_9")
			me.arms.take("foundry_15", 30, 60)
		if int(x[4]) != -1 and not GunStore.carries(id):
			play.clothes.dress(1, GunStore.piece("tan"))
			await _wait(0.4)
			var set_ := Plates.of(["ceramic", "steel", "poly", ""])
			set_[1] = 46
			set_[5] = 81
			play.gun_store.put(id, set_)
		await _wait(0.8)
		if int(x[4]) >= 0:
			play.hud.counter.open(me.arms)
			play.hud.counter.row = int(x[4])
			play.hud.counter.picks[int(x[4])] = int(x[5])
			await _wait(0.4)
		elif int(x[4]) == -2:
			play.combat.wounds[id].health = 71.0
			var set_ := GunStore.set_of(id).duplicate()
			set_[1] = 28
			play.gun_store.put(id, set_)
			await _wait(0.7)
		await _take(s)
		play.hud.counter.shut()
	Game.close_world()
	get_tree().quit()
