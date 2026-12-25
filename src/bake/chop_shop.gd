extends RefCounted
## Lowtide Auto, the garage under the viaduct: data/vehicles/chop_shop.json laid out round where Birdie stands.

const FILE := "res://data/vehicles/chop_shop.json"
const BUYERS := "res://data/vehicles/buyers.json"


## b: src/bake/buildings.gd.
static func make(b: Object) -> void:
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not (t.maps as Array).has(b.src.name):
		return
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BUYERS)).place
	var home := Vector3(float(p.x), float(p.y), float(p.z))
	b._at(home)
	var at: Vector3 = home - (b._o as Vector3)
	for x: Array in t.boxes:
		var xf := Transform3D(Basis(Vector3.UP, float(x[5])), at + _v(x[2]))
		b._m.box(StringName(x[0]), b.C.PROPS, _v(x[1]), xf, _color(x[3]), Vector2(float(x[4]), 0.0))
	b._text(at + _v(t.sign), Vector3.BACK, p.name, float(t.sign[3]), _color(t.sign[4]), 1.5, b.C.BUILDINGS)
	var lamps: Array = []
	for l: Array in t.lamps:
		var q := home + _v(l)
		b._pool(Vector3(q.x, home.y, q.z), 0.0, [0.0, float(t.light[0]), _color(t.light[1])])
		lamps.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)])
	b.src.places.get_or_add("service", []).append({"kind": "chop", "id": "lowtide", "brand": p.name, "lamps": lamps,
		"x0": home.x - 1.5, "x1": home.x + 10.0, "z0": home.z - 9.2, "z1": home.z + 4.0, "y": home.y})
	for x: Array in t.props:
		var row: Array = [x[0], snappedf(home.x + float(x[1]), 0.001), snappedf(home.y + (float(x[4]) if x.size() > 4 else 0.0), 0.001), snappedf(home.z + float(x[2]), 0.001), x[3]]
		if x[0] in ["firebarrel", "worklight"]:
			row.append_array([0.0, 0.0])                # flat under their light
		b.src.places.props.append(row)


static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _color(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))
