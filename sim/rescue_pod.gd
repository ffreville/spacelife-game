class_name RescuePod
extends RefCounted
## Capsule de survie tombée sur la carte, avec une personne à bord.

var cell: Vector2i
var survivor: Colonist
## Heures d'air restantes.
var oxygen := 0.0
var rescue_ordered := false


func to_state() -> Dictionary:
	return {cell = cell, survivor = survivor.to_state(-1), oxygen = oxygen, rescue_ordered = rescue_ordered}


static func from_state(state: Dictionary) -> RescuePod:
	var pod := RescuePod.new()
	pod.cell = state.cell
	pod.survivor = Colonist.from_state(state.survivor, [])
	pod.oxygen = state.oxygen
	pod.rescue_ordered = state.rescue_ordered
	return pod
