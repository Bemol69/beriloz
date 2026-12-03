# Beriloz VR (Meta Quest 3): estado al 01-12-2026

Pedido: versión VR en APK. Stick izquierdo para moverse, mano derecha (modelo de mano real) para agarrar la
mochila y el casco, un botón que abre y cierra el inventario, agacharse de verdad, "poder hacer de todo"
con el Quest 3.

## Qué quedó hecho (sin commit todavía)

| Archivo | Cambio |
|---|---|
| `godot/game/vr.gd` (nuevo) | Jugador VR completo: XROrigin3D + XRCamera3D + mandos, manos con guante, rayo, panel de la UI, fundido, prueba `--vr` |
| `godot/game/player.gd` | `var vr`; si existe: no gira la vista por código, el stick mueve hacia donde mira la cabeza, agacharse = altura del casco, sin vaivén ni temblor |
| `godot/game/world.gd` | arma `vr.gd` si OpenXR está activo o con `--vr`; en VR se salta el tablero del menú (presentación → prólogo); cursor del panel de clave (`kp_sel`, flechas + E/Enter); `--autotest --vr` |
| `godot/game/ui.gd` | `ui.vr`: avisos con nombres de botones (GATILLO, GRIP…), sin punto central, ayuda del panel de clave para mandos, marco de la tecla marcada |
| `godot/project.godot` | `[xr]` con `openxr/enabled=false` y `openxr/enabled.android=true` (el PC no arranca en VR), `shaders/enabled=true`, foveación; `import_etc2_astc=true` (texturas para el Quest) |
| `godot/openxr_action_map.tres` | mapa de acciones por defecto de Godot (copiado del proyecto Metro) |
| `godot/export_presets.cfg` | preset `Meta Quest 3` (Android, Gradle, arm64, OpenXR, `com.bemol.beriloz`, íconos de `bemol/quest/`) |
| `godot/bemol/quest/` | íconos del APK sacados del logo nuevo (192, 512, frente y fondo adaptativos 432) |
| `godot/addons/godot-xr-tools/hands/` | manos low-poly de Godot XR Tools 4.5.2, **CC0** (ver `RECURSOS/LICENCIA_MANOS_VR.md`) |
| `tools/exportar_quest.ps1` | exporta el APK (instala la plantilla de build de Android si falta) |
| `.gitignore` | ignora `godot/android/` (plantilla de build, ~200 MB) |

## Controles (actualizados 01-12 tarde; también al inicio de `vr.gd`)

- **Izquierdo**: stick = caminar · **clic stick = correr** (alterna; se apaga al soltar el stick) · X = lámpara ·
  **Y = abrir y cerrar la mochila** · Menú = pausa · **gatillo = sacar/guardar el GPS** (queda en la mano izquierda,
  pantalla hacia la cara: se lee acercando la mano)
- **Derecho**: **grip = agarrar** (mochila, casco, objetos de muebles; si no hay nada cerca, lo que apunta el rayo) ·
  gatillo = usar lo que apunta el rayo (mantener = "Mantén E") · A = aceptar · **B = sacar/guardar la picota**
  (en menús: volver) · stick = giro de 30° · **stick abajo = agacharse/pararse** · clic stick = picota también
- **Picota**: va en la mano derecha y **golpea con el movimiento real del brazo** (punta a más de 1,7 m/s que cruza
  roca o muro = golpe, con vibración). Con el gatillo y nada enfocado da un golpe corto de muñeca (jugar sentado).
- **Picota con la mano**: mientras más fuerte el golpe, más daño (con todo el brazo, > 4 m/s, vale por dos); al cortar
  el aire suena el silbido; lo suelto (cajas, tarros) sale empujado hacia donde iba la picota.
- **GPS como objeto real**: el rumbo del plano sale de hacia dónde apunta el aparato (girar el mando gira el plano,
  como una brújula); acercarlo a la cara hace zoom (x1 a 45 cm hasta x2,2 a 18 cm, con "ZOOM" en pantalla).
- **Agarre real**: `vr.fist_frame()` mide el hueco del puño en los huesos de la mano animada; el mango de la picota
  pasa por ahí (pose "Grip Shaft" de XR Tools) y la base del GPS queda dentro del puño (pose "Hold"). Primeros planos:
  `godot --path godot res://game/game.tscn -- --autotest --vr --vrmanos` → `renders/juego_vr_manos_*.png`.
- Guante: material propio gris oscuro mate en la capa 4; la luz de la pantalla del GPS no lo ilumina (lo dejaba celeste).
- Picota y GPS se pueden llevar a la vez (una en cada mano).
- **Agacharse**: de verdad (altura del casco) o con el stick derecho hacia abajo.
- **Mochila**: stick der. elige · A usa · X combina · stick izq. a los lados cambia de bolsillo · Y cierra.
- Tutoriales, avisos, objetivos, fichas de objetos, terminal, escondite y pantallas de muerte dicen los botones del
  mando (`ui.vt()`, tabla `VR_TXT` en `ui.gd`; las voces grabadas siguen usando el texto original como clave).

## Tutorial VR (`godot/game/vr_tutorial.gd`, 01-12)

- Tarjeta de vidrio oscuro flotando bajo la mirada (72 cm a 1 m, sigue la cabeza con calma), con los mandos Touch Plus
  dibujados y el botón que toca encendido en rojo berilo, texto que se escribe solo y una barra que se llena mientras
  uno hace el gesto de verdad. Al cumplirlo: campanita, LISTO con check y se va.
- Sonidos ASMR sintetizados (`sfx.gd`: `tut_in` soplo + campanita de cristal con eco, `tut_ok` dos notas, `tut_tick`
  roce de papel en la barra) y vibración suave en los dos mandos.
- Bienvenida (6 pasos): BIENVENIDO (detectamos Meta Quest 3, A para comenzar), caminar 2 m, girar 2 veces, correr,
  apuntar el rayo, pausa. En su momento: agarrar (mano sobre algo), mochila, lámpara, agáchate (andamio, gstep 6,
  se cumple agachándose de verdad), picota (primer golpe), GPS (acercarlo), escondite.
- Espera a que terminen diálogos y menús. Cada tarjeta tiene un máximo de segundos para no trabar a nadie.
- Lo aprendido se guarda en `user://vr_tutorial.cfg` (solo con casco). Prueba: `-- --autotest --vr --vrtuto`
  → 10/10 tarjetas, capturas `renders/juego_vr_tuto_*.png` y `juego_vr_tuto_tarjeta_*.png`. El escondite no tiene prueba.

## Rendimiento en el Quest (`vr.gd`, `_optimize` y `_update_lights`)

- Apagados en VR: SSIL, SSR, SSAO, SDFGI, glow, niebla volumétrica (pasa a niebla exponencial oscura que sigue la
  densidad que pida cada zona), autoexposición.
- Solo las 3 luces más cercanas (a menos de 16 m) proyectan sombra, más la lámpara del casco; las luces se
  desvanecen y dejan de calcularse a 30 m. Partículas GPU a la mitad. LOD de mallas más agresivo.
- El panel de la interfaz se redibuja cada 2 cuadros cuando solo hay avisos (cada cuadro con menús abiertos).
- `project.godot`: en móvil sombras sin suavizado, sin limitador de rugosidad y anisotrópico x2.

## Prueba sin casco

```powershell
godot --path godot --windowed --resolution 1280x720 res://game/game.tscn -- --autotest --vr
```

Último resultado: `VR RESULTADO: OK (19/19)` (también con `--rendering-method mobile`). Antes: 11/11 (rig, caminar 1,9 m/s, giro 30°, cuerpo sigue cabeza, rayo+gatillo abre panel,
clave 2071 con stick+A, grip toma la mochila, Y abre/cierra, grip toma el casco, X lámpara, bajo el andamio:
de pie se queda en z=-17,64, agachado pasa a z=-13,48 y se para de nuevo; nuevos el 01-12 tarde: stick der. abajo
agacha, correr 1,9 → 4,6 m/s, picota en la mano der. pega en el muro con el brazo, GPS en la mano izq. junto con la
picota, bolsillos con stick izq., textos con botones, sombras solo en 3 luces). Capturas: `renders/juego_vr_*.png`.

## APK

- `Exportado/Beriloz_Quest3.apk` (≈517 MB, debug, firmado con `debug.keystore` del editor). Tiene
  `libopenxr_loader.so` y los permisos/categoría OpenXR. **No se ha probado en el casco todavía.**
- Instalar: `adb install -r Exportado\Beriloz_Quest3.apk` (Quest en modo desarrollador) o SideQuest.
- Exportar de nuevo: `& .\tools\exportar_quest.ps1` **en el panel Terminal de la app o en una PowerShell
  normal**. Desde la herramienta de comandos de Claude, Gradle falla con `Unable to establish loopback
  connection` (sandbox); en la terminal normal funciona.
- Hay que tener `godot/android/build` (lo instala el script desde `android_source.zip`).

## Arreglos para el Quest (segunda pasada, 01-12)

- La prueba `--vr` corre también con `--rendering-method mobile` (el renderer del Quest): 12/12, sin errores de
  script ni de shaders. Solo avisa que niebla volumétrica, SSIL, SSR, SSAO y autoexposición no existen en Mobile.
- La física se sincroniza con la frecuencia real del visor al empezar la sesión (antes podía quedar en 60 Hz con
  el visor a 72 Hz → tirones al caminar).
- Al tomar foco la primera vez se centra la vista (la cabeza mira hacia donde mira el cuerpo) y se mide la altura;
  lo mismo al recentrar con el botón de Meta.
- Jugar sentado: los primeros 2 s de juego se mide la altura de los ojos; sentado derecho no queda agachado,
  inclinándose sí (probado en `--vr`, caso "sentado").
- Manos ocultas cuando el mando pierde seguimiento (antes quedaban en el piso).
- Con el menú de Meta abierto o el casco sacado, el juego se pausa y los botones no mandan teclas.
- El velo rojo de daño (`hurt_r`) se hace en la esfera del casco, no como un rectángulo en el panel.
- `--pasillo` de escritorio sigue igual (clave, mochila, lámpara, andamio).

## Audio, rocas y HUD de gases (01-12 noche)

- Audio: pasos al caminar de verdad por la pieza (`pre_move` suma al `step_acc`), Master mudo con el menú de
  Meta o el casco sacado, persecución en bus Musica y tutorial en bus SFX. Caso "audio" en `--vr`.
- Rocas: `level.ROCK_HP = 4` para toda roca; cada golpe la oscurece; al cuarto revienta (`level._shatter`,
  esquirlas sin física que vuelan y se disuelven) y las esquirlas chicas de los golpes también se deshacen.
  Caso "rocas_4_golpes" en `--vr`.
- HUD de gases en la visera (`godot/game/vr_hud.gd`): reemplaza al analizador 2D en VR (ui.gd no lo dibuja con
  `vr`). Anillo de O₂ 16–22 %VOL con marca A1 en 19,5, CO/H₂S/EX con curva y umbral, franja AIRE RESPIRABLE o
  ALARMA. Anclado al cuerpo con zona muerta (32° a la izquierda, a la altura de los ojos): se gira la cabeza para
  mirarlo y se vuelve nítido; tenue en la periferia; glitch cerca del monstruo. `world.gas_force` fija lecturas
  (solo pruebas).
- Partidas al azar en VR: `-- --autotest --vr --vrpartidas semilla=N` (pasillo con tutorial + -640 con todo el
  equipo: sticks, botones, caminar/agacharse de verdad, golpes con el brazo, GPS, menú de Meta, saltos y objetos).
  Capturas `renders/juego_vr_hud_*.png` y `juego_vr_hud_visor_*.png`.

## Modo una mano (solo mando derecho, 01-12 noche)

- Se prende solo si el mando izquierdo no tiene seguimiento por 3 s (y se apaga solo si vuelve 3 s), o a mano en
  la pausa: en VR la fila "Pantalla completa" es "Modo una mano: SÍ/NO" (se guarda en `user://vr_ajustes.cfg`).
- B es tecla de cambio: un toque (al soltar, < 0,35 s) saca/guarda la picota o vuelve en menús; mantenido:
  B + stick al lado gira 30°, B + stick abajo agacha, B + stick arriba GPS (va en la mano derecha y guarda la
  picota), B + A lámpara, B + gatillo mochila, B + grip pausa. Sin B: stick camina, clic corre, gatillo/grip/A
  como siempre. En la mochila: stick elige, A usa, gatillo combina, grip cambia de bolsillo, B cierra.
- Textos de ayuda (`ui.VR1_TXT`), leyenda de la mochila y tarjetas del tutorial (`STEPS_ONE`, tarjeta
  "MODO UNA MANO" con la tabla de combinaciones) cambian solos. Código: `vr._poll_one_hand`, `gps_hand.set_vr_side`.
- Pruebas: caso "una_mano" en `--vr` (22/22); partidas `--vrpartidas --unamano semilla=N`.

## Rendimiento, altura, logo y menú (01-12 noche, el Quest iba a ~20 fps)

- Medición: `--rendering-method mobile ... -- --autotest --vr --vrperf` (agrega `--viejo` para la config anterior).
  Antes en el inicio del pasillo: 784 llamadas, 2,0 M triángulos, 19 luces, 3 sombras (los pases de sombra eran
  lo más caro). Ahora: ~250 llamadas, ~0,85 M triángulos, máx. 6 luces (`MAX_LIGHTS`), sombra solo en la lámpara
  y la luz más cercana (`SHADOW_LIGHTS` 1, a < 10 m), luces a 18 m, objetos con distancia de dibujo por tamaño
  (`_vis_ranges`: <0,6 m → 9 m, <2,5 m → 18 m, <12 m → 40 m), atlas de sombras 1024, 72 Hz fijos (`_set_hz`) y
  `render_target_size_multiplier` 0,85. Los scripts no pesan (medido apagando uno a uno).
- Altura ("soy como un enano"): `openxr/reference_space=2` (piso local) en project.godot; en los primeros 2 s
  (juego o menú) si la cabeza queda bajo 1,3 m (sin piso o sentado) el origen sube hasta `STAND_EYE` 1,72 m
  (`floor_off`); sentado basta inclinarse 30 cm para agacharse. Además `XRServer.world_scale = 1.1`
  (`WORLD_SCALE`), guantes escalados igual.
- "Miro atrás y se ve negro": en VR `use_occlusion_culling = false`; luz ambiente al doble de la escena con
  mínimo 0,07 (`AMB_MIN`) y niebla gris muy oscura en vez de negra. Para compensar: distancias de dibujo 9/14/28 m
  y los MultiMesh de galería (60-90 m, hasta 78 mil triángulos) se parten en bloques de 12 m con rango 20 m
  (`_split_multimesh`). Resultado `--vrperf`: máx. ~340 llamadas y ~1 M triángulos en el pasillo, 0,2-0,65 M
  en la mina. Captura de las 4 direcciones: `--vrmirar`.
- Logo de BEMOL y menú principal también en VR: el logo flota sin fondo; en el menú el jugador queda en la
  galería (`vr.enter_menu/exit_menu`, sin física), el GPS del menú es un objeto 3D frente a uno y el título un
  cartel al fondo (`menu_mina._make_ui_vr`). Stick elige, A/gatillo confirma, B vuelve; Ajustes → "Una mano".
  Prueba `--vrmenu`.

## Errores reportados en el Quest real (01-12 noche) y arreglos

Reporte: el menú no salía, pantalla negra al comenzar, "como 100 tutoriales", controles que se bugean, pantalla
que tirita, no es 360.
- **Vacío al empezar**: al salir del menú el cuerpo quedaba en la galería del menú (600,0,600), lejos del mapa →
  negro y caída. Ahora `vr.freeze_at/unfreeze` guardan y devuelven la posición; el prólogo VR deja al jugador
  quieto en el pasillo de acceso (con luz, 360) y el texto flota sin el velo negro (`intro_bg` transparente,
  el texto cuelga de él). `_start_play` llama `vr.unfreeze()`.
- **Tutoriales repetidos y botones que cambian**: el modo una mano se prendía/apagaba solo cuando el Quest perdía
  el mando izquierdo (se duerme quieto) → re-encolaba 6 tarjetas cada vez y cambiaba los botones. Quitado: solo a
  mano (Ajustes o pausa). La tarjeta "MODO UNA MANO" sale una vez. La bienvenida espera 4 s (`START_DELAY`).
- **Tiriteo**: escenas que escribían en la cámara (caídas, muerte, jaula, cajón, temblor de base.gd) peleaban con
  el seguimiento del visor → en VR van a `world.cam_fx()` (nodo vacío) y el temblor vibra los mandos.
  `player.look_dir` no gira la vista en VR. La física se fija en 72 junto con el visor (antes podía quedar en
  90/120). Se probó interpolación de física y se descartó (falla la picota y puede retrasar la cabeza).
- `menu_mina`: `canvas_transform` de los SubViewport se pone después de `add_child` (daba error).
- Prueba nueva del arranque real (sin `--autotest`): `-- --vr --vrarranque` (logo → menú → prólogo → juego, revisa
  negro > 6 s, posición al empezar, tarjetas de golpe o repetidas, cambio solo a una mano).

## Segunda ronda en el Quest (01-12 noche): controles estilo Metro Awakening, sin prólogo, más fps

- **Correr**: clic al stick de caminar (`_sprint_click`). Antes se apagaba en el mismo cuadro si el stick estaba
  al centro al hundirlo. Ahora queda listo 1,5 s esperando que uno camine; corriendo se apaga al soltar el stick
  0,35 s o con otro clic; correr endereza al agachado con el stick.
- **Gatillo derecho**: en el juego libre solo usa lo apuntado/tocado (o golpe de picota); sin nada, no hace nada.
  En la mochila el gatillo no usa objetos (A usa). Quitados: gatillo/grip/clic izquierdos en la mochila
  (bolsillos solo con stick izq.) y el clic del stick derecho (sacaba la picota sin querer).
- **Sin prólogo en VR**: del menú directo al pasillo con fundido (`world.menu_done`).
- **Fps**: `MAX_LIGHTS` 4, `SHADOW_LIGHTS` 0 (solo la lámpara del casco), distancias 7/12/22 m (`VR_NEAR`),
  `RENDER_SCALE` 0,8, panel de avisos 1366x768. Ya no se recorre toda la escena cada 4 s: un recorrido al
  empezar y después `node_added` (`_register`, `_process_pending`).
- Pruebas: `--vr` 23/23 (nuevo "gatillo_limpio" y correr con clic al centro).

## Reestructuración VR por etapas (03-12) — diagnóstico del Quest real

Reporte del usuario: tarda una barbaridad en cargar; mirando al frente bien pero al girar la cabeza se ve negro;
el menú "fijo"; el GPS no salía; el mando izquierdo NO funciona (juega solo con el derecho).
Diagnóstico (medido en el PC con `TIEMPO ...` en el log): el juego construye todos los niveles por código al
arrancar: 18 s en el PC (mina -640 ~10 s, sala+pasillo ~5-8 s, modelos ~2,5 s); en el Quest mucho más. El negro
al girar y el menú fijo son el síntoma de muy pocos fps / congelones (el Quest reproyecta el último cuadro).

**Etapa 1 (hecha, commit b32edcb):**
- `world.vr_slice` (casco real o `--vrsala`): no se construye la roca ni los objetos del -640 (`level.build`);
  la versión VR llega hasta la sala y el pasillo. Carga en el PC: 18 s → 12-17 s (varía con la carga del PC).
- `shader_baker/enabled=true` en el preset del Quest; `tools/exportar_quest.ps1` exporta SIN `--headless`
  (con `--headless` Godot quedaba colgado al terminar y no precompilaba).
- Modo un mando (derecho) por defecto en el casco (`_load_cfg`), se puede cambiar en Ajustes/pausa.
- Medidor de fps en la muñeca derecha (`_build_fps_meter`): fps del último segundo y peor cuadro en ms.
- Tiempos por paso en el log (`TIEMPO base.*`, `TIEMPO pasillo.*`). Lo más lento: `base._sector_d` (~3,5 s),
  `base._shell`, `pasillo._floor_props`, `base._sector_a`, `pasillo._shell`.

**Etapas siguientes (plan acordado):**
1. Probar en el Quest por USB con `adb` (ya instalado en este PC): leer fps reales (`adb logcat -s VrApi`).
2. Niveles horneados: construir en el PC y guardar como escenas/recursos (.scn/.res) para que el Quest solo
   cargue (meta < 10 s). Ojo: base.gd/corridor.gd guardan referencias a nodos (puertas, luces, robots, teclado).
3. Carpeta VR propia (escena de entrada VR separada del juego de PC), controles solo mando derecho estilo Metro
   Awakening (botones que se presionan con el dedo, agarrar con grip, mochila por encima del hombro), menú como
   panel en la sala, partir en la sala.
4. Ordenar archivos: scripts VR en su carpeta, sacar modelos duplicados/no usados, export solo de lo usado.

## Pendiente / lo que falta

1. **Probarlo en el Quest 3**: orientación del guante (rotación −60° de la pose grip, como XR Tools), altura del
   panel, rendimiento (renderer Mobile: sin niebla volumétrica, SSIL, SSR ni SSAO; muchas luces con sombra).
   Si va lento: bajar `positional_shadow_atlas_size`, quitar sombras de luces lejanas, `scaling_3d_scale` 0.8.
2. ~~Ayudas con teclas~~: hecho (01-12 tarde). Revisar en el casco que no quede ninguna tecla suelta en la zona 2.
3. El **prólogo** se ve como texto flotante sobre negro (no la cámara cinemática). El **tablero del menú
   principal** se salta en VR (no hay ajustes de volumen fuera de la pausa).
4. ~~Picota y GPS en la vista~~: hecho (01-12 tarde), van en los mandos. **Verificar en el Quest la orientación**:
   en `pickaxe.gd`/`gps_hand.gd` `VR_BASIS` supone pose grip con -Z saliendo por el puño y +Y hacia uno (la misma
   convención que el giro de −60° de las manos). Si en el casco el GPS muestra la espalda, invertir Y/Z ahí.
5. La **zona 2** y la mina -640 no se revisaron en VR (otras CanvasLayer de `world.gd`, p. ej. la UI de la
   zona 2 y el contorno de objetos, no se ven en el casco; el contorno está desactivado en VR).
6. Agarre: la mano cierra, vibra y el objeto queda medio segundo en el guante y "se guarda"; no hay física de
   objetos en la mano (no se pueden soltar ni lanzar).
7. Sin viñeta de comodidad al caminar; giro solo por golpes de 30°.
8. Todo subido a GitHub (`Bemol69/beriloz`, rama main). El APK no va al repo (`Exportado/` ignorado).
