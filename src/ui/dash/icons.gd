extends RefCounted
## The symbols on a dash, each drawn into a square 2 x s wide around `at`: what a lamp or a small gauge is about.

const NAMES := ["left", "right", "low", "high", "handbrake", "engine", "oil", "battery", "temp", "fuel", "charge", "trunk", "flat", "lock", "slip", "siren", "beacon", "cold", "home", "gas", "wrench", "cross", "flag", "gearbox", "trailer", "bilge"]


static func draw(c: CanvasItem, what: String, at: Vector2, s: float, col: Color) -> void:
	var w := maxf(s * 0.22, 0.6)
	var line := func(p: Array) -> void:
		var pts := PackedVector2Array()
		for i in range(0, p.size(), 2):
			pts.append(at + Vector2(float(p[i]), float(p[i + 1])) * s)
		c.draw_polyline(pts, col, w, true)
	var full := func(p: Array) -> void:
		var pts := PackedVector2Array()
		for i in range(0, p.size(), 2):
			pts.append(at + Vector2(float(p[i]), float(p[i + 1])) * s)
		c.draw_colored_polygon(pts, col)
	match what:
		"left": full.call([-1.0, 0.0, -0.1, -0.85, -0.1, -0.38, 0.95, -0.38, 0.95, 0.38, -0.1, 0.38, -0.1, 0.85])
		"right": full.call([1.0, 0.0, 0.1, -0.85, 0.1, -0.38, -0.95, -0.38, -0.95, 0.38, 0.1, 0.38, 0.1, 0.85])
		"low", "high":
			full.call([0.05, -0.75, 0.5, -0.65, 0.85, -0.3, 0.95, 0.0, 0.85, 0.3, 0.5, 0.65, 0.05, 0.75])
			for y: float in [-0.6, -0.2, 0.2, 0.6]:
				line.call([-0.15, y, -1.0, y + (0.3 if what == "low" else 0.0)])
		"handbrake", "slip":
			c.draw_arc(at, s * 0.62, 0.0, TAU, 20, col, w, true)
			c.draw_arc(at, s * 0.98, -0.75, 0.75, 8, col, w, true)
			c.draw_arc(at, s * 0.98, PI - 0.75, PI + 0.75, 8, col, w, true)
			if what == "slip":
				line.call([-0.25, 0.3, -0.05, 0.0, -0.25, -0.3])
				line.call([0.1, 0.3, 0.3, 0.0, 0.1, -0.3])
			else:
				line.call([0.0, -0.36, 0.0, 0.1])
				c.draw_circle(at + Vector2(0, 0.32) * s, w * 0.6, col)
		"engine":
			line.call([-0.6, -0.3, -0.25, -0.3, -0.05, -0.5, 0.45, -0.5, 0.45, -0.2, 0.7, -0.2, 0.7, 0.55, 0.3, 0.55, 0.1, 0.7, -0.6, 0.7, -0.6, -0.3])
			line.call([-0.6, 0.2, -0.95, 0.2])
			line.call([-0.95, -0.15, -0.95, 0.55])
			line.call([0.7, 0.15, 0.98, 0.15])
			line.call([-0.1, -0.8, 0.45, -0.8])
			line.call([0.18, -0.8, 0.18, -0.5])
		"oil":
			full.call([-0.55, -0.1, 0.35, -0.1, 0.95, -0.42, 0.45, 0.5, -0.55, 0.5])
			line.call([-0.55, 0.05, -0.95, -0.15, -0.8, -0.4])
			line.call([-0.1, -0.1, -0.1, -0.45])
			line.call([-0.35, -0.45, 0.15, -0.45])
			c.draw_circle(at + Vector2(0.92, 0.25) * s, w * 0.7, col)
		"battery":
			line.call([-0.9, -0.4, 0.9, -0.4, 0.9, 0.65, -0.9, 0.65, -0.9, -0.4])
			line.call([-0.55, -0.4, -0.55, -0.68])
			line.call([0.55, -0.4, 0.55, -0.68])
			line.call([-0.65, 0.12, -0.25, 0.12])
			line.call([0.25, 0.12, 0.65, 0.12])
			line.call([0.45, -0.08, 0.45, 0.32])
		"temp":
			line.call([-0.1, -0.9, -0.1, 0.2])
			c.draw_circle(at + Vector2(-0.1, 0.35) * s, s * 0.26, col)
			line.call([-0.1, -0.7, 0.3, -0.7])
			line.call([-0.1, -0.35, 0.3, -0.35])
			line.call([-0.95, 0.75, -0.6, 0.62, -0.3, 0.78, 0.1, 0.78, 0.45, 0.62, 0.9, 0.78])
		"fuel", "gas":
			line.call([-0.7, 0.85, -0.7, -0.8, 0.25, -0.8, 0.25, 0.85])
			line.call([-0.95, 0.85, 0.5, 0.85])
			full.call([-0.48, -0.58, 0.04, -0.58, 0.04, -0.1, -0.48, -0.1])
			line.call([0.25, 0.1, 0.52, 0.1, 0.52, 0.55, 0.85, 0.55, 0.85, -0.35, 0.5, -0.7])
		"charge": full.call([0.25, -1.0, -0.6, 0.15, -0.05, 0.15, -0.25, 1.0, 0.6, -0.2, 0.05, -0.2])
		"trunk":
			line.call([-0.95, 0.4, -0.95, 0.05, -0.55, -0.05, -0.25, -0.4, 0.3, -0.4, 0.55, -0.05])
			line.call([0.45, -0.1, 0.95, -0.75])
			line.call([0.95, 0.05, 0.95, 0.4, -0.95, 0.4])
			c.draw_circle(at + Vector2(-0.5, 0.45) * s, s * 0.22, col)
			c.draw_circle(at + Vector2(0.55, 0.45) * s, s * 0.22, col)
		"flat":
			line.call([-0.45, -0.85, -0.8, -0.2, -0.8, 0.25, -0.45, 0.65, 0.45, 0.65, 0.8, 0.25, 0.8, -0.2, 0.45, -0.85])
			line.call([-0.6, 0.9, 0.6, 0.9])
			line.call([0.0, -0.6, 0.0, 0.05])
			c.draw_circle(at + Vector2(0, 0.34) * s, w * 0.6, col)
		"lock":
			full.call([-0.65, -0.05, 0.65, -0.05, 0.65, 0.85, -0.65, 0.85])
			c.draw_arc(at + Vector2(0, -0.1) * s, s * 0.42, PI, TAU, 10, col, w * 1.2, true)
		"siren", "beacon":
			full.call([-0.5, 0.45, -0.4, -0.25, 0.4, -0.25, 0.5, 0.45])
			line.call([-0.85, 0.7, 0.85, 0.7])
			for a: float in [-0.9, 0.0, 0.9]:
				var d := Vector2(sin(a), -cos(a))
				c.draw_line(at + d * s * 0.6, at + d * s * 0.98, col, w, true)
		"cold":
			for i in 3:
				var d := Vector2.UP.rotated(i * PI / 3.0) * s * 0.92
				c.draw_line(at - d, at + d, col, w, true)
				for e: float in [-1.0, 1.0]:
					var tip := at + d * e * 0.62
					c.draw_line(tip, tip + (d * e).rotated(0.7) * 0.36, col, w * 0.8, true)
					c.draw_line(tip, tip + (d * e).rotated(-0.7) * 0.36, col, w * 0.8, true)
		"home":
			full.call([-1.0, 0.05, 0.0, -0.9, 1.0, 0.05, 0.7, 0.05, 0.7, 0.85, 0.2, 0.85, 0.2, 0.3, -0.2, 0.3, -0.2, 0.85, -0.7, 0.85, -0.7, 0.05])
		"wrench":
			c.draw_arc(at + Vector2(0.45, -0.45) * s, s * 0.42, -0.35, PI * 1.5 + 0.35, 14, col, w * 1.5, true)
			line.call([0.12, -0.12, -0.8, 0.8])
			line.call([0.2, 0.02, -0.66, 0.9])
		"cross":
			line.call([-0.65, -0.65, 0.65, 0.65])
			line.call([0.65, -0.65, -0.65, 0.65])
		"flag":
			line.call([-0.6, 0.95, -0.6, -0.9])
			full.call([-0.6, -0.9, 0.85, -0.45, -0.6, 0.05])
		"gearbox":
			c.draw_arc(at, s * 0.55, 0.0, TAU, 20, col, w, true)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				c.draw_line(at + d * s * 0.6, at + d * s * 0.95, col, w * 1.4, true)
			line.call([0.0, -0.3, 0.0, 0.08])
			c.draw_circle(at + Vector2(0, 0.28) * s, w * 0.55, col)
		"bilge":                       # a hull with water in it
			line.call([-0.95, -0.15, -0.7, 0.65, 0.7, 0.65, 0.95, -0.15])
			line.call([-0.7, 0.12, -0.35, -0.02, 0.0, 0.12, 0.35, -0.02, 0.7, 0.12])
			line.call([0.0, -0.9, -0.2, -0.55, 0.0, -0.38, 0.2, -0.55, 0.0, -0.9])
		"trailer":
			line.call([-0.4, 0.3, -0.4, -0.55, 0.95, -0.55, 0.95, 0.3, -0.95, 0.3, -0.95, 0.05])
			c.draw_circle(at + Vector2(0.28, 0.5) * s, s * 0.28, col)
