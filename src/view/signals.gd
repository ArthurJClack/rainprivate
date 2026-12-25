extends MultiMeshInstance3D
## The lamps of the traffic lights: one lit square in each head, moved to the color it has now, a
## green arrow while those across have to wait, a hand or somebody walking for people on foot. The posts are props
## ("signal" in data/props.json); one that was knocked down is dark. Child of the floating origin.

const Graph := preload("res://src/roads/graph.gd")
const Props := preload("res://src/props/props.gd")
const Poles := preload("res://src/props/poles.gd")
const Origin := preload("res://src/world/origin.gd")
const Signs := preload("res://src/traffic/control.gd")
const HEADS := [Vector3(-4.2, 5.1, 0.145), Vector3(0, 3.0, 0.385)]
const ARROW := Vector3(-4.55, 4.78, 0.13)
const WALK := Vector3(-0.35, 2.42, 0)        # looks at who comes across this arm
const COLORS := [Color(0.95, 0.03, 0.02), Color(0.95, 0.42, 0.02), Color(0.03, 0.75, 0.30)]      # alpha: which shape
const GO := Color(0.03, 0.75, 0.30, 0.75)
const STAY := Color(0.95, 0.30, 0.02, 0.5)
const WALKS := Color(0.85, 0.9, 0.95, 0.25)
const EACH := 4                    # lamps a post
const RED := 0
const YELLOW := 1
const GREEN := 2
const NONE := 3
const STEP := 0.32                 # m between lamps
const TURNS := 4                   # frames until every post has been looked at

var world: Origin
var props: Props
var graph: Graph
var posts: Array = []              # [prop, node, edge, light or -1, the bend it was put down for]
var _of: Dictionary = {}           # prop -> its place in posts
var _turn := 0
var _all := true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in props.list.size():
		if String(props.list[i][0]) == "signal":
			var p := Signs.arm_of(graph, props.home[i])
			if not p.is_empty():
				_of[i] = posts.size()
				posts.append([i, p[0], p[1], -1, PackedByteArray()])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	mm.mesh = quad
	mm.instance_count = posts.size() * EACH
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/signal.gdshader")
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9000, -100, -9000), Vector3(18000, 600, 18000))
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for p: Array in posts:
			p[3] = -1
		_all = true)


## What a post shows: lamp | arrow << 2 | walk (0 nothing, 1 a hand, 2 somebody walking) << 3.
static func shows(g: Graph, n: int, edge: int, t: float) -> int:
	var state := int(g.out.get(n, Graph.Out.WORKS))
	if state in [Graph.Out.DARK, Graph.Out.COP]:
		return NONE
	var on := fposmod(t, 1.0) < 0.55
	var now := g.light(n, edge, t)
	var lamp := NONE
	match now:
		Graph.Light.FLASH_RED: lamp = RED if on else NONE
		Graph.Light.FLASH_YELLOW: lamp = YELLOW if on else NONE
		Graph.Light.RED: lamp = RED
		Graph.Light.YELLOW: lamp = YELLOW
		Graph.Light.GREEN: lamp = GREEN
	var walk := 0
	if g.phased(n):                    # across this arm, while its cars stand
		walk = 1
		if now == Graph.Light.RED:
			walk = 2 if g.light(n, edge, t + 7.0) == Graph.Light.RED else int(on)
	return lamp | int(g.arrow(n, edge, t)) << 2 | walk << 3


## Every frame, a quarter of the posts each time; all of them after the origin has moved.
func update() -> void:
	var t := Clock.tick_count * Clock.DT
	_turn = (_turn + 1) % TURNS
	var by := 1 if _all else TURNS
	var due: Array = range(0 if _all else _turn, posts.size(), by)
	for i: int in props.stirring:      # a post that swings takes its lamps along
		if _of.has(i):
			due.append(_of[i])
	for k: int in due:
		var p: Array = posts[k]
		var now := shows(graph, p[1], p[2], t)
		if (props.moved.has(p[0]) or Game.props.has(int(p[0]) + 1)) and not _works(p[0]):
			now = NONE
		if now == int(p[3]) and not props.stirring.has(p[0]) and not props.poles.sways.has(p[0]) and props.bent(p[0]) == p[4]:
			continue
		p[3] = now
		p[4] = props.bent(p[0]) if not props.stirring.has(p[0]) else null
		var lamp := now & 3
		for h in 2:
			_lamp(k * EACH + h, props.spot(p[0], (HEADS[h] as Vector3) + Vector3.UP * STEP * (1 - lamp)), COLORS[lamp] if lamp != NONE else Color.BLACK, lamp != NONE)
		_lamp(k * EACH + 2, props.spot(p[0], ARROW), GO, now & 4 != 0)
		_lamp(k * EACH + 3, props.spot(p[0], WALK) * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO), STAY if now >> 3 == 1 else WALKS, now >> 3 != 0)
	_all = false


## Still on its bolts, and not bent so far that the wires are out.
func _works(i: int) -> bool:
	return props.flags(i) & (Props.F.LOOSE | Props.F.BROKEN) == 0 and props.lean(i) < Poles.DARK


func _lamp(i: int, at: Transform3D, color: Color, on: bool) -> void:
	if not on:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 500.0))
		return
	multimesh.set_instance_transform(i, Transform3D(at.basis, world.from_world(at.origin.x, at.origin.y, at.origin.z)))
	multimesh.set_instance_color(i, color)


## What wet ground shows of them (Lamplight.movers): the lower head of every post that faces us.
func lit(eye: Vector3, reach: float, out: Array) -> void:
	for p: Array in posts:
		var lamp: int = int(p[3]) & 3
		if int(p[3]) < 0 or lamp == NONE:
			continue
		var home: Transform3D = props.home[p[0]]
		var at := world.from_world(home.origin.x, home.origin.y, home.origin.z)
		var d := at.distance_to(eye)
		if d < reach and home.basis.z.dot(eye - at) > 0.0:
			var head := props.spot(p[0], (HEADS[0] as Vector3) + Vector3.UP * STEP * (1 - lamp)).origin
			out.append([d, world.from_world(head.x, head.y, head.z), COLORS[lamp], 0.7])
