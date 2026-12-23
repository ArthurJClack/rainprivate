extends Node3D
## On foot in a baked map: the world, everyone in it, a camera and the HUD. The rules are in src/actors/.
## Keys: data/controls.json. Esc goes back to the menu.

const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const SkyView := preload("res://src/view/sky.gd")
const Spots := preload("res://src/actors/spots.gd")
const Players := preload("res://src/actors/players.gd")
const People := preload("res://src/view/people.gd")
const Controls := preload("res://src/view/controls.gd")
const Eyes := preload("res://src/view/eyes.gd")
const Hud := preload("res://src/ui/foot_hud.gd")
const Combat := preload("res://src/combat/combat.gd")
const Arms := preload("res://src/combat/arms.gd")
const Body := preload("res://src/actors/body.gd")
const GunView := preload("res://src/view/gun_view.gd")
const GunHud := preload("res://src/ui/gun_hud.gd")
const Assist := preload("res://src/view/assist.gd")
const FAR := 600.0                 # m the crosshair reaches
const SCOPED := 0.5                # a gun that narrows the view more than this has a scope

var world: Origin
var sky: SkyView
var players: Players
var people: People
var controls := Controls.new()
var cam := Eyes.new()
var hud := Hud.new()
var combat: Combat
var guns: GunView
var gun_hud := GunHud.new()
var assist := Assist.new()
var _use_key := ""
var _had: Array = []               # what was carried last frame, to draw what is new
var _sure: Dictionary = {}         # person -> time our own guess already marked a hit
var _on := false                   # someone is under the crosshair


func _ready() -> void:
	Controls.prepare()
	_use_key = Controls.key_of("use")
	sky = SkyView.new()
	add_child(sky)
	world = Origin.new()
	add_child(world)
	world.add_child(cam)
	cam.make_current()
	var source := Baked.new(Baker.dir_of(Game.map))
	Streamer.start(world, source)
	players = Players.new()
	players.setup(world, Spots.load_map(Baker.dir_of(Game.map)), source)
	players.read_input = controls.command
	if not Net.is_host():
		# Next to the host, wherever they are.
		players.spawns = [{"x": float(Net.info.x), "y": float(Net.info.y), "z": float(Net.info.z), "yaw": 0.0}]
	add_child(players)
	controls.yaw = players.mine().yaw
	combat = Combat.new()
	combat.setup(world, players, Game.map)
	add_child(combat)
	people = People.new()
	people.world = world
	people.players = players
	world.add_child(people)
	guns = GunView.new()
	guns.world = world
	guns.combat = combat
	guns.people = people
	world.add_child(guns)
	controls.barrel = func() -> Vector3: return players.mine().barrel()
	players.fired.connect(_fired)
	combat.hit.connect(_hit)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(gun_hud)
	layer.add_child(hud)
	_tell_where(0.016)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if Streamer.stats.swaps > 0:
		Textures.full()
	Textures.poll()
	var me := players.mine()
	if me == null:
		return
	controls.use_loads = me.prompt() == ""
	controls.update(delta)
	_choose(me)
	if Controls.hit("night"):
		sky.set_night(not sky.night)
	var gun := me.arms.row()
	var down := me.mode == Body.Mode.DOWN
	var scope := me.arms.armed() and float(gun.zoom) < SCOPED and me.arms.ads > 0.0
	var first := (controls.first_person or scope) and not down
	var scoped := scope and me.arms.ads > 0.75
	cam.zoom = float(gun.zoom)
	cam.ads = me.arms.ads
	people.first = {"first": first, "scoped": scoped}
	if first:
		people.first.eye = cam.height()
	people.update(delta)
	var own := people.own()
	cam.shoulder = controls.shoulder
	cam.follow(delta, me, own.position, controls.yaw, controls.pitch, first)
	own.show_head(cam.blend < 0.6)
	sky.follow(cam.position)
	_look(me)
	guns.update(delta)
	var p := me.at()
	hud.tell(_use_key, me.prompt(), me.stamina, me.breath, not me.arms.armed() and (me.aiming or first), Streamer.state_of(Streamer.Cells.at(p.x, p.z)) != Streamer.State.FULL)
	_tell_guns(delta, me, scoped, me.health <= 0.0)
	_tell_where(delta)


# ------------------------------------------------------------------------------------------------------------- guns
## Which gun is wanted: keys, the mouse wheel, the wheel on screen, or whatever was just picked up.
func _choose(me: Body) -> void:
	var a := me.arms
	var have: Array = []
	for i in Arms.SLOTS:
		have.append(String((a.carried[i] as Dictionary).get("gun", "")))
	if _had.size() == have.size():
		for i in Arms.SLOTS:
			if have[i] != _had[i] and have[i] != "":
				controls.slot = i
		if a.cur == 0 and controls.slot != 0 and have[controls.slot] == "":
			controls.slot = 0          # dropped or lost
	_had = have
	for i in range(1, Arms.SLOTS):
		if Controls.hit("slot_%d" % i) and have[i] != "":
			controls.slot = i
	if Controls.hit("holster"):
		controls.slot = 0
	var by := int(Controls.hit("next")) - int(Controls.hit("last"))
	if by != 0:
		for n in Arms.SLOTS:
			controls.slot = posmod(controls.slot + by, Arms.SLOTS)
			if have[controls.slot] != "" or controls.slot == 0:
				break
	if Input.is_action_just_released(&"p_wheel"):
		var pick := controls.wheel_slot(Arms.SLOTS)
		if pick >= 0:
			var slot: int = GunHud.WHEEL[pick]
			if slot == 0 or have[slot] != "":
				controls.slot = slot
	if Controls.hit("wheel"):
		controls.wheel_at = Vector2.ZERO


## What the crosshair is on, past our own head, and help for a thumbstick.
func _look(me: Body) -> void:
	var dir := -cam.basis.z
	var barrel := me.barrel()
	var eye := world.from_world(barrel.x, barrel.y, barrel.z)
	var from := cam.position + dir * maxf((eye - cam.position).dot(dir), 0.05)
	var w := world.to_world(from)
	var a := Vector3(w[0], w[1], w[2])
	var to := a + dir * FAR
	var wall := combat._wall(a, to)
	if not wall.is_empty():
		to = wall.at
	var tick := players.view_tick()
	var me_id := Players.id_of(Net.my_peer())
	var t := combat.targets.trace(a, to, tick, {me_id: true})
	_on = not t.is_empty() and not combat.is_down(int(t.id))
	controls.target = t.at if not t.is_empty() else to
	controls.help = Vector3.ZERO
	if me.arms.armed() and Input.get_connected_joypads().size() > 0:
		var near: Dictionary = {}
		for id: int in combat.targets.ids():
			if id != me_id and not combat.is_down(id):
				var c: Vector3 = (combat.targets.when(id, tick)[0] as Vector3) + Vector3.UP * 1.25
				if c.distance_to(barrel) < Assist.REACH and combat._wall(barrel, c).is_empty():
					near[id] = world.from_world(c.x, c.y, c.z)
		controls.help = assist.update(get_process_delta_time(), cam.position, controls.yaw, controls.pitch, near, float(Settings.value("aim/slowdown")), float(Settings.value("aim/magnetism")))


func _fired(peer: int, s: Arms.Shot, _seen: float) -> void:
	if peer == Net.my_peer():
		controls.kick(s.kick)
		cam.shake = minf(cam.shake + s.kick.y * 0.35, 1.6)


## Our own hits mark at once, on our own word; the host's answer only adds what we couldn't know.
func _hit(id: int, zone: int, at: Vector3, by: int, _took: float, health: float, sure: bool) -> void:
	var me_id := Players.id_of(Net.my_peer())
	var now := Time.get_ticks_msec()
	var head := zone == Combat.Targets.Zone.HEAD
	if by == me_id and id != me_id:
		if not sure:
			_sure[id] = now
		if health == 0.0 or not sure or now - int(_sure.get(id, -10000)) > 600:
			gun_hud.mark(health == 0.0, head)
			guns.sound.tick("mark_down" if health == 0.0 else "mark", -8.0, 1.25 if head else 1.0)
	elif id == me_id and sure and by != me_id and people.shown.has(by):
		var d: Vector3 = (people.shown[by] as Node3D).position - people.own().position
		gun_hud.hurt_from(atan2(-d.x, -d.z))
		cam.shake = minf(cam.shake + 0.8, 1.6)


func _tell_guns(delta: float, me: Body, scoped: bool, down: bool) -> void:
	var a := me.arms
	var mine: Dictionary = a.carried[a.cur]
	var g := a.row()
	if a.dry:
		guns.sound.tick("dry", -6.0)
		a.dry = false
	var speed := Vector2(me.velocity.x, me.velocity.z).length()
	var cone := tan(deg_to_rad(a.cone(speed, me.stance, me.mode == Body.Mode.AIR))) / tan(deg_to_rad(cam.fov * 0.5)) * 360.0
	gun_hud.tell(delta, {"gun": a.gun(), "mag": mine.get("mag", 0), "spare": mine.get("spare", 0), "loading": snappedf(1.0 - a.loading / float(g.get("reload", 1.0)), 0.02) if a.loading > 0.0 else -1.0,
		"cone": snappedf(cone, 0.5), "aiming": me.aiming, "scoped": scoped, "health": roundf(me.health), "down": down, "on": _on, "wheel": controls.wheel, "pick": controls.wheel_slot(Arms.SLOTS) if controls.wheel else -1,
		"carried": a.carried.duplicate(true) if controls.wheel else [], "cur": a.cur, "yaw": snappedf(controls.yaw, 0.02)})
	var p := me.barrel()
	combat.ear = p


func _tell_where(_delta: float) -> void:
	var me := players.mine()
	var p := me.at()
	Streamer.set_viewer(Net.my_peer(), p.x, p.z, me.velocity.x, me.velocity.z)
	Net.set_view(p.x, p.y, p.z)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		controls.mouse((e as InputEventMouseMotion).relative, cam.fov / Eyes.FOV)
	elif e.is_action_pressed(&"ui_cancel"):
		Game.to_menu()
