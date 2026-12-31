extends RefCounted
# Geometría de la isla. Vector2(este, norte) en metros. Sin nodos ni estado de
# carrera: la comparten la simulación, los rivales, el terreno y el minimapa.
# El relieve se calcula una vez en una rejilla de 4 m. La física y la malla leen
# las mismas esquinas, de modo que nadie flota ni se hunde.
const Species = preload("res://species.gd")
const Affinity = preload("res://affinities.gd")

enum { LAND, WATER, LAVA, WIND, WALL }
const START := Vector2(0, 20)
const GOAL := Vector2(0, 1500)
# Mirador del centro de la isla: fin de la primera mitad y nudo de todas las rutas.
const MIRADOR := Vector2(0, 880)
const GOAL_RADIUS := 15.0
const BOUNDS := Rect2(-1090, -120, 2180, 1760)
# Rejilla del terreno. Fuera solo hay mar.
const CELL := 4.0
const COLS := 540
const ROWS := 424
const ORIGIN := Vector2(-1080, -88)
const SEA_Y := -1.2
const RIVER_HALF := 15.0
const LAVA_HALF := 13.0
const WIND_HALF := 10.0
const CAUSEWAY_HALF := 7.0
# Media anchura firme de la carretera, incluido el tablero de los puentes.
const ROAD_HALF := 7.2
const LAKE := Vector3(-190, 692, 36)

# Ruta: nombre, quién puede usarla y color.
const ROUTES := {
	"land": {"name": "CARRETERA", "who": "todos", "color": Color("ffe6a8")},
	"water": {"name": "RÍO", "who": "los de agua", "color": Color("38b6ff")},
	"lava": {"name": "LAVA", "who": "los de fuego", "color": Color("ff5a26")},
	"wind": {"name": "VENDAVAL", "who": "los de viento", "color": Color("a9ffe0")},
	"wire": {"name": "CORRIENTE", "who": "los eléctricos", "color": Color("ffe72e")},
	"air": {"name": "CIELO", "who": "los voladores", "color": Color("f3f7ff")},
	"leaf": {"name": "COPAS", "who": "todos", "color": Color("ff9fd0")},
	"dig": {"name": "TÚNEL", "who": "los excavadores", "color": Color("c98249")},
}
const ZONE_ROUTE := ["land", "water", "lava", "wind", "dig"]

# Red de agua: media anchura y curso. El deshielo de la sierra llena el lago. De él
# salen el río principal, que cruza la isla, y el brazo del oeste. Se juntan antes
# de la desembocadura. Los dos últimos son torrentes con cascada.
const RIVERS := [
	[15.0, [Vector2(-175, 690), Vector2(-120, 640), Vector2(-40, 560), Vector2(30, 500), Vector2(80, 430), Vector2(98, 350), Vector2(64, 250), Vector2(10, 182), Vector2(-70, 130), Vector2(-128, 38), Vector2(-172, -70)]],
	[13.0, [Vector2(-190, 680), Vector2(-208, 600), Vector2(-236, 510), Vector2(-250, 400), Vector2(-200, 300), Vector2(-130, 215), Vector2(-66, 132)]],
	[12.0, [Vector2(58, 776), Vector2(20, 764), Vector2(-60, 745), Vector2(-120, 728), Vector2(-180, 700)]],
	[6.5, [Vector2(16, 318), Vector2(45, 323), Vector2(96, 328)]],
	[6.5, [Vector2(-138, 318), Vector2(-165, 316), Vector2(-206, 308)]],
	# Río del cabo norte: nace junto a la meta y desemboca en la bahía.
	[12.0, [Vector2(6, 1462), Vector2(-30, 1448), Vector2(-66, 1412), Vector2(-92, 1345), Vector2(-70, 1278), Vector2(-74, 1196)]],
]
# Coladas: del volcán al mar y hacia el río, y otra de la grieta del nordeste. Donde
# tocan el agua queda una costra de basalto que cualquiera puede pisar.
const LAVAS := [
	[13.0, [Vector2(196, -80), Vector2(165, 50), Vector2(128, 145), Vector2(150, 225), Vector2(212, 272), Vector2(222, 312), Vector2(190, 385), Vector2(140, 440), Vector2(76, 438)]],
	[12.0, [Vector2(282, 652), Vector2(228, 722), Vector2(150, 740), Vector2(60, 692), Vector2(-20, 672), Vector2(-92, 616)]],
	# Grieta de la bahía: atajo de fuego por la orilla de levante.
	[12.0, [Vector2(44, 1024), Vector2(60, 1090), Vector2(50, 1160), Vector2(38, 1212)]],
]
const CANYONS := [
	[Vector2(-10, 222), Vector2(-62, 282), Vector2(-38, 335), Vector2(-68, 398)],
	[Vector2(98, 512), Vector2(130, 560), Vector2(92, 618), Vector2(120, 672)],
	[Vector2(2, 1284), Vector2(-22, 1318), Vector2(32, 1354), Vector2(-14, 1394), Vector2(20, 1436)],
]
const CABLES := [
	[Vector2(45, 70), Vector2(150, 130), Vector2(165, 270), Vector2(70, 380), Vector2(-20, 420)],
	[Vector2(-60, 468), Vector2(12, 590), Vector2(-34, 720), Vector2(14, 815)],
	[Vector2(175, 482), Vector2(262, 505), Vector2(278, 610), Vector2(240, 760), Vector2(95, 862)],
	[Vector2(-50, 58), Vector2(-205, 88), Vector2(-298, 235), Vector2(-298, 395), Vector2(-152, 478)],
	[Vector2(28, 996), Vector2(104, 1052), Vector2(126, 1146), Vector2(76, 1222), Vector2(14, 1258)],
	[Vector2(24, 226), Vector2(96, 266), Vector2(148, 347)],
	[Vector2(-284, 387), Vector2(-242, 206), Vector2(-192, 78)],
]
# Contorno de la isla, en sentido horario desde la playa de la salida.
const COAST := [
	Vector2(0, -44), Vector2(-60, -30), Vector2(-120, -8), Vector2(-185, 6), Vector2(-232, 22), Vector2(-292, 22), Vector2(-300, 74),
	Vector2(-262, 122), Vector2(-296, 190), Vector2(-338, 240), Vector2(-376, 268), Vector2(-370, 318), Vector2(-326, 352), Vector2(-322, 430),
	Vector2(-409, 421), Vector2(-438, 247), Vector2(-596, 139), Vector2(-742, 169), Vector2(-905, 107),
		Vector2(-1034, 216), Vector2(-1044, 418), Vector2(-906, 552), Vector2(-759, 515), Vector2(-742, 547),
		Vector2(-941, 574), Vector2(-1045, 732), Vector2(-986, 922), Vector2(-788, 1006), Vector2(-587, 889),
		Vector2(-435, 990), Vector2(-255, 967), Vector2(-176, 850),
	# Ensenada de la cornisa: el mar llega al pie de la carretera antes de la meta.
	Vector2(-104, 812), Vector2(-44, 800), Vector2(-19, 818), Vector2(-20, 846), Vector2(-52, 880), Vector2(-74, 920),
	# Istmo, bahía de los Veleros (abierta al oeste) y cabo norte.
	Vector2(-46, 975), Vector2(-12, 1012), Vector2(6, 1050), Vector2(4, 1110), Vector2(8, 1160), Vector2(-14, 1206), Vector2(-52, 1226), Vector2(-104, 1232), Vector2(-150, 1262), Vector2(-172, 1330), Vector2(-160, 1420), Vector2(-122, 1500), Vector2(-60, 1556), Vector2(20, 1570), Vector2(104, 1548), Vector2(172, 1480), Vector2(204, 1390), Vector2(222, 1290), Vector2(308, 1242), Vector2(451, 1363), Vector2(620, 1370), Vector2(770, 1225), Vector2(741, 1088),
		Vector2(667, 988), Vector2(845, 1022), Vector2(1002, 941), Vector2(1057, 747), Vector2(934, 594),
		Vector2(830, 560), Vector2(836, 397), Vector2(694, 294), Vector2(496, 345), Vector2(432, 531),
		Vector2(455, 655), Vector2(386, 706), Vector2(366, 590),
	Vector2(322, 512), Vector2(338, 420), Vector2(408, 356), Vector2(434, 250), Vector2(404, 140), Vector2(330, 92), Vector2(262, 44),
	Vector2(212, 4), Vector2(150, -18), Vector2(74, -52),
]
# Macizos: centro, radios, altura del escarpe y cumbres (posición, altura, radio).
# Cierran el paso a pie. El volcán es el tercero.
const VOLCANO := Vector2(312, 236)
const CRATER := 21.0
const PEAKS := [
	[Vector2(-60, 308), Vector2(80, 68), 13.0, [[Vector2(-102, 322), 60.0, 52.0], [Vector2(-14, 300), 46.0, 42.0]]],
	[Vector2(112, 590), Vector2(74, 64), 15.0, [[Vector2(72, 584), 60.0, 46.0], [Vector2(152, 600), 80.0, 52.0]]],
	[VOLCANO, Vector2(108, 108), 7.0, [[VOLCANO, 104.0, 112.0]]],
	[Vector2(-300, 655), Vector2(72, 132), 20.0, [[Vector2(-318, 600), 84.0, 78.0], [Vector2(-296, 690), 98.0, 88.0], [Vector2(-300, 752), 52.0, 56.0]]],
	[Vector2(318, 642), Vector2(44, 78), 17.0, [[Vector2(322, 660), 44.0, 52.0], [Vector2(312, 610), 30.0, 40.0]]],
	[Vector2(-318, 292), Vector2(34, 40), 9.0, [[Vector2(-324, 296), 19.0, 38.0]]],
	# Peñas a los dos lados de la carretera: la puerta de roca.
	[Vector2(-120, 455), Vector2(12, 14), 15.0, [[Vector2(-120, 455), 5.0, 14.0]]],
	[Vector2(-78, 491), Vector2(12, 14), 14.0, [[Vector2(-78, 491), 8.0, 14.0]]],
	[Vector2(-292, 178), Vector2(17, 21), 8.0, [[Vector2(-292, 178), 8.0, 20.0]]],
	# Cabo norte: el Colmillo, dentro de la última curva, y la sierra de levante.
	[Vector2(8, 1360), Vector2(48, 60), 15.0, [[Vector2(-10, 1350), 48.0, 40.0], [Vector2(24, 1378), 62.0, 44.0]]],
	[Vector2(180, 1330), Vector2(26, 62), 13.0, [[Vector2(182, 1318), 40.0, 40.0], [Vector2(176, 1362), 26.0, 32.0]]],
	[Vector2(-842, 336), Vector2(70, 58), 10.0, [[Vector2(-842, 336), 85.0, 68.0]]],
	[Vector2(-480, 633), Vector2(88, 110), 9.0, [[Vector2(-480, 633), 98.0, 80.0]]],
	[Vector2(634, 555), Vector2(66, 104), 15.0, [[Vector2(634, 555), 125.0, 64.0]]],
	[Vector2(464, 1044), Vector2(65, 77), 11.0, [[Vector2(464, 1044), 74.0, 60.0]]],
]
# Puentes de piedra: cualquiera cruza por ellos el río o la lava.
const CAUSEWAYS := [
	[Vector2(-172, 37), Vector2(-80, 5)],
	[Vector2(-116, 1285), Vector2(-24, 1254)],
	[Vector2(-68, 63), Vector2(-150, 105)],
	[Vector2(-282, 486), Vector2(-196, 494)],
	[Vector2(68, 305), Vector2(122, 325)],
	[Vector2(158, 392), Vector2(182, 440)],
	[Vector2(14, 446), Vector2(94, 498)],
	[Vector2(122, 696), Vector2(92, 758)],
	[Vector2(214, 690), Vector2(182, 768)],
]

# Carretera de todos: cruza el río, los torrentes y la colada por viaductos.
const HIGHWAY := [Vector2(0, 20), Vector2(38, 120), Vector2(20, 225), Vector2(45, 300), Vector2(20, 400), Vector2(-70, 440), Vector2(-125, 505), Vector2(-70, 580), Vector2(0, 625), Vector2(45, 725), Vector2(10, 805), MIRADOR,
	# Bajada al istmo, viaducto sobre la bahía y vuelta al Colmillo hasta la meta.
	Vector2(20, 975), Vector2(-30, 1040), Vector2(-80, 1110), Vector2(-62, 1195), Vector2(0, 1250), Vector2(70, 1285), Vector2(105, 1355), Vector2(70, 1435), GOAL]
# Las dos penínsulas tienen bahías interiores y pasos por ambos lados de la sierra.
const WEST := [Vector2(-282, 486), Vector2(-365, 478), Vector2(-462, 393), Vector2(-498, 283), Vector2(-612, 212),
		Vector2(-749, 248), Vector2(-870, 195), Vector2(-966, 266), Vector2(-975, 395), Vector2(-881, 472),
		Vector2(-755, 435), Vector2(-676, 470), Vector2(-647, 575), Vector2(-730, 647), Vector2(-870, 628),
		Vector2(-954, 741), Vector2(-923, 860), Vector2(-790, 920), Vector2(-676, 874), Vector2(-600, 784),
		Vector2(-517, 814), Vector2(-417, 904), Vector2(-286, 893), Vector2(-182, 789), Vector2(-84, 764),
		Vector2(10, 805)]
const EAST := [Vector2(182, 768), Vector2(261, 798), Vector2(354, 793), Vector2(461, 746), Vector2(541, 635),
		Vector2(515, 500), Vector2(575, 399), Vector2(690, 373), Vector2(759, 451), Vector2(733, 569),
		Vector2(775, 655), Vector2(904, 674), Vector2(985, 771), Vector2(938, 891), Vector2(806, 938),
		Vector2(682, 873), Vector2(586, 916), Vector2(565, 1028), Vector2(668, 1110), Vector2(678, 1213),
		Vector2(565, 1298), Vector2(439, 1264), Vector2(357, 1154), Vector2(250, 1143), Vector2(172, 1090)]
# Dos variantes transitables entre los mismos controles.
const ORCHARD := [WEST[3], Vector2(-566, 295), Vector2(-638, 279), Vector2(-720, 258), Vector2(-788, 214), WEST[6]]
const RIDGE := [EAST[10], Vector2(829, 695), Vector2(907, 739), EAST[12]]
const TRAILS := [
	[Vector2(0, 20), Vector2(-68, 63), Vector2(-150, 105), Vector2(-246, 270), Vector2(-292, 400), Vector2(-282, 486), Vector2(-196, 494), Vector2(-125, 505)],
	[Vector2(45, 300), Vector2(68, 305), Vector2(122, 325), Vector2(150, 345), Vector2(158, 392), Vector2(182, 440), Vector2(185, 475)],
	[Vector2(185, 475), Vector2(232, 520), Vector2(222, 600), Vector2(214, 690), Vector2(182, 768), Vector2(105, 805), MIRADOR],
	[Vector2(20, 400), Vector2(14, 446), Vector2(94, 498), Vector2(185, 475)],
	[Vector2(222, 600), Vector2(160, 672), Vector2(122, 696), Vector2(92, 758), Vector2(105, 805)],
	[Vector2(94, 498), Vector2(52, 526), Vector2(26, 572), Vector2(0, 625)],
	[Vector2(20, 975), Vector2(108, 1002), Vector2(172, 1090), Vector2(158, 1200), Vector2(70, 1285)],
	[GOAL, Vector2(-52, 1510), Vector2(-114, 1446), Vector2(-132, 1352), Vector2(-116, 1285), Vector2(-24, 1254), Vector2(0, 1250)],
	[Vector2(-246, 270), Vector2(-210, 153), Vector2(-196, 74), Vector2(-172, 37), Vector2(-80, 5), Vector2(-31, -15), START],
	WEST, EAST,
	[WEST[12], Vector2(-619, 674), WEST[19]],
	[EAST[3], Vector2(566, 705), Vector2(694, 721), EAST[10]],
	ORCHARD, RIDGE,
]
# Calzada fuera de la carretera: todo lo que recorre la carrera y las dos penínsulas
# enteras. Es solo superficie, sin explanación. Los atajos y las dos variantes siguen
# de tierra, y así el suelo dice qué camino es el principal.
static var PAVED := [
	WEST, EAST, TRAILS[11], TRAILS[12], TRAILS[0].slice(5), TRAILS[1], TRAILS[3], TRAILS[6], TRAILS[7],
	TRAILS[2].slice(4),
]
static var DIRT := [TRAILS[0].slice(0, 6), TRAILS[2].slice(0, 5), TRAILS[4], TRAILS[5], TRAILS[8], ORCHARD, RIDGE]
const PAVED_HALF := 5.6
# Tramos de la isla: tipo y trazado. Los extremos son nudos. En cada nudo se puede
# cambiar de elemento, y todos los de la carretera sirven a las doce especies.
# Altura de las copas sobre el suelo y radio en el que rebotan.
const CANOPY_TOP := 9.6
const CANOPY_REACH := 6.0
const LEGS := [
	["land", [Vector2(0, 20), Vector2(38, 120)]],
	["land", [Vector2(38, 120), Vector2(20, 225)]],
	["land", [Vector2(20, 225), Vector2(45, 300)]],
	["land", [Vector2(45, 300), Vector2(20, 400)]],
	["land", [Vector2(20, 400), Vector2(-70, 440)]],
	["land", [Vector2(-70, 440), Vector2(-125, 505)]],
	["land", [Vector2(-125, 505), Vector2(-70, 580)]],
	["land", [Vector2(-70, 580), Vector2(0, 625)]],
	["land", [Vector2(0, 625), Vector2(45, 725)]],
	["land", [Vector2(45, 725), Vector2(10, 805)]],
	["land", [Vector2(10, 805), MIRADOR]],
	["land", TRAILS[0]],
	["land", TRAILS[1]],
	["land", TRAILS[2]],
	["land", TRAILS[3]],
	["land", TRAILS[5]],
	["land", [Vector2(150, 345), Vector2(158, 392), Vector2(182, 440), Vector2(185, 475)]],
	["land", [Vector2(105, 805), MIRADOR]],
	["land", [Vector2(94, 498), Vector2(185, 475)]],
	["land", [Vector2(120, 678), Vector2(122, 696), Vector2(92, 758), Vector2(105, 805), MIRADOR]],
	["water", [Vector2(0, 20), Vector2(-62, 124), Vector2(10, 182), Vector2(38, 214), Vector2(20, 225)]],
	["water", [Vector2(20, 225), Vector2(62, 252), Vector2(84, 300), Vector2(97, 350), Vector2(82, 425), Vector2(20, 400)]],
	["water", [Vector2(20, 225), Vector2(62, 252), Vector2(84, 300), Vector2(97, 350), Vector2(82, 425), Vector2(30, 500), Vector2(-40, 560), Vector2(-70, 580)]],
	["water", [Vector2(20, 400), Vector2(76, 434), Vector2(30, 500), Vector2(-40, 560), Vector2(-70, 580)]],
	["water", [Vector2(-70, 580), Vector2(-120, 640), Vector2(-172, 692), Vector2(-120, 728), Vector2(-60, 745), Vector2(12, 762), Vector2(10, 805)]],
	["water", [Vector2(0, 20), Vector2(-66, 128), Vector2(-130, 215), Vector2(-200, 300), Vector2(-248, 400), Vector2(-236, 510), Vector2(-206, 604), Vector2(-172, 692), Vector2(-120, 728), Vector2(-60, 745), Vector2(12, 762), Vector2(10, 805)]],
	["lava", [Vector2(38, 120), Vector2(128, 150), Vector2(150, 225), Vector2(150, 345)]],
	["lava", [Vector2(0, 20), Vector2(128, 140), Vector2(150, 225), Vector2(210, 272), Vector2(220, 312), Vector2(190, 385), Vector2(150, 432), Vector2(94, 498)]],
	["lava", [Vector2(150, 345), Vector2(192, 380), Vector2(150, 432), Vector2(94, 498)]],
	["lava", [Vector2(0, 625), Vector2(14, 676), Vector2(60, 692), Vector2(105, 716), Vector2(105, 805)]],
	["wind", [Vector2(20, 225), Vector2(-10, 222), Vector2(-60, 284), Vector2(-40, 335), Vector2(-68, 398), Vector2(-70, 440)]],
	["wind", [Vector2(94, 498), Vector2(127, 560), Vector2(95, 618), Vector2(120, 678)]],
	# Copas: seta de impulso, un árbol por punto y caída en el nudo final.
	["leaf", [Vector2(20, 225), Vector2(32, 246), Vector2(37, 266), Vector2(41, 284), Vector2(40, 304), Vector2(37, 322), Vector2(36, 342), Vector2(31, 360), Vector2(23, 378), Vector2(20, 400)]],
	["leaf", [Vector2(-70, 440), Vector2(-55, 472), Vector2(-51, 494), Vector2(-50, 515), Vector2(-54, 534), Vector2(-62, 552), Vector2(-70, 580)]],
	["leaf", [Vector2(0, 625), Vector2(13, 642), Vector2(21, 661), Vector2(27, 680), Vector2(32, 699), Vector2(37, 717), Vector2(40, 735), Vector2(35, 752), Vector2(26, 768), Vector2(17, 785), Vector2(10, 805)]],
	["wire", [Vector2(0, 20), Vector2(45, 70), Vector2(-20, 420), Vector2(-70, 440)]],
	["wire", [Vector2(-70, 440), Vector2(-60, 468), Vector2(14, 815), MIRADOR]],
	["wire", [Vector2(185, 475), Vector2(175, 482), Vector2(95, 862), MIRADOR]],
	["wire", [Vector2(0, 20), Vector2(-50, 58), Vector2(-152, 478), Vector2(-125, 505)]],
	["air", [Vector2(0, 20), Vector2(-25, 190), Vector2(-60, 308), Vector2(-70, 440)]],
	["air", [Vector2(20, 400), Vector2(60, 520), Vector2(72, 590), Vector2(45, 725)]],
	["air", [Vector2(-70, 440), Vector2(-20, 560), Vector2(0, 625)]],
	["dig", [Vector2(20, 225), Vector2(-28, 285), Vector2(-72, 390), Vector2(-70, 440)]],
	["dig", [Vector2(94, 498), Vector2(112, 590), Vector2(120, 678)]],
	# Segunda mitad: del mirador al istmo, la bahía y el Colmillo.
	["land", [MIRADOR, Vector2(20, 975)]],
	["land", [Vector2(20, 975), Vector2(-30, 1040), Vector2(-80, 1110), Vector2(-62, 1195), Vector2(0, 1250)]],
	["land", [Vector2(0, 1250), Vector2(70, 1285)]],
	["land", [Vector2(70, 1285), Vector2(105, 1355)]],
	["land", [Vector2(105, 1355), Vector2(70, 1435), GOAL]],
	["land", TRAILS[6]],
	["water", [Vector2(20, 975), Vector2(-14, 1040), Vector2(-46, 1110), Vector2(-32, 1180), Vector2(0, 1250)]],
	["water", [Vector2(0, 1250), Vector2(-66, 1272), Vector2(-91, 1345), Vector2(-66, 1412), Vector2(-28, 1449), GOAL]],
	["lava", [Vector2(20, 975), Vector2(45, 1030), Vector2(59, 1092), Vector2(50, 1160), Vector2(36, 1212), Vector2(0, 1250)]],
	["wind", [Vector2(0, 1250), Vector2(2, 1284), Vector2(-20, 1319), Vector2(27, 1354), Vector2(-9, 1394), Vector2(18, 1434), GOAL]],
	["wire", [Vector2(20, 975), Vector2(28, 996), Vector2(14, 1258), Vector2(0, 1250)]],
	["air", [Vector2(0, 1250), Vector2(4, 1300), Vector2(10, 1366), GOAL]],
	["air", [MIRADOR, Vector2(30, 960), Vector2(26, 1110), Vector2(0, 1250)]],
	["dig", [Vector2(0, 1250), Vector2(-12, 1310), Vector2(26, 1425), GOAL]],
	["leaf", [Vector2(105, 1355), Vector2(102.5, 1375), Vector2(92, 1393), Vector2(84, 1412), Vector2(74, 1429), Vector2(60, 1443), Vector2(46, 1456), Vector2(32, 1469), Vector2(18, 1482), GOAL]],
	["land", [WEST[6], WEST[7], WEST[8], WEST[9], WEST[10], WEST[11], WEST[12], TRAILS[11][1], WEST[19]]],
	["land", [EAST[12], EAST[13], EAST[14], EAST[15], EAST[16], EAST[17], EAST[18], EAST[19], EAST[20], EAST[21], EAST[22], EAST[23], EAST[24]]],
	["land", ORCHARD], ["land", RIDGE],
	["land", WEST], ["land", EAST], ["land", TRAILS[11]], ["land", TRAILS[12]],
	["land", [WEST[1], WEST[0]]], ["land", [WEST[0], TRAILS[0][6], HIGHWAY[6]]],
	["land", [WEST[19], WEST[20], WEST[21], WEST[22], WEST[23], WEST[24], WEST[25]]],
	["land", [EAST[10], EAST[11], EAST[12], EAST[13], EAST[14], EAST[15], EAST[16],
		EAST[17], EAST[18], EAST[19], EAST[20], EAST[21], EAST[22], EAST[23], EAST[24]]],
	["land", [EAST[24], TRAILS[6][3], HIGHWAY[17]]],
	["land", [EAST[0], TRAILS[2][5], MIRADOR]],
	["leaf", [WEST[0], Vector2(-306, 482), Vector2(-328, 481), Vector2(-349, 480), WEST[1]]],
]

static var _rivers := RIVERS.map(func(item): return smooth(item[1]))
static var _lavas := LAVAS.map(func(item): return smooth(item[1]))
static var _canyons := CANYONS.map(func(line): return smooth(line))
static var _coast := smooth(COAST + [COAST[0]])
# La explanación sigue detrás de la parrilla y más allá de la meta.
static var _road := PackedVector2Array([Vector2(0, -8)]) + highway() + PackedVector2Array([GOAL + Vector2(0, 30)])
static var _trails := TRAILS.map(func(line): return PackedVector2Array(line))
static var _spans := []
static var _wires := []
static var _items := []
static var _solids := []
static var _solid_cells := {}
static var _decks := []
# Rejilla: suelo sin agua, superficie, distancia con signo a cada zona y rasante.
static var _floor := PackedFloat32Array()
static var _top := PackedFloat32Array()
static var _wet := PackedFloat32Array()
static var _hot := PackedFloat32Array()
static var _rock := PackedFloat32Array()
static var _gust := PackedFloat32Array()
static var _firm := PackedFloat32Array()
static var _shore := PackedFloat32Array()
static var _roadway := PackedFloat32Array()
static var _hills: FastNoiseLite
static var _crags: FastNoiseLite


# Recorta las esquinas una vez, conservando los extremos.
static func smooth(points: Array) -> PackedVector2Array:
	var line := PackedVector2Array([points[0]])
	for i in points.size() - 1:
		if i > 0:
			line.append(points[i].lerp(points[i + 1], 0.25))
		if i < points.size() - 2:
			line.append(points[i].lerp(points[i + 1], 0.75))
	line.append(points[-1])
	return line


static func rivers() -> Array:
	return _rivers


static func lavas() -> Array:
	return _lavas


# Tramos de carretera en alto: metro inicial y final sobre agua o lava.
static func spans() -> Array:
	if _spans.is_empty():
		var open := false
		for s in range(0, int(length_of(_road)), 2):
			var p := along(_road, s)
			# También sobre el mar: el viaducto de la bahía.
			var over := not Geometry2D.is_point_in_polygon(p, _coast) or line_distance(_coast, p) < 7.0
			for k in RIVERS.size() + LAVAS.size():
				var i := k - RIVERS.size()
				var line: PackedVector2Array = _rivers[k] if i < 0 else _lavas[i]
				over = over or line_distance(line, p) < (RIVERS[k] if i < 0 else LAVAS[i])[0] + 5.0
			if over and not open:
				_spans.append([s, s])
			if over:
				_spans[-1][1] = s
			open = over
	return _spans


static func canyons() -> Array:
	return _canyons


static func line_distance(line: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return sqrt(best)


# Distancia a la línea, metros recorridos hasta ese punto y su coordenada norte.
static func nearest(line: PackedVector2Array, p: Vector2) -> Vector3:
	var best := INF
	var found := Vector2.ZERO
	var index := 0
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var gap := p.distance_squared_to(q)
		if gap < best:
			best = gap
			found = q
			index = i
	var s := line[index].distance_to(found)
	for i in index:
		s += line[i].distance_to(line[i + 1])
	return Vector3(sqrt(best), s, found.y)


static func length_of(line) -> float:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


static func world(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, -p.y)


static func direction(heading: float) -> Vector2:
	return Vector2(sin(heading), cos(heading))


static func bearing(from: Vector2, to: Vector2) -> float:
	return atan2(to.x - from.x, to.y - from.y)


# Puente de piedra que pasa por ese punto, o -1.
static func bridge_at(p: Vector2) -> int:
	for i in CAUSEWAYS.size():
		var line: Array = CAUSEWAYS[i]
		var axis: Vector2 = line[1] - line[0]
		var share: float = (p - line[0]).dot(axis) / axis.length_squared()
		if share >= 0.0 and share <= 1.0 and absf((p - line[0]).cross(axis.normalized())) <= CAUSEWAY_HALF:
			return i
	return -1


static func deck(index: int) -> float:
	_survey_all()
	return _decks[index]


# De la playa a la meseta central y al mirador. Después baja a la bahía y sube a la meta.
static func ramp(north: float) -> float:
	return 2.0 + 13.0 * smoothstep(75.0, 405.0, north) + 12.0 * smoothstep(530.0, 830.0, north) - 21.0 * smoothstep(893.0, 1035.0, north) + 25.0 * smoothstep(1225.0, 1455.0, north)


# Superficie del río, el torrente y la lava. Baja hasta el mar en la desembocadura.
static func level(north: float) -> float:
	return lerpf(SEA_Y, ramp(north) - 0.6, smoothstep(-22.0, 100.0, north) * (1.0 - smoothstep(900.0, 960.0, north) + smoothstep(1222.0, 1300.0, north)))


# Rasante de la carretera: cambios de pendiente y un lomo en cada viaducto.
static func grade(s: float, north: float) -> float:
	var free := smoothstep(35.0, 120.0, north) * (1.0 - smoothstep(780.0, 855.0, north) + smoothstep(1240.0, 1300.0, north)) * (1.0 - smoothstep(GOAL.y - 110.0, GOAL.y - 35.0, north))
	var hump := 0.0
	for span in _spans:
		hump = maxf(hump, 1.0 - smoothstep(0.0, 46.0, maxf(span[0] - s, s - span[1])))
	return ramp(north) + free * 1.8 * sin(s * 0.0245) * (1.0 - hump) + 4.4 * hump


# Distancia a la orilla más próxima de una red y cota de su superficie.
static func _flow(network: Array, lines: Array, near: Array, p: Vector2, molten := false) -> Vector2:
	var best := Vector2(999.0, 0.0)
	for i in lines.size():
		var spot := _closest(lines[i], near[i], p)
		if spot.x - network[i][0] < best.x:
			best = Vector2(spot.x - network[i][0], spot.y)
	# La grieta de la bahía queda en alto. El agua del norte baja hasta el mar.
	return Vector2(best.x, ramp(best.y) - 0.6 if molten and best.y > MIRADOR.y else level(best.y))


# Segmentos que pueden ser el más cercano a algún punto a menos de reach de c.
static func _cull(line: PackedVector2Array, c: Vector2, reach: float) -> PackedInt32Array:
	var gaps := PackedFloat32Array()
	var best := INF
	for i in line.size() - 1:
		var gap := c.distance_to(Geometry2D.get_closest_point_to_segment(c, line[i], line[i + 1]))
		gaps.append(gap)
		best = minf(best, gap)
	var near := PackedInt32Array()
	for i in gaps.size():
		if gaps[i] <= best + 2.0 * reach + 0.1:
			near.append(i)
	return near


# Distancia, coordenada norte y segmento más cercano entre los elegidos por _cull.
static func _closest(line: PackedVector2Array, near: PackedInt32Array, p: Vector2) -> Vector3:
	var best := INF
	var north := 0.0
	var index := 0
	for i in near:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var gap := p.distance_squared_to(q)
		if gap < best:
			best = gap
			north = q.y
			index = i
	return Vector3(sqrt(best), north, index)


# Cumbres del macizo i en p, con aristas y cárcavas. edge vale 0 en el pie.
static func _massif(i: int, p: Vector2, edge: float) -> float:
	var peak: Array = PEAKS[i]
	var wrinkle := _crags.get_noise_2d(p.x, p.y)
	var high := 0.0
	for summit in peak[3]:
		var d: float = p.distance_to(summit[0])
		if i != 2:
			high = maxf(high, summit[1] * pow(maxf(0.0, 1.0 - d / summit[2]), 1.12))
		elif d < CRATER:
			high = summit[1] - 15.0 * smoothstep(CRATER, CRATER * 0.55, d)
		else:
			# Cono cóncavo con barrancos radiales.
			var gully := 0.5 + 0.5 * sin((p - VOLCANO).angle() * 11.0 + wrinkle * 3.0)
			high = summit[1] * pow(clampf((summit[2] - d) / (summit[2] - CRATER), 0.0, 1.0), 1.45)
			high *= 1.0 - 0.13 * gully * smoothstep(0.0, 26.0, d - CRATER)
	var shape: float = peak[2] * smoothstep(0.0, 0.11, edge) + high * smoothstep(0.0, 0.28, edge)
	return shape if i == 2 else shape * (0.86 + 0.34 * wrinkle)


# Una esquina de la rejilla, con los nueve campos en el orden de _survey_all.
# near trae los segmentos cercanos de cada línea para el bloque que contiene p.
static func _survey(p: Vector2, near: Dictionary) -> PackedFloat32Array:
	var coast := _closest(_coast, near.coast, p).x
	if not Geometry2D.is_point_in_polygon(p, _coast):
		coast = -coast
	# Calas y salientes menores, salvo en la playa de la salida.
	coast += 11.0 * _hills.get_noise_2d(p.x * 2.4 - 300.0, p.y * 2.4) * smoothstep(60.0, 120.0, p.distance_to(START))
	var water := _flow(RIVERS, _rivers, near.rivers, p)
	water.x = minf(water.x, p.distance_to(Vector2(LAKE.x, LAKE.y)) - LAKE.z)
	# Las cascadas caen en una poza.
	for i in [3, 4]:
		water.x = minf(water.x, p.distance_to(RIVERS[i][1][0]) - 11.0)
	var fire := _flow(LAVAS, _lavas, near.lavas, p, true)
	# La colada se apaga antes del agua y deja un paso de basalto.
	fire.x = maxf(fire.x, 7.0 - water.x)
	var channel := minf(water.x, fire.x)
	var fluid := water.y if water.x < fire.x else fire.y
	var way := _closest(_road, near.road, p)
	var bend := int(way.z)
	var metre: float = near.metres[bend] + _road[bend].distance_to(Geometry2D.get_closest_point_to_segment(p, _road[bend], _road[bend + 1]))
	var gorge := INF
	for i in _canyons.size():
		gorge = minf(gorge, _closest(_canyons[i], near.canyons[i], p).x)
	gorge -= WIND_HALF

	# Colinas, más suaves junto a las rutas de tierra y en las explanadas.
	var trail := 999.0
	for i in _trails.size():
		trail = minf(trail, _closest(_trails[i], near.trails[i], p).x)
	var calm := smoothstep(22.0, 75.0, p.distance_to(START)) * smoothstep(20.0, 70.0, minf(p.distance_to(GOAL), p.distance_to(MIRADOR)))
	calm *= smoothstep(30.0, 90.0, p.distance_to(Vector2(-30, 470))) * smoothstep(0.0, 34.0, gorge)
	calm *= lerpf(0.34, 1.0, smoothstep(6.0, 30.0, trail))
	var ground := ramp(p.y) + calm * (9.5 * _hills.get_noise_2d(p.x, p.y) + 3.4 * _hills.get_noise_2d(p.x * 2.7 + 900.0, p.y * 2.7))
	ground = maxf(ground, 0.4)
	if channel > 0.0:
		ground = lerpf(fluid + 0.7, ground, smoothstep(0.0, 26.0, channel))

	var rock := 999.0
	var relief := 0.0
	for i in PEAKS.size():
		var peak: Array = PEAKS[i]
		var r: float = ((p - peak[0]) / peak[1]).length()
		if r > 1.6:
			continue
		r += 0.10 * maxf(0.0, _hills.get_noise_2d(p.x * 3.0, p.y * 3.0 + 400.0)) * float(i < 6 or i > 8)
		rock = minf(rock, (r - 1.0) * minf(peak[1].x, peak[1].y))
		if r < 1.0:
			relief = maxf(relief, _massif(i, p, 1.0 - r))
	ground += relief * smoothstep(0.0, 14.0, gorge) * smoothstep(-1.0, 9.0, channel)

	# Explanación y taludes de la carretera.
	var road := grade(metre, way.y)
	if rock > 0.0:
		ground = lerpf(road, ground, smoothstep(9.5, 33.0, way.x))
	if channel < 0.0:
		ground = fluid - 3.2 * smoothstep(0.0, 6.0, -channel)
	# Playas donde el terreno es bajo, acantilados donde es alto.
	var reach := lerpf(36.0, 10.0, smoothstep(4.0, 14.0, ramp(p.y)))
	if p.distance_to(VOLCANO) < 170.0:
		reach = 13.0
	if channel > 0.0:
		ground = lerpf(SEA_Y, ground, smoothstep(0.0, reach, coast))
	if coast < 0.0:
		ground = minf(ground, SEA_Y - minf(9.0, -coast * 0.2))

	var wet := minf(coast, water.x)
	var top := SEA_Y if coast < channel else fluid
	var firm := way.x - ROAD_HALF
	if channel > 0.0 and firm < 9.0:
		ground = minf(ground, lerpf(road - 0.3, ground, smoothstep(-1.5, 2.0, firm)))
	return PackedFloat32Array([ground, top, wet, fire.x, rock, gorge, firm, coast, road])


static func _survey_all() -> void:
	if not _floor.is_empty():
		return
	spans()
	_hills = FastNoiseLite.new()
	_hills.seed = 41
	_hills.frequency = 0.0085
	_hills.fractal_octaves = 2
	_crags = FastNoiseLite.new()
	_crags.seed = 9
	_crags.frequency = 0.026
	_crags.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_crags.fractal_octaves = 3
	var metres := [0.0]
	for i in _road.size() - 1:
		metres.append(metres[-1] + _road[i].distance_to(_road[i + 1]))
	# Una franja de ocho filas por tarea, en bloques de 8 × 8 esquinas.
	# Cada tarea escribe solo sus filas.
	var rows := []
	rows.resize(ROWS + 1)
	var measure := func(band: int) -> void:
		var strip := []
		for y in range(band * 8, mini(band * 8 + 8, ROWS + 1)):
			strip.append(PackedFloat32Array())
		for left in range(0, COLS + 1, 8):
			var c := ORIGIN + Vector2(left + 3.5, band * 8 + 3.5) * CELL
			var cull := func(line): return _cull(line, c, 3.5 * CELL * sqrt(2.0))
			var near := {coast = cull.call(_coast), road = cull.call(_road), metres = metres, rivers = _rivers.map(cull),
				lavas = _lavas.map(cull), canyons = _canyons.map(cull), trails = _trails.map(cull)}
			for k in strip.size():
				for x in range(left, mini(left + 8, COLS + 1)):
					strip[k].append_array(_survey(ORIGIN + Vector2(x, band * 8 + k) * CELL, near))
		for k in strip.size():
			rows[band * 8 + k] = strip[k]
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, ceili((ROWS + 1) / 8.0), -1, true))
	var fields := []
	for k in 9:
		var field := PackedFloat32Array()
		field.resize((COLS + 1) * (ROWS + 1))
		var i := 0
		for row in rows:
			for x in COLS + 1:
				field[i] = row[x * 9 + k]
				i += 1
		fields.append(field)
	_top = fields[1]
	_wet = fields[2]
	_hot = fields[3]
	_rock = fields[4]
	_gust = fields[5]
	_firm = fields[6]
	_shore = fields[7]
	_roadway = fields[8]
	for line in CAUSEWAYS:
		_decks.append(level((line[0].y + line[1].y) / 2.0) + 1.1)
	_floor = fields[0]


# Interpola con los dos mismos triángulos que dibuja la malla.
static func _pick(field: PackedFloat32Array, i: int, u: float, v: float) -> float:
	var b := i + COLS + 1
	if u + v <= 1.0:
		return field[i] + u * (field[i + 1] - field[i]) + v * (field[b] - field[i])
	return field[b + 1] + (1.0 - u) * (field[b] - field[b + 1]) + (1.0 - v) * (field[i + 1] - field[b + 1])


# Zona y altura del suelo. raw da el terreno sin agua, puentes ni calzada. Con la
# altura del corredor, quien nada bajo un viaducto sigue en el agua y no salta al tablero.
static func probe(p: Vector2, raw := false, from := INF) -> Vector2:
	if _floor.is_empty():
		_survey_all()
	var gx := (p.x - ORIGIN.x) / CELL
	var gy := (p.y - ORIGIN.y) / CELL
	if gx < 0.0 or gy < 0.0 or gx >= COLS or gy >= ROWS:
		return Vector2(WATER, SEA_Y - (9.0 if raw else 0.0))
	var x := int(gx)
	var y := int(gy)
	var i := y * (COLS + 1) + x
	var u := gx - x
	var v := gy - y
	var wet := _pick(_wet, i, u, v)
	var hot := _pick(_hot, i, u, v)
	if not raw:
		if _pick(_firm, i, u, v) < 0.0:
			var road := _pick(_roadway, i, u, v)
			if from > road - 3.0 or wet > 0.0 and hot > 0.0:
				return Vector2(LAND, road)
		if wet < 5.0 or hot < 5.0:
			var bridge := bridge_at(p)
			if bridge >= 0:
				return Vector2(LAND, _decks[bridge])
	if wet < 0.0:
		return Vector2(WATER, _pick(_floor if raw else _top, i, u, v))
	if hot < 0.0:
		return Vector2(LAVA, _pick(_floor if raw else _top, i, u, v))
	var height := _pick(_floor, i, u, v)
	if _pick(_rock, i, u, v) < 0.0:
		return Vector2(WIND if _pick(_gust, i, u, v) < 0.0 else WALL, height)
	return Vector2(LAND, height)


# Carretera, senderos y puentes, para no plantar torres en medio.
static func on_track(p: Vector2) -> bool:
	return line_distance(_road, p) < 11.0 or _trails.any(func(line): return line_distance(line, p) < 8.5)


# Metros hasta la lava más próxima.
static func heat(p: Vector2) -> float:
	_survey_all()
	var g := (p - ORIGIN) / CELL
	if g.x < 0.0 or g.y < 0.0 or g.x >= COLS or g.y >= ROWS:
		return 999.0
	return _pick(_hot, int(g.y) * (COLS + 1) + int(g.x), g.x - int(g.x), g.y - int(g.y))


# Metros hasta la costa: positivos en tierra.
static func shore(p: Vector2) -> float:
	_survey_all()
	var g := (p - ORIGIN) / CELL
	if g.x < 0.0 or g.y < 0.0 or g.x >= COLS or g.y >= ROWS:
		return -60.0
	return _pick(_shore, int(g.y) * (COLS + 1) + int(g.x), g.x - int(g.x), g.y - int(g.y))


# Cota de la galería: bajo la rampa general y siempre por debajo del suelo.
static func tunnel(p: Vector2) -> float:
	return minf(ramp(p.y), probe(p).y) - 2.6


static func zone(p: Vector2, from := INF) -> int:
	return int(probe(p, false, from).x)


# Rectángulo que contiene la línea y un margen, para descartar pronto lo que queda lejos.
static func extent(line: PackedVector2Array, margin: float) -> Rect2:
	var area := Rect2(line[0], Vector2.ZERO)
	for p in line:
		area = area.expand(p)
	return area.grow(margin)


# El asfalto redondea 12 m alrededor de cada esquina de la carretera.
static func highway() -> PackedVector2Array:
	return rounded(HIGHWAY)


static func rounded(controls: Array) -> PackedVector2Array:
	var line := PackedVector2Array([controls[0]])
	for i in range(1, controls.size()-1):
		var pivot: Vector2 = controls[i]
		# Dos curvas seguidas se reparten el tramo si es corto.
		var a := pivot.move_toward(controls[i-1], minf(12.0, pivot.distance_to(controls[i-1]) * 0.48))
		var b := pivot.move_toward(controls[i+1], minf(12.0, pivot.distance_to(controls[i+1]) * 0.48))
		for j in 9:
			var u := j / 8.0
			line.append(a.lerp(pivot,u).lerp(pivot.lerp(b,u),u))
	line.append(controls[-1])
	return line


# Rutas abiertas a una especie. El segundo tipo de la forma adulta añade las suyas.
static func routes_for(character: int, stage: int) -> Array:
	var kinds := Affinity.types(Species.ELEMENTS[character], character, maxi(stage, 1))
	var travel: String = Species.travel_kind(character)
	var open := ["land", "leaf"]
	if Affinity.WATER in kinds:
		open.append("water")
	if Affinity.FIRE in kinds:
		open.append("lava")
	if Affinity.WIND in kinds:
		open.append("wind")
	if Affinity.ELECTRIC in kinds:
		open.append("wire")
	if travel in ["air", "dig"]:
		open.append(travel)
	return open


# Cables elevados: puntos cada 20 m, por encima del relieve cercano.
static func wires() -> Array:
	if _wires.is_empty():
		for cable in CABLES:
			var curve := smooth(cable)
			var total := length_of(curve)
			var count := ceili(total / 20.0)
			var spots := PackedVector2Array()
			for i in count + 1:
				spots.append(along(curve, total * i / count))
			var floors := []
			# Lo más alto del terreno en medio vano a cada lado, no solo bajo el punto.
			for i in spots.size():
				var high := 0.0
				for k in range(-4, 5):
					high = maxf(high, probe(along(curve, clampf(total * i / count + k * 2.5, 0.0, total))).y)
				floors.append(high)
			var line := PackedVector3Array()
			for i in spots.size():
				var top: float = floors[i]
				for k in range(maxi(0, i - 1), mini(floors.size(), i + 2)):
					top = maxf(top, floors[k])
				line.append(Vector3(spots[i].x, top + (4.0 if i in [0, spots.size() - 1] else 7.0), spots[i].y))
			# El tendido cuelga entre dos torres.
			for i in range(1, line.size() - 1, 2):
				line[i].y = maxf(floors[i] + 5.0, minf(line[i].y, (line[i - 1].y + line[i + 1].y) / 2.0 - 1.3))
			_wires.append(line)
	return _wires


static func along(line, s: float) -> Vector2:
	for i in line.size() - 1:
		var step: float = line[i].distance_to(line[i + 1])
		if s <= step:
			return line[i].lerp(line[i + 1], s / step)
		s -= step
	return line[-1]


# Punto del cable (este, altura, norte) a una distancia del principio, medida en planta.
static func wire_point(index: int, s: float) -> Vector3:
	var line: PackedVector3Array = wires()[index]
	for i in line.size() - 1:
		var step := Vector2(line[i].x, line[i].z).distance_to(Vector2(line[i + 1].x, line[i + 1].z))
		if s <= step:
			return line[i].lerp(line[i + 1], maxf(0.0, s) / step)
		s -= step
	return line[-1]


static func wire_length(index: int) -> float:
	var flat := PackedVector2Array()
	for p in wires()[index]:
		flat.append(Vector2(p.x, p.z))
	return length_of(flat)


# Cable más próximo en planta: índice, distancia al cable y posición a lo largo.
static func nearest_wire(p: Vector2) -> Dictionary:
	var best := {"index": -1, "gap": INF, "s": 0.0}
	for index in wires().size():
		var line: PackedVector3Array = wires()[index]
		var s := 0.0
		for i in line.size() - 1:
			var a := Vector2(line[i].x, line[i].z)
			var b := Vector2(line[i + 1].x, line[i + 1].z)
			var near := Geometry2D.get_closest_point_to_segment(p, a, b)
			if near.distance_to(p) < best.gap:
				best = {"index": index, "gap": near.distance_to(p), "s": s + a.distance_to(near)}
			s += a.distance_to(b)
	return best


# Construcciones con cuerpo: tipo, sitio, rumbo, radio y altura. Lejos de las rutas.
static func solids() -> Array:
	if not _solids.is_empty():
		return _solids
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var lanes := LEGS.map(func(leg): return PackedVector2Array(leg[1])) + [_road] + _trails
	for spot in [["lighthouse", Vector2(-268, 48)], ["lighthouse", Vector2(-346, 330)], ["lighthouse", Vector2(38, 934)],
			["mill", Vector2(-224, 66)], ["mill", Vector2(-168, 262)], ["mill", Vector2(-150, 805)], ["mill", Vector2(268, 545)],
			["mill", Vector2(212, 800)], ["mill", Vector2(92, 268)], ["mill", Vector2(-292, 498)]]:
		_raise_solid(spot[0], spot[1], rng.randf_range(-PI, PI), lanes)
	# Pueblo de la plaza, puerto, aldea del lago, caserío de los cerezos y mirador.
	for town in [[Vector2(-25, 478), Vector2(105, 66), 26], [Vector2(62, 12), Vector2(58, 40), 9],
			[Vector2(-112, 672), Vector2(40, 70), 8], [Vector2(176, 742), Vector2(66, 60), 9], [Vector2(62, 885), Vector2(62, 48), 7],
			# Puerto de la bahía, aldea del río y miradores del cabo.
			[Vector2(108, 1220), Vector2(40, 34), 6], [Vector2(-105, 1470), Vector2(44, 46), 7], [Vector2(120, 1470), Vector2(48, 44), 7]]:
		var built := 0
		for n in 260:
			if built == town[2]:
				break
			var at: Vector2 = town[0] + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * town[1]
			built += int(_raise_solid("house", at, bearing(at, along(_road, nearest(_road, at).y)), lanes))
	for spot in [["lighthouse", Vector2(222, 1176)], ["lighthouse", Vector2(-146, 1290)], ["lighthouse", Vector2(34, 1546)], ["mill", Vector2(-134, 1390)], ["mill", Vector2(150, 1540)], ["mill", Vector2(206, 1240)], ["mill", Vector2(96, 1140)],
			["lighthouse", Vector2(-997, 302)], ["lighthouse", Vector2(1011, 819)],
			["mill", Vector2(-573, 273)], ["mill", Vector2(-613, 305)], ["mill", Vector2(-678, 248)],
			["mill", Vector2(-701, 286)], ["mill", Vector2(-553, 319)], ["mill", Vector2(-532, 304)], ["mill", Vector2(-515, 319)],
			["mill", Vector2(425, 785)], ["mill", Vector2(452, 795)], ["mill", Vector2(482, 784)]]:
		_raise_solid(spot[0], spot[1], rng.randf_range(-PI, PI), lanes)
	return _solids


static func _raise_solid(kind: String, at: Vector2, heading: float, lanes: Array) -> bool:
	var radius: float = {"house": 4.6, "mill": 4.4, "lighthouse": 4.6}[kind]
	for dx in [-radius, 0.0, radius]:
		for dy in [-radius, 0.0, radius]:
			var corner := at + Vector2(dx, dy)
			if zone(corner) != LAND or shore(corner) < 9.0:
				return false
	if lanes.any(func(lane): return line_distance(lane, at) < radius + 8.5):
		return false
	if _solids.any(func(other): return other.at.distance_to(at) < radius + other.r + 5.0):
		return false
	var item := {"kind": kind, "at": at, "heading": heading, "r": radius, "y": probe(at).y, "tall": {"house": 8.0, "mill": 14.0, "lighthouse": 25.0}[kind]}
	_solids.append(item)
	var low := Vector2i(((at - Vector2.ONE * radius) / 16.0).floor())
	var high := Vector2i(((at + Vector2.ONE * radius) / 16.0).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			_solid_cells.get_or_add(Vector2i(x, y), []).append(item)
	return true


# Si una construcción ocupa ese punto a esa altura.
static func built_at(p: Vector2, y: float) -> bool:
	if _solids.is_empty():
		solids()
	for item in _solid_cells.get(Vector2i((p / 16.0).floor()), []):
		if y < item.y + item.tall and p.distance_to(item.at) < item.r:
			return true
	return false


# Objetos del mundo. Los aros solo sirven en vuelo.
# Copas por las que se salta. spots: sitio y altura; exit: donde se cae al final.
static var _canopies := []


static func canopies() -> Array:
	if _canopies.is_empty():
		for leg in LEGS:
			if leg[0] == "leaf":
				var spots := []
				for p in leg[1].slice(2, -1):
					spots.append(Vector3(p.x, probe(p).y + CANOPY_TOP, p.y))
				_canopies.append({"spring": leg[1][1], "spots": spots, "exit": leg[1][-1]})
	return _canopies


# Tríos de arcos opcionales. En el agua y la lava se apoyan en la
# superficie del canal y los del cielo se pueden alcanzar en vuelo.
const CHAINS := [
	["land", [Vector2(12, 49), Vector2(22, 79), Vector2(32, 106)]],
	["land", [Vector2(-545, 291), Vector2(-600, 287), Vector2(-659, 274)]],
	["land", [Vector2(811, 682), Vector2(867, 716), Vector2(923, 746)]],
	["air", [Vector2(-919, 283), Vector2(-924, 348), Vector2(-900, 410)]],
	["water", [Vector2(-13, 1040), Vector2(-35, 1081), Vector2(-55, 1128)]],
	["lava", [Vector2(46, 1035), Vector2(58, 1080), Vector2(54, 1130)]],
]


static func items() -> Array:
	if not _items.is_empty():
		return _items
	var list := _items
	for leg in LEGS:
		var kind: String = leg[0]
		if kind in ["wire", "dig", "leaf"]:
			continue
		var line: Array = leg[1]
		var total := length_of(line)
		if kind == "air":
			var peak: Vector2 = line[2]
			list.append({"kind": "ring", "at": peak, "y": probe(peak).y + 14.0})
			continue
		var s := 34.0
		var n := 0
		while s < total - 22.0:
			var at := along(line, s)
			var ahead := (along(line, s + 2.0) - at).normalized()
			var side := Vector2(ahead.y, -ahead.x)
			var type: String = ["orb", "pad", "orb", "rock"][n % 4] if kind == "land" else ["orb", "orb", "pad"][n % 3]
			var spot: Vector2 = at + side * [0.0, 2.5, -2.5][n % 3]
			var here := zone(spot)
			if here != WALL and not list.any(func(other): return other.at.distance_to(spot) < 16.0) and (type != "rock" or here == LAND):
				list.append({"kind": type, "at": spot, "y": probe(spot).y, "heading": atan2(ahead.x, ahead.y)})
			s += 42.0
			n += 1
	for n in canopies().size():
		var grove: Dictionary = canopies()[n]
		list.append({"kind": "spring", "at": grove.spring, "y": probe(grove.spring).y, "grove": n})
		for k in range(1, grove.spots.size(), 2):
			var top: Vector3 = grove.spots[k]
			list.append({"kind": "orb", "at": Vector2(top.x, top.z), "y": top.y + 1.2})
	for chain in CHAINS:
		var points: Array = chain[1]
		for k in points.size():
			var p: Vector2 = points[k]
			var y := probe(p).y
			if chain[0] == "air":
				y = maxf(y + 9.0, ramp(p.y) + 12.0)
			var heading := bearing(points[maxi(k - 1, 0)], points[mini(k + 1, points.size() - 1)])
			list.append({"kind": "arch", "at": p, "heading": heading, "y": y, "route": chain[0]})
	return list
