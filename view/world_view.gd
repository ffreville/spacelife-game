extends Node2D
## Dessine la colonie avec des formes simples. Ne modifie jamais la simulation.

const CELL := 32
const COLONIST_COLORS: Array[Color] = [Color("f2c14e"), Color("5bc0eb"), Color("e87ea1"), Color("9bc53d")]

var colony: Colony
var preview := Rect2i()
var preview_ok := true

var _blend := 1.0
var _hovered := Vector2i(-1, -1)

@onready var ground: TileMapLayer = $Ground


func setup(new_colony: Colony) -> void:
	colony = new_colony
	ground.tile_set = _make_ground_tiles(colony.planet.ground_color)
	ground.clear()
	for y in colony.planet.map_size.y:
		for x in colony.planet.map_size.x:
			ground.set_cell(Vector2i(x, y), 0, Vector2i(randi() % 4, 0))


func refresh(blend: float) -> void:
	_blend = blend
	queue_redraw()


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
	for building in colony.buildings:
		_draw_building(building)
	for cell in colony.features:
		_draw_feature(cell, colony.features[cell])
	_draw_wreck()
	for cell in colony.marked:
		draw_rect(Rect2(cell * CELL, Vector2(CELL, CELL)).grow(-2), Color(1, 0.85, 0.3, 0.8), false, 2.0)
	for i in colony.colonists.size():
		_draw_colonist(colony.colonists[i], COLONIST_COLORS[i % COLONIST_COLORS.size()])
	_draw_night()
	if preview.has_area():
		var area := Rect2(preview.position * CELL, preview.size * CELL).intersection(
				Rect2(Vector2.ZERO, colony.planet.map_size * CELL))
		var color := Color("7ee081") if preview_ok else Color("ff6b5e")
		draw_rect(area, Color(color, 0.25))
		draw_rect(area, color, false, 2.0)


func _draw_feature(cell: Vector2i, feature: Colony.Feature) -> void:
	var center := Vector2(cell * CELL) + Vector2(CELL, CELL) / 2.0
	match feature:
		Colony.Feature.TREE:
			draw_rect(Rect2(center + Vector2(-3, 4), Vector2(6, 11)), Color("6b4a2f"))
			draw_circle(center + Vector2(0, -3), 12, Color("2f6b45"))
			draw_circle(center + Vector2(-3, -6), 6, Color("3f8557"))
		Colony.Feature.ROCK:
			draw_colored_polygon(PackedVector2Array([center + Vector2(-13, 10), center + Vector2(-9, -6),
				center + Vector2(1, -12), center + Vector2(12, -3), center + Vector2(13, 10)]), Color("7d8597"))
			draw_circle(center + Vector2(-2, 1), 3, Color("d9a05b"))
			draw_circle(center + Vector2(6, 5), 2, Color("d9a05b"))
		Colony.Feature.BUSH:
			draw_circle(center + Vector2(0, 2), 10, Color("5f8f3a"))
			if not colony.regrowing.has(cell):
				for offset: Vector2 in [Vector2(-5, 0), Vector2(4, -3), Vector2(1, 6)]:
					draw_circle(center + offset, 2.5, Color("e0455e"))


func _draw_wreck() -> void:
	var area := Rect2(colony.wreck_cell * CELL, Colony.WRECK_SIZE * CELL)
	draw_circle(area.get_center(), 74, Color(0.12, 0.1, 0.09, 0.45))
	var o := area.position
	draw_colored_polygon(PackedVector2Array([o + Vector2(4, 48), o + Vector2(34, 14), o + Vector2(108, 10),
		o + Vector2(124, 30), o + Vector2(118, 74), o + Vector2(36, 84)]), Color("aab4c3"))
	draw_colored_polygon(PackedVector2Array([o + Vector2(12, 48), o + Vector2(36, 26), o + Vector2(48, 48),
		o + Vector2(36, 70)]), Color("3d6f94"))
	draw_rect(Rect2(o + Vector2(62, 32), Vector2(40, 30)), Color("59616e"))
	draw_line(o + Vector2(56, 14), o + Vector2(70, 82), Color("59616e"), 3.0)
	draw_colored_polygon(PackedVector2Array([o + Vector2(84, 74), o + Vector2(114, 72), o + Vector2(124, 94)]),
		Color("c8553d"))


func _draw_building(building: Building) -> void:
	var area := Rect2(building.cell * CELL, building.size * CELL).grow(-3)
	if building.data:
		var color := building.data.color
		draw_rect(area, color.darkened(0.45))
		draw_colored_polygon(PackedVector2Array([area.position + Vector2(0, 26),
			area.position + Vector2(area.size.x / 2, 0), area.position + Vector2(area.size.x, 26)]), color)
		draw_rect(Rect2(area.position + Vector2(area.size.x / 2 - 7, 34), Vector2(14, 24)), color.darkened(0.7))
		if building.data.upgrade_to == null:
			for x: float in [6.0, 42.0]:
				draw_rect(Rect2(area.position + Vector2(x, 34), Vector2(10, 10)), Color("ffe08a"))
	if building.target:
		if building.data == null:
			draw_rect(area, Color(0.85, 0.75, 0.5, 0.25))
		draw_rect(area, Color("f0d58c"), false, 2.0)
		var bar := Rect2(area.position + Vector2(4, area.size.y - 10), Vector2(area.size.x - 8, 6))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * building.progress(), 6)), Color("f0d58c"))


func _draw_colonist(c: Colonist, color: Color) -> void:
	var center := c.previous_position.lerp(c.position, _blend) * CELL + Vector2(CELL, CELL) / 2.0
	var font := ThemeDB.fallback_font
	if not c.alive:
		draw_line(center + Vector2(0, -9), center + Vector2(0, 9), Color.WHITE_SMOKE, 3.0)
		draw_line(center + Vector2(-6, -3), center + Vector2(6, -3), Color.WHITE_SMOKE, 3.0)
	elif c.is_sleeping():
		draw_circle(center, 7, color.darkened(0.25))
		draw_string(font, center + Vector2(5, -6), "z z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	else:
		draw_circle(center + Vector2(0, 4), 9, Color(0.1, 0.1, 0.12))
		draw_circle(center + Vector2(0, 4), 7.5, color)
		draw_circle(center + Vector2(0, -6), 5.5, Color("f0d0b0"))
		if c.carried_amount > 0:
			var item_colors := {&"wood": Color("8a5a35"), &"metal": Color("d9a05b"), &"food": Color("e0455e")}
			draw_rect(Rect2(center + Vector2(5, -1), Vector2(9, 9)), item_colors[c.carried_kind])


func _draw_night() -> void:
	var hour := colony.hour()
	var darkness := 0.0
	if hour >= 19.0:
		darkness = minf((hour - 19.0) / 3.0, 1.0)
	elif hour < 7.0:
		darkness = minf((7.0 - hour) / 2.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, colony.planet.map_size * CELL), Color(colony.planet.night_color, darkness * 0.5))
