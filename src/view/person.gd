extends Node3D
## One person on screen: the mesh, the mosaic where a face would be, and a body moved by rules instead of clips. Feet
## plant and swing by the distance covered, so they don't slide; hands and feet go where a ladder, an edge or the
## ground is. Reads a look (see show()) and never writes anything back.

const Lamplight := preload("res://src/view/lamplight.gd")
const Head := preload("res://src/view/head_mesh.gd")
const Mesh_ := preload("res://src/view/person_mesh.gd")
const Gear := preload("res://src/view/gear.gd")
const Body := preload("res://src/actors/body.gd")
const Guns := preload("res://src/combat/guns.gd")
const Ragdoll := preload("res://src/view/ragdoll.gd")
const GunMesh := preload("res://src/view/gun_mesh.gd")
const GunRig := preload("res://src/view/gun_rig.gd")
const Arms := preload("res://src/combat/arms.gd")
const B := Mesh_.B
const THIGH := 0.42
const SHIN := 0.41
const Outfit := preload("res://src/clothing/outfit.gd")
const Kit := preload("res://src/render/kit_models.gd")
const BELT := preload("res://src/view/belt.tres")
const CIG := preload("res://src/view/cigarette.tres")
const ARM := 0.28
const FORE := 0.26
const ANKLE := 0.08
const FIST := Vector3(1.0, 0.62, 1.05)
const STRAIGHT := ["bw_wood", "bw_birdhead", "tl_walnut"]      # stocks without a grip of their own
const SWITCH := 0.16               # s to blend from one kind of movement to the next
const TUG := 5                     # Players.TUG
const ASLEEP := 13                 # that of MORE: flat on their back in a bed, src/pop/residents.gd SLEEP
const MORE := 15                    # and `way` says which: src/pop/residents.gd FILM and on
const READS := 14                  # the phone in the hand
const HAULS := 7                     # `way` again: src/actors/haul.gd
const SITTING := 0.93               # m from the hips to the top of the hair
const FEET_NEAR := 30.0            # m from the camera within which feet look for the real ground

var glass: Texture2D = null         # what is on our own phone
var _phone: Node3D = null           # in the hand, once it was out
var _cig: MeshInstance3D = null     # while on a smoke break
var skel: Skeleton3D
var face: MeshInstance3D
var hauls := false                 # has somebody by the arms, and
var _tow := 0.0
var held := Vector3.INF            #   is that somebody: where the hands are, in the space around us
var headless := false              # first person: everything but the head
var gun := ""                      # what is in the hands; "" = nothing
var loading := false
var gun_kit := PackedByteArray()   # what is on it: src/combat/kit.gd
var rig: GunRig = null             # that gun with parts that move, in our own hands
var _held: Node3D
var _shoulders := false            # the arms hang from the camera, not from the chest
var _torch: SpotLight3D = null     # the lamp on somebody else's
var _out := 0.0                    # -1 out of a car's left window .. 1 out of its right one
var _up := 0.0                     # 0 the gun is lowered .. 1 held up
var _sights := 0.0
var _load := 0.0                   # s into a reload
var _jolt := 0.0                   # from the last shot
var _swing_t := 1.0                # through a blow
var doll: Ragdoll = null           # while they fall and lie there
var _foot := 0.0                   # on a bike: 1 = one on the ground
var _off: Array[Vector3] = []      # per bone: how far a hit has thrown it, axis times angle, person space
var _offv: Array[Vector3] = []
var _shaken := 0.0                 # s the springs still have to run
var _push := Vector3.ZERO          # the last hit, for the fall that may come of it: way it pushes, space above us
var _push_zone := 1
var _push_s := 0.0                 # s it still counts
var _hurt_dead := false
var _at_rest := false              # first seen lying there
var _gear := 0                     # the one in when the hand last went to the lever
var _lever := 0.0                  # s the hand is still busy there
var _rose := 0.0                   # how far up they were, and
var _still_to := 0.0               #   what is left to turn when they stop halfway
var _turn := 0.0                   # getting up: from how they lay to the way they face
var _face_up := false
static var react: Dictionary = {}  # data/anim/reactions.json
var tall := 1.0                    # height, 1 = 1.80 m
var _mesh: MeshInstance3D
var _phase := 0.0
var _time := 0.0
var _kind := -1
var _blend := 1.0
var _from: Array[Quaternion] = []
var _from_hips := Vector3.ZERO
var _now: Array[Quaternion] = []
var _hips := Vector3.ZERO
var _v := Vector3.ZERO             # smoothed, body space
var _low := 0.0                    # 0 standing .. 1 crouched
var _sink := 0.0
var _foot_y := [0.0, 0.0]
var _lean := 0.0
var trod := 0                      # feet that came down since somebody last asked: 1 left, 2 right. src/view/steps.gd
var fell := 0.0                    # m/s, the landing that came with it
var _set := [0.0, 0.0]             # which way each foot stands, against the world,
var _set_from := [0.0, 0.0]
var _set_t := [1.0, 1.0]           #   and how far through a step on the spot it is
var _waits := 0.0                  # s it stood turned out from under us
var _was_yaw := INF
var _spun := 0.0                   # rad/s, smoothed
var _was_v := Vector3.ZERO
var _pull := Vector3.ZERO          # m/s2, smoothed, body space: what one leans into
var _fall := 0.0                   # m/s on the way down
var _give := 0.0                   # m the knees gave when we came down
var _give_v := 0.0
var _fists := 0                    # punches in a row: right, left, a hook from the right, and again
var _belt_left := true
var _belt: Node3D = null    # across the chest, in a car
var _sat := 0.0                     # s they sit there
var _went := Vector3.INF            # the car's speed a frame ago
var _sway := Vector2.ZERO           # rad they hang forward and to the right in it
var _swayv := Vector2.ZERO
var _swayed := 1.0
var burns := false                 # their clothes are on fire
static var rain := 0.0             # how hard it comes down, 0 .. 1: src/view/play.gd
var brolly := -1                   # which umbrella they have with them, -1: none
var _open := 0.0                   # 0 shut .. 1 up
var _dry := false                  # there is a roof over them,
var _looked := 0.0                 #   s until they look again
var _roll := 0.0                   # rad over to one side, lying there and putting it out
var _roll_t := 0.0
var _boots := 9.0                  # s since they kicked somebody on the ground
var _heave := 9.0                  # s since they threw somebody
var _shield := 0.0                 # 0 .. 1 the fists are up to catch one
var cold := 0.0                    # s they lie there without moving a finger
var _closed := 0.0                 # 0 open hands .. 1 fists
var _guard := 0.0                  # s the fists stay up after one
var _own := 0.0                    # so that no two shift their weight together
var _mark := 0                     # a limp, a cast, a bandage: src/pop/lifecycle.gd Mark
var _sore := 0                     # the same for what was hit just now: a leg to spare, an arm held still, 32 the middle, 64 the head
var _sore_s := 0.0                 # s that still hurts
var _dressing: Array[Node3D] = []  # what of that one can see
var _doing := 0                    # the gesture they are at,
var _since := 0.0                  #   and since when
var _tugged := 0.0                 # s of pulling a driver out
var _g: Array[Basis] = []          # bone bases in person space, while posing
var _at: Array[Vector3] = []       # and where the bones are


## What someone wears, all from one number. Data-driven wardrobes come with 2.10.
static func outfit(s: int) -> Dictionary:
	return Outfit.of(s)


func dress(o: Dictionary) -> void:
	if react.is_empty():
		react = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/reactions.json"))
	_off.resize(B.size())
	_off.fill(Vector3.ZERO)
	_offv = _off.duplicate()
	tall = float(o.get("tall", 1.0))
	_own = float(absi(int(o.get("seed", 0))) % 613) * 0.41
	_way = o.get("walk", {})
	_habit = o.get("habit", {})
	_seed = float(int(o.get("seed", 0)) % 97)
	for c: Node in get_children():
		c.queue_free()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skel = Mesh_.skeleton()
	add_child(skel)
	_mesh = MeshInstance3D.new()
	var worn := _worn(o)
	var gear := Gear.of(o)
	var cut := String(o.get("cut", "short"))
	var locks := _locks(o)
	o = _pattern(o)
	_mesh.mesh = _made(o)
	_closed = 0.0
	_mesh.skin = skel.create_skin_from_rest_transforms()
	_mesh.material_override = _cloth()
	_bleed()
	skel.add_child(_mesh)
	_mesh.skeleton = NodePath("..")
	var hold := BoneAttachment3D.new()
	skel.add_child(hold)
	hold.bone_name = "head"
	face = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	face.mesh = q
	face.custom_aabb = AABB(Vector3(-0.3, -0.2, -0.3), Vector3(0.6, 0.6, 0.6))
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/face_mosaic.gdshader")
	for k: String in ["skin", "hair"]:
		var c: Color = o[k]
		m.set_shader_parameter(k, Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("beard", o.get("beard", 0.0))
	m.set_shader_parameter("seed", float(int(o.get("seed", 0)) % 97))
	face.material_override = m
	hold.add_child(face)
	_shades = String((o.get("parts", {}) as Dictionary).get("eyes", [""])[0]) == "dark"
	_over.clear()                      # what is over the head: src/clothing/masks.gd, dress()
	for x: Array in (o.get("over", []) as Array) + worn:
		var n := Head.hang(String(x[0]), x[1], bool(x[2]), int(o.get("seed", 0)))
		n.visible = not headless
		hold.add_child(n)
		_over.append(n)
	if locks:
		var n := Kit.node("hair", cut, absi(hash(int(o.get("seed", 0)) * 11 + 5)) % Kit.count("hair", cut), {"a": Color(o.hair, 1.0)}, true, Vector2(2.6, 6.0), 0.0, false)
		n.visible = not headless
		hold.add_child(n)
		_over.append(n)
	_packs.clear()
	_duty.clear()
	for x: Array in gear:
		for b: String in Gear.bones(x[0]):
			var on := BoneAttachment3D.new()
			skel.add_child(on)
			on.bone_name = b
			var n := Gear.hang(x, o, b)
			on.add_child(n)
			if x[0] in Gear.NECK:
				n.visible = not headless
				_over.append(n)
			elif x[0] in Gear.BACK:
				_packs.append(n)
			elif x[0] == "duty_belt":          # one with the pistol in it, one without
				var empty := Gear.hang([x[0], x[1], int(x[2]) + 2], o, b)
				on.add_child(empty)
				_duty = [n, empty]
	_buckled()
	Lamplight.touch(skel)
	cover_face(int(o.get("hides", 0)))
	_now.resize(B.size())
	_now.fill(Quaternion())
	_g.resize(B.size())
	_at.resize(B.size())


var _way: Dictionary = {}              # how they walk: a row of data/pop/gen/look.json, walks
var _habit: Dictionary = {}            # and what they do when they stand around
var _seed := 0.0
var _still := 0.0                      # s they have been standing
var _shades := false
var _soiled := Vector4.ZERO
var _dyed := 0.0
const SPANS: Array[Vector2] = [Vector2(1.6, 1.78), Vector2(1.18, 1.42), Vector2(0.95, 1.12), Vector2(0.98, 1.38), Vector2(0.98, 1.38), Vector2(0.3, 0.82), Vector2(0.3, 0.82)]
var _wounds := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])      # by zone: how bad, how high up
var _second: MeshInstance3D = null     # and the other one
var _slung_two := ""
var _slung_two_kit := PackedByteArray()
var _hip: MeshInstance3D = null        # a pistol at the belt
var _hip_shows := false
var _slung: MeshInstance3D = null      # the long gun on the back
var _slung_gun := ""
var _slung_kit := PackedByteArray()
static var _shared: ShaderMaterial
var _over: Array[Node3D] = []
var _packs: Array[Node3D] = []         # on the back: not in a seat, and not under a rifle
var _duty: Array[Node3D] = []          # of someone in uniform: with the pistol in it, and without
var _hides := 0
static var _meshes: Dictionary = {}    # outfit -> mesh: whoever walks back into view doesn't get sewn again


static var _sewing: Dictionary = {}    # outfit -> [task, who sews it], on another thread


## Hats and glasses there are models of are hung on, the mesh leaves them out.
static func _worn(o: Dictionary) -> Array:
	var worn: Array = []
	var hat := String(o.get("hat", ""))
	var eyes: Array = (o.get("parts", {}) as Dictionary).get("eyes", ["", Color.BLACK])
	if hat != "" and not bool(o.get("bald", false)) and Head.made(hat):
		worn.append([hat, o.get("hat_color", Color(0.05, 0.05, 0.05)), false])
	if Head.made(String(eyes[0])):
		worn.append([eyes[0], eyes[1], false])
	return worn


## Is there a model of their hair?
static func _locks(o: Dictionary) -> bool:
	return String(o.get("hat", "")) == "" and not bool(o.get("bald", false)) and Kit.count("hair", String(o.get("cut", "short"))) > 0


## What the mesh has to know: the outfit, and which parts of it are models of their own.
static func _pattern(o: Dictionary) -> Dictionary:
	var out := o.duplicate()
	var worn := _worn(o)
	var gear := Gear.of(o)
	if not worn.is_empty():
		out["hung"] = worn.map(func(x: Array) -> String: return x[0])
	if _locks(o):
		out["hair_made"] = true
	if not gear.is_empty():
		out["worn"] = gear.map(func(x: Array) -> String: return x[0])
	return out


## Is everything there that dress() needs? If not, other threads start on it: sewing and reading take longer than a frame has.
static func ready_for(o: Dictionary) -> bool:
	var all := true
	if _locks(o):
		var cut := String(o.get("cut", "short"))
		all = Kit.has("hair", cut, absi(hash(int(o.get("seed", 0)) * 11 + 5)) % Kit.count("hair", cut))
	var p := _pattern(o)
	var key := hash(p)
	if _meshes.has(key):
		return all
	if not _sewing.has(key):
		if _sewing.is_empty():
			var root := (Engine.get_main_loop() as SceneTree).root
			if not root.tree_exiting.is_connected(_sewn):
				root.tree_exiting.connect(_sewn)
		var b := Mesh_.new()
		_sewing[key] = [WorkerThreadPool.add_task(b.sew.bind(p.duplicate(true)), false, "clothes"), b]
		return false
	if not WorkerThreadPool.is_task_completed(int(_sewing[key][0])):
		return false
	_take(key)
	return all


static func _take(key: int) -> void:
	WorkerThreadPool.wait_for_task_completion(int(_sewing[key][0]))
	_keep(key, (_sewing[key][1] as Mesh_).done())
	_sewing.erase(key)


static func _keep(key: int, m: ArrayMesh) -> void:
	while _meshes.size() > 96:
		_meshes.erase(_meshes.keys()[0])
	_meshes[key] = m


static func _sewn() -> void:
	for key: int in _sewing.keys():
		_take(key)


static func _made(o: Dictionary) -> ArrayMesh:
	var key := hash(o)
	if _sewing.has(key):
		_take(key)
	if not _meshes.has(key):
		_keep(key, Mesh_.build(o))
	return _meshes[key]


## What the day did to the clothes, 0 .. 1 each.
func soil(wet: float, dirt: float, blood: float, torn: float = 0.0, dye: float = 0.0) -> void:
	var now := Vector4(snappedf(wet, 0.02), snappedf(dirt, 0.02), snappedf(blood, 0.02), snappedf(torn, 0.02))
	dye = snappedf(dye, 0.02)
	if now == _soiled and dye == _dyed:
		return
	_soiled = now
	_dyed = dye
	if wet + dirt + blood + torn + dye < 0.02 and _wounds.count(Vector2.ZERO) == _wounds.size():
		_mesh.material_override = _cloth()
		return
	if _mesh.material_override == _shared:
		_mesh.material_override = _shared.duplicate()
	var m: ShaderMaterial = _mesh.material_override
	m.set_shader_parameter("soaked", wet)
	m.set_shader_parameter("dirt", dirt)
	m.set_shader_parameter("blood", blood)
	m.set_shader_parameter("torn", torn)
	m.set_shader_parameter("dye", dye)


## Blood where they were hit. zone: Targets.Zone, by: 0 .. 1 more of it, high: m over their feet, INF = who knows.
func wound(zone: int, by: float, high: float = INF) -> void:
	var span: Vector2 = SPANS[zone]
	if high == INF or not on_foot() or prone() or _low > 0.2:
		high = randf_range(span.x, span.y)
	if _wounds[zone].x < 0.01:
		_wounds[zone].y = clampf(high / tall, span.x, span.y)
	_wounds[zone].x = minf(_wounds[zone].x + by, 1.0)
	_bleed()


func wounds() -> PackedVector2Array:
	return _wounds.duplicate()


func wounded(w: PackedVector2Array) -> void:
	_wounds = w.duplicate()
	_bleed()


func mend() -> void:
	_wounds.fill(Vector2.ZERO)
	_bleed()


func _bleed() -> void:
	if _mesh == null or _mesh.material_override == _shared and _wounds.count(Vector2.ZERO) == _wounds.size():
		return
	if _mesh.material_override == _shared:
		_mesh.material_override = _shared.duplicate()
	(_mesh.material_override as ShaderMaterial).set_shader_parameter("wounds", _wounds)


## Walking about, or lying flat on the ground on purpose; not riding, falling or swimming.
func on_foot() -> bool:
	return doll == null and _kind / 3 == Body.Mode.GROUND


func prone() -> bool:
	return _kind % 3 == 1


## Hit a while ago, and it still shows.
func hurts() -> bool:
	return not _hurt_dead and (_sore != 0 or doll != null and doll.wound >= 0)


## m/s on the way down.
func falls() -> float:
	return _fall if _kind / 3 == Body.Mode.AIR else 0.0


## m/s, the way they go, in the space above us.
func going() -> Vector3:
	return Basis(Vector3.UP, rotation.y) * _v


static func _cloth() -> ShaderMaterial:
	if _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = preload("res://src/render/person.gdshader")
	return _shared


## What hides the face: bit 1 the eyes, bit 2 mouth and jaw. Both: there is nothing left to blur.
func cover_face(zones: int) -> void:
	zones |= 1 if _shades else 0
	_hides = zones & 3
	(face.material_override as ShaderMaterial).set_shader_parameter("cover", zones)
	face.visible = zones & 3 != 3 and not headless


func show_head(on: bool) -> void:
	if headless == not on:
		return
	headless = not on
	face.visible = on and _hides != 3
	for n in _over:
		n.visible = on
	skel.set_bone_pose_scale(B.HEAD, Vector3.ONE if on else Vector3.ONE * 0.001)


# ----------------------------------------------------------------------------------------------------------- posing
## Every frame. look: {at (local), yaw, look_yaw, pitch, vel, mode, stance, aiming, high, stun, gesture, way, lean (at a rail), water}
func pose(delta: float, look: Dictionary) -> void:
	_time += delta
	if int(look.get("mark", 0)) != _mark:
		_bandage(int(look.get("mark", 0)))
	position = look.at
	var yaw := float(look.yaw)
	rotation = Vector3(0, yaw, 0)
	scale = Vector3.ONE * tall
	var mode := int(look.mode)
	var stance := int(look.stance)
	var vel := Basis(Vector3.UP, -yaw) * (look.vel as Vector3)
	_v = _v.lerp(vel, 1.0 - exp(-12.0 * delta))
	_weight(delta, yaw, look.vel, mode)
	hauls = int(look.gesture) == MORE and roundi(float(look.way) * 255.0) == HAULS and mode == Body.Mode.GROUND
	_low = lerpf(_low, 1.0 if stance == Body.Stance.CROUCH else (0.55 if hauls else 0.0), 1.0 - exp(-11.0 * delta))
	var asleep := mode == Body.Mode.DOWN and int(look.gesture) == MORE and roundi(float(look.way) * 255.0) == ASLEEP
	for n in _packs:
		n.visible = mode != Body.Mode.RIDE and _slung_gun == "" and _slung_two == "" and not asleep
	var kind := mode * 3 + (1 if stance == Body.Stance.PRONE else (2 if asleep else 0))
	if mode == Body.Mode.COVER:
		kind = Body.Mode.GROUND * 3
	_push_s -= delta
	_sore_s -= delta
	if _sore_s <= 0.0:
		_sore = 0
	if kind != _kind:
		if mode == Body.Mode.DOWN and not asleep:
			_let_go(look)
		_kind = kind
		_blend = 0.0
		_from = _now.duplicate()
		_from_hips = _hips
		if mode == Body.Mode.RISE and doll != null:
			_lay_there(yaw)
		_still_to = _turn * (1.0 - smoothstep(0.15, 0.95, _rose)) if mode == Body.Mode.GROUND and _rose > 0.0 else 0.0
		_rose = 0.0
		if mode != Body.Mode.DOWN or asleep:
			doll = null
			_at_rest = false
	if cold > 0.0:
		cold -= delta
		if cold <= 0.0 and doll != null and not _hurt_dead:
			doll.alive = true              # and there they are again
	_blend = minf(_blend + delta / (SWITCH if mode != Body.Mode.RISE else 0.38), 1.0)
	if mode == Body.Mode.DOWN and doll != null:
		_lie(delta)
		return
	if mode == Body.Mode.RISE:
		_rose = float(look.way)
		rotation.y = yaw + _turn * (1.0 - smoothstep(0.15, 0.95, _rose))
	elif absf(_still_to) > 0.01:
		_still_to *= exp(-3.0 * delta)
		rotation.y = yaw + _still_to
	if mode == Body.Mode.RIDE and look.has("tilt"):
		basis = ((look.tilt as Basis) * Basis(Vector3.UP, yaw)).scaled_local(Vector3.ONE * tall)
	_torso(Vector3(0, 0.95, 0), Basis(), Basis(), Basis())
	match mode:
		Body.Mode.AIR: _air()
		Body.Mode.CLIMB: _climb(float(look.way), bool(look.high))
		Body.Mode.LADDER: _ladder(float((look.at as Vector3).y))
		Body.Mode.SWIM: _swim(delta, bool(look.get("under", false)), float(look.pitch))
		Body.Mode.REST: _rest(bool(look.get("lean", false)))
		Body.Mode.RISE: _rise(float(look.way))
		Body.Mode.HANG: _hang(delta)
		Body.Mode.REEL: _reel(delta)
		Body.Mode.BREAK:
			if stance == Body.Stance.CROUCH:
				_kneel()
			else:
				_break_in(int(look.gesture), float(look.way))
		Body.Mode.RIDE:
			if int(look.gesture) == TUG:
				_tugged += delta
				_tug(_tugged)
			else:
				_tugged = 0.0
				if look.has("bike"):
					_astride(delta, look.bike)
				else:
					_out = move_toward(_out, float(look.get("side", 0.0)), delta * 5.0)
					_hangs(delta, look)
					_ride(delta, float(look.way), look.get("wheel", {}), float(look.get("room", 9.0)) / tall, float(look.get("perch", 0.0)) / tall)
				if int(look.gesture) == 13 and not look.has("bike"):            # both hands under the dash
					for side in 2:
						var s := -1.0 if side == 0 else 1.0
						_arm(side, Vector3(s * 0.07 + 0.02 * sin(_time * 7.0 + side), 0.52 + 0.015 * sin(_time * 11.0 + side * 2.0), -0.46), Vector3(s, -0.8, 0.2))
		_:
			if asleep:
				_supine()
			elif stance == Body.Stance.PRONE:
				_prone(delta)
			elif int(look.gesture) == MORE and roundi(float(look.way) * 255.0) == 5 and _v.length() < 0.4:
				_kneel()
			else:
				_walk(delta, bool(look.stun))
	_head(wrapf(float(look.look_yaw) - yaw, -PI, PI), float(look.pitch) - (0.38 if int(look.gesture) == READS else 0.0))
	hold(String(look.get("gun", "")), look.get("kit", PackedByteArray()), look.has("arms"))
	_sling(look)
	if _belt != null:
		if mode != Body.Mode.RIDE:
			_belt.visible = false
		elif _belt.visible:
			_buckle()
	if mode != Body.Mode.RIDE:
		_went = Vector3.INF
		_sat = 0.0
		_sway = Vector2.ZERO
		_swayv = Vector2.ZERO
	var free := mode in [Body.Mode.GROUND, Body.Mode.COVER, Body.Mode.AIR] or mode == Body.Mode.RIDE and bool(look.aiming) and gun != ""
	if bool(look.get("carry", false)) and free:
		var up := (float(look.eye) if look.has("eye") else 1.64 - 0.62 * _low) - 0.58
		for side in 2:
			_arm(side, Vector3(-0.21 if side == 0 else 0.21, up, -0.42), Vector3(-0.6 if side == 0 else 0.6, -0.7, 0.4))
	elif look.has("rod") and not bool(look.stun) and mode in [Body.Mode.GROUND, Body.Mode.RIDE]:
		_angles(look.rod, float(look.eye) if look.has("eye") else 0.0)
	elif gun != "" and free:
		_weapon(delta, look, wrapf(float(look.look_yaw) - yaw, -PI, PI), stance == Body.Stance.PRONE)
	elif burns and free and stance != Body.Stance.PRONE:
		_beats()
	elif _heave < 0.62 and free:
		_throw(delta)
	elif (_swing_t < 1.0 or _guard > 0.0 or bool(look.aiming) and mode == Body.Mode.GROUND) and free:
		_shield = move_toward(_shield, 1.0 if bool(look.aiming) and _swing_t >= 1.0 else 0.0, delta * 7.0)
		if bool(look.aiming):
			_guard = maxf(_guard, 0.4 + delta)
		_punch(delta, wrapf(float(look.look_yaw) - yaw, -PI, PI), float(look.pitch))
	elif int(look.gesture) > 0 and int(look.gesture) != TUG and (int(look.gesture) < 11 or int(look.gesture) >= READS):
		_gesture(int(look.gesture) if int(look.gesture) != MORE else MORE + roundi(float(look.way) * 255.0), wrapf(float(look.look_yaw) - yaw, -PI, PI), float(look.pitch))
	elif (_mark | _sore) & 12 != 0 and free:         # the arm that is in plaster or hurts, across the chest
		var side := 0 if (_mark | _sore) & 4 != 0 else 1
		_arm(side, _at[B.CHEST] + Vector3(0.03 if side == 0 else -0.03, 0.06, -0.24), Vector3(-0.5 if side == 0 else 0.5, -1, 0.3))
	elif _sore & 32 != 0 and free:         # a hand on it
		_arm(0, _at[B.HIPS] + _g[B.CHEST] * Vector3(0.03, 0.19 + 0.004 * sin(_time * 5.0), -0.17), Vector3(-1, -0.7, 0.2))
	elif _sore & 64 != 0 and free:         # holds their head
		_arm(1, _at[B.HEAD] + _g[B.HEAD] * Vector3(0.10, 0.04, -0.10), Vector3(1, -0.5, -0.2))
	elif brolly >= 0 and _under(delta, look):
		_still = 0.0
	elif not _habit.is_empty() and mode == Body.Mode.GROUND and int(look.gesture) == 0 and gun == "" and not bool(look.stun) and stance == Body.Stance.STAND:
		_idle(delta)
	else:
		_still = 0.0
	if float(look.get("kick", 0.0)) > 0.0 and mode == Body.Mode.GROUND:
		_boot(1.0 - float(look.kick))
	_boots += delta
	if _boots < 0.5 and mode == Body.Mode.GROUND:
		_stamp(_boots)
	if int(look.gesture) == 0:
		_doing = 0
	for what: String in _tools:
		(_tools[what] as Node3D).visible = _used.has(what)
	_used.clear()
	if _cig != null:
		_cig.visible = int(look.gesture) == 7 and free
	if _phone != null:
		_phone.visible = (int(look.gesture) in [8, READS] or int(look.gesture) == MORE and roundi(float(look.way) * 255.0) == 1) and not bool(look.get("carry", false))
	if _held != null:
		_held.visible = free and not bool(look.get("scoped", false))
	if rig != null and look.has("arms"):
		rig.animate(delta, look.arms, float(look.get("through", 0.0)))
	elif _held != null:
		_shine(bool(look.get("lit", false)))
	_spring(delta)
	_close(delta, look, free)
	_apply()


## Fingers: round whatever they hold, in a fist to hit, half shut when running, loose otherwise.
func _close(delta: float, look: Dictionary, free: bool) -> void:
	var to := 0.15 + 0.5 * smoothstep(2.0, 5.0, _v.length())
	var mode := int(look.mode)
	if free and (gun != "" or _swing_t < 1.0 or _guard > 0.0 or bool(look.get("carry", false))) or mode in [Body.Mode.RIDE, Body.Mode.LADDER, Body.Mode.HANG]:
		to = 1.0
	elif _phone != null and _phone.visible:
		to = 0.6
	elif mode == Body.Mode.SWIM or int(look.gesture) > 0:
		to = 0.0
	if absf(to - _closed) > 0.01 and _mesh.get_blend_shape_count() > 0:
		_closed = move_toward(_closed, to, delta * 9.0)
		_mesh.set_blend_shape_value(0, _closed)


func _apply() -> void:
	var k := smoothstep(0.0, 1.0, _blend)
	_hips = _at[B.HIPS]
	if k < 1.0:
		_hips = _from_hips.lerp(_hips, k)
	skel.set_bone_pose_position(B.HIPS, _hips)
	if _shoulders:
		_shoulders = false
		for a: int in [B.ARM_L, B.ARM_R]:
			skel.set_bone_pose_position(a, Mesh_.REST[a] - Mesh_.REST[Mesh_.PARENT[a]])
	for i in B.size():
		var p: int = Mesh_.PARENT[i]
		var q := ((_g[p].inverse() * _g[i]) if p >= 0 else _g[i]).get_rotation_quaternion()
		if k < 1.0 and _from.size() > i:
			q = _from[i].slerp(q, k)
		_now[i] = q
		if _shaken > 0.0:
			var o := _off[i]
			var turn := o.length()
			if turn > 0.002:
				q = Quaternion(((_g[p].inverse() * o) if p >= 0 else o).normalized(), turn) * q
		skel.set_bone_pose_rotation(i, q)


## Sets the trunk and lets the limbs hang from it.
func _torso(hips: Vector3, h: Basis, s: Basis, c: Basis) -> void:
	_g[B.HIPS] = h
	_g[B.SPINE] = s
	_g[B.CHEST] = c
	_g[B.NECK] = c
	_g[B.HEAD] = c
	_at[B.HIPS] = hips
	for i in range(1, B.size()):
		var p: int = Mesh_.PARENT[i]
		if i > B.HEAD:
			_g[i] = _g[p]
		_at[i] = _at[p] + _g[p] * (Mesh_.REST[i] - Mesh_.REST[p])


## A bone that hangs down at rest, pointing along d, its front toward `front`.
static func _along(d: Vector3, front: Vector3) -> Basis:
	var y := -d.normalized()
	var z := -(front - y * front.dot(y))
	z = z.normalized() if z.length() > 0.001 else Vector3.BACK
	return Basis(y.cross(z), y, z)


## Bends a leg or arm so that its end is at `to`, the joint pointing toward `pole`.
func _reach(first: int, to: Vector3, a: float, b: float, pole: Vector3, end: Basis = Basis(), keep_end: bool = false) -> void:
	var from := _at[first]
	var d := to - from
	var l := clampf(d.length(), absf(a - b) + 0.02, (a + b) * 0.998)
	var dir := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var side := pole - dir * pole.dot(dir)
	side = side.normalized() if side.length() > 0.001 else Vector3.FORWARD
	var x := (a * a - b * b + l * l) / (2.0 * l)
	var joint := from + dir * x + side * sqrt(maxf(a * a - x * x, 0.0))
	var tip := from + dir * l
	var knee := first >= B.THIGH_L
	_g[first] = _along(joint - from, side if knee else -side)
	_g[first + 1] = _along(tip - joint, side if knee else -side)
	_g[first + 2] = end if keep_end else _g[first + 1]
	_at[first + 1] = joint
	_at[first + 2] = tip


func _leg(side: int, foot: Vector3, toe: float = 0.0, pole: Vector3 = Vector3.FORWARD, turn: float = 0.0) -> void:
	_reach(B.THIGH_L if side == 0 else B.THIGH_R, foot, THIGH, SHIN, pole, (Basis(Vector3.UP, turn) if turn != 0.0 else Basis()) * Basis(Vector3.RIGHT, toe), true)


func _arm(side: int, hand: Vector3, pole: Vector3 = Vector3(0, -0.4, 1)) -> void:
	_reach(B.ARM_L if side == 0 else B.ARM_R, hand, ARM, FORE, pole)


## An arm by angles: forward swing, out to the side, elbow bend.
func _swing(side: int, ahead: float, out: float, bend: float) -> void:
	var s := -1.0 if side == 0 else 1.0
	var first := B.ARM_L if side == 0 else B.ARM_R
	var c := _g[B.CHEST]
	_g[first] = c * Basis(Vector3.BACK, s * out) * Basis(Vector3.RIGHT, ahead)
	_g[first + 1] = _g[first] * Basis(Vector3.RIGHT, bend)
	_g[first + 2] = _g[first + 1]


func _head(yaw: float, pitch: float) -> void:
	var y := clampf(yaw, -1.25, 1.25)
	if absf(yaw) > 2.4:
		y = 0.0                        # looking behind: doesn't try
	var h := Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, clampf(pitch, -0.8, 0.8))
	_g[B.HEAD] = _g[B.CHEST] * Basis(Vector3.RIGHT, -0.3) if _g[B.CHEST].z.y < -0.5 else h if _g[B.CHEST].y.y > 0.5 else _g[B.CHEST] * Basis(Vector3.RIGHT, 0.9)
	_g[B.NECK] = _g[B.CHEST].slerp(_g[B.HEAD], 0.4)


## m covered by two steps.
static func stride(speed: float, low: float) -> float:
	return lerpf(lerpf(1.0, 1.5, smoothstep(0.4, 1.9, speed)), lerpf(2.35, 3.5, smoothstep(4.0, 7.0, speed)), smoothstep(2.2, 4.6, speed)) * (1.0 - 0.25 * low)


## What the body carries from one moment to the next: which way it is pulled, how fast it turns, the knees after a fall.
func _weight(delta: float, yaw: float, vel: Vector3, mode: int) -> void:
	if delta <= 0.0:
		return
	if _was_yaw == INF:
		_was_yaw = yaw
		_was_v = vel
		_set = [yaw, yaw]
	var k := 1.0 - exp(-9.0 * delta)
	_spun = lerpf(_spun, clampf(angle_difference(_was_yaw, yaw) / delta, -9.0, 9.0), k)
	_was_yaw = yaw
	_pull = _pull.lerp((Basis(Vector3.UP, -yaw) * (((vel - _was_v) / delta) * Vector3(1, 0, 1))).limit_length(30.0), k)
	_was_v = vel
	if mode == Body.Mode.AIR:
		_fall = maxf(-vel.y, 0.0)
	elif _fall > 0.0:
		if mode == Body.Mode.GROUND and _fall > 1.5:
			_give_v = minf(_fall * 0.8, 5.6)
			fell = _fall
			trod = 3
		_fall = 0.0
	for i in 4:                        # small steps, or a slow computer eats the bend
		var h := minf(delta, 0.05) * 0.25
		_give_v += (-_give * 110.0 - _give_v * 14.0) * h
		_give = clampf(_give + _give_v * h, -0.03, 0.34)


## Someone who stands and turns: the feet stay where they are until it gets uncomfortable, then one after the other steps round.
func _shuffle(delta: float, yaw: float, moving: float) -> void:
	var off := 0.0
	for side in 2:
		if moving > 0.35:
			_set[side] = yaw
			_set_t[side] = 1.0
			continue
		if float(_set_t[side]) < 1.0:
			_set_t[side] = minf(float(_set_t[side]) + delta / 0.24, 1.0)
			_set[side] = lerp_angle(_set_from[side], yaw, smoothstep(0.0, 1.0, _set_t[side]))
			if float(_set_t[side]) >= 1.0:
				trod |= 1 << side
		off = maxf(off, absf(angle_difference(_set[side], yaw)))
	_waits = _waits + delta if off > 0.12 else 0.0
	if float(_set_t[0]) >= 1.0 and float(_set_t[1]) >= 1.0 and off > (0.12 if _waits > 0.45 else 0.62):
		# The one that is further round goes first; at the same angle the one on the inside of the turn.
		var l := absf(angle_difference(_set[0], yaw))
		var r := absf(angle_difference(_set[1], yaw))
		var side := 0 if l > r + 0.02 or absf(l - r) <= 0.02 and angle_difference(_set[0], yaw) > 0.0 else 1
		_set_from[side] = _set[side]
		_set_t[side] = 0.0
	for side in 2:                     # spun round faster than anyone can step
		var d := angle_difference(yaw, _set[side])
		if absf(d) > 1.0:
			_set[side] = yaw + signf(d) * 1.0


## Standing, walking, running, crouched or not, in any direction.
func _walk(delta: float, stunned: bool) -> void:
	var flat := Vector3(_v.x, 0, _v.z)
	var speed := flat.length()
	var go := flat / speed if speed > 0.05 else Vector3.FORWARD
	var run := smoothstep(2.2, 4.6, speed)
	var cycle := stride(speed, _low)
	var before := _phase
	_phase = fposmod(_phase + speed * delta / cycle, 1.0)
	var moving := smoothstep(0.12, 0.8, speed)
	_shuffle(delta, rotation.y, moving)
	if moving > 0.3 and delta > 0.0:
		if _phase < before:
			trod |= 1
		if before < 0.5 and _phase >= 0.5:
			trod |= 2
	var idle := (1.0 - moving) * (1.0 - 0.7 * _low)
	var planted := lerpf(0.62, 0.36, run)
	var reach := minf(cycle * planted * 0.5, 0.6) * moving
	var lift := lerpf(0.07, 0.24, run) * moving
	var breathe := sin(_time * 1.7) * 0.004
	var own := 1.0 - run               # a run looks much the same on everybody
	var slouch := float(_way.get("slouch", 0.0)) * lerpf(1.0, 0.4, run)
	var hips := Vector3(0, lerpf(0.925 - 0.03 * run, 0.58, _low) + breathe - (0.16 if stunned else 0.0) - absf(slouch) * 0.05, 0.0)
	hips.y += cos(_phase * TAU * 2.0) * lerpf(-0.014 * float(_way.get("bounce", 1.0)), 0.035, run) * moving
	hips.x = sin(_phase * TAU) * 0.018 * float(_way.get("sway", 1.0)) * moving * own
	hips.y -= _give
	# The weight goes from one leg to the other and stays there a while.
	var rests := smoothstep(-0.35, 0.35, sin(_time * 0.31 + _own) + 0.4 * sin(_time * 0.73 + _own * 1.7)) * 2.0 - 1.0
	hips.x += rests * 0.034 * idle
	hips.y += (0.022 - absf(rests) * 0.012) * idle
	var hang := rests * 0.055 * idle
	# Into the turn, and against whatever pushes: off the line, to a stop, round a corner.
	var roll := clampf(-_spun * speed * 0.013, -0.2, 0.2) + clampf(-_pull.x * 0.006, -0.12, 0.12) * moving + sin(_phase * TAU) * 0.05 * (float(_way.get("sway", 1.0)) - 1.0) * moving * own
	var tip := clampf(_pull.z * 0.011, -0.16, 0.20) * (0.4 + 0.6 * moving)
	if _sore & 64 != 0:                # the street won't hold still
		var dizzy := smoothstep(0.0, 6.0, _sore_s)
		roll += 0.10 * sin(_time * 1.9 + _own) * dizzy
		tip += 0.07 * sin(_time * 1.3 + _own * 2.0) * dizzy
		hips.x += 0.05 * sin(_time * 1.9 + _own - 0.6) * dizzy
	var bad := 0 if (_mark | _sore) & 1 != 0 else (1 if (_mark | _sore) & 2 != 0 else -1)      # the leg they spare
	if bad >= 0:
		var on := sin(PI * clampf(fposmod(_phase + bad * 0.5, 1.0) / planted, 0.0, 1.0)) * moving
		hips.y -= 0.055 * on
		hips.x += (-0.035 if bad == 0 else 0.035) * on
	# The lower foot decides how far the hips drop on uneven ground.
	_ground(delta)
	_sink = lerpf(_sink, minf(minf(float(_foot_y[0]), float(_foot_y[1])), 0.0), 1.0 - exp(-14.0 * delta))
	hips.y += _sink
	var ahead := -go.z
	_lean = lerpf(_lean, (0.05 + 0.17 * run + 0.1 * smoothstep(5.0, 7.0, speed)) * moving, 1.0 - exp(-8.0 * delta))
	var bow := -(_lean * ahead + 0.5 * _low + (0.5 if stunned else 0.0)) + tip - _give * 1.3
	var twist := sin(_phase * TAU) * lerpf(0.1, 0.22, run) * moving
	bow -= float(_way.get("lean", 0.0)) * moving * own
	_tow = lerpf(_tow, 0.62 if hauls else 0.0, 1.0 - exp(-9.0 * delta))
	bow -= _tow                        # down to somebody's shoulders
	hips.z += 0.12 * _low + _give * 0.25
	hips.x += roll * -0.25
	# The hips stay with the feet, the shoulders lead.
	var into := _behind_it()
	var lag := (angle_difference(rotation.y, _set[0]) + angle_difference(rotation.y, _set[1])) * 0.5 if moving < 1.0 else 0.0
	var side_on := Basis(Vector3.BACK, roll)
	_torso(hips, Basis(Vector3.UP, twist * 0.6 + lag * 0.6) * side_on * Basis(Vector3.BACK, hang) * Basis(Vector3.RIGHT, bow * 0.45), Basis(Vector3.UP, lag * 0.25 + into * 0.5) * side_on * Basis(Vector3.BACK, -hang * 0.4) * Basis(Vector3.RIGHT, bow * 0.8 - slouch * 0.5),
		Basis(Vector3.UP, -twist + into) * side_on * Basis(Vector3.BACK, -hang * 0.8) * Basis(Vector3.RIGHT, bow - slouch + 0.012 * sin(_time * 1.7) * idle))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var ph := fposmod(_phase + side * 0.5, 1.0)
		var along: float
		var far := reach * (0.55 if side == bad else 1.0)
		var up := 0.0
		var toe := 0.0
		if ph < planted:
			var u := ph / planted
			along = far * (1.0 - 2.0 * u)
			toe = -maxf(u - 0.6, 0.0) * 1.3 * moving
			up = maxf(u - 0.6, 0.0) * 0.16 * moving
		else:
			var u := (ph - planted) / (1.0 - planted)
			along = lerpf(-far, far, smoothstep(0.0, 1.0, u))
			up = lift * (0.35 if side == bad else 1.0) * sin(PI * pow(u, 0.75)) + 0.06 * moving * (1.0 - u) * (1.0 - u)
			toe = lerpf(-0.6 - 0.5 * run, 0.25, u) * moving
		var wide := lerpf(0.105 + float(_way.get("wide", 0.0)), 0.07, run * ahead) + 0.05 * _low
		var foot := Vector3(s * wide, ANKLE + up + float(_foot_y[side]), -0.02 - 0.1 * _low * s) + go * along
		var stands := angle_difference(rotation.y, _set[side]) if moving <= 0.35 else 0.0
		if stands != 0.0 or float(_set_t[side]) < 1.0:
			foot = Basis(Vector3.UP, stands) * foot
			foot.y += sin(float(_set_t[side]) * PI) * 0.055
		# Whoever stands has the toes out a little, and the free leg further.
		var out := -s * (0.14 + 0.10 * maxf(-s * rests, 0.0)) * idle
		_leg(side, foot, toe, Basis(Vector3.UP, stands + out * 0.6) * Vector3(s * (0.12 + 0.08 * _low + float(_way.get("toe", 0.0)) * own), 0, -1), stands + out)
		var beat := -cos((ph - 0.05) * TAU) * moving
		_swing(side, lerpf(0.05 + beat * 0.42 * float(_way.get("swing", 1.0)), 0.1 + beat * 0.85, run) + 0.35 * _low, lerpf(0.07, 0.13, run) + _give * 1.6 + 0.02 * sin(_time * 0.9 + _own + side) * idle, lerpf(0.18 + 0.12 * maxf(beat, 0.0) + 0.05 * sin(_time * 0.6 + _own + side * 2.0) * idle, 1.5, maxf(run, _low * 0.6)))


## Nobody just stands there: hands in the pockets, arms crossed, a look at the watch. Until somebody wants something.
func _idle(delta: float) -> void:
	_still = _still + delta if _v.length() < 0.15 and _low < 0.1 else 0.0
	var k := smoothstep(0.6, 1.4, _still)
	if k <= 0.0:
		return
	var hold_ := bool(_habit.get("hold", false))
	if not hold_:
		var every := float(_habit.get("every", 9.0))
		var t := fposmod(_time + _seed * 1.7, every)
		var how := float(_habit.get("for", 2.0))
		k *= smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(how - 0.45, how, t))
		if k <= 0.0:
			return
	var c := _at[B.CHEST]
	var g := _g[B.CHEST]
	var h := _at[B.HIPS]
	match String(_habit.name):
		"pockets":
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_ease(side, h + Vector3(s * 0.165, 0.005, -0.06), Vector3(s, -0.3, 0.8), k)
		"crossed":
			_ease(0, c + g * Vector3(0.10, 0.02, -0.215), Vector3(-0.8, -1, 0.1), k)
			_ease(1, c + g * Vector3(-0.10, -0.015, -0.245), Vector3(0.8, -1, 0.1), k)
		"hips":
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_ease(side, h + Vector3(s * 0.175, 0.07, -0.02), Vector3(s, 0, 0.35), k)
		"behind":
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_ease(side, h + Vector3(s * 0.035, -0.02, 0.19), Vector3(s, -0.2, 0.8), k)
		"watch":
			_ease(0, c + g * Vector3(-0.02, 0.0, -0.30), Vector3(-1, -0.5, 0.1), k)
			_g[B.HEAD] = _g[B.HEAD] * Basis(Vector3.RIGHT, -0.42 * k) * Basis(Vector3.UP, 0.12 * k)
		"scratch":
			_ease(1, _at[B.HEAD] + _g[B.HEAD] * Vector3(0.085, 0.15 + 0.012 * sin(_time * 19.0), 0.04), Vector3(1, -0.2, 0), k)
			_g[B.HEAD] = _g[B.HEAD] * Basis(Vector3.BACK, 0.12 * k)
		"neck":
			_ease(1, _at[B.NECK] + Vector3(0.045, 0.02 + 0.012 * sin(_time * 5.0), 0.085), Vector3(1, 0.1, -0.3), k)
			_g[B.HEAD] = _g[B.HEAD] * Basis(Vector3.BACK, 0.2 * k * sin(_time * 1.7))
		"stretch":
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_ease(side, _at[B.HEAD] + Vector3(s * 0.10, 0.34, 0.03), Vector3(s, 0.1, 0.1), k)
		"tap":
			var up := maxf(sin(_time * 13.0), 0.0) * 0.45 * k
			_leg(1, Vector3(0.115, ANKLE + float(_foot_y[1]), -0.06), up, Vector3(0.15, 0, -1))


## An arm on its way from where it hangs to a place.
func _ease(side: int, to: Vector3, pole: Vector3, k: float) -> void:
	var hand := _at[B.HAND_L if side == 0 else B.HAND_R]
	_arm(side, hand.lerp(to, k), pole)


## Plaster round a forearm, or a bandage round the head.
func _bandage(mark: int) -> void:
	_mark = mark
	for n in _dressing:
		n.get_parent().queue_free()
	_dressing.clear()
	for w: Array in [[4, "fore_l"], [8, "fore_r"], [16, "head"]]:
		if mark & int(w[0]) == 0:
			continue
		var hold_ := BoneAttachment3D.new()
		skel.add_child(hold_)
		hold_.bone_name = w[1]
		var n := MeshInstance3D.new()
		var c := CylinderMesh.new()
		var arm := int(w[0]) != 16
		c.top_radius = 0.068 if arm else 0.143
		c.bottom_radius = 0.055 if arm else 0.146
		c.height = 0.23 if arm else 0.05
		c.radial_segments = 9
		c.rings = 1
		c.cap_top = arm
		c.cap_bottom = arm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.80, 0.78, 0.72)
		m.roughness = 0.95
		c.material = m
		n.mesh = c
		n.scale.z = 1.0 if arm else 1.12
		n.position = Vector3(0, -0.135, 0) if arm else Vector3(0, 0.172, 0.006)
		n.visible = arm or not headless
		hold_.add_child(n)
		_dressing.append(n)


## Feet find the ground under them: two short rays, only near the camera.
func _ground(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and cam.global_position.distance_to(global_position) < FEET_NEAR
	var space := get_world_3d().direct_space_state
	for side in 2:
		var want := 0.0
		if near:
			var p := to_global(Vector3(-0.1 if side == 0 else 0.1, 0.0, -0.05))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.45, p + Vector3.DOWN * 0.4, 1))
			if not hit.is_empty() and (hit.normal as Vector3).y > 0.6:
				want = clampf(to_local(hit.position).y, -0.3, 0.35)
		_foot_y[side] = lerpf(float(_foot_y[side]), want, 1.0 - exp(-20.0 * delta))


## Feet that run after a body that is somewhere else already, arms out for what isn't there.
func _reel(delta: float) -> void:
	_walk(delta, false)
	var flat := Vector3(_v.x, 0.0, _v.z)
	var k := smoothstep(0.2, 2.6, flat.length())
	var tip := Vector3.UP.cross(flat.normalized()) * k if k > 0.0 else Vector3.ZERO
	for o: Array in [[B.HIPS, 0.10], [B.SPINE, 0.20], [B.CHEST, 0.16], [B.HEAD, -0.26]]:
		_off[o[0]] = _off[o[0]].lerp(tip * float(o[1]), 1.0 - exp(-18.0 * delta))
	_shaken = maxf(_shaken, 0.5)
	for side in 2:
		_swing(side, 0.25 + (0.35 + 0.4 * k) * sin(_time * 10.0 + side * 2.3 + _seed), 0.35 + 0.75 * k + 0.22 * sin(_time * 8.0 + side * 1.7), 0.55)


func _air() -> void:
	var k := clampf(_v.y / 5.0, -1.0, 1.0)
	_torso(Vector3(0, 0.95, 0), Basis(Vector3.RIGHT, -0.1), Basis(Vector3.RIGHT, -0.15), Basis(Vector3.RIGHT, -0.2 - 0.1 * k))
	_leg(0, Vector3(-0.1, 0.30 + 0.12 * k, -0.22), -0.3)
	_leg(1, Vector3(0.1, 0.16 + 0.05 * k, 0.16), -0.7)
	_swing(0, 0.5 + 0.7 * k, 0.55 - 0.3 * k, 0.7)
	_swing(1, 0.2 + 0.5 * k, 0.6 - 0.3 * k, 0.8)


## Over a railing: one hand down, legs swung past. Up a wall: both hands on the edge, then pushing down off it.
func _climb(t: float, high: bool) -> void:
	if high:
		var up := smoothstep(0.35, 0.75, t)
		_torso(Vector3(0, 0.92, 0.05), Basis(Vector3.RIGHT, -0.35 * up), Basis(Vector3.RIGHT, -0.5 * up), Basis(Vector3.RIGHT, -0.7 * up))
		var y := lerpf(1.95, 0.75, up)
		_arm(0, Vector3(-0.22, y, -0.32), Vector3(-0.6, -0.5, 0.6))
		_arm(1, Vector3(0.22, y, -0.32), Vector3(0.6, -0.5, 0.6))
		_leg(0, Vector3(-0.11, lerpf(0.2, 0.55, sin(t * PI)), lerpf(0.05, -0.3, up)), -0.4)
		_leg(1, Vector3(0.11, lerpf(0.1, 0.3, sin(t * PI)), 0.12), -0.8)
		return
	var k := sin(t * PI)
	_torso(Vector3(0.05 * k, 0.95, 0), Basis(Vector3.BACK, -0.35 * k) * Basis(Vector3.RIGHT, -0.5 * k), Basis(Vector3.RIGHT, -0.6 * k), Basis(Vector3.RIGHT, -0.7 * k))
	_arm(0, Vector3(-0.3, lerpf(0.95, 0.35, k), -0.25 + 0.5 * t))
	_swing(1, 0.9, 0.5, 0.6)
	_leg(0, Vector3(-0.02, 0.2 + 0.42 * k, -0.35 * k), -0.3)
	_leg(1, Vector3(0.2, 0.15 + 0.5 * k, 0.1 - 0.4 * k), -0.4)


## From an edge by the hands. Going sideways, one hand after the other.
func _hang(delta: float) -> void:
	var speed := absf(_v.x)
	_phase = fposmod(_phase + _v.x * delta / 0.7, 1.0)
	var moving := smoothstep(0.1, 0.6, speed)
	var sway := sin(_phase * TAU) * 0.12 * moving + sin(_time * 1.3) * 0.015
	_torso(Vector3(sway * 0.5, 0.9, 0.02), Basis(Vector3.BACK, -sway) * Basis(Vector3.RIGHT, 0.06), Basis(Vector3.BACK, -sway * 0.5), Basis(Vector3.RIGHT, -0.05))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var ph := fposmod(_phase + side * 0.5, 1.0)
		var go := lerpf(0.13, -0.13, ph / 0.65) if ph < 0.65 else lerpf(-0.13, 0.13, smoothstep(0.65, 1.0, ph))
		var up := sin((ph - 0.65) / 0.35 * PI) * 0.07 if ph > 0.65 else 0.0
		_arm(side, Vector3(s * 0.23 + go * moving, 1.9 / tall + up * moving, -0.34), Vector3(s * 0.7, -0.6, 0.5))
		_leg(side, Vector3(s * 0.1 - sway * 1.2, 0.16 + 0.1 * side + 0.05 * sin(_phase * TAU + side * PI) * moving, -0.2), -0.7, Vector3(s * 0.35, 0, -1))


## The sole against something at hip height. t: 0 .. 1, it lands halfway.
func _boot(t: float) -> void:
	var out := smoothstep(0.15, 0.48, t) * (1.0 - smoothstep(0.62, 1.0, t))
	var lift := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.7, 1.0, t))
	var back := 0.28 * out
	_torso(Vector3(0, 0.92, 0.10 * out), Basis(Vector3.RIGHT, back), Basis(Vector3.RIGHT, back), Basis(Vector3.RIGHT, back * 0.5))
	_leg(0, Vector3(-0.1, ANKLE, 0.08))
	_leg(1, Vector3(0.08, lerpf(ANKLE, 0.82, lift), lerpf(-0.05, -0.74, out)), 1.2 * lift, Vector3(0.1, 0.7, -1))
	_swing(0, 0.8 * lift, 0.5, 0.9)
	_swing(1, -0.4 * lift, 0.5, 0.9)


func _ladder(y: float) -> void:
	const GAP := 0.32
	_torso(Vector3(0, 0.93, 0.06), Basis(Vector3.RIGHT, -0.05), Basis(Vector3.RIGHT, -0.05), Basis())
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		# Each hand and foot holds a rung until it is two behind, then takes the next free one.
		var u := y / (GAP * 2.0) + side * 0.5
		var step := smoothstep(0.65, 1.0, fposmod(u, 1.0))
		var drop := (fposmod(u, 1.0) - step) * GAP * 2.0
		_arm(side, Vector3(s * 0.19, 1.62 - drop, -0.36 + 0.06 * sin(step * PI)), Vector3(s * 0.7, -0.8, 0.4))
		var v := u + 0.5
		var step2 := smoothstep(0.65, 1.0, fposmod(v, 1.0))
		_leg(side, Vector3(s * 0.11, ANKLE + 0.42 - (fposmod(v, 1.0) - step2) * GAP * 2.0, -0.26 + 0.1 * sin(step2 * PI)), 0.0, Vector3(s * 0.5, 0, -1))


func _swim(delta: float, under: bool, pitch: float) -> void:
	var speed := Vector2(_v.x, _v.z).length()
	_phase = fposmod(_phase + delta * lerpf(0.55, 0.9, smoothstep(0.5, 3.0, speed)), 1.0)
	var flat := smoothstep(0.4, 1.4, speed)
	var tip := -lerpf(0.15, 1.35, flat) + (pitch * 0.7 if under else 0.0)
	var b := Basis(Vector3.RIGHT, tip) * Basis(Vector3.UP, sin(_phase * TAU) * 0.35 * flat)
	_torso(Vector3(0, lerpf(0.98, 1.24, flat) + sin(_time * 2.0) * 0.03, 0.15 * flat), b, b, b)
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var a := (_phase + side * 0.5) * TAU
		if flat > 0.5:
			_swing(side, PI - a, 0.12, 0.5 + 0.5 * sin(a))
		else:
			_swing(side, 0.9 + 0.2 * sin(a), 0.7 + 0.25 * cos(a), 0.7)
		var kick := sin(a * (3.0 if flat > 0.5 else 1.0)) * lerpf(0.4, 0.22, flat)
		var hip := B.THIGH_L if side == 0 else B.THIGH_R
		_g[hip] = _g[B.HIPS] * Basis(Vector3.BACK, s * 0.12) * Basis(Vector3.RIGHT, kick + 0.1)
		_g[hip + 1] = _g[hip] * Basis(Vector3.RIGHT, -0.35 - 0.25 * absf(kick))
		_g[hip + 2] = _g[hip + 1] * Basis(Vector3.RIGHT, -0.8)


func _rest(lean: bool) -> void:
	var b := sin(_time * 1.5) * 0.01
	if lean:
		_torso(Vector3(0, 0.88, 0.16), Basis(Vector3.RIGHT, -0.25), Basis(Vector3.RIGHT, -0.45), Basis(Vector3.RIGHT, -0.55 + b))
		_leg(0, Vector3(-0.1, ANKLE, 0.0))
		_leg(1, Vector3(0.12, ANKLE + 0.02, 0.28), -0.5)
		_arm(0, Vector3(-0.16, 1.1, -0.36), Vector3(-0.8, -0.5, 0.2))
		_arm(1, Vector3(0.16, 1.1, -0.36), Vector3(0.8, -0.5, 0.2))
		return
	_torso(Vector3(0, 0.56, 0.05), Basis(Vector3.RIGHT, 0.12), Basis(Vector3.RIGHT, 0.08), Basis(Vector3.RIGHT, -0.05 + b))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		_leg(side, Vector3(s * 0.15, ANKLE, -0.42), 0.0, Vector3(s * 0.2, 1, -0.6))
		_arm(side, Vector3(s * 0.13, 0.66, -0.3), Vector3(s * 0.8, -0.5, 0.4))


## In a car, or on the way: t 0 stands beside it .. 1 seated. wheel, for whoever drives: {at, tilt, radius, turn, gear}
## in our own space.
## Someone else has them by the collar. t: s since the door flew open.
func _tug(t: float) -> void:
	var take := smoothstep(0.12, 0.4, t)
	var pull := smoothstep(0.45, 0.85, t)
	var lean := lerpf(-0.55 * take, 0.22, pull)
	_torso(Vector3(0, 0.9, 0.16 * pull), Basis(Vector3.RIGHT, lean * 0.5), Basis(Vector3.RIGHT, lean), Basis(Vector3.RIGHT, lean))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		_arm(side, Vector3(s * 0.2, lerpf(0.95, 1.12, take), lerpf(lerpf(-0.2, -0.72, take), -0.22, pull)), Vector3(s, -0.7, 0.3))
		_leg(side, Vector3(s * 0.15, ANKLE, 0.24 * pull if side == 0 else -0.28), 0.0, Vector3(s * 0.2, 0, -1))


## At the door of somebody else's car: the handle, a slim jim down the window, an elbow through it.
## At a wheel, a plate, the filler: one knee down, both hands busy in front.
func _kneel() -> void:
	var turn := sin(_time * 3.4)
	_torso(Vector3(0, 0.50, 0.10), Basis(Vector3.RIGHT, -0.12), Basis(Vector3.RIGHT, -0.32) * Basis(Vector3.UP, 0.08 * turn), Basis(Vector3.RIGHT, -0.30) * Basis(Vector3.UP, 0.10 * turn))
	_arm(0, Vector3(-0.13, 0.60 - 0.03 * turn, -0.42), Vector3(-0.9, -0.6, 0.3))
	_arm(1, Vector3(0.13 + 0.03 * turn, 0.62 + 0.05 * turn, -0.44), Vector3(0.9, -0.5, 0.3))
	_leg(0, Vector3(-0.15, ANKLE, -0.24), 0.0, Vector3(-0.35, 0.3, -1))
	_leg(1, Vector3(0.14, ANKLE + 0.02, 0.46), -0.7, Vector3(0.15, -0.5, -1))


func _break_in(what: int, t: float) -> void:
	if what == 12:
		var back := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.42, 0.55, t))
		var hit := smoothstep(0.42, 0.55, t) * (1.0 - smoothstep(0.65, 0.95, t))
		var turn := Basis(Vector3.UP, 0.7 * back - 0.9 * hit)
		_torso(Vector3(0, 0.92, -0.05 * hit), Basis(Vector3.UP, 0.25 * back - 0.4 * hit), turn, turn)
		_arm(0, Vector3(-0.24, 1.15, -0.15), Vector3(-0.8, -0.6, 0.2))
		_arm(1, Vector3(0.05, 1.32, -0.16 + 0.12 * back - 0.1 * hit), Vector3(0.5, 0.1, -1.0) if hit > back else Vector3(1, -0.2, 0.3))
	else:
		var jig := 0.035 * sin(_time * 5.2) if what == 11 else 0.0
		var pull := sin(clampf(t, 0.0, 1.0) * PI) if what != 11 else 0.0
		_torso(Vector3(0, 0.9, 0.05 * pull), Basis(Vector3.RIGHT, -0.1), Basis(Vector3.RIGHT, -0.22 if what == 11 else -0.12), Basis(Vector3.RIGHT, -0.25))
		_arm(1, Vector3(0.12, 1.18 + jig, -0.44) if what == 11 else Vector3(0.12, 0.95, -0.5 + 0.1 * pull), Vector3(1, -0.7, 0.3))
		_arm(0, Vector3(-0.16, 1.12, -0.42) if what == 11 else Vector3(-0.26, 0.85, -0.05), Vector3(-1, -0.7, 0.3))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		_leg(side, Vector3(s * 0.14, ANKLE, 0.12 if side == 0 else -0.14), 0.0, Vector3(s * 0.2, 0, -1))


## room: m from the floor to the roof lining. Whoever is too tall for it slides down and leans back.
## Whoever sits in a car hangs in the belt when it brakes and leans out of the bends. Without a belt a crash takes them much further.
func _hangs(delta: float, look: Dictionary) -> void:
	_sat = _sat + delta if float(look.way) >= 1.0 and not bool(look.aiming) else 0.0
	var on := float(look.way) >= 1.0 and not bool(look.aiming) and bool(look.get("belt", _sat >= float(look.get("click", 4.0))))
	var goes: Vector3 = look.get("goes", Vector3.ZERO)
	if _went != Vector3.INF and delta > 0.0:
		var dv := Basis(Vector3.UP, -float(look.yaw)) * (goes - _went).limit_length(16.0)
		_swayv += Vector2(dv.z, -dv.x) * 1.7
	_went = goes
	var dt := minf(delta, 0.04)
	_swayv += (-_sway * 81.0 - _swayv * 13.0) * dt
	_sway += _swayv * dt
	var most := 0.6 if on else 1.0
	if _sway.x > most or _sway.x < -0.12:
		_swayv.x = 0.0
	_sway = Vector2(clampf(_sway.x, -0.12, most), clampf(_sway.y, -0.45, 0.45))
	if on and _belt == null:
		_belt = Node3D.new()
		for i in 2:
			var part := MeshInstance3D.new()
			part.mesh = BELT
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_belt.add_child(part)
		skel.add_child(_belt)
	if _belt != null:
		_belt.visible = on
		_belt_left = bool(look.get("left", true))


## From above the shoulder by the door to the other hip.
func _buckle() -> void:
	var s := -1.0 if _belt_left else 1.0
	var from: Array[Vector3] = [_at[B.CHEST] + _g[B.CHEST] * Vector3(s * 0.15, 0.21, -0.06), _at[B.CHEST] + _g[B.CHEST] * Vector3(s * 0.03, 0.04, -0.185),
		_at[B.HIPS] + _g[B.HIPS] * Vector3(-s * 0.14, 0.08, -0.135)]
	for i in 2:
		var part: Node3D = _belt.get_child(i)
		var way := from[i + 1] - from[i]
		var x := way.cross(_g[B.CHEST] * Vector3.FORWARD).normalized()
		part.transform = Transform3D(Basis(x, way * 1.04, x.cross(way).normalized()), (from[i] + from[i + 1]) * 0.5)


func _ride(delta: float, t: float, wheel: Dictionary, room: float, perch: float = 0.0) -> void:
	var k := smoothstep(0.3, 0.95, t)
	var duck := sin(clampf((t - 0.15) / 0.8, 0.0, 1.0) * PI)
	var over := maxf(0.25 + SITTING - room, 0.0)
	var down := minf(over, 0.09)
	var lean := lerpf(0.0, maxf(0.16, acos(clampf(1.0 - (over - down) / SITTING, 0.85, 1.0))), k) - 0.75 * duck
	var tip := func(a: float) -> Basis: return Basis(Vector3.BACK, -_out * a - _sway.y * a * 1.4) * Basis(Vector3.RIGHT, -_sway.x * a * 1.4)      # over the sill, shoulders and head in the wind
	_torso(Vector3(_out * 0.2, lerpf(0.93, 0.25 - down, k) + absf(_out) * 0.05, 0.02), tip.call(0.3) * Basis(Vector3.RIGHT, lean * 0.6), tip.call(0.65) * Basis(Vector3.RIGHT, lean * 0.9), tip.call(0.6) * Basis(Vector3.RIGHT, lean + 0.01 * sin(_time * 1.5)))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		# One leg goes in first.
		var u := smoothstep(0.25, 0.7, t) if side == 0 else smoothstep(0.5, 0.95, t)
		var foot := Vector3(s * 0.11, ANKLE, 0.0).lerp(Vector3(s * (0.12 + 0.12 * perch), ANKLE + 0.03 - perch, -0.70 + 0.55 * perch), u)
		foot.y += 0.28 * sin(u * PI)
		_leg(side, foot, 0.45 * u, Vector3(s * 0.25, 1, -0.5))
		if wheel.is_empty() or t < 0.8:
			var lap := _at[B.HIPS] + Vector3(s * 0.13, 0.1, -0.26)
			var reach := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.3, 0.55, t))
			_arm(side, (_at[B.ARM_L if side == 0 else B.ARM_R] + Vector3(s * 0.08, -0.5, 0)).lerp(Vector3(0.0, 0.95, -0.42), reach).lerp(lap, k), Vector3(s * 0.8, -0.6, 0.4))
			continue
		var on := smoothstep(0.8, 1.0, t)
		var a := clampf(float(wheel.turn), -1.15, 1.15)      # past that it slides through the hands
		var at := Basis(Vector3.RIGHT, -float(wheel.tilt)) * (Vector3(cos(a - s * 0.12), -sin(a - s * 0.12), 0.12) * s * float(wheel.radius))
		at = (wheel.at as Vector3) + at
		if wheel.has("grips"):
			at = wheel.grips[side]
		if side == 1:
			if int(wheel.gear) != _gear:
				_gear = int(wheel.gear)
				_lever = 0.38 if wheel.has("lever") else 0.0
			_lever = maxf(_lever - delta, 0.0)
			if _lever > 0.0 and wheel.has("lever"):
				at = at.lerp(wheel.lever, sin(_lever / 0.38 * PI))
		_arm(side, (_at[B.HIPS] + Vector3(s * 0.13, 0.1, -0.26)).lerp(at, on), Vector3(s * 0.7, -1, 0.3))


## rad a rider bends forward until the arms reach the bars. The view in first person bends as far (chase.gd).
static func bend(hips: Vector3, bars: Vector3, tuck: float) -> float:
	for i in 8:
		var arm := Vector3(0, hips.y + cos(tuck) * 0.47, hips.z - sin(tuck) * 0.47)
		if arm.distance_to(Vector3(0, bars.y, bars.z)) < 0.47 or tuck > 1.15:
			break
		tuck += 0.06
	return tuck


## On a bike, or getting on. b: src/view/fleet.gd _straddle().
func _astride(delta: float, b: Dictionary) -> void:
	var k := smoothstep(0.35, 1.0, float(b.k))
	var stands := bool(b.stands)
	var behind := int(b.seat) > 0
	_foot = move_toward(_foot, 1.0 if bool(b.slow) and not behind and not stands else 0.0, delta * 4.5)
	var pedals := absf((b.feet[0] as Vector3).y - (b.feet[1] as Vector3).y) > 0.001
	var reach := float(b.reach)
	var up := 0.12 if pedals and absf(reach) > 0.3 else 0.0      # out of the saddle
	var hips := Vector3(0.05 * float(b.lean), (0.90 if stands else 0.33) + up, 0.02 + (-0.10 if stands else 0.0) - reach * (0.16 if not stands else 0.06))
	hips = Vector3(0, 0.93, 0.02).lerp(hips, k)
	var tuck := float(b.tuck) * (1.0 - 0.25 * _foot) + 0.12 * reach
	if behind:
		tuck = 0.12
	# As far down as the arms need to get there.
	var hands: Array = b.hands
	var far := ((hands[0] as Vector3) + (hands[1] as Vector3)) * 0.5
	if not behind:
		tuck = bend(hips, far, tuck)
	var a := lerpf(0.25 * sin(k * PI), tuck, k)
	var roll := Basis(Vector3.BACK, 0.25 * float(b.lean) * k)
	_torso(hips, roll * Basis(Vector3.RIGHT, -a * 0.55), roll * Basis(Vector3.RIGHT, -a * 0.95), roll * Basis(Vector3.RIGHT, -a * 1.08 + 0.01 * sin(_time * 1.5)))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var peg: Vector3 = b.feet[side]
		if behind:
			peg = Vector3(s * 0.20, peg.y + 0.06, (b.feet[side] as Vector3).z * 0.3 + 0.06)
		if stands:
			peg = Vector3(s * 0.04, 0.0, -0.10 if side == 0 else 0.13)
		var foot := peg + Vector3(s * 0.02, ANKLE + 0.02 if not stands else ANKLE, 0.06)
		if side == 0:
			foot = foot.lerp(Vector3(-0.27, float(b.ground) + ANKLE + 0.27 * absf(sin(minf(float(b.lean), 0.0))) * 0.5, -0.06), smoothstep(0.0, 1.0, _foot))
		var u := smoothstep(0.35, 0.95, float(b.k)) if side == 1 else smoothstep(0.6, 1.0, float(b.k))
		foot = Vector3(s * 0.11, ANKLE, 0.0).lerp(foot, u)
		foot += Vector3(0, 0.55, 0.30) * sin(u * PI) * (1.0 if side == 1 and not stands else 0.1)      # over the back
		_leg(side, foot, 0.12 * u, Vector3(s * (0.22 if not pedals else 0.05), 0.35, -1.0))
		if behind:
			_arm(side, _at[B.HIPS] + Vector3(s * lerpf(0.2, 0.10, k), 0.14, -0.30 * k), Vector3(s, -0.5, 0.3))
			continue
		var on := smoothstep(0.0, 0.35, float(b.k))
		_arm(side, (_at[B.HIPS] + Vector3(s * 0.2, -0.05, -0.05)).lerp((hands[side] as Vector3) + Vector3(0, 0.02, 0.02), on), Vector3(s * 0.8, -0.55, 0.35))


func _prone(delta: float) -> void:
	var speed := Vector2(_v.x, _v.z).length()
	_phase = fposmod(_phase + speed * delta / 0.9, 1.0)
	var b := Basis(Vector3.RIGHT, -PI * 0.5 + 0.02)
	_roll_t = _roll_t + delta if burns else 0.0
	_roll = sin(_roll_t * 3.4) * 2.9 if burns else move_toward(_roll, 0.0, delta * 5.0)
	if absf(_roll) > 0.02:
		_rolls(b)
		return
	_torso(Vector3(0, 0.15, 0.35), b, b * Basis(Vector3.RIGHT, 0.12), b * Basis(Vector3.RIGHT, 0.32))
	var moving := smoothstep(0.05, 0.4, speed)
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var c := cos((_phase + side * 0.5) * TAU) * 0.16 * moving
		_arm(side, Vector3(s * 0.2, 0.05, -0.42 + c), Vector3(s, 0.0, 0.3))
		_leg(side, Vector3(s * (0.16 + 0.1 * maxf(-c, 0.0)), 0.08, 1.12 + c), -1.3, Vector3(s, -0.2, 0))


## On their back in a bed, the head on a pillow behind them.
func _supine() -> void:
	var b := Basis(Vector3.RIGHT, PI * 0.5 - 0.02)
	var breath := sin(_time * 1.3) * 0.012
	_torso(Vector3(0, 0.12, 0.10), b, b * Basis(Vector3.RIGHT, -0.05), b * Basis(Vector3.RIGHT, -0.14 + breath))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		_arm(side, Vector3(s * 0.21, 0.13 + breath, 0.06), Vector3(s, -0.1, 0.0))
		_leg(side, Vector3(s * 0.11, 0.09, -0.74), 1.2, Vector3(s * 0.2, 1, 0))


## Over and over, arms in, as far sideways as it turns them.
func _rolls(b: Basis) -> void:
	var r := Basis(Vector3.BACK, _roll)
	var mid := Vector3(-_roll * 0.17, 0.18, 0.0)
	_torso(mid + Vector3(0, 0, 0.35), r * b, r * b * Basis(Vector3.RIGHT, 0.05), r * b * Basis(Vector3.RIGHT, 0.10))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		_arm(side, _at[B.CHEST] + r * Vector3(-s * 0.05, -0.17, 0.02), r * Vector3(s, -0.2, 0.6))
		_leg(side, mid + r * Vector3(s * 0.08, -0.02, 1.12), -1.3, r * Vector3(s * 0.3, -1, 0))


## Both hands beat at what burns.
func _beats() -> void:
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var u := sin(_time * 15.0 + side * PI)
		_arm(side, _at[B.CHEST] + _g[B.CHEST] * Vector3(s * (0.10 + 0.10 * maxf(u, 0.0)), -0.12 + 0.20 * sin(_time * 4.1 + side), -0.20 - 0.16 * maxf(u, 0.0)), Vector3(s, -0.4, 0.2))


# ------------------------------------------------------------------------------------------------------ guns in hand
## Long guns across the back, muzzle over the left shoulder and the second one the other way; a pistol at the right hip.
func _sling(look: Dictionary) -> void:
	var id := String(look.get("back", ""))
	var kit: PackedByteArray = look.get("back_kit", PackedByteArray())
	if id != _slung_gun or kit != _slung_kit:
		_slung_gun = id
		_slung_kit = kit
		_slung = _strap(_slung, id, kit, "chest", Transform3D(Basis(Vector3.BACK, 0.62) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.1, -0.16, 0.19)))
	var two := String(look.get("back_two", ""))
	kit = look.get("back_two_kit", PackedByteArray())
	if two != _slung_two or kit != _slung_two_kit:
		_slung_two = two
		_slung_two_kit = kit
		_second = _strap(_second, two, kit, "chest", Transform3D(Basis(Vector3.BACK, -0.62) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, -0.18, 0.24)))
	var hip := bool(look.get("hip", false))
	if hip != _hip_shows:
		_hip_shows = hip
		_hip = _strap(_hip, "harbor_9" if hip else "", PackedByteArray(), "hips", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.2), Vector3(0.225, 0.0, 0.02)))


func _strap(old: MeshInstance3D, id: String, kit: PackedByteArray, bone: String, how: Transform3D) -> MeshInstance3D:
	if old != null:
		old.get_parent().queue_free()
	if id == "":
		return null
	var on := BoneAttachment3D.new()
	skel.add_child(on)
	on.bone_name = bone
	var m := MeshInstance3D.new()
	m.mesh = GunMesh.of(id, kit)
	m.transform = how
	on.add_child(m)
	return m


## ours: with everything on it that moves.
func hold(id: String, kit: PackedByteArray = PackedByteArray(), ours: bool = false) -> void:
	if id == gun and kit == gun_kit:
		return
	if id != gun:
		_up = 0.0
	var turned := rig.magnify if rig != null and id == gun else 0
	gun = id
	gun_kit = kit
	rig = null
	_torch = null
	if _held != null:
		_held.queue_free()
		_held = null
		for h: int in [B.HAND_L, B.HAND_R]:
			skel.set_bone_pose_scale(h, Vector3.ONE)
	if gun != "":
		if ours:
			rig = GunRig.new(gun, kit)
			rig.turn(turned)
			_held = rig
		else:
			var m := MeshInstance3D.new()
			m.mesh = GunMesh.of(gun, kit)
			_held = m
		add_child(_held)
	_buckled()


## The pistol is in its holster or in their hand.
func _buckled() -> void:
	for i in _duty.size():
		_duty[i].visible = (i == 1) == (gun != "")


## The lamp under somebody else's barrel.
func _shine(on: bool) -> void:
	if on and _torch == null:          # whether there is one on it was asked where they stand: Players.looks()
		_torch = SpotLight3D.new()
		_torch.light_color = Color(0.92, 0.96, 1.0)
		_torch.light_energy = 7.0
		_torch.spot_range = 26.0
		_torch.spot_angle = 19.0
		_torch.distance_fade_enabled = true
		_torch.distance_fade_begin = 60.0
		_torch.position = Guns.vec(Guns.row(gun, gun_kit).muzzle)
		_held.add_child(_torch)
	if _torch != null:
		_torch.visible = on
		_torch.basis = Basis.IDENTITY
		if on and is_inside_tree() and (_torch.global_basis * Vector3.FORWARD).y < -0.45:
			# On the run the gun hangs down: they hold the light up all the same.
			_torch.global_basis = global_basis.orthonormalized() * Basis(Vector3.RIGHT, -0.12)


## Nobody sees our own shoulder: it comes along when the arm is too short for a long gun, instead of the hand letting go.
func _shoulder(first: int, hand: Vector3) -> void:
	var way := hand - _at[first]
	var over := way.length() - (ARM + FORE) * 0.95
	if over > 0.0:
		_at[first] += way.normalized() * minf(over, 0.4)


## Through our own eyes: the gun where src/view/gun_feel.gd wants it in front of the camera, and the arms after it. After
## the camera has its place for this frame. eye: the camera, in the space above us.
func in_eyes(eye: Transform3D, place: Transform3D, a: Arms) -> void:
	if rig == null or not rig.visible or rig.g.get("slot", "") == "melee":
		return
	var e := (transform.affine_inverse() * eye).orthonormalized()
	var at := e * place
	rig.transform = at
	rig.settle()
	var g := rig.g
	var long := String(g.slot) == "long"
	_shoulders = true
	_at[B.ARM_L] = e * Vector3(-0.19, -0.20, 0.03)
	_at[B.ARM_R] = e * Vector3(0.19, -0.21, 0.05)
	# The right hand is on the grip, but for the bolt.
	var grip := Vector3(0.006, -0.028, 0.075)
	if long and String(Guns.Kit.part_in(gun, gun_kit, "stock")) in STRAIGHT:
		grip = Vector3(0.012, -0.055, 0.095)
	var bolt := rig.bolting()
	if bolt > 0.0:
		grip = grip.lerp(Vector3(0.07, float(g.muzzle[1]) - 0.02, 0.10 + 0.05 * bolt), smoothstep(0.0, 0.35, bolt))
	_shoulder(B.ARM_R, at * grip)
	_arm(1, at * grip, e.basis * Vector3(0.75, -1.0, 0.15))
	_g[B.HAND_R] = _along(at.basis * Vector3(-0.1, 0.35, -1.0), at.basis.y)
	var hold_ := Guns.vec(g.off) + (Vector3(-0.022, -0.045, 0.05) if long else Vector3(-0.012, -0.03, 0.085))
	hold_.z += 0.095 * rig.pumped()
	var done := a.loaded()
	if done >= 0.0:
		var belt := at.affine_inverse() * (e * Vector3(-0.16, -0.42, -0.16))
		var well := Vector3(-0.015, -0.10, float(Guns.Kit.slot(gun, "mag").get("at", [0, -0.1])[1]) + 0.03) if Guns.Kit.has(gun) else Vector3(-0.02, -0.06, -0.09)
		if bool(g.get("by_one", false)):
			well = Vector3(-0.01, -0.02, -0.10)
			hold_ = well.lerp(belt, 0.5 + 0.5 * cos(done * TAU))
		else:
			var gone := smoothstep(0.10, 0.30, done) - smoothstep(0.46, 0.66, done)
			hold_ = hold_.lerp(well, smoothstep(0.0, 0.10, done) * (1.0 - smoothstep(0.86, 1.0, done))).lerp(belt, gone)
			if a.empty:
				hold_ = hold_.lerp(Vector3(-0.03, float(g.muzzle[1]) + 0.015, 0.03), smoothstep(0.72, 0.78, done) * (1.0 - smoothstep(0.92, 0.98, done)))
	_shoulder(B.ARM_L, at * hold_)
	_arm(0, at * hold_, e.basis * Vector3(-0.75, -1.0, 0.1))
	if done < 0.0:                     # palm under it, thumb along our side
		_g[B.HAND_L] = _along(at.basis * Vector3(0.22, 0.34, -1.0), at.basis * Vector3(-0.7, 0.7, 0.0)) if long else _along(at.basis * Vector3(0.5, 0.35, -1.0), at.basis.y)
	var c := _g[B.CHEST].inverse()
	for side in 2:
		var first := B.ARM_L if side == 0 else B.ARM_R
		skel.set_bone_pose_position(first, c * (_at[first] - _at[B.CHEST]))
		skel.set_bone_pose_rotation(first, (c * _g[first]).get_rotation_quaternion())
		for i: int in [first + 1, first + 2]:
			skel.set_bone_pose_rotation(i, (_g[i - 1].inverse() * _g[i]).get_rotation_quaternion())


## The mouth of the gun, in the space above us. INF with nothing in hand.
func muzzle() -> Vector3:
	return transform * (_held.transform * Guns.vec(Guns.row(gun, gun_kit).muzzle)) if _held != null else Vector3.INF


func kick(id: String) -> void:
	_up = 1.0
	_jolt = minf(_jolt * 0.4 + 0.5 + float((Guns.row(id, gun_kit).kick as Array)[0]) * 0.2, 1.6)
	if rig != null:
		rig.fire()


## At somebody on the ground: back, through, and home again.
func boot() -> void:
	_boots = 0.0


func boots() -> bool:
	return _boots < 0.5


func _stamp(t: float) -> void:
	var u := t / 0.5
	var back := smoothstep(0.0, 0.28, u) * (1.0 - smoothstep(0.28, 0.42, u))
	var out := smoothstep(0.28, 0.44, u) * (1.0 - smoothstep(0.62, 1.0, u))
	_leg(0, Vector3(-0.09, ANKLE, 0.03))
	_leg(1, Vector3(0.09, ANKLE + 0.16 * back + 0.16 * out, 0.42 * back - 0.80 * out), -0.6 * back + 0.25 * out, Vector3(0.1, 0.4, -1))
	_swing(0, 0.7 * out - 0.3 * back, 0.35, 0.6)
	_swing(1, -0.5 * out + 0.4 * back, 0.35, 0.5)


func heave() -> void:
	_heave = 0.0
	_swayed = -1.0 if randf() < 0.5 else 1.0


## Both arms out with somebody at the end of them, then after them.
func _throw(delta: float) -> void:
	_heave += delta
	var out := smoothstep(0.0, 0.10, _heave) * (1.0 - smoothstep(0.34, 0.62, _heave))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var shoulder := _at[B.ARM_L if side == 0 else B.ARM_R]
		var to := shoulder + _g[B.CHEST] * Vector3(-s * 0.05 + _swayed * 0.10 * out, lerpf(-0.10, 0.10, smoothstep(0.05, 0.3, _heave)), -0.30 - 0.26 * out)
		_arm(side, to, Vector3(s, -0.7, 0.2))


func swing() -> void:
	_swing_t = 0.0
	_fists = 0 if _guard <= 0.0 else _fists + 1
	_guard = 1.6


## How far a punch is out: a little back first, then fast, and slower home again.
func _reach_of(t: float) -> float:
	return -0.22 * sin(clampf(t / 0.16, 0.0, 1.0) * PI) + smoothstep(0.12, 0.38, t) * (1.0 - smoothstep(0.46, 1.0, t))


## rad the shoulders turn into a blow, + = to the left.
func _behind_it() -> float:
	if _swing_t >= 1.0:
		return 0.0
	return _reach_of(_swing_t) * (0.62 if gun != "" or _fists % 3 == 2 else 0.42) * (1.0 if gun != "" or _fists % 2 == 0 else -1.0)


## dir: the way the hit pushes, in the space above us. strong: 1 = a hit that takes 40 health. The part that was hit is
## thrown and springs back; the pose underneath goes on.
## twist: a fist from the side also turns the head, + = to the left as seen by whoever threw it.
func flinch(dir: Vector3, strong: float, zone: int, fatal: bool = false, twist: float = 0.0) -> void:
	_push = Vector3(dir.x, 0.0, dir.z).normalized() * strong
	_push_zone = zone
	_push_s = 0.6
	_hurt_dead = fatal
	if strong >= 0.45:    # they feel that for a while
		_sore = [64, 32, 32, 4, 8, 1, 2][zone]
		_sore_s = 14.0 + 26.0 * strong
	if doll != null:                   # down already: what was hit jumps
		var at := doll.p[(HIT_POINTS[zone] as Array)[0]]
		doll.poke(at, _push * 1.8, 0.45)
		doll.alive = doll.alive and not fatal
		return
	var d := basis.transposed() * _push
	for r: Array in (react.jerk as Dictionary)[ZONES[zone]]:
		var i := Mesh_.NAMES.find(String(r[0]))
		# What stands up tips the way it's pushed, what hangs swings that way.
		var lever := Vector3.UP if i <= B.HEAD else Vector3.DOWN
		_offv[i] = (_offv[i] + lever.cross(d) * float(r[1]) * sqrt(float(react.spring)) * 1.9).limit_length(32.0)
	if twist != 0.0:
		var turn := Vector3.UP * twist * (13.0 if zone == 0 else 4.0)
		_offv[B.HEAD] = (_offv[B.HEAD] + turn).limit_length(32.0)
		_offv[B.CHEST] += turn * 0.3
	_shaken = 1.2


## How the last punch travels: + = to the left of whoever throws it. 0 with something in hand.
func from_the_side() -> float:
	if gun != "" or _swing_t >= 1.0:
		return 0.0
	return 1.0 if _fists % 3 == 2 else (0.25 if _fists % 2 == 0 else -0.25)


func _spring(delta: float) -> void:
	if _shaken <= 0.0:
		return
	_shaken -= delta
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.0167)
		left -= dt
		for i in B.size():
			if _off[i] != Vector3.ZERO or _offv[i] != Vector3.ZERO:
				_offv[i] += (-_off[i] * float(react.spring) - _offv[i] * float(react.damp)) * dt
				_off[i] = (_off[i] + _offv[i] * dt).limit_length(1.1)
	if _shaken <= 0.0:
		_off.fill(Vector3.ZERO)
		_offv.fill(Vector3.ZERO)


# ------------------------------------------------------------------------------------------------- falling, getting up
const ZONES := ["head", "chest", "belly", "arm_l", "arm_r", "leg_l", "leg_r"]
const HIT_POINTS := {0: [Ragdoll.P.HEAD], 1: [Ragdoll.P.NECK, Ragdoll.P.SH_L, Ragdoll.P.SH_R], 2: [Ragdoll.P.HIPS, Ragdoll.P.HP_L, Ragdoll.P.HP_R], 3: [Ragdoll.P.SH_L, Ragdoll.P.EL_L], 4: [Ragdoll.P.SH_R, Ragdoll.P.EL_R],
	5: [Ragdoll.P.KN_L, Ragdoll.P.HP_L], 6: [Ragdoll.P.KN_R, Ragdoll.P.HP_R]}


## From the pose of this moment into a ragdoll, with the speed they had and the push of whatever did it.
func _let_go(look: Dictionary) -> void:
	if _at[B.HIPS] == Vector3.ZERO:
		_rise(0.0)                     # first seen lying: they lie
		_hurt_dead = true
		_at_rest = true
		_push_s = 0.0
	var here := get_parent_node_3d().global_transform * transform if is_inside_tree() else transform
	var pts := PackedVector3Array([_at[B.HIPS], _at[B.NECK], _at[B.HEAD] + _g[B.HEAD] * Vector3(0, 0.12, 0), _at[B.ARM_L], _at[B.ARM_R], _at[B.FORE_L], _at[B.FORE_R], _at[B.HAND_L], _at[B.HAND_R],
		_at[B.THIGH_L], _at[B.THIGH_R], _at[B.SHIN_L], _at[B.SHIN_R], _at[B.FOOT_L], _at[B.FOOT_R]])
	var push: Dictionary = {}
	if _push_s > 0.0:
		for i: int in HIT_POINTS[_push_zone]:
			push[i] = _push * 2.3 + Vector3.UP * 0.5 * _push.length()
		push[Ragdoll.P.HEAD] = (push.get(Ragdoll.P.HEAD, Vector3.ZERO) as Vector3) + _push * 0.6
	# The feet stay behind and the rest goes on: whoever falls while moving falls that way.
	var speed: Vector3 = (look.vel as Vector3) * Vector3(1, 0, 1)
	for i: Array in [[Ragdoll.P.AN_L, -0.75], [Ragdoll.P.AN_R, -0.75], [Ragdoll.P.KN_L, -0.4], [Ragdoll.P.KN_R, -0.4], [Ragdoll.P.HEAD, 0.2], [Ragdoll.P.NECK, 0.2]]:
		push[i[0]] = (push.get(i[0], Vector3.ZERO) as Vector3) + speed * float(i[1])
	var dead := _hurt_dead and _push_s > 0.0
	doll = Ragdoll.new()
	doll.own = _own
	doll.alive = not dead and not (_at_rest and _hurt_dead) and cold <= 0.0
	if cold > 0.0:
		doll.age = Ragdoll.Reflex.DYING     # like a sack
	doll.wound = _push_zone if _push_s > 0.0 and _push.length() > 0.0 else -1
	doll.start(here * pts, (look.vel as Vector3) * 0.9, push, react.limp, float(react.last if dead else react.brace), get_world_3d().direct_space_state if is_inside_tree() else null)


## Comes into view from the crowd: in step, and lying the way they lay there.
func enter(phase: float, on_back: bool) -> void:
	_phase = phase
	_face_up = on_back


## From the rest pose to where the bone is now, both in our own space.
func bone(b: int) -> Transform3D:
	return Transform3D(_g[b], _at[b] - _g[b] * Mesh_.REST[b])


## Where a hand is, in our own space. side: 0 left.
## A fishing rod in the right hand, the left at the reel. eye: how high ours are, or 0. x: what src/world/fishing.gd shares of the line.
func _angles(x: Array, eye: float) -> void:
	var fights := int(x[2]) == 2
	var up := 0.10 * float(x[3]) if fights else 0.14 if int(x[2]) == 3 else 0.0
	var at := _at[B.ARM_R] + Vector3(-0.07, -0.24 + up, -0.30 + up * 0.5)
	if eye > 0.0:                      # through our own eyes: where we see it
		at = Vector3(0.20, eye - 0.40 + up * 0.5, -0.46)
	_arm(1, at, Vector3(0.8, -1, 0.2))
	var turn := _time * (9.0 if fights else 0.0)
	_arm(0, at + Vector3(-0.07, 0.13, 0.0) + Vector3(0.0, cos(turn), sin(turn)) * (0.045 if fights else 0.0), Vector3(-0.8, -1, 0.1))


func hand_at(side: int) -> Vector3:
	return _at[B.HAND_L if side == 0 else B.HAND_R] + Vector3(0, -0.10, 0)


func phase() -> float:
	return _phase


## m/s along the ground, as drawn.
func pace() -> float:
	return Vector2(_v.x, _v.z).length()


## 0 upright .. 1 down on their heels.
func crouched() -> float:
	return _low


func on_back() -> bool:
	return doll.on_back() if doll != null else _face_up


func shift(by: Vector3) -> void:
	if doll != null:
		doll.shift(by)


## The middle of somebody who falls or lies there, in the space we are drawn in. INF: they don't.
func fallen() -> Vector3:
	if doll == null:
		return Vector3.INF
	return get_parent_node_3d().global_transform.affine_inverse() * doll.p[Ragdoll.P.HIPS].lerp(doll.p[Ragdoll.P.NECK], 0.4)


func _lie(delta: float) -> void:
	var up := get_parent_node_3d().global_transform
	doll.held = held
	doll.update(delta, get_world_3d().direct_space_state, up * position)
	doll.bones(_g)
	var mine := (up * transform).affine_inverse()
	for i in B.size():
		_g[i] = mine.basis * _g[i]
	_at[B.HIPS] = mine * doll.p[Ragdoll.P.HIPS]
	if _held != null:
		_held.visible = false
	hold("")
	_blend = 1.0
	_shaken = 0.0
	_apply()


## Turns us to where the doll lies, so that the way up starts from there.
func _lay_there(yaw: float) -> void:
	var t := doll.trunk()
	_face_up = doll.on_back()
	var way := t.y * Vector3(1, 0, 1)
	var facing := atan2(-way.x, -way.z) if not _face_up else atan2(way.x, way.z)
	_turn = angle_difference(yaw, facing)
	var back := Basis(Vector3.UP, -_turn)
	_from[B.HIPS] = Quaternion(back) * _from[B.HIPS]
	_from_hips = back * _from_hips


## Seconds of the way up as poses: [when, hips height, hips forward, lean of the trunk (+ = back), feet forward left and
## right, hands on the ground 0..1].
const UP_FRONT := [[0.0, 0.15, 0.0, -1.5, -0.8, -0.8, 1.0], [0.3, 0.34, -0.12, -1.15, -0.55, -0.6, 1.0], [0.6, 0.5, -0.05, -0.75, 0.22, -0.42, 0.5], [0.85, 0.8, 0.0, -0.3, 0.12, -0.2, 0.0], [1.0, 0.92, 0.0, 0.0, 0.0, 0.0, 0.0]]
const UP_BACK := [[0.0, 0.14, 0.0, 1.5, 0.75, 0.7, 0.0], [0.28, 0.14, 0.0, 0.25, 0.6, 0.5, 1.0], [0.55, 0.36, 0.1, -0.7, 0.28, 0.1, 0.8], [0.82, 0.76, 0.02, -0.4, 0.14, -0.08, 0.0], [1.0, 0.92, 0.0, 0.0, 0.0, 0.0, 0.0]]


func _rise(t: float) -> void:
	if _sore != 0:                     # stays on all fours for a breath, then the rest
		t = remap(t, 0.0, 0.3, 0.0, 0.5) if t < 0.3 else (remap(t, 0.3, 0.68, 0.5, 0.6) if t < 0.68 else remap(t, 0.68, 1.0, 0.6, 1.0))
	var keys: Array = UP_BACK if _face_up else UP_FRONT
	var a: Array = keys[0]
	var b: Array = keys[-1]
	for i in keys.size() - 1:
		if t >= float(keys[i][0]):
			a = keys[i]
			b = keys[i + 1]
	var u := smoothstep(float(a[0]), float(b[0]), t)
	var k := func(i: int) -> float: return lerpf(float(a[i]), float(b[i]), u)
	var lean: float = k.call(3)
	_torso(Vector3(0, k.call(1), -float(k.call(2))), Basis(Vector3.RIGHT, lean * 0.8), Basis(Vector3.RIGHT, lean * 0.95), Basis(Vector3.RIGHT, lean))
	var hands: float = k.call(6)
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var foot := Vector3(s * 0.12, ANKLE, -float(k.call(4 + side)))
		_leg(side, foot, -0.5 if foot.z > 0.2 else 0.0, Vector3(s * 0.25, 0.6, -1))
		_swing(side, 0.3, 0.15, 0.4)
		if hands > 0.0:
			var sh := _at[B.ARM_L if side == 0 else B.ARM_R]
			var rest := _at[B.HAND_L if side == 0 else B.HAND_R]
			var floor_ := Vector3(sh.x + s * 0.08, 0.05, sh.z + (0.22 if _face_up and t < 0.4 else -0.12))
			_arm(side, rest.lerp(floor_, hands), Vector3(s, 0.3, 0.6))


## Two hands on a gun: down while walking about, up when it is wanted. The gun goes where the look goes and the arms
## follow it, so it points at the crosshair in both views.
func _weapon(delta: float, look: Dictionary, yaw: float, prone: bool) -> void:
	var g := Guns.row(gun, gun_kit)
	var first := bool(look.get("first", false))
	var melee := not g.has("caliber")
	var want := 1.0 if first or prone or bool(look.aiming) or bool(look.get("raised", false)) else 0.0
	loading = bool(look.get("loading", false))
	_up = move_toward(_up, 0.0 if melee else want, delta / 0.16)
	_sights = move_toward(_sights, 1.0 if bool(look.aiming) and not loading else 0.0, delta / (0.13 + 0.03 * float(g.weight)))
	_jolt *= exp(-13.0 * delta)
	_load = _load + delta if loading else 0.0
	var long := String(g.slot) == "long"
	var dir := Basis(Vector3.UP, clampf(yaw, -1.3, 1.3)) * Basis(Vector3.RIGHT, float(look.pitch))
	var eye: Vector3 = Vector3(0, float(look.eye), 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0.02, -0.1) if look.has("eye") else _at[B.HEAD] + Vector3(0, 0.085, -0.04)
	var s := smoothstep(0.0, 1.0, _sights)
	var hip := Vector3(0.11, -0.19, -0.27) if long else Vector3(0.1, -0.17, -0.4)
	var on := Vector3(0.0 if first else 0.035, -GunMesh.sight(gun, gun_kit), -0.2 if long else -0.43)
	var up := Transform3D(dir, eye + dir * hip.lerp(on, s))
	# Lowered: a long gun across the body, a pistol down at the side with the arm.
	var c := _g[B.CHEST]
	var low: Transform3D
	if long:
		low = Transform3D(c * Basis(Vector3.UP, 0.85) * Basis(Vector3.RIGHT, -0.62), _at[B.CHEST] + c * Vector3(0.13, -0.12, -0.24))
	else:
		var hand := _g[B.HAND_R]
		low = Transform3D(hand * Basis(Vector3.RIGHT, -1.35 if not melee else 0.35), _at[B.HAND_R] + hand * Vector3(0, -0.07, 0))
	if melee and _swing_t < 1.0:
		low = _blow(delta, yaw, float(look.pitch))
	var at := low.interpolate_with(up, smoothstep(0.0, 1.0, _up))
	if loading:
		var tip := smoothstep(0.0, 0.18, _load)
		at.basis = at.basis * Basis(Vector3.BACK, 0.42 * tip) * Basis(Vector3.RIGHT, 0.22 * tip)
		at.origin += at.basis * Vector3(0, -0.04, 0.03) * tip
	at.origin += at.basis * Vector3(0, 0.012, 0.055) * _jolt * (0.55 if first and _sights > 0.5 else 1.0)
	at.basis = at.basis * Basis(Vector3.RIGHT, 0.10 * _jolt * (0.3 if first and _sights > 0.5 else 1.0))
	_held.transform = at
	_arm(1, at * Vector3(0.004, -0.035, 0.085), Vector3(0.7, -1, 0.1))
	if _up > 0.4 or long:
		_g[B.HAND_R] = _along(at.basis * Vector3(-0.1, 0.35, -1.0), at.basis.y)
	if long or _up > 0.4:
		var off := at * (Guns.vec(g.off) + (Vector3(-0.03, -0.045, 0.05) if long else Vector3(-0.03, -0.035, 0.055)))
		# As far along the gun as the arm is long.
		var near := at * Vector3(-0.03, -0.045, -0.06)
		for i in 6:
			if off.distance_to(_at[B.ARM_L]) > (ARM + FORE) * 0.97:
				off = off.lerp(near, 0.2)
		if loading:
			# Down to the belt and back with a new one, over and over for shells.
			var beat := fposmod(_load / float(g.reload), 1.0)
			var belt := _at[B.HIPS] + Vector3(-0.17, 0.08, -0.1)
			var well := at * Vector3(-0.02, -0.06, -0.09 if long else 0.01)
			off = well.lerp(belt, sin(smoothstep(0.1, 0.85, beat) * PI))
		_arm(0, off, Vector3(-0.7, -1, 0.0))
	for h: int in [B.HAND_L, B.HAND_R]:
		skel.set_bone_pose_scale(h, FIST)


## Right hand from over the shoulder down across.
func _blow(delta: float, yaw: float, pitch: float) -> Transform3D:
	_swing_t = minf(_swing_t + delta / 0.5, 1.0)
	var t := _swing_t
	var turn := Basis(Vector3.UP, clampf(yaw, -1.2, 1.2)) * Basis(Vector3.RIGHT, pitch * 0.6)
	var hit := smoothstep(0.12, 0.42, t)
	var home := smoothstep(0.55, 1.0, t)
	var at := Vector3(0.34, 0.30, 0.12).lerp(Vector3(-0.20, -0.22, -0.52), hit).lerp(Vector3(0.24, -0.35, -0.12), home)
	return Transform3D(turn * Basis(Vector3.BACK, lerpf(-0.3, 0.7, hit) * (1.0 - home)) * Basis(Vector3.RIGHT, lerpf(lerpf(0.9, -1.7, hit), -0.6, home)), _at[B.CHEST] + turn * at)


## at: its middle. turn: its glass faces +z of it.
const TOOLS := {                   # what a gesture has in its hands: [size, middle, color] boxes, a 1 behind that: a round one
	"guitar": [[Vector3(0.38, 0.38, 0.10), Vector3(0.13, 0, 0), Color(0.42, 0.22, 0.08), 1], [Vector3(0.28, 0.28, 0.10), Vector3(-0.11, 0, 0), Color(0.42, 0.22, 0.08), 1], [Vector3(0.355, 0.355, 0.004), Vector3(0.13, 0, -0.052), Color(0.72, 0.48, 0.22), 1],
		[Vector3(0.258, 0.258, 0.004), Vector3(-0.11, 0, -0.052), Color(0.72, 0.48, 0.22), 1], [Vector3(0.10, 0.10, 0.004), Vector3(-0.05, 0, -0.055), Color(0.03, 0.02, 0.02), 1], [Vector3(0.03, 0.14, 0.012), Vector3(0.18, 0, -0.056), Color(0.08, 0.05, 0.03)],
		[Vector3(0.46, 0.05, 0.028), Vector3(-0.44, 0, -0.045), Color(0.10, 0.06, 0.04)], [Vector3(0.15, 0.072, 0.02), Vector3(-0.73, 0, -0.038), Color(0.30, 0.15, 0.06)], [Vector3(0.84, 0.022, 0.003), Vector3(-0.25, 0, -0.062), Color(0.62, 0.60, 0.52)]],
	"stick0": [[Vector3(0.016, 0.016, 0.40), Vector3(0, 0, -0.16), Color(0.62, 0.45, 0.25)]],
	"stick1": [[Vector3(0.016, 0.016, 0.40), Vector3(0, 0, -0.16), Color(0.62, 0.45, 0.25)]],
	"bite": [[Vector3(0.06, 0.055, 0.16), Vector3(0, 0.01, 0), Color(0.66, 0.42, 0.18)], [Vector3(0.032, 0.035, 0.18), Vector3(0, 0.034, 0), Color(0.45, 0.12, 0.06)], [Vector3(0.068, 0.05, 0.09), Vector3(0, -0.004, 0.04), Color(0.85, 0.84, 0.80)]],
	"cup": [[Vector3(0.07, 0.115, 0.07), Vector3(0, 0.03, 0), Color(0.86, 0.85, 0.80)], [Vector3(0.076, 0.045, 0.076), Vector3(0, 0.025, 0), Color(0.33, 0.20, 0.10)], [Vector3(0.076, 0.014, 0.076), Vector3(0, 0.093, 0), Color(0.05, 0.05, 0.05)]],
	"two_cards": [[Vector3(0.07, 0.002, 0.1), Vector3(-0.018, 0, 0), Color(0.09, 0.2, 0.27)], [Vector3(0.07, 0.002, 0.1), Vector3(0.018, 0.002, 0.004), Color(0.09, 0.2, 0.27)], [Vector3(0.074, 0.0015, 0.104), Vector3(0.018, 0, 0.004), Color(0.86, 0.85, 0.80)]]}
## The same as models: [assets/items/, which of them (theirs for good), where it is in the space of the boxes above].
static var HELD := {
	"guitar": ["musical", [0], Transform3D(Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN).scaled(Vector3.ONE * 1.1), Vector3(-0.19, 0, 0.06))],
	"stick0": ["drumstick", [0], Transform3D()], "stick1": ["drumstick", [0], Transform3D()],
	"bite": ["street_food", [0, 0, 1, 2, 3, 4, 5], Transform3D()],
	"cup": ["cup", [0, 1, 0, 4, 6], Transform3D(Basis(), Vector3(0, -0.03, 0))],
	"dinner": ["dinner_tray", [0, 1, 2], Transform3D()],
	"umbrella": ["umbrella_open", [0, 1, 2, 3, 4, 5, 6], Transform3D()]}
const RAINS := 0.16                # from here on umbrellas go up
static var _shapes: Dictionary = {}
var _tools: Dictionary = {}        # name -> Node3D
var _used: Dictionary = {}         # those of them in use in this frame


## A hand on the table in front of them. in_: m nearer to the middle, up: m over the felt.
func _on_felt(side: int, in_: float, up: float = 0.0) -> void:
	var s := -1.0 if side == 0 else 1.0
	_arm(side, _at[B.HIPS] + Vector3(s * (0.17 - in_), 0.275 + up, -0.40), Vector3(s, -0.6, 0.3))


## One of TOOLS there, for as long as it is asked for.
func _tool(what: String, at: Vector3, turn: Basis) -> void:
	if not _tools.has(what) and HELD.has(what) and Kit.count("items", String(HELD[what][0])) > 0:
		var looks: Array = HELD[what][1]
		var one := int(looks[(int(_seed) if what != "umbrella" else brolly) % looks.size()])
		if not Kit.has("items", HELD[what][0], one):
			return                     # still being read
		var model := Kit.node("items", HELD[what][0], one, {}, true, Vector2(4, 14))
		model.transform = HELD[what][2]
		var hand := Node3D.new()
		hand.add_child(model)
		skel.add_child(hand)
		_tools[what] = hand
	if not _tools.has(what):
		if not _shapes.has(what):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for b: Array in TOOLS.get(what, []):
				var box: PrimitiveMesh = BoxMesh.new() if b.size() < 4 else CylinderMesh.new()
				var lies := Basis()
				if box is BoxMesh:
					(box as BoxMesh).size = b[0]
				else:                      # a disc that faces forward
					var c := box as CylinderMesh
					c.top_radius = (b[0] as Vector3).x * 0.5
					c.bottom_radius = c.top_radius
					c.height = (b[0] as Vector3).z
					c.radial_segments = 14
					c.rings = 0
					lies = Basis(Vector3.RIGHT, PI * 0.5)
				var a := box.get_mesh_arrays()
				var tint := PackedColorArray()
				tint.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
				tint.fill(b[2])
				a[Mesh.ARRAY_COLOR] = tint
				var part := ArrayMesh.new()
				part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				st.append_from(part, 0, Transform3D(lies, b[1]))
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.roughness = 0.6
			var made := st.commit()
			if made.get_surface_count() > 0:
				made.surface_set_material(0, mat)
			_shapes[what] = made
		var m := MeshInstance3D.new()
		m.mesh = _shapes[what]
		skel.add_child(m)
		_tools[what] = m
	(_tools[what] as Node3D).transform = Transform3D(turn, at)
	_used[what] = true


## The umbrella goes up when it rains on them, and down under a roof. false: both hands are free.
func _under(delta: float, look: Dictionary) -> bool:
	if rain < RAINS and _open <= 0.0:
		return false
	if int(look.mode) != Body.Mode.GROUND or int(look.gesture) != 0 or gun != "" or bool(look.stun) or int(look.stance) != Body.Stance.STAND or bool(look.aiming) or _v.length() > 3.4:
		_open = 0.0
		return false
	_looked -= delta
	if _looked <= 0.0 and is_inside_tree():
		_looked = 0.7 + 0.01 * _seed
		var over := global_position + Vector3.UP * 2.3
		_dry = not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.UP * 14.0, 1)).is_empty()
	_open = move_toward(_open, 0.0 if _dry or rain < RAINS else 1.0, delta * 2.2)
	if _open <= 0.0:
		return false
	var up := smoothstep(0.0, 1.0, _open)
	var bob := 0.012 * sin(_phase * TAU * 2.0) * minf(_v.length(), 1.0)
	_arm(1, _at[B.ARM_R] + _g[B.CHEST] * Vector3(-0.05, lerpf(-0.42, -0.15, up) + bob, -0.27), Vector3(0.7, -1, 0.15))
	var wide := lerpf(0.10, 1.0, up)
	_tool("umbrella", _at[B.HAND_R] + _g[B.FORE_R] * Vector3(0, -0.085, -0.02), Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, -0.10 - 0.05 * minf(_v.length(), 2.0)) * Basis.from_scale(Vector3(wide, lerpf(1.12, 1.0, up), wide)))
	return true


func _show_phone(at: Vector3, turn: Basis) -> void:
	var one := int(_seed) % maxi(Kit.count("items", "phone"), 1)
	if _phone == null and Kit.count("items", "phone") > 0 and not Kit.has("items", "phone", one):
		return
	if _phone == null:
		_phone = Node3D.new()
		if Kit.count("items", "phone") > 0:
			var model := Kit.node("items", "phone", one, {}, true, Vector2(3, 10), 0.0, false)
			model.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, 0, -0.0046))
			_phone.add_child(model)
		for i in 2:
			if _phone.get_child_count() > 0 and (i == 0 or glass == null):
				continue               # the model has those
			var m := MeshInstance3D.new()
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := StandardMaterial3D.new()
			if i == 0:
				var box := BoxMesh.new()
				box.size = Vector3(0.076, 0.150, 0.009)
				m.mesh = box
				mat.albedo_color = Color(0.03, 0.032, 0.036)
				mat.roughness = 0.35
			else:
				var pane := QuadMesh.new()
				pane.size = Vector2(0.069, 0.138)
				m.mesh = pane
				m.position.z = 0.0052
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = Color.WHITE if glass != null else Color(0.42, 0.56, 0.62)
				mat.albedo_texture = glass
			m.material_override = mat
			_phone.add_child(m)
		skel.add_child(_phone)
	_phone.position = at
	_phone.basis = turn


## Left and right by turns, every third one comes round from the side. The other fist stays at the chin.
func _punch(delta: float, yaw: float, pitch: float) -> void:
	_swing_t = minf(_swing_t + delta / 0.34, 1.0)
	_guard -= delta
	var up := smoothstep(0.0, 0.35, _guard)
	var hook := _fists % 3 == 2
	var hits := 0 if _fists % 2 == 1 and not hook else 1
	var out := _reach_of(_swing_t)
	var face := Basis(Vector3.UP, clampf(yaw, -1.2, 1.2))
	var dir := face * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var shoulder := _at[B.ARM_L + side * (B.ARM_R - B.ARM_L)]
		var chin := shoulder + face * Vector3(-s * 0.09, -0.02 + 0.012 * sin(_time * 5.0 + side), -0.27 - 0.03 * s) + face * Vector3(-s * 0.02, 0.15, 0.05) * _shield
		var at := chin
		if side == hits:
			if hook:
				at = chin.lerp(shoulder + dir * 0.44 + face * Vector3(-s * 0.16 + s * 0.42 * cos(clampf(out, 0.0, 1.0) * PI * 0.5), 0.02, 0.0), out)
			else:
				at = chin.lerp(shoulder + dir * 0.56 + face * Vector3(-s * 0.10, 0, 0), out)
		_arm(side, at.lerp(_at[B.HAND_L + side * (B.HAND_R - B.HAND_L)], 1.0 - up), Vector3(s * (1.0 if hook and side == hits else 0.6), -0.2 if hook and side == hits else -0.9, 0.2))
	for h: int in [B.HAND_L, B.HAND_R]:
		skel.set_bone_pose_scale(h, FIST if up > 0.3 else Vector3.ONE)


func _gesture(g: int, yaw: float, pitch: float) -> void:
	if g != _doing:
		_doing = g
		_since = _time
	match g:
		1: _arm(1, _at[B.ARM_R] + Vector3(0.24 + sin(_time * 11.0) * 0.12, 0.42, -0.1), Vector3(1, -0.6, 0))
		2: _arm(1, _at[B.ARM_R] + Basis(Vector3.UP, clampf(yaw, -1.6, 1.6)) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD * 0.56, Vector3(0.4, -1, 0))
		5:                             # two fingers, low, where nobody looks
			_arm(1, _at[B.HIPS] + Vector3(0.10 + 0.012 * sin(_time * 3.1), 0.06 + 0.01 * sin(_time * 4.3), -0.46), Vector3(0.8, -0.7, 0.3))
		6:                             # talking, with their hands
			_arm(1, _at[B.ARM_R] + Vector3(0.10 + 0.07 * sin(_time * 2.3), -0.20 + 0.10 * sin(_time * 3.7), -0.32), Vector3(0.6, -1, 0.2))
			if sin(_time * 0.9) > 0.1:
				_arm(0, _at[B.ARM_L] + Vector3(-0.10 - 0.06 * sin(_time * 2.9), -0.24 + 0.08 * sin(_time * 3.1), -0.30), Vector3(-0.6, -1, 0.2))
		7:                             # a smoke: up for a drag, down for a while
			var up := smoothstep(0.0, 0.12, fposmod(_time * 0.16, 1.0)) * (1.0 - smoothstep(0.26, 0.4, fposmod(_time * 0.16, 1.0)))
			_arm(1, (_at[B.ARM_R] + Vector3(0.12, -0.36, -0.2)).lerp(_at[B.HEAD] + Vector3(0.09, -0.08, -0.17), up), Vector3(0.7, -1, 0.1))
			if _cig == null:
				_cig = MeshInstance3D.new()
				_cig.mesh = CIG
				_cig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				skel.add_child(_cig)
			_cig.position = _at[B.HAND_R] + _g[B.FORE_R] * Vector3(0, -0.13, -0.035)
			_cig.rotation.y = 0.35 * up
		8:                             # on the phone
			_arm(1, _at[B.HEAD] + _g[B.HEAD] * Vector3(0.13, -0.04, -0.03), Vector3(0.8, -1, 0.1))
			_show_phone(_at[B.HEAD] + _g[B.HEAD] * Vector3(0.105, 0.045, -0.045), _g[B.HEAD] * Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, 0.45))
		READS:                         # reading it
			var chest := _at[B.HEAD] + _g[B.CHEST] * (Vector3(0.05, -0.20, -0.33) if not headless else Vector3(0.09, -0.15, -0.37))
			_arm(1, chest + Vector3(0.05, -0.10, 0.05), Vector3(0.7, -1, 0.1))
			var to := (_at[B.HEAD] + Vector3(0, 0.08, -0.06) - chest).normalized()
			_show_phone(chest, Basis.looking_at(-to, Vector3.UP))
		MORE + 1:                      # filming: held up in front of the eyes, both hands on it
			var there := _at[B.HEAD] + Basis(Vector3.UP, clampf(yaw, -0.6, 0.6)) * Vector3(0.0, 0.03 + 0.006 * sin(_time * 1.3), -0.42)
			_arm(1, there + Vector3(0.11, -0.07, 0.04), Vector3(0.7, -1, 0.1))
			_arm(0, there + Vector3(-0.11, -0.07, 0.04), Vector3(-0.7, -1, 0.1))
			_show_phone(there, Basis.looking_at(Vector3(0, 0.05, -1), Vector3.UP) * Basis(Vector3.BACK, PI * 0.5))
		MORE + 2:                      # a shove: both hands out, and back
			var push := sin(clampf((_time - _since) / 0.45, 0.0, 1.0) * PI)
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, _at[B.ARM_L if side == 0 else B.ARM_R] + Vector3(-s * 0.04, -0.14, -0.2 - 0.34 * push), Vector3(s, -0.8, 0.2))
		MORE + 3:                      # arms over the head
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, _at[B.HEAD] + Vector3(-s * 0.06, 0.13 + 0.006 * sin(_time * 21.0 + side), -0.07), Vector3(s, 0.1, -0.5))
		MORE + 4:                      # fists up
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, _at[B.HEAD] + Vector3(s * 0.12, -0.20 + 0.015 * sin(_time * 5.0 + side * PI), -0.30), Vector3(s * 0.7, -1, 0))
		MORE + 5:                      # on one knee, both arms round the belly
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, _at[B.HIPS] + _g[B.CHEST] * Vector3(-s * 0.07, 0.17 + 0.004 * sin(_time * 5.0), -0.17), Vector3(s, -0.7, 0.2))
		MORE + 6:                      # hands folded in front
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, _at[B.HIPS] + Vector3(s * 0.025, 0.02, -0.19), Vector3(s, -0.8, 0.2))
		MORE + 8:                      # stroking a dog
			_arm(1, _at[B.HIPS] + Vector3(0.05 + 0.02 * sin(_time * 5.0), 0.02, -0.46 + 0.09 * sin(_time * 5.0)), Vector3(0.8, -0.6, 0.3))
		MORE + 9:                      # playing the guitar
			var at := _at[B.HIPS] + _g[B.CHEST] * Vector3(0.05, 0.21, -0.20)
			var turn := _g[B.CHEST] * Basis(Vector3.UP, -0.12) * Basis(Vector3.BACK, -0.30)
			_tool("guitar", at, turn)
			_arm(1, at + turn * Vector3(0.05, 0.035 * sin(_time * 10.9), -0.09), Vector3(0.9, -0.5, 0.2))
			_arm(0, at + turn * Vector3(-0.47 + 0.07 * roundf(1.4 * sin(_time * 0.85)), -0.015, -0.02), Vector3(-0.6, -1, 0.1))
		MORE + 10:                     # sticks on buckets, 118 to the minute in eighths
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				var t := _time * 118.0 / 60.0 * 2.0 + side * 0.5 + 0.12 * sin(_time * 0.7)
				var up := absf(sin(t * PI * 0.5))
				var to := _at[B.HIPS] + Vector3(s * (0.15 + 0.11 * sin(floorf(t * 0.5) * 2.1)), 0.02 + 0.22 * up, -0.44)
				_arm(side, to, Vector3(s, -0.6, 0.4))
				_tool("stick%d" % side, to, Basis(Vector3.UP, s * 0.35) * Basis(Vector3.RIGHT, -0.75 + 0.85 * up))
		MORE + 11, MORE + 12:          # something to eat in the hand, or to drink
			var k := fposmod(_time * 0.42, 1.0)
			var up := smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.45, 0.62, k))
			var to := (_at[B.ARM_R] + Vector3(0.0, -0.27, -0.30)).lerp(_at[B.HEAD] + _g[B.HEAD] * Vector3(0.06, -0.07, -0.19), up)
			_arm(1, to, Vector3(0.8, -1, 0.1))
			_tool("bite" if g == MORE + 11 else "cup", _at[B.HAND_R] + _g[B.FORE_R] * Vector3(0, -0.10, -0.045), Basis(Vector3.RIGHT, 0.5 * up if g == MORE + 12 else 0.0))
		MORE + 14:                     # a tray with dinner on it
			var tray := _at[B.HIPS] + Vector3(0.0, 0.17 + 0.006 * sin(_phase * TAU * 2.0), -0.36)
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, tray + Vector3(s * 0.19, -0.015, 0.03), Vector3(s, -1, 0.2))
			_tool("dinner", tray, Basis())
		MORE + 20:                     # at a card table: both hands on the felt
			_on_felt(0, 0.0)
			_on_felt(1, 0.0)
		MORE + 21:                     # a look at what one has: the corners up
			_on_felt(0, 0.06)
			_on_felt(1, 0.04, 0.02)
			_tool("two_cards", _at[B.HIPS] + Vector3(0.0, 0.265, -0.44), Basis(Vector3.RIGHT, 0.55 + 0.06 * sin(_time * 1.1)))
		MORE + 22:                     # a hand at the neck
			_on_felt(0, 0.0)
			_arm(1, _at[B.HEAD] + _g[B.HEAD] * Vector3(0.09, -0.12 + 0.012 * sin(_time * 4.0), 0.06), Vector3(1, -0.4, -0.2))
		MORE + 23:                     # fingers that won't lie still
			_on_felt(0, 0.0)
			_on_felt(1, 0.0, 0.02 * maxf(sin(_time * 13.0), 0.0) + 0.012 * maxf(sin(_time * 21.0 + 1.0), 0.0))
		MORE + 24:                     # something goes to the middle
			var push := sin(clampf((_time - _since) / 0.75, 0.0, 1.0) * PI)
			_on_felt(0, 0.0)
			_arm(1, _at[B.HIPS] + Vector3(0.13 - 0.06 * push, 0.27 + 0.03 * push, -0.40 - 0.2 * push), Vector3(0.8, -0.7, 0.3))
		MORE + 25:                     # two knocks: nothing from me
			_on_felt(0, 0.0)
			_on_felt(1, 0.0, 0.07 * absf(sin(clampf((_time - _since) / 0.3, 0.0, 1.0) * TAU)))
		MORE + HAULS:                  # somebody under the arms
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, Vector3(s * 0.17, 0.48 + 0.015 * sin(_phase * TAU + side * PI), -0.58), Vector3(s, 0.2, 0.6))
		9:                             # hands up
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, _at[B.ARM_L if side == 0 else B.ARM_R] + Vector3(s * (0.16 + 0.008 * sin(_time * 17.0 + side)), 0.40, -0.12), Vector3(s, -0.3, 0))
		10:                            # out of the register, into the bag
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				var k := sin(_time * 5.2 + side * PI)
				_arm(side, _at[B.ARM_L if side == 0 else B.ARM_R] + Vector3(s * (0.02 + 0.10 * k), -0.30 + 0.07 * k, -0.36), Vector3(s, -1, 0.2))
		3: _arm(1, _at[B.ARM_R] + Vector3(0.02, -0.06, -0.42), Vector3(0.5, -1, 0))
		4:
			for side in 2:
				var s := -1.0 if side == 0 else 1.0
				_arm(side, _at[B.ARM_L if side == 0 else B.ARM_R] + Vector3(s * 0.26, -0.16 + 0.05 * sin(_time * 3.0), -0.24), Vector3(s * 0.4, -1, 0.3))
