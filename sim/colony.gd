class_name Colony
extends RefCounted
## Toute la simulation, sans aucun affichage. Avance par pas fixes via [method tick].

signal logged(text: String)
## [param ending] vaut "departure", "settled" ou "lost".
signal ended(ending: StringName)
## Quelque chose d'audible vient de se produire (nom d'un son de sound_board.gd).
signal sounded(kind: StringName)

enum Feature { NONE, TREE, ROCK, BUSH, WRECK }

const BUILDINGS: Array[BuildingData] = [
	preload("res://data/buildings/shelter.tres"),
	preload("res://data/buildings/house.tres"),
]

const SHIP: Array[ShipSectionData] = [
	preload("res://data/ship/hull.tres"),
	preload("res://data/ship/power.tres"),
	preload("res://data/ship/engine.tres"),
]
## Au plus deux colons au vaisseau, pour que la récolte continue.
const MAX_SHIP_CREW := 2

const TICKS_PER_SECOND := 10
const DAWN_HOUR := 6.0
const NIGHT_HOUR := 21.0
const WALK_SPEED := 4.0  # cases par seconde
const WRECK_SIZE := Vector2i(4, 3)

const HUNGER_PER_HOUR := 3.0
const FATIGUE_PER_HOUR := 5.0
const STARVATION_PER_HOUR := 4.0
const HEAL_PER_HOUR := 0.5
const GROUND_SLEEP_PER_HOUR := 8.0
const HUNGRY := 35.0
const MEAL := 40.0

const GATHER_HOURS := 1.2
## Temps de travail entre deux coups de hache, de pioche ou de marteau.
const HOURS_PER_STROKE := 0.24
const YIELDS := {
	Feature.TREE: [&"wood", 3],
	Feature.ROCK: [&"metal", 3],
	Feature.BUSH: [&"food", 2],
}
const GATHER_SOUNDS := {Feature.TREE: &"chop", Feature.ROCK: &"mine", Feature.BUSH: &"pick"}

var planet: PlanetData
var features: Dictionary[Vector2i, Feature] = {}
## Cases que le joueur a demandé de récolter. Un buisson reste marqué après cueillette.
var marked: Dictionary[Vector2i, bool] = {}
## Buissons vides : heures restantes avant repousse.
var regrowing: Dictionary[Vector2i, float] = {}
var buildings: Array[Building] = []
var ship: Array[ShipSection] = []
var colonists: Array[Colonist] = []
var stock: Dictionary[StringName, int] = {}
var wreck_cell: Vector2i
var ticks := 0
var finished := false
var ending: StringName = &""

var _rng := RandomNumberGenerator.new()
var _grid := AStarGrid2D.new()
var _hours_per_tick: float
var _was_night := false


func _init(p_planet: PlanetData, map_seed: int) -> void:
	planet = p_planet
	_rng.seed = map_seed
	_hours_per_tick = 24.0 / (planet.day_seconds * TICKS_PER_SECOND)
	stock = {&"wood": planet.start_wood, &"metal": planet.start_metal, &"food": planet.start_food}
	for data in SHIP:
		ship.append(ShipSection.new(data))
	_generate(map_seed)


# --- Temps ---

func elapsed_hours() -> float:
	return ticks * _hours_per_tick


func hour() -> float:
	return fmod(DAWN_HOUR + elapsed_hours(), 24.0)


## Le jour change à l'aube.
func day() -> int:
	return int(elapsed_hours() / 24.0) + 1


func is_night() -> bool:
	return hour() >= NIGHT_HOUR or hour() < DAWN_HOUR


func tick() -> void:
	if finished:
		return
	ticks += 1
	if is_night() != _was_night:
		_was_night = is_night()
		logged.emit("La nuit tombe." if _was_night else "Jour %d : le soleil se lève." % day())
		sounded.emit(&"night" if _was_night else &"dawn")
	for cell: Vector2i in regrowing.keys():
		regrowing[cell] -= _hours_per_tick
		if regrowing[cell] <= 0.0:
			regrowing.erase(cell)
	for colonist in colonists:
		if colonist.alive:
			_tick_colonist(colonist)
	if alive_count() == 0:
		_finish(&"lost")
	elif has_settled():
		_finish(&"settled")


func alive_count() -> int:
	return colonists.filter(func(c: Colonist) -> bool: return c.alive).size()


func _finish(p_ending: StringName) -> void:
	finished = true
	ending = p_ending
	ended.emit(ending)


# --- Vaisseau ---

func repaired_count() -> int:
	return _count_sections(ShipSection.Condition.REPAIRED)


## Vrai quand tout a été démonté : plus aucun départ possible.
func is_ship_gone() -> bool:
	return _count_sections(ShipSection.Condition.SALVAGED) == ship.size()


func _count_sections(condition: ShipSection.Condition) -> int:
	return ship.filter(func(s: ShipSection) -> bool: return s.condition == condition).size()


func can_repair(index: int) -> bool:
	var section := ship[index]
	return not is_ship_gone() and section.job == ShipSection.Job.NONE \
			and section.condition != ShipSection.Condition.REPAIRED \
			and stock[&"wood"] >= section.data.repair_wood and stock[&"metal"] >= section.repair_metal()


func repair(index: int) -> bool:
	if not can_repair(index):
		return false
	var section := ship[index]
	stock[&"wood"] -= section.data.repair_wood
	stock[&"metal"] -= section.repair_metal()
	section.job = ShipSection.Job.REPAIR
	section.work_done = 0.0
	return true


func salvage(index: int) -> bool:
	var section := ship[index]
	if section.job != ShipSection.Job.NONE or section.condition == ShipSection.Condition.SALVAGED:
		return false
	section.job = ShipSection.Job.SALVAGE
	section.work_done = 0.0
	return true


## Démonter cette partie ferait-il renoncer au départ ?
func is_last_salvage(index: int) -> bool:
	for i in ship.size():
		if i != index and ship[i].condition != ShipSection.Condition.SALVAGED \
				and ship[i].job != ShipSection.Job.SALVAGE:
			return false
	return true


func cancel_ship_job(index: int) -> void:
	var section := ship[index]
	if section.job == ShipSection.Job.REPAIR:
		stock[&"wood"] += section.data.repair_wood
		stock[&"metal"] += section.repair_metal()
	section.job = ShipSection.Job.NONE
	section.work_done = 0.0


func can_launch() -> bool:
	return not finished and repaired_count() == ship.size() \
			and ship.all(func(s: ShipSection) -> bool: return s.job == ShipSection.Job.NONE) \
			and stock[&"food"] >= planet.departure_food


func launch() -> bool:
	if not can_launch():
		return false
	stock[&"food"] -= planet.departure_food
	sounded.emit(&"launch")
	_finish(&"departure")
	return true


## Places dans des bâtiments définitifs (les maisons, pas les abris).
func house_beds() -> int:
	var beds := 0
	for building in buildings:
		if building.data and building.data.upgrade_to == null:
			beds += building.data.beds
	return beds


func has_settled() -> bool:
	return is_ship_gone() and house_beds() >= alive_count() and stock[&"food"] >= planet.settle_food


func is_camp_heated() -> bool:
	return ship.any(func(s: ShipSection) -> bool:
		return s.data.id == &"power" and s.condition == ShipSection.Condition.REPAIRED)


# --- Ordres du joueur ---

func in_bounds(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, planet.map_size).has_point(cell)


func mark(cell: Vector2i) -> void:
	if YIELDS.has(features.get(cell, Feature.NONE)):
		marked[cell] = true


## Annule la récolte et le chantier présents sur la case. Un chantier est remboursé.
func cancel(cell: Vector2i) -> void:
	marked.erase(cell)
	var building := building_at(cell)
	if building == null or building.target == null:
		return
	stock[&"wood"] += building.target.wood_cost
	stock[&"metal"] += building.target.metal_cost
	building.target = null
	building.work_done = 0.0
	if building.data == null:
		buildings.erase(building)


func building_at(cell: Vector2i) -> Building:
	for building in buildings:
		if Rect2i(building.cell, building.size).has_point(cell):
			return building
	return null


func can_afford(data: BuildingData) -> bool:
	return stock[&"wood"] >= data.wood_cost and stock[&"metal"] >= data.metal_cost


func is_area_free(data: BuildingData, origin: Vector2i) -> bool:
	for y in data.size.y:
		for x in data.size.x:
			var cell := origin + Vector2i(x, y)
			if not in_bounds(cell) or features.has(cell) or building_at(cell):
				return false
	return true


func place(data: BuildingData, origin: Vector2i) -> bool:
	if not can_afford(data) or not is_area_free(data, origin):
		return false
	var building := Building.new()
	building.cell = origin
	building.size = data.size
	buildings.append(building)
	_start_work(building, data)
	return true


func can_upgrade(building: Building) -> bool:
	return building != null and building.target == null and building.data.upgrade_to != null \
			and can_afford(building.data.upgrade_to)


func upgrade(building: Building) -> bool:
	if not can_upgrade(building):
		return false
	_start_work(building, building.data.upgrade_to)
	return true


func _start_work(building: Building, data: BuildingData) -> void:
	stock[&"wood"] -= data.wood_cost
	stock[&"metal"] -= data.metal_cost
	building.target = data
	building.work_done = 0.0


# --- Colons ---

func _tick_colonist(c: Colonist) -> void:
	c.previous_position = c.position
	_update_needs(c)
	if not c.alive:
		return
	_check_urgent_needs(c)
	if c.task == Colonist.Task.IDLE:
		_choose_task(c)
	if c.path.is_empty():
		_perform(c)
	else:
		_walk(c)


func _update_needs(c: Colonist) -> void:
	c.satiety = maxf(c.satiety - HUNGER_PER_HOUR * _hours_per_tick, 0.0)
	var health_rate := HEAL_PER_HOUR if c.satiety > 20.0 else 0.0
	if c.is_sleeping():
		var rate := GROUND_SLEEP_PER_HOUR
		if c.building:
			rate = c.building.data.sleep_per_hour
			health_rate += c.building.data.heal_per_hour
		elif is_night() and not is_camp_heated():
			health_rate = -planet.cold_per_hour
		c.energy = minf(c.energy + rate * _hours_per_tick, 100.0)
	else:
		c.energy = maxf(c.energy - FATIGUE_PER_HOUR * _hours_per_tick, 0.0)
	if c.satiety <= 0.0:
		health_rate -= STARVATION_PER_HOUR
	c.health = clampf(c.health + health_rate * _hours_per_tick, 0.0, 100.0)
	if c.health <= 0.0:
		c.clear_task()
		c.alive = false
		logged.emit("%s n'a pas survécu." % c.name)
		sounded.emit(&"death")


func _check_urgent_needs(c: Colonist) -> void:
	if c.task in [Colonist.Task.EAT, Colonist.Task.HAUL]:
		return
	var sleeping := c.task == Colonist.Task.SLEEP
	if stock[&"food"] > 0 and c.satiety < (10.0 if sleeping else HUNGRY):
		_go(c, Colonist.Task.EAT, _wreck_surroundings())
	elif not sleeping and (c.energy < 20.0 or (is_night() and c.energy < 70.0)):
		_go_to_sleep(c)


func _go_to_sleep(c: Colonist) -> void:
	var best: Building = null
	for building in buildings:
		if building.data == null or _sleepers(building) >= building.data.beds:
			continue
		if best == null or building.data.sleep_per_hour > best.data.sleep_per_hour:
			best = building
	c.clear_task()
	if best:
		var bed := best.cells()[_sleepers(best) % best.cells().size()]
		if _go(c, Colonist.Task.SLEEP, [bed]):
			c.building = best
			return
	c.task = Colonist.Task.SLEEP


func _sleepers(building: Building) -> int:
	return colonists.filter(func(c: Colonist) -> bool:
		return c.task == Colonist.Task.SLEEP and c.building == building).size()


func _choose_task(c: Colonist) -> void:
	c.idle_ticks += 1
	if c.idle_ticks % 5 != 1:  # inutile de rechercher du travail à chaque pas
		return
	for building in buildings:
		if building.target and _go(c, Colonist.Task.BUILD, building.cells()):
			c.building = building
			return
	if _choose_ship_work(c):
		return
	var food_first := stock[&"food"] < alive_count() * 3
	var jobs: Array[Vector2i] = []
	var scores: Dictionary[Vector2i, float] = {}
	for cell in marked:
		if regrowing.has(cell) or _is_claimed(cell):
			continue
		jobs.append(cell)
		scores[cell] = c.position.distance_to(cell)
		if food_first and features[cell] == Feature.BUSH:
			scores[cell] -= 1000.0
	jobs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return scores[a] < scores[b])
	for cell in jobs:
		if _go(c, Colonist.Task.GATHER, _surroundings(Rect2i(cell, Vector2i.ONE))):
			c.target_cell = cell
			return


func _choose_ship_work(c: Colonist) -> bool:
	var crew := colonists.filter(func(other: Colonist) -> bool:
		return other.task == Colonist.Task.SHIP).size()
	if crew >= MAX_SHIP_CREW:
		return false
	for i in ship.size():
		if ship[i].job != ShipSection.Job.NONE and _go(c, Colonist.Task.SHIP, _wreck_surroundings()):
			c.section = i
			return true
	return false


func _is_claimed(cell: Vector2i) -> bool:
	return colonists.any(func(c: Colonist) -> bool:
		return c.task == Colonist.Task.GATHER and c.target_cell == cell)


func _perform(c: Colonist) -> void:
	match c.task:
		Colonist.Task.GATHER: _gather(c)
		Colonist.Task.HAUL: _deposit(c)
		Colonist.Task.BUILD: _build(c)
		Colonist.Task.SHIP: _work_on_ship(c)
		Colonist.Task.EAT: _eat(c)
		Colonist.Task.SLEEP:
			if not is_night() and c.energy >= 80.0:
				c.clear_task()


func _gather(c: Colonist) -> void:
	if not marked.has(c.target_cell):
		c.clear_task()
		return
	var feature := features[c.target_cell]
	_strike(c, GATHER_SOUNDS[feature])
	if c.work < GATHER_HOURS:
		return
	c.carried_kind = YIELDS[feature][0]
	c.carried_amount = YIELDS[feature][1]
	if feature == Feature.BUSH:
		regrowing[c.target_cell] = planet.bush_regrow_hours
	else:
		features.erase(c.target_cell)
		marked.erase(c.target_cell)
		_grid.set_point_solid(c.target_cell, false)
	_go(c, Colonist.Task.HAUL, _wreck_surroundings())


## Avance le travail d'un pas, avec un son à chaque coup porté.
func _strike(c: Colonist, sound: StringName) -> void:
	var strokes := floori(c.work / HOURS_PER_STROKE)
	c.work += _hours_per_tick
	if floori(c.work / HOURS_PER_STROKE) > strokes:
		sounded.emit(sound)


func _deposit(c: Colonist) -> void:
	stock[c.carried_kind] += c.carried_amount
	c.carried_kind = &""
	c.carried_amount = 0
	c.clear_task()
	sounded.emit(&"deposit")


func _build(c: Colonist) -> void:
	var building := c.building
	if building.target == null:  # terminé par un autre colon, ou annulé
		c.clear_task()
		return
	_strike(c, &"hammer")
	building.work_done += _hours_per_tick
	if building.work_done >= building.target.work_hours:
		building.data = building.target
		building.target = null
		building.work_done = 0.0
		logged.emit("%s : construction terminée." % building.data.display_name)
		c.clear_task()
		sounded.emit(&"built")


func _work_on_ship(c: Colonist) -> void:
	var section := ship[c.section]
	if section.job == ShipSection.Job.NONE:  # terminé par un autre colon, ou annulé
		c.clear_task()
		return
	_strike(c, &"hammer" if section.job == ShipSection.Job.REPAIR else &"mine")
	section.work_done += _hours_per_tick
	if section.progress() < 1.0:
		return
	if section.job == ShipSection.Job.REPAIR:
		section.condition = ShipSection.Condition.REPAIRED
		logged.emit("%s : en état de marche !" % section.data.display_name)
	else:
		section.condition = ShipSection.Condition.SALVAGED
		stock[&"metal"] += section.data.salvage_metal
		logged.emit("%s en pièces : +%d métal." % [
			section.data.display_name, section.data.salvage_metal])
	section.job = ShipSection.Job.NONE
	section.work_done = 0.0
	c.clear_task()
	sounded.emit(&"built")


func _eat(c: Colonist) -> void:
	if stock[&"food"] > 0:
		sounded.emit(&"eat")
	while stock[&"food"] > 0 and c.satiety <= 100.0 - MEAL:
		stock[&"food"] -= 1
		c.satiety += MEAL
	c.clear_task()


# --- Déplacements ---

func _walk(c: Colonist) -> void:
	c.position = c.position.move_toward(c.path[0], WALK_SPEED / TICKS_PER_SECOND)
	if c.position.is_equal_approx(c.path[0]):
		c.path.pop_front()


## Donne la tâche au colon s'il peut atteindre une des cases ; sinon ne change rien.
func _go(c: Colonist, task: Colonist.Task, goals: Array[Vector2i]) -> bool:
	var from := c.cell()
	goals = goals.filter(func(cell: Vector2i) -> bool: return not _grid.is_point_solid(cell))
	goals.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return from.distance_squared_to(a) < from.distance_squared_to(b))
	for goal in goals:
		var path := _grid.get_id_path(from, goal)
		if not path.is_empty():
			c.clear_task()
			c.task = task
			c.path = path
			return true
	return false


func _wreck_surroundings() -> Array[Vector2i]:
	return _surroundings(Rect2i(wreck_cell, WRECK_SIZE))


func _surroundings(area: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var outer := area.grow(1)
	for y in range(outer.position.y, outer.end.y):
		for x in range(outer.position.x, outer.end.x):
			var cell := Vector2i(x, y)
			if in_bounds(cell) and not area.has_point(cell):
				result.append(cell)
	return result


# --- Sauvegarde ---

## État complet, composé uniquement de valeurs simples (aucun objet).
func to_state() -> Dictionary:
	return {
		planet = planet.resource_path,
		ticks = ticks,
		stock = stock.duplicate(),
		features = features.duplicate(),
		marked = marked.duplicate(),
		regrowing = regrowing.duplicate(),
		ship = ship.map(func(s: ShipSection) -> Dictionary: return s.to_state()),
		buildings = buildings.map(func(b: Building) -> Dictionary: return b.to_state()),
		colonists = colonists.map(func(c: Colonist) -> Dictionary:
			return c.to_state(buildings.find(c.building))),
	}


static func from_state(state: Dictionary) -> Colony:
	var colony := Colony.new(load(state.planet), 0)
	colony.ticks = state.ticks
	colony._was_night = colony.is_night()
	colony.stock.assign(state.stock)
	colony.features.assign(state.features)
	colony.marked.assign(state.marked)
	colony.regrowing.assign(state.regrowing)
	colony._refresh_grid()
	var ship_states: Array = state.get("ship", [])  # absent des sauvegardes plus anciennes
	for i in ship_states.size():
		colony.ship[i].restore(ship_states[i])
	for building_state: Dictionary in state.buildings:
		colony.buildings.append(Building.from_state(building_state, find_building_data))
	colony.colonists.clear()
	for colonist_state: Dictionary in state.colonists:
		colony.colonists.append(Colonist.from_state(colonist_state, colony.buildings))
	return colony


## Renvoie null pour un identifiant vide ou inconnu.
static func find_building_data(id: StringName) -> BuildingData:
	for data in BUILDINGS:
		if data.id == id:
			return data
	return null


# --- Génération ---

func _generate(map_seed: int) -> void:
	_grid.region = Rect2i(Vector2i.ZERO, planet.map_size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()

	wreck_cell = (planet.map_size - WRECK_SIZE) / 2
	var wreck := Rect2i(wreck_cell, WRECK_SIZE)
	for y in range(wreck.position.y, wreck.end.y):
		for x in range(wreck.position.x, wreck.end.x):
			features[Vector2i(x, y)] = Feature.WRECK

	var free: Array[Vector2i] = []
	for y in planet.map_size.y:
		for x in planet.map_size.x:
			if not wreck.grow(3).has_point(Vector2i(x, y)):
				free.append(Vector2i(x, y))
	_scatter(free, Feature.TREE, planet.trees, map_seed)
	_scatter(free, Feature.ROCK, planet.rocks, map_seed + 1)
	_scatter(free, Feature.BUSH, planet.bushes, map_seed + 2)

	_refresh_grid()

	var spots := _wreck_surroundings()
	for i in planet.colonist_names.size():
		var colonist := Colonist.new()
		colonist.name = planet.colonist_names[i]
		colonist.position = spots[(i * 5) % spots.size()]
		colonist.previous_position = colonist.position
		colonist.satiety = _rng.randf_range(70.0, 90.0)
		colonist.energy = _rng.randf_range(80.0, 100.0)
		colonists.append(colonist)


func _refresh_grid() -> void:
	_grid.fill_solid_region(_grid.region, false)
	for cell in features:
		_grid.set_point_solid(cell, features[cell] != Feature.BUSH)


## Place [param count] éléments en bosquets : on garde les cases au bruit le plus élevé.
func _scatter(free: Array[Vector2i], feature: Feature, count: int, noise_seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.15
	var scores: Dictionary[Vector2i, float] = {}
	for cell in free:
		scores[cell] = noise.get_noise_2dv(cell) + _rng.randf() * 0.5
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return scores[a] > scores[b])
	for i in mini(count, free.size()):
		features[free.pop_front()] = feature
