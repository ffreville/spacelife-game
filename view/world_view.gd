class_name WorldView
extends Node2D
## Dessine la colonie avec des formes simples. Ne modifie jamais la simulation.

signal thundered

const CELL := 32
## Durée d'un éclair, volontairement doux et espacé.
const FLASH_SECONDS := 0.5
const COLONIST_COLORS: Array[Color] = [Color("f2c14e"), Color("5bc0eb"), Color("e87ea1"), Color("9bc53d"),
	Color("b48ef0"), Color("ff8f5c"), Color("4fd1b5"), Color("d9d9d9")]
const POD_FALL_SECONDS := 0.9
const TALK_MSEC := 2200

var colony: Colony
var preview := Rect2i()
var preview_ok := true
## Rayon de protection à montrer autour de l'aperçu, en cases.
var preview_radius := 0.0

var _blend := 1.0
var _glow := _make_glow()
var _smoke: CPUParticles2D
var _fireflies: CPUParticles2D
var _rain: CPUParticles2D
var _snow: CPUParticles2D
var _flash := 0.0
var _next_flash := 3.0
var _launch_msec := -1
## Capsule affichée et instant de son apparition, pour animer sa chute.
var _pod: RescuePod
var _pod_msec := 0
## Bulles en cours : { who, friendly, msec }.
var _talks: Array[Dictionary] = []
## Instant où la balise s'est allumée (-1 : éteinte).
var _beam_msec := -1
var _hovered := Vector2i(-1, -1)

@onready var ground: TileMapLayer = $Ground


func _ready() -> void:
	_add_smoke()
	_add_fireflies()
	_add_rain()
	_add_snow()


func _process(delta: float) -> void:
	if colony == null:
		return
	_flash = maxf(_flash - delta / FLASH_SECONDS, 0.0)
	if colony.storm_strength() > 0.5 and not colony.finished:
		_next_flash -= delta
		if _next_flash <= 0.0:
			_next_flash = randf_range(5.0, 11.0)
			_flash = 1.0
			thundered.emit()


func setup(new_colony: Colony) -> void:
	colony = new_colony
	_launch_msec = -1
	_beam_msec = -1
	_talks.clear()
	ground.tile_set = _make_ground_tiles(colony.planet.ground_color)
	ground.clear()
	_smoke.position = (Vector2(colony.wreck_cell) + Vector2(2.6, 0.7)) * CELL
	_snow.position = Vector2(colony.planet.map_size.x * CELL / 2.0 + 90, -20)
	_snow.emission_rect_extents = Vector2(colony.planet.map_size.x * CELL / 2.0 + 110, 10)
	_rain.position = _snow.position
	_rain.emission_rect_extents = _snow.emission_rect_extents
	var slant := Vector2(-0.3, 1)
	if colony.planet.arid:  # le sable file à l'horizontale depuis la droite
		slant = Vector2(-1, 0.12)
		_rain.position = Vector2(colony.planet.map_size.x * CELL + 40, colony.planet.map_size.y * CELL / 2.0 - 40)
		_rain.emission_rect_extents = Vector2(20, colony.planet.map_size.y * CELL / 2.0 + 60)
	_rain.direction = slant
	_rain.angle_min = -rad_to_deg(slant.angle())
	_rain.angle_max = _rain.angle_min
	_rain.lifetime = 1.6 if colony.planet.arid else 0.9
	_rain.amount = 700 if colony.planet.arid else 320
	_rain.color = Color(1.0, 0.8, 0.5) if colony.planet.arid else Color.WHITE
	var half_map := Vector2(colony.planet.map_size * CELL) / 2.0
	_fireflies.position = half_map
	_fireflies.emission_rect_extents = half_map - Vector2.ONE * CELL
	for y in colony.planet.map_size.y:
		for x in colony.planet.map_size.x:
			ground.set_cell(Vector2i(x, y), 0, Vector2i(randi() % 4, 0))


func refresh(blend: float) -> void:
	_blend = blend
	_fireflies.emitting = darkness() > 0.6 and not colony.is_storm() and not colony.planet.snowy
	_rain.emitting = colony.is_storm() and not colony.planet.snowy
	_snow.visible = colony.planet.snowy
	_snow.speed_scale = 1.0 + colony.storm_strength() * 3.0
	_smoke.emitting = colony.ship[2].condition == ShipSection.Condition.DAMAGED
	queue_redraw()


static func colonist_color(index: int) -> Color:
	return COLONIST_COLORS[index % COLONIST_COLORS.size()]


func hovered_cell() -> Vector2i:
	return _hovered


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_hovered = Vector2i((make_input_local(event).position / CELL).floor())


func _make_ground_tiles(color: Color) -> TileSet:
	var image := Image.create_empty(CELL * 4, CELL, false, Image.FORMAT_RGBA8)
	for tile in 4:
		var base := color.lightened(tile * 0.015)
		image.fill_rect(Rect2i(tile * CELL, 0, CELL, CELL), base)
		for i in 5:
			var spot := Vector2i(tile * CELL + randi() % (CELL - 3), randi() % (CELL - 3))
			image.fill_rect(Rect2i(spot, Vector2i(3, 2)), base.darkened(0.12))
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(CELL, CELL)
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(CELL, CELL)
	tiles.add_source(source, 0)
	for tile in 4:
		source.create_tile(Vector2i(tile, 0))
	return tiles


func _draw() -> void:
	if colony == null:
		return
	_draw_ruin()
	for building in colony.buildings:
		_draw_building(building)
	for cell in colony.features:
		_draw_feature(cell, colony.features[cell])
	_draw_wreck()
	for cell in colony.marked:
		draw_rect(Rect2(cell * CELL, Vector2(CELL, CELL)).grow(-2), Color(1, 0.85, 0.3, 0.8), false, 2.0)
	for i in colony.colonists.size():
		if colony.ending == &"departure" and colony.colonists[i].alive:
			continue  # à bord
		_draw_colonist(colony.colonists[i], colonist_color(i))
	_draw_night()
	_draw_pod()
	_draw_beam()
	_draw_talks()
	if preview.has_area():
		var area := Rect2(preview.position * CELL, preview.size * CELL).intersection(
				Rect2(Vector2.ZERO, colony.planet.map_size * CELL))
		var color := Color("7ee081") if preview_ok else Color("ff6b5e")
		draw_rect(area, Color(color, 0.25))
		draw_rect(area, color, false, 2.0)
		if preview_radius > 0.0:
			_draw_radius(Vector2(preview.position) + Vector2(preview.size - Vector2i.ONE) / 2.0, preview_radius)


## Montre une bulle au-dessus de deux colons qui se parlent.
func show_talk(a: Colonist, b: Colonist, friendly: bool) -> void:
	for who: Colonist in [a, b]:
		_talks.append({who = who, friendly = friendly, msec = Time.get_ticks_msec()})


func _draw_talks() -> void:
	var now := Time.get_ticks_msec()
	_talks = _talks.filter(func(t: Dictionary) -> bool: return now - t.msec < TALK_MSEC and t.who.alive)
	for talk in _talks:
		var age: float = (now - talk.msec) / float(TALK_MSEC)
		var who: Colonist = talk.who
		var center := (who.previous_position.lerp(who.position, _blend) + Vector2.ONE / 2.0) * CELL
		center += Vector2(0, -24 - age * 8)
		var fade := 1.0 - age * age
		draw_circle(center, 9, Color(1, 1, 1, 0.92 * fade))
		if talk.friendly:  # un cœur
			var heart := Color(Color("e0455e"), fade)
			draw_circle(center + Vector2(-2.3, -1.5), 2.8, heart)
			draw_circle(center + Vector2(2.3, -1.5), 2.8, heart)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4.8, -0.2), center + Vector2(4.8, -0.2),
				center + Vector2(0, 5.5)]), heart)
		else:  # un éclair
			draw_polyline(PackedVector2Array([center + Vector2(2, -6), center + Vector2(-2.5, 0),
				center + Vector2(2.5, 0), center + Vector2(-2, 6)]), Color(Color("d9822b"), fade), 2.5)


func _draw_feature(cell: Vector2i, feature: Colony.Feature) -> void:
	var center := Vector2(cell * CELL) + Vector2(CELL, CELL) / 2.0
	var arid := colony.planet.arid
	match feature:
		Colony.Feature.TREE:
			draw_rect(Rect2(center + Vector2(-3, 4), Vector2(6, 11)), Color("6b4a2f"))
			var sway := Vector2(sin(Time.get_ticks_msec() / 900.0 + cell.x * 0.7 + cell.y * 0.4) * 1.5, 0)
			if colony.is_storm():
				sway += Vector2(sin(Time.get_ticks_msec() / 160.0 + cell.x) * 1.5 - 3.0, 0) * colony.storm_strength()
			draw_circle(center + sway + Vector2(0, -3), 10 if arid else 12, Color("7d7a3a") if arid else Color("2f6b45"))
			draw_circle(center + sway * 1.5 + Vector2(-3, -6), 5 if arid else 6, Color("a09a4c") if arid else Color("3f8557"))
			if colony.planet.snowy:
				draw_circle(center + sway * 1.5 + Vector2(-1, -9), 7.5, Color("eef4f8"))
				draw_circle(center + sway + Vector2(6, -1), 3.5, Color("eef4f8"))
		Colony.Feature.ROCK:
			draw_colored_polygon(PackedVector2Array([center + Vector2(-13, 10), center + Vector2(-9, -6),
				center + Vector2(1, -12), center + Vector2(12, -3), center + Vector2(13, 10)]), Color("8a6a5a") if arid else Color("7d8597"))
			draw_circle(center + Vector2(-2, 1), 3, Color("d9a05b"))
			draw_circle(center + Vector2(6, 5), 2, Color("d9a05b"))
			if colony.planet.snowy:
				draw_colored_polygon(PackedVector2Array([center + Vector2(-9, -6), center + Vector2(1, -12),
					center + Vector2(12, -3), center + Vector2(2, -6)]), Color("eef4f8"))
		Colony.Feature.BUSH:
			draw_circle(center + Vector2(0, 2), 10, Color("5f8f3a"))
			if not colony.regrowing.has(cell):
				for offset: Vector2 in [Vector2(-5, 0), Vector2(4, -3), Vector2(1, 6)]:
					draw_circle(center + offset, 2.5, Color("e0455e"))


## Dessinée après la nuit pour rester bien visible.
func _draw_pod() -> void:
	if colony.pod != _pod:
		_pod = colony.pod
		_pod_msec = Time.get_ticks_msec()
	if _pod == null:
		return
	var ground_point := Vector2(_pod.cell * CELL) + Vector2(CELL, CELL) / 2.0
	var fall := minf((Time.get_ticks_msec() - _pod_msec) / 1000.0 / POD_FALL_SECONDS, 1.0)
	var center := ground_point + Vector2(260, -700) * (1.0 - fall)
	if fall < 1.0:
		draw_line(center, center + Vector2(26, -70), Color(1.0, 0.6, 0.25, 0.8), 9.0)
	else:
		draw_circle(ground_point + Vector2(0, 5), 17, Color(0.12, 0.1, 0.09, 0.5))
		var beat := fmod(Time.get_ticks_msec() / 1400.0, 1.0)
		var beacon := Color("7ee081") if _pod.rescue_ordered else Color("8fe3ff")
		draw_arc(ground_point, 14 + beat * 26, 0, TAU, 32, Color(beacon, 1.0 - beat), 2.0)
	draw_circle(center, 11, Color("dfe6ee"))
	draw_rect(Rect2(center + Vector2(-11, 1), Vector2(22, 4)), Color("e8603c"))
	draw_circle(center + Vector2(0, -3), 4.5, Color("4fa3d9"))


func start_launch() -> void:
	_launch_msec = Time.get_ticks_msec()


## Secondes écoulées depuis le décollage, 0 si le vaisseau est au sol.
func _launch_time() -> float:
	return (Time.get_ticks_msec() - _launch_msec) / 1000.0 if _launch_msec >= 0 else 0.0


func _draw_wreck() -> void:
	var area := Rect2(colony.wreck_cell * CELL, Colony.WRECK_SIZE * CELL)
	draw_circle(area.get_center(), 74, Color(0.12, 0.1, 0.09, 0.45))
	if colony.is_ship_gone():
		_draw_crates(area)
		return
	var time := _launch_time()
	var o := area.position + Vector2(-45, -12) * time * time
	if time > 0.0:
		o += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		var flame := randf_range(50, 80)
		draw_colored_polygon(PackedVector2Array([o + Vector2(126, 34), o + Vector2(126 + flame, 50),
			o + Vector2(126, 66)]), Color("ff9a3c"))
		draw_colored_polygon(PackedVector2Array([o + Vector2(126, 41), o + Vector2(126 + flame * 0.5, 50),
			o + Vector2(126, 59)]), Color("fff0b0"))
	_draw_hull(o, colony.ship[0].condition)
	_draw_power(o, colony.ship[1].condition)
	_draw_engine(o, colony.ship[2].condition)
	for i in colony.ship.size():
		if colony.ship[i].job != ShipSection.Job.NONE:
			var bar := Rect2(area.position + Vector2(24, -14 - i * 9), Vector2(80, 6))
			var color := Color("6cbf6c") if colony.ship[i].job == ShipSection.Job.REPAIR else Color("e0a045")
			draw_rect(bar, Color(0, 0, 0, 0.6))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * colony.ship[i].progress(), 6)), color)


func _draw_hull(o: Vector2, condition: ShipSection.Condition) -> void:
	var outline := PackedVector2Array([o + Vector2(4, 48), o + Vector2(34, 14), o + Vector2(108, 10),
		o + Vector2(124, 30), o + Vector2(118, 74), o + Vector2(36, 84)])
	if condition == ShipSection.Condition.SALVAGED:  # il ne reste que l'ossature
		draw_colored_polygon(outline, Color("2b2f38"))
		for x: float in [36.0, 58.0, 80.0, 102.0]:
			draw_line(o + Vector2(x, 14), o + Vector2(x, 80), Color("59616e"), 3.0)
		outline.append(outline[0])
		draw_polyline(outline, Color("59616e"), 3.0)
		return
	var repaired := condition == ShipSection.Condition.REPAIRED
	draw_colored_polygon(outline, Color("d5dde8") if repaired else Color("aab4c3"))
	draw_colored_polygon(PackedVector2Array([o + Vector2(12, 48), o + Vector2(36, 26), o + Vector2(48, 48),
		o + Vector2(36, 70)]), Color("4fa3d9") if repaired else Color("3d6f94"))
	if not repaired:
		draw_line(o + Vector2(56, 14), o + Vector2(70, 82), Color("59616e"), 3.0)
		draw_line(o + Vector2(62, 40), o + Vector2(48, 58), Color("59616e"), 2.0)


func _draw_power(o: Vector2, condition: ShipSection.Condition) -> void:
	var panel := Rect2(o + Vector2(64, 32), Vector2(38, 30))
	if condition == ShipSection.Condition.SALVAGED:
		draw_rect(panel, Color("15181f"))
		return
	draw_rect(panel, Color("59616e"))
	var lit := condition == ShipSection.Condition.REPAIRED
	for i in 3:
		draw_rect(Rect2(panel.position + Vector2(5 + i * 11, 6), Vector2(7, 18)),
				Color("6ff0e0") if lit else Color("3a4049"))


func _draw_engine(o: Vector2, condition: ShipSection.Condition) -> void:
	if condition == ShipSection.Condition.SALVAGED:
		return
	var repaired := condition == ShipSection.Condition.REPAIRED
	draw_rect(Rect2(o + Vector2(116, 34), Vector2(12, 32)), Color("8b93a3") if repaired else Color("4a4f59"))
	draw_colored_polygon(PackedVector2Array([o + Vector2(84, 74), o + Vector2(114, 72), o + Vector2(124, 94)]),
		Color("e8603c") if repaired else Color("a04a36"))


func _draw_crates(area: Rect2) -> void:
	for offset: Vector2 in [Vector2(20, 14), Vector2(56, 10), Vector2(84, 32), Vector2(24, 50), Vector2(58, 54)]:
		var crate := Rect2(area.position + offset, Vector2(30, 28))
		draw_rect(crate, Color("9a7648"))
		draw_rect(crate, Color("5e4527"), false, 2.0)
		draw_line(crate.position, crate.end, Color("5e4527"), 2.0)


func _draw_building(building: Building) -> void:
	var area := Rect2(building.cell * CELL, building.size * CELL).grow(-3)
	if building.data:
		match building.data.id:
			&"field": _draw_field(building)
			&"workshop": _draw_workshop(area, building.data.color)
			&"lightning_rod": _draw_rod(area)
			&"brazier": _draw_brazier(area)
			&"canopy": _draw_canopy(area)
			&"table": _draw_table(area)
			&"lab": _draw_lab(area, building.data.color)
			&"greenhouse": _draw_greenhouse(building)
			&"beacon": _draw_beacon(area)
			_: _draw_house(area, building.data)
	if building.data and building.integrity < 100.0:
		var wear := Rect2(area.position + Vector2(4, -4), Vector2(area.size.x - 8, 5))
		draw_rect(wear, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(wear.position, Vector2(wear.size.x * building.integrity / 100.0, 5)),
				Color("ff6b5e").lerp(Color("7ee081"), building.integrity / 100.0))
	if building.target:
		if building.data == null:
			draw_rect(area, Color(0.85, 0.75, 0.5, 0.25))
		draw_rect(area, Color("f0d58c"), false, 2.0)
		var bar := Rect2(area.position + Vector2(4, area.size.y - 10), Vector2(area.size.x - 8, 6))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * building.progress(), 6)), Color("f0d58c"))


func _draw_house(area: Rect2, data: BuildingData) -> void:
	var color := data.color
	draw_rect(area, color.darkened(0.45))
	draw_colored_polygon(PackedVector2Array([area.position + Vector2(0, 26),
		area.position + Vector2(area.size.x / 2, 0), area.position + Vector2(area.size.x, 26)]), color)
	draw_rect(Rect2(area.position + Vector2(area.size.x / 2 - 7, 34), Vector2(14, 24)), color.darkened(0.7))
	if data.upgrade_to == null:
		for x: float in [6.0, 42.0]:
			draw_rect(Rect2(area.position + Vector2(x, 34), Vector2(10, 10)), Color("ffe08a"))


func _draw_field(building: Building) -> void:
	var area := Rect2(building.cell * CELL, building.size * CELL).grow(-2)
	draw_rect(area, Color("5a4030"))
	var ratio := building.growth / building.data.grow_hours
	for row in 4:
		var y := area.position.y + 8 + row * 15
		draw_line(Vector2(area.position.x + 4, y + 5), Vector2(area.end.x - 4, y + 5), Color("452f22"), 2.0)
		for i in 8:
			var foot := Vector2(area.position.x + 9 + i * 11, y + 5)
			draw_line(foot, foot - Vector2(0, 2 + 9 * ratio), Color("7fb04a"), 2.0)
			if building.is_ripe():
				draw_circle(foot - Vector2(0, 11), 2.5, Color("f2c14e"))


func _draw_workshop(area: Rect2, color: Color) -> void:
	draw_rect(Rect2(area.position + Vector2(42, 0), Vector2(8, 20)), color.darkened(0.5))
	draw_rect(Rect2(area.position + Vector2(0, 14), area.size - Vector2(0, 14)), color)
	draw_rect(Rect2(area.position + Vector2(0, 14), Vector2(area.size.x, 7)), color.darkened(0.35))
	draw_rect(Rect2(area.position + Vector2(8, 34), Vector2(16, 24)), color.darkened(0.6))
	var gear := area.position + Vector2(41, 38)
	for i in 4:
		var arm := Vector2.from_angle(i * PI / 4.0) * 10.0
		draw_line(gear - arm, gear + arm, Color("d9a05b"), 4.0)
	draw_circle(gear, 6.5, Color("d9a05b"))
	draw_circle(gear, 2.5, color.darkened(0.6))


func _draw_rod(area: Rect2) -> void:
	var foot := area.position + Vector2(area.size.x / 2, area.size.y)
	draw_rect(Rect2(foot - Vector2(8, 6), Vector2(16, 6)), Color("59616e"))
	draw_line(foot, foot - Vector2(0, 38), Color("c9d2df"), 3.0)
	draw_circle(foot - Vector2(0, 39), 4, Color("ffe08a"))


func _draw_brazier(area: Rect2) -> void:
	var foot := area.position + Vector2(area.size.x / 2, area.size.y)
	for side: float in [-7.0, 7.0]:
		draw_line(foot + Vector2(side, 0), foot + Vector2(-side * 0.4, -12), Color("3a3f49"), 2.5)
	draw_rect(Rect2(foot + Vector2(-10, -15), Vector2(20, 6)), Color("4a4f59"))
	var flicker := sin(Time.get_ticks_msec() / 110.0 + area.position.x) * 2.0
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-8, -15), foot + Vector2(flicker, -31),
		foot + Vector2(8, -15)]), Color("ff8a3c"))
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-4, -15), foot + Vector2(flicker * 0.5, -24),
		foot + Vector2(4, -15)]), Color("ffe08a"))


func _draw_canopy(area: Rect2) -> void:
	var foot := area.position + Vector2(area.size.x / 2, area.size.y)
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-24, -4), foot + Vector2(24, -4),
		foot + Vector2(17, 5), foot + Vector2(-17, 5)]), Color(0.1, 0.06, 0.05, 0.35))
	for side: float in [-18.0, 18.0]:
		draw_line(foot + Vector2(side, 0), foot + Vector2(side, -24), Color("6b4a2f"), 3.0)
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-25, -20), foot + Vector2(-14, -34),
		foot + Vector2(14, -34), foot + Vector2(25, -20)]), Color("e9dcc0"))
	for x: float in [-9.0, 9.0]:
		draw_line(foot + Vector2(x * 1.6, -20), foot + Vector2(x * 0.9, -34), Color("c8553d"), 4.0)


func _draw_table(area: Rect2) -> void:
	for y: float in [8.0, 44.0]:
		draw_rect(Rect2(area.position + Vector2(4, y), Vector2(area.size.x - 8, 7)), Color("5e4527"))
	var top := Rect2(area.position + Vector2(2, 19), Vector2(area.size.x - 4, 21))
	draw_rect(top, Color("a87b4a"))
	draw_rect(top, Color("5e4527"), false, 2.0)
	for x: float in [13.0, 29.0, 45.0]:
		draw_circle(area.position + Vector2(x, 29.5), 5, Color("e9e3d5"))
		draw_circle(area.position + Vector2(x, 29.5), 2.5, Color("d9822b"))


func _draw_lab(area: Rect2, color: Color) -> void:
	var o := area.position
	draw_rect(Rect2(o + Vector2(0, 20), area.size - Vector2(0, 20)), color)
	draw_rect(Rect2(o + Vector2(0, 50), Vector2(area.size.x, 8)), color.darkened(0.35))
	draw_circle(o + Vector2(20, 20), 15, Color("8fb8d8"))  # la coupole
	draw_rect(Rect2(o + Vector2(3, 20), Vector2(34, 15)), color)
	draw_line(o + Vector2(20, 16), o + Vector2(33, 2), Color("59616e"), 5.0)
	draw_rect(Rect2(o + Vector2(8, 32), Vector2(12, 18)), color.darkened(0.6))
	var busy := colony.researchers().any(func(c: Colonist) -> bool: return c.is_researching())
	draw_rect(Rect2(o + Vector2(28, 32), Vector2(22, 11)), Color("6ff0e0") if busy else Color("4a5a68"))
	if colony.studying:
		var bar := Rect2(o + Vector2(4, -6), Vector2(area.size.x - 8, 5))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * colony.research_progress(colony.studying), 5)), Color("6ff0e0"))


func _draw_greenhouse(building: Building) -> void:
	_draw_field(building)
	var area := Rect2(building.cell * CELL, building.size * CELL).grow(-2)
	draw_rect(area, Color(0.7, 0.95, 1.0, 0.22))
	draw_rect(area, Color("dfeaf0"), false, 3.0)
	for i in range(1, 4):
		var x := area.position.x + area.size.x * i / 4.0
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), Color("dfeaf0"), 1.5)
	var middle := area.get_center().y
	draw_line(Vector2(area.position.x, middle), Vector2(area.end.x, middle), Color("dfeaf0"), 2.5)


## Quelques colonnes brisées ; une lueur tant que le fragment est enfoui.
func _draw_ruin() -> void:
	if colony.ruin_cell.x < 0:
		return
	var area := Rect2(colony.ruin_area().position * CELL, colony.ruin_area().size * CELL).grow(-3)
	var o := area.position
	var stone := Color("a39d92") if colony.planet.arid else Color("8791a3")
	draw_rect(area, stone.darkened(0.55))
	draw_rect(area.grow(-4), stone.darkened(0.4))
	draw_circle(area.get_center(), 13, stone.darkened(0.7))
	if colony.can_dig():
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 500.0)
		draw_circle(area.get_center(), 6 + pulse * 2.0, Color(Color("6ff0e0"), 0.35 + 0.35 * pulse))
		draw_circle(area.get_center(), 3, Color("d8fffa"))
	for column: Vector3 in [Vector3(3, 4, 20), Vector3(44, 0, 13), Vector3(2, 40, 11), Vector3(45, 34, 20)]:
		draw_rect(Rect2(o + Vector2(column.x, column.y), Vector2(10, column.z)), stone)
		draw_rect(Rect2(o + Vector2(column.x - 1, column.y), Vector2(12, 4)), stone.lightened(0.2))
	if colony.can_dig() and colony.dig_done > 0.0:
		var bar := Rect2(o + Vector2(4, -6), Vector2(area.size.x - 8, 5))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * colony.dig_progress(), 5)), Color("6ff0e0"))


func _draw_beacon(area: Rect2) -> void:
	var foot := area.position + Vector2(area.size.x / 2, area.size.y)
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-27, 0), foot + Vector2(-19, -14),
		foot + Vector2(19, -14), foot + Vector2(27, 0)]), Color("8791a3"))
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-9, -14), foot + Vector2(-4, -44),
		foot + Vector2(4, -44), foot + Vector2(9, -14)]), Color("c9d2df"))
	draw_arc(foot + Vector2(0, -48), 12, 0, TAU, 32, Color("f2c14e"), 3.0)
	draw_circle(foot + Vector2(0, -48), 7, Color("6ff0e0"))
	draw_circle(foot + Vector2(-2, -50), 2.5, Color("e8fffc"))


## Colonne de lumière qui monte doucement, avec des ondes lentes (aucun clignotement).
func _draw_beam() -> void:
	if colony.ending != &"beacon":
		return
	if _beam_msec < 0:
		_beam_msec = Time.get_ticks_msec()
	var age := (Time.get_ticks_msec() - _beam_msec) / 1000.0
	var lens := (colony.beacon().center() + Vector2.ONE / 2.0) * CELL + Vector2(0, -20)
	var height := (lens.y + 50.0) * smoothstep(0.0, 1.5, age)
	for layer: Vector2 in [Vector2(34, 0.12), Vector2(18, 0.25), Vector2(6, 0.8)]:
		draw_rect(Rect2(lens - Vector2(layer.x / 2.0, height), Vector2(layer.x, height)), Color(Color("a8fff5"), layer.y))
	for i in 3:
		var wave := fmod(age * 0.35 + i / 3.0, 1.0)
		draw_arc(lens, 20.0 + wave * 320.0, 0, TAU, 96, Color(Color("6ff0e0"), 0.6 * (1.0 - wave) * smoothstep(0.0, 1.0, age)), 3.0)


func _draw_radius(cell: Vector2, radius: float) -> void:
	draw_arc((cell + Vector2.ONE / 2.0) * CELL, radius * CELL, 0, TAU, 64, Color("ffe08a"), 2.0)


func _draw_colonist(c: Colonist, color: Color) -> void:
	var center := c.previous_position.lerp(c.position, _blend) * CELL + Vector2(CELL, CELL) / 2.0
	var font := ThemeDB.fallback_font
	if not c.alive:
		draw_line(center + Vector2(0, -9), center + Vector2(0, 9), Color.WHITE_SMOKE, 3.0)
		draw_line(center + Vector2(-6, -3), center + Vector2(6, -3), Color.WHITE_SMOKE, 3.0)
	elif c.in_ship and c.is_sleeping() or c.is_researching():
		return  # à l'intérieur
	elif c.is_sleeping():
		draw_circle(center, 7, color.darkened(0.25))
		draw_string(font, center + Vector2(5, -6), "z z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	else:
		draw_circle(center + Vector2(0, 4), 9, Color(0.1, 0.1, 0.12))
		draw_circle(center + Vector2(0, 4), 7.5, color)
		draw_circle(center + Vector2(0, -6), 5.5, Color("f0d0b0"))
		if c.sulk_hours > 0:  # un petit nuage noir
			for offset: Vector2 in [Vector2(-6, -20), Vector2(0, -23), Vector2(6, -20)]:
				draw_circle(center + offset, 5, Color("3a3f49"))
		if c.carried_amount > 0:
			var item_colors := {&"wood": Color("8a5a35"), &"metal": Color("d9a05b"), &"food": Color("e0455e")}
			draw_rect(Rect2(center + Vector2(5, -1), Vector2(9, 9)), item_colors[c.carried_kind])


## De 0 (plein jour) à 1 (nuit noire).
func darkness() -> float:
	var hour := colony.hour()
	return maxf(smoothstep(19.0, 22.0, hour), 1.0 - smoothstep(5.0, 7.0, hour))


func _draw_night() -> void:
	var map := Rect2(Vector2.ZERO, colony.planet.map_size * CELL)
	var dark := darkness()
	# Teinte orangée, maximale au milieu de l'aube et du crépuscule.
	draw_rect(map, Color(1.0, 0.45, 0.15, dark * (1.0 - dark) * 0.7))
	draw_rect(map, Color(colony.planet.night_color, dark * 0.55))
	var storm := Color(0.45, 0.28, 0.14) if colony.planet.arid else Color(0.12, 0.16, 0.22)
	draw_rect(map, Color(storm, colony.storm_strength() * 0.45))
	if colony.planet.heat_per_hour > 0.0:  # lumière blanche au plus chaud de la journée
		var hour := colony.hour()
		var glare := smoothstep(10.5, 12.0, hour) * (1.0 - smoothstep(16.0, 17.5, hour))
		draw_rect(map, Color(1.0, 0.86, 0.55, glare * 0.16))
	draw_rect(map, Color(0.85, 0.9, 1.0, _flash * _flash * 0.22))
	if dark <= 0.0:
		return
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 700.0)
	var wreck_center := Vector2(colony.wreck_cell * CELL) + Vector2(Colony.WRECK_SIZE * CELL) / 2.0
	match colony.ship[1].condition:
		ShipSection.Condition.DAMAGED:
			_draw_glow(wreck_center, 130, Color(0.35, 0.75, 1.0, 0.4 * dark * pulse))
		ShipSection.Condition.REPAIRED:  # le camp est chauffé
			if _launch_msec < 0:
				_draw_glow(wreck_center, 260, Color(1.0, 0.75, 0.45, 0.5 * dark))
	for building in colony.buildings:
		if building.data and building.data.heat_radius > 0.0:
			_draw_glow((building.center() + Vector2.ONE / 2.0) * CELL, building.data.heat_radius * CELL * 0.8,
					Color(1.0, 0.6, 0.25, 0.55 * dark * pulse))
		if building.data and building.data.beds > 0:
			var center := Vector2(building.cell * CELL) + Vector2(building.size * CELL) / 2.0
			var strength := 0.6 if building.data.upgrade_to == null else 0.35
			_draw_glow(center + Vector2(0, 8), 90, Color(1.0, 0.7, 0.3, strength * dark))


func _draw_glow(center: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(_glow, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


func _make_glow() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Fumée qui s'échappe de l'épave.
func _add_smoke() -> void:
	_smoke = CPUParticles2D.new()
	var smoke := _smoke
	smoke.texture = _glow
	smoke.amount = 14
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.direction = Vector2(0.35, -1)
	smoke.spread = 12.0
	smoke.gravity = Vector2.ZERO
	smoke.initial_velocity_min = 14.0
	smoke.initial_velocity_max = 24.0
	smoke.scale_amount_min = 0.25
	smoke.scale_amount_max = 0.55
	var fade := Gradient.new()
	fade.set_color(0, Color(0.25, 0.25, 0.28, 0.5))
	fade.set_color(1, Color(0.45, 0.45, 0.5, 0.0))
	smoke.color_ramp = fade
	add_child(smoke)


func _add_fireflies() -> void:
	_fireflies = CPUParticles2D.new()
	_fireflies.texture = _glow
	_fireflies.emitting = false
	_fireflies.amount = 36
	_fireflies.lifetime = 5.0
	_fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_fireflies.gravity = Vector2.ZERO
	_fireflies.spread = 180.0
	_fireflies.initial_velocity_min = 5.0
	_fireflies.initial_velocity_max = 14.0
	_fireflies.scale_amount_min = 0.06
	_fireflies.scale_amount_max = 0.12
	var blink := Gradient.new()
	blink.set_color(0, Color(0.8, 1.0, 0.4, 0.0))
	blink.set_color(1, Color(0.8, 1.0, 0.4, 0.0))
	blink.add_point(0.35, Color(0.8, 1.0, 0.4, 0.95))
	blink.add_point(0.55, Color(0.8, 1.0, 0.4, 0.3))
	blink.add_point(0.75, Color(0.8, 1.0, 0.4, 0.9))
	_fireflies.color_ramp = blink
	add_child(_fireflies)


func _add_rain() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(0.75, 0.85, 1.0, 0.0))
	fade.set_color(1, Color(0.75, 0.85, 1.0, 0.55))
	var streak := GradientTexture2D.new()
	streak.gradient = fade
	streak.width = 22
	streak.height = 2
	_rain = CPUParticles2D.new()
	_rain.texture = streak
	_rain.emitting = false
	_rain.amount = 320
	_rain.lifetime = 0.9
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.direction = Vector2(-0.3, 1)
	_rain.spread = 2.0
	_rain.gravity = Vector2.ZERO
	_rain.initial_velocity_min = 750.0
	_rain.initial_velocity_max = 900.0
	# La texture est horizontale : on l'aligne sur la direction de chute.
	_rain.angle_min = -rad_to_deg(Vector2(-0.3, 1).angle())
	_rain.angle_max = _rain.angle_min
	add_child(_rain)


## Neige légère en permanence, bien plus rapide pendant une tempête.
func _add_snow() -> void:
	_snow = CPUParticles2D.new()
	_snow.texture = _glow
	_snow.amount = 220
	_snow.lifetime = 14.0
	_snow.preprocess = 14.0
	_snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_snow.direction = Vector2(-0.3, 1)
	_snow.spread = 14.0
	_snow.gravity = Vector2.ZERO
	_snow.initial_velocity_min = 42.0
	_snow.initial_velocity_max = 70.0
	_snow.scale_amount_min = 0.05
	_snow.scale_amount_max = 0.09
	_snow.color = Color(1, 1, 1, 0.9)
	_snow.visible = false
	add_child(_snow)
