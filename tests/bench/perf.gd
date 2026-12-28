extends Node
# Perfil del ejecutable exportado. tests/bench/perf.sh lo carga como autoload
# mediante override.cfg, sin modificar el juego ni su PCK.
#   -- libre    un tick por fotograma, sin VSync ni límite de FPS
#   -- real     tiempo real, con el VSync del juego
const TICK := 1.0 / 60.0
const BUDGET := 1000.0 / 60.0
const WARMUP := 30

var _game: Node
var _mode := "libre"
var _samples := {}
var _order := []
var _first := []
var _last := 0
var _frames := 0
var _sim_usec := 0
var _view_usec := 0
var _ticks := 0


func _ready() -> void:
	process_priority = 100
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_mode = args[0]
	if _mode == "libre":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().process_frame
	await get_tree().process_frame
	_game = get_tree().current_scene
	_game.set_physics_process(false)
	# Un mando o una tecla en la ventana cambiaría de personaje y de carrera.
	_game.set_process_input(false)
	_game.set_process_unhandled_input(false)
	_game.set_process_unhandled_key_input(false)
	_game.selected = 0
	_game.difficulty = _game.Race.Ai.NORMAL
	_game.effects.set_muted(true)
	_game.restart("racing")


func _physics_process(_delta: float) -> void:
	if _game and _mode == "real" and _game.phase == "racing":
		_tick()


func _tick() -> void:
	var sim = _game.race
	var start := Time.get_ticks_usec()
	_game.advance(TICK, sim._ai(0, sim.racers[0].distance))
	var middle := Time.get_ticks_usec()
	_game.clock += TICK
	_game.update_view(TICK)
	_sim_usec += middle - start
	_view_usec += Time.get_ticks_usec() - middle
	_ticks += 1


func _process(_delta: float) -> void:
	if not _game:
		return
	if not _game.focused or _game.phase == "paused":
		push_error("Perfil interrumpido al perder el foco. Repite la prueba con la ventana activa.")
		_game = null
		get_tree().quit(1)
		return
	var now := Time.get_ticks_usec()
	if _last > 0:
		_record((now - _last) / 1000.0)
	_last = now
	if _game.phase == "results":
		_report()
		get_tree().quit()
		_game = null
	elif _mode == "libre":
		_tick()


func _record(milliseconds: float) -> void:
	_frames += 1
	if _frames <= WARMUP:
		_first.append(milliseconds)
		return
	var zone: String = _game.track.zone_at(_game.race.racers[0].distance)
	if not _samples.has(zone):
		_samples[zone] = {"ms": [], "cpu": [], "gpu": [], "draws": 0, "primitives": 0}
		_order.append(zone)
	var rid := get_viewport().get_viewport_rid()
	var data: Dictionary = _samples[zone]
	data.ms.append(milliseconds)
	data.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	data.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	data.draws = maxi(data.draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	data.primitives = maxi(data.primitives, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))


func _pick(values: Array, portion: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * portion)]


func _report() -> void:
	var total := {"ms": [], "cpu": [], "gpu": [], "draws": 0, "primitives": 0}
	print("\nModo: %s. Build: %s. Ventana: %s. VSync: %d. Pantalla: %.0f Hz." % [_mode,
		"depuración" if OS.is_debug_build() else "release", get_window().size,
		DisplayServer.window_get_vsync_mode(), DisplayServer.screen_get_refresh_rate()])
	print("CPU: %s. GPU: %s, %s. Corredores: %d." % [OS.get_processor_name().strip_edges(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		_game.race.racers.size()])
	print("Personaje: %d. Dificultad: %d. Semilla: %d. Ticks: %d." % [
		_game.race.racers[0].character, _game.race.difficulty, _game.race.rng_seed, _ticks])
	print("\n| Zona | Fotogramas | FPS medios | Mediana (ms) | p99 (ms) | Máximo (ms) | > 16,67 ms | Render CPU (ms) | Render GPU (ms) | Llamadas máx. | Primitivas máx. |")
	print("|---|---|---|---|---|---|---|---|---|---|---|")
	for zone in _order:
		var data: Dictionary = _samples[zone]
		_row(zone, data)
		for key in ["ms", "cpu", "gpu"]:
			total[key].append_array(data[key])
		total.draws = maxi(total.draws, data.draws)
		total.primitives = maxi(total.primitives, data.primitives)
	_row("total", total)
	print("\nPor tick: simulación %d us, vista %d us. Máximo en los %d primeros fotogramas: %.1f ms." % [
		_sim_usec / _ticks, _view_usec / _ticks, WARMUP, _first.max()])


func _row(label: String, data: Dictionary) -> void:
	var count: int = data.ms.size()
	var sum := 0.0
	var late := 0
	for value in data.ms:
		sum += value
		late += int(value > BUDGET)
	print("| %s | %d | %.0f | %.2f | %.2f | %.2f | %.2f %% | %.2f | %.2f | %d | %d |" % [label, count,
		1000.0 * count / sum, _pick(data.ms, 0.5), _pick(data.ms, 0.99), data.ms.max(),
		100.0 * late / count, _pick(data.cpu, 0.5), _pick(data.gpu, 0.5), data.draws, data.primitives])
