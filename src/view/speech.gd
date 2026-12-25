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
var _lines: Dictionary = {}        # id -> [label, s left, how tall they stand]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func say(id: int, text: String, s: float) -> void:
	if not _there(id):
		return                         # nobody we can see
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
	_lines[id] = [l, s]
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


func _put(id: int, l: Label3D) -> void:
	if people._at.has(id):
		l.position = (people._at[id][0] as Vector3) + Vector3.UP * 2.0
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
