extends RefCounted
## What gets replicated, system by system. Each system registers once, at start-up, under the same name everywhere:
##
##   Net.sections.add("weather", {"snapshot": f, "delta": f, "apply": f, "hz": 1.0})
##     snapshot(peer) -> PackedByteArray             all of it, for a player who just joined
##     delta(peer, since_tick) -> PackedByteArray    what changed after that tick; empty = nothing to send
##     apply(bytes, is_snapshot)                     on the client
##   Reliable and in order. Filter by Net.interest_of(peer) or Streamer.full_cells(peer) if it is about places.
##
##   Net.sections.add_movers(movers)                 things that move: src/net/movers.gd does all of the above

const Movers := preload("res://src/net/movers.gd")

var plain: Dictionary = {}         # name -> {snapshot, delta, apply, every (ticks), since: {peer: tick}}
var movers: Dictionary = {}        # name -> Movers


func add(name: String, spec: Dictionary) -> void:
	assert(not plain.has(name) and not movers.has(name), "section %s is registered twice" % name)
	plain[name] = {"snapshot": spec.snapshot, "delta": spec.get("delta", Callable()), "apply": spec.apply,
		"every": maxi(roundi(Clock.TICK_HZ / float(spec.get("hz", 1.0))), 1), "since": {}}


func add_movers(m: Movers) -> void:
	assert(not plain.has(m.name) and not movers.has(m.name), "section %s is registered twice" % m.name)
	movers[m.name] = m


func remove(name: String) -> void:
	plain.erase(name)
	movers.erase(name)


## Names in a fixed order: a section's place in it is its number on the wire.
func names() -> Array:
	var out: Array = plain.keys() + movers.keys()
	out.sort()
	return out


## Both sides have to agree on the list, or numbers would mean different things.
func fingerprint() -> int:
	return hash(names())


func number(name: String) -> int:
	return names().find(name)


func name_of(n: int) -> String:
	var all := names()
	return String(all[n]) if n >= 0 and n < all.size() else ""
