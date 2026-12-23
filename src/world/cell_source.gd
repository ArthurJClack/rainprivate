extends RefCounted
## Where streamed squares come from. The Streamer calls build() on a worker thread and place() on the main thread.
## This base class is empty ground; see placeholder_source.gd, and the baked source once 0.6 to 0.8 exist.

const LOW := 1
const FULL := 2
const FAR := 3                     # a 512 m tile, coord in tiles


## Worker thread: everything slow (loading, meshes, shapes). Must not touch the scene tree. Returns whatever place() needs.
func build(_coord: Vector2i, _detail: int) -> Variant:
	return null


## Main thread: a node whose origin is the square's corner, or null for nothing. Has to be quick.
func place(_built: Variant, _detail: int) -> Node3D:
	return Node3D.new()
