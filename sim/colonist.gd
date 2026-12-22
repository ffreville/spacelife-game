class_name Colonist
extends RefCounted

enum Task { IDLE, GATHER, HAUL, BUILD, EAT, SLEEP }

var name: String
var alive := true
var satiety := 80.0
var energy := 90.0
var health := 100.0

## Position en cases ; [member previous_position] sert à lisser l'affichage.
var position: Vector2
var previous_position: Vector2
var path: Array[Vector2i] = []

var task := Task.IDLE
var target_cell: Vector2i
var building: Building
var work := 0.0
var idle_ticks := 0
var carried_kind: StringName = &""
var carried_amount := 0


func cell() -> Vector2i:
	return Vector2i(position.round())


func clear_task() -> void:
	task = Task.IDLE
	building = null
	work = 0.0
	idle_ticks = 0
	path.clear()


func is_sleeping() -> bool:
	return alive and task == Task.SLEEP and path.is_empty()


func is_sheltered() -> bool:
	return is_sleeping() and building != null


func status() -> String:
	if not alive:
		return "Décès"
	match task:
		Task.GATHER: return "Récolte"
		Task.HAUL: return "Transporte"
		Task.BUILD: return "Construit"
		Task.EAT: return "Va manger"
		Task.SLEEP:
			if not path.is_empty():
				return "Va dormir"
			return "Dort à l'abri" if building else "Dort dehors"
	return "Sans tâche"
