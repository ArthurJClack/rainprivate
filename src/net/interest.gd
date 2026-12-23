extends RefCounted
## What one player gets told about: the full ring (everything, often), the mid ring (at a low rate), and past that
## nothing. Leaving a ring takes 20 m more than entering it, so nothing flickers on the edge.

enum Ring { NONE, MID, FULL }

const FULL_R := 150.0
const MID_R := 400.0
const HYSTERESIS := 20.0

var x := 0.0
var z := 0.0
var ready := false                 # false until the player said where they are


func put(px: float, pz: float) -> void:
	x = px
	z = pz
	ready = true


func ring(px: float, pz: float, before: Ring = Ring.NONE) -> Ring:
	if not ready:
		return Ring.NONE
	var d2 := (px - x) * (px - x) + (pz - z) * (pz - z)
	var full := FULL_R + (HYSTERESIS if before == Ring.FULL else 0.0)
	if d2 <= full * full:
		return Ring.FULL
	var mid := MID_R + (HYSTERESIS if before != Ring.NONE else 0.0)
	return Ring.MID if d2 <= mid * mid else Ring.NONE


func distance(px: float, pz: float) -> float:
	return sqrt((px - x) * (px - x) + (pz - z) * (pz - z))
