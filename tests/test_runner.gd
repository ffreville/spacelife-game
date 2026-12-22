# godot --headless --path . --script res://tests/test_runner.gd
extends SceneTree

const PLANET := preload("res://data/planets/crash_site.tres")
const SHELTER := preload("res://data/buildings/shelter.tres")
const SEEDS := [1, 2, 3, 42, 1234]

var passed := 0
var failed := 0


func _initialize() -> void:
	for t: String in ["test_generation", "test_gather", "test_build_and_upgrade",
			"test_cancel_refunds", "test_placement_rules", "test_bush_regrows",
			"test_passive_colony_dies", "test_active_colony_survives"]:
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


func test_passive_colony_dies() -> bool:
	for map_seed: int in SEEDS:
		var colony := Colony.new(PLANET, map_seed)
		run_hours(colony, 300)
		print("  passif, graine %d : fin jour %d" % [map_seed, colony.day()])
		check(colony.finished and not colony.victory, "passive loses, seed %d" % map_seed)
	return true


## Joueur simple : il cueille, coupe, construit un abri puis une maison.
func test_active_colony_survives() -> bool:
	for map_seed: int in SEEDS:
		var colony := Colony.new(PLANET, map_seed)
		mark_nearest(colony, Colony.Feature.BUSH, 10)
		mark_nearest(colony, Colony.Feature.TREE, 12)
		mark_nearest(colony, Colony.Feature.ROCK, 6)
		while not colony.finished:
			run_hours(colony, 1)
			if colony.buildings.is_empty():
				colony.place(SHELTER, find_site(colony))
			else:
				colony.upgrade(colony.buildings[0])
		print("  actif, graine %d : %d en vie, stock %s" % [map_seed, colony.alive_count(), colony.stock])
		check(colony.victory and colony.alive_count() == 3, "active wins, seed %d" % map_seed)
	return true
