extends Node3D
## Sun, sky, haze, the sea and the mountains on the horizon, the same for every way of looking at a map.
## Not under the floating origin: the sea and the mountains follow the camera.

const Mats := preload("res://src/view/materials.gd")

var night := false
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sea: MeshInstance3D
var _hills: MeshInstance3D


func _init(with_sea: bool = true) -> void:
	Mats.prepare()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 40, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 220.0
	_sun.shadow_bias = 0.12
	_sun.shadow_normal_bias = 3.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(_sun)
	_sky = ProceduralSkyMaterial.new()
	_sky.sun_angle_max = 6.0
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	if with_sea:
		_sea = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(30000.0, 30000.0)
		_sea.mesh = plane
		_sea.material_override = Mats.named("water")
		_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sea)
		_hills = MeshInstance3D.new()
		_hills.mesh = _mountains()
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/render/horizon.gdshader")
		_hills.material_override = m
		_hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_hills)
	set_night(false)


## A plain switch until weather and the day cycle arrive (1.15).
func set_night(on: bool) -> void:
	night = on
	_sun.light_energy = 0.6 if on else 1.25
	_sun.light_color = Color(0.55, 0.68, 1.0) if on else Color(1.0, 0.94, 0.85)
	_sky.sky_top_color = Color(0.05, 0.07, 0.11) if on else Color(0.34, 0.45, 0.56)
	_sky.sky_horizon_color = Color(0.17, 0.18, 0.21) if on else Color(0.68, 0.73, 0.76)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = _sky.sky_horizon_color
	_env.fog_light_color = _sky.sky_horizon_color
	_env.fog_density = 0.0004 if on else 0.00022
	# The glow of the city keeps unlit walls readable at night.
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if on else Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_color = Color(0.34, 0.40, 0.55)
	_env.ambient_light_energy = 0.75 if on else 1.9
	_env.tonemap_exposure = 1.6 if on else 1.45
	Mats.set_night(1.0 if on else 0.0)
	if _hills != null:
		(_hills.material_override as ShaderMaterial).set_shader_parameter("haze", _sky.sky_horizon_color)
		(_hills.material_override as ShaderMaterial).set_shader_parameter("light", 0.12 if on else 1.0)


## Every frame, with the camera's local position.
func follow(at: Vector3) -> void:
	if _sea != null:
		_sea.position = Vector3(at.x, 0.0, at.z)
		_hills.position = Vector3(at.x, 0.0, at.z)


## Two rings of ridges 8 and 11 km out: foothills, and snowy peaks behind them, tallest in the west and the east like
## the two ranges Halloway lies between. UV.y = height share, UV2.x = 1 for the far ring.
static func _mountains() -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = 71
	n.fractal_octaves = 5
	n.frequency = 0.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 288
	for ring in 2:
		var r := 11000.0 if ring == 0 else 8200.0
		for i in STEPS:
			var q: Array[Vector3] = []
			for k in 2:
				var a := TAU * (i + k) / STEPS
				var d := Vector3(cos(a), 0, sin(a))
				var ridge := 1.0 - absf(n.get_noise_3d(d.x * 3.0, ring * 9.0, d.z * 3.0)) * 1.6
				var tall := (1250.0 * ridge * (0.35 + 0.65 * absf(d.x)) if ring == 0 else 330.0 * ridge * (0.5 + 0.5 * absf(n.get_noise_2d(d.x * 2.0, d.z * 2.0) * 2.0)))
				q.append(d * r + Vector3.DOWN * 20.0)
				q.append(d * r + Vector3.UP * maxf(tall, 20.0))
			for v: int in [0, 1, 3, 0, 3, 2]:
				st.set_uv(Vector2(q[v].x + q[v].z, q[v].y))
				st.set_uv2(Vector2(1.0 - ring, 0.0))
				st.add_vertex(q[v])
	return st.commit()
