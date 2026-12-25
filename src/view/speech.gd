extends Node3D
## What people say, over their heads, and over the roof for whoever drives a car (id = the car). Child of the floating origin.

const People := preload("res://src/view/people.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Models := preload("res://src/vehicles/models.gd")
const Look := preload("res://src/ui/look.gd")
const FAR := 26.0                  # m it can be read from
const MOST := 8

var people: People
var fleet: Fleet
var _eye := Vector3.INF
var _lines: Dictionary = {}        # id -> [label, s left, how big the text is, in its own pixels]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func say(id: int, text: String, s: float) -> void:
	if not _there(id):
		return                         # nobody we can see
	for other: int in _lines:          # a crowd that thinks the same says it once
		if other != id and text_of(other) == text and float(_lines[other][1]) > 0.3:
			return
	var l: Label3D
	if _lines.has(id):
		l = _lines[id][0]
	else:
		if _lines.size() >= MOST:
			_end(_lines.keys()[0])
		l = Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.render_priority = 21         # after windshields, which show what was drawn before them
		l.outline_render_priority = 20
		l.font = Look.FONT
		l.font_size = 48
		l.outline_size = 14
		l.outline_modulate = Color(0.02, 0.03, 0.03, 0.6)
		l.pixel_size = 0.0030
		l.width = 620.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		add_child(l)
	l.text = text
	l.offset.y = 0.0
	_lines[id] = [l, s, Look.FONT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, l.width, l.font_size)]
	_put(id, l)


func text_of(id: int) -> String:
	return (_lines[id][0] as Label3D).text if _lines.has(id) else ""


func update(delta: float, eye: Vector3) -> void:
	position = Vector3.ZERO
	_eye = eye
	for id: int in _lines.keys():
		var e: Array = _lines[id]
		e[1] = float(e[1]) - delta
		if float(e[1]) <= 0.0 or not _there(id):
			_end(id)
			continue
		var l: Label3D = e[0]
		_put(id, l)
		var d := l.position.distance_to(eye)
		l.modulate.a = clampf(float(e[1]) / 0.3, 0.0, 1.0) * (1.0 - smoothstep(FAR * 0.7, FAR, d))
		l.outline_modulate.a = l.modulate.a * 0.85
		l.pixel_size = 0.0030 * clampf(d / 5.0, 0.55, 2.4)     # about as big on screen near and far
	_make_room(delta)


## Two who stand together talk at once: the nearer one's words stay where they are, the other's go up over them.
func _make_room(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _lines.size() < 2:
		return
	var view := cam.global_transform.affine_inverse() * global_transform
	var order: Array[int] = []
	order.assign(_lines.keys())
	order.sort_custom(func(a: int, b: int) -> bool: return (_lines[a][0] as Label3D).position.distance_squared_to(_eye) < (_lines[b][0] as Label3D).position.distance_squared_to(_eye))
	var taken: Array[Rect2] = []       # as the eye sees them: m at 1 m away, up is plus
	for id in order:
		var l: Label3D = _lines[id][0]
		var p := view * l.position
		if p.z > -0.3 or l.modulate.a < 0.05:
			continue
		var per := l.pixel_size / -p.z
		var size: Vector2 = (_lines[id][2] as Vector2) * per
		var r := Rect2(Vector2(p.x, p.y) / -p.z - Vector2(size.x * 0.5, 0.0), size)
		var up := 0.0
		for n in taken.size():         # every one of them may push it into the next
			for t in taken:
				if r.intersects(t):
					up += t.end.y - r.position.y + 6.0 * per
					r.position.y = t.end.y + 6.0 * per
		taken.append(r)
		l.offset.y = lerpf(l.offset.y, up / per, 1.0 - exp(-12.0 * delta))


func _put(id: int, l: Label3D) -> void:
	if people._at.has(id):
		l.position = people.where(id) + Vector3.UP * 2.0
		return
	var seat: Vector3 = Models.seats((fleet.cars.rows[id] as Fleet.Cars.Row).model)[0].at
	var xf := fleet.drawn(id)
	l.position = xf * seat + Vector3.UP * 1.75
	if l.position.distance_to(_eye) < 2.4:       # from in there: by the mirror
		l.position = xf * Vector3(0.0, seat.y + 0.88, seat.z - 0.75)


func _there(id: int) -> bool:
	return people._at.has(id) or fleet != null and fleet.cars.rows.has(id)


func _end(id: int) -> void:
	(_lines[id][0] as Label3D).queue_free()
	_lines.erase(id)
