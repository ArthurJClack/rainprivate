extends Node
## Material side of the PS2 look: while video/ps2_filter is on, every StandardMaterial3D in the tree is drawn with
## point-sampled textures and per-vertex light, and it goes back to normal when the setting is off.
## A small version of Shitbox Rally's retro.gd: no vertex wobble or affine warp, because the look here is grounded.
## Opt a node out with the meta "retro_skip".

const SKIP := &"retro_skip"

var _orig: Dictionary = {}      # material -> [texture_filter, shading_mode]
var _on := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.changed.connect(func(_key: String) -> void: _sync())
	_sync()


func _sync() -> void:
	var want := bool(Settings.value("video/ps2_filter"))
	if want == _on:
		return
	_on = want
	if _on:
		get_tree().node_added.connect(_node_added)
		_walk(get_tree().root)
	else:
		get_tree().node_added.disconnect(_node_added)
		for m: BaseMaterial3D in _orig:
			var o: Array = _orig[m]
			m.texture_filter = o[0]
			m.shading_mode = o[1]
		_orig.clear()


func _walk(n: Node) -> void:
	_convert_node(n)
	for c: Node in n.get_children():
		_walk(c)


## A node is often given its mesh and materials just after it is added, so look at it at the end of the frame.
func _node_added(n: Node) -> void:
	if n is GeometryInstance3D:
		_convert_later.call_deferred(n.get_instance_id())


func _convert_later(id: int) -> void:
	if _on and is_instance_id_valid(id):
		_convert_node(instance_from_id(id) as Node)


func _convert_node(n: Node) -> void:
	if not (n is GeometryInstance3D) or n.has_meta(SKIP):
		return
	_convert((n as GeometryInstance3D).material_override)
	var mesh: Mesh = null
	if n is MeshInstance3D:
		mesh = (n as MeshInstance3D).mesh
		for i in (n as MeshInstance3D).get_surface_override_material_count():
			_convert((n as MeshInstance3D).get_surface_override_material(i))
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		mesh = (n as MultiMeshInstance3D).multimesh.mesh
	if mesh != null:
		for i in mesh.get_surface_count():
			_convert(mesh.surface_get_material(i))


func _convert(m: Material) -> void:
	if not (m is BaseMaterial3D) or _orig.has(m):
		return
	var b := m as BaseMaterial3D
	_orig[b] = [b.texture_filter, b.shading_mode]
	b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if b.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		b.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
