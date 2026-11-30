# Beriloz · Revisión artística 04 · cómo seguir

Encargo: `D:\Descargas 2\BERILOZ_Prompt_Maestro_para_Claude.txt` y el informe
`D:\Descargas 2\BERILOZ_Informe_Arte_Optimizacion_y_Guion_Claude.pdf` (14 páginas).
Regla del encargo: hacer UNA galería, entregar antes/después con medidas, pedir aprobación y recién
entonces replicar. La matriz de huecos de guion va aparte y no se cambia la historia sin aprobación.

## Galería elegida
Galería de transporte norte del nivel -640: eje x = 81, de z = 34.5 (salida de la estación del pique) a
z = 64.5 (cruce 4). Portal del taller en el muro este (z 40.5–43.5), portal del comedor en el muro oeste
(z 49.5–52.5). Se construye en `godot/game/mine640.gd`, función `_run` (llamada desde `_services`).

## Hecho hasta ahora
1. **Copia del proyecto**: `respaldos/proyecto_antes_revision04/` (godot sin `.godot`, más `tools`).
2. **Medición base**: prueba nueva `--slice` en `godot/game/world.gd` (`_slice_bench`, 7 cámaras fijas en
   `SLICE_CAMS`, con y sin energía, más un recorrido caminando). Guarda `renders/slice_<tag>.json` y
   capturas `renders/juego_slice_<tag>_<camara>_<estado>.png`.
   - `tag=antes` ya está corrido: 5,6–7,8 ms por cuadro, 550–1040 draw calls, 985 MB de video (768 MB texturas).
3. **Texturas**: 109 archivos de `godot/textures/env` ahora tienen mipmaps y 65 de ellos compresión de video
   (BPTC, `compress/normal_map=2` para no romper el triplanar del shader). Ya reimportado.
   - `tag=mip` ya está corrido: 4,8–6,5 ms por cuadro, texturas 677 MB. Es el efecto aislado de este cambio.
4. **Piezas nuevas en Blender**: `tools/build_props_r04.py` exporta `godot/models/props_r04.glb` (15 piezas
   `gn_*`: ménsula triple, tubo liso, coplas de acero y HDPE, codo, pera, gancho portacables, perno con
   planchuela, toma de servicio, caja de derivación, ventilador auxiliar, carcasa de letrero de evacuación,
   delineador, tarjeta, válvula). Vistas en `renders/props_r04/`. **Todavía no se cargan en el juego.**

## Lo que falta, en orden
1. `godot/game/props.gd` `_init`: cargar también `res://models/props_r04.glb` (mismo bucle de `P_`).
   Después `godot --headless --path godot --import` para que Godot importe el glb nuevo.
2. Señalética y etiquetas con PIL (script nuevo `tools/make_labels_r04.py`, fuentes en `RECURSOS/fuentes`):
   etiquetas de línea (aire, agua, drenaje con flecha), evacuación verde (JAULA 1 ← / REFUGIO →), bocina,
   velocidad 10 km/h, cruce de equipos, estación de aforo V-03, placas PK 0+010/020/030, rótulo de la toma
   T-01, pizarra de avisos del turno C (letra Caveat).
3. Servicios nuevos solo en esta galería (dejar el resto con `_run` viejo; el cambio de estilo ocurre en el
   cruce 4, donde las cañerías ya suben al techo):
   - **Muro este, alto** en `gn_mensula3` cada 3 m: aire comprimido (acero, y +0.27), agua industrial (HDPE,
     y 0) y drenaje del sumidero (HDPE grueso, y −0.33). Centros en `LINES` del script de Blender. Altura del
     origen de la ménsula ≈ 2,35 m. Coplas cada 6 m, codos en los quiebres, etiquetas cada ~9 m.
   - Aire y agua vienen del pique y van al sur; el drenaje viene del sumidero y sube por el pique.
   - Toma de servicio `gn_toma` junto al portal del taller; ramal de agua que cruza el techo al comedor.
   - **Muro oeste**: cables en `gn_gancho` cada 1,5–3 m (fuerza, alumbrado, comunicaciones), `gn_caja` en
     cada luminaria.
   - **Sin ducto de ventilación en este tramo**: es la galería de entrada de aire fresco desde el pique. El
     ducto empieza en un `gn_ventilador_aux` al sur del cruce 4 y va a la frente G7. El ventilador principal
     es extractor (galería de ventilación, al este del cruce).
4. Roca y shotcrete (`godot/game/terrain.gdshader`): la malla electrosoldada visible solo en parches, juntas
   de proyección y reparaciones claras, arreglar la tierra estirada en la base del muro (el piso usa
   proyección plana en pendiente), cuneta húmeda al pie del muro oeste hecha en el shader. Pernos
   `gn_perno` en malla de 1,2 m por MultiMesh.
5. Luz: luminarias en la salida de la estación, portal del taller, portal del comedor y llegada al cruce (no
   equidistantes), blanco neutro, sombra solo en los portales. Letreros verdes de evacuación a batería.
6. Detalles de historia (solo canon): huellas de seis pares de botas hacia el sur y ninguna de vuelta,
   shotcrete desprendido y polvo bajo una grieta nueva (retumbo de las 03:12), pizarra de avisos del turno C,
   marcas de topografía.
7. Medir de nuevo con `--slice tag=despues`, armar comparación antes/después con las mismas cámaras.
8. Entregables: PDF de antes/después con medidas, plano de servicios (origen y destino de cada línea),
   lista de archivos, materiales y licencias, y **aparte** la matriz de huecos de guion L01–L12 del informe
   con propuesta y estado "pendiente de aprobación". Pedir aprobación antes de tocar otras zonas.

## Comandos
```bash
# Godot (no está en PATH)
GD="$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe"
cd godot
"$GD" --path . res://game/game.tscn -- --autotest --slice tag=despues     # medición y capturas
"$GD" --path . res://game/game.tscn -- --autotest --mina640 --novsync     # recorrido completo del -640
"$GD" --path . res://game/game.tscn -- --autotest --colisiones            # debe dar 5 casos (los de siempre)
"$GD" --path . res://game/game.tscn -- --autotest --flotando sinfotos
"$GD" --path . res://game/game.tscn -- --autotest --viaje                 # bajada en la jaula
"$GD" --headless --path . --import                                        # tras cambiar glb o .import
# Blender
"/c/Program Files/Blender Foundation/Blender 4.5/blender.exe" -b -P tools/build_props_r04.py -- --tiles
```

## Reglas del dueño del proyecto (siguen vigentes)
- Solo recursos CC0 o de uso comercial libre, cada uno con su `LICENCIA.txt` en `RECURSOS/` (el juego se vende).
- Respaldo antes de cambios grandes, correr las pruebas y mirar las capturas antes de dar algo por hecho.
- Textos sin tono de IA: oraciones completas, nada de "No es X. Es Y".
- Nada flotando; cada objeto con sentido donde está; modelos detallados hechos con modificadores de Blender.
- Explicar al final en español simple: qué cambió, qué falta, cómo probarlo, con capturas.
- No tocar su configuración personal.

## Cambios de esta sesión que ya están en el juego (antes de la revisión 04)
Bajada al -640 en la jaula (`game/jaula.gd`, `world._cage_ride`, `base._top_shaft`, `mine640._shaft`), mochila
3D por bolsillo, rótulos de robots, PDFs `renders/BERILOZ_zonas.pdf` y `renders/BERILOZ_historia.pdf`
(`tools/make_pdf_zonas.py`, `tools/make_historia_pdf.py`).

---
## ESTADO AL CORTE DEL 16-11 (tarde) · leer esto primero
Hecho y funcionando (capturas `renders/juego_slice_d3_*.png`, medicion `renders/slice_d3.json`):
- `godot/game/galeria_norte.gd` (nuevo): servicios de la galeria norte (mensulas triples, tres lineas rectas con
  coplas, alza sobre el portal del taller, toma T-01, ramal al taller y al comedor, cables en ganchos, cajas,
  cuatro luminarias, letreros de evacuacion, senaletica, pernos, huellas, grieta). Reserva de espacio en muros
  (`_slot`/`_free`) para que nada se monte sobre otra cosa.
- `mine640._run` acepta opciones (`from`, `duct_from`, `tap`, `open_start`, `open_end`, `trim_end`) y ya no funde
  las canerias de aire y agua (el agua cruza 24 cm mas abajo y sube 26 cm mas adentro).
- `tools/make_labels_r04.py`: texturas `godot/textures/env/r04_*.png`.
- Roca (`level.gd`): campo de ocupacion cubico (`_occ_field`), `SUB = 8`, puntos de muro proyectados al contorno
  (`_wall_pt`), techo y muros con caras hacia adentro (se acabaron los pliegues oscuros en las esquinas).
- `terrain.gdshader`: sin franja chorreada, tierra solo en los primeros 10 cm del muro, triplanar con normal real.
- Notas de papel: ya no van en muros (`mine640.desk_note`, con portapapeles las de registro).
- Prueba nueva: `-- --autotest --vistas v=x,y,z,mx,my,mz,nombre [luz] [quien] [malla]`.
- Correr siempre con `--windowed --resolution 1280x720` para comparar con las mediciones anteriores.

FALTA (en este orden):
1. Revisar la salida de `--flotando sinfotos`: salieron avisos nuevos. Las marcas de linea (cilindros de 0,5-0,75 m
   en x 82, y 1,95-2,58) son falsos positivos, hay que excluirlas de la prueba. Revisar de verdad: camilla y
   botiquin del cruce (85.3, 66.5), chaquetas del comedor (66, 46.7), estantes del taller (103.6, 35.3) y del
   polvorin (88-92, 106): las esquinas de las salas ahora son redondeadas y pueden haber quedado metidos o
   separados. La pizarra (79.44, 1.51, 47.6) queda 6 cm metida en la roca.
2. Correr `--colisiones`, `--viaje`, `--mina640` completo y `--monkey`; revisar zona 2 (usa la misma roca).
3. Mochila: mejorar textura y formas (pedido del usuario, no se alcanzo a empezar).
4. Suciedad y piedras chicas en mas zonas; cuneta humeda al pie del muro oeste.
5. Medicion final `--slice tag=despues`, PDF antes/despues, plano de servicios, lista de licencias y la matriz
   de huecos de guion L01-L12 (pendiente de aprobacion).
Costo medido hasta ahora (1280x720, RX 580): de 4,8-6,5 ms a 5,3-7,1 ms por cuadro; texturas 677 -> 721 MB.

---
## CORTE 16-11 15:10 · Cambios y Mejoras.docx (leer primero)
Hecho en codigo (respaldo en respaldos/antes_cambios_y_mejoras/): letreros y carteles sobre la malla con escuadras (level.sign_standoff), teclado y sensores (texto centrado, sin z-fighting), estante de autorrescatadores movido a z -30, balizas al centro, letrero S-2 corrido, alimentador (puerta por dentro pintada, muro del nicho en shotcrete), zona en reparacion con andamio (corridor._damage, props andamio/carrete/cono/trinquete en tools/build_props_r04.py), pizarra con dibujos (tools/make_cambios_tex.py), foto del turno (tools/make_foto_turno.py), plano de evacuacion visible, fuga de aire como vapor, robots giran por tramos al caminar (robot.gd), mochila con funditas y picota/cizalla a los costados (world._bag_sides, kind belt).
VERIFICADO con capturas (renders/juego_v_*.png): letreros, teclado, sensor, estante, telefono, subestacion, andamio, tarjeta, eslingas, foto, plano.
SIN VERIFICAR (se corto justo despues de corregir un error de sintaxis en _bag_sides): mochila (correr --mina640 solo=ui y mirar juego_ui_mochila_*), pizarra con el brillo corregido, vapor de la fuga, alimentador abierto, giro de MULA-7 y del guardia. Tampoco se corrieron --pasillo, --bugs, --colisiones, --monkey, --viaje, --zona2 despues de estos cambios.
Siguen pendientes los puntos FALTA de la revision 04 de mas arriba.

## AVANCE 16-11 (noche)
Hecho:
- Sonidos del usuario (RECURSOS/ + godot/audio): menu_select (elegir/confirmar en el menu), menu_apagar (Bajar a la mina,
  reemplaza los clics de interruptor), mochila_equipar (_take_pack, primera vez), respiracion_cansado (player.gd al
  quedar sin aliento, solo fuera de pruebas). Quitados jaula_llega + "puerta" al empezar (_start_play). En la jaula ya no
  suena "cierre" (es un cierre de mochila): ahora golpes_metal/cerrojo (world._cage_ride y mine640._cage_leaves).
- Botiquin del cruce: estaba 50 cm separado del muro; ahora va sobre las canerias, medido con wall_at a 1,98 m.
- level._seat_sign inclina los letreros para seguir la boveda (meta "noplumb" lo evita). qa_flota ignora la zona de
  lectura del propio letrero (la pizarra salia "metida 6 cm" por eso). Monkey acepta mode "cutscene" (viaje en jaula).
- Mochila v2 en tools/build_props_r04.py (mochila2, pisa a la de props.glb): se angosta arriba, tapa abombada, ribetes,
  tiradores de cierre con cordon, parches de goma. Textura propia tools/make_cordura.py -> textures/env/cordura(_n).png.
  PACK_GUSSET ajustado al angostamiento. Respaldo: respaldos/build_props_r04_antes_mochila.py y props_r04_antes_mochila.glb.
- Pruebas: colisiones 5 (las conocidas), viaje ok, mina640 rapido ok, monkey 1 (era la jaula, ya aceptada), letreros 0.
  Los FLOTA restantes revisados en captura son falsos positivos (colgadores de tubos, luminarias colgadas, estantes).
Falta: mas suciedad/piedras chicas y cuneta humeda; ducto 94->85 en z=69,6 sin conectar; entregables (slice despues,
PDF antes/despues, plano de servicios, lista de assets/licencias, matriz L01-L12) y pedir aprobacion.
- (16-11 noche, 2) galeria_norte._dirt(): cuneta de 30 cm al pie del muro oeste con agua que corre al sur (shader con
  normal que se desplaza y brillo de canto), borde de marina compactada (malla con perfil redondeado), plancha
  galvanizada sobre la cuneta en el portal del comedor, manchas humedas, ~970 piedras (gravilla, piedras chicas,
  bolones medio enterrados) en una MultiMesh de canto rodado. Pizarra movida 60 cm al sur del portal (alli el muro
  se curva y quedaba separada 7 cm). Pruebas: letreros 0, colisiones 5 (las conocidas), monkey 0.

## ENTREGABLES (16-11 noche, 3)
- `python tools/make_entrega_rev04.py` genera en la raiz: BERILOZ_Revision04_Entrega.pdf (portada con estado, 7 paginas
  antes/despues con las camaras de --slice, rendimiento desde slice_antes.json y slice_despues.json, plano de servicios
  dibujado en el script, tabla origen/destino, recursos y licencias, pruebas y pendientes) y
  BERILOZ_Revision04_Matriz_Guion.pdf (L01-L12 con propuesta, todo PENDIENTE; nada de eso esta en el juego).
- Gravilla: las piedras de menos de 3,5 cm usan una esfera de 36 triangulos y se cortan a 18 m (antes todas con la malla
  detallada sumaban ~240 mil triangulos). --slice completo tarda mas de 25 min: usar timeout de 3400 s.
- Mochila: picota y cizalla pegadas al costado (world._bag_sides).
Falta: aprobacion artistica del usuario, prueba manual jugando, ducto del cruce 4 (z=69,6), medir a 1080p, revisar zona 2.

## GUION L01-L12 (18-11, el usuario: "sigamos como tu recomiendes")
Respaldo previo: respaldos/antes_guion_L01-L12/ (todos los .gd y make_historia_pdf.py).
En el juego: L01 (doc AUTORIZACION en TERM_DOCS, 3 lineas nuevas del CENTINELA, objetivo "Inspecciona el nivel -640...",
la radio de Paz cambia el objetivo), L02 (mine640._aux_panel: malla_aux + fusible; _power_panel solo informa; candado
queda; ev g7_hint avisa en la puerta G7; prueba de progresion actualizada), L04 (cuaderno Opalinski + resumen BRL-Z),
L05 (CAGE_RETURN_S = 90, tres timbres, letrero bajo JAULA 1), L06 (rotulo BATERIA 3 h en _emergency), L07 (tambor rojo
en la batea del taller k==2 + decal_fluido bajo el scoop), L09 (nota Registro del sondaje G7-13), L10 (doc GUIA DE
DESPACHO en TERM_DOCS). L03 diferido a la zona 2; L08/L11 verdad de autor en la ultima pagina de la matriz; L12 restriccion.
Receta cable+cinta=empalme sigue existiendo pero ya no se usa. PDFs regenerados: historia, dialogos, matriz.

## TUBOS REALISTAS (18-11)
pipe_paint.gdshader (triplanar de mundo: los tramos estirados ya no rayan la textura) con PaintedMetal002/Metal016 de
ambientCG: desconchados con acero y oxido, polvo arriba, mugre abajo y chorreos. props.pipe_paint(col, bare). Usado en
pipe_air/pipe_water (mine640, base), M_duct_gray y M_pipe_steel. P_tubo y P_codo rehechos suaves de 24 lados en
build_props_r04.py (tubo_suave, codo_suave). Respaldo: respaldos/*_antes_tubo.*

## BUGS DEL USUARIO (18-11, tarde)
Plano de evacuacion del pasillo sin interaccion; solera de la cuneta del pasillo 1 cm sobre el piso (z-fighting);
cerchas del pasillo con pipe_paint negro; lavaplatos con reborde (meson2 en build_props_r04.py); chaquetas con
cloth.gdshader (props.cloth); planchas de acero en el brocal del pique de arriba (base._top_shaft); sin timbres al
bajar (world._cage_ride) ni al volver la jaula (mine640._cage_leaves); carga de la estacion -640 ordenada y con zuncho;
tablero del sumidero sobre pedestal; ducto 94->85 quitado y ducto del ventilador con cadenas; cable de la
subestacion empalmado al de la galeria (run_tap "sub"); cables apoyados en sus colgadores. qa_flota avisa "EN AGUA".
Vistas nuevas en --bugs: brocal, pas_plano, pas_cuneta, pas_cercha, chaquetas_cerca.
- El "mueble hundido en el agua" era el meson de la subestacion: wall_at medido por la abertura sur lo dejaba en el
  tunel del desague. Ahora es un banco_trabajo dentro de la sala (x 97,6, muro sur). Foco tripode del pasillo
  separado del muro. --colisiones: 4 (antes 5).

### 18-11 (tarde) camilla y zocalo
- Camilla del cruce 4: estaba con el centro en el piso (media enterrada, la prueba de flotantes la marcaba en y -1.05). Ahora cuelga de sus ganchos en el muro, pie a 10 cm del suelo.
- terrain.gdshader: el corte piso/shotcrete se mide por altura, no por la normal; desaparece la franja anaranjada dentada del zocalo. Respaldo en respaldos/antes_camilla/.

### 18-11 ambiente del -640 (ideas 6-10, 14, 15, 24-26)
Modulo nuevo `godot/game/ambiente640.gd` (lo crea mine640.build; tick desde mine640._process; power() desde power_on).
- Polvo en los haces: nube fina bajo una de cada dos luminarias (solo se ve con luz) y luces con mas niebla volumetrica.
- Tras la puerta G7 y en la frente: FogVolume calido + particulas densas; el polvo del jugador sube ahi (amount_ratio).
- Gotera con ritmo sobre un balde a medio llenar (gota que crece, cae, onda y sonido gota_casco grave) y balde
  rebalsado al lado con tierra mojada (galeria sur, muro oeste, z 88).
- Sensores de gas (estacion, cruce 4, galeria sur, puerta G7): pantalla negra sin energia; con energia 20,9 % / 0 ppm;
  el de la G7 parpadea ambar "CO 46 ppm ALTO" (humos de la tronadura).
- Ducto de la galeria (z ~75): dos parches de cinta en X y una rotura con solapa que aletea y silba con el ventilador.
- Crujidos de roca cada 45-110 s: punto del techo a 3-7 m, roca_desarma grave + grava, polvo y piedrecillas que caen.
- Ventilador se oye hasta 90 m; rumor de aire (amb_vent) que sube con la velocidad del ventilador.
- Eco: roca desnuda/caverna con agua = eco brillante y largo; shotcrete = apagado (world.gd, hard_k).
- Huellas mojadas al salir del agua (7 pasos que se desvanecen). Vaho del aliento mas visible.
- Shaders: oxido en la parte baja de canerias (pipe_paint) y fisuras con sales blancas en manchones (terrain).
- Prueba: `--monkey crujido` fuerza crujidos seguidos. Respaldo en respaldos/antes_ambiente/.

## Calidad de imagen y rendimiento (18-11, noche)
Medido con `--slice` a 1920x1080 en AMD RX 580 (PC media). Antes: 100 fps sin energia / 80 con energia.
Ahora, con todo lo nuevo: 92 / 77.
- Lampara del casco (player.gd): patron de haz generado por codigo (centro, anillo leve, halo), sombra suave
  (light_size 3 cm), se queda un instante atras al girar y se mece con el paso.
- Entorno (world.gd): tonemapper AgX con contraste 1,35, rebote de luz SSIL a media resolucion, reflejos SSR
  (28 pasos, sin desenfoque por rugosidad), adaptacion del ojo (sensibilidad 15-400, escala 0,085).
- Imagen: resolucion 85 % con FSR 1 + SMAA. NO usar FSR 2 ni TAA: dejan estela de cometa en las particulas.
  Opciones de prueba: --nativo, --fsr2, --taa, --msaa, --no-ssil, --no-ssr, --no-autoexp, --niebla64, --sin-oclusion.
- Oclusion: la malla de roca es oclusor (level.gd _add_occluder); bajan a la mitad las llamadas de dibujo.
- Post (post.gdshader): se quito el filtro PS2 de 64 niveles (hacia bandas); ahora grano de sensor, vineta
  optica, aberracion leve en los bordes y tramado fino.
- Terreno: variacion grande de la roca (sin cuadricula), manchones humedos en muros y charcos que reflejan.
- Props: build_props.py ahora suaviza por angulo (50 grados). Se regeneraron props.glb y props_r04.glb
  (r04 usaba el join de build_props y quedaba plano). Canerias redondas; pipe_paint usa relieve en mundo.
- Particulas: motas gaussianas con desvanecido cerca de camara/muro, piedrecillas con forma de roca,
  gotas de salpicadura redondas.

## Gabinete auxiliar, casilleros (18-11)
- Gabinete del circuito auxiliar hecho pieza a pieza (mine640.gd _aux_cabinet): cortar malla -> abrir puerta ->
  subir palanca (no pasa nada, sale el fusible quemado y la pista) -> combinar fusible quemado + alambre de
  cobre fino (caja de repuestos en el banco de Litvak) -> poner fusible y subir palanca = energia.
  El taller ya no regala el fusible. Iconos nuevos: tools/make_icons_fusible.py.
- Casilleros del comedor con el frente hacia la sala; botas al final de la fila, fuera del barrido de las puertas.
- Respaldo de todo en respaldos/antes_lampara/.

## Ajustes finales 18-11 (noche)
- Gabinete auxiliar realista 60x80x25 (gris, burlete, bisagras, cierres, canaletas, seccionador Q1, NH F1, riel
  DIN con 3 automaticos, prensaestopas y cables al piso), montado delante del punto mas saliente de la roca.
  La malla cortada se arrastra y queda apoyada en el muro oeste (cerrojo + metal_cruje + golpes_metal).
- Mas oscuro y menos velo: luz ambiente de mina 0,012, niebla 0,011, glow 0,32 (umbral 1,3), adaptacion del
  ojo min 32 / escala 0,075, FSR1 al 90 % con afilado 0,1.
- Ambientes reales de Pixabay (RECURSOS/pixabay/ambiente_real) en lugar de los sintetizados: amb_vent, amb_fridge,
  amb_panel. Sin microondas ni estatica de radio de fondo. `python tools/make_assets.py --ambreal`.
- Cruce 4: fuera camilla y botiquines; pala, picota y combo apoyados en el muro este, bidon, lata y llave de tubo.
- Luces de emergencia: se pegan a la roca a su altura y, si caen en un vano, se corren por el muro hasta la roca.
- Prueba mono: no cuenta la bajada en la jaula como caida; `semilla=N` repite una corrida.
- Jaula del pique: sonidos metalicos reales (RECURSOS/pixabay/jaula, `make_assets.py --jaula`): reja que baja
  y topa, puerta de tijera vieja, tiron del montacargas, quejido del cable a mitad de bajada, golpe de acero al
  llegar. Se mantiene jaula_llega (bajada). La ampolleta titila al bajar (world._cage_flicker).
  Texturas: pintura amarilla desconchada con oxido (pipe_paint), plancha y barrotes oxidados, malla oxidada,
  rejilla en la ampolleta y placa "ULT. INSPECCION 03-2019".
- Gabinete: al abrir suena el cierre + bisagra metalica (tablero_abre.wav).
- Avisos (ui._draw_toast): se cortan por palabras al 72 % del ancho; ya no se salen de la pantalla.
- Mas vida (ambiente640._clutter): dos pilas de tubos 3-2-1 sobre polines, atados de pernos de anclaje con
  planchuelas y tuercas/golillas/pernos sueltos en el piso.

## Flujo de la energia rehecho (18-11, noche)
1. Tarjeta de Litvak sobre la mesa del comedor, junto al termo (item tarjeta_litvak).
2. Alimentador principal colgado del muro norte de la subestacion (perfiles de montaje). La tarjeta abre el
   candado electronico (pita, LED verde, cae al piso) y la puerta se abre: falta el puente del general.
3. Puente = empalme (cable + cinta). Se ve puesto entre los bornes. Cinematica: la camara gira al circuito
   auxiliar, encerrado en una jaula de malla pegada al muro con cadena y candado.
4. Cizalla en el polvorin, apoyada en el muro junto a la mesa. El polvorin esta cerrado con malla de piso a
   techo; a un costado hay un hoyo de 1,3 m: se pasa agachado. Al cruzarlo suena un grito de mujer muy lejano.
5. Cortar la cadena (animacion con la cizalla, la cadena cae, la puerta de malla se abre chirriando).
6. Gabinete auxiliar: F1 vacio. Fusible = fusible_quemado (casillero de Litvak) + alambre_cobre (banco de
   Litvak). Mensaje de ayuda si falta algo. Con fusible + puente: palanca arriba = energia.
Prueba: `--mina640 solo=zz` (capturas alimentador_puente, cinematica_auxiliar, gabinete_*).

## Otros 18-11 (noche)
- Jadeo de cansancio cuando la barra de aliento se pone roja (<25 %), una vez por cansancio.
- Botonera de la jaula: caja de aluminio con pulsadores con collar, timbre y hongo de emergencia.
- Gruta de Santa Barbara rehecha (props640.shrine): figura de yeso con pliegues (lathe_folds), urna con vidrio.
- Berilos de la grieta: se miden contra la roca a su propia altura (antes flotaban).

## Zona 2 (18-11, noche)
- Agujero al final de la grieta: pozo real de 14 m (mine640._deep_scene) con tramos de escalera, sangre
  arrastrada al borde, manos marcadas, casco con la lampara titilando, cuerda cortada y resplandor rojo abajo.
- Bajada (world._ladder_descent): [W]/[S] solo bajan; niebla roja, latido y titileo suben; a 5,6 m cruje,
  a 7 m se quiebra: caida con la escalera encima, golpe con huesos, despierta en el fondo de la zona 2
  entre dos cuerpos de la cuadrilla (models/cuerpos.glb, tools/build_corpses.py) con sangre (blood.gdshader).
  Prueba: `--bajada`.
- Demonio: VUELA cuando te ve a 10 m o mas (LevitateForward, 14 m/s, demonio_grito); aterriza a 5,5 m y corre.
  Musica de persecucion (persecucion.wav: Horror Chase + violin) mientras vuela/persigue; se va al perderte.
- Primer golpe (o primera vez que te saca del cajon): al piso, sangre en pantalla (blood_screen.gdshader) y
  el demonio SABOREA (savor.gd: mano a la cara, lamida, grito, baile saltando de lado a lado ~4 s). Despues
  cualquier golpe mata. Ya no se recupera la salud con el tiempo. Prueba: `--zona2 --golpe`.
- Cajon: vista con shader (rendija ancha, grietas entre tablas), el cajon no se dibuja para la camara, el ojo
  se adapta (exposicion 3). De espaldas el demonio no te saca aunque mires. Prueba: `--zona2 --cajon`.
- Sonidos nuevos: RECURSOS/pixabay/zona2b (LICENCIA.txt), `make_assets.py --zona2b`.

## Lote 19-11 (pedido del usuario: 5 puntos)
- Modelos 3D nuevos en tools/build_props.py -> props.glb: it_fusible_quemado (cartucho con hollin), it_alambre_cobre (carrete), it_tarjeta_litvak. Icono tarjeta_litvak.png (tools/make_icons_fusible.py).
- Tarjeta de Litvak: al otro lado del termo (antes quedaba bajo la libreta), destello que recorre la tarjeta cada ~2 s + luz minima.
- Tableros en cualquier orden: mine640._aux_next / _main_next arman aviso y objetivo segun lo hecho. La cinematica a la jaula solo si sigue enjaulada. Prueba: --orden.
- Pozo de la escalera: el piso de la mina ahora se abre de verdad (level.floor_holes), brocal de roca, tapa invisible para no caerse caminando, pozo con el material del terreno, DEEP_D 18 m. UNA escalera hecha en codigo (mine640.make_ladder) en vez de 5 modelos encimados. Sin cristales de berilo junto al hueco. Sangre en el pozo recien desde -3 m.
- Fondo (zona 2): cuerpos sin espejo, acostados segun el piso y en sitios libres de rocas (_clear_body_spot); sangre menos negra; la escalera caida en dos tramos en el piso.
- Pitido despues de la caida: _ring_once (el archivo zumbido se reproduce en bucle por el emisor de ambiente).
- Cizalla encima de la mesa del polvorin (_lay_on_top). Cajas de herramientas rojas. Scoop del taller corrido al lado sur (derecha al entrar).
- Motas de polvo: sin agrandar y desvanecidas a menos de 2 m (se veian bolas blancas).

### Lote 19-11 (b)
- Picota apoyada contra el tambor oxidado del taller (`_lean_on_drum`), caja de interaccion ajustada a su AABB.
- Estante del taller: caja, bateria y maleta centradas en sus repisas (`_on_shelf`); la maleta salia por detras.
- Llave Stillson acostada (`_ph_flat`) en el banco y en el cruce; antes parada y metida en la cubierta.
- Hojas sobre mesas (`desknote`): despues del ajuste se apoyan en la cubierta real (AABB visible y colision).
  La orden de trabajo estaba 9 cm dentro del banco (no se podia leer) y las del comedor 1 cm bajo la mesa.
- Nombres de casilleros: hijos de la puerta, mirando a la sala, en la placa blanca (antes al reves).
- Brocal del pozo con colision (`brocal_col`); casco del borde apoyado sobre el brocal.
- `--vistas rel`: alturas del ojo y del punto mirado relativas al piso.

### Lote 19-11 (c)
- Cuerpos zona 2 rehechos (tools/build_corpses.py): sin capa interior de la ropa, reduccion por pieza, esqueleto
  a mano con pesos por posicion y caida por gravedad de cada hueso. Tres posturas: P_cuerpo_boca_abajo,
  P_cuerpo_espalda, P_cuerpo_costado (world.gd usa las tres). Respaldo en respaldos/antes_19_11b/.
- Monstruo (stalker.gd): vuelo a altura pareja (fly_y) y aterrizaje suave; chillido con espera de 15 s
  (scream_cd) y rugido 8 s; baile mas largo (savor.LEN 9.4). Tras el golpe la camara mira al monstruo desde el
  piso (world._watch_monster). Desde que prueba sangre (tasted) oye correr en barro/agua a 12 m; antes no oye pasos.
