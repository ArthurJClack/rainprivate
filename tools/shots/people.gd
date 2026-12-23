extends Node3D
## A line of people in every pose, day light, for looking at. godot --path . res://tools/shots/people.tscn -> build/shots/people_*.png

const Person := preload("res://src/view/person.gd")
const SkyView := preload("res://src/view/sky.gd")
const POSES := [
	["stand", {}], ["walk", {"vel": 1.7}], ["jog", {"vel": 4.3}], ["sprint", {"vel": 6.9}], ["crouch", {"stance": 1}], ["crouch_run", {"stance": 1, "vel": 3.5}],
	["prone", {"stance": 2, "vel": 0.9}], ["air", {"mode": 1, "up": 2.0}], ["vault", {"mode": 2, "way": 0.45}], ["climb", {"mode": 2, "way": 0.3, "high": true}], ["ladder", {"mode": 3}],
	["swim", {"mode": 4, "vel": 2.6}], ["sit", {"mode": 5}], ["lean", {"mode": 5, "lean": true}], ["aim", {"aiming": true}], ["wave", {"gesture": 1}], ["point", {"gesture": 2}], ["shrug", {"gesture": 4}]]


func _ready() -> void:
	add_child(SkyView.new(false))
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.3)
	floor_.material_override = fm
	add_child(floor_)
	var all: Array = []
	for i in POSES.size():
		var p := Person.new()
		add_child(p)
		p.dress(Person.outfit(i + 1))
		all.append(p)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	for shot: Array in [["front", 2.5], ["side", 1.4], ["back", -0.4]]:
		for t in 40:
			for i in POSES.size():
				var o: Dictionary = POSES[i][1]
				var yaw := float(shot[1])
				var vel := Basis(Vector3.UP, yaw) * Vector3(0, float(o.get("up", 0.0)), -float(o.get("vel", 0.0)))
				(all[i] as Person).pose(1.0 / 30.0, {"at": Vector3((i % 9) * 1.35 - 5.4, 0.0 if int(o.get("mode", 0)) != 4 else -0.6, -2.6 if i < 9 else 0.4), "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": vel, "mode": o.get("mode", 0),
					"stance": o.get("stance", 0), "aiming": o.get("aiming", false), "high": o.get("high", false), "stun": false, "gesture": o.get("gesture", 0), "way": o.get("way", 0.0), "lean": o.get("lean", false)})
		cam.position = Vector3(0, 3.0, 8.4)
		cam.look_at(Vector3(0, 0.7, -1.0))
		await _shot("people_" + String(shot[0]))
	# Up close: two bare faces, then the same with a bandana's cover, then a ski mask's.
	for i in 4:
		(all[9 + i] as Person).pose(0.03, {"at": Vector3(i * 0.62 - 0.93, 0, 5.0), "yaw": PI + 0.35 * (i - 1.5), "look_yaw": PI + 0.35 * (i - 1.5), "pitch": 0.0, "vel": Vector3.ZERO, "mode": 0, "stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0})
		(all[9 + i] as Person)._blend = 1.0
		(all[9 + i] as Person).pose(0.03, {"at": Vector3(i * 0.62 - 0.93, 0, 5.0), "yaw": PI + 0.35 * (i - 1.5), "look_yaw": PI + 0.35 * (i - 1.5), "pitch": 0.0, "vel": Vector3.ZERO, "mode": 0, "stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0})
	(all[11] as Person).cover_face(2)
	(all[12] as Person).cover_face(3)
	cam.position = Vector3(0, 1.62, 7.0)
	cam.look_at(Vector3(0, 1.5, 5.0))
	await _shot("people_faces")
	get_tree().quit()


func _shot(file: String) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
	print("shot ", file)
