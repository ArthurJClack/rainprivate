extends RefCounted
## Puts what src/vehicles/dents.gd knows onto a car's materials: src/render/car.gdshader and car_glass.gdshader move the
## points themselves, so a crash costs a small texture and no new mesh.

const Dents := preload("res://src/vehicles/dents.gd")


static func texture(d: Dents) -> ImageTexture3D:
	var flat := Dents.NX * Dents.NY * 4
	var images: Array[Image] = []
	for z in Dents.NZ:
		images.append(Image.create_from_data(Dents.NX, Dents.NY, false, Image.FORMAT_RGBA8, d.grid.slice(z * flat, (z + 1) * flat)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBA8, Dents.NX, Dents.NY, Dents.NZ, false, images)
	return t


## `d` null: as new. part_at: where the piece this material is on sits in the car.
static func dress(m: ShaderMaterial, d: Dents, tex: Texture3D, part_at: Vector3 = Vector3.ZERO) -> void:
	m.set_shader_parameter("dented", d != null)
	if d == null:
		return
	var box := Dents.box_of(d.model)
	m.set_shader_parameter("dents", tex)
	m.set_shader_parameter("part_at", part_at)
	m.set_shader_parameter("grid_lo", box.position)
	m.set_shader_parameter("grid_size", box.size)


static func out(m: ShaderMaterial, d: Dents) -> void:
	m.set_shader_parameter("dead", d.lamps if d != null else 0)


## Bullet holes: in the bodywork (which = 255) or in a pane, as [place, the axis it came along].
static func holes(m: ShaderMaterial, d: Dents, which: int) -> void:
	var list: PackedVector4Array = []
	if d != null:
		var box := Dents.box_of(d.model)
		for i in d.bullets.size() / 4:
			if d.bullets[i * 4 + 3] != which:
				continue
			var k := Vector3(d.bullets[i * 4], d.bullets[i * 4 + 1], d.bullets[i * 4 + 2]) / 255.0
			var p := box.position + k * box.size
			var edge := Vector3(minf(k.x, 1.0 - k.x) * box.size.x, minf(k.y, 1.0 - k.y) * box.size.y * 1.5, minf(k.z, 1.0 - k.z) * box.size.z)
			list.append(Vector4(p.x, p.y, p.z, float(edge.min_axis_index())))
	m.set_shader_parameter("hole_count", list.size())
	list.resize(Dents.HOLES)
	m.set_shader_parameter("holes", list)
