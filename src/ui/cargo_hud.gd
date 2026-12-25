extends Control
## What is in the car we sit in, as one symbol in status.gd: the ring is how much of the room it takes. Red: people can see
## it, or it is losing its worth.

const Look := preload("res://src/ui/look.gd")
const Status := preload("res://src/ui/status.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Models := preload("res://src/vehicles/models.gd")
const GOES_OFF := 0.8              # of its price

var loads: Loads = null
var status: Status = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## car: the one we are in, 0: none.
func tell(car: int, model: String) -> void:
	if loads == null or car == 0 or not loads.manifest.has(car) or (loads.manifest[car] as Array).is_empty():
		status.put("load", "box", 0.0, Look.INK, false, false)
		return
	var worth := 1.0
	for x: Array in loads.manifest[car]:
		worth = minf(worth, float(x[1]))
	var full := clampf(loads.used(car) / maxf(float(Models.row(model).room), 1.0), 0.0, 1.0)
	status.put("load", "box", full if visible else -1.0, Look.LOW if Loads.in_the_open(model) or worth < GOES_OFF else Look.INK, false, visible)
