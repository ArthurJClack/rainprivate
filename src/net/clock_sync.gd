extends RefCounted
## Keeps a client's Clock on the host's tick, and measures the connection.
## Pings go out twice a second. The host answered some time between our asking and its answer getting here, so every round
## trip says how early and how late its clock can be; what the last few agree on is a far smaller window than any of them.
## A host that stutters loses ticks for good. Then an old trip and a new one can't both be right, and the old ones go.
## Small errors are worked off by running up to 5% fast or slow, bigger ones up to 40%: a second of traffic that takes
## its time instead of all of it hopping back. Only what is hopelessly off jumps.

const EVERY := 0.5
const KEEP := 12
const JUMP := 40.0                 # ticks off before it jumps
const CALM := 1.5                  # ticks off that nobody notices

var rtt := 0.0                     # s, smoothed
var jitter := 0.0                  # s, how much round trips vary
var error := 0.0                   # ticks this machine is behind the host
var synced := false
var _next := 0.0
var _glide := 0.0                  # host_tick() minus local seconds * 30
var _glid := 0.0                   # when that was
var _gliding := false
var _took: Array[float] = []       # s, how long they were on their way
var _trips: Array = []             # [least, most] the host's tick minus local seconds * 30 can be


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
	var least := host_tick - t * Clock.TICK_HZ
	var most := least + trip * Clock.TICK_HZ
	for i in range(_trips.size() - 1, -1, -1):
		if float(_trips[i][0]) > most or float(_trips[i][1]) < least:
			_trips = _trips.slice(i + 1)       # its clock isn't the one it was then
			break
	_trips.append([least, most])
	if _trips.size() > KEEP:
		_trips.pop_front()
	# The middle one of the last few, and how much longer the slow ones took. One that sat through a loading screen says
	# nothing about the line, and would have everybody shown late for seconds.
	_took.append(trip)
	if _took.size() > KEEP:
		_took.pop_front()
	var by := _took.duplicate()
	by.sort()
	var mid: float = by[(by.size() - 1) / 2]
	var slow: float = by[int((by.size() - 1) * 0.7)]
	var k := 0.2 if synced else 1.0
	rtt = lerpf(rtt, mid, k)
	jitter = lerpf(jitter, slow - mid, k)


## What the last few trips make the host's tick right now, with its fraction. Our own until the first answer.
func best() -> float:
	if _trips.is_empty():
		return Clock.tick_count + Clock.alpha()
	var least := -INF
	var most := INF
	for t: Array in _trips:
		least = maxf(least, t[0])
		most = minf(most, t[1])
	return (least + most) * 0.5 + now() * Clock.TICK_HZ


## The same for whatever is drawn or steered by it: every trip moves the best guess a little, and this one glides after it.
func host_tick() -> float:
	var t := now()
	var to := best() - t * Clock.TICK_HZ
	if _trips.is_empty() or not _gliding:
		_gliding = not _trips.is_empty()
		_glide = to
	else:
		_glide = lerpf(_glide, to, 1.0 - exp(-(t - _glid) * (0.7 if absf(to - _glide) < CALM else 4.0)))
	_glid = t
	return _glide + t * Clock.TICK_HZ


## Every frame on a client.
func steer() -> void:
	if not synced and _trips.size() < 3:
		return
	error = best() - (Clock.tick_count + Clock.alpha())
	if absf(error) > JUMP or not synced:
		Clock.jump(roundi(error))
		Clock.rate = 1.0
	else:
		Clock.rate = 1.0 + clampf(error * 0.03, -0.05, 0.05) + clampf((absf(error) - CALM) * 0.05, 0.0, 0.35) * signf(error)
	synced = true


## How far in the past to show things that arrive as snapshots, so late packets don't show. s.
func view_delay(send_every: float) -> float:
	return clampf(send_every + jitter * 2.0, 0.04, 0.3)
