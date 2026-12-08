class_name FurnitureItem
extends Node2D

var item_id: String
var display_name: String
var texture: Texture2D
var footprint: Vector2i
var base_footprint: Vector2i
var interaction_offsets: Dictionary
var seat_offsets: Array[Vector2] = []
var display_size: float
var movable := true
var rotation_index := 0
var rotation_textures: Array[Texture2D] = []
var visual_offset := Vector2.ZERO

func configure(
	new_id: String,
	new_name: String,
	new_texture: Texture2D,
	new_position: Vector2,
	new_footprint: Vector2i,
	new_interaction_offsets: Dictionary = {},
	new_display_size := 320.0,
) -> FurnitureItem:
	item_id = new_id
	display_name = new_name
	texture = new_texture
	position = new_position
	footprint = new_footprint
	interaction_offsets = new_interaction_offsets
	display_size = new_display_size
	base_footprint = new_footprint
	return self

func set_rotation_textures(new_textures: Array[Texture2D]) -> FurnitureItem:
	rotation_textures = new_textures
	if not rotation_textures.is_empty():
		texture = rotation_textures[rotation_index]
	return self

func can_rotate() -> bool:
	return rotation_textures.size() == 4

func set_rotation_index(new_index: int) -> void:
	rotation_index = posmod(new_index, 4)
	footprint = base_footprint if rotation_index % 2 == 0 else Vector2i(base_footprint.y, base_footprint.x)
	if can_rotate():
		texture = rotation_textures[rotation_index]

func rotate_clockwise() -> void:
	set_rotation_index(rotation_index + 1)

func contains_screen_point(screen_point: Vector2) -> bool:
	var half_width := display_size * 0.42
	var height := display_size * 0.72
	return Rect2(
		position + visual_offset + Vector2(-half_width, -height),
		Vector2(half_width * 2.0, height),
	).has_point(screen_point)

func interaction_point(kind: String) -> Vector2:
	return position + visual_offset + _rotated_offset(Vector2(interaction_offsets.get(kind, Vector2.ZERO)))

func set_seat_offsets(new_offsets: Array[Vector2]) -> FurnitureItem:
	seat_offsets = new_offsets
	return self

func set_visual_offset(new_offset: Vector2) -> FurnitureItem:
	visual_offset = new_offset
	return self

func seat_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for offset in seat_offsets:
		points.append(position + visual_offset + _rotated_offset(offset))
	return points

func _rotated_offset(offset: Vector2) -> Vector2:
	match rotation_index:
		1: offset = Vector2(offset.x, -offset.y)
		2: offset = Vector2(-offset.x, -offset.y)
		3: offset = Vector2(-offset.x, offset.y)
	return offset

func occupied_cells(grid_origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(footprint.y):
		for x in range(footprint.x):
			cells.append(grid_origin + Vector2i(x, y))
	return cells

func overlaps_at(other: FurnitureItem, own_grid: Vector2i, other_grid: Vector2i) -> bool:
	var other_cells := other.occupied_cells(other_grid)
	for cell in occupied_cells(own_grid):
		if cell in other_cells:
			return true
	return false
