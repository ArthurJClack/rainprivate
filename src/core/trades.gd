extends RefCounted
## What a business does, whatever it is called: "DEAD WAX" sells RECORDS. Everything that reads signs for words (what a room is
## furnished as, the phone's lists, clothes shops, banks) asks here first, so names in data/trade_names.json and chains in
## data/brands.json are free to be anything. Any thread, once prepare() was called.

const NAMES := "res://data/trade_names.json"
const BRANDS := "res://data/brands.json"

static var _of: Dictionary = {}        # name on the sign -> trade
static var _lock := Mutex.new()


static func prepare() -> void:
	_lock.lock()
	if _of.is_empty():
		var of: Dictionary = {}
		var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NAMES))
		names.erase("_schema")
		for use: String in names:
			for trade: String in names[use]:
				for n: String in names[use][trade]:
					of[n] = trade
		var brands: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BRANDS))
		for id: String in brands:
			if not id.begins_with("_") and (brands[id] as Dictionary).has("chain"):
				of[String(brands[id].text)] = String(brands[id].chain.trade)
		_of = of
	_lock.unlock()


## The words that say what it does: its trade, or the name itself if nobody told us.
static func words(name: String) -> String:
	prepare()
	return _of.get(name.to_upper(), name)


## To be searched: the name and what it does.
static func both(name: String) -> String:
	prepare()
	return "%s %s" % [name, _of[name.to_upper()]] if _of.has(name.to_upper()) else name


## The trade if the name itself doesn't say it, "" if it does.
static func untold(name: String) -> String:
	prepare()
	var trade: String = _of.get(name.to_upper(), "")
	for w in trade.split(" ", false):
		if w.length() > 2 and name.to_upper().contains(w.trim_suffix("S")):
			return ""
	return trade
