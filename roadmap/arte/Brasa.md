# T020 · Brasa, piloto de criatura de fantasía

Referencia del menú en `roadmap/capturas/dificultad.png`. En `runner.gd`, Brasa es el índice 1. Mantener el cuerpo bípedo compacto, la cabeza grande con hocico corto, dos orejas triangulares anchas, ojos azul tinta con un punto de luz, mejillas rosadas y patas redondeadas. Desde atrás deben distinguirse la cresta de llama inclinada, la cola única con doble mechón ascendente y los dos extremos de la bufanda.

## Tripo · Forma inicial

> Original small bipedal fantasy fire cub for a stylized 3D footrace. Oversized round head, two wide pointed ears with cream interiors and burgundy tips, tiny dark nose, glossy navy oval eyes, cream muzzle and belly, coral-red fur in sculpted tufts, one flame-shaped swept golden crest. Short sturdy legs, rounded cream paws, amber cuffs. One bushy tail split into two upward flame tufts, yellow scarf with two short trailing ends. Full body in a relaxed A-pose, separated limbs, feet flat, clean silhouette. Single character, no wings, crown, base, scenery or text.

## Acabado en Blender

- Usar la forma inicial como malla común. Mantener el pelaje coral `#FF6541` en mechones con volumen, sombras granate `#A32B4E`, puntas ámbar `#FFB139`, bufanda `#FFE749` con ribete `#FF8B21` y vientre crema `#FFF4D7`. Reservar el brillo intenso para ojos y raquis de plumas.
- Añadir la corona de tres plumas y dos alas cortas como piezas independientes. Cada ala lleva cuatro plumas principales con puntas crema. Grabar las barbas de las plumas y el pelo fino en el mapa de normales. Evitar hebras individuales y transparencias de textura que parpadeen en carrera.
- Preparar un esqueleto común con pelvis, cabeza, orejas, brazos, caderas, rodillas, cola, bufanda, corona y alas. Conservar pivotes para las oscilaciones de `Runner.pose`. El salto de forma se resuelve en una sola criatura.

| Forma | Escala corporal XYZ | Cola | Corona / alas | Ancho × alto × fondo en Godot |
|---|---|---|---|---|
| 1 | 1 / 1 / 1 | 1 | Ocultas | 0,957 × 1,569 × 1,320 m |
| 2 | 1,105 / 1,068 / 1,057 | 1,11 | 0,66 × 0,74 en Y / 0,32 | 1,194 × 1,707 × 1,374 m |
| 3 | 1,21 / 1,136 / 1,114 | 1,22 | 0,74 en Y / 0,58 | 2,076 × 1,773 × 2,105 m |

Medidas de los vértices visibles en reposo a tiempo cero con `build(1)`, `pose(0, 0, false, 0, etapa, false, false)` y escala externa 0,7. Incluyen cola y bufanda. Las escalas de la tabla son absolutas respecto a cada pieza original.

## Exportación y comprobación

1. Trabajar en metros, origen en el suelo entre las patas. Altura de la primera forma en reposo de unos 2,24 m antes del factor externo de 0,7. Aplicar rotación y escala antes de vincular el esqueleto. Exportar GLB con normales, tangentes, UV y pesos, sin luces ni cámara. Probar un atlas de 1024², material opaco y un presupuesto inicial de 12 000 triángulos visibles. El original usa 9296 en la primera forma y 13 904 en la juvenil y 13 920 en la adulta.
2. En Godot 4.7.2 importar como escena con escala 1 y comprobar Y arriba, mirada hacia −Z. Mantener `RUNNER_SCALE = 0.7` solo en el actor. Conservar las reglas de carrera y probar el desvanecimiento independiente de cada rival.
3. Comparar frontal, perfil y vista trasera a 1280 × 720 con la cámara de carrera. Proponer un margen de ±5 % en dimensiones por etapa. Comprobar apoyo de las patas, separación de bufanda y cola al correr, plumas legibles al girar y espacio para ver el carril en la forma final. Medir con doce corredores.

## Referencias de crecimiento

Desde la raíz, ejecuta `godot --headless --script roadmap/arte/export_brasa.gd` y después `blender -b --factory-startup --python-exit-code 1 --python roadmap/arte/brasa_blender.py`. En build/brasa se guardan tres GLB estáticos con pivotes, una escena Blender y dos imágenes. Son las formas de T032, pendientes del acabado de pelaje, plumas y animación de T020.
