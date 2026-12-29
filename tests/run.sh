#!/usr/bin/env bash
# Ejecuta en paralelo las pruebas y sus autocomprobaciones. Sale con 1 si algo falla.
# Uso: tests/run.sh [ruta de Godot]   (o variable GODOT)
set -u
cd "$(dirname "$0")/.." || exit 1
godot="${1:-${GODOT:-godot}}"
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT

command -v "$godot" >/dev/null || { echo "No se encuentra Godot: $godot"; exit 1; }
if ! timeout 120 "$godot" --headless --audio-driver Dummy --import >"$logs/import" 2>&1; then
	cat "$logs/import"
	echo "FAIL importación"
	exit 1
fi

names=(); expected=(); pids=()
start() { # script, código esperado
	local log="$logs/${#names[@]}"
	timeout 60 "$godot" --headless --audio-driver Dummy --script "$1" >"$log" 2>&1 &
	names+=("$1"); expected+=("$2"); pids+=("$!")
}
# Las pruebas de ENet tienen plazos de reloj real. Ejecutarlas sin competir
# con las importaciones y simulaciones del resto de la suite en máquinas de CI.
# Las simulaciones de varias carreras completas también se ejecutan sin competir por CPU.
for file in tests/net_test.gd tests/net_free_test.gd tests/lan*_test.gd tests/replay_test.gd tests/routes_test.gd; do
	if ! timeout 60 "$godot" --headless --audio-driver Dummy --script "$file" >"$logs/network" 2>&1; then
		cat "$logs/network"
		echo "FALLO $file"
		exit 1
	fi
	echo "OK    $file (código 0)"
done
for file in tests/*_test.gd; do
	case "$file" in tests/net_test.gd|tests/net_free_test.gd|tests/lan*_test.gd|tests/replay_test.gd|tests/routes_test.gd) continue ;; esac
	start "$file" 0
done
for file in tests/selftest/pass*.gd; do start "$file" 0; done
for file in tests/selftest/fail_*.gd; do start "$file" 1; done

status=0
for i in "${!pids[@]}"; do
	wait "${pids[$i]}"; code=$?
	if [ "$code" -eq "${expected[$i]}" ]; then
		echo "OK    ${names[$i]} (código $code)"
	else
		echo "FALLO ${names[$i]} (código $code, esperado ${expected[$i]})"
		cat "$logs/$i"
		status=1
	fi
done
exit "$status"
