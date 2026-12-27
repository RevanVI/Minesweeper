class_name Map
extends Node2D

signal cell_opened(cell_type: CellType, open_obj: Node)
signal cell_closed(pos)
signal cell_marked(value: bool)

enum CellType {
	EMPTY = 0,
	ENEMY = 1,
	LOOT = 2,
	ERROR = 99,
}


#Tileset data
#TODO: potentially move it somewhere?
const ENEMY_COLLECTION_ID = 1

var _empty_cell_row: int = 0
var _empty_cell_tiles: Array[Vector2i]
var _empty_tiles_weights: Array[float]
var _numbered_tiles_row: int = 1
var _numbered_tiles: Array[Vector2i]
var _closed_tile: Vector2i = Vector2i(0, 2)
var _mark_tile: Vector2i = Vector2i(1, 2)
var _hidden_tile: Vector2i = Vector2i(3, 2)

var size: Vector2i = Vector2i(0, 0)
var _directions: Array[Vector2i] = []
var _enemies_collection: Dictionary[PackedScene, int] = { }
var _enemies_on_map: Dictionary[Vector2i, Enemy] = { }
var _enemies_to_update: Dictionary[Vector2i, PackedScene] = { }
var _map_data: Array[Array]
var _modifier_list: ModifiersList
# Running count of opened safe cells and the total number of safe cells.
# Used for an O(1) win check instead of scanning the whole board.
var _opened_safe_cells: int = 0
var _safe_cells: int = 0
var _rng: RandomNumberGenerator
var _env_effects: Array[Node] = []
var _mine_type: MineType


@onready var board: TileMapLayer = $Board
@onready var top_board: TopLayer = $Cells
@onready var environment_color: CanvasModulate = $EnvironmentColor


func _ready() -> void:
	_build_directions()
	_build_tileset_coords()


func set_map_data(map_data: Array[Array]) -> void:
	_map_data = map_data


func set_modifiers(modifiers: ModifiersList) -> void:
	_modifier_list = modifiers

	var darkened_mode: ModifierDarkScene = _modifier_list.get_modifier_by_tag(ModifierBase.ModifierTag.DARK_SCENE)
	if darkened_mode:
		environment_color.color = darkened_mode.dark_color
	else:
		environment_color.color = _mine_type.ambient_color


func set_mine_type(mine_type: MineType, screen_effects_attach_node: Node2D) -> void:
	_mine_type = mine_type
	board.tile_set = mine_type.tile_set
	top_board.tile_set = mine_type.tile_set
	_build_tileset_coords()

	# clean up old effect before
	for effect in _env_effects:
		effect.queue_free()
	_env_effects = []
	for item in mine_type.screen_effects:
		var vfx_node = item.instantiate()
		_env_effects.append(vfx_node)
		screen_effects_attach_node.add_child(vfx_node)
	
	environment_color.color = mine_type.ambient_color
	if _modifier_list == null:
		return
	var darkened_mode: ModifierDarkScene = _modifier_list.get_modifier_by_tag(ModifierBase.ModifierTag.DARK_SCENE)
	if darkened_mode:
		environment_color.color = darkened_mode.dark_color


func reset_map_data() -> void:
	# Clears all map data (enemy count, object placement, current state in game)
	top_board.clear()
	board.clear()
	_enemies_collection = { }
	_enemies_on_map = { }
	_enemies_to_update = { }
	_opened_safe_cells = 0
	_safe_cells = 0
	top_board.modulate.a = 1
	board.modulate.a = 1
	_map_data = []


func update_visual_map(gen_seed: int = -1) -> void:
	_rng = RandomNumberGenerator.new()
	if gen_seed != -1:
		_rng.seed = gen_seed
	else:
		_rng.seed = randi()

	top_board.reset_layer()
	top_board.clear()
	board.clear()
	for x in range(size.x):
		for y in range(size.y):
			var tile_data: MapTileData = _map_data[x][y]
			var pos: Vector2i = Vector2i(x, y)

			if not tile_data.playable:
				#TODO place some non playable tiles?
				continue

			if not tile_data.opened:
				top_board.set_cell(pos, 0, _closed_tile)
			if tile_data.marked:
				top_board.set_cell(pos, 0, _mark_tile)
			_set_number_tile(pos, tile_data.enemies_count)



func _set_number_tile(pos: Vector2i, count: int) -> void:
	var hide_modifier: ModifierHiddenCells = null
	if _modifier_list:
		hide_modifier = _modifier_list.get_modifier_by_tag(ModifierBase.ModifierTag.HIDE_CELLS)
	if hide_modifier and count in hide_modifier.hidden_values:
		board.set_cell(pos, 0, _hidden_tile)
	else:
		var tile_coords: Vector2i
		assert(count < 8, "Map: tried to set enemy count to " + str(count))
		if count == 0:
			tile_coords = _empty_cell_tiles[_rng.rand_weighted(_empty_tiles_weights)]
		else:
			tile_coords = _numbered_tiles[count - 1]
		board.set_cell(pos, 0, tile_coords)


func reset_enemies() -> void:
	for x in range(size.x):
		for y in range(size.y):
			if _map_data[x][y].playable == false:
				continue
			
			_map_data[x][y].enemies_count = 0			
			if  _map_data[x][y].type == CellType.ENEMY or \
			_map_data[x][y].type == CellType.EMPTY:
				_map_data[x][y].type = CellType.EMPTY
				_set_number_tile(Vector2i(x, y), 0)			

	_enemies_on_map.clear()
	_enemies_to_update.clear()

	# for now this function is not supposed to be run after game start
	assert(_opened_safe_cells == 0)


func get_limits_global() -> Rect2:
	var tile_limits: Rect2i = board.get_used_rect()

	var start_pos: Vector2 = board.map_to_local(tile_limits.position)
	start_pos = to_global(start_pos) - Vector2(board.tile_set.tile_size)
	var end_pos: Vector2 = board.map_to_local(tile_limits.end)
	end_pos = to_global(end_pos)
	var limit_size: Vector2 = Vector2(end_pos - start_pos)
	var global_limits: Rect2 = Rect2(start_pos, limit_size)
	return global_limits


func get_playable_cells_count() -> int:
	var playable_cells: int = 0
	for x in range(size.x):
		for y in range(size.y):
			if _map_data[x][y].playable:
				playable_cells += 1
	return playable_cells


func get_closed_cells_count() -> int:
	var closed_cells_count = get_closed_cells().size()
	return closed_cells_count


func get_closed_cells() -> Array[Vector2i]:
	var closed_cells: Array[Vector2i] = []
	for x in range(size.x):
		for y in range(size.y):
			if _map_data[x][y].playable and _map_data[x][y].opened == false:
				closed_cells.append(Vector2i(x, y))
	return closed_cells


func get_empty_cells() -> Array[Vector2i]:
	var empty_cells: Array[Vector2i] = []
	for x in range(size.x):
		for y in range(size.y):
			if _map_data[x][y].playable and _map_data[x][y].type == CellType.EMPTY:
				empty_cells.append(Vector2i(x, y))
	return empty_cells


func get_enemies_cells() -> Array[Vector2i]:
	var enemies_cells = _enemies_on_map.keys()
	return enemies_cells


func get_enemy_at(pos: Vector2i) -> Enemy:
	return _enemies_on_map.get(pos)


func is_board_cleared() -> bool:
	return _safe_cells > 0 and _opened_safe_cells == _safe_cells


func compute_safe_cells_count() -> void:
	_safe_cells = 0
	for x in range(size.x):
		for y in range(size.y):
			var cell_data: MapTileData = _map_data[x][y]
			if cell_data.playable and cell_data.type != CellType.ENEMY:
				_safe_cells += 1


func get_cell_pos_from_global(global_pos: Vector2) -> Vector2i:
	var cell_pos = top_board.local_to_map(top_board.to_local(global_pos))
	if is_pos_playable(cell_pos):
		return cell_pos
	return Vector2i(-1, -1)


func get_cell_type(pos: Vector2i) -> CellType:
	if is_pos_playable(pos):
		return _map_data[pos.x][pos.y].type
	return CellType.ERROR



func get_neighbour_cells(pos: Vector2i, closed_unmarked_only: bool = false) -> Array[Vector2i]:
	var neighbours: Array[Vector2i] = []
	for dir in _directions:
		var new_pos = pos + dir

		if new_pos.x < 0 or new_pos.x >= size.x or \
		new_pos.y < 0 or new_pos.y >= size.y:
			continue

		var cell_data: MapTileData = _map_data[new_pos.x][new_pos.y]
		if cell_data.playable == false:
			continue

		if closed_unmarked_only and not (cell_data.opened == false and cell_data.marked == false):
			continue

		neighbours.append(new_pos)

	return neighbours


func get_empty_neighbour_cells(pos: Vector2i) -> Array[Vector2i]:
	var neighbours: Array[Vector2i] = []
	for dir in _directions:
		var new_pos = pos + dir

		if new_pos.x < 0 or new_pos.x >= size.x or \
		new_pos.y < 0 or new_pos.y >= size.y:
			continue

		if _map_data[new_pos.x][new_pos.y].playable == false:
			continue

		if _map_data[new_pos.x][new_pos.y].type == CellType.EMPTY:
			neighbours.append(new_pos)

	return neighbours


func is_pos_playable(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= size.x or \
	pos.y < 0 or pos.y >= size.y:
		return false
	var cell_data: MapTileData = _map_data[pos.x][pos.y]
	return cell_data.playable


func is_cell_empty(pos: Vector2i) -> bool:
	if is_pos_playable(pos):
		return _map_data[pos.x][pos.y].type == CellType.EMPTY
	return false


func is_cell_marked(pos: Vector2i) -> bool:
	if is_pos_playable(pos) == false:
		return false

	var cell_data: MapTileData = _map_data[pos.x][pos.y]
	return cell_data.marked


func get_openable_cell_pos(global_pos: Vector2) -> Vector2i:
	var cell_pos = top_board.local_to_map(top_board.to_local(global_pos))
	if is_pos_playable(cell_pos) and \
	_map_data[cell_pos.x][cell_pos.y].opened == false and \
	_map_data[cell_pos.x][cell_pos.y].marked == false:
		return cell_pos
	return Vector2i(-1, -1)


func open_cell(pos: Vector2i) -> Array[Vector2i]:
	print("Map: open cell: " + str(pos))
	if is_pos_playable(pos) == false:
		print("Map: tried to open incorrect cell")
		return []

	var opened_cells: Array[Vector2i] = []
	var cell_data: MapTileData = _map_data[pos.x][pos.y]
	if cell_data.opened == false:
		cell_data.opened = true
		top_board.add_cells_to_fade_out([pos])
		opened_cells.append(pos)
		#print("Map: top_board opened: " + str(opened_cells))
		if cell_data.type == CellType.ENEMY:
			var enemy: Enemy = _enemies_on_map.get(pos)
			assert(enemy != null, "Map: enemy cell opened without spawned enemy at " + str(pos))
			cell_opened.emit(cell_data.type, enemy)
		else:
			_opened_safe_cells += 1
			if cell_data.enemies_count == 0:
				var res = reveal_empty_neighbours(pos)
				opened_cells.append_array(res)
			cell_opened.emit(cell_data.type, null)
	return opened_cells


func close_cell(pos: Vector2i) -> void:
	print("Map: close cell: " + str(pos))
	if is_pos_playable(pos) == false:
		print("Map: tried to close incorrect cell")
		return

	var cell_data: MapTileData = _map_data[pos.x][pos.y]
	if cell_data.opened:
		if cell_data.type != CellType.ENEMY:
			_opened_safe_cells -= 1
		cell_data.opened = false
		top_board.close_cells([pos], _closed_tile)
		cell_closed.emit(pos)


func reveal_empty_neighbours(pos: Vector2i) -> Array[Vector2i]:
	var opened_cells: Array[Vector2i] = []
	var stack: Array[Vector2i] = []
	stack.append_array(get_neighbour_cells(pos, true))

	while stack.is_empty() == false:
		var cur_cell = stack.pop_back()
		var cell_data: MapTileData = _map_data[cur_cell.x][cur_cell.y]
		if cell_data.opened:
			continue
		assert(cell_data.type != CellType.ENEMY, "Map: tried to reveal enemy tile as empty neighbour")
		if (cell_data.type == CellType.ENEMY):
			continue
		cell_data.opened = true
		top_board.add_cells_to_fade_out([cur_cell])
		opened_cells.append(cur_cell)
		_opened_safe_cells += 1
		if cell_data.enemies_count == 0:
			var neighbour_cells = get_neighbour_cells(cur_cell, true)
			stack.append_array(neighbour_cells)

	return opened_cells


func get_markable_cell_pos(global_pos: Vector2) -> Vector2i:
	var cell_pos = top_board.local_to_map(top_board.to_local(global_pos))
	if is_pos_playable(cell_pos) and _map_data[cell_pos.x][cell_pos.y].opened == false:
		return cell_pos
	return Vector2i(-1, -1)


func mark_cell(pos: Vector2i) -> void:
	print("Map: mark cell: " + str(pos))
	if is_pos_playable(pos) == false:
		print("Map: tried to mark incorrect cell")
		return

	var cell_data: MapTileData = _map_data[pos.x][pos.y]
	if cell_data.opened == true:
		return

	if cell_data.marked == false:
		print("Cell marked: " + str(pos))
		cell_data.marked = true
		top_board.set_cell(pos, 0, _mark_tile)
		cell_marked.emit(true)
	elif cell_data.marked == true:
		print("Cell unmarked: " + str(pos))
		cell_data.marked = false
		top_board.close_cells([pos], _closed_tile)
		cell_marked.emit(false)


func start_hide() -> void:
	var final_color = modulate
	final_color.a = 0
	var tween = create_tween()
	tween.tween_property(board, "modulate", final_color, 0.1)
	tween.tween_property(top_board, "modulate", final_color, 0.2)
	tween.play()


func hide_top_board(anim_time: float = 0) -> void:
	var final_color = modulate
	final_color.a = 0
	var tween = create_tween()
	tween.tween_property(top_board, "modulate", final_color, anim_time)


func start_show() -> void:
	var final_color = modulate
	final_color.a = 1
	var tween = create_tween()
	tween.tween_property(top_board, "modulate", final_color, 0.1)
	tween.tween_property(board, "modulate", final_color, 0.2)
	tween.play()


func create_enemy_collection(enemies: Array[PackedScene]) -> void:
	_enemies_collection.clear()
	var enemy_scene_collection = board.tile_set.get_source(ENEMY_COLLECTION_ID) \
	as TileSetScenesCollectionSource
	for enemy_scene in enemies:
		var new_id = enemy_scene_collection.create_scene_tile(enemy_scene)
		_enemies_collection[enemy_scene] = new_id


func add_enemy(pos: Vector2i, enemy_scene: PackedScene) -> void:
	# Data only: scene tiles are spawned later in one batch by update_enemies().
	_enemies_to_update[pos] = enemy_scene
	_map_data[pos.x][pos.y].type = CellType.ENEMY

	var neighbours: Array[Vector2i] = get_neighbour_cells(pos)
	for neighbour in neighbours:
		var data = _map_data[neighbour.x][neighbour.y]
		if data.type == CellType.EMPTY:
			data.enemies_count += 1

			#TODO: should it be here?
			_set_number_tile(neighbour, data.enemies_count)


func update_enemies() -> void:
	for pos in _enemies_to_update:
		var enemy_scene: PackedScene = _enemies_to_update[pos]
		var enemy_collection_id: int = _enemies_collection[enemy_scene]
		board.set_cell(pos, ENEMY_COLLECTION_ID, Vector2i(0, 0), enemy_collection_id)

	# tilemap updates at the end of the frame
	# this means that _ready() on spawned scene will be called only then
	# we need to store refs to spawned scenes so force tilemap update with update_internals()
	board.update_internals()

	for pos in _enemies_to_update:
		var tile_pos: Vector2 = board.map_to_local(pos)
		var enemy: Enemy = null
		for candidate in board.get_children():
			if candidate is Enemy and candidate.position.distance_to(tile_pos) < 0.5:
				enemy = candidate
				break
		assert(enemy != null, "Map: no spawned enemy found for cell " + str(pos))
		_enemies_on_map[pos] = enemy

	_enemies_to_update.clear()


func _build_directions() -> void:
	_directions.clear()
	for x in range(-1, 2):
		for y in range(-1, 2):
			if x != 0 or y != 0:
				_directions.append(Vector2i(x, y))


func _build_tileset_coords() -> void:
	_empty_cell_tiles.clear()
	_empty_tiles_weights.clear()
	_numbered_tiles.clear()
	var atlas_source: TileSetAtlasSource = board.tile_set.get_source(0)

	var ind: int = 0
	var has_tile: bool = atlas_source.has_tile(Vector2i(ind, _empty_cell_row))
	assert(has_tile)
	
	while has_tile:
		_empty_cell_tiles.append(Vector2i(ind, _empty_cell_row))
		var tile_data: TileData = atlas_source.get_tile_data(Vector2i(ind, _empty_cell_row), 0)
		var prob_value: float = tile_data.get_custom_data("probability")
		assert(prob_value > 0)
		_empty_tiles_weights.append(prob_value)
		ind += 1
		has_tile = atlas_source.has_tile(Vector2i(ind, _empty_cell_row))

	for i in range(0, 7):
		assert(atlas_source.has_tile(Vector2i(i, _numbered_tiles_row)))
		_numbered_tiles.append(Vector2i(i, _numbered_tiles_row))


class MapTileData:
	var playable: bool
	var opened: bool
	var marked: bool
	var enemies_count: int
	var type: CellType
	var effects: Array[int]


	func _init(
			i_playable: bool = true,
			i_opened: bool = false,
			i_marked: bool = false,
			i_enemis_count: int = 0,
			i_type: CellType = CellType.EMPTY,
			i_effects: Array[int] = [],
	) -> void:
		playable = i_playable
		opened = i_opened
		marked = i_marked
		enemies_count = i_enemis_count
		type = i_type
		effects = i_effects
