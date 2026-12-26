extends Node
## What stands on roofs, from a few steps away: build/shots/roof_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/rooftops.tscn -- [unit_big ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
# row of data/rooftops.json: how far off one stands
const SHOTS := {"unit_small": 2.6, "unit_mid": 3.2, "unit_big": 4.6, "condenser": 2.0, "exhaust": 2.3, "mushroom": 1.5, "turbine": 1.6, "stack": 1.5, "skylight": 2.3, "hatch": 2.2, "dish": 2.0,
	"aerial": 3.6, "cells": 4.6, "solar": 2.6, "bucket_up": 1.7, "chairs_up": 2.4, "tank_wood": 7.5, "stair_house": 5.0, "cooling_tower": 5.5, "duct_run": 3.8, "garden_up": 2.8, "gull_nest": 1.4}
const COUNT := 2

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	Game.to_play("halloway")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	for kind: String in SHOTS:
		if not want.is_empty() and not want.has(kind):
			continue
		var there: Array = (play.players.spots.data.roofs as Array).filter(func(p: Array) -> bool: return p[0] == kind)
		for n in COUNT:
			var p: Array = there[(n * 2 + 1) * there.size() / (COUNT * 2)]
			var foot := Vector3(p[1], p[2], p[3])
			var off: float = SHOTS[kind]
			var at := foot + Basis(Vector3.UP, float(p[4]) + (0.5 if n == 0 else -0.6)) * Vector3(0, 0.15, off)
			me.put(at)
			play.weather.hold(13.0)
			play.controls.first_person = true
			var yaw := atan2(at.x - foot.x, at.z - foot.z)
			play.controls.yaw = yaw
			play.controls.pitch = {"tank_wood": 0.22, "aerial": 0.15, "cells": 0.05, "stair_house": -0.02, "cooling_tower": 0.0}.get(kind, -atan2(1.2, off))
			cmd.yaw = yaw
			cmd.aim_yaw = yaw
			await _load()
			await _wait(0.8)
			for k in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/roof_%s_%d.png" % [kind, n])
			print(kind, " ", n, " ", at, " stands at ", me.at())
	Game.close_world()
	get_tree().quit()


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
