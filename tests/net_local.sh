#!/usr/bin/env bash
# Servidor y dos clientes en tres procesos de este equipo. Compara sus clasificaciones.
# Uso: tests/net_local.sh /ruta/a/godot [opciones de net/local.gd]
# A velocidad normal dura unos 90 s. Con --speed=4, unos 25 s.
set -u
cd "$(dirname "$0")/.." || exit 1
godot="${1:-${GODOT:-godot}}"
[ $# -gt 0 ] && shift
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT
pids=()
for role in server client1 client2; do
	timeout 150 "$godot" --headless --audio-driver Dummy --script net/local.gd -- "--${role%[12]}" "$@" >"$logs/$role" 2>&1 &
	pids+=("$!")
done
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=1; done
for role in server client1 client2; do
	grep '^RESULTADO' "$logs/$role" >"$logs/$role.result"
	if [ "$(wc -l <"$logs/$role.result")" -ne 12 ] || ! cmp -s "$logs/server.result" "$logs/$role.result"; then
		status=1
	fi
done
[ "$status" -eq 0 ] && cat "$logs/client1" "$logs/client2" | grep vuelta && cat "$logs/server.result" \
	&& echo "OK    las tres clasificaciones coinciden" && exit 0
tail -n 20 "$logs/server" "$logs/client1" "$logs/client2"
echo "FALLO en la prueba con tres procesos"
exit 1
