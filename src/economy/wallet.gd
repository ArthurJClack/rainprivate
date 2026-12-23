extends RefCounted
## The cash in each player's pocket, whole dollars, kept with the world by character. Host only; whoever it belongs to is told.
## What money is beyond that (banks, dirty and clean) comes with 2.20 and 3.5.

const START := 240


static func key_of(peer: int) -> String:
	var name := String((Net.players.get(peer, {}) as Dictionary).get("name", "?"))
	var same := 0
	for n: int in Net.players:
		same += int(n < peer and String((Net.players[n] as Dictionary).get("name", "?")) == name)
	return name if same == 0 else "%s#%d" % [name, same + 1]


static func has(peer: int) -> int:
	return int(Game.state.cash.get(key_of(peer), START))


## false: not enough, nothing happens.
static func pay(peer: int, amount: int, why: StringName) -> bool:
	if has(peer) < amount:
		return false
	change(peer, -amount, why)
	return true


static func change(peer: int, by: int, why: StringName) -> void:
	Game.state.cash[key_of(peer)] = maxi(has(peer) + by, 0)
	Events.post(&"money_changed", [peer, &"cash", by, why])
	Net.calls.send(&"cash", has(peer), peer)
