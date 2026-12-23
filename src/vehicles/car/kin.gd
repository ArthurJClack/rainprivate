extends RefCounted
## A corner's links, solved once over travel and rack (tables in data/car_specs) and looked up from there.

const H_STEPS := 19
const H_RANGE := 0.18


## Bilinear lookup in one of the tables ("cam", "toe", "dx", "dz") at travel h (m, + = bump) and a
## toe-in angle from the steering (deg): what that corner's geometry does there.
static func at(c: Dictionary, table: String, h: float, steer_toe: float) -> float:
	var vals: PackedFloat32Array = c[table]
	var nu: int = c.nu
	var fi := clampf((h + H_RANGE) / (2.0 * H_RANGE) * (H_STEPS - 1), 0.0, H_STEPS - 1.001)
	var i := int(fi)
	var a := fi - i
	if nu == 1:
		return lerpf(vals[i], vals[i + 1], a)
	var us: PackedFloat32Array = c.us
	var u := clampf(rack_for(c, steer_toe), us[0], us[nu - 1])
	var j := 0
	while j < nu - 2 and u > us[j + 1]:
		j += 1
	var b := clampf((u - us[j]) / maxf(us[j + 1] - us[j], 1e-9), 0.0, 1.0)
	var v0 := lerpf(vals[i * nu + j], vals[i * nu + j + 1], b)
	var v1 := lerpf(vals[(i + 1) * nu + j], vals[(i + 1) * nu + j + 1], b)
	return lerpf(v0, v1, a)


## Rack position for a toe angle at static (deg, + = in): inverts toe0 (monotonic).
static func rack_for(c: Dictionary, toe_deg: float) -> float:
	var t0: PackedFloat32Array = c.toe0
	var us: PackedFloat32Array = c.us
	var n := t0.size()
	if n < 2:
		return 0.0
	var up := t0[n - 1] > t0[0]
	if (toe_deg <= t0[0]) == up:
		return us[0]
	if (toe_deg >= t0[n - 1]) == up:
		return us[n - 1]
	for j in n - 1:
		var a := t0[j]
		var b := t0[j + 1]
		if (toe_deg - a) * (toe_deg - b) <= 0.0:
			var f := (toe_deg - a) / (b - a) if absf(b - a) > 1e-9 else 0.0
			return lerpf(us[j], us[j + 1], f)
	return 0.0


