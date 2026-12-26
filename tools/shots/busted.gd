extends Node
## An arrest from the cuffs to the station's door: build/shots/busted_*.png. Names after -- take just those.
##   godot --path . --fixed-fps 60 res://tools/shots/busted.tscn

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Players := preload("res://src/actors/players.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const AT := Vector3(-70, 5.2, 70)
## name -> s since the cuffs
const SHOTS := {"busted_cuffs": 0.3, "busted_word": 2.4, "busted_dark": 4.25}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 17.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	play.weather.hold(17.0)
	get_viewport().disable_3d = true
	me.put(AT)
	for i in 1500:
		RenderingServer.render_loop_enabled = false      # needs --fixed-fps
		await get_tree().process_frame
		if i > 400 and play.players._stands(me):
			break
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false
	Game.state.cash[Wallet.key_of(1)] = 1240
	for i in 20:
		await get_tree().process_frame
	play.police._arrest(Players.id_of(1), me, play.police.forces[0])
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		while play.hud.busted.t < float(SHOTS[s]):
			get_viewport().disable_3d = play.hud.busted.t < float(SHOTS[s]) - 0.25
			await get_tree().process_frame
		if want.is_empty() or want.has(s):
			await _take(s)
	get_viewport().disable_3d = true
	while play.hud.busted.on():
		await get_tree().process_frame
	get_viewport().disable_3d = false
	while play.hud.busted.visible:
		await get_tree().process_frame
	for i in 20:
		await get_tree().process_frame
	await _take("busted_out")
	get_tree().quit()


func _take(s: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
	print("took ", s)
