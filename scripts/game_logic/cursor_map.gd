class_name CursorMap
extends Node2D

var _map: Map
var _last_cursor_pos: Vector2i = Vector2i(-1, -1)

@onready var cursor_layer: TileMapLayer = $Cursor

# tileset coords
# strictly hardcoded for now
var _cursor_tile: Vector2i = Vector2i(0, 3)

func _unhandled_input(__event: InputEvent) -> void:
	var global_pos: Vector2 = get_global_mouse_position()
	var map_pos: Vector2i = _map.get_cell_pos_from_global(global_pos)

	if map_pos == _last_cursor_pos:
		return
	cursor_layer.clear()
	if map_pos != Vector2i(-1, -1):
		
		cursor_layer.set_cell(map_pos, 0, _cursor_tile)
		_last_cursor_pos = map_pos
	else:
		_last_cursor_pos = Vector2i(-1, -1)


func set_mine_type(mine_type: MineType):
	cursor_layer.tile_set = mine_type.tile_set


func set_map(map: Map) -> void:
	_map = map
	cursor_layer.clear()
	_last_cursor_pos = Vector2i(-1, -1)
