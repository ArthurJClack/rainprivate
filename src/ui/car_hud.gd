extends Control
## At the wheel: speed, revs as a strip that fills toward the red, the gear, lamps that are lit. Redraws on change.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const INK := Color(0.92, 0.94, 0.92)
const LOW := Color(1.0, 0.45, 0.25)
const DARK := Color(0.02, 0.03, 0.03, 0.45)
const GREEN := Color(0.45, 0.95, 0.45)
const MPH := 2.236936

var _now: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## What the lever shows.
static func gear(c: Car) -> String:
	if c is Cars.Bike:
		return c.gear_text()
	var g := c.gear_now()
	if c.manual():
		return "R" if g < 0 else ("N" if g == 0 else str(g))
	match c.selector:
		Car.Sel.PARK: return "P"
		Car.Sel.REVERSE: return "R"
		Car.Sel.NEUTRAL: return "N"
		Car.Sel.DRIVE: return "D"
	return "M%d" % g


func tell(r: Cars.Row) -> void:
	var now: Array = []
	if r != null and r.car != null:
		var c := r.car
		var blink := fmod(Time.get_ticks_msec() / 1000.0, 0.72) < 0.38
		now = [roundi(absf(c.speed) * MPH), snappedf(c.rpm() / c.drivetrain.rev_limit, 0.01), snappedf(c.drivetrain.redline / c.drivetrain.rev_limit, 0.01), gear(c), c.light_mode, r.signals if blink else 0, c.handbrake_input > 0.3, snappedf(c.fuel_l / c.fuel_tank, 0.05), c.drivetrain.running]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	if _now.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var right := size.x - 28 * k
	var y := size.y - 74 * k
	var n := str(_now[0])
	VFont.draw(self, Vector2(right - 38 * k - VFont.width(n, 34 * k), y), n, 34 * k, INK, 2.8 * k)
	VFont.draw(self, Vector2(right - VFont.width("MPH", 10 * k), y + 24 * k), "MPH", 10 * k, Color(INK, 0.7), 1.3 * k)
	var g := String(_now[3])
	VFont.draw(self, Vector2(right - 170 * k, y + 6 * k), g, 26 * k, LOW if float(_now[1]) > float(_now[2]) else INK, 2.4 * k)
	# Revs, a cell each 5 %.
	var w := 170.0 * k
	for i in 20:
		var u := (i + 1) / 20.0
		var red := u > float(_now[2]) + 0.001
		var on := float(_now[1]) >= u - 0.025
		draw_rect(Rect2(right - w + i * w / 20.0, y + 44 * k - i * 0.35 * k, w / 20.0 - 1.5 * k, (7 + i * 0.35) * k), (LOW if red else INK) if on else (Color(LOW, 0.25) if red else DARK))
	var x := right - w
	y -= 16 * k
	for l: Array in [["<", int(_now[5]) & Cars.F.LEFT, GREEN], [">", int(_now[5]) & Cars.F.RIGHT, GREEN], ["LOW" if int(_now[4]) == 1 else "HIGH", int(_now[4]), GREEN if int(_now[4]) == 1 else Color(0.45, 0.65, 1.0)], ["BRAKE", int(_now[6]), LOW], ["FUEL", int(float(_now[7]) < 0.12), LOW], ["OFF", int(not bool(_now[8])), Color(INK, 0.7)]]:
		if int(l[1]) != 0:
			VFont.draw(self, Vector2(x, y), l[0], 9 * k, l[2], 1.4 * k)
		x += VFont.width(l[0], 9 * k) + 9 * k if String(l[0]).length() > 1 and int(l[1]) != 0 else (14 * k if String(l[0]).length() == 1 else 0.0)
	Cost.end(&"car_hud", t0)
