extends Node3D
## One gun in somebody's own hands: its moving parts, its glass, its lamp and its laser. What the hands are doing with it
## comes from src/combat/arms.gd; nothing in here decides anything. The grip is at the origin, the muzzle toward -z.

const Arms := preload("res://src/combat/arms.gd")
const Guns := preload("res://src/combat/guns.gd")
const Kit := preload("res://src/combat/kit.gd")
const GunMesh := preload("res://src/view/gun_mesh.gd")
const PICTURE := 560               # px the scope's own camera draws, each way
const DARKER := 4.0                # times, see src/render/scope_glass.gdshader
const APART := 1 << 19             # the layer only our own eyes see: no gun in the way of its own scope
const FILLS := 0.94                # share of the rear lens the picture takes from where the eye belongs

var id := ""
var kit := PackedByteArray()
var g: Dictionary = {}
var magnify := 0                   # which of the scope's `mags`
var _part: Dictionary = {}         # group -> MeshInstance3D
var _glass: MeshInstance3D = null
var _view: SubViewport = null
var _eye: Camera3D = null
var _lamp: SpotLight3D = null
var _dot: MeshInstance3D = null
var _since := 9.0                  # s since it went off
var heat := 0.0                    # 0 cold .. 1 a magazine in one go
var _turned := 0.0                 # of the cylinder, chambers
var _open := 0.0


func _init(p_id: String, p_kit: PackedByteArray) -> void:
	id = p_id
	kit = p_kit
	g = Guns.row(id, kit)
	var meshes := GunMesh.rig(id, kit)
	for k: String in meshes:
		var m := MeshInstance3D.new()
		m.mesh = meshes[k]
		m.layers = APART
		add_child(m)
		_part[k] = m
	if Kit.has(id):
		_fit_glass()
		_fit_side()


## Is there something to look through that magnifies?
func scope() -> bool:
	return _view != null


func times() -> float:
	return float((g.sight.mags as Array)[magnify]) if g.has("sight") else 1.0


## One step closer or farther. False where there is nothing to turn.
func turn(by: int) -> bool:
	var n := (g.sight.mags as Array).size() if g.has("sight") else 1
	magnify = clampi(magnify + by, 0, n - 1)
	return n > 1


func _fit_glass() -> void:
	var p := Kit.part(id, kit, "sight")
	if not p.has("lens"):
		return
	var q := QuadMesh.new()
	q.size = Vector2(float(p.lens[0]), float(p.lens[1])) * 2.0
	_glass = MeshInstance3D.new()
	_glass.mesh = q
	_glass.layers = APART
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.position = Vector3(0, float(g.sight.y), float(g.sight.z))
	var m := ShaderMaterial.new()
	_glass.material_override = m
	var on: Node3D = self if not (p.mount as Array).has("slide") or not _part.has("slide") else _part.slide
	on.add_child(_glass)
	if String(p.kind) != "scope":
		m.shader = preload("res://src/render/dot_sight.gdshader")
		m.set_shader_parameter("mark", 1 if String(p.reticle) == "ring" else 0)
		m.set_shader_parameter("mrad", 0.45 if String(p.reticle) == "dot_3" else 0.3)
		m.set_shader_parameter("round_glass", bool(p.get("round", false)))
		return
	m.shader = preload("res://src/render/scope_glass.gdshader")
	_view = SubViewport.new()
	_view.size = Vector2i(PICTURE, PICTURE)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size = 0
	_view.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_view)
	_eye = Camera3D.new()
	_eye.near = 0.4
	_eye.far = 12000.0
	_eye.cull_mask = 0xfffff & ~APART
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_eye)
	m.set_shader_parameter("view", _view.get_texture())
	m.set_shader_parameter("gain", DARKER)
	m.set_shader_parameter("mark", ["duplex", "mil", "circle_mil", "chevron"].find(String(p.reticle)))
	m.set_shader_parameter("relief", float(p.relief))
	m.set_shader_parameter("field", field())


## Tangent of half of what the scope fills of our view.
func field() -> float:
	var p := Kit.part(id, kit, "sight")
	return float(p.lens[0]) / float(p.relief) * FILLS


func _fit_side() -> void:
	if not bool(g.get("light", false)) and not bool(g.get("laser", false)):
		return
	var s := Kit.slot(id, "side")
	var at := Vector3(float(s.get("x", 0.0)), float(s.at[0]), Kit.place(id, kit, "side") - 0.045)
	if bool(g.light):
		_lamp = SpotLight3D.new()
		_lamp.position = at
		_lamp.light_color = Color(0.92, 0.96, 1.0)
		_lamp.light_energy = 9.0
		_lamp.spot_range = 38.0
		_lamp.spot_angle = 19.0
		_lamp.spot_angle_attenuation = 1.6
		_lamp.spot_attenuation = 0.8
		_lamp.light_cull_mask = 0xfffff & ~APART
		_lamp.visible = false
		add_child(_lamp)
	if bool(g.laser):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_dot = MeshInstance3D.new()
		_dot.mesh = q
		_dot.top_level = true
		_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var t := GradientTexture2D.new()
		t.width = 32
		t.height = 32
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.28, 0.45, 1.0])
		grad.colors = PackedColorArray([Color(1, 0.5, 0.45), Color(1, 0.05, 0.02), Color(0.25, 0.01, 0.0), Color(0, 0, 0)])
		t.gradient = grad
		m.albedo_texture = t
		m.albedo_color = Color(2.5, 2.5, 2.5)
		_dot.material_override = m
		_dot.visible = false
		add_child(_dot)


## Where the light comes out.
func mouth() -> Vector3:
	return Guns.vec(g.muzzle)


## Seconds since the last shot.
func rested() -> float:
	return _since


## Where the cases come out, the same way.
func port() -> Vector3:
	return Vector3(0.022, float(g.muzzle[1]) + 0.004, -0.075 if String(g.slot) == "long" else -0.03)


func fire() -> void:
	_since = 0.0
	_turned += 1.0
	heat = minf(heat + 0.012 + float(g.get("weight", 2.0)) * 0.002 + float((g.voice as Array)[3]) * 0.018, 1.0)


## Every frame. looking: 0 .. 1 through the scope; at: what the barrel points at, in the space of the origin's children.
func animate(delta: float, a: Arms, looking: float) -> void:
	_since += delta
	heat = maxf(heat - delta * 0.07, 0.0)
	var mode := String(g.get("mode", ""))
	var done := a.loaded()
	var mine: Dictionary = a.carried[a.cur]
	var none := int(mine.get("mag", 1)) == 0
	var one := bool(g.get("by_one", false))
	var each := 60.0 / float(g.rpm)
	# What goes back with every shot, and stays back on an empty magazine.
	var back := 0.0
	if mode in ["semi", "auto"]:
		var half := minf(each * 0.42, 0.036)
		back = _since / half if _since < half else maxf(1.0 - (_since - half) / (half * 1.5), 0.0)
		if (none and _since > half and done < 0.0) or (done >= 0.0 and a.empty and done < 0.9):
			back = 1.0
	_slide("slide", Vector3(0, 0, 0.042 * back))
	_slide("charge", Vector3(0, 0, 0.055 * _hump(done, 0.78, 0.92) if a.empty else 0.0))
	if mode == "bolt":
		var t := _since / each
		if done >= 0.0:
			t = remap(done, 0.0, 1.0, 0.3, 0.92) if done < 0.12 or done > 0.88 else 0.55
		var up := smoothstep(0.22, 0.34, t) - smoothstep(0.80, 0.92, t)
		var out := smoothstep(0.34, 0.52, t) - smoothstep(0.60, 0.80, t)
		_spin("bolt", float(g.muzzle[1]), 1.1 * up, 0.085 * out)
	else:
		_slide("bolt", Vector3(0, 0, 0.045 * back))
	if mode == "pump":
		_slide("pump", Vector3(0, 0, 0.095 * pumped()))
	if _part.has("cylinder"):
		var k := _turned - 1.0 + smoothstep(0.0, 0.09, _since)
		_spin("cylinder", 0.062, k * PI / 3.0, 0.0)
	if _part.has("hammer"):
		(_part.hammer as Node3D).position = Vector3(0, -0.006, 0.008) * _hump(_since, 0.02, 0.2)
	if _part.has("trigger"):
		(_part.trigger as Node3D).position.z = 0.004 * (1.0 - smoothstep(0.0, 0.12, _since))
	if _part.has("mag"):
		var m: Node3D = _part.mag
		var gone := 0.0
		if done >= 0.0 and not one:
			gone = smoothstep(0.10, 0.30, done) - smoothstep(0.46, 0.66, done)
		m.position = Vector3(0, -0.26, 0.05) * gone
		m.visible = gone < 0.98
	if _lamp != null:
		_lamp.visible = a.lit
	look(looking)


## 0 .. 1: how far the fore-end is pulled, after a shot.
func pumped() -> float:
	return _hump(_since * float(g.rpm) / 60.0, 0.22, 0.72) if String(g.mode) == "pump" else 0.0


func bolting() -> float:
	return _hump(_since * float(g.rpm) / 60.0, 0.16, 0.95) if String(g.mode) == "bolt" else 0.0


static func _hump(t: float, a: float, b: float) -> float:
	return sin(clampf((t - a) / (b - a), 0.0, 1.0) * PI)


func _slide(k: String, by: Vector3) -> void:
	if _part.has(k):
		(_part[k] as Node3D).position = by


func _spin(k: String, y: float, by: float, z: float) -> void:
	if _part.has(k):
		var r := Basis(Vector3.BACK, by)
		(_part[k] as Node3D).transform = Transform3D(r, Vector3(0, y, z) - r * Vector3(0, y, 0))


## 0 .. 1: how far the eye is behind the glass.
func look(looking: float) -> void:
	if _view == null:
		return
	var m: ShaderMaterial = _glass.material_override
	var on := looking > 0.05
	if on != (_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS):
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		if on:
			var w := get_world_3d()
			var env := w.environment if w.environment != null else Environment.new()
			env = env.duplicate() as Environment
			env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			env.tonemap_exposure = 1.0 / DARKER
			_eye.environment = env
	_open = smoothstep(0.05, 0.5, looking)
	m.set_shader_parameter("open", _open)
	m.set_shader_parameter("times", times())


## After the gun has its place for this frame.
func settle() -> void:
	if _view != null and _view.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		_eye.fov = rad_to_deg(2.0 * atan(field() / times()))
		_eye.global_transform = (global_transform.orthonormalized() * Transform3D(Basis(), Vector3(0, float(g.sight.y), float(g.sight.z) - 0.1)))


## Where the laser ends, global. INF: off.
func shine(at: Vector3) -> void:
	if _dot == null:
		return
	_dot.visible = at != Vector3.INF
	if _dot.visible:
		var d := maxf(at.distance_to(global_position), 0.5)
		_dot.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * (0.014 + d * 0.0032)), at + (global_position - at) / d * 0.03)
