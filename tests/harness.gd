extends SceneTree
# Base de las pruebas: cualquier fallo termina el proceso con código 1.
# Cada prueba hereda de este script e implementa run().

var time_limit := 45.0
var _failures := 0
var _finished := false
var _started := Time.get_ticks_msec()
var _watcher := ErrorWatcher.new()


# Un assert o error de script aborta la función sin cerrar Godot.
# El vigilante los registra para que _process pueda terminar con fallo.
class ErrorWatcher extends Logger:
	var _mutex := Mutex.new()
	var _count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		_count += 1
		_mutex.unlock()

	func count() -> int:
		_mutex.lock()
		var value := _count
		_mutex.unlock()
		return value


func _initialize() -> void:
	OS.add_logger(_watcher)
	_execute.call_deferred()


func _execute() -> void:
	# Las pruebas usan los controles originales y no tocan los guardados por el jugador.
	load("res://controls.gd").path = ""
	load("res://settings.gd").path = ""
	await run()
	_finish()


func _process(_delta: float) -> bool:
	if not _finished:
		if _watcher.count() > 0:
			_finish()
		elif Time.get_ticks_msec() - _started > time_limit * 1000.0:
			_failures += 1
			print("FAIL: límite de %.0f s superado" % time_limit)
			_finish()
	return false


func run() -> void:
	check(false, "la prueba no implementa run()")


func check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: ", message)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	var errors := _watcher.count()
	OS.remove_logger(_watcher)
	if _failures == 0 and errors == 0:
		print("PASS")
		quit(0)
	else:
		print("FAIL: %d comprobaciones, %d errores" % [_failures, errors])
		quit(1)
