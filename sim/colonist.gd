class_name Colonist
extends RefCounted

enum Task { IDLE, GATHER, HAUL, BUILD, EAT, SLEEP, SHIP, MEND }

## Champs simples copiés tels quels dans la sauvegarde.
const SAVED_FIELDS: Array[StringName] = [&"name", &"alive", &"satiety", &"energy", &"health",
	&"position", &"previous_position", &"task", &"target_cell", &"work", &"idle_ticks",
	&"carried_kind", &"carried_amount", &"section", &"in_ship"]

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
## Partie du vaisseau sur laquelle il travaille (-1 : aucune).
var section := -1
## Se repose dans la coque réparée du vaisseau.
var in_ship := false
var work := 0.0
var idle_ticks := 0
var carried_kind: StringName = &""
var carried_amount := 0


func cell() -> Vector2i:
	return Vector2i(position.round())


func clear_task() -> void:
	task = Task.IDLE
	building = null
	section = -1
	in_ship = false
	work = 0.0
	idle_ticks = 0
	path.clear()


func is_sleeping() -> bool:
	return alive and task == Task.SLEEP and path.is_empty()


func is_sheltered() -> bool:
	return is_sleeping() and (building != null or in_ship)


func status() -> String:
	if not alive:
		return "Décès"
	match task:
		Task.GATHER: return "Récolte"
		Task.HAUL: return "Transporte"
		Task.BUILD: return "Construit"
		Task.MEND: return "Répare"
		Task.SHIP: return "Au vaisseau"
		Task.EAT: return "Va manger"
		Task.SLEEP:
			if not path.is_empty():
				return "Va dormir"
			if in_ship:
				return "Dans le vaisseau"
			return "Dort à l'abri" if building else "Dort dehors"
	return "Sans tâche"


func to_state(building_index: int) -> Dictionary:
	var state := {path = path.duplicate(), building = building_index}
	for field in SAVED_FIELDS:
		state[field] = get(field)
	return state


static func from_state(state: Dictionary, buildings: Array[Building]) -> Colonist:
	var colonist := Colonist.new()
	for field in SAVED_FIELDS:
		if state.has(field):  # absent des sauvegardes plus anciennes
			colonist.set(field, state[field])
	colonist.path.assign(state.path)
	if state.building >= 0:
		colonist.building = buildings[state.building]
	return colonist
