extends RefCounted
## The landing craft of data/boats.json (kind `lander`): what src/view/boat_mesh.gd draws of it instead of a hull with a bow.
## `m` is that builder, points are m above the keel. The ramp is a mesh of its own, from its hinge, lying level: boat_view.gd
## turns it. The same measures as Boat._open_hull(), which is what one stands on.

const STEEL := Color(0.20, 0.21, 0.21)
const DECKING := Color(0.105, 0.11, 0.11)
const GRIP := Color(0.05, 0.052, 0.052)
const YELLOW := Color(0.62, 0.40, 0.02)
const FOUL := Color(0.16, 0.028, 0.018)      # what keeps barnacles off, up to the waterline
const RUBBER := Color(0.016, 0.016, 0.017)
const STEPS := 3
const RIB := 0.92                    # m from one frame to the next


## [x, y] pairs from the keel to the rail, as _section() of boat_mesh.gd has it.
static func section(m: Object, t: float) -> Array:
	var w: float = m._w(t)
	var y0: float = m._keel_at(t)
	return [Vector2(0.0, y0), Vector2(w * 0.94, y0), Vector2(w, maxf(float(m.o.floor) * 0.62, y0 + 0.06)), Vector2(w, m._top_at(t))]


static func hull(m: Object, t: SurfaceTool) -> void:
	var paint: float = m.PAINT
	var plain: float = m.PLAIN
	var metal: float = m.METAL
	var f := float(m.o.floor)
	var stand := float(m.o.stand)
	var in_ := float(m.o.deck.half)
	var z0 := float(m.o.deck.z[0])
	var z1 := float(m.o.deck.z[1])
	var n0: float = m.n0
	var n1: float = m.n1
	var half: float = m.half
	var cuts: Array = [0.0, 0.05, 0.10, 0.15, 0.6, 1.0] if m.low else [0.0, 0.025, 0.05, 0.075, 0.10, 0.125, 0.15, 0.25, 0.35, 0.45, 0.55, 0.65, 0.8, 1.0]
	var water := float(m.ride) + 0.06
	for j in cuts.size() - 1:
		var a := float(cuts[j])
		var b := float(cuts[j + 1])
		var p := section(m, a)
		var q := section(m, b)
		var za: float = m._z(a)
		var zb: float = m._z(b)
		m._soft()
		m._quad(t, Vector3(-p[1].x, p[1].y, za), Vector3(p[1].x, p[1].y, za), Vector3(q[1].x, q[1].y, zb), Vector3(-q[1].x, q[1].y, zb), Vector3(0, -1, -0.3), FOUL, plain, 0.8)
		for k: float in [-1.0, 1.0]:
			m._soft()
			m._quad(t, m._pt(p[1], k, a), m._pt(p[2], k, a), m._pt(q[2], k, b), m._pt(q[1], k, b), Vector3(k, -0.6, 0), FOUL, plain, 0.8)
			m._soft()
			var ya := maxf(water, p[2].y)
			var yb := maxf(water, q[2].y)
			if ya > p[2].y + 0.001 or yb > q[2].y + 0.001:
				m._quad(t, m._pt(p[2], k, a), Vector3(k * half, ya, za), Vector3(k * half, yb, zb), m._pt(q[2], k, b), Vector3(k, 0, 0), FOUL, plain, 0.8)
			m._quad(t, Vector3(k * half, ya, za), m._pt(p[3], k, a), m._pt(q[3], k, b), Vector3(k * half, yb, zb), Vector3(k, 0, 0), Color.WHITE, paint, 0.55)
			# The rail, and the inside down to the deck.
			m._soft()
			m._quad(t, Vector3(k * half, p[3].y, za), Vector3(k * in_, p[3].y, za), Vector3(k * in_, q[3].y, zb), Vector3(k * half, q[3].y, zb), Vector3.UP, Color.WHITE, paint, 0.5)
			m._soft()
			m._quad(t, Vector3(k * in_, p[3].y, za), Vector3(k * in_, f, za), Vector3(k * in_, f, zb), Vector3(k * in_, q[3].y, zb), Vector3(-k, 0, 0), Color.WHITE * 0.92, paint, 0.6)
	for k: float in [-1.0, 1.0]:         # the ends of the sides, where the ramp shuts against them
		m._soft()
		var top: float = m._top_at(0.0)
		m._quad(t, Vector3(k * in_, m._keel_at(0.0), n0), Vector3(k * half, m._keel_at(0.0), n0), Vector3(k * half, top, n0), Vector3(k * in_, top, n0), Vector3.FORWARD, Color.WHITE, paint, 0.5)
	m._soft()
	m._quad(t, Vector3(-in_, m._keel_at(0.0), n0), Vector3(in_, m._keel_at(0.0), n0), Vector3(in_, f, n0), Vector3(-in_, f, n0), Vector3.FORWARD, STEEL, metal, 0.6)
	m._soft()
	m._quad(t, Vector3(-in_, f, n0), Vector3(in_, f, n0), Vector3(in_, f, z1), Vector3(-in_, f, z1), Vector3.UP, DECKING, metal, 0.62)
	# The step up to the helm, and stairs into it on the left.
	var run: float = m.Boat.STAIR
	m._box(t, Vector3(in_ * 2.0, stand - f, n1 - z1 - run), Vector3(0, (stand + f) * 0.5, (n1 + z1 + run) * 0.5), Color.WHITE * 0.9, paint, 0.6, Basis(), 0.0)
	m._box(t, Vector3(in_ + 0.92, stand - f, run), Vector3((in_ - 0.92) * 0.5, (stand + f) * 0.5, z1 + run * 0.5), Color.WHITE * 0.9, paint, 0.6, Basis(), 0.0)
	m._box(t, Vector3(in_ * 2.0 - 0.04, 0.012, n1 - z1 - run - 0.1), Vector3(0, stand + 0.006, (n1 + z1 + run - 0.06) * 0.5), GRIP, plain, 0.95)
	m._box(t, Vector3(in_ + 0.86, 0.012, run), Vector3((in_ - 0.92) * 0.5, stand + 0.006, z1 + run * 0.5 + 0.02), GRIP, plain, 0.95)
	for i in STEPS:
		var y := f + (stand - f) * (i + 1.0) / (STEPS + 1.0)
		var z := z1 + run * float(i) / STEPS
		m._box(t, Vector3(in_ - 0.92, y - f, run / STEPS), Vector3(-(in_ + 0.92) * 0.5, (y + f) * 0.5, z + run * 0.5 / STEPS), Color.WHITE * 0.9, paint, 0.6, Basis(), 0.0)
		m._box(t, Vector3(in_ - 0.98, 0.012, run / STEPS - 0.05), Vector3(-(in_ + 0.92) * 0.5, y + 0.006, z + run * 0.5 / STEPS + 0.02), GRIP, plain, 0.95)
		m._box(t, Vector3(in_ - 0.92, 0.035, 0.014), Vector3(-(in_ + 0.92) * 0.5, y - 0.02, z - 0.004), YELLOW, plain, 0.6)
	# The transom.
	m._box(t, Vector3(half * 2.0, float(m.s.belt) - float(m._keel_at(1.0)), 0.16), Vector3(0, (float(m.s.belt) + float(m._keel_at(1.0))) * 0.5, n1 - 0.08), Color.WHITE, paint, 0.55, Basis(), 0.0)
	if m.low:
		return
	for k: float in [-1.0, 1.0]:
		var line: Array = []             # two rubber strakes, one at the deck and one under the rail
		var under: Array = []
		for i in 13:
			var u := i / 12.0
			line.append(Vector3(k * (half + 0.012), m._top_at(u) - 0.07, m._z(u)))
			under.append(Vector3(k * (half + 0.012), f + 0.02, m._z(u)))
		m._bar(t, line, 0.045, RUBBER, plain, 0.85)
		m._bar(t, under, 0.04, RUBBER, plain, 0.85)
		var z := n0 + 0.35
		while z < n1 - 0.3:              # frames, welded on outside and in
			var u: float = m._t_at(z)
			var y: float = m._top_at(u)
			m._box(t, Vector3(0.035, y - f - 0.2, 0.05), Vector3(k * (half + 0.012), (y + f) * 0.5 - 0.02, z), Color.WHITE * 0.95, paint, 0.55)
			if z < z1:
				m._box(t, Vector3(0.05, y - f - 0.03, 0.055), Vector3(k * (in_ - 0.02), (y + f) * 0.5, z), Color.WHITE * 0.85, paint, 0.6)
				# a ring in the deck to tie down to
				m._box(t, Vector3(0.13, 0.006, 0.13), Vector3(k * (in_ - 0.30), f + 0.004, z), STEEL * 1.3, metal, 0.5)
				m._ring(t, 0.0, 0.045, 0.030, STEEL * 1.9, Vector3(k * (in_ - 0.30), f + 0.012, z))
			z += RIB
		# Where the wheels go: grit in the paint, worn through in the middle.
		m._box(t, Vector3(0.46, 0.008, z1 - z0 - 0.2), Vector3(k * 0.74, f + 0.005, (z0 + z1) * 0.5), GRIP, plain, 0.97)
	var x := -in_ + 0.12                 # treads pressed into the plate between them
	while x < in_ - 0.1:
		m._box(t, Vector3(0.014, 0.007, z1 - z0 - 0.1), Vector3(x, f + 0.004, (z0 + z1) * 0.5), DECKING * 1.7, metal, 0.5)
		x += 0.24
	m._box(t, Vector3(in_ * 2.0, 0.05, 0.014), Vector3(0, stand - 0.03, z1 + run - 0.006), YELLOW, plain, 0.6)      # mind the step
	m._box(t, Vector3(in_ + 0.92, 0.05, 0.014), Vector3((in_ - 0.92) * 0.5, stand - 0.03, z1 - 0.004), YELLOW, plain, 0.6)


## Posts at the bow with the winch that holds the ramp, cleats, lamps.
static func fittings(m: Object, t: SurfaceTool) -> void:
	var metal: float = m.METAL
	var plain: float = m.PLAIN
	for k: float in [-1.0, 1.0]:
		var foot := post(m, k)
		var y: float = m._top_at(0.04)
		m._box(t, Vector3(0.14, foot.y - y + 0.04, 0.16), Vector3(foot.x, (foot.y + y) * 0.5, foot.z), Color.WHITE, m.PAINT, 0.5, Basis(), 0.12)
		m._box(t, Vector3(0.05, 0.05, 0.08), Vector3(foot.x, foot.y + 0.05, foot.z), m.RED if k < 0.0 else m.GREEN, m.TAIL, 0.2, Basis(), 0.3)
		if m.low:
			continue
		m._drum(t, foot + Vector3(0, -0.03, -0.03), 0.055, 0.09, STEEL * 1.5, metal, 0.4)
		m._box(t, Vector3(0.10, 0.30, 0.26), Vector3(k * (float(m.o.deck.half) - 0.05), y - 0.24, float(m.o.deck.z[0]) + 0.62), STEEL * 0.8, metal, 0.5, Basis(), 0.1)      # its motor
		for u: float in [0.12, 0.50, 0.93]:
			var at := Vector3(k * (float(m.half) - 0.09), m._top_at(u), m._z(u))
			if not m._fit("cleat", 0, at):
				m._bar(t, [at + Vector3(0, 0.03, -0.08), at + Vector3(0, 0.03, 0.08)], 0.011, m.CHROME, metal, 0.3)
	if m.low:
		return
	m._fit("line", 0, Vector3(1.32, float(m.o.stand) + 0.02, 4.2))
	var tire := Vector3(0, 0, 0)         # old tires along both sides, for where there is no fender
	for k: float in [-1.0, 1.0]:
		for z: float in [-3.4, 0.4]:
			tire = Vector3(k * (float(m.half) + 0.09), float(m.o.floor) + 0.26, z)
			for i in 2:
				m._ring(t, k * (0.03 + 0.05 * i), 0.27, 0.15, RUBBER, Vector3(tire.x - k * 0.04, tire.y, tire.z))
			m._bar(t, _hoop(tire, 0.255), 0.055, RUBBER, plain, 0.9)
			m._bar(t, [tire + Vector3(0, 0.22, 0), Vector3(k * float(m.half), m._top_at(m._t_at(z)) + 0.01, z)], 0.010, m.ROPE, plain, 0.95)


static func _hoop(at: Vector3, r: float) -> Array:
	var out: Array = []
	for i in 15:
		out.append(at + Vector3(0, cos(TAU * i / 14.0) * r, sin(TAU * i / 14.0) * r))
	return out


## The top of the post at that side, where the cable to the ramp comes from; m above the keel.
static func post(m: Object, k: float) -> Vector3:
	return Vector3(k * (float(m.half) - 0.09), float(m._top_at(0.04)) + 0.42, float(m.o.deck.z[0]) + 0.18)


## A stand-up console behind glass under a hard top, everything steel.
static func helm(m: Object, t: SurfaceTool, g: SurfaceTool) -> void:
	var plain: float = m.PLAIN
	var metal: float = m.METAL
	var o: Dictionary = m.o
	var f := float(o.stand)
	var hub := Vector3(float(o.helm[0]), float(o.helm[1]), float(o.helm[2]))
	var z := hub.z - 0.33
	m._box(t, Vector3(1.44, hub.y - f - 0.06, 0.38), Vector3(0, (hub.y + f) * 0.5 - 0.03, z), Color.WHITE, m.PAINT, 0.5, Basis(), 0.05)
	m._box(t, Vector3(1.50, 0.045, 0.46), Vector3(0, hub.y - 0.045, z + 0.02), GRIP * 1.3, plain, 0.8)
	m._cluster_at(t, hub, m.BLACK, plain)
	m._throttle(t, Vector3(hub.x + 0.30, hub.y - 0.02, hub.z - 0.14), 2)
	if not m._fit("plotter", 1, Vector3(0.16, hub.y - 0.02, z + 0.06), Basis(Vector3.RIGHT, -0.2)):
		m._box(t, Vector3(0.34, 0.24, 0.04), Vector3(0.16, hub.y + 0.13, z + 0.04), m.BLACK, plain, 0.3, Basis(Vector3.RIGHT, -0.3))
	if not m._fit("vhf", 0, Vector3(0.52, hub.y - 0.02, z + 0.08)):
		m._box(t, Vector3(0.20, 0.09, 0.12), Vector3(0.52, hub.y + 0.04, z + 0.06), m.BLACK, plain, 0.4)
	for i in 4:
		var p: Array = o.seats[i]
		m._pad(t, Vector3(p[0], p[2], p[1]), 0.54, f, Color(0.05, 0.05, 0.053), 0.44)
	# Four posts and a roof, glass in front.
	var top := float(m.s.height) - 0.10
	var a := float(m.s.roof[0])
	var b := float(m.s.roof[1])
	var w := 1.02
	for k: float in [-1.0, 1.0]:
		m._bar(t, [Vector3(k * w, f, a + 0.12), Vector3(k * w, top, a + 0.30)], 0.028, STEEL * 1.2, metal, 0.45)
		m._bar(t, [Vector3(k * w, f, b - 0.10), Vector3(k * w, top, b - 0.22)], 0.028, STEEL * 1.2, metal, 0.45)
		m._bar(t, [Vector3(k * w, top - 0.03, a + 0.28), Vector3(k * w, top - 0.03, b - 0.20)], 0.022, STEEL * 1.2, metal, 0.45)
	m._box(t, Vector3(w * 2.0 + 0.36, 0.07, b - a + 0.1), Vector3(0, top + 0.03, (a + b) * 0.5 + 0.02), Color.WHITE, m.PAINT, 0.4, Basis(), 0.3)
	var low_ := hub.y + 0.10
	m._soft()
	m._pane(g, Vector3(-w + 0.04, low_, a + 0.20), Vector3(w - 0.04, low_, a + 0.20), Vector3(w - 0.04, top - 0.08, a + 0.29), Vector3(-w + 0.04, top - 0.08, a + 0.29), Vector3(0, 0.1, -1), 0, Vector2(0, 1), Vector2(1, 0))
	m._bar(t, [Vector3(-w, low_ - 0.02, a + 0.20), Vector3(w, low_ - 0.02, a + 0.20)], 0.018, STEEL * 1.2, metal, 0.45)
	if m.low:
		return
	m._bar(t, [Vector3(0, low_, a + 0.20), Vector3(0, top - 0.06, a + 0.29)], 0.012, STEEL * 1.2, metal, 0.45)
	var roof := top + 0.065
	if not m._fit("radome", 0, Vector3(0, roof, (a + b) * 0.5 + 0.3)):
		m._drum(t, Vector3(0, roof + 0.10, (a + b) * 0.5 + 0.3), 0.24, 0.2, Color(0.5, 0.5, 0.48), plain, 0.4)
	m._fit("searchlight", 0, Vector3(-0.62, roof, a + 0.25))
	for i in 4:                          # lamps for loading at night
		m._box(t, Vector3(0.17, 0.09, 0.06), Vector3((i - 1.5) * 0.44, top - 0.02, a - 0.05), m.LAMP, m.HEAD, 0.2, Basis(Vector3.RIGHT, 0.35), 0.2)
	m._bar(t, [Vector3(0.80, roof, b - 0.15), Vector3(0.84, roof + 1.5, b + 0.05)], 0.009, m.BLACK, plain, 0.5)      # the antenna
	m._bar(t, [Vector3(-0.80, roof, b - 0.15), Vector3(-0.80, roof + 0.45, b - 0.15)], 0.012, m.CHROME, metal, 0.3)
	m._box(t, Vector3(0.06, 0.07, 0.06), Vector3(-0.80, roof + 0.48, b - 0.15), m.LAMP, m.HEAD, 0.2, Basis(), 0.4)
	m._fit("life_ring", 0, Vector3(w + 0.06, f + 1.25, b - 0.55), Basis(Vector3.UP, PI * 0.5))
	for k: float in [-1.0, 1.0]:         # a rail along the edge of the step: nobody should walk off backward
		var from := z1_of(m) + 0.03
		if k > 0.0:
			m._bar(t, [Vector3(1.60, f, from), Vector3(1.60, f + 0.95, from), Vector3(0.80, f + 0.95, from), Vector3(0.80, f, from)], 0.020, YELLOW, plain, 0.5)
			m._bar(t, [Vector3(1.60, f + 0.5, from), Vector3(0.80, f + 0.5, from)], 0.014, YELLOW, plain, 0.5)
		else:
			m._bar(t, [Vector3(-0.86, f, from), Vector3(-0.86, f + 0.95, from), Vector3(-0.30, f + 0.95, from), Vector3(-0.30, f, from)], 0.020, YELLOW, plain, 0.5)


static func z1_of(m: Object) -> float:
	return float(m.o.deck.z[1])


## A plate for the wheels as far as they need it, then bars one can see through, in a frame. From the hinge, -z outward.
static func ramp(m: Object) -> ArrayMesh:
	var t: SurfaceTool = m._new_tool()
	m._off = Vector3(0, 0, 0.00001)      # points here are the ramp's own, not from the keel
	var metal: float = m.METAL
	var plain: float = m.PLAIN
	var long := float(m.o.deck.ramp)
	var w := float(m.o.deck.half) - 0.06
	var solid := 0.95
	m._box(t, Vector3(w * 2.0, 0.045, solid), Vector3(0, -0.024, -solid * 0.5), Color.WHITE, m.PAINT, 0.55, Basis(), 0.0)
	for k: float in [-1.0, 1.0]:
		m._box(t, Vector3(0.10, 0.11, long), Vector3(k * (w - 0.05), -0.056, -long * 0.5), Color.WHITE, m.PAINT, 0.5, Basis(), 0.0)
		m._box(t, Vector3(0.58, 0.05, long - solid), Vector3(k * 0.74, -0.027, -(long + solid) * 0.5), STEEL, metal, 0.6, Basis(), 0.0)      # the tracks go all the way
		m._box(t, Vector3(0.10, 0.012, long), Vector3(k * (w - 0.05), 0.004, -long * 0.5), YELLOW, plain, 0.6)
	m._box(t, Vector3(w * 2.0, 0.07, 0.11), Vector3(0, -0.036, -long + 0.055), Color.WHITE, m.PAINT, 0.5, Basis(), 0.0)
	if m.low:
		m._off = Vector3.ZERO
		return m._made(t)
	var z := -solid - 0.075
	while z > -long + 0.12:
		m._box(t, Vector3(w * 2.0 - 0.18, 0.030, 0.022), Vector3(0, -0.022, z), STEEL * 1.4, metal, 0.5)
		z -= 0.105
	z = -0.12
	while z > -long + 0.05:              # cleats for wet tires
		for k: float in [-1.0, 1.0]:
			m._box(t, Vector3(0.56, 0.018, 0.028), Vector3(k * 0.74, 0.008, z), STEEL * 1.8, metal, 0.45)
		z -= 0.16
	for i in 5:
		m._bar(t, [Vector3(-w + 0.25 + i * (w - 0.25) * 0.5 - 0.10, -0.03, 0.03), Vector3(-w + 0.25 + i * (w - 0.25) * 0.5 + 0.10, -0.03, 0.03)], 0.045, STEEL * 1.2, metal, 0.5)
	m._off = Vector3.ZERO
	return m._made(t)
