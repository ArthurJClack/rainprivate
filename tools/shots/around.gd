extends Node
## Standing about in the city with everything going on: build/shots/around_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/around.tscn -- [name ...]
## Any other spot: at:x:y:z:yaw[:hour[:up]], y = the ground there, yaw in degrees (0 = to -z). The eye is 2.6 m up, or `up`.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name -> [hour, where the player stands, from where, looking at]
const SHOTS := {
	"around_mill": [12.5, Vector3(-57, 5.4, -1010), Vector3(-54, 8.0, -1000), Vector3(-40, 6.5, -1060)],
	"around_northgate": [12.5, Vector3(182, 11.4, -2700), Vector3(188, 15.0, -2690), Vector3(170, 11.0, -2760)],
	"around_woods": [15.0, Vector3(416.6, 39.2, 100), Vector3(405, 52.0, 100), Vector3(620, 62.0, 190)],
	"around_trees": [14.0, Vector3(416.6, 39.2, 100), Vector3(430, 44.0, 112), Vector3(520, 48.0, 190)],
	"around_porch": [22.0, Vector3(909, 34.3, 60), Vector3(912, 37.0, 70), Vector3(893, 34.0, 0)],
	"around_hill": [16.0, Vector3(909, 34.3, 60), Vector3(912, 37.0, 70), Vector3(893, 34.0, 0)],
	"around_gables": [15.0, Vector3(909, 34.3, 60), Vector3(903, 39.0, 84), Vector3(890, 38.5, 60)],
	"around_snow": [13.0, Vector3(909, 34.3, 60), Vector3(912, 37.0, 70), Vector3(893, 34.0, 0), "snow"],
	"around_yards": [16.0, Vector3(909, 34.3, 60), Vector3(925, 44.0, 20), Vector3(950, 34.0, 62)],
	"around_doors": [16.0, Vector3(909, 34.3, 60), Vector3(903, 36.2, 52), Vector3(925, 35.0, 66)],
	"around_siding": [13.0, Vector3(909, 34.3, 100), Vector3(898, 36.2, 111), Vector3(889, 36.4, 103)],
	"around_shingles": [13.0, Vector3(909, 34.3, 100), Vector3(915, 36.4, 136), Vector3(926, 37.4, 147)],
	"around_flowers": [15.0, Vector3(182, 11.4, -2700), Vector3(178.5, 12.8, -2705), Vector3(172.5, 11.2, -2708)],
	"around_i7": [16.0, Vector3(1330, 15.4, -249), Vector3(1345, 21.0, -249), Vector3(1410, 6.0, -420)],
	"around_greenvale": [12.5, Vector3(3789, 7.8, 330), Vector3(3790, 11.0, 345), Vector3(3776, 8.0, 280)],
	"around_suburb": [16.0, Vector3(3546, 6.2, -690), Vector3(3539, 10.5, -676), Vector3(3558, 7.5, -725)],
	"around_drive": [16.0, Vector3(3546, 6.2, -690), Vector3(3546, 8.2, -688), Vector3(3558, 7.5, -704)],
	"around_alley": [15.0, Vector3(112, 17.6, -318), Vector3(111, 20.0, -316), Vector3(112.5, 18.2, -336)],
	"around_fire": [21.0, Vector3(-112, 4.9, -226), Vector3(-111.5, 7.2, -224), Vector3(-109, 5.6, -240)],
	"around_curb": [12.5, Vector3(281, 30.2, -96), Vector3(280.5, 32.0, -98), Vector3(283.4, 31, -86)],
	"around_hump": [12.5, Vector3(100, 17.3, -696), Vector3(101.5, 19.0, -697), Vector3(110.5, 17.2, -700.5)],
	"around_rain": [12.5, Vector3(182, 11.4, -2700), Vector3(181, 13.8, -2694), Vector3(177.5, 11.6, -2740)],
	"around_walk": [12.5, Vector3(-57, 5.2, -905), Vector3(-61.6, 6.75, -900), Vector3(-62.0, 5.2, -911)],
	"around_corner": [12.5, Vector3(-57, 5.2, -935), Vector3(-61.4, 7.9, -947.5), Vector3(-64.6, 5.0, -957)],
	"around_slabs": [12.5, Vector3(74, 14.9, -1081), Vector3(78, 16.6, -1086.5), Vector3(100, 16.0, -1089)],
	"around_gutter": [12.5, Vector3(-57, 5.2, -880), Vector3(-66.5, 6.6, -883), Vector3(-64.6, 5.0, -893)],
	"around_drain": [12.5, Vector3(-57, 5.2, -890), Vector3(-66.8, 6.5, -944.2), Vector3(-64.0, 5.0, -947.2)],
	"around_drain2": [12.5, Vector3(-57, 5.2, -890), Vector3(-73.2, 6.5, -944.2), Vector3(-76.0, 5.0, -947.2)],
	"around_ramp": [12.5, Vector3(-57, 5.2, -935), Vector3(-66.8, 6.7, -956.8), Vector3(-63.2, 5.0, -953.4)],
	"around_roots": [12.5, Vector3(909, 34.3, 60), Vector3(906.4, 34.75, 45), Vector3(907.2, 34.2, 50)],
	"around_brick": [12.5, Vector3(-57, 5.2, -905), Vector3(-62.4, 6.5, -887), Vector3(-63.0, 5.1, -890)],
	"around_lane": [12.5, Vector3(-57, 5.2, -890), Vector3(-68, 7.4, -880), Vector3(-69, 5.0, -900)],
	"hwy_lanes": [15.0, Vector3(1378, 15.4, -2010), Vector3(1384, 17.2, -2000), Vector3(1386, 14.6, -1940)],
	"hwy_wide": [15.0, Vector3(1376, 15.4, -2010), Vector3(1372, 27.0, -2030), Vector3(1400, 14.0, -1920)],
	"hwy_exit": [15.0, Vector3(1376, 8.0, -905), Vector3(1386, 9.6, -950), Vector3(1384, 5.8, -870)],
	"hwy_over": [16.0, Vector3(1376, 27.4, -2800), Vector3(1392, 30.0, -2803), Vector3(1398, 17.0, -2900)],
	"hwy_float": [15.0, Vector3(2600, 5.4, 13), Vector3(2590, 7.4, 15), Vector3(2680, 5.4, 12)],
	"hwy_deck": [15.0, Vector3(3700, 17.4, 13), Vector3(3690, 19.4, 15), Vector3(3780, 16.4, 12)],
	"hwy_farm": [15.0, Vector3(4700, 12.8, 21), Vector3(4690, 14.6, 16), Vector3(4760, 12.4, 12)],
	"hwy_farm2": [15.0, Vector3(4700, 12.8, 24), Vector3(4680, 22.0, 40), Vector3(4760, 12.0, 0)],
	"hwy_sign": [15.0, Vector3(1375, 9.0, -1010), Vector3(1384, 9.4, -1000), Vector3(1387, 9.0, -950)],
	"hwy_fork": [15.0, Vector3(1375, 9.0, -935), Vector3(1384, 9.0, -935), Vector3(1384, 5.0, -880)],
	"hwy_wall": [15.0, Vector3(1375, 7.0, -420), Vector3(1384, 7.2, -420), Vector3(1352, 6.5, -340)],
	"hwy_noise": [15.0, Vector3(4050, 12.0, 20), Vector3(4040, 14.0, 16), Vector3(4120, 11.6, 40)],
	"hwy_shut": [15.0, Vector3(1390, 19.0, -2400), Vector3(1388, 19.4, -2402), Vector3(1381, 16.8, -2350)],
	"hwy_rail": [15.0, Vector3(1375, 17.0, -2380), Vector3(1385, 18.6, -2425), Vector3(1382, 16.5, -2370)],
	"hwy_median": [15.0, Vector3(1395, 15.4, -2000), Vector3(1396.5, 16.2, -2000), Vector3(1404, 14.6, -1960)],
	"hwy_top": [15.0, Vector3(1375, 9.0, -1010), Vector3(1375, 40.0, -1010), Vector3(1392, 5.0, -880)],
	"hwy_signs": [22.0, Vector3(1375, 9.0, -1010), Vector3(1384, 9.4, -1000), Vector3(1387, 9.0, -950)],
	"hwy_feeder": [15.0, Vector3(1190, 24.0, -2800), Vector3(1180, 26.0, -2803), Vector3(1260, 24.0, -2800)],
	"hwy_board": [15.0, Vector3(1376, 19.0, -2820), Vector3(1386, 21.0, -2830), Vector3(1366, 21.0, -2790)],
	"hwy_field": [15.0, Vector3(4600, 14.0, 60), Vector3(4596, 15.5, 66), Vector3(4640, 14.5, 84)],
	"hwy_night": [22.0, Vector3(1378, 15.4, -2010), Vector3(1384, 17.2, -2000), Vector3(1386, 14.6, -1940)],
	"hwy_rain": [15.0, Vector3(1378, 15.4, -2010), Vector3(1384, 17.2, -2000), Vector3(1386, 14.6, -1940), "rain"],
	"around_signs": [12.5, Vector3(-69, 5.6, 610), Vector3(-73, 7.0, 612), Vector3(-60.4, 8.4, 592)],
	"around_signs_night": [21.5, Vector3(-69, 5.6, 610), Vector3(-73, 7.0, 612), Vector3(-60.4, 8.4, 592)],
	"around_signs_chains": [12.5, Vector3(-166, 4.7, 44), Vector3(-171, 6.2, 47), Vector3(-156, 7.6, 40)],
	"around_signs_east": [12.5, Vector3(49, 13.6, 322), Vector3(53, 15.2, 324), Vector3(40.4, 16.6, 308)],
	"around_signs_pizza": [21.5, Vector3(-69, 5.6, 356), Vector3(-73, 7.0, 358), Vector3(-60.4, 8.4, 342)],
	"around_signs_far": [12.5, Vector3(-69, 5.6, 680), Vector3(-74, 9.0, 690), Vector3(-62, 8.0, 600)],
	"around_night": [22.0, Vector3(182, 11.4, -2700), Vector3(188, 15.0, -2690), Vector3(170, 11.0, -2760)],
}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 12.5 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var cam := Camera3D.new()
	cam.fov = 60
	cam.far = 12000.0
	play.world.add_child(cam)
	var want := OS.get_cmdline_user_args()
	var list: Dictionary = SHOTS.duplicate()
	for a: String in want:
		if a.begins_with("at:"):
			var n := a.split(":")
			var foot := Vector3(float(n[1]), float(n[2]), float(n[3]))
			var to := Basis(Vector3.UP, deg_to_rad(float(n[4]))) * Vector3.FORWARD
			var up := float(n[6]) if n.size() > 6 else 2.6
			list[a] = [float(n[5]) if n.size() > 5 else 12.5, foot + Vector3.UP * 0.3 - to * 6.0, foot + Vector3.UP * up, foot + Vector3.UP * (up * 0.75) + to * 20.0]
	for s: String in list:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = list[s]
		Clock.game_s = 9.0 * Days.DAY + float(o[0]) * Days.H
		play.weather.turn(("rain" if s.ends_with("rain") else "clear") if o.size() < 5 else String(o[4]), true)
		var snowy := o.size() > 4 and String(o[4]) == "snow"
		play.weather.snow_line = -50.0 if snowy else 800.0      # as it would be high up
		if snowy:
			play.weather.values.cold = -50.0
		play.weather.hold(float(o[0]))
		var me: Body = play.players.mine()
		me.put(o[1])
		await get_tree().create_timer(1.0).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		await get_tree().create_timer(6.0).timeout
		get_viewport().disable_3d = false
		Engine.time_scale = 0.02
		for i in 14:
			cam.look_at_from_position(play.world.from_world(o[2].x, o[2].y, o[2].z), play.world.from_world(o[3].x, o[3].y, o[3].z))
			cam.make_current()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s.replace(":", "_"))
		Engine.time_scale = 1.0
		get_viewport().disable_3d = true
		print("%s: %d cars on the road, %d people about" % [s, play.town.traffic.trips.size(), play.residents.out.size()])
	Game.close_world()
	get_tree().quit()
