class_name TurnQueue
extends Node

signal turn_changed(current_turn: int)
signal undo_started()
signal undo_ended()

var turn_queue: Array[TurnData]
var current_turn: int
var turn_commands: Array[Command]
var is_turn_processing: bool = false

# there is small chance that turn can be reset in undo or _run while they wait for coroutines
# use simple counter to identify if our process is outdated
var reset_count: int = 0

# Commands requested while the queue is busy (executing or undoing) are
# buffered here and run (in request order) once the current operation ends.
var _pending_commands: Array[Command] = []


func _init() -> void:
	turn_queue = []
	current_turn = 0


func add_command(command: Command) -> void:
	print("TurnQueue: add command started")
	if is_turn_processing:
		_pending_commands.append(command)
		return

	is_turn_processing = true
	_run(command)
	_drain_pending()
	is_turn_processing = false
	print("TurnQueue: Add command ended")


func _run(command: Command) -> void:
	var follow_ups: Array[Command] = command.execute()
	turn_commands.append(command)

	# Follow-ups returned by execute() are buffered and run in the same
	# turn, right after the command that produced them.
	for follow_up in follow_ups:
		_pending_commands.append(follow_up)

	if command is EndTurnCommand:
		print("TurnQueue: end turn. Commands at turn: " + str(turn_commands.size()))
		var turn_data = TurnData.new(current_turn, turn_commands)
		turn_commands = []
		turn_queue.append(turn_data)
		current_turn += 1
		turn_changed.emit(current_turn)


func _drain_pending() -> void:
	if _pending_commands.size() > 0:
		print("TurnQueue: drain_pending")
	while _pending_commands.size() > 0:
		_run(_pending_commands.pop_front())


func reset() -> void:
	turn_queue.clear()
	turn_commands.clear()
	_pending_commands.clear()
	is_turn_processing = false
	current_turn = 0
	reset_count += 1
	turn_changed.emit(current_turn)


func undo(count: int) -> void:
	print('TurnQueue: undo. Turns to undo: ' + str(count))
	var current_reset_count = reset_count
	is_turn_processing = true
	var turn_pause = 0.2
	undo_started.emit()

	count = min(count, current_turn)

	while turn_commands.size() > 0 or count > 0:
		print('TurnQueue: undo turn ' + str(current_turn))
		for i in range(turn_commands.size() - 1, -1, -1):
			print('TurnQueue: undo command ' + str(i))
			turn_commands[i].undo()
			await get_tree().create_timer(turn_pause).timeout
			if current_reset_count != reset_count:
				# all info is outdated and reset already
				assert(current_reset_count == reset_count, "TurnQueue: reset is called during undo processing")
				print("ERROR: TurnQueue reset is called during undo processing")
				return
		turn_commands.clear()

		if count > 0:
			turn_commands = turn_queue[current_turn - 1].commands
			count -= 1
			current_turn -= 1
			turn_changed.emit(current_turn)

	turn_queue.resize(current_turn)
	# Commands requested during an undo are not expected to happen.
	# Assert to notice it during development, then discard so the
	# late request never lands on the already-reverted board.
	assert(_pending_commands.size() == 0, "TurnQueue: command requested during undo - decide intended behavior (run late vs discard)")
	_pending_commands.clear()
	is_turn_processing = false
	undo_ended.emit()


func is_undo_possible() -> bool:
	if turn_queue.size() > 0 or turn_commands.size() > 0:
		return true
	return false
