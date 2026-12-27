class_name OpenCellCommand
extends Command


var map: Map
var _cell_pos: Vector2i
var _character: Character
var opened_positions: Array[Vector2i] = []
var _damage: int = 0


func _init(map_ref: Map, cell_pos: Vector2i, character: Character) -> void:
	super()
	map = map_ref
	_cell_pos = cell_pos
	_character = character


func execute() -> void:
	opened_positions = map.open_cell(_cell_pos)
	if map.get_cell_type(_cell_pos) == Map.CellType.ENEMY:
		var enemy: Enemy = map.get_enemy_at(_cell_pos)
		_damage = enemy.get_damage()
		# If the hit is fatal, Character emits "died" and GameManager reacts.
		# If undo restores hp above zero, Character emits "revived" the same way.
		_character.take_damage(_damage)


func undo() -> void:
	if _damage > 0:
		_character.restore_hp(_damage)
	for pos in opened_positions:
		map.close_cell(pos)