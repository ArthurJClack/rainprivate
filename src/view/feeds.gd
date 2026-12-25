extends Node
## The small live pictures: every camera that has us, and one of the crew's body cams if they let us (Ridealong on the phone).
## They are real cameras in the same world, 176 x 132, 12 pictures a second and never two in one frame. Which ones there are is
## worked out here, src/ui/cam_hud.gd puts them on the screen. The look of the picture and the way a cam on a body shakes come
## from FOR/AGAINST's helmet cams.
##
##   city, shop, wall   a dome turns and zooms after us, one on a wall only nods; what they feed is src/police/cameras.gd
##   reader             a still, held for a moment, of what it made of the plate
##   air                the helicopter, while its light is on us
##   phone              somebody who films us
##   mate               a body cam. Drawn here when they are near, stills over the line when they aren't
##
## Nothing in here is known to the rules, and there is nothing of it without a screen.

const Lamplight := preload("res://src/view/lamplight.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Police := preload("res://src/police/police.gd")
const Origin := preload("res://src/world/origin.gd")
const People := preload("res://src/view/people.gd")
const Person := preload("res://src/view/person.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Ride := preload("res://src/phone/apps/ridealong/app.gd")
const Residents := preload("res://src/pop/residents.gd")
const Cost := preload("res://src/core/cost.gd")
const RES := Vector2i(176, 132)
const BIG := Vector2i(640, 480)
const FPS := 12.0
const MATE := 0                    # the slot of the body cam, the others are for what sees us
const EYES := 2
const REAL := 1 << 17              # visual layers: our own body, while it has no head in first person,
const DOUBLE := 1 << 18            #   and the one with a head that the cameras get instead
const FAR := 160.0
const STAYS := 0.7                 # s a picture stays after the camera has lost us
const STILL := 2.6                 # s a reader's picture stays
const FILMS := 38.0                # m
const LIT := 13.0                  # m from us at which the helicopter looks at us
const SHUTTER := 1.0 / 50.0        # s: the smear
const READOUT := 1.0 / 35.0        # s from the top row to the bottom one
const NOD := 0.45                  # rad a camera on a wall turns after somebody

class Slot:
	var kind := ""                 # "" = free
	var key := ""
	var shown := 0.0               # 0 .. 1
	var gone := 0.0                # s since it was wanted last
	var dead := false              # the camera was broken while we were in it
	var noise := 0.0
	var due := 0.0                 # s until the next picture
	var got := 0                   # how many it has had
	var held := false              # a still: no more of them
	var spot := Rect2()            # where we are in it, 0 .. 1; no size: nowhere
	var hidden := false            # nothing of our face to be seen
	var sends := false             # it is with the police already
	var note := 0                  # a reader's Read
	var vp: SubViewport
	var cam: Camera3D
	var mat := ShaderMaterial.new()
	var avg: SubViewport           # 1 px, never cleared: the auto exposure
	var ease := ShaderMaterial.new()
	var tex: Texture2D = null      # what to show: its own picture, or one that came over the line
	var dir := Vector3.ZERO        # where it looks, moves after whoever it follows
	var fov := 40.0
	var last := Vector3.ZERO       # the way it looked in the picture before
	var since := 0.0               # s since that
	var jolt := Vector3.ZERO
	var jv := Vector3.ZERO
	var t := 0.0
	var mono := 0.0

var world: Origin
var cameras: Cameras
var police: Police
var people: People
var players: Players
var cars: Cars
var ride: Ride = null              # the app
var night := false
var wet := 0.0                     # rain, 0 .. 1
var on := true
var big := false                   # the body cam over half the screen
var slots: Array[Slot] = []
var made := 0                      # pictures so far, for the test
var _wire: Slot = null             # our own cam, for somebody far off
var _wired := 0
var _double: Node3D = null
var _double_of: Mesh = null
var _stills := -1
var _came: ImageTexture = null
var _read := ""                    # the last reader and what it made of us,
var _read_had := false             #   and that there was a picture of it
var _busy: Array = []
var _time := 0.0


func _ready() -> void:
	for i in 1 + EYES:
		slots.append(_new(RES))


## Not a camera we look through ourselves: that one keeps the body without a head.
static func keep_out(cam: Camera3D) -> void:
	cam.cull_mask &= ~DOUBLE


func _new(size: Vector2i) -> Slot:
	var s := Slot.new()
	s.vp = SubViewport.new()
	s.vp.size = size
	s.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s.vp.positional_shadow_atlas_size = 0
	s.vp.gui_disable_input = true
	add_child(s.vp)
	s.cam = Camera3D.new()
	s.cam.near = 0.07
	s.cam.far = FAR
	s.cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.vp.add_child(s.cam)
	s.avg = SubViewport.new()
	s.avg.size = Vector2i(2, 2)
	s.avg.disable_3d = true
	s.avg.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	s.avg.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(s.avg)
	s.ease.shader = preload("res://src/render/feed_adapt.gdshader")
	s.ease.set_shader_parameter("src", s.vp.get_texture())
	var r := ColorRect.new()
	r.material = s.ease
	r.size = Vector2(2, 2)
	s.avg.add_child(r)
	s.mat.shader = preload("res://src/render/feed.gdshader")
	s.mat.set_shader_parameter("adapt_tex", s.avg.get_texture())
	s.tex = s.vp.get_texture()
	return s


# ------------------------------------------------------------------------------------------------------- who looks at us
## [[key, kind, first of all, whatever it is]], the most telling first.
func _wanted(me: Body) -> Array:
	var out: Array = []
	if cameras == null or me.health <= 0.0:
		return out
	var by := cameras.read_by
	if "%d %d" % [by, cameras.read] != _read:
		_read = "%d %d" % [by, cameras.read]
		_read_had = false
	if by >= 0 and cameras.read != Cameras.Read.NONE:
		out.append(["c%d" % by, "reader", cameras.list[by]])
	if police.pursuit != null:
		var air: Dictionary = police.pursuit.air
		if not air.is_empty() and Clock.tick_count - int(air.fresh) < 90 and (air.look as Vector3).distance_to(me.at()) < LIT:
			out.append(["air", "air", air])
	for n in cameras.on_me:
		var c := cameras.list[n]
		if c.kind != Cameras.K.READER:
			out.append(["c%d" % n, "shop" if c.kind == Cameras.K.SHOP else ("wall" if c.wall else "city"), c])
	if Clock.tick_count % 8 == 0 or _busy.is_empty():
		_busy = _films(me)
	out.append_array(_busy)
	return out


## People with their phone up, turned to us.
func _films(me: Body) -> Array:
	var best := 0
	var least := FILMS
	for id: int in people.shown:
		if not Players.is_city(id) or not Game.people.has(id):
			continue
		var x := Game.people.extra(id)
		if x.size() != Players.LOOKS or (x[5] & 15 | x[6] << 4) != Residents.FILM:
			continue
		var to := me.at() - _at(id)
		var d := to.length() * (0.6 if slots.any(func(s: Slot) -> bool: return s.key == "p%d" % id) else 1.0)
		if d < least and absf(angle_difference(x[0] / 256.0 * TAU, atan2(-to.x, -to.z))) < 0.7:
			least = d
			best = id
	var out: Array = []
	if best != 0:
		out.append(["p%d" % best, "phone", best])
	return out


func _at(id: int) -> Vector3:
	var p := Game.people.position(id, players.view_tick())
	return Vector3(p[0], p[1], p[2])


# ---------------------------------------------------------------------------------------------------------- every frame
## After everything else has its place. eye: our camera, for how far off somebody is.
func update(delta: float, me: Body, eye: Vector3) -> void:
	var t0 := Cost.begin()
	_time += delta
	var live := on and bool(Settings.value("hud/cams"))
	var want := _wanted(me) if live else []
	# Each stays where it is as long as it has us, so the eye finds it again.
	var kept := {}
	for i in range(1, slots.size()):
		var s := slots[i]
		s.gone += delta
		for w: Array in want:
			if s.key == w[0] and s.kind == w[1] and not s.dead:
				kept[w[0]] = true
				s.gone = 0.0
				if w[1] == "reader":
					_reader(s, cameras.read)
		if s.kind == "reader" and s.held and s.got > 1:
			s.gone = 0.0 if s.since < STILL else s.gone
	for w: Array in want:
		if kept.has(w[0]) or w[1] == "reader" and _read_had:
			continue
		var free: Slot = null
		for i in range(1, slots.size()):
			if slots[i].kind == "":
				free = slots[i]
				break
		if free == null and w[1] == "reader":          # it only takes a moment, the other one can wait
			free = slots[-1]
		if free != null:
			_open(free, w)
			if w[1] == "reader":
				_read_had = true
				_reader(free, cameras.read)
	_mate(delta, eye)
	var next: Slot = null
	for s in slots:
		if s.kind == "":
			continue
		_run(s, delta, me)
		if s.kind != "" and not s.held and s.due <= 0.0 and (next == null or s.due < next.due):
			next = s
	if ride != null and ride.wanted:
		_send(delta, me)
	elif _wire != null:
		_wired = 0
	_stand_in(live or _wire != null)
	if next != null:
		_picture(next, me)
	Cost.end(&"feeds", t0)


func _open(s: Slot, w: Array) -> void:
	s.kind = w[1]
	s.key = w[0]
	s.shown = 0.0
	s.gone = 0.0
	s.due = 0.0
	s.got = 0
	s.held = false
	s.dead = false
	s.noise = 0.0
	s.note = 0
	s.since = 0.0
	s.last = Vector3.ZERO
	s.dir = Vector3.ZERO
	s.spot = Rect2()
	s.jolt = Vector3.ZERO
	s.jv = Vector3.ZERO
	s.sends = s.kind in ["city", "wall", "reader", "air"] or s.kind == "shop" and (w[2] as Cameras.Cam).cloud
	s.tex = s.vp.get_texture()


## It made something of us. A better look than before counts.
func _reader(s: Slot, what: int) -> void:
	if what != s.note:
		s.note = what
		if s.got > 1:
			s.held = false
			s.got = 0
			s.due = 0.0


func _close(s: Slot) -> void:
	s.kind = ""
	s.key = ""
	s.shown = 0.0
	s.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s.avg.render_target_update_mode = SubViewport.UPDATE_DISABLED


func cam_of(s: Slot) -> Cameras.Cam:
	return cameras.list[int(s.key.substr(1))] if s.key.begins_with("c") else null


## Coming, staying, going, and what the lens does in between.
func _run(s: Slot, delta: float, me: Body) -> void:
	s.due -= delta
	s.since += delta
	s.t += delta
	var c := cam_of(s)
	if c != null and c.state != Cameras.St.ON and not s.dead and (s.gone < STAYS or s.kind == "reader"):
		s.dead = true                  # the last thing it sends is snow
		s.gone = 0.0
	if s.dead:
		s.held = true
		s.gone += delta
		s.noise = 1.0
	var stays := 0.75 if s.dead else (0.0 if s.held and s.kind == "reader" else STAYS)
	var there := s.got > 1 and s.gone < stays + (0.001 if s.kind == "reader" else 0.0)
	s.shown = move_toward(s.shown, 1.0 if there else 0.0, delta * (7.0 if there else 4.0))
	if s.shown <= 0.0 and s.gone > stays + 0.02 and s.key != "mate":
		_close(s)
		return
	var dt := minf(delta, 1.0 / 30.0)
	s.jv += (-s.jolt * 280.0 - s.jv * 19.0) * dt
	s.jolt = (s.jolt + s.jv * dt).clamp(Vector3(-0.25, -0.25, -0.3), Vector3(0.25, 0.25, 0.3))
	s.hidden = People.Masks.cover(Players.id_of(Net.my_peer())) >= People.Masks.HIDDEN
	var m := s.mat
	m.set_shader_parameter("t", _time)
	m.set_shader_parameter("shown", s.shown)
	m.set_shader_parameter("glitch", 1.0 if s.dead else clampf(1.0 - s.t * 4.0, 0.0, 1.0) * float(s.got < 3))
	m.set_shader_parameter("grain", 90.0 if s.dead else 1.0)
	m.set_shader_parameter("fade", 0.75 if s.dead else 1.0)


# ------------------------------------------------------------------------------------------------------------ a picture
## Where it is and what it looks at, then one frame of it.
func _picture(s: Slot, me: Body) -> void:
	s.due = 1.0 / FPS if not big or s != slots[MATE] else 1.0 / 24.0
	var aim := _middle(me)
	var barrel := 0.12
	match s.kind:
		"mate":
			var p: Person = people.shown.get(Players.id_of(ride.watching))
			if p == null:
				return
			_body_cam(s, p, Players.id_of(ride.watching))
			barrel = 0.26
		"air":
			var x: Dictionary = police.pursuit.air
			if x.is_empty():
				return
			var from := world.from_world(x.at.x, x.at.y - 2.2, x.at.z)
			_toward(s, from, aim, 5.5, 5.0, 40.0, 5.0)
		"phone":
			var p: Person = people.shown.get(int(s.key.substr(1)))
			if p == null:
				return
			var from := p.position + Vector3.UP * 1.5 * p.tall
			from += ((aim - from) * Vector3(1, 0, 1)).normalized() * 0.42
			_toward(s, from, aim + Vector3(sin(_time * 1.9), sin(_time * 2.7) * 0.6, cos(_time * 1.3)) * 0.12, 4.2, 26.0, 62.0, 6.0)
		_:
			var c := cam_of(s)
			var from := world.from_world(c.at.x, c.at.y, c.at.z)
			if s.kind == "city":
				_toward(s, from + Vector3.DOWN * 0.12, aim, 4.6 if me.mode != Body.Mode.RIDE else 7.5, 9.0, 58.0, 2.6)
			elif s.kind == "reader":
				_toward(s, from + (aim - from).normalized() * 0.25, aim, 5.2, 8.0, 40.0, 99.0)
				barrel = 0.05
			else:
				var way := (aim - from).normalized()
				var yaw := c.yaw + clampf(angle_difference(c.yaw, atan2(-way.x, -way.z)), -NOD, NOD)
				var pitch := clampf(asin(clampf(way.y, -1.0, 1.0)), -0.8, -0.12)
				_toward(s, from, from + Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, -5), 0.0, 62.0, 62.0, 2.0)
	# On our side of the glass: how far it turned since the last one.
	var b := s.cam.global_basis
	var fwd := -b.z
	var turn := Vector2.ZERO
	if s.last != Vector3.ZERO and s.since > 0.0 and s.since < 0.5:
		var d := fwd - s.last
		turn = Vector2(d.dot(b.x), d.dot(b.y)) / s.since
	s.last = fwd
	var res := Vector2(s.vp.size)
	var per := res.y * 0.5 / tan(deg_to_rad(s.cam.fov) * 0.5)
	var dark := night and s.kind != "phone"
	s.mono = move_toward(s.mono, 1.0 if dark else 0.0, 1.0)
	var smear := (turn * SHUTTER * (2.0 if dark else 1.0) * per).limit_length(res.y * 0.05)
	if s.kind == "reader" and s.note == Cameras.Read.FAST:       # its shutter was too slow
		smear = Vector2(res.x * 0.13, 0.0)
	var m := s.mat
	m.set_shader_parameter("res", res)
	m.set_shader_parameter("barrel", barrel)
	m.set_shader_parameter("chroma", 1.2)
	m.set_shader_parameter("blur", Vector2(smear.x, -smear.y))
	m.set_shader_parameter("skew", clampf(turn.x * READOUT * per / res.x, -0.06, 0.06))
	m.set_shader_parameter("motion", clampf(turn.length() / 2.5, 0.0, 1.0))
	m.set_shader_parameter("mono", s.mono)
	m.set_shader_parameter("bias", 0.5 if dark else 0.0)
	m.set_shader_parameter("bsize", 8.0 if res.x > 200.0 else 4.0)
	m.set_shader_parameter("wet", wet * (0.0 if s.kind in ["phone", "shop"] else 0.6))
	s.ease.set_shader_parameter("k", 1.0 if s.got < 2 else 1.0 - exp(-maxf(s.since, 0.02) / 0.65))
	s.spot = _spot(s, me, barrel) if s.kind != "mate" else Rect2()
	s.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	s.avg.render_target_update_mode = SubViewport.UPDATE_ONCE
	s.since = 0.0
	s.got += 1
	made += 1
	if s.kind == "reader" and s.got > 2:
		s.held = true


## The middle of us, or of the car we sit in.
func _middle(me: Body) -> Vector3:
	if me.mode == Body.Mode.RIDE and cars.rows.has(me.ride):
		var r: Cars.Row = cars.rows[me.ride]
		return world.from_world(r.at.x, r.at.y + 0.4, r.at.z)
	return people.own().position + Vector3.UP * (1.05 if me.stance == Body.Stance.STAND else 0.55) if people.own() != null else Vector3.ZERO


## Turns to it, as fast as its motor goes. tall: m of the world from top to bottom of the picture; 0: leave the zoom.
func _toward(s: Slot, from: Vector3, to: Vector3, tall: float, least: float, most: float, rate: float) -> void:
	var want := (to - from).normalized()
	var k := 1.0 if s.dir == Vector3.ZERO else 1.0 - exp(-rate * maxf(s.since, 0.0))
	s.dir = (s.dir.lerp(want, k) if s.dir != Vector3.ZERO else want).normalized()
	var fov := clampf(rad_to_deg(2.0 * atan(tall * 0.5 / maxf(from.distance_to(to), 0.5))), least, most) if tall > 0.0 else most
	s.fov = fov if s.got == 0 else lerpf(s.fov, fov, k * 0.6)
	s.cam.fov = s.fov
	s.cam.near = 0.3
	s.cam.global_transform = Transform3D(Basis.looking_at(s.dir, Vector3.UP if absf(s.dir.y) < 0.98 else Vector3.FORWARD), from)


## On the chest of somebody's head: it turns with them, shakes with their gun and rattles when they run.
func _body_cam(s: Slot, p: Person, id: int) -> void:
	var yaw := p.rotation.y
	var pitch := 0.0
	var v := 0.0
	var falls := p.doll != null
	if id == Players.id_of(Net.my_peer()):
		var me := players.mine()
		yaw = me.look_yaw
		pitch = me.look_pitch
		v = me.velocity.length()
	elif Game.people.has(id):
		var x := Game.people.extra(id)
		if x.size() == Players.LOOKS:
			yaw = x[1] / 256.0 * TAU
			pitch = x.decode_s8(2) / 80.0
		v = Game.people.velocity(id).length()
	var head := p.skel.global_transform * p.skel.get_bone_global_pose(Person.B.HEAD)
	var b := head.basis.orthonormalized() if falls else Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	if s.dir != Vector3.ZERO and not falls:       # a neck gives a little
		b = Basis(Quaternion(Basis.looking_at(s.dir, Vector3.UP)).slerp(Quaternion(b), 1.0 - exp(-s.since / 0.06)))
	s.dir = -b.z if absf(b.z.y) < 0.98 else s.dir
	var rat := clampf((v - 1.0) / 4.5, 0.0, 1.0) * 0.011
	var rx := (sin(_time * 31.0) * 0.6 + sin(_time * 47.3 + 1.3) * 0.4) * rat
	var ry := (sin(_time * 27.1 + 0.7) * 0.6 + sin(_time * 53.0) * 0.4) * rat
	b = b * Basis(Vector3.RIGHT, s.jolt.x + rx) * Basis(Vector3.UP, s.jolt.y + ry) * Basis(Vector3.BACK, s.jolt.z)
	s.cam.fov = 92.0
	s.cam.near = 0.07
	s.cam.global_transform = Transform3D(b.orthonormalized(), head.origin + b * Vector3(0.0, 0.13, -0.19))


## A shot from their gun, or a hit.
func knock(id: int, hard: float) -> void:
	if ride != null and ride.watching != 0 and Players.id_of(ride.watching) == id:
		slots[MATE].jv += Vector3(randf_range(1.8, 2.8), randf_range(-0.8, 0.8), randf_range(-1.2, 1.2)) * hard


## Where we are in it, on the bowed glass.
func _spot(s: Slot, me: Body, barrel: float) -> Rect2:
	var a := _middle(me)
	var half := Vector2(0.42, 0.95)
	if me.mode == Body.Mode.RIDE:
		half = Vector2(1.7, 0.85)
	elif me.stance != Body.Stance.STAND:
		half.y = 0.6
	if s.cam.is_position_behind(a):
		return Rect2()
	var res := Vector2(s.vp.size)
	var m := s.cam.unproject_position(a) / res
	var up := (s.cam.unproject_position(a + s.cam.global_basis.y * half.y) / res - m).length()
	var wide := (s.cam.unproject_position(a + s.cam.global_basis.x * half.x) / res - m).length()
	m = unlens(m, barrel, res.x / res.y)
	return Rect2(m - Vector2(wide, up), Vector2(wide, up) * 2.0) if Rect2(0, 0, 1, 1).has_point(m) else Rect2()


## A place in the picture (0 .. 1) -> where feed.gdshader takes it from, and the other way round.
static func lens(uv: Vector2, k: float, asp: float) -> Vector2:
	var p := (uv - Vector2(0.5, 0.5)) * Vector2(asp, 1.0)
	var r2 := p.length_squared()
	var rc2 := 0.25 * (asp * asp + 1.0)
	var f := (1.0 + k * r2 + k * 0.45 * r2 * r2) / (1.0 + k * rc2 + k * 0.45 * rc2 * rc2)
	return p * f / Vector2(asp, 1.0) + Vector2(0.5, 0.5)


static func unlens(at: Vector2, k: float, asp: float) -> Vector2:
	var u := at
	for i in 8:
		u += at - lens(u, k, asp)
	return u


# ------------------------------------------------------------------------------------------------------------ body cams
func _mate(delta: float, eye: Vector3) -> void:
	var s := slots[MATE]
	var who := ride.watching if ride != null else 0
	if who == 0 or not on:
		big = big and who != 0
		if s.kind != "":
			s.gone = 9.0
			s.shown = move_toward(s.shown, 0.0, delta * 4.0)
			if s.shown <= 0.0:
				_close(s)
		if ride != null:
			ride.mind(delta, false)
		return
	var id := Players.id_of(who)
	var p: Person = people.shown.get(id)
	var near := p != null and p.position.distance_to(eye) < float(ride.row.near) * (1.0 if s.kind == "mate" else 0.85)
	ride.mind(delta, not near)
	var kind := "mate" if near else "wire"
	if s.kind != kind:
		_open(s, ["mate", kind, null])
		_stills = ride.stills
	s.gone = 0.0
	var size := BIG if big and near else RES
	if s.vp.size != size:
		s.vp.size = size
	if kind == "wire" and ride.stills != _stills and not ride.still.is_empty():
		_stills = ride.stills
		var i := Image.new()
		if i.load_webp_from_buffer(ride.still) == OK and i.get_width() <= RES.x and i.get_height() <= RES.y:
			_came = ImageTexture.create_from_image(i)
			s.tex = _came
			s.got += 2
			s.held = true
			s.mat.set_shader_parameter("res", Vector2(i.get_size()))
			s.mat.set_shader_parameter("barrel", 0.0)      # it was bowed before it was sent
			s.ease.set_shader_parameter("src", _came)
			s.ease.set_shader_parameter("k", 1.0)
			s.avg.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif kind == "wire":
		s.held = true
	if kind == "mate":
		s.ease.set_shader_parameter("src", s.vp.get_texture())


## Somebody far off looks through ours: a small still now and then.
func _send(delta: float, me: Body) -> void:
	var size: Array = ride.row.size
	if _wire == null:
		_wire = _new(Vector2i(int(size[0]), int(size[1])))
		keep_out(_wire.cam)
	var s := _wire
	s.due -= delta
	s.since += delta
	if _wired == 2 and s.since > 0.03:                 # drawn by now
		_wired = 0
		var i := s.vp.get_texture().get_image()
		if i != null and not i.is_empty():
			i.convert(Image.FORMAT_RGB8)
			var q := float(ride.row.quality)
			var b := i.save_webp_to_buffer(true, q)
			if b.size() > int(ride.row.most):
				b = i.save_webp_to_buffer(true, q * 0.3)
			ride.send(b)
	elif _wired == 1:
		_wired = 2
	elif _wired == 0 and s.due <= 0.0 and people.own() != null:
		s.due = 1.0 / float(ride.row.rate)
		_body_cam(s, people.own(), Players.id_of(Net.my_peer()))
		s.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		s.since = 0.0
		_wired = 1


# ------------------------------------------------------------------------------------------------------- our own head
## In first person our body has no head, and a camera across the street must not see that. So it gets a body of its own to look
## at: a copy, bent the same way, that our eyes can't see.
func _stand_in(live: bool) -> void:
	var p := people.own()
	var need := live and p != null and p.headless and slots.any(func(s: Slot) -> bool: return s.kind != "")
	if p == null:
		return
	if _double != null and not is_instance_valid(_double):     # gone with a body that changed its clothes
		_double = null
	if not need or _double_of != p._mesh.mesh or _double != null and _double.get_parent() != p:
		if _double_of != null:
			if _double != null:
				_double.queue_free()
			_double = null
			_double_of = null
			p._mesh.layers = 1 | Lamplight.LAYER
			for s in slots:
				s.cam.cull_mask = 0xFFFFF
		if not need:
			return
	if _double == null:
		_double_of = p._mesh.mesh
		_double = p.skel.duplicate(0) as Node3D
		_double.name = "Double"
		p.add_child(_double)
		p._mesh.layers = REAL
		for n: Node in _double.find_children("*", "MeshInstance3D", true, false):
			(n as VisualInstance3D).layers = DOUBLE
			(n as VisualInstance3D).visible = p._hides != 3 or not (n as MeshInstance3D).mesh is QuadMesh
			if n is GeometryInstance3D:
				(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in slots:
			s.cam.cull_mask = 0xFFFFF & ~REAL
	var sk := _double as Skeleton3D
	for i in sk.get_bone_count():
		sk.set_bone_pose(i, p.skel.get_bone_pose(i))
	sk.set_bone_pose_scale(Person.B.HEAD, Vector3.ONE)
	sk.transform = p.skel.transform
