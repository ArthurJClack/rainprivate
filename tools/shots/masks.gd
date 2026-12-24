extends Node3D
## Everything that goes over a head, close up. godot --path . res://tools/shots/masks.tscn -> build/shots/masks_*.png

const Person := preload("res://src/view/person.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Masks := preload("res://src/clothing/masks.gd")
const SkyView := preload("res://src/view/sky.gd")
const M := Masks.MASK
const H := Masks.HELMET
## [piece, color, more pieces, bits]
const MASKS := [["bandana", "red", ["cap", "sunglasses"], M], ["gaiter", "olive", ["beanie"], M], ["medical_mask", "white", [], M], ["ski_mask", "black", [], M], ["bear_mask", "brown", [], M], ["king_mask", "yellow", [], M], ["moon_mask", "cream", [], M], ["hockey_mask", "white", [], M]]
const HELMETS := [["full_face", "red", [], H], ["full_face", "black", [], H | Masks.VISOR], ["full_face_clear", "white", [], H], ["open_face", "cream", ["sunglasses", "bandana"], H | M], ["bike_helmet", "yellow", [], H], ["ski_helmet", "orange", ["gaiter"], H | M], ["riot_helmet", "black", [], H], ["latex_face", "tan", ["hoodie"], M | Masks.HOOD]]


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
	cam.fov = 26.0
	await _line(cam, MASKS, "masks_masks", PI)
	await _line(cam, HELMETS, "masks_helmets", PI)
	await _line(cam, HELMETS, "masks_side", PI * 0.5)
	for c: Node in get_children():
		c.queue_free()
	_in_game.call_deferred()


## The wheel, the wardrobe and what the phone says.
func _in_game() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * 86400.0 + 14.0 * 3600.0
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	var me: Node = play.players.mine()
	var cmd := preload("res://src/actors/cmd.gd").new()
	play.players.read_input = func() -> RefCounted: return cmd
	play.weather.hold(14.0)
	var id := preload("res://src/actors/players.gd").id_of(1)
	var w := Outfit.empty()
	for x: Array in [["tee", "white"], ["hoodie", "gray"], ["leather_jacket", "black"], ["jeans", "blue"], ["sneakers", "white"], ["ski_mask", "black"], ["full_face", "red"], ["sunglasses", "black"]]:
		if Outfit.clash(w, [Outfit.pieces[x[0]].n, 0, 0]) == "":
			Outfit.put(w, x[0], x[1])
	play.clothes._of(1).wear = Array(w)
	(play.clothes._of(1).closet as Array).append_array([[57, Outfit.colors.brown[0], 0], [59, Outfit.colors.cream[0], 0], [55, Outfit.colors.white[0], 0]])
	play.clothes._tell(1)
	var says: Dictionary = preload("res://src/pop/minds.gd").worn(id).duplicate()
	play.police.forces[0].book.put_on_file("robbery", 2, says, {}, [], Vector3.ZERO, Clock.game_s)
	await _wait(1.5)
	Input.action_press(&"p_mask")
	await _wait(1.0)
	await _grab("masks_wheel")
	Input.action_release(&"p_mask")
	await _wait(0.3)
	me.put(play.home.room.spot([-0.42, 0.25, -7.0]))
	await _wait(1.5)
	play.hud.wardrobe.open(1, "WARDROBE", [])
	play.hud.wardrobe._step_tab(10)
	await _wait(1.0)
	await _grab("masks_wardrobe")
	play.hud.wardrobe.shut()
	preload("res://src/economy/bank.gd").change(1, 9000, "x")
	play.phone.apps.nobody.asked(1, "order", "good")
	play.phone.apps.nobody.welcome(1)
	play.hud.phone.take()
	await _wait(1.0)
	play.hud.phone.shell.open("nobody", "agency", 0)
	await _wait(1.5)
	await _grab("masks_phone")
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _grab(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)


func _line(cam: Camera3D, list: Array, file: String, turn: float) -> void:
	var all: Array = []
	for i in list.size():
		var w := Outfit.empty()
		for x: String in ["tee", ["leather_jacket", "rain_shell", "denim_jacket", "puffer"][i % 4], "jeans", "sneakers"] + list[i][2]:
			Outfit.put(w, x)
		Outfit.put(w, list[i][0], list[i][1])
		var worn := {1: w}
		Masks.wear = func(_id: int) -> PackedByteArray: return worn[1]
		Masks.on = {1: list[i][3]}
		var p := Person.new()
		add_child(p)
		p.dress(Masks.dress(1, Outfit.look(i + 3, w)))
		all.append(p)
	for t in 20:
		for i in all.size():
			var yaw := turn + (0.4 if i % 2 == 0 else -0.4)
			(all[i] as Person).pose(1.0 / 30.0, {"at": Vector3((i % 4) * 0.62 - 0.93, 0.0 if i < 4 else 0.62, 0.0 if i < 4 else -0.5), "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": Vector3.ZERO, "mode": 0,
				"stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0})
	cam.position = Vector3(0, 1.95, 3.0)
	cam.look_at(Vector3(0, 1.92, 0))
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
	for p: Node in all:
		p.queue_free()
	await get_tree().process_frame
