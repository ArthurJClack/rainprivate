extends Node
## Global signal bus: systems talk through these, never by calling into each other. Payloads: docs/systems/events.md.
## emit from sim code with `post()`: it queues, and the Clock delivers everything at the start of the next sim tick,
## in order. That is the "read it one tick later" rule, and it keeps results independent of system order.

@warning_ignore_start("unused_signal")
# world
signal cell_loaded(cell: int, detail: int)
signal cell_unloaded(cell: int)
signal origin_shifted(delta: Vector3)
# entities
signal entity_spawned(id: int)
signal entity_removed(id: int)
# crime and police
signal crime_seen(crime: Dictionary)
signal crime_reported(crime: Dictionary)
signal crime_filmed(crime: Dictionary)      # and as good as if they had stood right there
signal car_taken(car: int, by: int, from: int)
signal story_step(group: int, step: String)
signal shot_fired(shot: Dictionary)
signal load_seized(load_id: int, agency: int)
signal heat_changed(player: int, agency: int, heat: int)
signal tracker_pulled(car: int, kind: String)
signal car_sold(car: int, player: int, sum: int)
signal plate_changed(car: int, by: int)
signal room_taken(by: int, place: String, room: int)      # a hotel room for the night
signal pocket_picked(by: int, from: int, what: String)
signal safe_open(shop: String, by: int, blown: bool)
signal van_robbed(car: int, by: int, blown: bool)
signal case_smashed(shop: String, glass: int, by: int)
signal dye_popped(by: int, car: int)
signal shop_robbed(shop: String, by: int, sum: int)        # by a peer. sum 0: it has only begun
signal store_found(shop: String, traces: Array, on_tape: bool)
signal car_towed(car: int, why: String)
signal car_stolen(car: int, by: int, owner: int)
signal passed_away(news: Dictionary)       # {name, title, kind, x, z}: somebody is dead, there is a vigil, a place is open again
signal race_started(course: String, how: String, cars: int)
signal race_ended(player: int, course: String, place: int, s: float, prize: int)
# economy
signal bank_pulled(person: int, agency: int, uses: int, flags: int)
signal money_changed(player: int, kind: StringName, amount: int, reason: StringName)
signal police_checked(peer: int, agency: int, what: String, fine: int)
@warning_ignore_restore("unused_signal")

var _queue: Array = []


func post(event: StringName, args: Array = []) -> void:
	assert(has_signal(event), "no event called %s" % event)
	_queue.append([event, args])


## Delivers what was queued before this call. Anything a listener posts waits for the next flush.
func flush() -> void:
	if _queue.is_empty():
		return
	var batch: Array = _queue
	_queue = []
	for e: Array in batch:
		var call_args: Array = [e[0]]
		call_args.append_array(e[1] as Array)
		callv(&"emit_signal", call_args)


func pending() -> int:
	return _queue.size()


func clear() -> void:
	_queue.clear()
