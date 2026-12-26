class_name OpenCellsCommand
extends Command


var _character: Character
var _game_manager: GameManager
var cell_positions: Array[Vector2i]
var map: Map


func _init(map_ref: Map, position: Vector2i, character: Character, game_manager_ref: GameManager) -> void:
	super()
	map = map_ref
	_character = character
	_game_manager = game_manager_ref
	cell_positions = [position]


func execute() -> Array[Command]:
	var clicked_pos: Vector2i = cell_positions[0]
	var opened_cells = map.open_cell(clicked_pos)
	cell_positions = opened_cells

	var follow_ups: Array[Command] = []
	if map.get_cell_type(clicked_pos) == Map.CellType.ENEMY:
		var enemy: Enemy = map.get_enemy_at(clicked_pos)
		follow_ups.append(EnemyEnteredCommand.new(_character, enemy, _game_manager))
	return follow_ups


func undo() -> void:
	for pos in cell_positions:
		map.close_cell(pos)
