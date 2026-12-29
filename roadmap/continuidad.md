# Ráfaga 0.2 Pre7 · Continuidad del 29 de diciembre de 2026

Código jugable 07e38ab en codex-local/costa-pre7. La copia de trabajo habitual es Racing-codex-local. Mantén intactos los tres cambios del checkout Racing y el PCK de recuperación. Haz fetch y compara las ramas al iniciar. El usuario ha delegado sistemas a Claude Code y la coordinación, arte, pruebas de integración y publicación a Codex Local.

## Versión Windows privada

En Arte-privado, abre Jugar-Pre7-Tripo/Rafaga.exe junto a su PCK. El ZIP Rafaga-Pre7-Tripo-Windows-x64.zip tiene SHA-256 4a785f8685230d54f71b534df2905990679ce2783e75e4e4bef7cf16513017f3. Pre6 y las descargas originales siguen separadas.

La exportación privada parte de una copia local en Arte-privado/Pre7 con el directorio private_art de la prueba Pre6. El verificador local añade la comprobación de las nueve variantes al de Windows. Mantén los GLB, mapas de textura, capturas, comparativas y binarios privados fuera de Git. No gastar créditos. En Git solo se distribuye el código opcional con las criaturas públicas de reserva.

Las 44 comprobaciones locales de tests/run.sh pasaron, incluidas las autopruebas que esperan fallos. El control de teclado simulado alcanzó 8,58 m con Brasa, 2,4 m de profundidad con Cobre y surf con Cala.

Prueba de lanzamiento en Windows con Godot 4.7.2, release, Dummy y semilla 713161609. Verificados tres esqueletos, nueve variantes, salida, pausa, reanudación, reinicio y tres vueltas con doce corredores. Tiempo simulado de 118,59 s y pico de audio de 0,487. La revisión de imagen se hizo en RTX 4060 Ti a 1152 × 648 desde Godot. Falta medir Pre7 en la GTX 1050 Ti. Las mediciones T053 y las 864 carreras de T057 son anteriores a Pre7.

## Siguiente trabajo

1. Revisar la entrega de T067 y coordinar T061, T065 y T066. La rama claude/navegacion-pre7 ya tiene un módulo independiente en 8ee148b, pendiente de conexión por Claude. Preservar el control original al probar rumbo bidimensional y puertas. Se mantienen los 800 m por vuelta y avance longitudinal en esta versión.
2. En la costa, salto por la derecha y diferencia máxima de cuatro metros. En el bosque, la rama izquierda lleva al puente. Se puede cruzar bajo las raíces al excavar más de 1,35 m. Faltan rutas en otros sectores, más obstáculos bajo tierra y libertad de vuelo sobre los islotes.
3. Continuar T020 y T052. Cada especie usa una malla y un esqueleto con tres juegos de proporciones. Las comparativas locales están en Arte-privado/Formas-lab/Comparativas. Esculpir anatomías propias y pulir el contacto al suelo. Mantener el tamaño de cría y la escala 0,7.
4. Red LAN 4, estado 5 y contrarreloj 2 en carpeta distinta. No mezclar versiones ni borrar las grabaciones antiguas. Falta validación en dos equipos físicos. T059 sigue abierta por avisos de recursos al cerrar algunas pruebas.

---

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
3. T050 integrada con siete vistas comparadas. T051 integrada en 29ae7ad. Revisar T053 y T057 cuando Claude las publique. T029 espera a T020.
4. Brasa adulta, Cala y Cobre están en Arte-privado fuera de Git. Se conservaron los originales en Descargas y se validaron copias con mapas PBR 4K en Blender 5.3.1. La versión privada ya usa esqueletos y animación procedural en las tres formas adultas. Faltan las formas propias de cría y juvenil y pulir los apoyos y las transiciones. No publicar los activos ni gastar nuevos créditos. Tripo mostró 2.610 antes y después de descargar. No se verificó el consumo histórico de 210.
5. Conservar el vídeo y las capturas de referencia fuera de Git. La carpeta local Referencia-Rafaga-1798473810430 contiene 24 muestras. Las imágenes publicadas en capturas/pre6 proceden del juego.

## Prueba privada de Tripo sobre Pre6

El código de 3d1d25e reconoce modelos opcionales en private_art/. El paquete público conserva las criaturas de Godot. No subir modelos, imágenes, ejecutables privados ni texturas. En Arte-privado, rig.py construye los GLB con esqueleto desde las copias optimizadas. Pre6 es la copia de exportación con los activos y las pruebas privadas. Mantener tests/tripo_check.gd y las comprobaciones adicionales de tests/windows/verify.gd al actualizar esa copia.

Ejecutar Arte-privado/Jugar-Pre6-Tripo/Rafaga.exe junto a su PCK. El menú muestra Brasa adulta. Con A y D se elige corredor y con V se cambia la etapa. Las carreras empiezan con cría. La progresión y el tamaño base se conservan.

Pasaron 40 comprobaciones del código público, incluidas las autopruebas del arnés. Se comprobaron los tres esqueletos, los materiales, la visibilidad por etapa y el movimiento en Godot. El ejecutable de Windows cargó los tres modelos y completó tres vueltas con 12 corredores. Semilla 1651418410, pico de audio 0,496 con Dummy en esa ejecución. Pendientes escucha y rendimiento de los activos en el equipo mínimo.

SHA-256 del ZIP privado

    ceaf3ad298081e308f5ffbcc10617e5e10903c91b3fc5cba62d634d4aa997b2a

## Pre8 · Windows x64

Integración 18dd2ee. Se mantiene la copia privada fuera del repositorio. SHA-256 del archivo local Rafaga-Pre8-Tripo-Windows-x64.zip

```text
a2a60cbeeb0d6ce1fc30c2bdd1eaa7701eb57782db0177c6a1bf0854b1c47a9b
```

Godot 4.7.2. Se han probado la restauración, la clasificación y la red local. Bajo carga concurrente se repitieron aparte pruebas que llegaron al límite de tiempo, entre ellas ENet y el cambio de escena. Se mantuvieron las comprobaciones funcionales. El ejecutable exportado abre y cierra los ajustes, inicia, pausa, reanuda, reinicia y completa tres vueltas con doce corredores. La señal se ha comprobado con Dummy. Se han verificado las nueve variantes y capturas con los tres modelos locales, la bahía, el bosque, el impulso y el menú a 720p en la RTX 4060 Ti, sin activar el escritorio de pruebas.

La conducción libre es opcional, con ocho puertas por vuelta y recuperación tras ocho segundos sin progresar al acelerar. El circuito conserva sus límites. La red local sigue en conducción normal. No se ha medido el rendimiento de esta versión, ni se ha probado un mando físico o audio en altavoces.
