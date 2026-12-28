#!/usr/bin/env bash
# Simula carreras en varios procesos y escribe las tablas en Markdown.
# Uso: GODOT=/ruta/a/godot tests/bench/run.sh [carreras] [ai|constante|recto] [facil|normal|dificil]
# JOBS limita los procesos (por defecto, la mitad de los núcleos).
set -euo pipefail
cd "$(dirname "$0")/../.."
godot="${GODOT:-godot}"
pilot="${2:-ai}"
level="${3:-normal}"
blocks=$(( (${1:-144} + 11) / 12 ))
jobs="${JOBS:-$(( ($(nproc) + 1) / 2 ))}"
[[ "$jobs" =~ ^[1-9][0-9]*$ ]] && (( blocks > 0 )) || { echo "Se necesitan carreras y procesos positivos" >&2; exit 1; }
[ "$jobs" -le "$blocks" ] || jobs="$blocks"
out="$(mktemp -d ./.godot/bench.XXXXXX)"
trap 'rm -rf "$out"' EXIT
bench() { "$godot" --headless --audio-driver Dummy --script tests/bench/race_bench.gd -- "$@"; }

pids=(); files=()
for ((j = 0; j < jobs; j++)); do
	file="$out/$j.json"
	bench simular "$pilot" "$level" $((blocks * j / jobs * 12)) $((blocks * (j + 1) / jobs * 12)) "$file" >"$out/$j.log" 2>&1 &
	pids+=("$!"); files+=("$file")
done
for j in "${!pids[@]}"; do
	wait "${pids[$j]}" || { cat "$out/$j.log"; exit 1; }
done
bench informe "$pilot" "$level" "${files[@]}" | sed -n '/^Piloto:/,/^PASS/p' | sed '/^PASS/d'
