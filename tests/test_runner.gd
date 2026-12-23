# godot --headless --path . --script res://tests/test_runner.gd
extends SceneTree

const PLANET := preload("res://data/planets/crash_site.tres")
const SHELTER := preload("res://data/buildings/shelter.tres")
const TEST_SAVE := "user://test_colony.save"
const SEEDS := [1, 2, 3, 42, 1234]

var passed := 0
var failed := 0


func _initialize() -> void:
	for t: String in ["test_generation", "test_gather", "test_build_and_upgrade",
			"test_cancel_refunds", "test_placement_rules", "test_bush_regrows",
			"test_save_round_trip", "test_bad_saves_ignored", "test_ship_salvage_and_rebuild",
			"test_power_heats_camp", "test_storm_hurts_only_outside", "test_storm_wear_and_mending",
			"test_hull_is_refuge_and_storm_grounds_ship", "test_old_state_loads", "test_passive_colony_dies",
			"test_departure", "test_settlement"]:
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


func find_site(colony: Colony) -> Vector2i:
	for y in colony.planet.map_size.y:
		for x in colony.planet.map_size.x:
			var cell := Vector2i(x, y)
			if cell.distance_to(colony.wreck_cell) < 7 and colony.is_area_free(SHELTER, cell):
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
	for hours: float in [3.0, 9.0, 20.0, 48.0, 60.0]:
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
	check(colony.launch(), "launch after the storm")
	return true


## Colonie avec 50 bois et un bâtiment terminé, au tout début d'une tempête (jour 1, matin).
func storm_colony(data: BuildingData) -> Colony:
	var colony := Colony.new(PLANET, 1)
	colony.stock[&"wood"] = 50
	if data:
		var building := Building.new()
		building.cell = find_site(colony)
		building.size = data.size
		building.data = data
		colony.buildings.append(building)
	colony.storm_start = 0.5
	colony.storm_end = 9.5
	return colony


## Les sauvegardes d'avant le vaisseau et les tempêtes restent lisibles.
func test_old_state_loads() -> bool:
	var state := Colony.new(PLANET, 1).to_state()
	for key: String in ["ship", "storm_start", "storm_end", "alert", "rng_state"]:
		state.erase(key)
	for colonist: Dictionary in state.colonists:
		colonist.erase(&"section")
		colonist.erase(&"in_ship")
	var colony := Colony.from_state(state)
	check(colony.storm_start > colony.planet.storm_warning_hours, "storm not immediate")
	check(colony.ship.size() == 3 and colony.repaired_count() == 0, "default ship")
	run_hours(colony, 5)
	return true


func test_passive_colony_dies() -> bool:
	for map_seed: int in SEEDS:
		var colony := Colony.new(PLANET, map_seed)
		run_hours(colony, 300)
		check(colony.ending == &"lost", "passive loses, seed %d" % map_seed)
	return true


func test_departure() -> bool:
	return play_through("départ", &"departure", func(colony: Colony) -> void:
		for i in colony.ship.size():
			colony.repair(i)
		colony.launch())


func test_settlement() -> bool:
	return play_through("colonie", &"settled", func(colony: Colony) -> void:
		for i in colony.ship.size():
			colony.salvage(i))


## Joueur simple : il récolte, bâtit un abri puis une maison, et suit [param strategy].
func play_through(label: String, expected: StringName, strategy: Callable) -> bool:
	for map_seed: int in SEEDS:
		var colony := Colony.new(PLANET, map_seed)
		mark_nearest(colony, Colony.Feature.BUSH, 14)
		mark_nearest(colony, Colony.Feature.TREE, 25)
		mark_nearest(colony, Colony.Feature.ROCK, 24)
		while not colony.finished and colony.day() < 40:
			run_hours(colony, 1)
			colony.alert = colony.is_storm()
			if colony.buildings.is_empty():
				colony.place(SHELTER, find_site(colony))
			elif colony.house_beds() == 0:
				colony.upgrade(colony.buildings[0])
			if colony.house_beds() > 0 or expected == &"settled":
				strategy.call(colony)
		print("  %s, graine %d : fin jour %d, %d en vie, stock %s" % [
			label, map_seed, colony.day(), colony.alive_count(), colony.stock])
		check(colony.ending == expected and colony.alive_count() == 3, "%s, seed %d" % [label, map_seed])
	return true
