class_name Colonist
extends RefCounted

enum Task { IDLE, GATHER, HAUL, BUILD, EAT, SLEEP, SHIP, MEND, RESCUE, HARVEST, RESEARCH, DIG }
enum Work { WOOD, MINING, BUILDING, FORAGING, RESEARCH }
enum Priority { NEVER, NORMAL, HIGH }

const WORK_NAMES: Array[String] = ["Bois", "Mine", "Chantier", "Cueillette", "Recherche"]
## Métiers du premier équipage : sans labo, un chercheur ne servirait à rien.
const STARTING_WORKS := 4
const TRAITS: Array[TraitData] = [
	preload("res://data/traits/big_eater.tres"),
	preload("res://data/traits/chilly.tres"),
	preload("res://data/traits/tough.tres"),
	preload("res://data/traits/swift.tres"),
	preload("res://data/traits/night_owl.tres"),
]
## Vitesse de travail dans son métier.
const SKILL_FACTOR := 1.6

const FRIEND := 40.0
const RIVAL := -40.0
const LOW_MORALE := 30.0
const HIGH_MORALE := 75.0

## Champs simples copiés tels quels dans la sauvegarde.
const SAVED_FIELDS: Array[StringName] = [&"name", &"alive", &"satiety", &"energy", &"health",
	&"position", &"previous_position", &"task", &"target_cell", &"work", &"idle_ticks",
	&"carried_kind", &"carried_amount", &"section", &"in_ship", &"profession", &"morale", &"sulk_hours", &"talk_wait"]

var name: String
var alive := true
var profession := Work.WOOD
var quirk: TraitData = TRAITS[0]
## Une [enum Priority] par [enum Work].
var priorities: Array[int] = [Priority.NORMAL, Priority.NORMAL, Priority.NORMAL, Priority.NORMAL,
	Priority.NORMAL]
var satiety := 80.0
var energy := 90.0
var health := 100.0
var morale := 60.0
## Heures pendant lesquelles il refuse encore de travailler, à bout de nerfs.
var sulk_hours := 0
## Heures avant une nouvelle vraie conversation.
var talk_wait := 0
## Souvenirs qui pèsent sur le moral : texte -> [effet, heures restantes].
var memories: Dictionary[String, Array] = {}
## Ce qu'il pense des autres, par nom, de -100 à 100. Toujours réciproque.
var relations: Dictionary[String, float] = {}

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


## Fixe le métier et le trait ; le métier devient sa priorité.
func give_character(p_profession: Work, p_quirk: TraitData) -> void:
	profession = p_profession
	quirk = p_quirk
	priorities.fill(Priority.NORMAL)
	priorities[profession] = Priority.HIGH


func work_speed(kind: Work) -> float:
	return quirk.work * (SKILL_FACTOR if kind == profession else 1.0)


func morale_speed() -> float:
	if morale < LOW_MORALE:
		return 0.8
	return 1.15 if morale >= HIGH_MORALE else 1.0


## Un même souvenir ne s'accumule pas : il est rafraîchi.
func remember(text: String, effect: int, hours: int) -> void:
	memories[text] = [effect, hours]


func friends() -> Array:
	return relations.keys().filter(func(other: String) -> bool: return relations[other] >= FRIEND)


func rivals() -> Array:
	return relations.keys().filter(func(other: String) -> bool: return relations[other] <= RIVAL)


## Tout ce qui pèse sur le moral en ce moment : texte -> effet.
func mood_factors() -> Dictionary[String, int]:
	var factors: Dictionary[String, int] = {}
	if satiety < 25.0:
		factors["faim"] = -20
	if energy < 20.0:
		factors["fatigue"] = -8
	if health < 50.0:
		factors["blessures"] = -10
	if friends():
		factors["amis"] = mini(friends().size() * 5, 10)
	if rivals():
		factors["rivaux"] = maxi(rivals().size() * -5, -10)
	for text in memories:
		factors[text] = memories[text][0]
	return factors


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
	return is_sleeping() and (building != null or in_ship) or is_researching()


## Installé au labo, donc à l'intérieur.
func is_researching() -> bool:
	return alive and task == Task.RESEARCH and path.is_empty()


func status() -> String:
	if not alive:
		return "Décès"
	if sulk_hours > 0 and task == Task.IDLE:
		return "Broie du noir"
	match task:
		Task.GATHER, Task.HARVEST: return "Récolte"
		Task.HAUL: return "Transporte"
		Task.BUILD: return "Construit"
		Task.RESCUE: return "Au secours"
		Task.MEND: return "Répare"
		Task.RESEARCH: return "Étudie"
		Task.DIG: return "Fouille"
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
	var state := {path = path.duplicate(), building = building_index,
		quirk = quirk.id, priorities = priorities.duplicate(),
		memories = memories.duplicate(true), relations = relations.duplicate()}
	for field in SAVED_FIELDS:
		state[field] = get(field)
	return state


static func from_state(state: Dictionary, buildings: Array[Building]) -> Colonist:
	var colonist := Colonist.new()
	for field in SAVED_FIELDS:
		if state.has(field):  # absent des sauvegardes plus anciennes
			colonist.set(field, state[field])
	colonist.path.assign(state.path)
	if state.has("quirk"):
		for i in state.priorities.size():  # les travaux ajoutés depuis gardent la valeur par défaut
			colonist.priorities[i] = state.priorities[i]
		for candidate in TRAITS:
			if candidate.id == state.quirk:
				colonist.quirk = candidate
	colonist.memories.assign(state.get("memories", {}).duplicate(true))
	colonist.relations.assign(state.get("relations", {}))
	if state.building >= 0:
		colonist.building = buildings[state.building]
	return colonist
