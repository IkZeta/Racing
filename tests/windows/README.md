# Ráfaga 0.1 RC1 · Windows x64

- Revisión del paquete y del flujo de verificación [`2ccfb3a`](https://github.com/IkZeta/Racing/commit/2ccfb3a0a3ef4339b14adbfd4afd67f003dc830a).
- [Prueba del EXE y verificación de la descarga](https://github.com/IkZeta/Racing/actions/runs/52277384834).
- SHA-256 del archivo `Rafaga-Windows-x64.zip` distribuido como `Rafaga-0.1-rc1-Windows.zip`

```text
3e832e43c2e57eb4d88c3cac8dfb43d64c3e3db5c616adc80cfaf1fd2b2d33a7
```

## Validación de la candidata

GitHub Actions exportó el juego en Ubuntu con Godot 4.7.2 y las plantillas oficiales. Una segunda máquina Windows Server 2025 recibió el ZIP y el arnés de prueba, sin descargar el proyecto ni instalar el editor. Tras descomprimir se ejecutó el EXE con su PCK en una carpeta temporal con espacios. El arnés externo se carga solo en esa carpeta mediante `override.cfg`.

La prueba simula pulsaciones para salir, acelerar, pausar, comprobar que el tiempo se detiene, reanudar, reiniciar y completar tres vueltas con doce corredores. Comprueba señal no nula en el mezclador después del reinicio y la pantalla de resultados. La publicación del ZIP de prueba en Actions ocurre después del resultado satisfactorio. Se vuelve a descargar y se compara su SHA-256 con el de la copia que se ejecutó. La copia de distribución local coincidió con ese mismo resumen.

Se usó el modo sin pantalla, a paso fijo y con salida de audio virtual. El resultado valida la ejecución y la mezcla. La imagen en un monitor de Windows, la escucha por altavoces, un mando físico y los 60 FPS en la GTX 1050 Ti no se midieron. La prueba de GPU de T014 se dispensó expresamente. Los artefactos de Actions se conservan 14 días. El código de la candidata se conserva en el commit indicado.

## Repetir

El flujo «Validar ZIP de Windows» se puede iniciar manualmente en GitHub. Para reproducir la exportación desde la raíz con Godot en PATH y las plantillas de Windows instaladas, ejecuta

```sh
python3 tests/windows/package.py
```

En una máquina limpia de Windows con Python, copia solo el ZIP y `tests/windows/verify.py` y `verify.gd` en la misma carpeta. Ejecuta `py -3 verify.py Rafaga-Windows-x64.zip`. En Linux el script usa Godot para probar únicamente el PCK. Usa solo archivos de confianza, ya que el script ejecuta el programa contenido en el ZIP.

## Primera prueba de 0.2

Revisión `3aef5c1`. [Validación y descarga en Windows](https://github.com/IkZeta/Racing/actions/runs/52277738811) con los mismos límites de gráficos y sonido. El archivo `Rafaga-0.2-pre1-Windows.zip` coincide con el artefacto de Actions.

```text
22e65294fe0fa3409b8938f8abac3d6137fbd75a7ac973e2fb9f9fd6ea46a2f5
```

## Pre11 · isla con todos los modos

Paquete privado y local, exportado del código de `8d202ec`. No se publica porque incluye los modelos de `private_art/`.

```text
9c55c78382fefbb4a2aadb4a93e2bbe08e1993529bdbc53062cf37d211693000  Rafaga-Windows-x64.zip
```

`verify.py` ejecutó el EXE en Windows 11 sin ventana. Cubre ajustes, salida, pausa, reinicio, una carrera completa, los 36 modelos, la repetición de esa carrera, la contrarreloj, la práctica y la apertura de una sala en 127.0.0.1. No cubre dos equipos, un mando físico, la escucha por altavoces ni los FPS del EXE.

## Pre12 · Copa de seis

Paquete privado local `Rafaga-Pre12-Isla-Windows-x64.zip` para Windows x64 del código de `77c1dfa`. Incluye los modelos privados y queda fuera de Git.

```text
3b6221114041e27064e33e2af1a38d5457d5fab6b2b2f5ecd00e1fe33fc211e2  Rafaga-Pre12-Isla-Windows-x64.zip
```

El ejecutable extraído completó las tres vueltas en 607,57 s con entradas simuladas, seis corredores y evolución hasta adulta. Se verificaron los 36 modelos, la repetición, ajustes, pausa, reinicio, contrarreloj, práctica y sala local. La prueba usa audio Dummy y muestrea la vista cada diez pasos durante la carrera. Los tiempos son de simulación. El mando físico y la LAN entre equipos distintos siguen pendientes.
