extends "res://src/phone/app.gd"
## Jotter: what we have noticed about shops while they were open, one page for each. It all comes from
## src/crime/store_security.gd `notes`; nothing here asks the host.

const Firms := preload("res://src/economy/firms.gd")

var _places: Dictionary = {}       # id of a shop -> Vault.Place


func _notes() -> Dictionary:
	return phone.vault.notes if phone.vault != null else {}


func _shop(shop: String) -> Array:
	for p: RefCounted in phone.vault.all if not _places.has(shop) else []:
		if p.id == shop:
			_places[shop] = p
	return [Firms.name_of(_places[shop]), _places[shop].room.at] if _places.has(shop) else ["A shop", Vector3.ZERO]


static func small(text: String) -> String:
	return text.left(1) + text.substr(1).to_lower()


func page(name: String, arg: Variant) -> Dictionary:
	var notes := _notes()
	if name == "shop" and notes.has(arg):
		var k: Dictionary = notes[arg]
		var s := _shop(arg)
		var out: Array = []
		var missing: Array = []
		for w: String in row.what:
			if k.has(w):
				out.append(line(small(String(k[w])), String(row.what[w])))
			else:
				missing.append(String(row.what[w]).to_lower())
		if not missing.is_empty():
			out.append(words("%s: %s." % [row.none, ", ".join(missing)]))
		out.append(button("Go there", ["route", s[1], s[0]]))
		return {"title": String(s[0]), "rows": out}
	var out: Array = []
	var list := notes.keys()
	list.sort_custom(func(a: String, b: String) -> bool: return float(notes[a].get("at", 0.0)) > float(notes[b].get("at", 0.0)))
	for id_: String in list:
		var k: Dictionary = notes[id_]
		out.append(line(String(_shop(id_)[0]), small(String(k.get("safe", k.get("hours", "")))), "%d" % (k.size() - 1), ["go", "shop", id_], k.has("code")))
	return {"title": "Jotter", "rows": out, "empty": "Nothing yet. Look around in a shop while it is open."}


func pages() -> Array:
	var out: Array = [["home", null]]
	for id_: String in _notes():
		out.append(["shop", id_])
	return out
