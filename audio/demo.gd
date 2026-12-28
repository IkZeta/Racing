extends "res://replay/recorder.gd"
# El juego completo con las capas de velocidad conectadas. Sirve para escucharlas y
# como ejemplo de las cuatro líneas que necesita main.gd.
const SpeedMix = preload("res://audio/speed_mix.gd")
var speed_mix := SpeedMix.new()


func _ready():
	super()
	add_child(speed_mix)


func restart(state):
	speed_mix.stop()
	super(state)


func update_view(dt):
	super(dt)
	speed_mix.muted = effects.muted
	speed_mix.update(race.racers, Track.zone_at(race.racers[0].distance), dt, phase)
