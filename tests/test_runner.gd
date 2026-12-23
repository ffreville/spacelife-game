# godot --headless --path . --script res://tests/test_runner.gd
extends SceneTree

const PLANET := preload("res://data/planets/crash_site.tres")
const SHELTER := preload("res://data/buildings/shelter.tres")
const FIELD := preload("res://data/buildings/field.tres")
const WORKSHOP := preload("res://data/buildings/workshop.tres")
const ROD := preload("res://data/buildings/lightning_rod.tres")
const TEST_SAVE := "user://test_colony.save"
const BRAZIER := preload("res://data/buildings/brazier.tres")
const FROST := preload("res://data/planets/frost.tres")
const SEEDS := [1, 2, 3, 42, 1234]

var passed := 0
var failed := 0


func _initialize() -> void:
	for t: String in ["test_generation", "test_gather", "test_build_and_upgrade",
			"test_cancel_refunds", "test_placement_rules", "test_bush_regrows",
			"test_save_round_trip", "test_bad_saves_ignored", "test_ship_salvage_and_rebuild",
			"test_power_heats_camp", "test_storm_hurts_only_outside", "test_storm_wear_and_mending",
			"test_hull_is_refuge_and_storm_grounds_ship", "test_characters", "test_priorities", "test_pod_rescue",
			"test_pod_expires", "test_trees_grow_back", "test_field", "test_workshop",
			"test_lightning_rod", "test_old_state_loads", "test_passive_colony_dies",
			"test_travel", "test_cold_days",
			"test_departure", "test_settlement", "test_frost"]:
		if call(t) != true:
			failed += 1
			push_error("FAIL %s: did not finish" % t)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL " + label)


func run_hours(colony: Colony, hours: float) -> void:
	var end := colony.elapsed_hours() + hours
	while colony.elapsed_hours() < end and not colony.finished:
		colony.tick()


func mark_nearest(colony: Colony, feature: Colony.Feature, count: int) -> void:
	var cells := colony.features.keys().filter(func(c: Vector2i) -> bool:
		return colony.features[c] == feature)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(colony.wreck_cell) < b.distance_squared_to(colony.wreck_cell))
	for cell: Vector2i in cells.slice(0, count):
		colony.mark(cell)


func find_site(colony: Colony, data: BuildingData = SHELTER) -> Vector2i:
	for y in colony.planet.map_size.y:
		for x in colony.planet.map_size.x:
			var cell := Vector2i(x, y)
			if cell.distance_to(colony.wreck_cell) < 7 and colony.is_area_free(data, cell):
				return cell
	return Vector2i(-1, -1)


func test_generation() -> bool:
	var colony := Colony.new(PLANET, 1)
	var expected := PLANET.trees + PLANET.rocks + PLANET.bushes + 12
	check(colony.features.size() == expected, "all features placed")
	check(colony.alive_count() == 3, "three colonists")
	check(Colony.new(PLANET, 1).features == colony.features, "same seed, same map")
	return true


func test_gather() -> bool:
	var colony := Colony.new(PLANET, 1)
	mark_nearest(colony, Colony.Feature.TREE, 3)
	check(colony.marked.size() == 3, "trees marked")
	run_hours(colony, 12)
	check(colony.stock[&"wood"] == 9, "3 trees give 9 wood")
	check(colony.marked.is_empty(), "marks cleared")
	return true


func test_build_and_upgrade() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"wood"] = 25
	colony.stock[&"metal"] = 10
	check(colony.place(SHELTER, find_site(colony)), "shelter placed")
	check(colony.stock[&"wood"] == 15, "shelter paid")
	run_hours(colony, 6)
	var building := colony.buildings[0]
	check(building.data == SHELTER, "shelter built")
	check(colony.upgrade(building), "upgrade started")
	check(building.data == SHELTER, "shelter usable during upgrade")
	run_hours(colony, 8)
	check(building.data == SHELTER.upgrade_to, "house built")
	run_hours(colony, 6)  # 2 h du matin
	check(colony.colonists.all(func(c: Colonist) -> bool: return c.is_sheltered()), "all sleep inside")
	return true


func test_cancel_refunds() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"wood"] = 10
	var site := find_site(colony)
	colony.place(SHELTER, site)
	run_hours(colony, 1)
	colony.cancel(site)
	check(colony.stock[&"wood"] == 10, "refunded")
	check(colony.buildings.is_empty(), "site removed")
	run_hours(colony, 1)
	return true


func test_placement_rules() -> bool:
	var colony := Colony.new(PLANET, 1)
	var site := find_site(colony)
	check(not colony.place(SHELTER, site), "refused without wood")
	colony.stock[&"wood"] = 100
	check(not colony.place(SHELTER, colony.wreck_cell), "refused on wreck")
	check(not colony.place(SHELTER, PLANET.map_size - Vector2i.ONE), "refused out of bounds")
	check(colony.place(SHELTER, site) and not colony.place(SHELTER, site), "refused on building")
	check(colony.stock[&"wood"] == 90, "refusals cost nothing")
	return true


func test_bush_regrows() -> bool:
	var colony := Colony.new(PLANET, 1)
	mark_nearest(colony, Colony.Feature.BUSH, 1)
	run_hours(colony, 10)
	check(colony.regrowing.size() == 1, "bush picked")
	check(colony.marked.size() == 1, "bush stays marked")
	return true


## Une partie rechargée doit se dérouler exactement comme l'originale.
func test_save_round_trip() -> bool:
	for hours: float in [3.0, 9.0, 20.0, 34.0, 48.0, 60.0]:
		var colony := Colony.new(PLANET, 5)
		colony.stock[&"wood"] = 10
		colony.place(SHELTER, find_site(colony))
		colony.salvage(2)
		mark_nearest(colony, Colony.Feature.BUSH, 8)
		mark_nearest(colony, Colony.Feature.TREE, 10)
		run_hours(colony, hours)
		check(SaveGame.write(colony, TEST_SAVE) == OK, "save written at %d h" % hours)
		var copy := SaveGame.read(TEST_SAVE)
		check(copy != null and copy.to_state() == colony.to_state(), "same state at %d h" % hours)
		run_hours(colony, 100)  # assez pour tirer au sort la tempête suivante
		run_hours(copy, 100)
		check(copy.to_state() == colony.to_state(), "same future from %d h" % hours)
	SaveGame.erase(TEST_SAVE)
	check(SaveGame.read(TEST_SAVE) == null, "erased")
	return true


func test_bad_saves_ignored() -> bool:
	for content: String in ["", "x", "n'importe quoi, mais assez long pour un en-tête"]:
		var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
		file.store_string(content)
		file.close()
		check(SaveGame.read(TEST_SAVE) == null, "bad save ignored")
	SaveGame.erase(TEST_SAVE)
	return true


func test_ship_salvage_and_rebuild() -> bool:
	var colony := Colony.new(PLANET, 1)
	var hull := colony.ship[0]
	check(not colony.can_repair(0), "repair refused without resources")
	check(colony.salvage(0) and not colony.salvage(0), "salvage starts once")
	run_hours(colony, 6)
	check(hull.condition == ShipSection.Condition.SALVAGED, "hull salvaged")
	check(colony.stock[&"metal"] == PLANET.start_metal + hull.data.salvage_metal, "metal recovered")
	check(hull.repair_metal() > hull.data.repair_metal + hull.data.salvage_metal, "rebuilding costs more")
	colony.stock[&"wood"] = 100
	colony.stock[&"metal"] = 100
	colony.repair(0)
	colony.cancel_ship_job(0)
	check(colony.stock[&"wood"] == 100 and colony.stock[&"metal"] == 100, "repair refunded")
	colony.salvage(1)
	check(colony.is_last_salvage(2), "last salvage detected")
	colony.salvage(2)
	run_hours(colony, 10)
	check(colony.is_ship_gone() and not colony.can_repair(0), "ship gone for good")
	return true


func test_power_heats_camp() -> bool:
	for heated: bool in [false, true]:
		var colony := Colony.new(PLANET, 1)
		if heated:
			colony.ship[1].condition = ShipSection.Condition.REPAIRED
		run_hours(colony, 23)
		var hurt := colony.colonists.any(func(c: Colonist) -> bool: return c.health < 95.0)
		check(hurt != heated, "cold hurts only without power (heated: %s)" % heated)
	return true


func test_storm_hurts_only_outside() -> bool:
	var health: Dictionary[bool, float] = {}
	for alert: bool in [false, true]:
		var colony := storm_colony(SHELTER.upgrade_to)
		colony.alert = alert
		mark_nearest(colony, Colony.Feature.TREE, 30)
		run_hours(colony, 7)
		check(colony.is_storm(), "storm still on")
		health[alert] = colony.colonists[0].health
		check(colony.colonists.all(func(c: Colonist) -> bool: return c.is_sheltered()) == alert, "alert shelters")
	check(health[false] < 95.0 and health[true] > 98.0, "only outside hurts: %s" % health)
	return true


func test_storm_wear_and_mending() -> bool:
	var colony := storm_colony(SHELTER)
	check(colony.missing_refuges() == 1, "shelter has two beds for three")
	colony.alert = true
	run_hours(colony, 12)
	check(not colony.is_storm() and not colony.alert, "storm over, alert lifted")
	check(colony.buildings.size() == 1, "one storm does not destroy a new shelter")
	run_hours(colony, 20)
	check(colony.buildings[0].integrity == 100.0, "mended")
	check(colony.stock[&"wood"] < 50, "mending costs wood")
	check(colony.storm_start > colony.elapsed_hours(), "next storm scheduled")

	colony = storm_colony(SHELTER)
	colony.buildings[0].integrity = 20.0
	colony.alert = true
	run_hours(colony, 6)
	check(colony.buildings.is_empty(), "worn shelter collapses")
	check(colony.colonists.all(func(c: Colonist) -> bool: return c.building == null), "nobody left inside")
	return true


func test_hull_is_refuge_and_storm_grounds_ship() -> bool:
	var colony := storm_colony(null)
	for section in colony.ship:
		section.condition = ShipSection.Condition.REPAIRED
	colony.stock[&"food"] = 50
	colony.alert = true
	check(colony.missing_refuges() == 0, "hull has room for all")
	run_hours(colony, 3)
	check(colony.colonists.all(func(c: Colonist) -> bool: return c.in_ship and c.is_sheltered()), "all in ship")
	check(not colony.launch(), "no launch in a storm")
	run_hours(colony, 10)
	colony.stock[&"food"] = 50
	check(colony.launch(), "launch after the storm")
	return true


## Colonie avec 50 bois et un bâtiment terminé, au tout début d'une tempête (jour 1, matin).
func storm_colony(data: BuildingData) -> Colony:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"wood"] = 50
	if data:
		add_building(colony, data)
	colony.storm_start = 0.5
	colony.storm_end = 9.5
	return colony


func test_characters() -> bool:
	var colony := Colony.new(PLANET, 3)
	var works := {}
	var quirks := {}
	for c in colony.colonists:
		works[c.profession] = true
		quirks[c.quirk.id] = true
		check(c.priorities[c.profession] == Colonist.Priority.HIGH, "own job first")
		check(c.work_speed(c.profession) > c.work_speed((c.profession + 1) % 4), "faster at own job")
	check(works.size() == 3 and quirks.size() == 3, "all different")
	return true


func test_priorities() -> bool:
	var colony := Colony.new(PLANET, 1)
	mark_nearest(colony, Colony.Feature.TREE, 5)
	mark_nearest(colony, Colony.Feature.ROCK, 5)
	for c in colony.colonists:
		c.priorities.fill(Colonist.Priority.NEVER)
	run_hours(colony, 3)
	check(colony.marked.size() == 10, "nobody works when everything is off")
	for c in colony.colonists:
		c.priorities[Colonist.Work.MINING] = Colonist.Priority.NORMAL
	run_hours(colony, 10)
	check(colony.stock[&"metal"] > PLANET.start_metal and colony.stock[&"wood"] == 0, "only mining")
	return true


func test_pod_rescue() -> bool:
	for map_seed: int in SEEDS:
		var colony := pod_colony(map_seed)
		check(colony.pod != null and not colony.is_area_free(SHELTER, colony.pod.cell), "pod landed")
		var food_before := colony.departure_food()
		colony.toggle_rescue()
		run_hours(colony, 14)
		check(colony.pod == null and colony.alive_count() == 4, "rescued, seed %d" % map_seed)
		check(colony.departure_food() > food_before, "more people need more food")
	return true


func test_trees_grow_back() -> bool:
	var colony := Colony.new(PLANET, 1)
	mark_nearest(colony, Colony.Feature.TREE, 6)
	run_hours(colony, 23)
	var before := colony.features.values().count(Colony.Feature.TREE)
	run_hours(colony, 2)
	check(before == PLANET.trees - 6, "six trees cut")
	check(colony.features.values().count(Colony.Feature.TREE) == before + PLANET.trees_per_day, "trees grow at dawn")
	return true


func test_field() -> bool:
	var colony := Colony.new(PLANET, 1)
	var field := add_building(colony, FIELD)
	colony.storm_start = 500.0
	colony.storm_end = 510.0
	run_hours(colony, 29)
	check(not field.is_ripe(), "not ripe yet")
	var food := colony.stock[&"food"]
	run_hours(colony, 9)
	check(field.growth < 10.0 and colony.stock[&"food"] > food - 6, "harvested and stored")
	field.growth = 20.0
	colony.storm_start = colony.elapsed_hours()
	colony.storm_end = colony.storm_start + 5.0
	run_hours(colony, 5)
	check(field.growth < 11.0, "storm sets crops back")
	return true


func test_workshop() -> bool:
	var hours: Array[float] = []
	for tools: bool in [false, true]:
		var colony := Colony.new(PLANET, 1)
		colony.stock[&"wood"] = 100
		colony.stock[&"metal"] = 100
		if tools:
			add_building(colony, WORKSHOP)
			check(not colony.place(WORKSHOP, find_site(colony, WORKSHOP)), "only one workshop")
		colony.repair(2)
		while colony.ship[2].job != ShipSection.Job.NONE and not colony.finished:
			colony.tick()
		hours.append(colony.elapsed_hours())
	check(hours[1] < hours[0] * 0.9, "tools speed work up: %s" % [hours])
	return true


func test_lightning_rod() -> bool:
	var integrity: Array[float] = []
	for protected: bool in [false, true]:
		var colony := storm_colony(SHELTER)
		if protected:
			add_building(colony, ROD)
		run_hours(colony, 9)
		integrity.append(colony.buildings[0].integrity)
	check(integrity[1] > integrity[0] + 20.0, "rod protects: %s" % [integrity])
	return true


func add_building(colony: Colony, data: BuildingData) -> Building:
	var building := Building.new()
	building.cell = find_site(colony, data)
	building.size = data.size
	building.data = data
	colony.buildings.append(building)
	return building


func test_pod_expires() -> bool:
	var colony := pod_colony(1)
	run_hours(colony, PLANET.pod_oxygen_hours + 1)
	check(colony.pod == null and colony.colonists.size() == 3, "ignored pod is lost")
	check(colony.next_pod_hour > colony.elapsed_hours(), "another pod will come")
	return true


## Colonie juste après la chute d'une capsule, le premier matin.
func pod_colony(map_seed: int) -> Colony:
	var colony := Colony.new(PLANET, map_seed)
	colony.stock[&"food"] = 50
	colony.next_pod_hour = 0.5
	run_hours(colony, 1)
	return colony


## Les sauvegardes d'avant le vaisseau et les tempêtes restent lisibles.
func test_old_state_loads() -> bool:
	var state := Colony.new(PLANET, 1).to_state()
	for key: String in ["ship", "storm_start", "storm_end", "alert", "rng_state", "pod", "next_pod_hour",
			"journey", "past_days", "ending"]:
		state.erase(key)
	for colonist: Dictionary in state.colonists:
		colonist.erase(&"section")
		for key: Variant in [&"in_ship", &"profession", "quirk", "priorities"]:
			colonist.erase(key)
	var colony := Colony.from_state(state)
	check(colony.colonists[0].profession != colony.colonists[1].profession, "characters given")
	check(colony.storm_start > colony.planet.storm_warning_hours, "storm not immediate")
	check(colony.ship.size() == 3 and colony.repaired_count() == 0, "default ship")
	run_hours(colony, 5)
	return true


func test_travel() -> bool:
	var colony := Colony.new(PLANET, 1)
	for section in colony.ship:
		section.condition = ShipSection.Condition.REPAIRED
	colony.stock = {&"wood": 80, &"metal": 4, &"food": 50}
	run_hours(colony, 30)
	colony.colonists[2].alive = false
	var food := colony.stock[&"food"]
	check(colony.launch(), "launched")
	check(colony.stock[&"food"] == food - 14, "voyage eats food")
	check(SaveGame.write(colony, TEST_SAVE) == OK, "saved in flight")
	colony = SaveGame.read(TEST_SAVE)
	SaveGame.erase(TEST_SAVE)
	check(colony.finished and colony.ending == &"departure", "still in flight once reloaded")
	var cargo := Colony.default_cargo(colony.stock)
	check(cargo[&"wood"] + cargo[&"metal"] + cargo[&"food"] == Colony.HOLD_CAPACITY, "hold is full")
	check(cargo[&"food"] >= 30 and cargo[&"metal"] == 4, "cargo makes sense: %s" % cargo)
	var next := colony.travel_to(FROST, cargo, 7)
	check(next.alive_count() == 2 and next.colonists.size() == 2, "only the living travel")
	check(next.colonists[0].quirk == colony.colonists[0].quirk, "same people")
	check(next.stock == cargo and next.journey == 2 and next.past_days == 2, "cargo and journey kept")
	check(next.repaired_count() == 1 and next.missing_refuges() == 0, "hull survived the landing")
	run_hours(next, 5)
	var copy := Colony.from_state(next.to_state())
	run_hours(next, 60)
	run_hours(copy, 60)
	check(copy.to_state() == next.to_state(), "same future on Givre")
	return true


func test_cold_days() -> bool:
	var health: Array[float] = []
	for heated: bool in [false, true]:
		var colony := Colony.new(FROST, 1)
		var field := add_building(colony, FIELD)
		if heated:
			add_building(colony, BRAZIER).cell = field.cell + Vector2i(1, 2)
		var c := colony.colonists[0]
		c.position = field.cell
		run_hours(colony, 8)
		health.append(c.health)
		check(absf(field.growth - (8.0 if heated else 4.0)) < 0.2,
				"heat helps crops: %s" % field.growth)
	check(health[0] < 98.0 and health[1] > 99.0, "cold hurts by day, not near heat: %s" % [health])
	var colony := Colony.new(FROST, 1)
	colony.ship[0].condition = ShipSection.Condition.REPAIRED
	colony.colonists[0].health = 40.0
	run_hours(colony, 3)
	check(colony.colonists[0].in_ship and colony.colonists[0].health > 40.0, "goes in to warm up")
	return true


## Deuxième étape : l'équipage de Verdane arrive sur Givre avec un chargement ordinaire.
func test_frost() -> bool:
	for map_seed: int in SEEDS:
		var passive := arrival(map_seed)
		run_hours(passive, 24 * 20)
		check(passive.ending == &"lost", "passive loses on Givre, seed %d" % map_seed)
		for goal: StringName in [&"departure", &"settled"]:
			play(arrival(map_seed), "Givre, %s, graine %d" % [goal, map_seed], goal, true)
	return true


func arrival(map_seed: int) -> Colony:
	var colony := Colony.new(PLANET, map_seed)
	return colony.travel_to(FROST, {&"food": 30, &"wood": 20, &"metal": 10}, map_seed)


func test_passive_colony_dies() -> bool:
	for map_seed: int in SEEDS:
		var colony := Colony.new(PLANET, map_seed)
		run_hours(colony, 300)
		check(colony.ending == &"lost", "passive loses, seed %d" % map_seed)
	return true


func test_departure() -> bool:
	for rescue: bool in [false, true]:
		play_through("départ", &"departure", rescue)
	return true


func test_settlement() -> bool:
	for rescue: bool in [false, true]:
		play_through("colonie", &"settled", rescue)
	return true


func play_through(label: String, goal: StringName, rescue: bool) -> void:
	for map_seed: int in SEEDS:
		play(Colony.new(PLANET, map_seed),
				"%s%s, graine %d" % [label, " avec sauvetages" if rescue else "", map_seed], goal, rescue)


## Joueur simple : il récolte, loge tout le monde, s'abrite des tempêtes et vise [param goal].
func play(colony: Colony, name: String, goal: StringName, rescue: bool) -> void:
	var frozen := colony.planet.day_cold_per_hour > 0.0
	mark_nearest(colony, Colony.Feature.BUSH, 14)
	mark_nearest(colony, Colony.Feature.TREE, 40)
	mark_nearest(colony, Colony.Feature.ROCK, 24)
	while not colony.finished and colony.day() < 40:
		run_hours(colony, 1)
		colony.alert = colony.is_storm()
		if colony.stock[&"wood"] < 25:
			mark_nearest(colony, Colony.Feature.TREE, 10)
		if rescue and colony.pod and not colony.pod.rescue_ordered:
			colony.toggle_rescue()
		var idle := colony.buildings.all(func(b: Building) -> bool: return b.target == null)
		if idle and (colony.missing_beds() if frozen else colony.missing_refuges()) > 0:
			colony.place(SHELTER, find_site(colony))
		if frozen and idle:
			for data: BuildingData in [BRAZIER, FIELD]:
				var count := colony.buildings.filter(func(b: Building) -> bool:
					return data in [b.data, b.target]).size()
				if count < 2:
					colony.place(data, find_site(colony, data))
		for building in colony.buildings:
			if goal == &"settled" or colony.house_beds() == 0:
				colony.upgrade(building)
		if goal == &"settled":
			for i in colony.ship.size():
				# Sur Givre, la coque est le seul refuge tant que tout le monde n'a pas de lit.
				if not frozen or colony.missing_beds() == 0:
					colony.salvage(i)
			if idle and colony.house_beds() > 0:
				for data: BuildingData in [WORKSHOP, FIELD, ROD]:
					var count := colony.buildings.filter(func(b: Building) -> bool:
						return data in [b.data, b.target]).size()
					if count < (3 if data == FIELD else 1):
						colony.place(data, find_site(colony, data))
		elif colony.house_beds() > 0 or frozen:
			for i in colony.ship.size():
				colony.repair(i)
			colony.launch()
	print("  %s : fin jour %d, %d en vie, stock %s" % [name, colony.day(), colony.alive_count(), colony.stock])
	check(colony.ending == goal and colony.alive_count() == colony.colonists.size(), name)
