class_name Ship
extends RefCounted

var pos := Vector2.ZERO
var speed := 120.0

func tick(delta: float, target: Vector2) -> bool:
	pos = pos.move_toward(target, speed * delta)
	return pos == target # arrived?
