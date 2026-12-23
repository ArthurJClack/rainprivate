extends "res://tools/tests/test_base.gd"
## ids, entities, rng streams, the event queue, the clock, the slicer and the cost meter.

const Ids := preload("res://src/core/ids.gd")
const Entities := preload("res://src/core/entities.gd")
const Rng := preload("res://src/core/rng.gd")
const Slicer := preload("res://src/core/slicer.gd")
const Cost := preload("res://src/core/cost.gd")

var _fake_us := 0
var _heard: Array = []


func _ready() -> void:
	Clock.set_process(false)       # the test turns the clock by hand
	_ids()
	_entities()
	_rng()
	_events()
	_clock()
	_slicer()
	_cost()
	done("CORE")


func _ids() -> void:
	var ids := Ids.new()
	var seen: Dictionary = {}
	for i in 1_000_000:
		seen[ids.mint(1 + i % 9)] = true
	check(seen.size() == 1_000_000, "1M mints are all different")
	var car := ids.mint(Ids.Kind.CAR)
	check(car > 0 and Ids.kind_of(car) == Ids.Kind.CAR, "an id knows its kind")
	var again := Ids.new()
	again.restore(ids.snapshot())
	check(not seen.has(again.mint(Ids.Kind.CAR)) and again.mint(Ids.Kind.CAR) != car, "ids aren't reused after a load")


func _entities() -> void:
	var ids := Ids.new()
	var ents := Entities.new()
	var a := ids.mint(Ids.Kind.CAR)
	var b := ids.mint(Ids.Kind.PERSON)
	ents.add(a, 7)
	ents.add(b, 7)
	ents.section(a, &"fuel")["liters"] = 31.5
	check(ents.in_cell(7).size() == 2 and ents.of_kind(Ids.Kind.CAR) == [a], "lookups by cell and kind")
	ents.move(a, 8)
	check(ents.in_cell(7) == [b] and ents.in_cell(8) == [a], "moving changes the cell index")
	var copy := Entities.new()
	copy.restore(bytes_to_var(var_to_bytes(ents.snapshot())))
	check(copy.size() == 2 and float(copy.section(a, &"fuel").liters) == 31.5 and copy.in_cell(8) == [a], "entities survive a snapshot")
	copy.section(a, &"fuel")["liters"] = 0.0
	check(float(ents.section(a, &"fuel").liters) == 31.5, "a snapshot shares nothing with the original")
	ents.remove(a)
	check(not ents.has(a) and ents.in_cell(8).is_empty() and ents.of_kind(Ids.Kind.CAR).is_empty(), "removing clears the indexes")


func _rng() -> void:
	var a := Rng.new(42)
	var b := Rng.new(42)
	for i in 100:
		b.stream("weather").randf()           # drawing from one stream must not move another
	var same := true
	for i in 1000:
		same = same and a.stream("traffic").randi() == b.stream("traffic").randi()
	check(same, "streams repeat for the same seed and don't disturb each other")
	check(Rng.new(43).stream("traffic").randi() != Rng.new(42).stream("traffic").randi(), "another seed gives other numbers")
	check(Rng.new(42).stream("a").randi() != Rng.new(42).stream("b").randi(), "another name gives other numbers")
	var c := Rng.new()
	c.restore(a.snapshot())
	check(c.stream("traffic").randi() == a.stream("traffic").randi(), "a restored stream carries on where it was")


func _events() -> void:
	Events.clear()
	var hear := func(id: int) -> void:
		_heard.append(id)
		if id == 1:
			Events.post(&"entity_spawned", [3])
	Events.entity_spawned.connect(hear)
	Events.post(&"entity_spawned", [1])
	Events.post(&"entity_spawned", [2])
	check(_heard.is_empty(), "a posted event waits")
	Events.flush()
	check(_heard == [1, 2], "events arrive in order")
	Events.flush()
	check(_heard == [1, 2, 3], "an event posted by a listener comes one flush later")
	Events.entity_spawned.disconnect(hear)


func _clock() -> void:
	Clock.reset()
	Clock.set_day_minutes(48.0)
	check(Clock.weekday() == 0 and Clock.hour() == 8, "a new world opens on Monday at 08:00")
	var days: Array = []
	var hours: Array = []
	var on_day := func(d: int) -> void: days.append(d)
	var on_hour := func(h: int) -> void: hours.append(h)
	Clock.day_changed.connect(on_day)
	Clock.hour_changed.connect(on_hour)
	for i in 48 * 60 * 30:
		Clock.advance(Clock.DT)
	check(Clock.tick_count == 48 * 60 * 30, "30 ticks a second (%d)" % Clock.tick_count)
	check(absf(Clock.game_s - Clock.START_S - 86400.0) < 0.5, "48 real minutes are one game day")
	check(days == [1] and hours.size() == 24, "one midnight and 24 hours went by (%s, %d)" % [days, hours.size()])
	check(Clock.weekday() == 1, "the next day is Tuesday")
	Clock.game_s = 7.0 * 86400.0 - 0.1
	Clock.advance(Clock.DT)
	check(Clock.weekday() == 0 and Clock.day() == 7, "Sunday rolls over to Monday")
	Clock.reset()
	check(Clock.advance(1.0) == Clock.MAX_TICKS and Clock.dropped > 20, "a long stall runs 3 ticks and drops the rest")
	Clock.paused = true
	check(Clock.advance(1.0) == 0, "no ticks while paused")
	Clock.paused = false
	Clock.day_changed.disconnect(on_day)
	Clock.hour_changed.disconnect(on_hour)


## Against a fake clock, so a busy machine can't fail it: jobs of 10 to 80 us in a 2 ms budget.
func _slicer() -> void:
	var s := Slicer.new()
	s.now_us = func() -> int: return _fake_us
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var order: Array = []
	for i in 5000:
		var us := r.randi_range(10, 80)
		s.add(&"fake", func() -> void:
			_fake_us += us
			order.append(i))
	var worst := 0
	var least := 1 << 30
	var frames := 0
	while s.pending(&"fake") > 0:
		var t := _fake_us
		s.run(&"fake", 2.0)
		worst = maxi(worst, _fake_us - t)
		if s.pending(&"fake") > 0:
			least = mini(least, _fake_us - t)
		frames += 1
	note("slicer: %d frames, %d to %d us of 2000" % [frames, least, worst])
	check(worst <= 2200, "never more than 10%% over budget (%d us)" % worst)
	check(least >= 1600, "the budget gets used (%d us)" % least)
	check(order == range(5000), "every job ran once, in order")
	s.add(&"slow", func() -> void: _fake_us += 9000)
	s.add(&"slow", func() -> void: _fake_us += 9000)
	check(s.run(&"slow", 1.0) == 1 and s.run(&"slow", 1.0) == 1, "a job bigger than the budget still runs, one a frame")


func _cost() -> void:
	Cost.reset()
	for i in 60:
		var t := Cost.begin()
		OS.delay_usec(200)
		Cost.end(&"demo", t)
		Cost.frame_end()
	check(Cost.avg(&"demo") >= 0.2 and Cost.peak(&"demo") >= Cost.avg(&"demo"), "the cost meter measures (%.2f ms)" % Cost.avg(&"demo"))
	Cost.reset()
