class_name EnemyEnteredCommand
extends Command

var _character: Character
var _enemy: Enemy
var _damage: int


func _init(character: Character, enemy: Enemy) -> void:
	super()
	_character = character
	assert(enemy is Enemy, "EnemyEnteredCommand: enemy parameter is not valid class")
	_enemy = enemy


func execute() -> Array[Command]:
	_damage = _enemy.get_damage()
	_character.take_damage(_damage)
	return []


func undo() -> void:
	_character.restore_hp(_damage)
