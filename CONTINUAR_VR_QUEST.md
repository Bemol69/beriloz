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

## Controles (están documentados también al inicio de `vr.gd`)

- **Izquierdo**: stick = caminar · clic stick (mantener) = correr · X = lámpara · **Y = abrir y cerrar la mochila** · Menú = pausa · gatillo = GPS
- **Derecho**: **grip = agarrar** lo que está al alcance del guante (mochila, casco, objetos de muebles); si no hay nada cerca, lo que apunta el rayo · gatillo = usar lo que apunta el rayo (puertas, panel, robots; mantener = "Mantén E") · A = aceptar · B = volver/cerrar · stick = giro de 30° (en menús, mochila y panel de clave: moverse) · clic stick = picota
- **Agacharse**: de verdad; agachado si los ojos bajan del ~74 % de la altura de pie (se aprende sola), con margen para no parpadear.
- En la mochila: X combina; gatillo izq., grip izq. y clic stick izq. = bolsillos 1, 2, 3.
- Cuerpo sigue a la cabeza (caminar en la pieza real); si la cabeza se mete en una pared, la vista se va a negro.

## Prueba sin casco

```powershell
godot --path godot --windowed --resolution 1280x720 res://game/game.tscn -- --autotest --vr
```

Último resultado: `VR RESULTADO: OK (11/11)` (rig, caminar 1,9 m/s, giro 30°, cuerpo sigue cabeza, rayo+gatillo abre panel,
clave 2071 con stick+A, grip toma la mochila, Y abre/cierra, grip toma el casco, X lámpara, bajo el andamio:
de pie se queda en z=-17,64, agachado pasa a z=-13,48 y se para de nuevo). Capturas: `renders/juego_vr_*.png`.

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

## Pendiente / lo que falta

1. **Probarlo en el Quest 3**: orientación del guante (rotación −60° de la pose grip, como XR Tools), altura del
   panel, rendimiento (renderer Mobile: sin niebla volumétrica, SSIL, SSR ni SSAO; muchas luces con sombra).
   Si va lento: bajar `positional_shadow_atlas_size`, quitar sombras de luces lejanas, `scaling_3d_scale` 0.8.
2. Las ayudas de la **mochila, notas y terminal** aún muestran teclas (WASD, TAB, C, 1-2-3); solo el panel de
   clave y los avisos `[E]` muestran botones del mando.
3. El **prólogo** se ve como texto flotante sobre negro (no la cámara cinemática). El **tablero del menú
   principal** se salta en VR (no hay ajustes de volumen fuera de la pausa).
4. **Picota y GPS** (`pickaxe.gd`, `gps_hand.gd`) se cuelgan de la cámara (`setup(w, cam: Camera3D)`): en VR
   quedan pegados a la vista y la picota apunta con la cabeza. Para hacerlo bien: colgarlos de `vr.hand_r` /
   `vr.ctl_l` y que el rayo de picar salga del mando.
5. La **zona 2** y la mina -640 no se revisaron en VR (otras CanvasLayer de `world.gd`, p. ej. la UI de la
   zona 2 y el contorno de objetos, no se ven en el casco; el contorno está desactivado en VR).
6. Agarre: la mano cierra, vibra y el objeto queda medio segundo en el guante y "se guarda"; no hay física de
   objetos en la mano (no se pueden soltar ni lanzar).
7. Sin viñeta de comodidad al caminar; giro solo por golpes de 30°.
8. Commits hechos con autor Bemol69 noreply + Co-Authored-By; falta `git push`. El APK no va al repo (`Exportado/` ignorado).
