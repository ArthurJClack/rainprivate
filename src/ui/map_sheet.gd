extends Control
## The map itself, drawn once in world meters (x right, z down) and only moved, turned and scaled after that, by whoever
## shows it. A second layer on top holds the way to the goal.

const Graph := preload("res://src/roads/graph.gd")
const SEA := Color(0.055, 0.115, 0.145)
const LAND := Color(0.115, 0.135, 0.13)
const PIER := Color(0.19, 0.18, 0.155)
const HOUSE := Color(0.205, 0.215, 0.21)
const SHOP := Color(0.27, 0.25, 0.20)
const ROADS := {"freeway": Color(0.62, 0.50, 0.30), "main": Color(0.56, 0.59, 0.58), "street": Color(0.42, 0.45, 0.45), "alley": Color(0.27, 0.29, 0.29), "lane": Color(0.36, 0.38, 0.38), "dirt": Color(0.33, 0.29, 0.22), "trail": Color(0.24, 0.27, 0.21)}
const WAY := Color(1.0, 0.72, 0.28, 0.95)
const FAR := 9000.0

var places: Dictionary = {}
var graph: Graph = null
var way := Way.new()
var heat: RefCounted = null        # src/debug/heat.gd, while F6 shows it
var heat_kind := ""


class Way extends Control:
	var points := PackedVector2Array()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), false)
		if points.size() > 1:
			draw_polyline(points, WAY, 6.5)
			draw_circle(points[-1], 3.25, WAY)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(way)


## center: world x and z in the middle of `rect`; yaw: the way that is up; zoom: px per m.
func show_at(center: Vector2, yaw: float, zoom: float, mid: Vector2) -> void:
	rotation = yaw
	scale = Vector2(zoom, zoom)
	position = mid - (center * zoom).rotated(yaw)


static func _rect(r: Array) -> Rect2:
	return Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))


func _draw() -> void:
	# A Control is only drawn while its own rect is on the screen, and ours is a point: the middle of the world.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), false)
	var land: Array = places.get("land", [])
	var ground := int(places.get("ground", 1))
	draw_rect(Rect2(-FAR, -FAR, FAR * 2.0, FAR * 2.0), SEA if not land.is_empty() else LAND)
	if land.size() > 0 and ground > 1:             # inland it goes on
		draw_rect(Rect2(float(land[0][0]), -FAR, FAR, FAR * 2.0), LAND)
	for i in land.size():
		var r: Array = land[i]
		if i == ground:                # the lakes and the harbor go on the land, and the piers and islands on them
			for w: Array in places.get("water", []):
				draw_rect(_rect(w), SEA)
		draw_rect(_rect(r), LAND if i < ground else PIER)
	for p: Dictionary in places.get("parcels", []):
		if p.has("x0") and not String(p.use) in ["parking", "gas", "charge", "wash", "impound"]:
			draw_rect(Rect2(p.x0, p.z0, float(p.x1) - float(p.x0), float(p.z1) - float(p.z0)).grow(-0.6), SHOP if p.use in ["shop", "bar", "cafe"] else HOUSE)
	if graph == null:
		return
	for cls: String in ["trail", "dirt", "alley", "lane", "street", "main", "freeway"]:      # the big ones on top
		for e: Dictionary in graph.edges:
			if e.cls != cls or String(e.deck) in Graph.HIDDEN:
				continue
			var line := PackedVector2Array()
			for q: Vector3 in e.points:
				line.append(Vector2(q.x, q.z))
			draw_polyline(line, ROADS[cls], float(e.width))
			for q: Vector2 in [line[0], line[-1]]:
				draw_circle(q, float(e.width) * 0.5, ROADS[cls])
	if heat != null:
		heat.call(&"paint", self, heat_kind)
