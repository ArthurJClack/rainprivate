extends RefCounted
## A saved world meets a map that isn't the one it was made on: the small town grew into the city, or somebody baked it with
## another lamp post. What people own comes along (cars they drove, cases and bags, money, stores, cases with the police);
## what only stood in the street starts over, because its numbers mean something else now.

const Ids := preload("res://src/core/ids.gd")

const BEFORE := {"halloway": "waterfront"}       # map -> the one it grew out of: its save is taken over, once


## Before any system reads the state. props: how many stand in the street on this map; spares: how many more there are for
## cases and bags. Host.
static func settle(state: RefCounted, map: String, props: int, spares: int) -> void:
	var p: Dictionary = state.props
	var was := String(p.get("map", BEFORE.get(map, map)))
	var of := int(p.get("of", 0))
	if of != 0 and of != props + spares:
		var first := of - int(p.get("spares", spares))
		var shift := props - first
		var kept := {}
		for i: int in p.get("moved", {}):
			if i >= first or shift == 0:      # only more of the others: the street is the same
				kept[i + shift] = p.moved[i]
		p.moved = kept
		var tied := {}
		for i: int in p.get("tied", {}):
			tied[i + (shift if i >= first else 0)] = p.tied[i]
		p.tied = tied
		p.of = props + spares
		for id: int in state.entities.of_kind(Ids.Kind.LOAD):
			var l: Dictionary = state.entities.section(id, &"load")
			l["n"] = int(l.get("n", -1)) + shift
	p["map"] = map
	p["spares"] = spares
	if of == 0 or was == map:
		return
	var full := {}                     # cars with something in the trunk
	for id: int in state.entities.of_kind(Ids.Kind.LOAD):
		full[int((state.entities.section(id, &"load") as Dictionary).get("car", 0))] = true
	for id: int in state.entities.of_kind(Ids.Kind.CAR):
		var c: Dictionary = state.entities.section(id, &"car")
		if float(c.get("used", -1.0)) < 0.0 and not full.has(id):
			state.entities.remove(id)
			continue
		c["owner"] = -1
		c["whose"] = false
	p["park"] = true                   # src/vehicles/cars.gd fills the curbs again
	for what: String in ["minds", "turns", "gone", "away", "stayed", "posts", "died", "marks", "graves", "ward", "jail"]:        # other people live here
		(state.people as Dictionary).erase(what)
	(state.doors as Dictionary).clear()
