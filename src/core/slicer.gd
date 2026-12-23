extends RefCounted
## Spreads many small jobs over frames. Each system has its own queue and its own budget in ms. A job only starts if
## the longest recent job would still fit, so a frame stays inside its budget as long as single jobs are small.

var now_us: Callable = Time.get_ticks_usec          # tests swap in a fake clock
var _queues: Dictionary = {}       # system -> {jobs: Array[Callable], at: int, peak: float}


func add(system: StringName, job: Callable) -> void:
	if not _queues.has(system):
		_queues[system] = {"jobs": [], "at": 0, "peak": 0.0}
	(_queues[system].jobs as Array).append(job)


func pending(system: StringName) -> int:
	var q: Dictionary = _queues.get(system, {})
	return 0 if q.is_empty() else (q.jobs as Array).size() - int(q.at)


## Runs jobs for up to budget_ms, always at least one so nothing starves. Returns how many ran.
func run(system: StringName, budget_ms: float) -> int:
	if pending(system) == 0:
		return 0
	var q: Dictionary = _queues[system]
	var jobs: Array = q.jobs
	var budget := budget_ms * 1000.0
	var start := int(now_us.call())
	var t := start
	var n := 0
	while int(q.at) < jobs.size() and (n == 0 or (t - start) + float(q.peak) <= budget):
		var job: Callable = jobs[int(q.at)]
		q.at = int(q.at) + 1
		job.call()
		var t2 := int(now_us.call())
		q.peak = maxf(float(t2 - t), float(q.peak) * 0.98)       # a slow job is remembered, then forgotten
		t = t2
		n += 1
	if int(q.at) >= jobs.size():
		jobs.clear()
		q.at = 0
	elif int(q.at) > 1024:
		q.jobs = jobs.slice(int(q.at))
		q.at = 0
	return n
