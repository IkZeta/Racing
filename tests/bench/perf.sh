#!/usr/bin/env bash
# Exporta el ejecutable x64 de Windows y mide una carrera completa por zona.
# Uso, en Git Bash: GODOT=/ruta/a/godot tests/bench/perf.sh [libre|real|inicio|vuelta|partes|denso] [ejecuciones]
# Usa una carpeta de datos nueva: la primera ejecución mide un arranque sin
# sombreadores en caché de Godot y las siguientes los reutilizan. En modo inicio
# cada ejecución es una pareja: arranque en frío y arranque en caliente.
# BIN=/ruta/Rafaga.exe mide un ejecutable ya exportado con export-release.
# denso usa dense.gd: doce corredores juntos con criaturas y vegetación sintéticas.
# SIN=hud,Asphalt oculta partes para saber cuánto cuestan. Ver perf.gd.
set -eu
cd "$(dirname "$0")/../.."
godot="${GODOT:-godot}"
mode="${1:-libre}"
case "$mode" in
    libre|real|inicio|vuelta|partes|denso) ;;
    *) echo "Usa libre, real, inicio, vuelta, partes o denso" >&2; exit 2 ;;
esac
runs="${2:-1}"
[[ "$runs" =~ ^[1-9][0-9]*$ ]] || { echo "Se necesita un número positivo de ejecuciones" >&2; exit 2; }
mkdir -p build/perfil
out="$(mktemp -d build/perfil/run.XXXXXXXX)"
echo "Resultados en $out"
if [ -n "${BIN:-}" ]; then
    cp "$BIN" "${BIN%.exe}.pck" "$out/"
else
    "$godot" --headless --import >"$out/import.log" 2>&1
    "$godot" --headless --export-release "Windows Desktop" "$out/Rafaga.exe" >"$out/export.log" 2>&1 || { cat "$out/export.log"; exit 1; }
    echo "Revisión: $(git describe --always --dirty)"
fi
data="Rafaga-$(basename "$out")"
script=perf
[ "$mode" = denso ] && script=dense
trap 'rm -rf "${APPDATA:?}/$data"' EXIT
printf '[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="%s"\n[autoload]\nPerfil="*%s/tests/bench/%s.gd"\n' \
    "$data" "$(cygpath -m "$PWD")" "$script" >"$out/override.cfg"

measure() { # nombre del registro
    log="$out/perfil-$1.log"
    "$out/Rafaga.exe" --log-file "$(cygpath -m "$PWD")/$log" -- "$mode" "--sin=${SIN:-}" >/dev/null 2>&1 || true
    if grep -E 'ERROR' "$log" || ! grep -q '^Inicio hasta' "$log"; then
        echo "Perfil incompleto o con errores: $log" >&2
        exit 1
    fi
}
for ((run = 1; run <= runs; run++)); do
    if [ "$mode" = inicio ]; then
        rm -rf "${APPDATA:?}/$data"
        for state in frio caliente; do
            measure "$run-$state"
            echo "$run $state | $(sed -n 's/^Desvanecimientos sin otro.*: \[\([^],]*\).*/primer desvanecimiento \1 ms/p' "$log") | $(sed -n 's/^Inicio hasta el segundo fotograma: /inicio /p' "$log") $(sed -n 's/^Peores fotogramas/| peores/p' "$log")"
        done
    else
        measure "$run"
        printf '\nEjecución %d\n' "$run"
        sed -n '/^\(Modo:\|Partes,\|Denso,\)/,/^Inicio hasta/p' "$log"
    fi
done
