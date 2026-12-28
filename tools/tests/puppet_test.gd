extends "res://tools/tests/test_base.gd"
## 200 people from 4 to 380 m: who is drawn how, what a frame of it costs, and that nobody jumps where one way of drawing
## takes over from the next. With a window and `-- shots` it also compares the pictures on both sides of the border and
## saves build/shots/crowd_*.png.

const Person := preload("res://src/view/person.gd")
const Crowd := preload("res://src/view/crowd.gd")
const Mesh_ := preload("res://src/view/person_mesh.gd")
const Body := preload("res://src/actors/body.gd")
const DT := 1.0 / 60.0

var crowd := Crowd.new()
var cam := Camera3D.new()


func _ready() -> void:
	var ground := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	ground.add_child(c)
	add_child(ground)
	add_child(crowd)
	add_child(cam)
	cam.position = Vector3(0, 1.7, 0)
	cam.fov = 70.0
	_run.call_deferred()


static func _look(at: Vector3, yaw: float, speed: float, more: Dictionary = {}) -> Dictionary:
	var l := {"at": at, "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": Basis(Vector3.UP, yaw) * Vector3(0, 0, -speed), "mode": 0, "stance": 0, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": 0.0}
	l.merge(more, true)
	return l


static func _wear(id: int) -> Dictionary:
	var o := Person.outfit(id)
	o.tall = 0.93 + 0.14 * fposmod(id * 0.618, 1.0)
	return o


func _run() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	# 60 on screen near and middle, 140 far.
	var spots: Array = []
	for i in 200:
		var away := 4.0 + i * 1.25 if i < 60 else 84.0 + (i - 60) * 2.1
		var a := (fposmod(i * 0.618, 1.0) - 0.5) * 1.1
		spots.append([Vector3(sin(a) * away, 0, -cos(a) * away), fposmod(i * 0.77, 1.0) * TAU, [0.0, 1.4, 0.0, 1.4, 4.0][i % 5]])
	var costs := PackedFloat32Array()
	var bare := 0
	for f in 240:
		var t0 := Time.get_ticks_usec()
		crowd.begin(DT, cam)
		for i in 200:
			crowd.show_one(i, _look(spots[i][0], spots[i][1], spots[i][2]), _wear)
		crowd.finish()
		if f >= 60:
			costs.append((Time.get_ticks_usec() - t0) / 1000.0)
			for p: Person in crowd.near.values():
				if not p.face.visible:
					bare += 1
		await get_tree().process_frame
	var sum := 0.0
	for c: float in costs:
		sum += c
	note("%d people as persons (%d in full), %d far: %.2f ms a frame, p95 %.2f" % [crowd.near.size(), crowd.full, crowd.far, sum / costs.size(), p95(costs)])
	check(crowd.near.size() + crowd.far == 200, "everyone is drawn")
	check(crowd.near.size() >= 60 and crowd.near.size() <= 64, "those within 80 m are persons (%d)" % crowd.near.size())
	check(sum / costs.size() < 4.0, "200 people cost %.2f ms" % (sum / costs.size()))
	check(bare == 0, "every head near enough to have a face has the mosaic")
	for only: Array in [[0, 60, 2.6, "the 60 on screen"], [60, 200, 1.2, "the 140 far off"]]:
		var t0 := Time.get_ticks_usec()
		for f in 60:
			crowd.begin(DT, cam)
			for i in range(only[0], only[1]):
				crowd.show_one(i, _look(spots[i][0], spots[i][1], spots[i][2]), _wear)
			crowd.finish()
		var ms := (Time.get_ticks_usec() - t0) / 60000.0
		note("%s: %.2f ms" % [only[3], ms])
		check(ms < float(only[2]), "%s cost %.2f ms" % [only[3], ms])
	for i in 60:
		crowd.begin(DT, cam)
		crowd.show_one(0, _look(spots[0][0], 0.0, 0.0), _wear)
		crowd.finish()
	(crowd.near[0] as Person).cover_face(3)
	check(not (crowd.near[0] as Person).face.visible, "a ski mask leaves nothing to blur")
	for n: String in Mesh_.NAMES:
		check(not n.contains("eye") and not n.contains("jaw") and not n.contains("face"), "no face bones (%s)" % n)
	await _borders()
	await _zooms()
	if OS.get_cmdline_user_args().has("shots"):
		await _pictures(spots)
	done("PUPPET")


## Where the bones of someone walking across 80 m are, drawn one way and then the other.
func _borders() -> void:
	await _sewn(900)
	await _sewn(901)
	var worst := 0.0
	for speed: float in [0.0, 0.8, 1.5, 3.6, 6.6]:
		var p := Person.new()
		add_child(p)
		p.dress(Person.outfit(3))
		for i in 97:
			p.pose(DT, _look(Vector3.ZERO, 0.0, speed))
		var row := int(Crowd._row[Crowd.clip_of(_look(Vector3.ZERO, 0, speed), speed, true)]) + int(p.phase() * Crowd.FRAMES) % Crowd.FRAMES
		var img := Crowd._bones.get_image()
		for b in Mesh_.B.size():
			var rest: Vector3 = Mesh_.REST[b]
			var v := Vector3.ZERO
			for k in 3:
				var c := img.get_pixel(b * 3 + k, row)
				v[k] = c.r * rest.x + c.g * rest.y + c.b * rest.z + c.a
			var d := v.distance_to(p.bone(b) * rest)
			if d > worst:
				worst = d
		p.queue_free()
	note("largest step of a bone at 80 m: %.0f mm, %.1f px at 720p" % [worst * 1000.0, worst / (2.0 * 80.0 * 0.7) * 720.0])
	check(worst < 0.22, "no pop at 80 m (%.2f m)" % worst)
	# Both ways over both borders: the phase goes along, and nobody flips back and forth on the line.
	var turns := 0
	var was := false
	for i in 200:
		crowd.begin(DT, cam)
		crowd.show_one(900, _look(Vector3(0, 0, -80.0 + sin(i * 0.7) * 0.8), 0.0, 1.4), _wear)
		crowd.finish()
		if crowd.near.has(900) != was:
			was = crowd.near.has(900)
			turns += 1
	check(turns <= 1, "stays one or the other on the line (%d changes)" % turns)
	crowd.begin(DT, cam)
	crowd.show_one(900, _look(Vector3(0, 0, -100), 0.0, 1.4), _wear)
	var ph := float(crowd.everyone[900].phase)
	crowd.finish()
	crowd.begin(DT, cam)
	crowd.show_one(900, _look(Vector3(0, 0, -60), 0.0, 1.4), _wear)
	crowd.finish()
	var step := absf(wrapf((crowd.near[900] as Person).phase() - ph, -0.5, 0.5))
	check(step < 0.05, "keeps its step when it comes near (%.3f of a turn)" % step)
	# Someone lying far off lies the same way near.
	for z: float in [-100.0, -60.0]:
		crowd.begin(DT, cam)
		crowd.show_one(901, _look(Vector3(0, 0, z), 0.0, 0.0, {"mode": Body.Mode.DOWN}), _wear)
		crowd.finish()
	var lies: Person = crowd.near[901]
	check(lies.doll != null and lies.doll.on_back() and lies.doll.p[2].y < 0.5, "whoever lies there lies there up close")


## Their clothes are made on another thread: until then they are seen as one far off.
func _sewn(id: int) -> void:
	while not Person.ready_for(_wear(id)):
		await get_tree().process_frame


func _zooms() -> void:
	cam.fov = 8.0
	crowd.begin(DT, cam)
	crowd.show_one(950, _look(Vector3(0, 0, -250), 0.0, 0.0), _wear)
	crowd.finish()
	await _sewn(950)
	crowd.begin(DT, cam)
	crowd.show_one(950, _look(Vector3(0, 0, -250), 0.0, 0.0), _wear)
	crowd.finish()
	check(crowd.near.has(950), "through a scope someone 250 m off is a person")
	cam.fov = 70.0


func _pictures(spots: Array) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	add_child(preload("res://src/view/sky.gd").new(false))
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	(m.mesh as PlaneMesh).size = Vector2(900, 900)
	var s := StandardMaterial3D.new()
	s.albedo_color = Color(0.3, 0.3, 0.3)
	m.material_override = s
	add_child(m)
	cam.position = Vector3(0, 9, 6)
	cam.look_at(Vector3(0, 0, -40))
	for f in 60:
		crowd.begin(DT, cam)
		for i in 200:
			crowd.show_one(i, _look(spots[i][0], spots[i][1], spots[i][2]), _wear)
		crowd.finish()
		await get_tree().process_frame
	await _shot("crowd_all")
	# The same ten people as persons and as a crowd, magnified.
	cam.position = Vector3(0, 1.7, 0)
	cam.rotation = Vector3.ZERO
	for way: String in ["person", "far"]:
		crowd.begin(DT, cam)
		crowd.finish()
		for f in 40:
			cam.fov = 70.0
			crowd.begin(DT, cam)
			for i in 10:
				var at := Vector3(i * 1.2 - 5.4, 0, -78.0 if way == "person" else -84.0)
				crowd.show_one(2000 + i, _look(at, 1.0 + i, [0.0, 1.5, 0.0, 3.6, 0.0][i % 5], {"mode": Body.Mode.REST} if i == 4 else ({"stance": 1} if i == 7 else {})), _wear)
			crowd.finish()
			cam.fov = 8.0
			await get_tree().process_frame
		await _shot("crowd_" + way)


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
