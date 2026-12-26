class_name EnemyEnteredCommand
extends Command

var _character: Character
var _enemy: Enemy
var _game_manager: GameManager
var _damage: int


func _init(character: Character, enemy: Enemy, game_manager_ref: GameManager) -> void:
	super()
	_character = character
	assert(enemy is Enemy, "EnemyEnteredCommand: enemy parameter is not valid class")
	_enemy = enemy
	_game_manager = game_manager_ref


func execute() -> Array[Command]:
	_damage = _enemy.get_damage()
	var fatal: bool = _character.take_damage(_damage)
	if fatal:
		var game_over: GameOverCommand = GameOverCommand.new()
		game_over.game_over_callback = Callable(_game_manager, "enter_game_over")
		game_over.undo_callback = Callable(_game_manager, "revert_game_over")
		return [game_over]
	return []


func undo() -> void:
	_character.restore_hp(_damage)
