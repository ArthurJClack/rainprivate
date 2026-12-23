extends RefCounted
## Bytes per second, by section and by player, over the last second and at the worst second.
## Every packet also counts HEADER bytes: what UDP and ENet put around it.

const HEADER := 40

var out: Dictionary = {}           # name -> bytes/s
var peak: Dictionary = {}          # name -> the worst second
var total: Dictionary = {}         # name -> bytes since start
var _this: Dictionary = {}
var _at := 0.0
var seconds := 0


func add(name: Variant, bytes: int) -> void:
	_this[name] = int(_this.get(name, 0)) + bytes
	total[name] = int(total.get(name, 0)) + bytes


## Every frame.
func roll(now: float) -> void:
	if _at == 0.0:
		_at = now
	if now - _at < 1.0:
		return
	var s := now - _at
	_at = now
	seconds += 1
	for n: Variant in out:
		out[n] = 0.0
	for n: Variant in _this:
		out[n] = float(_this[n]) / s
		peak[n] = maxf(float(peak.get(n, 0.0)), float(out[n]))
	_this.clear()


func kbit(name: Variant) -> float:
	return float(out.get(name, 0.0)) * 8.0 / 1000.0


func peak_kbit(name: Variant) -> float:
	return float(peak.get(name, 0.0)) * 8.0 / 1000.0


func forget(name: Variant) -> void:
	for t: Dictionary in [out, peak, total, _this]:
		t.erase(name)
