extends MultiMeshInstance3D
## The lamps of the traffic lights: one lit square in each head, moved to the color it has now. The posts are props
## ("signal" in data/props.json); one that was knocked down is dark. Child of the floating origin.

const Graph := preload("res://src/roads/graph.gd")
const Props := preload("res://src/props/props.gd")
const Origin := preload("res://src/world/origin.gd")
const HEADS := [Vector3(-4.2, 5.1, 0.145), Vector3(0, 3.0, 0.385)]
const COLORS := {Graph.Light.RED: Color(0.95, 0.03, 0.02), Graph.Light.YELLOW: Color(0.95, 0.42, 0.02), Graph.Light.GREEN: Color(0.03, 0.75, 0.30)}
const STEP := 0.32                 # m between lamps

var world: Origin
var props: Props
var graph: Graph
var posts: Array = []              # [prop, node, edge, light or -1]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in props.list.size():
		if String(props.list[i][0]) == "signal":
			var p := arm_of(graph, props.home[i])
			if not p.is_empty():
				posts.append([i, p[0], p[1], -1])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	mm.mesh = quad
	mm.instance_count = posts.size() * HEADS.size()
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/signal.gdshader")
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9000, -100, -9000), Vector3(18000, 600, 18000))
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for p: Array in posts:
			p[3] = -1)


## Whose light a post is: [node, edge]. The lamps look at the traffic that comes in by that edge.
static func arm_of(g: Graph, home: Transform3D) -> Array:
	var best := 24.0
	var n := -1
	for k in g.nodes.size():
		var d := (g.nodes[k].pos as Vector3).distance_to(home.origin)
		if d < best and not (g.nodes[k].signal as Dictionary).is_empty():
			best = d
			n = k
	if n < 0:
		return []
	for e: int in g.nodes[n].edges:
		if g.heading(e, n).dot(home.basis.z) > 0.9:
			return [n, e]
	return []


func update() -> void:
	var t := Clock.tick_count * Clock.DT
	for k in posts.size():
		var p: Array = posts[k]
		var now: int = graph.light(p[1], p[2], t)
		if props.moved.has(p[0]) or Game.props.has(int(p[0]) + 1):
			now = -2
		if now == int(p[3]):
			continue
		p[3] = now
		var home: Transform3D = props.home[p[0]]
		for h in HEADS.size():
			var i := k * HEADS.size() + h
			if now < 0:
				multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 500.0))
				continue
			var at := home * ((HEADS[h] as Vector3) + Vector3.UP * STEP * (now - 1) * -1.0)
			multimesh.set_instance_transform(i, Transform3D(home.basis, world.from_world(at.x, at.y, at.z)))
			multimesh.set_instance_color(i, COLORS[now])
