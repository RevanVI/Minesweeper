class_name TopLayer
extends TileMapLayer

@export_exp_easing var fade_out_ease: float

var _cells_to_fade_out: Dictionary[Vector2i, CellFadeData] = { }

var _rng: RandomNumberGenerator


func _ready() -> void:
	_rng = RandomNumberGenerator.new()


func _process(delta: float) -> void:
	_cleanup_cells()

	if _cells_to_fade_out.is_empty():
		return
	for cell_coords in _cells_to_fade_out:
		var current_time: float = _cells_to_fade_out[cell_coords].time_left
		var target_time = maxf(current_time - _cells_to_fade_out[cell_coords].ease_out_speed * delta, 0)
		_cells_to_fade_out[cell_coords].time_left = target_time

	if len(_cells_to_fade_out) != 0:
		notify_runtime_tile_data_update()


func reset_layer() -> void:
	_cells_to_fade_out.clear()
	clear()


func add_cells_to_fade_out(cells: Array[Vector2i]) -> void:
	for i in cells:
		if i in _cells_to_fade_out:
			continue
		_cells_to_fade_out[i] = CellFadeData.new(1.0, _rng.randf_range(-1.5, -3), _rng.randf_range(1.0, 2.0))


func _use_tile_data_runtime_update(coords: Vector2i) -> bool:
	# this method will be called on every cell in tile map layer
	if coords in _cells_to_fade_out:
		return true
	return false


func _tile_data_runtime_update(coords: Vector2i, tile_data: TileData) -> void:
	# each tile_data here is unique so we can simple edit its values
	if coords not in _cells_to_fade_out:
		return
	var applied_alpha = clamp(ease(_cells_to_fade_out[coords].time_left, _cells_to_fade_out[coords].ease_out_factor), 0.0, 1.0)
	tile_data.modulate.a = applied_alpha


func _cleanup_cells() -> void:
	for i in _cells_to_fade_out.keys():
		if _cells_to_fade_out[i].time_left <= 0:
			_cells_to_fade_out.erase(i)
			erase_cell(i)


func close_cells(cells: Array[Vector2i], tile: Vector2i) -> void:
	for i in cells:
		_cells_to_fade_out.erase(i)
		# erase cell to clean up its tile data values
		erase_cell(i)
		set_cell(i, 0, tile)


class CellFadeData:
	var time_left: float
	var ease_out_factor: float
	var ease_out_speed: float

	func _init(
			i_time_left: float = 1.0,
			i_ease_out_factor: float = -2.0,
			i_ease_out_speed: float = 1.5,
	) -> void:
		time_left = i_time_left
		ease_out_factor = i_ease_out_factor
		ease_out_speed = i_ease_out_speed