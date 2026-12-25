extends Control
## The dash of the car we drive: its still half is drawn once into a picture of its own at twice the size (so its edges are
## smooth), the needles over it. `tell()` it every frame; `glass()` is the whole of it as one picture, for the cockpit.

const Face := preload("res://src/ui/dash/face.gd")
const Readings := preload("res://src/ui/dash/readings.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Trinkets := preload("res://src/ui/dash/trinkets.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const FINE := 2.0
const GLASS := 2.2                 # px a unit of the picture in the cockpit
const SWEEP := 1.1                 # s
const QUICK := {"speed": 9.0, "revs": 16.0, "boost": 12.0, "power": 9.0, "air": 3.0, "fuel": 1.6, "temp": 1.6, "oil": 4.0, "volts": 4.0}      # 1/s: how a needle follows

var reads := Readings.new()
var model := ""
var k := 1.0                       # px a unit
var _still := SubViewport.new()
var _face := Face.new()
var _moves := Face.new(true)
var _things := Trinkets.new()
var _whose := 0                    # the car those are from
var _glass: SubViewport = null
var _glass_face: Face = null
var _glass_moves: Face = null
var _shows: Array = []             # what the still half was drawn for
var _was: Array = []
var _needles: Dictionary = {}
var _sweep := 0.0
var _ran := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view(_still)
	add_child(_still)
	_still.add_child(_face)
	add_child(_moves)
	add_child(_things)


static func _view(v: SubViewport) -> void:
	v.transparent_bg = true
	v.disable_3d = true
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED


func units() -> Vector2:
	return _face.wide()


## Every frame at the wheel. dark: it is dark out; cold: it freezes.
func tell(delta: float, r: Cars.Row, p_k: float, dark: bool, cold: bool) -> void:
	reads.read(delta, r, cold)
	var c := r.car
	if model != r.model:
		model = r.model
		_needles.clear()
		_ran = false
	if _whose != r.id:
		_whose = r.id
		_things.dress(r.id, model, Face.rows().get(model, {}) if not Models.bike(model) else {})
	_things.feel(delta, r.vel, r.q)
	var runs := c.drivetrain.running or not c.motor.is_empty() and reads.on
	if runs and not _ran and bool((Face.rows().get(model, {}) as Dictionary).get("sweep", false)):
		_sweep = SWEEP
	_ran = runs
	_sweep = maxf(_sweep - delta, 0.0)
	for what: String in reads.v:
		var to: Variant = reads.v[what]
		if not QUICK.has(what):
			_needles[what] = to
			continue
		var x := float(to) if reads.on else 0.0
		if _sweep > 0.0 and what in ["speed", "revs"]:
			var u := 1.0 - _sweep / SWEEP
			x = maxf(x, (200.0 if what == "speed" else 16000.0) * (1.0 if u < 0.55 else 0.0))
		_needles[what] = lerpf(float(_needles.get(what, 0.0)), x, 1.0 - exp(-float(QUICK[what]) * delta))
	var cracked := 0
	if r.shape != null:
		cracked = (r.shape.panes >> (Dents.WIND * 2)) & 3
	show_as(p_k, Models.color(r.model, r.color).linear_to_srgb(), c.light_mode > 0 and reads.on, dark, cracked, r.id, c.drivetrain.gears.size() if String((Models.row(model).get("bike", {}) as Dictionary).get("push", "none")) == "none" else 1)


## The still half again if anything about it is new, the moving one whenever a needle has moved.
func show_as(p_k: float, paint: Color, lit: bool, dark: bool, cracked: int, seed_: int, gears: int) -> void:
	k = roundf(p_k * 50.0) / 50.0
	var now := [model, k, paint, lit, dark, cracked, seed_, snappedf(reads.red, 50.0)]
	if now != _shows:
		_shows = now
		for f: Face in [_face, _moves, _glass_face, _glass_moves]:
			if f == null:
				continue
			f.design = Face.rows().get(model, {})
			f.paint = paint
			f.lit = lit
			f.dark = dark
			f.broken = cracked
			f.seed_ = seed_
			f.gears = gears
			f.red = reads.red
			f.queue_redraw()
		_moves.scale = Vector2(k, k)
		_things.scale = Vector2(k, k)
		_things.dark = dark
		_things.queue_redraw()
		_face.scale = Vector2(k, k) * FINE
		size = units() * k
		_still.size = Vector2i((units() * k * FINE).ceil()).max(Vector2i(2, 2))
		_still.render_target_update_mode = SubViewport.UPDATE_ONCE
		if _glass != null:
			_glass_views()
		queue_redraw()
		_was = []
	var moved: Array = [reads.on, reads.lamps.keys(), snappedf(_needles.get("speed", 0.0), 0.15), snappedf(_needles.get("revs", 0.0), 12.0), _needles.get("cog", 0), _needles.get("gear", "")]
	for what: String in ["fuel", "temp", "oil", "volts", "air", "power"]:
		moved.append(snappedf(_needles.get(what, 0.0), 0.004))
	moved.append(snappedf(_needles.get("boost", 0.0), 0.1))
	moved.append(snappedf(_needles.get("odo", 0.0), 0.05))
	moved.append(floori(float(_needles.get("clock", 0.0)) / 60.0))
	var blinks := float(_needles.get("revs", 0.0)) > reads.red * 0.98
	if moved == _was and not blinks:
		return
	_was = moved
	for f: Face in [_moves, _glass_moves]:
		if f != null:
			f.shown = _needles
			f.lamps = reads.lamps
			f.on = reads.on
			f.queue_redraw()
	if _glass != null:
		_glass.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw() -> void:
	if model != "":
		draw_texture_rect(_still.get_texture(), Rect2(Vector2.ZERO, Vector2(_still.size) / FINE), false)


## All of it in one picture. Costs nothing until somebody asks, and stops with glass_off().
func glass() -> Texture2D:
	if _glass == null:
		_glass = SubViewport.new()
		_view(_glass)
		add_child(_glass)
		_glass_face = Face.new()
		_glass_moves = Face.new(true)
		_glass.add_child(_glass_face)
		_glass.add_child(_glass_moves)
		_shows = []
	return _glass.get_texture()


func glass_off() -> void:
	if _glass != null:
		_glass.queue_free()
		_glass = null
		_glass_face = null
		_glass_moves = null


func _glass_views() -> void:
	_glass.size = Vector2i((units() * GLASS).ceil()).max(Vector2i(2, 2))
	for f: Face in [_glass_face, _glass_moves]:
		f.scale = Vector2(GLASS, GLASS)
	_glass.render_target_update_mode = SubViewport.UPDATE_ONCE
