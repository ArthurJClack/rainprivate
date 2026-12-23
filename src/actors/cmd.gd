extends RefCounted
## What a player asks of their body for one physics step (1/60 s): 8 bytes, the same on the machine that pressed the
## buttons and on the host. Always read back from the bytes before use, so both sides step with equal numbers.

enum B { SPRINT = 1, JUMP = 2, USE = 4, COVER = 8, AIM = 16, WALK = 32, FIRST = 64 }

const SIZE := 8

var move := Vector2.ZERO           # x right, y forward, length up to 1
var yaw := 0.0                     # where the camera looks
var pitch := 0.0
var buttons := 0
var stance := 0                    # wanted: Body.Stance
var gesture := 0


func pack() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	b.encode_s8(0, clampi(roundi(move.x * 127.0), -127, 127))
	b.encode_s8(1, clampi(roundi(move.y * 127.0), -127, 127))
	b.encode_u16(2, roundi(fposmod(yaw, TAU) / TAU * 65536.0) & 0xffff)
	b.encode_s16(4, clampi(roundi(pitch / PI * 32767.0), -32767, 32767))
	b.encode_u8(6, buttons)
	b.encode_u8(7, stance | gesture << 2)
	return b


## Any bytes give a legal command: nothing a client sends can be out of range.
static func unpack(b: PackedByteArray, at: int = 0) -> RefCounted:
	var c := new()
	c.move = (Vector2(b.decode_s8(at), b.decode_s8(at + 1)) / 127.0).limit_length(1.0)
	c.yaw = b.decode_u16(at + 2) / 65536.0 * TAU
	c.pitch = clampf(b.decode_s16(at + 4) / 32767.0 * PI, -1.5, 1.5)
	c.buttons = b.decode_u8(at + 6)
	c.stance = mini(b.decode_u8(at + 7) & 3, 2)
	c.gesture = b.decode_u8(at + 7) >> 2 & 7
	return c
