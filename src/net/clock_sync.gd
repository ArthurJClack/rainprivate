extends RefCounted
## Keeps a client's Clock on the host's tick, and measures the connection.
## Pings go out twice a second. The offset comes from the quickest of the last few round trips, because a quick one
## spent the least time waiting somewhere. Small errors are worked off by running up to 5% fast or slow; big ones jump.

const EVERY := 0.5
const KEEP := 12
const JUMP := 15.0                 # ticks off before it jumps

var rtt := 0.0                     # s, smoothed
var jitter := 0.0                  # s, how much round trips vary
var error := 0.0                   # ticks this machine is behind the host
var synced := false
var _next := 0.0
var _trips: Array = []             # [rtt, host tick minus local seconds * 30]


static func now() -> float:
	return Time.get_ticks_usec() / 1e6


## True when it is time to send another ping.
func due() -> bool:
	if now() < _next:
		return false
	_next = now() + (EVERY if _trips.size() >= 4 else 0.1)
	return true


## The host's answer: our own send time back, and its clock when it answered.
func pong(sent: float, host_tick: float) -> void:
	var t := now()
	var trip := maxf(t - sent, 0.0)
	_trips.append([trip, host_tick + trip * 0.5 * Clock.TICK_HZ - t * Clock.TICK_HZ])
	if _trips.size() > KEEP:
		_trips.pop_front()
	if _trips.size() == 1:
		rtt = trip
	jitter = lerpf(jitter, absf(trip - rtt), 0.2)
	rtt = lerpf(rtt, trip, 0.2)


## The host's tick right now, with its fraction. Our own until the first answer.
func host_tick() -> float:
	if _trips.is_empty():
		return Clock.tick_count + Clock.alpha()
	var best: Array = _trips[0]
	for t: Array in _trips:
		if float(t[0]) <= float(best[0]):
			best = t
	return float(best[1]) + now() * Clock.TICK_HZ


## Every frame on a client.
func steer() -> void:
	if _trips.size() < 3:
		return
	error = host_tick() - (Clock.tick_count + Clock.alpha())
	if absf(error) > JUMP or not synced:
		Clock.jump(roundi(error))
		Clock.rate = 1.0
	else:
		Clock.rate = clampf(1.0 + error * 0.03, 0.95, 1.05)
	synced = true


## How far in the past to show things that arrive as snapshots, so late packets don't show. s.
func view_delay(send_every: float) -> float:
	return clampf(send_every + jitter * 2.0, 0.04, 0.3)
