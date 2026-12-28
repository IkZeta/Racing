extends SceneTree
# Ejecuta un extremo en su propio proceso. Uso, desde la raíz:
#   godot --headless --script net/local.gd -- --server
#   godot --headless --script net/local.gd -- --client        (dos veces)
# Opciones: --latency=ms y --jitter=ms por trayecto, --loss=%, --speed=N, --port=N, --seed=N.
const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")
const Server = preload("res://net/server.gd")
const Client = preload("res://net/client.gd")
const Pilot = preload("res://net/pilot.gd")
const CONNECT_LIMIT := 15000

var node
var is_server := false
var speed := 1.0
var pending := 0.0
var lingering := 0
var lap := 0


func option(name: String, fallback: float) -> float:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--%s=" % name):
			return argument.get_slice("=", 1).to_float()
	return fallback


func _initialize() -> void:
	is_server = "--server" in OS.get_cmdline_user_args()
	speed = clampf(option("speed", 1.0), 0.1, 8.0)
	Engine.max_fps = 240
	var port := int(option("port", Server.PORT))
	var error: Error
	if is_server:
		node = Server.new()
		error = node.open(Race.new(0, Ai.HARD, int(option("seed", 31))), [4, 7], port)
	else:
		node = Client.new()
		node.pilot = Pilot.drive
		error = node.open(port)
	# Los milisegundos se convierten a ticks de carrera, que duran menos al acelerar.
	node.simulate(roundi(option("latency", 80.0) * 0.06 * speed), roundi(option("jitter", 20.0) * 0.06 * speed),
		option("loss", 2.0) / 100.0, OS.get_process_id())
	if error != OK:
		stop("no se puede abrir el puerto %d" % port, 1)


func _process(delta: float) -> bool:
	pending = minf(pending + delta * 60.0 * speed, 30.0)
	while pending >= 1.0:
		pending -= 1.0
		node.tick()
	var waiting: bool = not node.running if is_server else node.slot < 0
	if waiting and Time.get_ticks_msec() > CONNECT_LIMIT:
		stop("no se han conectado todos a tiempo", 1)
	elif not is_server and node.slot >= 0 and node.result.is_empty() and (node.failed or not node.connected):
		stop("conexión perdida", 1)
	elif not is_server and node.laps > lap:
		lap = node.laps
		print("puesto %d, vuelta %d" % [node.slot, lap])
	if not node.result.is_empty():
		lingering += 1
		# El servidor espera a que el resultado llegue a los dos clientes.
		if lingering == 1:
			for row in node.result:
				print("RESULTADO %2d. puesto %2d personaje %2d %.4f" % [row.rank, row.slot, row.character, row.time])
		if not is_server or node.authority.peers.is_empty() or lingering > 1200:
			stop("", 0)
	return false


func stop(message: String, code: int) -> void:
	if message:
		printerr("FALLO: ", message)
	node.close()
	quit(code)
