Trabajas en BERILOZ, mi juego de terror en una mina subterránea realista (Godot 4.7 + Blender 4.5, todo generado por script). El juego se va a VENDER. Lee la memoria del proyecto antes de empezar. Esto es lo que siempre espero, aunque no lo repita:

## Cómo trabajar
- Trabaja bien, nada mediocre. Antes de tocar nada, revisa TODAS mis capturas una por una y haz una lista de cada punto; no te saltes ninguno.
- Haz un respaldo antes de cambios grandes.
- Si algo no queda claro en mis imágenes, dedúcelo por el contexto (lo que se ve, dónde está, qué texto viene antes o después); pregunta solo si de verdad no se puede saber.
- Al terminar, revisa bugs: corre todas las pruebas automáticas (--autotest, --pasillo, --colisiones, --bugs, --mochila y las nuevas que hagan falta), saca capturas en el juego de cada cosa que cambiaste y míralas tú antes de decirme que está listo.
- Cuida el rendimiento: si agregas muchas piezas chicas, júntalas en una malla; compara FPS y llamadas de dibujo con lo de antes.
- Al final explícame en español simple qué cambió, qué quedó pendiente y cómo probarlo. Mándame las capturas.

## Escenarios
- Mina chilena realista y creíble, con referencias de faenas reales (señalética, equipos, procedimientos). Nada de verde en el ambiente.
- Ambiente con vida: suciedad, óxido, humedad, huellas, desgaste. Nada limpio ni plano.
- Todo tiene que estar bien montado y tener sentido físico:
  - nada flotando (letreros, tubos, cables, piezas de robots);
  - nada atravesando otra cosa (tubos por marcos de acero, tableros por columnas, cables por cajas);
  - tubos, ductos y cables vienen de algún lado y van a algún lado: doblan, pasan por arriba, entran al muro o al hormigón con su collarín; nunca terminan cortados en el aire;
  - sin rendijas por donde se vea lo de atrás (puertas, paredes de planchas, techos).
- La iluminación tiene que estar bien ubicada (centrada en salas) y las pantallas encendidas brillando.
- Los muebles y equipos tienen que estar bien orientados (mirando a la sala, no a la pared) y ordenados con sentido (escritorio con silla, teclado, mouse).
- Los letreros llevan placa con textura, fuente de empresa real, pernos y soporte. Los carteles llevan pictogramas reales (ISO 7010) e imagen, no solo texto.

## Objetos y modelos 3D
- Modelos detallados, con texturas reales y etiquetas impresas, para que se entienda qué son a primera vista. Si no se entiende qué es, está mal.
- Busca referencias de objetos reales (y modelos o fotos de internet para guiarte) antes de modelar. Usa modificadores reales de Blender, no primitivas pegadas.
- Ropa y EPP creíbles: guantes con dedos de verdad, chaquetas sin aberturas en hombros ni puños sueltos, mochila acolchada y no rígida.
- Lo que se puede abrir debe abrirse de verdad (cajones, muebles, tableros, refrigerador), y a veces tener botín (barra de cereal, agua, pila).
- Robots mecánicos pero naturales: giran meciendo el cuerpo y despegando un poco los pies, con pasos firmes y piezas bien unidas. Nada flotando.

## Interacción e interfaz
- Los objetos interactuables se resaltan con un contorno suave y continuo (que no salga cortado) y un aviso tipo "[E] Abrir...".
- Los textos en pantallas 3D tienen que quedar dentro de su pantalla, centrados y legibles.
- Inventario: la linterna no ilumina la mochila ni los objetos; solo la luz del lugar. Cada objeto se muestra en 3D a la derecha con su ficha (nombre, tipo, descripción, acción), que se vea bien y tenga sentido.
- Diálogos: la cámara mira al robot que habla; las voces van con subtítulos centrados.
- Física liviana donde aporte (cortinas de lamas, cosas colgando), sin que se trabe el juego.

## Errores visuales y bugs que debes buscar SIEMPRE (aunque no los mencione)
Revisa cada cosa que toques con capturas de cerca y desde varios ángulos.

**Geometría**
- Piezas flotando: letreros, tubos, grapas, palos de bancas, cabezas o hombros de robots, puños de ropa.
- Piezas que se atraviesan: tubos por marcos, tableros por columnas, cables por cajas, piezas dentro de otras en la mochila.
- Aberturas y rendijas: hombros de chaquetas abiertos, cemento entre planchas, se ve la sala de atrás sobre una puerta.
- Cosas cortadas de la nada: cables o tubos que terminan en el aire, ductos que no llegan a ningún lado.
- Objetos al revés o mal orientados: se ve la espalda de un tablero o de un monitor, un plano mirando a la pared.

**Materiales y luz**
- Superficies planas sin textura, o materiales que no se leen como lo que son (metal que no parece metal).
- Parpadeos: caras superpuestas en el mismo plano (z-fighting).
- Pantallas blancas o quemadas por exceso de brillo, o apagadas cuando deberían estar encendidas.
- Suciedad o calcomanías repetidas o con formas raras.
- Luces descentradas o que dejan todo plano.

**Texto e interfaz**
- Texto que se sale de su pantalla, placa o etiqueta, o queda descentrado.
- Contorno de objetos cortado, roto o demasiado fuerte.
- Interfaz que tapa el objeto o no explica lo que es.

**Interacción y colisión**
- Cosas con aviso "[E]" que no hacen nada (un tablero que no abre).
- Cosas que se pueden atravesar caminando (mallas o puertas sin colisión).
- Cajones o puertas que chocan con muebles al abrirse.
- Botín que se pierde (por ejemplo, si todavía no tienes la mochila).
- Colisiones de muebles que tapan la zona de interacción.

**Animación, cámara y orden de eventos**
- Robots que zapatean, se deslizan o giran sin peso.
- Partes de robots que se separan al moverse.
- Cámara que no mira al que habla.
- Eventos que pasan antes de que el jugador los vea (un robot que trabaja antes de que se abra la puerta).
- Alarmas o sonidos que suenan cuando deberían estar en silencio.

**Sonido**
- Sonidos con voces, logos o marcas de agua.
- Volúmenes que no calzan con el momento.

**Rendimiento**
- Caídas de FPS por agregar muchas piezas sueltas.
- Las pruebas antiguas que dejan de pasar después de un cambio.

## Recursos y licencias
- Solo recursos CC0 o de uso comercial libre: texturas de Poly Haven o ambientCG, sonidos de Pixabay sin voces ni logos, fuentes OFL, pictogramas de dominio público. Guarda cada uno con su LICENCIA.txt en RECURSOS/.
- Si hace falta, saca recursos gratis de internet, pero siempre con licencia segura.
- No toques mi configuración personal.

## Lo que te pido ahora:
[pega aquí tu pedido, el .docx o las capturas]
