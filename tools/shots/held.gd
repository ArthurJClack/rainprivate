extends Node3D
## What people have in their hands, day light: food, cups, phones, a guitar, sticks, umbrellas.
##   godot --path . res://tools/shots/held.tscn -> build/shots/held_*.png

const Person := preload("res://src/view/person.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const SkyView := preload("res://src/view/sky.gd")
## Picture -> [gesture, `way`] for each of them, how fast they walk, whether it rains
const ROWS := {"held_food": [[[15, 11], [15, 11], [15, 11], [15, 11], [15, 11], [15, 12], [15, 12]], 0.0, 0.0], "held_things": [[[8, 0], [14, 0], [15, 1], [15, 9], [15, 10], [15, 12], [7, 0]], 0.0, 0.0],
	"held_umbrellas": [[[0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0]], 1.4, 1.0]}


func _ready() -> void:
	Outfit.prepare()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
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
	for shot: String in ROWS:
		var row: Array = ROWS[shot]
		var all: Array[Person] = []
		for i in (row[0] as Array).size():
			var p := Person.new()
			add_child(p)
			p.dress(Outfit.look(i + 11, Outfit.dressed(i + 11)))
			p.brolly = i if float(row[2]) > 0.0 else -1
			all.append(p)
		Person.rain = float(row[2])
		var speed := float(row[1])
		cam.position = Vector3(0, 1.5, -6.2)
		cam.look_at(Vector3(0, 1.15, 0))
		for f in 240:
			for i in all.size():
				var g: Array = row[0][i]
				all[i].pose(1.0 / 60.0, {"at": Vector3((i - 3) * 1.0, 0, 0), "yaw": 0.35, "look_yaw": 0.35, "pitch": 0.0, "vel": Basis(Vector3.UP, 0.35) * Vector3(0, 0, -speed), "mode": 0, "stance": 0, "aiming": false, "high": false,
					"stun": false, "gesture": g[0], "way": float(g[1]) / 255.0, "lean": false})
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % shot)
		print(shot)
		for p in all:
			p.queue_free()
	get_tree().quit()
