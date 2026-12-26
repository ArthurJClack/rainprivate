extends RefCounted
## What a hand of cards is worth. A card is rank * 4 + suit: rank 0 (a two) .. 12 (an ace), suit 0 spades, 1 hearts,
## 2 clubs, 3 diamonds. Nothing here knows about tables or money: src/economy/cards.gd does.

const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
enum Hand { HIGH, PAIR, TWO_PAIR, THREE, STRAIGHT, FLUSH, FULL, FOUR, STRAIGHT_FLUSH }


## The best five of up to seven cards as one number: more is better, the same is a tie. Its kind is value >> 20.
static func value(cards: PackedInt32Array) -> int:
	var ranks := 0                     # bit per rank
	var of: Array[int] = [0, 0, 0, 0]  # the same per suit
	var n: Array[int] = [0, 0, 0, 0]
	var count := 0                     # 3 bits per rank
	for c in cards:
		var r := c >> 2
		var s := c & 3
		ranks |= 1 << r
		of[s] |= 1 << r
		n[s] += 1
		count += 1 << (r * 3)
	for s in 4:
		if n[s] >= 5:
			var top := _run(of[s])
			if top >= 0:
				return Hand.STRAIGHT_FLUSH << 20 | top
			if not _doubles(count, 3):
				return Hand.FLUSH << 20 | _best(of[s], 5)
	var fours := -1
	var threes := -1
	var pairs := -1
	var second := -1
	for r in range(12, -1, -1):
		match count >> (r * 3) & 7:
			4: fours = r if fours < 0 else fours
			3:
				if threes < 0:
					threes = r
				elif pairs < 0:
					pairs = r
			2:
				if pairs < 0:
					pairs = r
				elif second < 0:
					second = r
	if fours >= 0:
		return Hand.FOUR << 20 | fours << 4 | _best(ranks & ~(1 << fours), 1)
	if threes >= 0 and pairs >= 0:
		return Hand.FULL << 20 | threes << 4 | pairs
	var high := _run(ranks)
	if high >= 0:
		return Hand.STRAIGHT << 20 | high
	if threes >= 0:
		return Hand.THREE << 20 | threes << 8 | _best(ranks & ~(1 << threes), 2)
	if second >= 0:
		return Hand.TWO_PAIR << 20 | pairs << 8 | second << 4 | _best(ranks & ~(1 << pairs) & ~(1 << second), 1)
	if pairs >= 0:
		return Hand.PAIR << 20 | pairs << 12 | _best(ranks & ~(1 << pairs), 3)
	return _best(ranks, 5)


## Is there a full house or better in there? Then a flush isn't the best of it.
static func _doubles(count: int, _least: int) -> bool:
	var three := 0
	var two := 0
	for r in 13:
		var k := count >> (r * 3) & 7
		if k == 4:
			return true
		three += int(k == 3)
		two += int(k == 2)
	return three > 1 or three == 1 and two > 0


## The highest card of five in a row, an ace also counts below a two. -1: there aren't any.
static func _run(ranks: int) -> int:
	var x := ranks << 1 | (ranks >> 12 & 1)
	for top in range(12, 2, -1):
		if x >> (top - 3) & 31 == 31:
			return top
	return -1


## The highest n of them, 4 bits each.
static func _best(ranks: int, n: int) -> int:
	var out := 0
	for r in range(12, -1, -1):
		if n > 0 and ranks >> r & 1:
			out = out << 4 | r
			n -= 1
	return out


static func deck(without: Array[int] = []) -> Array[int]:
	var out: Array[int] = []
	for c in 52:
		if not without.has(c):
			out.append(c)
	return out


## Draws n of them off a deck, the last ones; the deck is shuffled as far as it is drawn.
static func draw(from: Array[int], n: int, dice: RandomNumberGenerator) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in n:
		var k := dice.randi() % from.size()
		out.append(from[k])
		from[k] = from[-1]
		from.pop_back()
	return out


## How often `mine` holds up against `others` hands nobody has seen, 0 .. 1, a tie counts for its share: `runs` hands played out.
static func odds(mine: PackedInt32Array, board: PackedInt32Array, others: int, runs: int, dice: RandomNumberGenerator) -> float:
	var seen: Array[int] = []
	for c in mine + board:
		seen.append(c)
	var rest := deck(seen)
	var won := 0.0
	for i in runs:
		var left := rest.duplicate()
		var all := board + draw(left, 5 - board.size(), dice)
		var own := value(mine + all)
		var share := 1.0
		for k in others:
			var v := value(draw(left, 2, dice) + all)
			if v > own:
				share = 0.0
				break
			if v == own:
				share = 1.0 / (1.0 / share + 1.0)
		won += share
	return won / maxi(runs, 1)


## Who gets what of the pot. put: what each has put in; hands: what theirs is worth, -1 = folded. Whoever ran out of money
## can only win as much from each of the others as they had themselves.
static func shares(put: Array[int], hands: Array[int]) -> Array[int]:
	var out: Array[int] = []
	out.resize(put.size())
	out.fill(0)
	var levels: Array[int] = []
	for i in put.size():
		if hands[i] >= 0 and put[i] > 0 and not levels.has(put[i]):
			levels.append(put[i])
	levels.sort()
	if levels.is_empty():
		return out
	levels[-1] = maxi(levels[-1], int(put.max()))      # what somebody put in and then folded
	var under := 0
	for top in levels:
		var sum := 0
		for x in put:
			sum += clampi(x, under, top) - under
		var best := -1
		var who: Array[int] = []
		for i in put.size():
			if hands[i] >= 0 and (put[i] >= top or top == levels[-1] and put[i] > under):
				if hands[i] > best:
					best = hands[i]
					who.clear()
				if hands[i] == best:
					who.append(i)
		for k in who.size():
			out[who[k]] += sum / who.size() + int(k < sum % who.size())
		under = top
	return out
