extends Node3D
## Sun, moon, stars, clouds, haze, the sea and the mountains on the horizon, the same for every way of looking at a map.
## Not under the floating origin: the sea and the mountains follow the camera. What the weather is doing comes from
## src/world/weather.gd through show(); without one, set_night() picks a plain day or night.

const Mats := preload("res://src/view/materials.gd")
const Weather := preload("res://src/world/weather.gd")
const STEP := 0.2                  # s between two looks at the weather
const SUN_STEP := deg_to_rad(0.2)  # the sun moves in steps this big: each one redraws the sky's reflections
## Colors by how high the sun is (its sine): top of the sky, horizon, sunlight, how strong.
const HOURS := [
	[-0.22, Color(0.035, 0.05, 0.095), Color(0.12, 0.135, 0.18), Color(0.55, 0.68, 1.0), 0.6],
	[-0.12, Color(0.06, 0.08, 0.16), Color(0.24, 0.20, 0.24), Color(0.6, 0.6, 0.9), 0.05],
	[-0.02, Color(0.15, 0.20, 0.32), Color(0.62, 0.40, 0.29), Color(1.0, 0.52, 0.26), 0.05],
	[0.09, Color(0.25, 0.35, 0.50), Color(0.74, 0.61, 0.48), Color(1.0, 0.70, 0.42), 0.9],
	[0.30, Color(0.30, 0.43, 0.58), Color(0.68, 0.73, 0.76), Color(1.0, 0.92, 0.80), 1.3],
	[0.70, Color(0.29, 0.43, 0.60), Color(0.68, 0.74, 0.78), Color(1.0, 0.95, 0.87), 1.35]]
const GRAY_DAY := Color(0.60, 0.64, 0.67)
const GRAY_NIGHT := Color(0.27, 0.245, 0.24)      # the town shines on it from below
const MOON := Vector3(-0.45, 0.62, 0.64)

var night := false
var tone := Color.WHITE            # what rain and flakes look like against it
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sea: MeshInstance3D
var _hills: MeshInstance3D
var _dome: MeshInstance3D
var _clouds: ShaderMaterial
var under := 0.0                   # 1 in a storm drain
var _drift := Vector2.ZERO
var _due := 0.0
var _plain: Weather = null         # a day or a night without weather, for flying about


## open: hills on the horizon. pond: a plain sheet for the sea, where src/view/sea_view.gd does not draw it.
func _init(open: bool = true, pond: bool = open) -> void:
	Mats.prepare()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sun = DirectionalLight3D.new()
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
	_env.ambient_light_color = Color(0.34, 0.40, 0.55)
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.fog_enabled = true
	_grade(_env)
	_corners()
	Settings.changed.connect(_changed)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	if pond:
		_sea = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(30000.0, 30000.0)
		_sea.mesh = plane
		_sea.material_override = Mats.named("water")
		_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sea)
	if open:
		_hills = MeshInstance3D.new()
		_hills.mesh = _mountains()
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/render/horizon.gdshader")
		m.render_priority = -127           # after the clouds
		_hills.material_override = m
		_hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_hills)
		_dome = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 11300.0
		ball.height = 11300.0
		ball.is_hemisphere = true
		ball.radial_segments = 48
		ball.rings = 16
		_dome.mesh = ball
		_clouds = ShaderMaterial.new()
		_clouds.shader = preload("res://src/render/clouds.gdshader")
		_clouds.render_priority = -128     # behind everything else one can see through
		_clouds.set_shader_parameter("puffs", _puffs())
		_dome.material_override = _clouds
		_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_dome)
	set_night(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _plain != null:
		_plain.free()


## What the picture goes through at the end: cool in the dark, warm in the light, and what shines spills over a little.
static func _grade(e: Environment) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.06, 0.2, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color(0.002, 0.005, 0.010), Color(0.054, 0.062, 0.074), Color(0.213, 0.219, 0.224), Color(0.6, 0.587, 0.56), Color(0.87, 0.85, 0.815), Color(1.0, 0.99, 0.965)])
	var t := GradientTexture1D.new()
	t.gradient = g
	e.adjustment_enabled = true
	e.adjustment_color_correction = t
	e.glow_enabled = true
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.glow_intensity = 1.4
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 0.8


func _changed(key: String) -> void:
	if key == "video/corners":
		_corners()


## Darker where things meet: under eaves and cars, in corners, behind shelves.
func _corners() -> void:
	_env.ssao_enabled = bool(Settings.value("video/corners"))
	_env.ssao_radius = 1.6
	_env.ssao_intensity = 3.0


static func _puffs() -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = 12
	n.frequency = 0.011
	n.fractal_octaves = 5
	n.fractal_gain = 0.52
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.normalize = true
	t.generate_mipmaps = true
	t.noise = n
	return t


## A plain day or night, for places without weather.
func set_night(on: bool) -> void:
	if _plain == null:
		_plain = Weather.new()
	_plain.turn_plain("clear" if not on else "overcast", 1.0 if on else 12.0)
	_paint(_plain)


## Every frame: the weather as it is now.
func show_weather(w: Weather, delta: float) -> void:
	var wind := _wind(w)
	_drift = (_drift + wind * delta * 0.00035).posmod(1.0)
	if _clouds != null:
		_clouds.set_shader_parameter("drift", -_drift)
	_due -= delta
	if _due <= 0.0:
		_due = STEP
		_paint(w)


## m/s, where it blows to: x east, y south.
static func _wind(w: Weather) -> Vector2:
	var a := deg_to_rad(w.from_deg)
	return Vector2(-sin(a), cos(a)) * float(w.values.wind)


static func _at_sun(y: float) -> Array:
	var i := 0
	while i < HOURS.size() - 2 and y > float(HOURS[i + 1][0]):
		i += 1
	var a: Array = HOURS[i]
	var b: Array = HOURS[i + 1]
	var k := clampf(inverse_lerp(float(a[0]), float(b[0]), y), 0.0, 1.0)
	return [(a[1] as Color).lerp(b[1], k), (a[2] as Color).lerp(b[2], k), (a[3] as Color).lerp(b[3], k), lerpf(a[4], b[4], k)]


## In a storm drain (k = 1) nothing of the sky is left: src/view/sewer_view.gd.
func shut(k: float) -> void:
	if k != under:
		under = k
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_BG if k < 0.1 else Environment.REFLECTION_SOURCE_DISABLED
		_due = 0.0


func _paint(w: Weather) -> void:
	var cloud: float = w.values.cloud
	var rain: float = w.values.rain
	var fog: float = w.values.fog
	var day := w.daylight
	var closed := smoothstep(0.35, 1.0, cloud)
	night = w.dark
	var c := _at_sun(w.sun.y)
	var gray := GRAY_NIGHT.lerp(GRAY_DAY, day) * (1.0 - 0.17 * rain * day)
	var top := (c[0] as Color).lerp(gray * 0.86, closed)
	var horizon := (c[1] as Color).lerp(gray, maxf(closed * 0.85, fog))
	tone = horizon
	# The sun, or after dusk the moon.
	var up := w.sun if w.sun.y > -0.12 else MOON
	up.y = maxf(up.y, 0.045)
	var aim := Basis.looking_at(-up.normalized())
	if _sun.basis.z.angle_to(aim.z) > SUN_STEP:
		_sun.basis = aim
	_sun.light_energy = float(c[3]) * (1.0 - 0.86 * closed) * (1.0 - 0.9 * fog)
	_sun.light_energy *= 1.0 - under
	_sun.light_color = c[2]
	_sun.shadow_enabled = _sun.light_energy > 0.03
	_sun.shadow_opacity = 1.0 - 0.35 * closed
	if not _same(_sky.sky_top_color, top) or not _same(_sky.sky_horizon_color, horizon):
		_sky.sky_top_color = top
		_sky.sky_horizon_color = horizon
		_sky.ground_horizon_color = horizon
		_sky.ground_bottom_color = horizon
	var haze := 0.00022 + 0.0009 * rain * rain + 0.021 * pow(fog, 1.5)
	_env.fog_light_color = horizon
	_env.fog_density = haze
	_env.fog_sky_affect = smoothstep(0.3, 0.95, fog)
	# The glow of the city keeps unlit walls readable at night.
	_env.ambient_light_sky_contribution = day
	_env.ambient_light_energy = lerpf(2.3, 2.3 + 0.45 * closed, day) * lerpf(1.0, 0.075, under)      # a gray sky lights every side
	_env.adjustment_saturation = lerpf(0.92, 1.14, day)      # sodium lamps have color enough
	_env.tonemap_exposure = lerpf(1.6, 1.45 + 0.22 * closed, day) * float(Settings.value("video/brightness"))
	Mats.set_night(1.0 - smoothstep(0.12, 0.8, w.bright))
	Mats.set_hour(w.hour())
	if _hills != null:
		var m: ShaderMaterial = _hills.material_override
		m.set_shader_parameter("haze", horizon)
		m.set_shader_parameter("light", lerpf(0.12, 1.0, day))
		m.set_shader_parameter("murk", clampf(rain * 1.1 + fog * 2.0 + closed * 0.25, 0.0, 1.0))
		_clouds.set_shader_parameter("cover", lerpf(cloud, 1.4, fog))
		var lit := (c[1] as Color).lerp(Color.WHITE, 0.45 * day) * lerpf(0.55, 1.0, day)
		_clouds.set_shader_parameter("bright", _rgb(lit.lerp(gray * 1.28, closed)))
		_clouds.set_shader_parameter("shade", _rgb((lit * 0.62).lerp(gray * 0.94, closed)))
		_clouds.set_shader_parameter("sun", up.normalized())
		_clouds.set_shader_parameter("glow", _rgb(c[2]) * float(c[3]) * lerpf(0.55, 0.16, closed) * (1.0 - fog))
		# The engine takes the color of its fog as it stands, without turning it linear: this matches that.
		_clouds.set_shader_parameter("mist", Vector3(horizon.r, horizon.g, horizon.b))
		_clouds.set_shader_parameter("misty", clampf(rain * 0.7 + fog * 1.6, 0.0, 1.0))
		_clouds.set_shader_parameter("stars", 1.0 - smoothstep(0.0, 0.25, day))
	var wind := _wind(w)
	RenderingServer.global_shader_parameter_set(&"air", Vector4(wind.x, wind.y, haze, rain))
	RenderingServer.global_shader_parameter_set(&"wetness", w.wet)
	RenderingServer.global_shader_parameter_set(&"pools", w.pools)
	RenderingServer.global_shader_parameter_set(&"snow_line", w.snow_line)


static func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.006


static func _rgb(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


## Every frame, with the camera's local position.
func follow(at: Vector3) -> void:
	if _sea != null:
		_sea.position = Vector3(at.x, 0.0, at.z)
	if _hills != null:
		_hills.position = Vector3(at.x, 0.0, at.z)
		_dome.position = Vector3(at.x, -60.0, at.z)      # half a ball has a floor: at 0 it lay over hulls and piers at low tide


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
