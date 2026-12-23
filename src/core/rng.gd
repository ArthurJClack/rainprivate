extends RefCounted
## Named random streams from one world seed: rng.stream("traffic"). Each stream only depends on the seed and its name,
## so drawing more numbers in one system never changes another, and host, client and tests agree.

var world_seed := 0
var _streams: Dictionary = {}      # name -> RandomNumberGenerator


func _init(p_seed: int = 0) -> void:
	world_seed = p_seed


func stream(name: String) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = _streams.get(name)
	if r == null:
		r = RandomNumberGenerator.new()
		r.seed = mix(world_seed, name)
		_streams[name] = r
	return r


## 64-bit FNV-1a over the name, folded with the seed. Not String.hash(), which is 32-bit and not promised to stay put.
static func mix(p_seed: int, name: String) -> int:
	var h := -3750763034362895579
	for b: int in name.to_utf8_buffer():
		h = (h ^ b) * 1099511628211
	h ^= p_seed * -7046029254386353131
	h ^= (h >> 31) & 0x1FFFFFFFF
	return h * -4658895280553007687


func snapshot() -> Dictionary:
	var states: Dictionary = {}
	for n: String in _streams:
		states[n] = (_streams[n] as RandomNumberGenerator).state
	return {"seed": world_seed, "states": states}


func restore(d: Dictionary) -> void:
	world_seed = int(d.seed)
	_streams.clear()
	var states: Dictionary = d.states
	for n: String in states:
		stream(n).state = int(states[n])
