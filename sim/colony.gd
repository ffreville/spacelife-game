class_name Colony
extends RefCounted
## Toute la simulation, sans aucun affichage. Avance par pas fixes via [method tick].

signal logged(text: String)
## [param ending] vaut "departure", "settled", "beacon" ou "lost".
signal ended(ending: StringName)
## Quelque chose d'audible vient de se produire (nom d'un son de sound_board.gd).
signal sounded(kind: StringName)
## Deux colons viennent de sympathiser, ou de se disputer.
signal talked(a: Colonist, b: Colonist, friendly: bool)

## Un événement attend une décision du joueur.
signal event_started

enum Feature { NONE, TREE, ROCK, BUSH, WRECK }

const BUILDINGS: Array[BuildingData] = [
	preload("res://data/buildings/shelter.tres"),
	preload("res://data/buildings/house.tres"),
	preload("res://data/buildings/field.tres"),
	preload("res://data/buildings/workshop.tres"),
	preload("res://data/buildings/lightning_rod.tres"),
	preload("res://data/buildings/brazier.tres"),
	preload("res://data/buildings/canopy.tres"),
	preload("res://data/buildings/table.tres"),
	preload("res://data/buildings/lab.tres"),
	preload("res://data/buildings/greenhouse.tres"),
	preload("res://data/buildings/beacon.tres"),
]
const EVENTS: Array[EventData] = [
	preload("res://data/events/trader.tres"),
	preload("res://data/events/signal.tres"),
	preload("res://data/events/quarrel.tres"),
	preload("res://data/events/fever.tres"),
	preload("res://data/events/birthday.tres"),
	preload("res://data/events/wanderer.tres"),
	preload("res://data/events/tablet.tres"),
	preload("res://data/events/vermin.tres"),
	preload("res://data/events/homesick.tres"),
	preload("res://data/events/sculpture.tres"),
]
## Premier événement, délai moyen entre deux, et temps laissé pour répondre, en heures de jeu.
const FIRST_EVENT_HOUR := 22.0
const EVENT_GAP_HOURS := 34.0
const EVENT_ANSWER_HOURS := 10.0
## Un événement ne fait pas descendre la santé plus bas.
const EVENT_MIN_HEALTH := 15.0
const TECHS: Array[TechData] = [
	preload("res://data/techs/medicine.tres"),
	preload("res://data/techs/clothing.tres"),
	preload("res://data/techs/preserves.tres"),
	preload("res://data/techs/greenhouse.tres"),
	preload("res://data/techs/tools.tres"),
	preload("res://data/techs/reinforcement.tres"),
	preload("res://data/techs/hold.tres"),
]

const SHIP: Array[ShipSectionData] = [
	preload("res://data/ship/hull.tres"),
	preload("res://data/ship/power.tres"),
	preload("res://data/ship/engine.tres"),
]
const PLANETS: Array[PlanetData] = [
	preload("res://data/planets/crash_site.tres"),
	preload("res://data/planets/frost.tres"),
	preload("res://data/planets/desert.tres"),
]
## Unités de bois, métal et nourriture que la soute peut emporter, en tout.
const HOLD_CAPACITY := 60
## Chargement proposé, dans l'ordre d'importance, avant de compléter avec ce qui reste.
const CARGO_SHARES: Dictionary[StringName, int] = {&"food": 30, &"wood": 20, &"metal": 10}
## Distance à l'épave, en cases, chauffée ou climatisée de jour par l'énergie réparée.
const CAMP_HEAT_RADIUS := 7.0
const HEAT_START := 11.0
const HEAT_END := 17.0
## Le moral va vers cette base, plus les effets du moment.
const MORALE_BASE := 55
const MORALE_PER_HOUR := 2.5
## Sous ce moral, risque par heure de tout laisser en plan quelque temps.
const BREAK_MORALE := 15.0
const BREAK_CHANCE := 0.2
const SULK_HOURS := 6
const TALK_DISTANCE := 3.5
## Chance par heure que deux personnes proches et réveillées se parlent vraiment.
const TALK_CHANCE := 0.2
const TALK_WAIT_HOURS := 5
## Là où il est dur de rester dehors, un colon affaibli va se mettre à l'abri puis repart.
const WEAK_HEALTH := 45.0
const RESTED_HEALTH := 75.0
## Au plus deux colons au vaisseau (ou la moitié), pour que la récolte continue.
const MIN_SHIP_CREW := 2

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
const RESCUE_HOURS := 1.0
const RUIN_SIZE := Vector2i(2, 2)
const MAX_DIGGERS := 3
## Écart de résistance au-delà duquel on laisse son lit.
const BED_SWAP_MARGIN := 20.0
## Distance minimale entre l'épave et une capsule ou un jeune arbre, en cases.
const WILD_MIN_DISTANCE := 8.0
const HARVEST_HOURS := 2.0
## Durée d'une séance au labo, avant de regarder s'il y a plus urgent.
const RESEARCH_SESSION_HOURS := 1.0
## Heures de pousse perdues par heure de tempête.
const STORM_CROP_LOSS := 2.0
## Part des dégâts de tempête qui reste près d'un paratonnerre.
const PROTECTED_DAMAGE := 0.5
const STORM_WALK_FACTOR := 0.6
const MEND_PER_HOUR := 20.0
## Solidité rendue par unité de bois.
const MEND_PER_WOOD := 10.0
## Temps de travail entre deux coups de hache, de pioche ou de marteau.
const HOURS_PER_STROKE := 0.24
const YIELDS := {
	Feature.TREE: [&"wood", 3],
	Feature.ROCK: [&"metal", 3],
	Feature.BUSH: [&"food", 2],
}
const GATHER_WORK := {
	Feature.TREE: Colonist.Work.WOOD,
	Feature.ROCK: Colonist.Work.MINING,
	Feature.BUSH: Colonist.Work.FORAGING,
}
## Nourriture en plus par buisson pour une personne dont c'est le métier.
const FORAGER_BONUS := 1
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
## Heures (depuis le crash) de début et de fin de la prochaine tempête, ou de celle en cours.
var storm_start := 0.0
var storm_end := 0.0
## Ordre du joueur : tout le monde se met à l'abri. Levé à la fin de la tempête.
var alert := false
## Capsule de survie en attente, ou null.
var pod: RescuePod
var next_pod_hour := 0.0
## Technologies acquises, et heures passées sur les autres, par identifiant.
var researched: Array[StringName] = []
var research_done: Dictionary[StringName, float] = {}
## Technologie à l'étude, ou null.
var studying: TechData
## Événement en attente d'une réponse, ou null, et les personnes concernées.
var event: EventData
var event_a: Colonist
var event_b: Colonist
var event_deadline := 0.0
var next_event_hour := 0.0
## Événements déjà vus, pour ne pas les répéter avant d'avoir fait le tour.
var seen_events: Array[StringName] = []
## Coin de la ruine à fouiller ; (-1, -1) si le fragment de cette planète a été trouvé lors d'un passage précédent.
var ruin_cell := Vector2i(-1, -1)
var dig_ordered := false
var dig_done := 0.0
## Fragments de balise retrouvés depuis le début de la partie.
var fragments: Array[StringName] = []
## Combientième planète de cette partie, et jours passés sur les précédentes.
var journey := 1
var past_days := 0
var finished := false
var ending: StringName = &""

var _rng := RandomNumberGenerator.new()
## Tirages du moral et des relations, séparés pour ne pas changer la météo.
var _social_rng := RandomNumberGenerator.new()
## Tirages des événements, séparés pour la même raison.
var _event_rng := RandomNumberGenerator.new()
var _grid := AStarGrid2D.new()
var _hours_per_tick: float
var _was_night := false
var _was_storm := false
var _was_hot := false
var _was_forecast := false


func _init(p_planet: PlanetData, map_seed: int) -> void:
	planet = p_planet
	_rng.seed = map_seed
	_social_rng.seed = map_seed + 1000
	_event_rng.seed = map_seed + 2000
	next_event_hour = FIRST_EVENT_HOUR * _event_rng.randf_range(0.8, 1.2)
	_hours_per_tick = 24.0 / (planet.day_seconds * TICKS_PER_SECOND)
	stock = {&"wood": planet.start_wood, &"metal": planet.start_metal, &"food": planet.start_food}
	for data in SHIP:
		ship.append(ShipSection.new(data))
	_generate(map_seed)
	_schedule_storm(planet.first_storm_hour * _rng.randf_range(0.9, 1.1))
	next_pod_hour = planet.first_pod_hour * _rng.randf_range(0.9, 1.1)
	_place_ruin(map_seed + 3000)


# --- Voyage ---

## Chargement par défaut : les parts prévues, puis le reste de la soute.
static func default_cargo(available: Dictionary[StringName, int], capacity := HOLD_CAPACITY) -> Dictionary[StringName, int]:
	var cargo: Dictionary[StringName, int] = {}
	var room := capacity
	for kind in CARGO_SHARES:
		cargo[kind] = mini(available[kind], CARGO_SHARES[kind])
		room -= cargo[kind]
	for kind in CARGO_SHARES:
		var extra := mini(available[kind] - cargo[kind], room)
		cargo[kind] += extra
		room -= extra
	return cargo


## Nouvelle colonie sur [param destination] avec l'équipage de celle-ci, qui vient de décoller.
## L'atterrissage abîme tout sauf la coque.
func travel_to(destination: PlanetData, cargo: Dictionary[StringName, int], map_seed: int) -> Colony:
	var next := Colony.new(destination, map_seed)
	next.journey = journey + 1
	next.past_days = past_days + day()
	next.stock.assign(cargo)
	next.researched = researched.duplicate()
	next.research_done = research_done.duplicate()
	next.studying = studying
	next.seen_events = seen_events.duplicate()
	next.fragments = fragments.duplicate()
	if next.has_fragment():
		next.ruin_cell = Vector2i(-1, -1)
	next.ship[0].condition = ShipSection.Condition.REPAIRED
	next.colonists.clear()
	var spots := next._wreck_surroundings()
	for c in colonists:
		if not c.alive:
			continue
		c.clear_task()
		c.carried_kind = &""
		c.carried_amount = 0
		c.position = spots[(next.colonists.size() * 5) % spots.size()]
		c.previous_position = c.position
		c.satiety = 80.0
		c.energy = 90.0
		c.health = maxf(c.health, 80.0)
		c.sulk_hours = 0
		c.remember("nouveau monde", 10, 48)
		next.colonists.append(c)
	for c in next.colonists:  # on n'emporte que les liens avec les gens du voyage
		for other: String in c.relations.keys():
			if not next.colonists.any(func(o: Colonist) -> bool: return o.name == other):
				c.relations.erase(other)
	return next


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
		if not _was_night:
			_grow_trees()
			_remember_night()
	_update_storm()
	_update_heat()
	if ticks % roundi(1.0 / _hours_per_tick) == 0:
		_update_moods()
	_update_event()
	_update_pod()
	_update_fields()
	for cell: Vector2i in regrowing.keys():
		regrowing[cell] -= _hours_per_tick
		if regrowing[cell] <= 0.0:
			regrowing.erase(cell)
	for colonist in colonists:
		if colonist.alive:
			_tick_colonist(colonist)
	if finished:  # la balise vient d'être achevée
		return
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


# --- Tempêtes ---

func is_storm() -> bool:
	return elapsed_hours() >= storm_start and elapsed_hours() < storm_end


## Vrai quand une tempête est annoncée mais n'a pas commencé.
func is_storm_forecast() -> bool:
	var wait := storm_start - elapsed_hours()
	return wait > 0.0 and wait <= planet.storm_warning_hours


## De 0 (calme) à 1 (plein cœur de la tempête).
func storm_strength() -> float:
	var now := elapsed_hours()
	return clampf(minf(now - storm_start, storm_end - now), 0.0, 1.0)


## Nombre de colons qui resteraient dehors si tout le monde devait s'abriter.
func missing_refuges() -> int:
	return 0 if _is_repaired(&"hull") else missing_beds()


## Nombre de colons sans lit dans un bâtiment.
func missing_beds() -> int:
	var beds := 0
	for building in buildings:
		if building.data:
			beds += building.data.beds
	return maxi(alive_count() - beds, 0)


func _schedule_storm(start: float) -> void:
	storm_start = start
	storm_end = start + planet.storm_hours * _rng.randf_range(0.8, 1.2)


func _grow_trees() -> void:
	var missing := planet.trees - features.values().count(Feature.TREE)
	for i in mini(missing, planet.trees_per_day):
		var cell := _find_wild_cell()
		if cell.x >= 0:
			features[cell] = Feature.TREE
			_grid.set_point_solid(cell)


func _update_storm() -> void:
	if is_storm_forecast() and not _was_forecast:
		logged.emit("Une tempête approche !")
		sounded.emit(&"alarm")
	_was_forecast = is_storm_forecast()
	if is_storm() and not _was_storm:
		logged.emit("La tempête éclate.")
	elif _was_storm and not is_storm():
		logged.emit("La tempête est passée.")
		alert = false
		_schedule_storm(elapsed_hours() + planet.storm_gap_hours * _rng.randf_range(0.8, 1.2))
	_was_storm = is_storm()
	if not is_storm():
		return
	for building: Building in buildings.duplicate():
		if building.data == null:
			continue
		building.integrity -= building.data.storm_wear_per_hour * _storm_exposure(building) * _hours_per_tick
		if building.integrity <= 0.0:
			_collapse(building)


## Vrai aux heures où le soleil blesse.
func is_hot() -> bool:
	return planet.heat_per_hour > 0.0 and hour() >= HEAT_START and hour() < HEAT_END


func _update_heat() -> void:
	if is_hot() == _was_hot:
		return
	_was_hot = is_hot()
	logged.emit("Le soleil devient brûlant." if _was_hot else "La chaleur retombe.")
	if not _was_hot and not is_storm() and not is_storm_forecast():
		alert = false


func _update_fields() -> void:
	for building in buildings:
		if building.is_field():
			var rate := 1.0 if building.data.enclosed or _is_comfortable(building.center()) else planet.crop_growth
			if is_storm() and not building.data.enclosed:
				rate = -STORM_CROP_LOSS * _storm_exposure(building)
			building.growth = clampf(building.growth + rate * _hours_per_tick, 0.0, building.data.grow_hours)


func _storm_exposure(building: Building) -> float:
	var exposure := 1.0 - tech_total(&"wear_cut")
	for other in buildings:
		if other.data and other.center().distance_to(building.center()) < other.data.protection_radius:
			return exposure * PROTECTED_DAMAGE
	return exposure


func _collapse(building: Building) -> void:
	logged.emit("%s : le bâtiment s'est effondré !" % building.data.display_name)
	sounded.emit(&"collapse")
	building.data = null
	cancel(building.cell)  # rembourse une amélioration en cours
	buildings.erase(building)
	for c in colonists:
		if c.building == building:
			c.clear_task()


# --- Moral et relations ---

func _update_moods() -> void:
	var alive := colonists.filter(func(c: Colonist) -> bool: return c.alive)
	for c: Colonist in alive:
		c.talk_wait = maxi(c.talk_wait - 1, 0)
		for text: String in c.memories.keys():
			c.memories[text][1] -= 1
			if c.memories[text][1] <= 0:
				c.memories.erase(text)
		var target := MORALE_BASE
		for effect: int in c.mood_factors().values():
			target += effect
		c.morale = move_toward(c.morale, clampf(target, 0.0, 100.0), MORALE_PER_HOUR)
		if c.sulk_hours > 0:
			c.sulk_hours -= 1
			if c.sulk_hours == 0:
				c.remember("a vidé son sac", 25, 36)
		elif c.morale < BREAK_MORALE and c.task not in [Colonist.Task.EAT, Colonist.Task.HAUL,
				Colonist.Task.SLEEP, Colonist.Task.RESCUE] and _social_rng.randf() < BREAK_CHANCE:
			c.clear_task()
			c.sulk_hours = SULK_HOURS
			logged.emit("%s craque et ne veut plus travailler." % c.name)
	for i in alive.size():
		for j in range(i + 1, alive.size()):
			var a: Colonist = alive[i]
			var b: Colonist = alive[j]
			if a.talk_wait == 0 and b.talk_wait == 0 and not a.is_sleeping() and not b.is_sleeping() \
					and a.position.distance_to(b.position) < TALK_DISTANCE and _social_rng.randf() < TALK_CHANCE:
				_talk(a, b)


func _talk(a: Colonist, b: Colonist) -> void:
	var opinion: float = a.relations.get(b.name, 0.0)
	var chance := 0.53 + opinion / 150.0 + ((a.morale + b.morale) / 2.0 - 50.0) / 250.0
	if a.profession == b.profession:
		chance += 0.08
	if _table():
		chance += 0.1
	var friendly := _social_rng.randf() < chance
	var shift := _social_rng.randf_range(6.0, 12.0)
	if not a.relations.has(b.name):  # la première impression compte double
		shift *= 2.0
	var after := clampf(opinion + (shift if friendly else -shift), -100.0, 100.0)
	a.relations[b.name] = after
	b.relations[a.name] = after
	for pair: Array in [[a, b], [b, a]]:
		if friendly:
			pair[0].remember("bon moment avec %s" % pair[1].name, 5, 20)
		else:
			pair[0].remember("dispute avec %s" % pair[1].name, -8, 20)
	if opinion < Colonist.FRIEND and after >= Colonist.FRIEND:
		logged.emit("%s et %s sont maintenant amis." % [a.name, b.name])
	elif opinion > Colonist.RIVAL and after <= Colonist.RIVAL:
		logged.emit("%s et %s ne se supportent plus." % [a.name, b.name])
	a.talk_wait = TALK_WAIT_HOURS
	b.talk_wait = TALK_WAIT_HOURS
	talked.emit(a, b, friendly)


func _remember_night() -> void:
	for c in colonists:
		if not c.is_sleeping():
			continue
		c.memories.erase("nuit dehors")
		if not c.is_sheltered():
			c.remember("nuit dehors", -12, 23)
		elif c.building and c.building.data.upgrade_to == null:
			c.remember("nuit en maison", 10, 23)


func _grieve(lost: Colonist) -> void:
	for c in colonists:
		if c.alive:
			var opinion: float = c.relations.get(lost.name, 0.0)
			var effect := -30 if opinion >= Colonist.FRIEND else (-4 if opinion <= Colonist.RIVAL else -15)
			c.remember("deuil de %s" % lost.name, effect, 72)
			c.relations.erase(lost.name)


## Table commune terminée, ou null.
func _table() -> Building:
	for building in buildings:
		if building.data and building.data.meal_mood > 0:
			return building
	return null


# --- Balise ---

func has_fragment() -> bool:
	return planet.fragment_id in fragments


func has_all_fragments() -> bool:
	return PLANETS.all(func(p: PlanetData) -> bool: return p.fragment_id in fragments)


func ruin_area() -> Rect2i:
	return Rect2i(ruin_cell, RUIN_SIZE) if ruin_cell.x >= 0 else Rect2i()


func can_dig() -> bool:
	return ruin_cell.x >= 0 and not has_fragment()


## Ordonne ou suspend les fouilles ; le travail fait n'est pas perdu.
func toggle_dig() -> void:
	dig_ordered = can_dig() and not dig_ordered


func dig_progress() -> float:
	return 1.0 if has_fragment() else dig_done / planet.dig_hours


func beacon() -> Building:
	for building in buildings:
		if (building.target if building.target else building.data).is_beacon:
			return building
	return null


## Cherche une place libre et accessible, assez loin de l'épave.
func _place_ruin(ruin_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ruin_seed
	var spots: Array[Vector2i] = []
	for y in range(1, planet.map_size.y - RUIN_SIZE.y):
		for x in range(1, planet.map_size.x - RUIN_SIZE.x):
			var cell := Vector2i(x, y)
			if cell.distance_to(wreck_cell + WRECK_SIZE / 2) >= WILD_MIN_DISTANCE + 2.0 and _is_free(Rect2i(cell, RUIN_SIZE)):
				spots.append(cell)
	while not spots.is_empty():
		var spot: Vector2i = spots.pop_at(rng.randi() % spots.size())
		if not _grid.get_id_path(_wreck_surroundings()[0], spot).is_empty():
			ruin_cell = spot
			return


func _choose_digging(c: Colonist) -> bool:
	var team := colonists.filter(func(other: Colonist) -> bool: return other.task == Colonist.Task.DIG).size()
	if not dig_ordered or not can_dig() or team >= MAX_DIGGERS:
		return false
	var offset := colonists.find(c) % 4
	return _go(c, Colonist.Task.DIG, [ruin_cell + Vector2i(offset % 2, offset / 2)])


func _dig(c: Colonist) -> void:
	if not dig_ordered or not can_dig():
		c.clear_task()
		return
	var speed := _work_speed(c, Colonist.Work.MINING)
	_strike(c, &"mine", speed)
	dig_done += _hours_per_tick * speed
	if dig_done < planet.dig_hours:
		return
	dig_ordered = false
	fragments.append(planet.fragment_id)
	logged.emit("Fragment retrouvé : %s (%d / %d) !" % [planet.fragment_name.to_lower(), fragments.size(), PLANETS.size()])
	for other in colonists:
		if other.alive:
			other.remember("un fragment retrouvé", 10, 48)
	sounded.emit(&"discovery")
	c.clear_task()


# --- Événements ---

func _update_event() -> void:
	if event:
		if not is_event_cast_alive():
			_close_event()
		elif elapsed_hours() >= event_deadline:
			logged.emit(answer(event.choices.size() - 1))
	elif elapsed_hours() >= next_event_hour and not is_night() and not is_storm() and not alert:
		_start_event()


## Faux si une des personnes concernées est morte entre-temps.
func is_event_cast_alive() -> bool:
	return (event_a == null or event_a.alive) and (event_b == null or event_b.alive)


func _start_event() -> void:
	var possible := EVENTS.filter(func(e: EventData) -> bool: return not _find_cast(e).is_empty())
	var fresh := possible.filter(func(e: EventData) -> bool: return e.id not in seen_events)
	if fresh.is_empty() and not possible.is_empty():  # on a fait le tour
		seen_events.clear()
		fresh = possible
	if fresh.is_empty():
		next_event_hour += 6.0
		return
	event = fresh[_event_rng.randi() % fresh.size()]
	var casts := _find_cast(event)
	var chosen: Array = casts[_event_rng.randi() % casts.size()]
	event_a = chosen[0]
	event_b = chosen[1]
	event_deadline = elapsed_hours() + EVENT_ANSWER_HOURS
	seen_events.append(event.id)
	logged.emit("Événement : %s" % event.title)
	sounded.emit(&"alarm")
	event_started.emit()


## Tous les couples {a}, {b} possibles ; vide si l'événement ne peut pas arriver maintenant.
func _find_cast(e: EventData) -> Array:
	if stock[&"food"] < e.min_food or (e.needs_room and (pod or alive_count() >= planet.max_colonists)) \
			or (e.needs_study and (studying == null or lab() == null)):
		return []
	var alive := colonists.filter(func(c: Colonist) -> bool: return c.alive)
	match e.cast:
		EventData.Cast.NOBODY: return [[null, null]]
		EventData.Cast.ONE: return alive.map(func(c: Colonist) -> Array: return [c, null])
	var pairs := []
	for a: Colonist in alive:
		for b: Colonist in alive:
			var opinion: float = a.relations.get(b.name, 0.0)
			if a != b and (opinion < 0.0 if e.cast == EventData.Cast.TENSE_PAIR else opinion >= Colonist.FRIEND):
				pairs.append([a, b])
	return pairs


## Remplace {a} et {b} par les noms des personnes concernées.
func event_text(text: String) -> String:
	return text.format({a = event_a.name if event_a else "", b = event_b.name if event_b else ""})


func can_answer(index: int) -> bool:
	var choice := event.choices[index]
	return stock[&"wood"] >= choice.wood_cost and stock[&"metal"] >= choice.metal_cost \
			and stock[&"food"] >= choice.food_cost


## Applique un choix et renvoie le récit de ce qui s'est passé (vide si c'est impossible).
func answer(index: int) -> String:
	if event == null or not can_answer(index):
		return ""
	var choice := event.choices[index]
	stock[&"wood"] -= choice.wood_cost
	stock[&"metal"] -= choice.metal_cost
	stock[&"food"] -= choice.food_cost
	var lucky := choice.success_chance >= 1.0 or _event_rng.randf() < choice.success_chance
	var outcome := choice.success if lucky else choice.failure
	var story := event_text(outcome.text)
	_apply_outcome(outcome)
	_close_event()
	return story


func _apply_outcome(outcome: EventOutcome) -> void:
	stock[&"wood"] = maxi(stock[&"wood"] + outcome.wood, 0)
	stock[&"metal"] = maxi(stock[&"metal"] + outcome.metal, 0)
	stock[&"food"] = maxi(stock[&"food"] + outcome.food, 0)
	if event_a and outcome.health != 0:
		event_a.health = clampf(event_a.health + outcome.health, minf(event_a.health, EVENT_MIN_HEALTH), 100.0)
	for c in colonists:
		var effect := outcome.mood_all
		if c == event_a:
			effect += outcome.mood_a
		elif c == event_b:
			effect += outcome.mood_b
		if c.alive and effect != 0:
			c.remember(outcome.memory, effect, outcome.memory_hours)
	if event_a and event_b and outcome.relation != 0.0:
		var opinion := clampf(event_a.relations.get(event_b.name, 0.0) + outcome.relation, -100.0, 100.0)
		event_a.relations[event_b.name] = opinion
		event_b.relations[event_a.name] = opinion
	if studying and outcome.research_hours > 0.0:
		_add_research(outcome.research_hours)
	if outcome.newcomer:
		var survivor := _make_survivor()
		survivor.position = _wreck_surroundings()[0]
		survivor.previous_position = survivor.position
		colonists.append(survivor)
		logged.emit("%s rejoint la colonie." % survivor.name)


func _close_event() -> void:
	event = null
	event_a = null
	event_b = null
	next_event_hour = elapsed_hours() + EVENT_GAP_HOURS * _event_rng.randf_range(0.75, 1.25)


# --- Recherche ---

## Somme d'un effet de [TechData] sur toutes les technologies acquises.
func tech_total(effect: StringName) -> float:
	var total := 0.0
	for tech in TECHS:
		if tech.id in researched:
			total += tech.get(effect)
	return total


## Technologie à acquérir avant de pouvoir construire ce bâtiment, ou null.
func missing_tech(data: BuildingData) -> TechData:
	for tech in TECHS:
		if tech.unlocks == data and tech.id not in researched:
			return tech
	return null


func can_study(tech: TechData) -> bool:
	return tech.id not in researched and (tech.requires == null or tech.requires.id in researched)


## Change de sujet d'étude. Le travail déjà fait sur un autre sujet n'est pas perdu.
func study(tech: TechData) -> bool:
	if not can_study(tech):
		return false
	studying = tech
	return true


## De 0 à 1.
func research_progress(tech: TechData) -> float:
	return 1.0 if tech.id in researched else research_done.get(tech.id, 0.0) / tech.research_hours


## Labo terminé, ou null.
func lab() -> Building:
	for building in buildings:
		if building.data and building.data.research_desks > 0:
			return building
	return null


func researchers() -> Array[Colonist]:
	return colonists.filter(func(c: Colonist) -> bool: return c.task == Colonist.Task.RESEARCH)


func _choose_research(c: Colonist) -> bool:
	if c.is_researching():  # rien de plus urgent : il reste à son poste
		return true
	var place := lab()
	var team := researchers()
	if studying == null or place == null or team.size() >= place.data.research_desks:
		return false
	var desks := place.cells().filter(func(cell: Vector2i) -> bool:
		return not team.any(func(other: Colonist) -> bool: return other.target_cell == cell))
	var desk: Vector2i = desks[0]
	if not _go(c, Colonist.Task.RESEARCH, [desk]):
		return false
	c.building = place
	c.target_cell = desk
	return true


func _research(c: Colonist) -> void:
	if studying == null:
		c.clear_task()
		return
	var speed := _work_speed(c, Colonist.Work.RESEARCH)
	c.work += _hours_per_tick
	if _add_research(_hours_per_tick * speed):
		c.clear_task()
	elif c.work >= RESEARCH_SESSION_HOURS and not alert:  # pendant une alerte, le labo sert d'abri
		sounded.emit(&"research")
		c.work = 0.0
		c.idle_ticks = 0
		_choose_task(c)


## Renvoie vrai si cela suffit à terminer l'étude en cours.
func _add_research(hours: float) -> bool:
	research_done[studying.id] = research_done.get(studying.id, 0.0) + hours
	if research_done[studying.id] >= studying.research_hours:
		logged.emit("Découverte : %s ! Choisissez la suite (T)." % studying.display_name.to_lower())
		researched.append(studying.id)
		research_done.erase(studying.id)
		studying = null
		sounded.emit(&"discovery")
		return true
	return false


# --- Capsules de survie ---

## Ordonne ou annule le sauvetage.
func toggle_rescue() -> void:
	if pod == null:
		return
	pod.rescue_ordered = not pod.rescue_ordered
	if not pod.rescue_ordered:
		_dismiss_rescuers()


func _update_pod() -> void:
	if pod == null:
		if elapsed_hours() >= next_pod_hour:
			_drop_pod()
		return
	pod.oxygen -= _hours_per_tick
	if pod.oxygen <= 0.0:
		logged.emit("La capsule de %s ne répond plus." % pod.survivor.name)
		sounded.emit(&"death")
		_remove_pod()
	elif pod.rescue_ordered:
		_send_rescuer()


func _drop_pod() -> void:
	var cell := _find_wild_cell()
	if alive_count() >= planet.max_colonists or cell.x < 0:
		next_pod_hour += 12.0
		return
	pod = RescuePod.new()
	pod.cell = cell
	pod.oxygen = planet.pod_oxygen_hours
	pod.survivor = _make_survivor()
	logged.emit("Une capsule de survie est tombée !")
	sounded.emit(&"pod")


## Case libre et accessible, loin de l'épave ; (-1, -1) si aucune n'est trouvée.
func _find_wild_cell() -> Vector2i:
	for attempt in 60:
		var cell := Vector2i(_rng.randi_range(1, planet.map_size.x - 2), _rng.randi_range(1, planet.map_size.y - 2))
		var occupied := features.has(cell) or ruin_area().has_point(cell) or building_at(cell) != null or (pod and pod.cell == cell) \
				or colonists.any(func(c: Colonist) -> bool: return c.cell() == cell or cell in c.path)
		if not occupied \
				and cell.distance_to(wreck_cell + WRECK_SIZE / 2) >= WILD_MIN_DISTANCE \
				and not _grid.get_id_path(_wreck_surroundings()[0], cell).is_empty():
			return cell
	return Vector2i(-1, -1)


func _make_survivor() -> Colonist:
	var used := colonists.map(func(c: Colonist) -> String: return c.name)
	var names := planet.survivor_names.filter(func(n: String) -> bool: return n not in used)
	var survivor := Colonist.new()
	survivor.name = names[_rng.randi() % names.size()] if names else "Survivant %d" % colonists.size()
	survivor.give_character(_rng.randi() % Colonist.WORK_NAMES.size() as Colonist.Work,
			Colonist.TRAITS[_rng.randi() % Colonist.TRAITS.size()])
	survivor.satiety = 45.0
	survivor.energy = 55.0
	survivor.health = 65.0
	return survivor


## Détache le colon disponible le plus proche, même s'il travaille.
func _send_rescuer() -> void:
	var best: Colonist = null
	for c in colonists:
		if c.task == Colonist.Task.RESCUE:
			return
		if not c.alive or c.sulk_hours > 0 or c.task in [Colonist.Task.EAT, Colonist.Task.HAUL, Colonist.Task.SLEEP]:
			continue
		if best == null or c.position.distance_to(pod.cell) < best.position.distance_to(pod.cell):
			best = c
	if best:
		_go(best, Colonist.Task.RESCUE, [pod.cell])


func _rescue(c: Colonist) -> void:
	if pod == null:
		c.clear_task()
		return
	_strike(c, &"mine", 1.0)
	if c.work < RESCUE_HOURS:
		return
	var survivor := pod.survivor
	survivor.position = pod.cell
	survivor.previous_position = survivor.position
	colonists.append(survivor)
	stock[&"food"] += planet.pod_food
	logged.emit("%s rejoint la colonie, avec %d rations !" % [survivor.name, planet.pod_food])
	sounded.emit(&"built")
	_remove_pod()


func _remove_pod() -> void:
	pod = null
	next_pod_hour = elapsed_hours() + planet.pod_gap_hours * _rng.randf_range(0.8, 1.2)
	_dismiss_rescuers()


func _dismiss_rescuers() -> void:
	for c in colonists:
		if c.task == Colonist.Task.RESCUE:
			c.clear_task()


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
	return not finished and not is_storm() and repaired_count() == ship.size() \
			and ship.all(func(s: ShipSection) -> bool: return s.job == ShipSection.Job.NONE) \
			and stock[&"food"] >= departure_food()


func departure_food() -> int:
	return planet.departure_food_each * alive_count()


func settle_food() -> int:
	return planet.settle_food_base + planet.settle_food_each * alive_count()


func launch() -> bool:
	if not can_launch():
		return false
	stock[&"food"] -= departure_food()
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
	if beacon() != null:  # une balise en chantier : l'histoire n'est pas finie
		return false
	return is_ship_gone() and house_beds() >= alive_count() and stock[&"food"] >= settle_food()


func is_camp_heated() -> bool:
	return _is_repaired(&"power")


## À l'abri du froid ou du soleil : près de l'épave alimentée, d'un brasero ou d'une toile.
func _is_comfortable(point: Vector2) -> bool:
	if is_camp_heated() and point.distance_to(Vector2(wreck_cell) + Vector2(WRECK_SIZE) / 2.0) < CAMP_HEAT_RADIUS:
		return true
	return buildings.any(func(b: Building) -> bool:
		if b.data == null:
			return false
		var radius := b.data.shade_radius if planet.heat_per_hour > 0.0 and not is_night() else b.data.heat_radius
		return radius > 0.0 and b.center().distance_to(point) < radius)


## Santé que le froid ou le soleil fait perdre à ce colon, par heure.
func climate_harm(c: Colonist) -> float:
	if c.is_sheltered():
		return 0.0
	var harm := planet.heat_per_hour if is_hot() else planet.day_cold_per_hour
	if is_night() and c.is_sleeping() and not is_camp_heated():
		harm = maxf(harm, planet.cold_per_hour)
	return harm * _exposure(c) if harm > 0.0 and not _is_comfortable(c.position) else 0.0


## Sensibilité au climat et aux tempêtes, 1 = normale.
func _exposure(c: Colonist) -> float:
	return c.quirk.exposure * (1.0 - tech_total(&"exposure_cut"))


func _is_weakened(c: Colonist, threshold: float) -> bool:
	return planet.is_harsh() and c.satiety > 20.0 and c.health < threshold


func _is_repaired(id: StringName) -> bool:
	return ship.any(func(s: ShipSection) -> bool:
		return s.data.id == id and s.condition == ShipSection.Condition.REPAIRED)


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
	return _is_free(Rect2i(origin, data.size))


func _is_free(area: Rect2i) -> bool:
	if area.intersects(ruin_area()):
		return false
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if not in_bounds(cell) or features.has(cell) or building_at(cell) or (pod and pod.cell == cell):
				return false
	return true


## Vrai si le bâtiment est unique et déjà construit ou en chantier.
func is_already_built(data: BuildingData) -> bool:
	return data.unique and buildings.any(func(b: Building) -> bool: return data in [b.data, b.target])


func place(data: BuildingData, origin: Vector2i) -> bool:
	if (data.is_beacon and not has_all_fragments()) or missing_tech(data) or is_already_built(data) or not can_afford(data) or not is_area_free(data, origin):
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
	c.satiety = maxf(c.satiety - HUNGER_PER_HOUR * c.quirk.hunger * _hours_per_tick, 0.0)
	var health_rate := HEAL_PER_HOUR + tech_total(&"heal_bonus") if c.satiety > 20.0 else 0.0
	if c.is_sleeping():
		var rate := GROUND_SLEEP_PER_HOUR
		if c.building:
			rate = c.building.data.sleep_per_hour
			health_rate += c.building.data.heal_per_hour
		c.energy = minf(c.energy + rate * _hours_per_tick, 100.0)
	else:
		c.energy = maxf(c.energy - FATIGUE_PER_HOUR * c.quirk.fatigue * _hours_per_tick, 0.0)
	if c.is_sheltered() and c.satiety > 20.0:
		health_rate += planet.shelter_heal_per_hour
	var harm := climate_harm(c)
	if harm > 0.0:
		health_rate = -harm
	if is_storm() and not c.is_sheltered():
		health_rate = minf(health_rate, 0.0) - planet.storm_harm_per_hour * _exposure(c)
	if c.satiety <= 0.0:
		health_rate -= STARVATION_PER_HOUR
	c.health = clampf(c.health + health_rate * _hours_per_tick, 0.0, 100.0)
	if c.health <= 0.0:
		c.clear_task()
		c.alive = false
		logged.emit("%s n'a pas survécu." % c.name)
		sounded.emit(&"death")
		_grieve(c)


func _check_urgent_needs(c: Colonist) -> void:
	if c.task in [Colonist.Task.EAT, Colonist.Task.HAUL, Colonist.Task.RESCUE]:
		return
	var sleeping := c.task == Colonist.Task.SLEEP
	if stock[&"food"] > 0 and c.satiety < (10.0 if sleeping else HUNGRY):
		var table := _table()
		if table == null or not _go(c, Colonist.Task.EAT, _place_in(table, c)):
			_go(c, Colonist.Task.EAT, _wreck_surroundings())
	elif alert and not (sleeping and (c.building or c.in_ship)) and not c.is_researching() and _go_to_refuge(c):
		return
	elif not sleeping and _is_weakened(c, WEAK_HEALTH) and _go_to_refuge(c):
		return
	elif not sleeping and (c.energy < 20.0 or (is_night() and c.energy < 70.0)):
		_go_to_sleep(c)


func _go_to_sleep(c: Colonist) -> void:
	if not _go_to_refuge(c):
		c.clear_task()
		c.task = Colonist.Task.SLEEP


## Envoie le colon dans le meilleur lit libre, sinon dans la coque du vaisseau.
func _go_to_refuge(c: Colonist) -> bool:
	var best: Building = null
	for building in buildings:
		if building.data == null or _sleepers(building) >= building.data.beds:
			continue
		if best == null or building.data.sleep_per_hour > best.data.sleep_per_hour:
			best = building
	if best:
		var bed := best.cells()[_sleepers(best) % best.cells().size()]
		if _go(c, Colonist.Task.SLEEP, [bed]):
			c.building = best
			return true
	if _is_repaired(&"hull") and _go(c, Colonist.Task.SLEEP, _wreck_surroundings()):
		c.in_ship = true
		return true
	return _take_bed_of_stronger(c)


## Quand les lits manquent et que dormir dehors est dangereux, le plus solide laisse sa place.
func _take_bed_of_stronger(c: Colonist) -> bool:
	var strongest: Colonist = null
	for other in colonists:
		if other.task == Colonist.Task.SLEEP and other.building \
				and (strongest == null or _resilience(other) > _resilience(strongest)):
			strongest = other
	if strongest == null or _resilience(strongest) < _resilience(c) + BED_SWAP_MARGIN:
		return false
	var bed := strongest.building
	if not _go(c, Colonist.Task.SLEEP, _place_in(bed, c)):
		return false
	c.building = bed
	strongest.clear_task()
	logged.emit("%s laisse son lit à %s." % [strongest.name, c.name])
	return true


func _resilience(c: Colonist) -> float:
	return c.health / c.quirk.exposure


func _sleepers(building: Building) -> int:
	return colonists.filter(func(c: Colonist) -> bool:
		return c.task == Colonist.Task.SLEEP and c.building == building).size()


func _choose_task(c: Colonist) -> void:
	c.idle_ticks += 1
	if c.sulk_hours > 0:
		return
	if c.idle_ticks % 5 != 1:  # inutile de rechercher du travail à chaque pas
		return
	# Sans personne dont c'est la priorité, un chantier attendrait la fin de toutes les récoltes.
	var no_builder := not colonists.any(func(other: Colonist) -> bool:
		return other.alive and other.priorities[Colonist.Work.BUILDING] == Colonist.Priority.HIGH)
	if no_builder and c.priorities[Colonist.Work.BUILDING] == Colonist.Priority.NORMAL and _choose_construction(c):
		return
	# De même pour les fouilles, si personne n'a la mine en priorité.
	var no_miner := not colonists.any(func(other: Colonist) -> bool:
		return other.alive and other.priorities[Colonist.Work.MINING] == Colonist.Priority.HIGH)
	if no_miner and c.priorities[Colonist.Work.MINING] == Colonist.Priority.NORMAL and _choose_digging(c):
		return
	for level: int in [Colonist.Priority.HIGH, Colonist.Priority.NORMAL]:
		if c.priorities[Colonist.Work.BUILDING] == level \
				and (_choose_construction(c) or _choose_mending(c) or _choose_ship_work(c)):
			return
		if c.priorities[Colonist.Work.MINING] == level and _choose_digging(c):
			return
		if _choose_gathering(c, level):
			return
		if c.priorities[Colonist.Work.RESEARCH] == level and _choose_research(c):
			return


## Chacun sa case dans un bâtiment, pour ne pas s'empiler.
func _place_in(building: Building, c: Colonist) -> Array[Vector2i]:
	var cells := building.cells()
	return [cells[colonists.find(c) % cells.size()]]


func _choose_construction(c: Colonist) -> bool:
	for building in buildings:
		if building.target and _go(c, Colonist.Task.BUILD, _place_in(building, c)):
			c.building = building
			return true
	return false


func _choose_gathering(c: Colonist, level: int) -> bool:
	var foraging := c.priorities[Colonist.Work.FORAGING]
	# Quand les réserves baissent, la cueillette passe en priorité pour tous ceux qui l'acceptent.
	var food_first := stock[&"food"] < alive_count() * 3
	if food_first and foraging != Colonist.Priority.NEVER:
		foraging = Colonist.Priority.HIGH
	if foraging == level and _choose_harvest(c):
		return true
	var jobs: Array[Vector2i] = []
	var scores: Dictionary[Vector2i, float] = {}
	for cell in marked:
		if regrowing.has(cell) or _is_claimed(cell):
			continue
		var kind: Colonist.Work = GATHER_WORK[features[cell]]
		if (foraging if kind == Colonist.Work.FORAGING else c.priorities[kind]) != level:
			continue
		jobs.append(cell)
		scores[cell] = c.position.distance_to(cell)
		if food_first and features[cell] == Feature.BUSH:
			scores[cell] -= 1000.0
	jobs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return scores[a] < scores[b])
	for cell in jobs:
		if _go(c, Colonist.Task.GATHER, _surroundings(Rect2i(cell, Vector2i.ONE))):
			c.target_cell = cell
			return true
	return false


func _choose_harvest(c: Colonist) -> bool:
	for building in buildings:
		var taken := colonists.any(func(other: Colonist) -> bool:
			return other.task == Colonist.Task.HARVEST and other.building == building)
		if building.is_ripe() and not taken and _go(c, Colonist.Task.HARVEST, building.cells()):
			c.building = building
			return true
	return false


## Remet en état les bâtiments usés, un colon par bâtiment, une fois le calme revenu.
func _choose_mending(c: Colonist) -> bool:
	if is_storm() or stock[&"wood"] <= 0:
		return false
	for building in buildings:
		var taken := colonists.any(func(other: Colonist) -> bool:
			return other.task == Colonist.Task.MEND and other.building == building)
		if building.data and building.integrity < 100.0 and not taken \
				and _go(c, Colonist.Task.MEND, building.cells()):
			c.building = building
			return true
	return false


func _choose_ship_work(c: Colonist) -> bool:
	var crew := colonists.filter(func(other: Colonist) -> bool:
		return other.task == Colonist.Task.SHIP).size()
	if crew >= maxi(MIN_SHIP_CREW, alive_count() / 2):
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
		Colonist.Task.MEND: _mend(c)
		Colonist.Task.RESCUE: _rescue(c)
		Colonist.Task.HARVEST: _harvest(c)
		Colonist.Task.RESEARCH: _research(c)
		Colonist.Task.DIG: _dig(c)
		Colonist.Task.EAT: _eat(c)
		Colonist.Task.SLEEP:
			if not is_night() and c.energy >= 80.0 \
					and not (c.is_sheltered() and (alert or _is_weakened(c, RESTED_HEALTH))):
				c.clear_task()


## Unités rapportées par une récolte, hors métier.
func yield_of(feature: Feature) -> int:
	var bonus := 0 if feature == Feature.BUSH else roundi(tech_total(&"yield_bonus"))
	return YIELDS[feature][1] + bonus


func hold_capacity() -> int:
	return HOLD_CAPACITY + roundi(tech_total(&"hold_bonus"))


func _gather(c: Colonist) -> void:
	if not marked.has(c.target_cell):
		c.clear_task()
		return
	var feature := features[c.target_cell]
	_strike(c, GATHER_SOUNDS[feature], _work_speed(c, GATHER_WORK[feature]))
	if c.work < GATHER_HOURS:
		return
	c.carried_kind = YIELDS[feature][0]
	c.carried_amount = yield_of(feature)
	if feature == Feature.BUSH:
		if c.profession == Colonist.Work.FORAGING:
			c.carried_amount += FORAGER_BONUS
		regrowing[c.target_cell] = planet.bush_regrow_hours
	else:
		features.erase(c.target_cell)
		marked.erase(c.target_cell)
		_grid.set_point_solid(c.target_cell, false)
	_go(c, Colonist.Task.HAUL, _wreck_surroundings())


func _harvest(c: Colonist) -> void:
	var field := c.building
	if not field.is_ripe():  # la tempête a couché les plants
		c.clear_task()
		return
	_strike(c, &"pick", _work_speed(c, Colonist.Work.FORAGING))
	if c.work < HARVEST_HOURS:
		return
	c.carried_kind = &"food"
	c.carried_amount = field.data.harvest_food
	if c.profession == Colonist.Work.FORAGING:
		c.carried_amount += FORAGER_BONUS
	field.growth = 0.0
	_go(c, Colonist.Task.HAUL, _wreck_surroundings())


func _work_speed(c: Colonist, kind: Colonist.Work) -> float:
	var bonus := 0.0
	for building in buildings:
		if building.data:
			bonus = maxf(bonus, building.data.tool_bonus)
	return c.work_speed(kind) * (1.0 + bonus) * c.morale_speed()


## Avance le travail d'un pas, avec un son à chaque coup porté.
func _strike(c: Colonist, sound: StringName, speed: float) -> void:
	var strokes := floori(c.work / HOURS_PER_STROKE)
	c.work += _hours_per_tick * speed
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
	var speed := _work_speed(c, Colonist.Work.BUILDING)
	_strike(c, &"hammer", speed)
	building.work_done += _hours_per_tick * speed
	if building.work_done >= building.target.work_hours:
		building.data = building.target
		building.integrity = 100.0
		building.target = null
		building.work_done = 0.0
		logged.emit("%s : construction terminée." % building.data.display_name)
		c.clear_task()
		sounded.emit(&"built")
		if building.data.is_beacon:
			_finish(&"beacon")


func _mend(c: Colonist) -> void:
	if is_storm() or stock[&"wood"] <= 0:  # un autre a pu prendre le dernier bois
		c.clear_task()
		return
	var building := c.building
	var steps := floori(building.integrity / MEND_PER_WOOD)
	var speed := _work_speed(c, Colonist.Work.BUILDING)
	_strike(c, &"hammer", speed)
	building.integrity = minf(building.integrity + MEND_PER_HOUR * _hours_per_tick * speed, 100.0)
	if floori(building.integrity / MEND_PER_WOOD) > steps:
		stock[&"wood"] -= 1
	if building.integrity >= 100.0 or stock[&"wood"] <= 0:
		c.clear_task()


func _work_on_ship(c: Colonist) -> void:
	var section := ship[c.section]
	if section.job == ShipSection.Job.NONE:  # terminé par un autre colon, ou annulé
		c.clear_task()
		return
	var speed := _work_speed(c, Colonist.Work.BUILDING)
	_strike(c, &"hammer" if section.job == ShipSection.Job.REPAIR else &"mine", speed)
	section.work_done += _hours_per_tick * speed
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
	var table := _table()
	if stock[&"food"] > 0 and table and Rect2i(table.cell, table.size).has_point(c.cell()):
		c.remember("repas à table", table.data.meal_mood, 24)
	if stock[&"food"] > 0:
		sounded.emit(&"eat")
	var meal := MEAL + tech_total(&"meal_bonus")
	while stock[&"food"] > 0 and c.satiety <= 100.0 - meal:
		stock[&"food"] -= 1
		c.satiety += meal
	c.clear_task()


# --- Déplacements ---

func _walk(c: Colonist) -> void:
	var speed := WALK_SPEED * c.quirk.walk * (STORM_WALK_FACTOR if is_storm() else 1.0)
	c.position = c.position.move_toward(c.path[0], speed / TICKS_PER_SECOND)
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
		journey = journey,
		past_days = past_days,
		ending = ending,
		storm_start = storm_start,
		storm_end = storm_end,
		alert = alert,
		pod = pod.to_state() if pod else {},
		next_pod_hour = next_pod_hour,
		rng_state = _rng.state,
		social_rng_state = _social_rng.state,
		event_rng_state = _event_rng.state,
		event = event.id if event else &"",
		event_a = colonists.find(event_a),
		event_b = colonists.find(event_b),
		event_deadline = event_deadline,
		next_event_hour = next_event_hour,
		seen_events = seen_events.duplicate(),
		ruin_cell = ruin_cell,
		dig_ordered = dig_ordered,
		dig_done = dig_done,
		fragments = fragments.duplicate(),
		stock = stock.duplicate(),
		researched = researched.duplicate(),
		research_done = research_done.duplicate(),
		studying = studying.id if studying else &"",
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
	colony.journey = state.get("journey", 1)
	colony.past_days = state.get("past_days", 0)
	colony.ending = state.get("ending", &"")
	colony.finished = colony.ending != &""
	if state.has("storm_start"):
		colony.storm_start = state.storm_start
		colony.storm_end = state.storm_end
		colony.alert = state.alert
		colony._rng.state = state.rng_state
	else:  # sauvegarde d'avant les tempêtes : laisser le temps de se préparer
		colony._schedule_storm(colony.elapsed_hours() + colony.planet.storm_gap_hours / 2.0)
	colony._was_storm = colony.is_storm()
	colony._was_hot = colony.is_hot()
	if state.has("social_rng_state"):
		colony._social_rng.state = state.social_rng_state
	colony._was_forecast = colony.is_storm_forecast()
	colony.stock.assign(state.stock)
	colony.researched.assign(state.get("researched", []))
	colony.research_done.assign(state.get("research_done", {}))
	for tech in TECHS:
		if tech.id == state.get("studying", &""):
			colony.studying = tech
	colony.features.assign(state.features)
	colony.marked.assign(state.marked)
	colony.regrowing.assign(state.regrowing)
	colony._refresh_grid()
	var ship_states: Array = state.get("ship", [])  # absent des sauvegardes plus anciennes
	for i in ship_states.size():
		colony.ship[i].restore(ship_states[i])
	for building_state: Dictionary in state.buildings:
		colony.buildings.append(Building.from_state(building_state, find_building_data))
	colony.fragments.assign(state.get("fragments", []))
	colony.dig_ordered = state.get("dig_ordered", false)
	colony.dig_done = state.get("dig_done", 0.0)
	colony.ruin_cell = Vector2i(-1, -1)
	if state.has("ruin_cell"):
		colony.ruin_cell = state.ruin_cell
	else:  # sauvegarde d'avant la balise
		colony._place_ruin(colony.ticks)
	colony.colonists.clear()
	for colonist_state: Dictionary in state.colonists:
		colony.colonists.append(Colonist.from_state(colonist_state, colony.buildings))
	colony._restore_event(state)
	if state.has("next_pod_hour"):
		colony.next_pod_hour = state.next_pod_hour
		if state.pod:
			colony.pod = RescuePod.from_state(state.pod)
	else:  # sauvegarde d'avant les métiers et les capsules
		colony.next_pod_hour = colony.elapsed_hours() + colony.planet.pod_gap_hours / 2.0
		colony._give_characters()
	return colony


func _restore_event(state: Dictionary) -> void:
	if not state.has("next_event_hour"):  # sauvegarde d'avant les événements
		next_event_hour = elapsed_hours() + EVENT_GAP_HOURS / 2.0
		return
	next_event_hour = state.next_event_hour
	event_deadline = state.event_deadline
	_event_rng.state = state.event_rng_state
	seen_events.assign(state.seen_events)
	for candidate in EVENTS:
		if candidate.id == state.event:
			event = candidate
	event_a = colonists[state.event_a] if state.event_a >= 0 else null
	event_b = colonists[state.event_b] if state.event_b >= 0 else null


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
	_give_characters()


## Répartit des métiers et des traits tous différents, tant qu'il y en a assez.
func _give_characters() -> void:
	var works := _shuffled(range(Colonist.STARTING_WORKS))
	var quirks := _shuffled(range(Colonist.TRAITS.size()))
	for i in colonists.size():
		colonists[i].give_character(works[i % works.size()], Colonist.TRAITS[quirks[i % quirks.size()]])


## [method Array.shuffle] n'utilise pas la graine de la partie.
func _shuffled(values: Array) -> Array:
	for i in range(values.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swapped: Variant = values[i]
		values[i] = values[j]
		values[j] = swapped
	return values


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
