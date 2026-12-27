class_name GameManager
extends Node2D

signal mark_count_changed(mark_count: int)
signal undo_count_changed(undo_count: int)
signal undo_availability_changed(available: bool)
signal undo_processed_changed(active: bool)
signal game_state_changed(game_state: GameState)
signal turn_changed(turn_count: int)
signal battle_time_changed(battle_time: int)
signal level_changed(level_title: String)
signal level_completed()
signal level_lost()
signal paused()
signal unpaused()

enum GameState {
	INIT = 0,
	START = 1,
	BATTLE = 2,
	GAME_OVER = 3,
	GAME_WIN = 4,
	PAUSE = 5,
}

var enemies_count: int = 0
var mark_count: int = 10
var battle_time: int = 0
var game_state: GameState
var map_generator: MapGenerator
var _prev_game_state: GameState
var _game_state_changing: bool = false
var _modifier_list: ModifiersList
var _character: Character

@onready var map: Map = $"../Map"
@onready var battle_timer: Timer = $"../BattleTimer"
@onready var turn_queue: TurnQueue = $TurnQueue
@onready var camera_controller: CameraController = $"../CameraController"
@onready var background: Sprite2D = $"../CameraController/Background"
@onready var environment_vfx: EnvironmentVFX = $"../CameraController/EnvironmentVFX"
@onready var cursor: CursorMap = $"../CursorMap"


func _ready():
	game_state = GameState.INIT
	turn_queue.turn_changed.connect(_on_turn_end)
	turn_queue.undo_started.connect(_on_undo_process_change.bind(true))
	turn_queue.undo_ended.connect(_on_undo_process_change.bind(false))
	map.cell_marked.connect(_on_cell_marked)
	map.cell_opened.connect(_on_cell_opened)


func _unhandled_input(event: InputEvent) -> void:
	if _is_input_available() == false:
		return

	if event.is_action_pressed("LeftMouseButton"):
		var global_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var cell_pos = map.get_cell_pos_from_global(global_pos)
		if cell_pos == Vector2i(-1, -1):
			return

		# populate map on first click and start turn 1 immediately
		if game_state == GameState.START:
			map_generator.populate_map(map, cell_pos)
			change_game_state(GameState.BATTLE)
		
		cell_pos = map.get_openable_cell_pos(global_pos)
		if cell_pos != Vector2i(-1, -1):
			var command = OpenCellCommand.new(map, cell_pos, _character)
			turn_queue.add_command(command)
			turn_queue.commit_turn()
	elif event.is_action_pressed("RightMouseButton"):
		if game_state != GameState.BATTLE:
			return

		var global_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var cell_pos = map.get_markable_cell_pos(global_pos)
		if cell_pos != Vector2i(-1, -1) and \
			(map.is_cell_marked(cell_pos) or 
			mark_count > 0):
				var command = MarkCellCommand.new(map, cell_pos)
				turn_queue.add_command(command)


func prepare_battle(level_info: LevelInfo, character: Character) -> void:
	_character = character
	if not _character.died.is_connected(_on_character_died):
		_character.died.connect(_on_character_died)
	if not _character.revived.is_connected(_on_character_revived):
		_character.revived.connect(_on_character_revived)

	#TODO collect modifiers from all sources
	_modifier_list = ModifiersList.new()
	_modifier_list.add_modifiers(level_info.get_modifiers_data())
	undo_availability_changed.emit(get_undo_status())
	undo_count_changed.emit(_character.get_undo_count())

	var cursor_lights = find_children("*", "CursorLight", true, false)
	for light in cursor_lights:
		light.queue_free()
	var modifier_dark_scene: ModifierDarkScene = _modifier_list.get_modifier_by_tag(ModifierBase.ModifierTag.DARK_SCENE)
	if modifier_dark_scene != null:
		var cursor_scene: CursorLight = modifier_dark_scene.cursor_scene.instantiate()
		add_child(cursor_scene)
		cursor_scene.light_size = modifier_dark_scene.light_size

	enemies_count = level_info.get_enemy_count()
	mark_count = enemies_count
	mark_count_changed.emit(mark_count)

	map_generator = level_info.map_generator
	map.set_mine_type(level_info.get_mine_type())
	map.set_modifiers(_modifier_list)
	environment_vfx.play(level_info.get_mine_type())
	map_generator.generate_empty_map(map, level_info.get_enemies_data(), _modifier_list, level_info.get_generation_seed())
	camera_controller.pos_limits = map.get_limits_global()
	camera_controller.calc_start_position()
	background.self_modulate = level_info.get_mine_type().background_color

	cursor.set_mine_type(level_info.get_mine_type())
	cursor.set_map(map)

	battle_timer.stop()
	battle_time = 0
	battle_time_changed.emit(battle_time)
	turn_queue.reset()
	level_changed.emit(level_info.title)


func change_game_state(new_state: GameState) -> void:
	if game_state == new_state:
		print("Already in state " + str(new_state))
		return

	if _game_state_changing:
		print("Try to break game state change")
		return

	_game_state_changing = true
	await exit_state(game_state)
	enter_state(new_state)
	_prev_game_state = game_state
	game_state = new_state
	game_state_changed.emit(game_state)
	print("State changed: " + str(_prev_game_state) + " -> " + str(new_state))
	_game_state_changing = false


func exit_state(state_exited: GameState) -> void:
	if state_exited == GameState.START:
		print("GameManager: first turn")
		battle_timer.start()
	if state_exited == GameState.PAUSE:
		map.start_show()
		await get_tree().create_timer(0.2).timeout
		battle_timer.paused = false
		unpaused.emit()
	if state_exited == GameState.GAME_OVER or state_exited == GameState.GAME_WIN:
		battle_timer.paused = false


func enter_state(new_state: GameState) -> void:
	if new_state == GameState.PAUSE:
		battle_timer.paused = true
		map.start_hide()
		paused.emit()
	if new_state == GameState.GAME_OVER: 
		battle_timer.paused = true
		print("GameManager: Level lost")
		if get_undo_status() == false:
			map.hide_top_board(0.2)
		level_lost.emit()
	if new_state == GameState.GAME_WIN:
		battle_timer.paused = true
		print("GameManager: Level completed")
		map.hide_top_board(0.2)
		level_completed.emit()


func enter_game_over() -> void:
	change_game_state(GameState.GAME_OVER)


func revert_game_over() -> void:
	#TODO maybe not needed in future
	print("Revert game lost")
	change_game_state(GameState.BATTLE)


func check_board_cleared() -> void:
	if map.is_board_cleared():
		change_game_state(GameState.GAME_WIN)


func pause() -> void:
	if game_state == GameState.GAME_OVER or \
		game_state == GameState.GAME_WIN:
		return
	if game_state == GameState.PAUSE:
		change_game_state(_prev_game_state)
	else:
		change_game_state(GameState.PAUSE)


func undo() -> void:
	if (game_state == GameState.BATTLE or \
	game_state == GameState.GAME_OVER ) and \
	get_undo_status() and \
	turn_queue.is_undo_possible() and \
	turn_queue.is_turn_processing == false:
		var undo_count = _character.get_undo_count()
		undo_count -= 1
		undo_count_changed.emit(undo_count)
		_character.set_undo_count(undo_count)
		turn_queue.undo(1)


func get_undo_status() -> bool:
	if _character.get_undo_count() <= 0 or \
	_modifier_list.get_modifier_by_tag(ModifierBase.ModifierTag.UNDO_BLOCKED):
		return false
	return true


func _on_battle_timer_timeout() -> void:
	battle_time += 1
	battle_time_changed.emit(battle_time)


func _on_cell_marked(value: bool) -> void:
	if value:
		mark_count -= 1
	else:
		mark_count += 1
	mark_count_changed.emit(mark_count)


func _on_cell_opened(cell_type: Map.CellType, opened_obj: Node = null) -> void:
	if cell_type != Map.CellType.ENEMY:
		# deferred so the win transition never runs inside command execution
		check_board_cleared.call_deferred()


func _on_character_died() -> void:
	enter_game_over()


func _on_character_revived() -> void:
	if game_state == GameState.GAME_OVER:
		revert_game_over()


func _on_turn_end(turn: int) -> void:
	turn_changed.emit(turn)


func _is_input_available() -> bool:
	if game_state == GameState.GAME_OVER or\
	game_state == GameState.GAME_WIN or\
	game_state == GameState.PAUSE or\
	game_state == GameState.INIT or\
	turn_queue.is_turn_processing:
		return false
	
	return true


func _on_undo_process_change(status: bool) -> void:
	undo_processed_changed.emit(status)
