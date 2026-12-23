class_name ShipSection
extends RefCounted

enum Condition { DAMAGED, REPAIRED, SALVAGED }
enum Job { NONE, REPAIR, SALVAGE }

## Reconstruire une partie démontée coûte, en plus, ce multiple du métal récupéré.
const REBUILD_FACTOR := 1.5

var data: ShipSectionData
var condition := Condition.DAMAGED
var job := Job.NONE
var work_done := 0.0


func _init(p_data: ShipSectionData) -> void:
	data = p_data


func repair_metal() -> int:
	var extra := data.salvage_metal * REBUILD_FACTOR if condition == Condition.SALVAGED else 0.0
	return data.repair_metal + ceili(extra)


func progress() -> float:
	if job == Job.NONE:
		return 0.0
	return work_done / (data.repair_hours if job == Job.REPAIR else data.salvage_hours)


func to_state() -> Dictionary:
	return {condition = condition, job = job, work_done = work_done}


func restore(state: Dictionary) -> void:
	condition = state.condition
	job = state.job
	work_done = state.work_done
