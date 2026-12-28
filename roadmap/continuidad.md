# Ráfaga 0.2 Pre6 · Continuidad del 29 de diciembre de 2026

Codex Local dirige, integra y se encarga del arte. Claude Code trabaja en ramas claude/ con el reparto de CLAUDE.md. El tablero registra el estado de cada entrega. No se presupone que una sesión esté activa.

## Versión Windows x64

El código jugable corresponde a 71ab40b. El ZIP local Rafaga-0.2-Pre6-Windows-x64.zip está en la carpeta del proyecto, junto al HTML. Hay que extraer juntos Rafaga.exe y Rafaga.pck. El original de recovery/ es independiente y se conserva.

SHA-256 del ZIP local

    98ea321a08d6798f4ce45e63d8cbef0abd41db54a44de32f2b9a9a3a42c41f41

En el menú, H abre repeticiones, J abre retos, L entra en LAN y P inicia el tutorial. La partida local en red solo se crea al elegir Crear sala. V en resultados reproduce la última carrera normal. En la costa se puede seguir por asfalto o entrar y salir del agua a la derecha. Hay tres orbes marinos y el surf se activa desde la forma juvenil de las especies compatibles. La dirección general de la carrera aún sigue el eje del circuito.

## Pruebas y límites

- Windows y Godot 4.7.2. 38 comprobaciones de tests/run.sh con los resultados esperados, incluidos los cinco fallos deliberados del arnés.
- tests/windows/verify.py ejecutó el EXE de distribución con el controlador Dummy. Completó salida, pausa, reanudación, reinicio y tres vueltas con doce corredores, semilla 1196142330 y pico de audio 0,568. El tiempo simulado fue 118,89 s.
- RTX 4060 Ti a 1280 × 720. Navegación, vista de costa, impulso y surf en OpenGL Compatibility. T059 sigue abierta por avisos de liberación de texturas al terminar la prueba gráfica. Sin prueba de mando físico, dos equipos LAN ni GTX 1050 Ti. Las mediciones T045 son de Pre5.
- Estado de simulación 4 y protocolo LAN 3. Usar la misma versión en ambos equipos. Las repeticiones de desarrollo anteriores a la bahía no son compatibles. No se eliminan archivos del usuario.

## Próxima sesión

1. Conservar el checkout del usuario y trabajar en Racing-codex-local o en otra rama codex-local/ desde main remoto. Comprobar main y claude/* con ls-remote, fetch y revisión de diferencias. No usar PR.
2. Priorizar T055 y T056. Probar dirección libre entre puntos de paso, terreno y corredores aéreos con recogidas en altura. La unión de las rutas es diseño propio. Ver referencia.md. Mantener el avance por vueltas justo entre rutas.
3. T050 integrada con siete vistas comparadas. Revisar T051, T053 y T057 cuando Claude las publique. T029 espera a T020.
4. Brasa adulta, Cala y Cobre están en Arte-privado fuera de Git. Se conservaron los originales en Descargas y se validaron copias con mapas PBR 4K en Blender 5.3.1. Falta rig, animación y prueba de las tres etapas en Godot. No publicar los activos ni gastar nuevos créditos. Tripo mostró 2.610 antes y después de descargar. No se verificó el consumo histórico de 210.
5. Conservar el vídeo y las capturas de referencia fuera de Git. La carpeta local Referencia-Rafaga-1798473810430 contiene 24 muestras. Las imágenes publicadas en capturas/pre6 proceden del juego.
