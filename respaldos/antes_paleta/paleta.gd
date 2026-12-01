extends RefCounted
class_name Paleta
## (24-11) Paleta del juego. Pedido del usuario: "no tan naranja" (luces, objetos, menu, GPS, interfaces).
## Direccion: mina con iluminacion LED / fluorescente (blanco neutro a frio), sombras gris acero, interfaz en
## blanco hueso frio con acento azul acero palido, y el ROJO del berilio como unico color fuerte (alarmas,
## peligro, monstruo). El ambar queda solo donde es fisico y chico (balizas giratorias, fuego, oxido, barro).

const INK := Color(0.88, 0.9, 0.9)            # texto principal
const ACCENT := Color(0.66, 0.8, 0.85)        # acento de interfaz (antes ambar)
const ACCENT_D := Color(0.3, 0.4, 0.44)       # acento apagado (lineas, segmentos vacios)
const WARN := Color(1.0, 0.3, 0.24)           # alerta / berilo
const LCD_FG := Color(0.72, 0.9, 0.94)        # pantalla del GPS (retroiluminacion blanca fria)
const LCD_FG_D := Color(0.28, 0.4, 0.45)
const LCD_BG := Color(0.02, 0.028, 0.034)
const LAMP := Color(0.93, 0.96, 1.0)          # luminaria LED de faena


## Luz: los tonos naranja/ambar/amarillo pierden casi toda la saturacion (blanco neutro con un leve frio).
## Los rojos (alarmas, berilo) y los azules/verdes no se tocan. Las fuentes muy saturadas (balizas) conservan
## algo de su tono para seguir leyendose como senal.
static func light(c: Color) -> Color:
	var h := c.h
	if h < 0.03 or h > 0.19 or c.s < 0.05:
		return c
	var s := c.s * (0.5 if c.s > 0.8 else 0.18)
	var o := Color.from_hsv(h, s, c.v, c.a)
	o.b = minf(1.0, o.b * 1.04 + 0.02)
	return o


## Interfaz: un color ambar/naranja pasa al acento acero conservando su brillo y su transparencia.
static func ui(c: Color) -> Color:
	var h := c.h
	if h < 0.04 or h > 0.19 or c.s < 0.2:
		return c
	return Color.from_hsv(0.535, minf(c.s * 0.3, 0.24), c.v * 0.92, c.a)
