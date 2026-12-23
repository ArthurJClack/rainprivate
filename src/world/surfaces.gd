extends RefCounted
## data/surfaces.json: what the ground is made of. Maps store the row number as one byte, so rows are only appended.

const PATH := "res://data/surfaces.json"

static var _rows: Array = []
static var _index: Dictionary = {}


static func rows() -> Array:
	if _rows.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		var list: Array = d.rows
		for i in list.size():
			_index[String((list[i] as Dictionary).id)] = i
		_rows = list
	return _rows


static func index(id: String) -> int:
	rows()
	assert(_index.has(id), "no surface called %s" % id)
	return int(_index.get(id, 0))


static func row(i: int) -> Dictionary:
	return rows()[i]


## By id. A name nobody knows is tarmac.
static func get_def(id: String) -> Dictionary:
	rows()
	return _rows[int(_index.get(id, 0))]


static func color(i: int) -> Color:
	var c: Array = row(i).color
	return Color(float(c[0]), float(c[1]), float(c[2]))
