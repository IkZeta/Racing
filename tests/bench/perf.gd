extends Node
# Perfil del ejecutable exportado. tests/bench/perf.sh lo carga como autoload
# mediante override.cfg, sin modificar el juego ni su PCK.
#   -- libre    un tick por fotograma, sin VSync ni límite de FPS
#   -- real     tiempo real, con el VSync del juego
#   -- inicio   como libre, pero solo los primeros segundos de carrera
#   -- vuelta   como libre, pero solo la primera vuelta
# Con --sin=hud,Asphalt,FlowerBanks oculta esas partes para medir lo que cuestan:
# hud, corredores, estelas, sombras o el nombre de una malla de la pista.
const TICK := 1.0 / 60.0
const BUDGET := 1000.0 / 60.0
const WARMUP := 30
const START_TICKS := 300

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
var _loaded := 0
# Fotogramas en que un rival pasa a translúcido. "solo": ningún otro lo estaba.
var _fades := {"solo": [], "acompañado": []}
var _fade_ticked := ""
var _fade_drawn := ""
var _worst := []
var _hidden := PackedStringArray()


func _ready() -> void:
	process_priority = 100
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_mode = args[0]
	if _mode != "real":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().process_frame
	await get_tree().process_frame
	_loaded = Time.get_ticks_msec()
	_game = get_tree().current_scene
	if "folder" in _game:
		_game.folder = ""
	_game.set_physics_process(false)
	# Un mando o una tecla en la ventana cambiaría de personaje y de carrera.
	_game.set_process_input(false)
	_game.set_process_unhandled_input(false)
	_game.set_process_unhandled_key_input(false)
	_game.selected = 0
	_game.difficulty = _game.Race.Ai.NORMAL
	_game.effects.set_muted(true)
	_game.restart("racing")
	for argument in args:
		if argument.begins_with("--sin="):
			_hidden = argument.trim_prefix("--sin=").split(",", false)
	_hide()


func _hide() -> void:
	for part in _hidden:
		match part:
			"hud": _game.ui.hide()
			"corredores":
				for actor in _game.actors:
					actor.hide()
			"estelas":
				for wake in _game.wakes:
					wake.hide()
			"sombras":
				for light in _game.find_children("*", "DirectionalLight3D", true, false):
					light.shadow_enabled = false
			_:
				var mesh = _game.track.get_node_or_null(part)
				if mesh == null:
					push_error("No existe la parte %s" % part)
					get_tree().quit(1)
					return
				mesh.hide()


func _physics_process(_delta: float) -> void:
	if _game and _mode == "real" and _game.phase == "racing":
		_tick()


func _tick() -> void:
	var sim = _game.race
	var before := _translucent()
	var start := Time.get_ticks_usec()
	_game.advance(TICK, sim._ai(0, sim.racers[0].distance))
	var middle := Time.get_ticks_usec()
	_game.clock += TICK
	_game.update_view(TICK)
	if not _hidden.is_empty():
		_hide()
	_sim_usec += middle - start
	_view_usec += Time.get_ticks_usec() - middle
	_ticks += 1
	for i in _translucent():
		if i not in before:
			_fade_ticked = "solo" if before.is_empty() else "acompañado"


func _translucent() -> Array:
	return range(_game.actors.size()).filter(func(i):
		var actor = _game.actors[i]
		return actor.visible and actor._material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)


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
	if _game.phase == "results" or (_mode == "inicio" and _ticks >= START_TICKS) \
			or (_mode == "vuelta" and _game.race.racers[0].distance >= _game.Race.LENGTH):
		_report()
		get_tree().quit()
		_game = null
	elif _mode != "real":
		_tick()
	# El intervalo que empieza ahora incluye dibujar lo que cambió el último tick.
	_fade_drawn = _fade_ticked
	_fade_ticked = ""


func _record(milliseconds: float) -> void:
	_frames += 1
	if _fade_drawn != "":
		_fades[_fade_drawn].append(snappedf(milliseconds, 0.1))
	_worst.append([snappedf(milliseconds, 0.1), _frames, _fade_drawn])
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
	print("Personaje: %d. Dificultad: %d. Semilla: %d. Ticks: %d. Oculto: %s." % [
		_game.race.racers[0].character, _game.race.difficulty, _game.race.rng_seed, _ticks, ", ".join(_hidden) if _hidden else "nada"])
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

	_worst.sort_custom(func(a, b): return a[0] > b[0])
	print("Peores fotogramas [ms, número, desvanecimiento]: %s" % [_worst.slice(0, 6)])
	print("Desvanecimientos sin otro translúcido (ms), en orden: %s" % [_fades.solo])
	print("Desvanecimientos con otro translúcido (ms), en orden: %s" % [_fades["acompañado"]])
	print("Inicio hasta el segundo fotograma: %d ms." % _loaded)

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
