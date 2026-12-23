extends RefCounted
## Stable 64-bit ids: 7 bits of kind, 56 bits of counter, always positive, never reused (the counters are saved).
## Only the host mints. A client that needs one asks the host for it, so ids can't collide.

enum Kind { NONE, PERSON, CAR, ITEM, BAG, STASH, LOAD, CELL, PROP, SPILL }     # saved: only append

const SHIFT := 56
const MASK := (1 << SHIFT) - 1

var can_mint := true               # false on a client
var _next: Dictionary = {}         # kind -> last counter handed out


func mint(kind: int) -> int:
	if not can_mint:
		push_error("ids: only the host mints")
		return 0
	assert(kind > 0 and kind < 128)
	var n: int = int(_next.get(kind, 0)) + 1
	_next[kind] = n
	return (kind << SHIFT) | n


static func kind_of(id: int) -> int:
	return id >> SHIFT


static func number_of(id: int) -> int:
	return id & MASK


static func text(id: int) -> String:
	var k := kind_of(id)
	var names := Kind.keys()
	return "%s#%d" % [String(names[k]).to_lower() if k < names.size() else str(k), number_of(id)]


func snapshot() -> Dictionary:
	return _next.duplicate()


func restore(d: Dictionary) -> void:
	_next = d.duplicate()
