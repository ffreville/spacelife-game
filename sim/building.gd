class_name Building
extends RefCounted

var cell: Vector2i
var size: Vector2i
## Bâtiment utilisable actuellement (null tant que le premier chantier n'est pas fini).
var data: BuildingData
## Bâtiment en chantier (null si aucun chantier).
var target: BuildingData
var work_done := 0.0
## Solidité sur 100 ; à zéro, le bâtiment s'effondre.
var integrity := 100.0


func cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			result.append(cell + Vector2i(x, y))
	return result


func progress() -> float:
	return work_done / target.work_hours if target else 1.0


func to_state() -> Dictionary:
	return {
		cell = cell,
		size = size,
		data = data.id if data else &"",
		target = target.id if target else &"",
		work_done = work_done,
		integrity = integrity,
	}


static func from_state(state: Dictionary, find_data: Callable) -> Building:
	var building := Building.new()
	building.cell = state.cell
	building.size = state.size
	building.data = find_data.call(state.data)
	building.target = find_data.call(state.target)
	building.work_done = state.work_done
	building.integrity = state.get("integrity", 100.0)  # absent des sauvegardes plus anciennes
	return building
