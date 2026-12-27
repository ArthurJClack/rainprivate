extends RefCounted
## Thinks for the residents on another thread: the way across town, and what tomorrow looks like. Whatever is asked in one
## tick is answered exactly LATER ticks on, however fast the thread was, so a replay goes the same way.
##
## The thread only reads: the points people walk along (from a copy of the net, because AStar3D writes into itself), and who
## everybody is. Whoever changes a person calls finish() first.

const Walks := preload("res://src/pop/walks.gd")
const Folk := preload("res://src/pop/folk.gd")
const Days := preload("res://src/pop/days.gd")
const LATER := 2                   # ticks

class Job:
	var who: Object                # the Life it is for
	var ticket := 0                # a way: the one they asked for last is the one they get
	var from := -1
	var to := -1
	var one: Folk.One = null       # a day: whose
	var day := 0
	var ids := PackedInt64Array()
	var plan: Array[Days.Step] = []

var walks: Walks
var days: Days
var waiting := 0                   # us the last answer kept the game waiting
var _asked: Array[Job] = []
var _at_work: Array[Job] = []
var _task := -1
var _due := 0
var _net: AStar3D
var _begun: Array = [false]        # has a thread taken up what is at work?
var _lock := Mutex.new()
var _idle: Array[int] = []         # tasks that came too late to do anything


func _init(p_walks: Walks, p_days: Days) -> void:
	walks = p_walks
	days = p_days
	_net = walks.another_net()


func way(who: Object, ticket: int, from: int, to: int) -> void:
	var j := Job.new()
	j.who = who
	j.ticket = ticket
	j.from = from
	j.to = to
	_asked.append(j)


func day(who: Object, one: Folk.One, d: int) -> void:
	var j := Job.new()
	j.who = who
	j.one = one
	j.day = d
	_asked.append(j)


## Once a tick: what is ready now, in the order it was asked for.
func ready(tick: int, rate: float) -> Array[Job]:
	var out: Array[Job] = []
	if _task >= 0:
		if tick < _due:
			return out
		finish()
	if not _at_work.is_empty():
		out = _at_work
		_at_work = []
	if not _asked.is_empty():
		days.rate = rate               # nobody is reading it just now
		_at_work = _asked
		_asked = []
		_due = tick + LATER
		_begun = [false]
		_task = WorkerThreadPool.add_task(_start.bind(_at_work, _begun), true, "residents")
	return out


## Nobody reads anything any more once this returns.
func finish() -> void:
	if _task < 0:
		return
	var t0 := Time.get_ticks_usec()
	if _claim(_begun):                 # every thread is busy with something else: quicker done than waited for
		_think(_at_work)
		_idle.append(_task)
	else:
		WorkerThreadPool.wait_for_task_completion(_task)
	waiting = Time.get_ticks_usec() - t0
	_task = -1
	for t: int in _idle.duplicate():
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			_idle.erase(t)


## The world goes away.
func close() -> void:
	finish()
	for t in _idle:
		WorkerThreadPool.wait_for_task_completion(t)
	_idle.clear()


## Whoever comes first does the work.
func _claim(begun: Array) -> bool:
	_lock.lock()
	var ours: bool = not begun[0]
	begun[0] = true
	_lock.unlock()
	return ours


func _start(jobs: Array[Job], begun: Array) -> void:
	if _claim(begun):
		_think(jobs)


func _think(jobs: Array[Job]) -> void:
	for j in jobs:
		if j.one != null:
			j.plan = days.plan(j.one, j.day)
		else:
			j.ids = _net.get_id_path(j.from, j.to)
