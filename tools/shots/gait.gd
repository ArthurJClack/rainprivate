extends Node3D
## How someone moves, on an empty floor, as one sheet: build/shots/gait_<name>.png. Quick, even without a graphics card.
##   godot --path . --fixed-fps 30 res://tools/shots/gait.tscn -- [name ...]

const Person := preload("res://src/view/person.gd")
const SIZE := Vector2i(230, 330)
const COLS := 10
## name -> [[s, speed, way it goes (rad against the first), way it faces at the end of it, mode], ...]
const WAYS := {
	"turn": [[0.3, 0.0, 0.0, 0.0], [0.8, 0.0, 0.0, 1.6], [0.5, 0.0, 0.0, 1.6], [0.3, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]],
	"start": [[0.3, 0.0, 0.0, 0.0], [0.8, 1.7, 0.0, 0.0], [0.8, 4.3, 0.0, 0.0], [0.6, 6.9, 0.0, 0.0], [0.8, 0.0, 0.0, 0.0]],
	"corner": [[0.6, 4.3, 0.0, 0.0], [0.5, 4.3, 1.5, 1.5], [0.6, 4.3, 1.5, 1.5], [0.5, 4.3, -1.5, -1.5], [0.4, 4.3, -1.5, -1.5]],
	"land": [[0.2, 0.0, 0.0, 0.0], [0.7, 0.0, 0.0, 0.0, 1], [1.0, 0.0, 0.0, 0.0]],
	"punch": [[1.6, 0.0, 0.0, 0.0, 9]],
	"film": [[1.34, 0.0, 0.0, 0.0, 10]],        # ten people with their phones up
	"idle": [[12.0, 0.0, 0.0, 0.0]]}


func _ready() -> void:
	get_window().content_scale_size = SIZE * 2
	get_window().size = SIZE * 2
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.9, 0.7, 0)
	light.shadow_enabled = true
	add_child(light)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.55, 0.6, 0.65)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	add_child(e)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	floor_.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial; varying vec3 w; void vertex(){w=VERTEX;} void fragment(){vec2 g=abs(fract(w.xz*2.0)-0.5); ALBEDO=vec3(max(g.x,g.y)>0.48?0.18:0.36);}"
	floor_.material_override = m
	add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 32.0
	add_child(cam)
	var want := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	for name_: String in WAYS:
		if not want.is_empty() and not want.has(name_):
			continue
		var p := Person.new()
		add_child(p)
		p.dress(Person.outfit(7))
		var at := Vector3.ZERO
		var yaw := 0.0
		var vel := Vector3.ZERO
		var up := 0.0
		var shots: Array[Image] = []
		var n := 0
		var every := 15 if name_ == "idle" else 2
		for i in 40:
			p.pose(1.0 / 30.0, _look(at, yaw, vel, 0))
		for a: Array in WAYS[name_]:
			var from := yaw
			var steps := int(float(a[0]) * 30.0)
			for i in steps:
				yaw = lerp_angle(yaw, float(a[3]), 0.35) if float(a[1]) > 0.0 else lerp_angle(from, float(a[3]), float(i + 1) / steps)
				vel = vel.move_toward(Basis(Vector3.UP, float(a[2])) * Vector3.FORWARD * float(a[1]), 1.6)
				var mode := int(a[4]) if a.size() > 4 else 0
				up = 5.0 - 15.0 * (float(i) / 30.0) if mode == 1 else 0.0
				at += (vel + Vector3.UP * up) / 30.0
				at.y = maxf(at.y, 0.0)
				if mode == 9 and i % 12 == 0 and i < 36:
					p.swing()
				if mode == 10 and i % 2 == 0:
					p.dress(Person.outfit(i * 5 + 3))
				var look := _look(at, yaw, vel + Vector3.UP * up, mode if mode < 9 else 0)
				if mode == 10:
					look.gesture = Person.MORE
					look.way = 1.0 / 255.0
				p.pose(1.0 / 30.0, look)
				n += 1
				if n % every != 0:
					continue
				cam.position = at * Vector3(1, 0, 1) + Vector3(2.9, 1.5, -2.6)
				cam.look_at(at * Vector3(1, 0, 1) + Vector3.UP * 0.9)
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
				shots.append(img)
		var sheet := Image.create(SIZE.x * COLS, SIZE.y * ceili(float(shots.size()) / COLS), false, shots[0].get_format())
		for i in shots.size():
			sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, SIZE), Vector2i(i % COLS, i / COLS) * SIZE)
		sheet.save_png("res://build/shots/gait_%s.png" % name_)
		p.queue_free()
	get_tree().quit()


func _look(at: Vector3, yaw: float, vel: Vector3, mode: int) -> Dictionary:
	return {"at": at, "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": vel, "mode": mode, "stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0}
