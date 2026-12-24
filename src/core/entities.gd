extends RefCounted
## The registry of everything with an id: id -> {kind, cell, owner_peer, flags, sections}. Systems keep their own data
## for an entity in its section and look entities up by kind or cell. No nodes in here, ever.

const Ids := preload("res://src/core/ids.gd")
const NO_CELL := -1

signal spawned(id: int)
signal removed(id: int)

var _ents: Dictionary = {}         # id -> Dictionary
var _by_kind: Dictionary = {}      # kind -> {id: true}
var _by_cell: Dictionary = {}      # cell -> {id: true}


func add(id: int, cell: int = NO_CELL, owner_peer: int = 1) -> Dictionary:
	assert(id > 0 and not _ents.has(id))
	var e := {"id": id, "kind": Ids.kind_of(id), "cell": cell, "owner_peer": owner_peer, "flags": 0, "sections": {}}
	_ents[id] = e
	_index(_by_kind, int(e.kind), id)
	_index(_by_cell, cell, id)
	spawned.emit(id)
	return e


func remove(id: int) -> void:
	var e: Dictionary = _ents.get(id, {})
	if e.is_empty():
		return
	_ents.erase(id)
	_unindex(_by_kind, int(e.kind), id)
	_unindex(_by_cell, int(e.cell), id)
	removed.emit(id)


func has(id: int) -> bool:
	return _ents.has(id)


## The entity's record, or an empty Dictionary. Change its cell only through move().
func fetch(id: int) -> Dictionary:
	return _ents.get(id, {})


func move(id: int, cell: int) -> void:
	var e: Dictionary = _ents[id]
	if int(e.cell) == cell:
		return
	_unindex(_by_cell, int(e.cell), id)
	e.cell = cell
	_index(_by_cell, cell, id)


func of_kind(kind: int) -> Array:
	return (_by_kind.get(kind, {}) as Dictionary).keys()


func in_cell(cell: int) -> Array:
	return (_by_cell.get(cell, {}) as Dictionary).keys()


func all() -> Array:
	return _ents.keys()


func size() -> int:
	return _ents.size()


## One system's data for one entity, made on first use.
func section(id: int, system: StringName) -> Dictionary:
	var s: Dictionary = (_ents[id] as Dictionary).sections
	if not s.has(system):
		s[system] = {}
	return s[system]


func clear() -> void:
	_ents.clear()
	_by_kind.clear()
	_by_cell.clear()


## Columns instead of 10,000 little dictionaries: much smaller, and quick to build on the main thread.
func snapshot() -> Dictionary:
	var ids := PackedInt64Array()
	var cells := PackedInt64Array()
	var owners := PackedInt32Array()
	var flags := PackedInt32Array()
	var sections: Dictionary = {}
	var n := _ents.size()
	ids.resize(n)
	cells.resize(n)
	owners.resize(n)
	flags.resize(n)
	var i := 0
	for id: int in _ents:
		var e: Dictionary = _ents[id]
		ids[i] = id
		cells[i] = int(e.cell)
		owners[i] = int(e.owner_peer)
		flags[i] = int(e.flags)
		var s: Dictionary = e.sections
		if not s.is_empty():
			sections[id] = s.duplicate(true)
		i += 1
	return {"ids": ids, "cells": cells, "owners": owners, "flags": flags, "sections": sections}


## Replaces everything, without spawned / removed signals: whoever restores rebuilds its view from scratch.
func restore(d: Dictionary) -> void:
	clear()
	var ids: PackedInt64Array = d.ids
	var cells: PackedInt64Array = d.cells
	var owners: PackedInt32Array = d.owners
	var flags: PackedInt32Array = d.flags
	var sections: Dictionary = d.sections
	for i in ids.size():
		var id := ids[i]
		var kind := Ids.kind_of(id)
		_ents[id] = {"id": id, "kind": kind, "cell": cells[i], "owner_peer": owners[i], "flags": flags[i],
			"sections": (sections.get(id, {}) as Dictionary).duplicate(true)}
		_index(_by_kind, kind, id)
		_index(_by_cell, cells[i], id)


static func _index(table: Dictionary, key: int, id: int) -> void:
	if not table.has(key):
		table[key] = {}
	(table[key] as Dictionary)[id] = true


static func _unindex(table: Dictionary, key: int, id: int) -> void:
	var t: Dictionary = table[key]
	t.erase(id)
	if t.is_empty():
		table.erase(key)
