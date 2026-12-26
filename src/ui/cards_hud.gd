extends Control
## Our hand at a card table, above the middle of the lower edge: what lies on the table and the pot, our two cards, the one up our
## sleeve, an eye while somebody looks at us, and how long we have. src/economy/cards.gd

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Art := preload("res://src/view/card_art.gd")
const W := 58.0
const SMALL := 34.0

var _x: Dictionary = {}
var _show := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## x: {hand, board, sleeve, watched, left: 0 .. 1 of our time or -1, pot, stack, won}, {} = we don't sit at one.
func tell(delta: float, x: Dictionary) -> void:
	var to := Look.fade(_show, not x.is_empty(), delta)
	if to != _show or not x.is_empty() and x != _x:
		_show = to
		if not x.is_empty():
			_x = x
		queue_redraw()


func _draw() -> void:
	if _show <= 0.0 or _x.is_empty():
		return
	var k := Look.k(self)
	var hand: PackedInt32Array = _x.hand
	var w := W * k
	var low := size.y - 26.0 * k
	var mid := size.x * 0.5
	var top := low - w * Art.TALL
	for i in hand.size():
		Art.face(self, Rect2(mid + (i - 1) * (w + 6.0 * k) + 3.0 * k, top, w, w * Art.TALL), hand[i], 0.0, _show)
	var side := mid + w + 22.0 * k
	if int(_x.sleeve) >= 0:
		var s := SMALL * k
		Art.face(self, Rect2(side, low - s * Art.TALL, s, s * Art.TALL), int(_x.sleeve), 0.25, _show)
		side += s + 14.0 * k
	if bool(_x.watched):
		Icons.draw(self, "eye", Vector2(side + 11.0 * k, low - 14.0 * k), 11.0 * k, Color(Look.LOW, _show))
	var left := mid - w - 24.0 * k     # what is ours, and our time round it
	Icons.ring(self, "cash", Vector2(left - 17.0 * k, low - 17.0 * k), 17.0 * k, Color(Look.LOW if float(_x.left) >= 0.0 and float(_x.left) < 0.25 else Look.INK, _show), float(_x.left))
	Look.write(self, "$%d" % int(_x.stack), Vector2(left - 42.0 * k, low - 10.0 * k), 21.0 * k, Color(Look.INK, _show), 1)
	var board: PackedInt32Array = _x.board
	if board.is_empty() and int(_x.pot) <= 0:
		return
	var s := SMALL * k
	var row := top - 14.0 * k - s * Art.TALL
	for i in board.size():
		Art.face(self, Rect2(mid + (i - board.size() * 0.5) * (s + 4.0 * k), row, s, s * Art.TALL), board[i], 0.0, _show)
	if int(_x.pot) > 0:
		Look.write(self, "$%d" % int(_x.pot), Vector2(mid + board.size() * 0.5 * (s + 4.0 * k) + 10.0 * k, row + s * Art.TALL * 0.5 + 8.0 * k) if not board.is_empty() else Vector2(mid, top - 14.0 * k), 22.0 * k, Color(Look.GO, _show), -1 if not board.is_empty() else 0)
