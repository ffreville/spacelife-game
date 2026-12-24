# godot --headless --path . --script res://tests/test_runner.gd
# Ajouter « -- test_a test_b » pour ne lancer que ces tests.
extends SceneTree

const PLANET := preload("res://data/planets/crash_site.tres")
const SHELTER := preload("res://data/buildings/shelter.tres")
const FIELD := preload("res://data/buildings/field.tres")
const WORKSHOP := preload("res://data/buildings/workshop.tres")
const ROD := preload("res://data/buildings/lightning_rod.tres")
const TEST_SAVE := "user://test_colony.save"
const BRAZIER := preload("res://data/buildings/brazier.tres")
const CANOPY := preload("res://data/buildings/canopy.tres")
const TABLE := preload("res://data/buildings/table.tres")
const DESERT := preload("res://data/planets/desert.tres")
const LAB := preload("res://data/buildings/lab.tres")
const GREENHOUSE := preload("res://data/buildings/greenhouse.tres")
const BEACON := preload("res://data/buildings/beacon.tres")
const FROST := preload("res://data/planets/frost.tres")
const SEEDS := [1, 2, 3, 42, 1234]

var passed := 0
var failed := 0


func _initialize() -> void:
	for t: String in ["test_generation", "test_gather", "test_build_and_upgrade",
			"test_cancel_refunds", "test_placement_rules", "test_bush_regrows",
			"test_save_round_trip", "test_bad_saves_ignored", "test_ship_salvage_and_rebuild",
			"test_power_heats_camp", "test_storm_hurts_only_outside", "test_storm_wear_and_mending",
			"test_hull_is_refuge_and_storm_grounds_ship", "test_characters", "test_priorities", "test_no_builder", "test_pod_rescue",
			"test_pod_expires", "test_trees_grow_back", "test_field", "test_workshop",
			"test_lightning_rod", "test_old_state_loads", "test_passive_colony_dies",
			"test_travel", "test_cold_days",
			"test_departure", "test_settlement", "test_frost",
			"test_moods", "test_relations", "test_breakdown", "test_table", "test_hot_days", "test_desert",
			"test_research", "test_tech_effects", "test_greenhouse", "test_lab_is_refuge", "test_frail_gets_bed",
			"test_event_data", "test_event_flow", "test_event_outcomes",
			"test_ruin", "test_beacon", "test_grand_journey"]:
		if OS.get_cmdline_user_args() and t not in OS.get_cmdline_user_args():
			continue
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

	colony = Colony.new(PLANET, 1)
	colony.stock[&"wood"] = 1
	for i in 3:
		add_building(colony, SHELTER).integrity = 45.0
	run_hours(colony, 8)
	check(colony.stock[&"wood"] == 0, "wood never goes below zero: %d" % colony.stock[&"wood"])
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


func test_no_builder() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"wood"] = 10
	mark_nearest(colony, Colony.Feature.TREE, 60)
	for c in colony.colonists:
		c.give_character(Colonist.Work.WOOD, c.quirk)
	colony.place(SHELTER, find_site(colony))
	run_hours(colony, 8)
	check(colony.buildings[0].data == SHELTER, "shelter built even without a builder")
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
			"journey", "past_days", "ending", "social_rng_state",
			"researched", "research_done", "studying", "next_event_hour", "event", "event_rng_state",
			"ruin_cell", "dig_ordered", "dig_done", "fragments"]:
		state.erase(key)
	for colonist: Dictionary in state.colonists:
		colonist.erase(&"section")
		for key: Variant in [&"in_ship", &"profession", "quirk", "priorities",
				&"morale", &"sulk_hours", &"talk_wait", "memories", "relations"]:
			colonist.erase(key)
	var colony := Colony.from_state(state)
	check(colony.colonists[0].priorities.size() == Colonist.WORK_NAMES.size(), "every work has a priority")
	check(colony.colonists[0].profession != colony.colonists[1].profession, "characters given")
	check(colony.storm_start > colony.planet.storm_warning_hours, "storm not immediate")
	check(colony.ship.size() == 3 and colony.repaired_count() == 0, "default ship")
	check(colony.can_dig(), "old games get a ruin")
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


func test_desert() -> bool:
	for map_seed: int in SEEDS:
		var passive := arrival(map_seed, DESERT)
		run_hours(passive, 24 * 20)
		check(passive.ending == &"lost", "passive loses on Ocre, seed %d" % map_seed)
		for goal: StringName in [&"departure", &"settled"]:
			play(arrival(map_seed, DESERT), "Ocre, %s, graine %d" % [goal, map_seed], goal, true)
	return true


func test_hot_days() -> bool:
	var health: Array[float] = []
	for shaded: bool in [false, true]:
		var colony := Colony.new(DESERT, 1)
		if shaded:
			add_building(colony, CANOPY).cell = colony.colonists[0].cell()
		run_hours(colony, 4.5)
		check(not colony.is_hot() and colony.colonists[0].health > 99.0, "morning is safe")
		run_hours(colony, 6)
		colony.alert = true
		health.append(colony.colonists[0].health)
		run_hours(colony, 1)
		check(not colony.is_hot() and not colony.alert, "heat over, alert lifted")
	check(health[0] < 96.0 and health[1] > 99.0, "sun hurts, not in the shade: %s" % [health])
	return true


func test_moods() -> bool:
	var morale: Array[float] = []
	for data: BuildingData in [null, SHELTER.upgrade_to]:
		var colony := Colony.new(PLANET, 1)
		colony.stock[&"food"] = 100
		if data:
			add_building(colony, data)
		run_hours(colony, 32)
		check(colony.colonists[0].memories.has("nuit en maison" if data else "nuit dehors"), "night remembered")
		morale.append(colony.colonists[0].morale)
	check(morale[1] > morale[0] + 10.0, "houses cheer up: %s" % [morale])
	var c := Colonist.new()
	c.morale = 80.0
	var happy := c.morale_speed()
	c.morale = 20.0
	check(happy > 1.0 and c.morale_speed() < 1.0, "morale changes work speed")
	return true


func test_relations() -> bool:
	var friends := 0
	var rivals := 0
	for map_seed in 12:
		var colony := Colony.new(PLANET, map_seed)
		colony.stock[&"food"] = 500
		add_building(colony, SHELTER.upgrade_to)
		run_hours(colony, 24 * 8)
		for c in colony.colonists:
			friends += c.friends().size()
			rivals += c.rivals().size()
			for other in colony.colonists:
				if other != c:
					check(c.relations.get(other.name, 0.0) == other.relations.get(c.name, 0.0), "mutual")
	print("  après 8 jours, 12 colonies de 3 : %d amitiés, %d rivalités (36 paires)" % [friends / 2, rivals / 2])
	check(friends > rivals and rivals > 0, "both happen")

	var colony := Colony.new(PLANET, 1)
	var a := colony.colonists[0]
	var b := colony.colonists[1]
	a.relations[b.name] = 60.0
	b.relations[a.name] = 60.0
	b.health = 0.01
	b.satiety = 0.0
	colony.tick()
	check(not b.alive and a.memories["deuil de " + b.name][0] == -30, "losing a friend hurts most")
	check(colony.colonists[2].memories["deuil de " + b.name][0] == -15, "others grieve too")
	return true


func test_breakdown() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"food"] = 100
	mark_nearest(colony, Colony.Feature.TREE, 40)
	var c := colony.colonists[0]
	c.remember("test", -60, 60)
	c.morale = 0.0
	var hours := 0
	while c.sulk_hours == 0 and hours < 40:
		run_hours(colony, 1)
		hours += 1
	check(c.sulk_hours > 0, "breaks down after %d h" % hours)
	run_hours(colony, 2)
	check(c.task in [Colonist.Task.IDLE, Colonist.Task.EAT, Colonist.Task.SLEEP], "does not work")
	run_hours(colony, 6)
	check(c.sulk_hours == 0 and c.memories.has("a vidé son sac"), "gets over it")
	return true


func test_table() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"food"] = 100
	add_building(colony, TABLE)
	check(not colony.place(TABLE, find_site(colony, TABLE)), "only one table")
	run_hours(colony, 27)
	check(colony.colonists.all(func(c: Colonist) -> bool: return c.memories.has("repas à table")), "all eat at the table")
	return true


func tech(id: StringName) -> TechData:
	return Colony.TECHS.filter(func(t: TechData) -> bool: return t.id == id)[0]


func test_research() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"food"] = 100
	check(not colony.study(tech(&"clothing")), "medicine comes first")
	check(colony.study(tech(&"medicine")), "study without a lab can be planned")
	run_hours(colony, 3)
	check(colony.researchers().is_empty(), "no research without a lab")
	add_building(colony, LAB)
	run_hours(colony, 3)
	check(colony.researchers().size() == 2, "idle people study, two at most")
	var team := colony.researchers()
	check(team.size() == 2 and team[0].target_cell != team[1].target_cell, "one desk each")
	mark_nearest(colony, Colony.Feature.TREE, 12)
	run_hours(colony, 1.2)
	check(colony.researchers().is_empty(), "other work goes first")
	colony.colonists[0].priorities[Colonist.Work.RESEARCH] = Colonist.Priority.HIGH
	colony.colonists[0].priorities[colony.colonists[0].profession] = Colonist.Priority.NORMAL
	run_hours(colony, 2.2)
	check(colony.colonists[0].task == Colonist.Task.RESEARCH and colony.marked, "unless it is a priority")
	var spent := colony.research_progress(tech(&"medicine"))
	check(colony.study(tech(&"tools")) and spent > 0.0, "topic changed")
	check(colony.research_progress(tech(&"medicine")) == spent, "work on a topic is kept")
	var copy := Colony.from_state(colony.to_state())
	check(copy.to_state() == colony.to_state() and copy.studying == tech(&"tools"), "research saved")
	run_hours(colony, 30)
	run_hours(copy, 30)
	check(copy.to_state() == colony.to_state(), "same future with research")
	check(&"tools" in colony.researched and colony.studying == null, "discovery made")
	check(not colony.study(tech(&"tools")), "learnt once")
	for section in colony.ship:
		section.condition = ShipSection.Condition.REPAIRED
	var next := colony.travel_to(FROST, Colony.default_cargo(colony.stock), 3)
	check(next.researched == colony.researched and next.research_done == colony.research_done, "knowledge travels")
	return true


func test_tech_effects() -> bool:
	for t in Colony.TECHS:
		var effects := [t.heal_bonus, t.exposure_cut, t.meal_bonus, t.yield_bonus, t.wear_cut, t.hold_bonus]
		check(t.unlocks != null or effects.any(func(e: float) -> bool: return e > 0.0), "%s is useful" % t.id)
	var results: Array[Dictionary] = []
	for learnt: bool in [false, true]:
		var colony := storm_colony(SHELTER)
		if learnt:
			for t in Colony.TECHS:
				colony.researched.append(t.id)
		mark_nearest(colony, Colony.Feature.TREE, 2)
		colony.stock[&"food"] = 1
		colony.colonists[0].satiety = 30.0
		run_hours(colony, 8)
		var patient := Colony.new(PLANET, 1)
		patient.researched = colony.researched
		patient.colonists[0].health = 50.0
		run_hours(patient, 5)
		results.append({wood = colony.stock[&"wood"], health = colony.colonists[1].health, meal = colony.colonists[0].satiety,
			integrity = colony.buildings[0].integrity, healed = patient.colonists[0].health, hold = colony.hold_capacity()})
	check(results[0].wood == 56 and results[1].wood == 58, "better tools give more")
	check(results[1].healed - 50.0 > (results[0].healed - 50.0) * 2.5, "medicine heals")
	for key: String in ["health", "meal", "integrity", "hold"]:
		check(results[1][key] > results[0][key], "%s improves: %s" % [key, results])
	return true


func test_greenhouse() -> bool:
	var colony := Colony.new(FROST, 1)
	colony.stock = {&"wood": 50, &"metal": 50, &"food": 50}
	check(not colony.place(GREENHOUSE, find_site(colony, GREENHOUSE)), "locked before the discovery")
	colony.researched.append(&"greenhouse")
	check(colony.place(GREENHOUSE, find_site(colony, GREENHOUSE)), "unlocked")
	colony = Colony.new(FROST, 1)
	var house := add_building(colony, GREENHOUSE)
	colony.storm_start = 2.0
	colony.storm_end = 8.0
	run_hours(colony, 10)
	check(absf(house.growth - 10.0) < 0.1, "neither cold nor storm slows it: %s" % house.growth)
	return true


func test_frail_gets_bed() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"food"] = 50
	add_building(colony, SHELTER)
	colony.colonists[2].health = 40.0
	colony.colonists[2].energy = 100.0  # se couche en dernier
	for i in 2:
		colony.colonists[i].energy = 60.0
	run_hours(colony, 19)
	check(colony.colonists[2].is_sheltered(), "the frailest sleeps inside")
	check(colony.colonists.filter(func(c: Colonist) -> bool: return c.is_sheltered()).size() == 2, "both beds used")
	return true


func test_event_data() -> bool:
	for file in DirAccess.get_files_at("res://data/events"):
		if file.ends_with(".tres"):
			check(Colony.EVENTS.any(func(e: EventData) -> bool: return e.resource_path.ends_with(file)), "%s is listed" % file)
	for e in Colony.EVENTS:
		check(e.choices.size() >= 2 and e.choices[-1].hint() == "", "%s: last choice is free and certain" % e.id)
		var texts := [e.text]
		for choice in e.choices:
			texts.append(choice.label)
			check((choice.failure != null) == (choice.success_chance < 1.0), "%s: failure when uncertain" % e.id)
			for outcome: EventOutcome in [choice.success, choice.failure]:
				if outcome:
					texts.append(outcome.text)
					var moody := outcome.mood_all != 0 or outcome.mood_a != 0 or outcome.mood_b != 0
					check(moody == (outcome.memory != ""), "%s: moods have a memory" % e.id)
		for text: String in texts:
			check(text != "" and (e.cast != EventData.Cast.NOBODY or not "{a}" in text)
					and (e.cast >= EventData.Cast.TENSE_PAIR or not "{b}" in text), "%s: known people only" % e.id)
	return true


func test_event_flow() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"food"] = 100
	add_building(colony, SHELTER.upgrade_to)
	while colony.event == null and colony.elapsed_hours() < 60.0:
		colony.tick()
	check(colony.event != null and not colony.is_night(), "an event comes, by day")
	var copy := Colony.from_state(colony.to_state())
	check(copy.to_state() == colony.to_state() and copy.event == colony.event, "pending event saved")
	run_hours(colony, 60)
	run_hours(copy, 60)
	check(copy.to_state() == colony.to_state(), "same future with events")
	colony = Colony.new(PLANET, 1)
	add_building(colony, SHELTER.upgrade_to)
	var ids: Array[StringName] = []
	var note := func() -> void: ids.append(colony.event.id)
	colony.event_started.connect(note)
	for i in 8:
		colony.stock[&"food"] = 100
		run_hours(colony, 24)
	colony.event_started.disconnect(note)  # sinon la colonie se retient elle-même en mémoire
	check(ids.size() >= 4, "several events: %s" % [ids])
	for i in range(1, 4):
		check(ids[i] not in ids.slice(0, i), "no early repeat: %s" % [ids])

	colony = event_colony(&"fever")
	colony.event_a.alive = false
	colony.tick()
	check(colony.event == null, "dropped when the person dies")
	return true


## Colonie où l'événement [param id] vient d'arriver à {a} et {b}, les deux premiers colons.
func event_colony(id: StringName) -> Colony:
	var colony := Colony.new(PLANET, 1)
	colony.stock = {&"wood": 50, &"metal": 50, &"food": 50}
	colony.event = Colony.EVENTS.filter(func(e: EventData) -> bool: return e.id == id)[0]
	colony.event_deadline = 5.0
	colony.event_a = colony.colonists[0]
	colony.event_b = colony.colonists[1]
	return colony


func test_event_outcomes() -> bool:
	for e in Colony.EVENTS:  # chaque réponse doit se jouer sans erreur
		for i in e.choices.size():
			var colony := event_colony(e.id)
			var story := colony.answer(i)
			check(story != "" and not "{" in story and colony.event == null, "%s, choice %d" % [e.id, i])
			run_hours(colony, 2)
	var colony := event_colony(&"trader")
	colony.answer(0)
	check(colony.stock[&"wood"] == 35 and colony.stock[&"food"] == 62, "trade")
	colony = event_colony(&"trader")
	colony.stock[&"wood"] = 3
	check(not colony.can_answer(0) and colony.answer(0) == "" and colony.event != null, "too poor to trade")
	colony = event_colony(&"wanderer")
	colony.answer(0)
	check(colony.alive_count() == 4, "newcomer")
	colony = event_colony(&"birthday")
	colony.answer(0)
	check(colony.colonists.all(func(c: Colonist) -> bool: return c.memories.has("festin d'anniversaire")), "all happy")
	colony = event_colony(&"quarrel")
	colony.answer(1)
	check(colony.event_a == null and colony.colonists[0].relations[colony.colonists[1].name] == -10.0
			and colony.colonists[1].relations[colony.colonists[0].name] == -10.0, "relation changes both ways")
	colony = event_colony(&"tablet")
	colony.study(tech(&"medicine"))
	colony.answer(0)
	check(colony.research_done[&"medicine"] == 6.0, "tablet helps research")
	colony = event_colony(&"fever")
	colony.colonists[0].health = 20.0
	run_hours(colony, 6)
	check(colony.event == null and colony.colonists[0].alive and colony.colonists[0].health < 20.0, "no answer: last choice, never deadly")
	return true


func test_ruin() -> bool:
	for map_seed in 40:
		for data: PlanetData in Colony.PLANETS:
			var world := Colony.new(data, map_seed)
			check(world.can_dig() and world.ruin_cell.distance_to(world.wreck_cell) > 7.0, "ruin placed on %s, map %d" % [data.display_name, map_seed])
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"wood"] = 100
	colony.stock[&"food"] = 100
	check(not colony.place(SHELTER, colony.ruin_cell), "nothing can be built on the ruin")
	run_hours(colony, 3)
	check(colony.dig_done == 0.0, "no digging without an order")
	for c in colony.colonists:
		c.give_character(Colonist.Work.WOOD, c.quirk)
	mark_nearest(colony, Colony.Feature.TREE, 60)
	colony.toggle_dig()
	run_hours(colony, 6)
	check(colony.dig_done > 0.0, "someone digs even without a miner")
	colony.toggle_dig()
	var done := colony.dig_done
	run_hours(colony, 2)
	check(colony.dig_done == done, "digging can be paused, work kept")
	colony.toggle_dig()
	var copy := Colony.from_state(colony.to_state())
	run_hours(colony, 30)
	run_hours(copy, 30)
	check(copy.to_state() == colony.to_state(), "digging saved")
	check(colony.has_fragment() and colony.fragments == [&"base"] and not colony.can_dig(), "fragment found")
	var next := colony.travel_to(FROST, Colony.default_cargo(colony.stock), 3)
	check(next.fragments == [&"base"] and next.can_dig(), "fragment travels, another awaits")
	check(not next.travel_to(PLANET, Colony.default_cargo(next.stock), 4).can_dig(), "nothing left on a known planet")
	return true


func test_beacon() -> bool:
	var colony := Colony.new(PLANET, 1)
	colony.stock = {&"wood": 100, &"metal": 100, &"food": 200}
	add_building(colony, SHELTER.upgrade_to)
	var site := find_site(colony, BEACON)
	colony.fragments = [&"base", &"lens"]
	check(not colony.place(BEACON, site), "two fragments are not enough")
	colony.fragments.append(&"crystal")
	check(colony.place(BEACON, site), "three are")
	for section in colony.ship:
		section.condition = ShipSection.Condition.SALVAGED
	colony.tick()
	check(not colony.finished, "settling waits for the beacon")
	var endings: Array[StringName] = []
	colony.ended.connect(func(ending: StringName) -> void: endings.append(ending))
	run_hours(colony, 60)
	check(endings == [&"beacon"] and colony.ending == &"beacon", "the beacon ends the story once: %s" % [endings])
	return true


## L'aventure entière : un fragment par planète, puis la balise sur la dernière.
func test_grand_journey() -> bool:
	for map_seed: int in SEEDS:
		var colony := Colony.new(PLANET, map_seed)
		for step: Array in [[FROST, &"departure"], [DESERT, &"departure"], [null, &"beacon"]]:
			play(colony, "aventure %s, graine %d" % [colony.planet.display_name, map_seed], step[1], true, true)
			if colony.ending != step[1]:
				break
			if step[0]:
				colony = colony.travel_to(step[0], Colony.default_cargo(colony.stock, colony.hold_capacity()), map_seed)
		check(colony.ending == &"beacon" and colony.journey == 3, "beacon lit, seed %d" % map_seed)
	return true


func test_lab_is_refuge() -> bool:
	var colony := storm_colony(LAB)
	colony.stock[&"wood"] = 0
	colony.study(tech(&"tools"))
	colony.colonists[0].priorities.fill(Colonist.Priority.NEVER)
	for c in colony.colonists:
		c.satiety = 90.0
	run_hours(colony, 4)
	colony.alert = true
	run_hours(colony, 2)
	check(colony.researchers().size() == 2, "they keep studying during the storm")
	check(colony.colonists[0].health < 97.0, "the storm hurts the one outside")
	check(colony.researchers().all(func(c: Colonist) -> bool: return c.health > 97.0), "the lab protects")
	return true


func arrival(map_seed: int, destination: PlanetData = FROST) -> Colony:
	var colony := Colony.new(PLANET, map_seed)
	return colony.travel_to(destination, {&"food": 30, &"wood": 20, &"metal": 10}, map_seed)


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
## Avec [param hunt], il fouille la ruine avant de partir.
func play(colony: Colony, name: String, goal: StringName, rescue: bool, hunt := false) -> void:
	var frozen := colony.planet.is_harsh()
	var comfort := CANOPY if colony.planet.heat_per_hour > 0.0 else BRAZIER
	mark_nearest(colony, Colony.Feature.BUSH, 14)
	mark_nearest(colony, Colony.Feature.TREE, 40)
	mark_nearest(colony, Colony.Feature.ROCK, 24)
	while not colony.finished and colony.day() < 40:
		run_hours(colony, 1)
		colony.alert = colony.is_storm()
		if colony.event:  # il prend la première réponse possible, ou n'ose rien
			var answers := range(colony.event.choices.size()).filter(colony.can_answer)
			colony.answer(answers[0] if rescue else answers[-1])
		if colony.studying == null:
			for t in Colony.TECHS:
				if colony.study(t):
					break
		if hunt:
			if colony.can_dig() and not colony.dig_ordered and colony.missing_refuges() == 0:
				colony.toggle_dig()
			if colony.stock[&"metal"] < 75:
				mark_nearest(colony, Colony.Feature.ROCK, 6)
			if goal == &"beacon" and colony.house_beds() > 0:
				colony.place(BEACON, find_site(colony, BEACON))
		if colony.stock[&"wood"] < 25:
			mark_nearest(colony, Colony.Feature.TREE, 10)
		if rescue and colony.pod and not colony.pod.rescue_ordered:
			colony.toggle_rescue()
		var idle := colony.buildings.all(func(b: Building) -> bool: return b.target == null)
		if idle and (colony.missing_beds() if frozen else colony.missing_refuges()) > 0:
			colony.place(SHELTER, find_site(colony))
		if frozen and idle:
			for data: BuildingData in [comfort, FIELD]:
				var count := colony.buildings.filter(func(b: Building) -> bool:
					return data in [b.data, b.target]).size()
				if count < (maxi(2, colony.alive_count() / 2) if data == FIELD else 2):
					colony.place(data, find_site(colony, data))
		for building in colony.buildings:
			if goal == &"settled" or colony.house_beds() == 0:
				colony.upgrade(building)
		if goal == &"settled":
			for i in colony.ship.size():
				# Sur une planète dure, la coque est le seul refuge tant que tout le monde n'a pas de lit.
				if not frozen or colony.missing_beds() == 0:
					colony.salvage(i)
			if idle and colony.house_beds() > 0:
				for data: BuildingData in [LAB, WORKSHOP, FIELD, ROD]:
					var count := colony.buildings.filter(func(b: Building) -> bool:
						return data in [b.data, b.target]).size()
					if count < (3 if data == FIELD else 1):
						colony.place(data, find_site(colony, data))
		elif goal == &"departure" and (colony.house_beds() > 0 or frozen):
			for i in colony.ship.size():
				colony.repair(i)
			if not hunt or colony.has_fragment():
				colony.launch()
	print("  %s : fin jour %d, %d technologies, %d en vie, moral %s, stock %s" % [name, colony.day(), colony.researched.size(), colony.alive_count(),
			colony.colonists.map(func(c: Colonist) -> int: return roundi(c.morale)), colony.stock])
	check(colony.ending == goal and colony.alive_count() == colony.colonists.size(), name)
