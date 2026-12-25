extends Node3D
## The phone in the corner and in the hand. godot --path . res://tools/shots/phone.tscn -> build/shots/phone_*.png

const Phone := preload("res://src/phone/phone.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Bank := preload("res://src/economy/bank.gd")
const Days := preload("res://src/pop/days.gd")


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	var map := "waterfront"
	Game.to_play(map)
	for d: Dictionary in [Game.state.people, Game.state.police]:
		d.clear()
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	var only := OS.get_cmdline_user_args()
	var me: Body = play.players.mine()
	var hud: Control = play.hud.phone
	var phone: Phone = play.phone
	var shell: RefCounted = hud.shell
	Game.state.cash["?"] = 640
	play.weather.hold(14.0)
	Bank.change(1, 1850, "Sold: Gray rain shell")
	Bank.change(1, -40, "ScanCat Pro")
	phone.rec(1, "scancat").until = Clock.game_s + 86400.0
	phone.apps.scancat.welcome(1)
	await _wait(1.5)
	phone.apps.burnr.once(1, "s:wren", "Wren", "You did fine tonight. There's a man called Tully on the pier who always needs a driver.")
	phone.apps.burnr.once(1, "s:ike", "Ike", "my back is killing me. next time you carry")
	phone.police.alarm("robbery", me.at() + Vector3(60, 0, 30))
	await _wait(1.0)
	if only.is_empty() or only.has("card"):
		await _grab("phone_card")
	shell._time += 20.0
	hud.take()
	await _wait(0.8)
	await _grab("phone_home")
	for x: Array in [["waypoint", "home", null], ["puddle", "home", null], ["swapline", "home", null], ["swapline", "cars", null], ["cedar", "home", null], ["burnr", "thread", "s:wren"], ["burnr", "home", null], ["scancat", "home", null], ["waypoint", "ways", null], ["curbline", "home", null]]:
		if not only.is_empty() and not only.has(x[0]):
			continue
		if x[1] == "home" and x[0] == "waypoint":
			var doors: Array = phone.residents.walks.doors
			phone.crew.call(&"put", phone.residents.walks.door(doors.size() / 2))
			await _wait(1.0)
		if x[0] == "curbline":
			phone.ask("curbline", "order")
			await _wait(4.0)
		shell.open(x[0], x[1], x[2])
		await _wait(0.6)
		await _grab("phone_%s_%s" % [x[0], x[1]])
	if only.is_empty() or only.has("call"):
		shell.run(["call", "911"], "burnr")
		await _wait(0.4)
		await _grab("phone_ring")
		shell.back()
		shell.open("puddle")
		shell.choose()
		for c in "the ferry smells like fries again":
			shell.letter(c)
		await _wait(0.3)
		await _grab("phone_write")
		shell.back()
	play.controls.first_person = true
	play.controls.pitch = -0.35
	await _wait(1.0)
	await _grab("phone_eyes")
	play.controls.first_person = false
	if only.is_empty() or only.has("front"):
		# Our own hand from the front, by a camera of our own.
		var cam := Camera3D.new()
		play.world.add_child(cam)
		var own: Node3D = play.people.own()
		cam.fov = 40.0
		cam.global_position = own.global_position + own.global_basis * Vector3(0.7, 1.6, -1.5)
		cam.look_at(own.global_position + Vector3.UP * 1.35)
		play.hud.visible = false
		await _wait(0.3)
		cam.make_current()
		await _wait(0.3)
		await _grab("phone_hand")
		cam.global_position = own.global_position + own.global_basis * Vector3(0.45, 1.85, 0.6)
		cam.look_at(own.global_position + own.global_basis * Vector3(0.05, 1.35, -0.4))
		await _wait(0.3)
		await _grab("phone_over")
		cam.queue_free()
		play.cam.make_current()
		play.hud.visible = true
	if only.is_empty() or only.has("car"):
		var r: Object = play.cars.add("marquess", 1, Vector3(-64.5, 5.3, 40), 0.0)
		me.put(Vector3(-62.5, 5.3, 40))
		await _wait(1.0)
		me._get_in(r.id, 0, 1.0)
		play.phone.crew.put(Vector3(48, 4, 100))
		await _wait(1.5)
		if not hud.on():
			hud.take()
		shell.open("waypoint")
		await _wait(1.0)
		await _grab("phone_car")
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _grab(name_: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % name_)
