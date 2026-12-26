extends Node
## What the frame is made of: triangles and draws on screen and in the sun's shadows, by what they belong to, at a few places.
##   godot --path . res://tools/perf/weigh.tscn -- [place ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name -> [where the player stands, from where, looking at]
const PLACES := {
	"downtown": [Vector3(281, 30.2, -96), Vector3(280.5, 32.0, -98), Vector3(283.4, 31, -86)],
	"hill": [Vector3(909, 34.3, 60), Vector3(912, 37.0, 70), Vector3(893, 34.0, 0)],
	"northgate": [Vector3(182, 11.4, -2700), Vector3(188, 15.0, -2690), Vector3(170, 11.0, -2760)],
}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 12.5 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var cam := Camera3D.new()
	cam.fov = 70
	cam.far = 12000.0
	play.world.add_child(cam)
	var want := OS.get_cmdline_user_args()
	for s: String in PLACES:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = PLACES[s]
		play.weather.turn("clear", true)
		play.weather.hold(12.5)
		var me: Body = play.players.mine()
		me.put(o[0])
		await get_tree().create_timer(1.0).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		get_viewport().disable_3d = false
		Engine.time_scale = 0.02
		for i in 4:
			cam.look_at_from_position(play.world.from_world(o[1].x, o[1].y, o[1].z), play.world.from_world(o[2].x, o[2].y, o[2].z))
			cam.make_current()
			await RenderingServer.frame_post_draw
		var vp := get_viewport().get_viewport_rid()
		var said := []
		for t: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			said.append("%.2f M in %d draws" % [RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		print("%s: on screen %s, shadows %s, all viewports %.2f M" % [s, said[0], said[1], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
		_list(cam)
		Engine.time_scale = 1.0
		get_viewport().disable_3d = true
	Game.close_world()
	get_tree().quit()


## Estimated from what stands in view: a row for each kind of thing, heaviest first.
func _list(cam: Camera3D) -> void:
	var rows := {}
	var planes := cam.get_frustum()
	for n: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree() or n.get_viewport() != get_viewport():
			continue
		var box := n.global_transform * n.get_aabb()
		var far := box.get_center().distance_to(cam.global_position)
		if n.visibility_range_end > 0.0 and far > n.visibility_range_end or far < n.visibility_range_begin:
			continue
		var mesh: Mesh = null
		var count := 1
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			count = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		elif n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		if mesh == null:
			continue
		var tris := 0
		for i in mesh.get_surface_count():
			tris += (RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("index_count", 0) as int) / 3
			if tris == 0:
				tris += (RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("vertex_count", 0) as int) / 3
		var seen := true
		for p in planes:
			if box.get_support(-p.normal).dot(p.normal) - p.d > 0.0:
				seen = false
				break
		var casts := n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and far - box.size.length() * 0.5 < 220.0
		var mat: Material = n.material_override if n.material_override != null else (mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null)
		var of := String(n.name).rstrip("0123456789@") if not String(n.name).begins_with("@") else ""
		var up: Node = n.get_parent()
		while of == "" or of == "_":
			of = "" if String(up.name).begins_with("@") else String(up.name)
			var script: Script = up.get_script()
			if script != null:
				of = script.resource_path.get_file()
			up = up.get_parent()
			if up == null:
				break
		if n.get_parent().get_parent() != null and String(n.get_parent().get_parent().name).contains("World") or n.visibility_range_end > 0.0:
			of = "cell %s to %d m" % ["many" if n is MultiMeshInstance3D else "mesh", n.visibility_range_end]
		var key := "%s | %s" % [of, (mat as ShaderMaterial).shader.resource_path.get_file() if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null else str(mat)]
		var r: Array = rows.get_or_add(key, [0, 0, 0, 0])
		r[0] += tris * count if seen else 0
		r[1] += 1 if seen else 0
		r[2] += tris * count if casts else 0
		r[3] += 1
	var keys := rows.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return rows[a][0] + rows[a][2] > rows[b][0] + rows[b][2])
	for k: String in keys.slice(0, 28):
		print("  %8.1f k in %4d seen, %8.1f k may cast, %5d in all  %s" % [rows[k][0] / 1000.0, rows[k][1], rows[k][2] / 1000.0, rows[k][3], k])
