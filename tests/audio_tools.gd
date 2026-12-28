extends RefCounted
# Medidas de las ondas sintetizadas, comunes a las pruebas de audio.


static func samples(stream: AudioStreamWAV) -> PackedFloat32Array:
	var wave := PackedFloat32Array()
	for i in range(0, stream.data.size(), 2):
		wave.append(stream.data.decode_s16(i) / 32768.0)
	return wave


static func peak(wave: PackedFloat32Array) -> float:
	var top := 0.0
	for value in wave:
		top = maxf(top, absf(value))
	return top


# Con una DFT de bandas logarítmicas: x es la frecuencia media ponderada por energía
# e y el volumen en decibelios con ponderación A, relativo entre pisadas.
static func spectrum(wave: PackedFloat32Array) -> Vector2:
	var total := 0.0
	var sum := 0.0
	var heard := 0.0
	for band in 320:
		var hz := 50.0 * pow(160.0, band / 319.0)
		var bin := Vector2.ZERO
		for i in wave.size():
			bin += Vector2.from_angle(TAU * hz * i / 22050.0) * wave[i]
		# El ancho de cada banda crece con su frecuencia.
		var power := bin.length_squared() * hz
		total += power
		sum += power * log(hz)
		var f := hz * hz
		var weight := 12194.0 ** 2 * f * f / ((f + 20.6 ** 2) * (f + 12194.0 ** 2)
			* sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2))) * 1.2589
		heard += power * weight * weight
	return Vector2(exp(sum / total), 10.0 * log(heard) / log(10.0))
