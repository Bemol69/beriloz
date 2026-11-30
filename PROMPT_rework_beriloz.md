# Prompt para continuar: rework del monstruo Beriloz (Blender → Godot)

Eres Claude trabajando en mi proyecto de videojuego **Beriloz** (Windows, carpeta `C:\Users\TOKYOTECH\Desktop\Beriloz`). Te hablo en español; respóndeme en español. Necesito que continúes un trabajo que quedó a medias en otra sesión: **rehacer el modelo 3D del monstruo Beriloz** con técnicas profesionales, partiendo de una malla humana realista CC0, para que se vea mucho mejor diseñado y más trabajado que la versión actual hecha con tubos y esferas. Lee todo antes de actuar.

---

## 1. Contexto del juego

- Juego de terror en una **mina subterránea chilena** (nivel -640, turno C de una faena). Motor **Godot 4.7.2**. Dirección de arte **realista**: roca ocre/parda, luces cálidas, **nada de tinte verde**.
- El monstruo se llama **Beriloz**. En el juego lo usan `godot/game/stalker.gd` (IA de la zona 2) y `godot/game/monster.gd`, más el visor `godot/main.gd`. Todos cargan `res://models/beriloz.glb`.
- Voy a **vender el juego**, así que todo recurso externo tiene que ser **CC0 o sin riesgo legal**, y conviene modificarlo para que se vea propio.
- Prefiero modelos hechos con **técnicas reales de Blender** (modificadores, cáscaras, retarget, Solidify, Bevel, Subdivision, Shrinkwrap, curvas, etc.), no primitivas pegadas. Antes de modelar, **describe cada parte contra la referencia**. Muéstrame **renders por etapas** para que pueda corregir el rumbo.

## 2. Herramientas y rutas

- **Blender 4.5 LTS:** `C:\Program Files\Blender Foundation\Blender 4.5\blender.exe`. Todo se genera por script en modo background (`blender -b -P script.py -- args`). No edites los .blend a mano: los scripts los sobrescriben.
- **Godot 4.7.2:** `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe` (no está en el PATH).
  - Visor de animaciones sin ventana: `godot --path godot -- --shots`, que deja capturas en `renders/`.
- **Referencia del monstruo:** `refs/beriloz_ref.webp`, de 1024×1536 px. Escala: **1 px = 2 mm**, frente = -Y, arriba = +Z, el monstruo mide unos 2,7 m. El lado `.R` es x negativo (izquierda de la imagen).
- **Malla base CC0:** `RECURSOS/human_base_meshes/human_base_meshes_bundle.blend`, el paquete Human Base Meshes v1.2 de Blender Studio. Tiene licencia CC0 según su README y la metadata, y la fuente está en `LICENCIA.txt`.
  - Trae `GEO-body_male_realistic`, `GEO-body_female_realistic` (10.582 vértices con Multires de 3 niveles; nivel 1 = 42.342 vértices), `Skull - Realistic`, `Jaw - Realistic`, `Hand - Realistic`, `Foot - Realistic`, ojos, etc.
  - El body está desplazado en X dentro del archivo (location ≈ -1,34 para el femenino). Usa las coordenadas locales de la malla, que están centradas en x=0.
  - Al abrir blends descargados usa `--disable-autoexec`.

## 3. Cómo es Beriloz (descripción de la referencia)

- **Cuerpo:** muy alto (≈2,7 m) y esquelético, de músculo/caparazón **negro con fibras rojas** estriadas. Cintura extremadamente fina; miembros largos y flacos.
- **Cabeza:**
  - **Pelo blanco largo y lacio** hasta la cintura, con flequillo partido al medio.
  - Cara negra en sombra con **ojos rojos brillantes**.
  - **Máscara negra tipo pico** (estilo médico de la peste o respirador) que cubre nariz y boca, con **grietas blancas**.
  - **Corona de cuchillas oscuras** sobre la cabeza.
- **Espalda:** dos **patas de araña** de hueso oscuro, de 4 segmentos con nudos, que se arquean sobre la cabeza y terminan en cuchillas.
- **Pecho:**
  - **Caja torácica de hueso expuesta** (blanco hueso con sangre seca): esternón, clavículas y 4 pares de costillas cerradas.
  - Debajo, **dos masas rojas estriadas** tipo corazón/pectoral.
  - Más abajo, **costillas libres tipo colmillo** (unos 5-6 pares) que salen del centro, rodean el abdomen y se curvan hacia afuera con la punta hacia arriba y negra.
- **Cintura:** columna vertebral expuesta por delante, con tendones rojos a los lados, y un **anillo vertebral** de hueso alrededor de la cintura.
- **Pelvis:**
  - **Escudo de hueso** con borde inferior en V y **alas en punta** que salen hacia los lados.
  - **Esferas rojas** (carne) en las articulaciones de la cadera, con esferas oscuras detrás.
  - De la cadera cuelgan **dos colmillos largos curvos por lado** hasta la rodilla.
- **Brazos:** placas de hueso en el antebrazo, **espolón en el codo** y púas. Manos de **dedos de hueso muy largos con garras negras** curvas.
- **Piernas:**
  - Tiras de hueso por el muslo y la canilla, con tendones rojos.
  - **Rótula oscura** abombada y púa en la rodilla.
  - **Pie de rapaz**: tobillo óseo, 3 dedos adelante y 1 atrás, nudillos y **garras negras**.
- **Alas:** grandes, de plumas grises y blancas en 3 capas (primarias, secundarias y coberteras), con **puntas manchadas de rojo sangre** y un borde de ataque óseo.

## 4. Lo que hay hoy (versión 1, la que se quiere reemplazar)

- `tools/build_beriloz.py` (≈917 líneas) arma todo en un solo script:
  - malla procedural con una clase `Builder`: tubos, esferas y plumas (cartas con alfa);
  - `tools/sculpt.py`: cuerpo con Skin+Subsurf y cabeza de esfera deformada;
  - `tools/make_textures.py`: texturas `textures/bone|fiber|feather_albedo/_normal.png`.
- Arma un **rig de 41 huesos**, **7 animaciones** y exporta `export/beriloz.glb` y `.fbx`.
- `reconstruir_modelo.bat` corre el script y copia el glb a `godot/models/beriloz.glb`.
- **Respaldos ya hechos:** `respaldos/build_beriloz_v1.py` y `respaldos/sculpt_v1.py`.
- **Materiales (en este orden de índice):**
  - `Beriloz_Bone` (0), `Beriloz_Carapace` (1), `Beriloz_Flesh` (2), `Beriloz_Feather` (3, alfa), `Beriloz_Eye` (4, emisivo rojo), `Beriloz_Hair` (5, doble cara), `Beriloz_Mask` (6, metálico).
  - Cada uno = textura × **color por vértice** (atributo `Col`, FLOAT_COLOR POINT). En Godot, `stalker.gd`, `monster.gd` y `main.gd` ponen `vertex_color_use_as_albedo = true` y `vertex_color_is_srgb = true`. Si el nombre contiene "Feather" activan alpha scissor 0,5 y sin culling; si contiene "Hair", sin culling; si contiene "Mask", metallic 0,85.
  - **Mantén esos nombres de material** (o adapta los .gd con cuidado).
- **Esqueleto:** está copiado en el nuevo módulo `tools/beriloz_skel.py`: `BONES`, `PARENT`, y los helpers `P()`, `q()` y `R()` en coordenadas de la referencia.
  - Huesos: `Root, Hips, Spine, Chest, Neck, Head, HairBack`, y por lado `.R/.L`: `HairSide, UpperArm, ForeArm, Hand, Claws, Thigh, Shin, Foot, HipTusk, Wing1-4, Spider1-4`.
  - **Los nombres no pueden cambiar**: `godot/game/head_turn.gd` usa Spine/Chest/Neck/Head, y las animaciones se llaman `Idle, Walk, Run, Levitate, LevitateForward, Crawl, Attack` (Attack sin loop, las otras en loop).
- **Animaciones:** están escritas en `build_beriloz.py` desde "ANIMACIONES" (línea ≈618) hasta el final.
  - Funciones `LR`, `key_pose` (ángulos en grados aplicados en espacio armature y convertidos a cuaternión local con `REST`), `new_action`/`finish_action` (pistas NLA), `cyclic`, `secondary`, `idle`, `walk`, `run`, `wings_flap`, `levitate`, `levitate_fwd`, `crawl`, y el ataque con keys k0-k4.
  - El export glTF usa `export_animation_mode='NLA_TRACKS'`, `export_vertex_color='MATERIAL'` y `export_yup=True`.
  - Después renderiza capturas de verificación (`rest_front`, `Walk_00_34`, etc.) con Workbench en colores de vértice.
  - **Hay que portar todo esto tal cual al nuevo pipeline.**
- **Aviso de la v1:** no activar SSAO/SSIL en Godot con este modelo (aparecían bloques negros, probablemente por triángulos de área cero en las puntas de los tubos). Evita caras degeneradas: las puntas de los tubos deben tener un radio mínimo de 0,0004.

## 5. Lo que YA hice en la versión 2 (archivos nuevos en `tools/`)

### 5.1 `tools/beriloz_skel.py` (listo)
- El esqueleto del monstruo (igual a la v1) más `seg_dist()`.
- `HUMAN`: huesos equivalentes medidos sobre la malla **femenina realista** (nivel 1, pose A, lado L = x+), con los mismos nombres:
  - Hips (0,0,0.86)→(0,0,0.98), Spine →1.12, Chest →1.38, Neck (0,-0.01,1.38)→(0,-0.02,1.45), Head →(0,-0.03,1.641)
  - UpperArm (0.165,0.015,1.33)→(0.245,0.02,1.07), ForeArm →(0.325,-0.01,0.905), Hand →(0.36,-0.045,0.83), Claws →(0.42,-0.095,0.70)
  - Thigh (0.09,0,0.86)→(0.11,-0.007,0.47), Shin →(0.12,0.035,0.08), Foot →(0.15,-0.12,0.02)
- `HPARENT` con la jerarquía.

### 5.2 `tools/beriloz_body.py` (funciona)
- **Técnica de retarget por esqueleto.**
- `load_base(level)` carga `GEO-body_female_realistic`, evalúa el Multires al nivel pedido y lo convierte a malla.
  - **Antes de deformar, aplana el pecho** (va bajo la caja torácica).
  - Guarda la **posición humana original de cada vértice en el atributo `hpos`** (FLOAT_VECTOR POINT). Sirve para seleccionar regiones (cara, nariz, pies) en coordenadas humanas conocidas.
- `human_rig()` crea un armature con los huesos `HUMAN` (roll 0, `inherit_scale='NONE'`, sin connect).
- `bind()`: **el Bone Heat de Blender (`ARMATURE_AUTO`) falla en esta malla** ("failed to find solution", pesos en 0). Por eso calculo pesos propios:
  - distancia al segmento de cada hueso dividida por un radio `HRAD` por hueso, solo huesos del mismo lado, los 3 más cercanos, peso = 1/(d+0,2)^6;
  - luego **25 iteraciones de suavizado laplaciano** sobre las aristas con numpy;
  - después crea los vertex groups, el parent y el modificador Armature.
- `retarget()` recorre la jerarquía y pone cada pose bone con `pb.matrix = T(cabeza_monstruo) @ rot(alinear dirección humana→monstruo, conservando el roll del rest) @ escala(grosor, largo_monstruo/largo_humano, grosor)`.
  - Grosores en `THICK`: Hips 1,0, Spine 0,58, Chest 1,22, Neck 0,85, Head 1,1, UpperArm 0,68, ForeArm 0,66, Hand 0,85, Claws 0,8, Thigh 0,72, Shin 0,66, Foot 0,85.
  - Guarda en `XF[hueso]` la matriz que lleva un punto humano a su lugar en el monstruo, con el helper `map_h(p, hueso)`.
- `apply_rig()` evalúa el depsgraph con `preserve_all_data_layers=True` (conserva vertex groups y `hpos`), reemplaza la malla, borra el rig humano y deja el cuerpo con matriz identidad.
- `build(level=1)` encadena todo y devuelve el objeto `Beriloz_Cuerpo`.
- **Resultado verificado:** alto 2,701 m, ancho 0,98. Proporciones de la referencia: dedos larguísimos, cintura de avispa, miembros flacos, hombros más anchos. Los **vertex groups resultantes sirven directo de pesos para el rig del monstruo**.
- Pendientes de este paso:
  - los pies humanos (se reemplazan por pies de rapaz: borrar caras con `hpos.z < ~0.08`);
  - el pecho aún insinúa senos (lo cubren costillas y corazones);
  - transición del hombro algo brusca.

### 5.3 `tools/beriloz_stage.py` (visor por etapas, funciona)
- `blender -b -P tools/beriloz_stage.py -- cuerpo` construye el cuerpo y pone la referencia como plano texturizado detrás (escala 2 mm/px, centrado en z = (1500-768)·0,002, y = 0,6).
- Renderiza en Workbench (`color_type='TEXTURE'`) con cámara ortográfica (ortho_scale 3,2): `renders/beriloz_v2/<etapa>_frente.png` y `_lado.png`.
- Guarda `model/beriloz_v2_<etapa>.blend`.
- **Hay que ampliarlo** para que también construya las piezas y las muestre con colores por vértice.

### 5.4 `tools/beriloz_parts.py` (escrito, TODAVÍA SIN PROBAR)
- **Helpers:**
  - `tube(name, [(punto, radio)...], seg, sub, flat, up)`: barrido Catmull-Rom con transporte paralelo, radio por punto, UV propias y tapas. Guarda en `ob['t']` el parámetro 0..1 de cada vértice, en el orden de creación (incluye los centros de tapa al final).
  - `ball()`: elipsoide. **Bug a corregir:** `create_uvsphere(..., calc_uvs=True)` necesita crear antes la capa UV en el bmesh con `bm.loops.layers.uv.new('UVMap')`.
  - `W(...)`: pesos fijos o automáticos por cercanía a segmentos de hueso.
  - Clase `Surf`: BVH del cuerpo con `around(z, theta, off)` (ray cast cilíndrico; theta 0 = frente, + = lado L) y `ray(o, d, off)`.
  - Paleta igual a la v1 (BONE, BONE_D, DARK, RED, BLOOD, BLACK, WHITE, HAIR, HAIR_D, EYE) y `bone_col(p)` con suciedad y sangre por ruido.
- **Piezas** (`PARTS = [(objeto, material, color(p,t), pesos)]`, donde pesos = `'body'` → copiar del cuerpo más cercano, dict fijo o función):
  - `ribcage`: esternón, clavículas, 4 pares de costillas cerradas que siguen la superficie con ray cast alrededor del torso, 5 pares de costillas-colmillo que salen hacia afuera con la punta hacia arriba y negra, y dos "corazones" rojos.
  - `spine_front`: vértebras en la cintura, tendones rojos y anillo vertebral.
  - `pelvis`: cáscara del cuerpo en V con Solidify+Bevel+Subsurf, alas de cadera, orbes rojos y oscuros, y 2 colmillos de cadera por lado con peso `HipTusk`.
  - `limbs`: tiras de hueso sobre brazo, antebrazo, muslo y canilla (`limb_strip` con ray cast), espolón de codo, púas, rótula oscura, púa de rodilla, tobillo y pie de rapaz (4 dedos + nudillos + garras) con coordenadas de la v1.
  - `hand_claws`: busca las 5 puntas de dedo más lejanas a lo largo del hueso Claws y les pone garras negras curvas.
  - `head`: máscara pico (cáscara de la cara inferior seleccionada por `hpos` y empujada hacia adelante), ojos rojos ubicados con `map_h` desde el ojo humano (±0,031, -0,1216, 1,5344) y corona de cuchillas.
  - `hair`: 90 cartas de pelo (tiras con UV) desde el cuero cabelludo hasta la cintura, pesadas Head → HairBack/HairSide.
  - `spider_legs`: segmentos, nudos y cuchilla final.
  - `build_all(body)` llama todo.
- **Medidas de la cara femenina** (perfil x=0, coordenadas humanas): frente 1,60, ojos z 1,5344 (y del ojo -0,1216, x ±0,031), punta de nariz z 1,505 (y -0,167), subnasal ≈1,49, boca ≈1,475, mentón 1,455-1,46, bajo el mentón 1,45, coronilla 1,641, pecho frontal y -0,115.

## 6. Lo que FALTA (plan sugerido, en orden)

1. **Crear `tools/build_beriloz2.py`**, el nuevo pipeline completo:
   - `read_factory_settings(use_empty=True)`, `body = beriloz_body.build(1)`, borrar los pies humanos.
   - Color del cuerpo con `body_col`: negro con fibras rojas a lo largo del miembro. Cara negra.
   - `beriloz_parts.build_all(body)` y **alas portadas de la v1** (función `feather` y bloque "alas" con capas, `samp`, `lead_hand`, `lead_arm`, `tips_prim`, `tips_sec`), idealmente con más plumas y curvas.
   - **Ensamblaje:**
     - aplicar modificadores de cada pieza;
     - color por vértice (`t` para tubos);
     - material por índice;
     - UV con smart project solo en piezas sin UV propia (no en cartas de pelo ni plumas);
     - pesos: `'body'` → copiar los pesos de la cara más cercana del cuerpo vía BVH `find_nearest`; si no, dict o función;
     - unir todo en un objeto `Beriloz`.
   - Crear los materiales como en la v1 (`material()` con `make_textures.make_all`) y el rig con `BONES` y `PARENT` de `beriloz_skel`.
   - Hacer parent con un modificador Armature; los vertex groups deben llamarse igual que los huesos (agregar grupos vacíos para los huesos sin pesos).
   - **Portar las animaciones y el export** de la v1 sin cambiar nombres. Verificar que las animaciones se vean bien con el cuerpo nuevo: posiblemente haya que ajustar ángulos, porque ahora la malla es continua y deformable.
   - Renders de verificación: los mismos de la v1, más los de etapa.
2. Probar por etapas (cuerpo → huesos → cabeza y pelo → alas → rig y animaciones) y **mostrarme los renders en cada etapa**, comparados con la referencia.
3. Calidad deseada: que no se vea "geométrico".
   - Huesos con forma real, que sigan la superficie.
   - Fibras musculares visibles (mapa de normales de fibra; idealmente hornear detalle).
   - Máscara con volumen.
   - Pelo con caída natural (más cartas, en capas).
   - Plumas en capas con variación.
   - El **cráneo realista CC0** del paquete puede servir para la máscara o la corona si conviene.
4. **Godot:** copiar `export/beriloz.glb` a `godot/models/beriloz.glb`, correr `godot --headless --path godot --import` y luego `godot --path godot -- --shots` para revisar el visor.
   - Revisar que `stalker.gd`, `monster.gd` y `head_turn.gd` sigan funcionando (nombres de huesos, animaciones y materiales).
   - Revisar polígonos: apuntar a ~60-90k triángulos en total o menos, para el juego.
5. Actualizar `reconstruir_modelo.bat` para que use el script nuevo, **solo cuando la v2 esté verificada**. Mientras tanto la v1 sigue siendo la que usa el juego.
6. **Opcional después:** hornear texturas (color, normales, rugosidad) para mejorar el aspecto en Godot.

## 7. Otras cosas del proyecto que conviene saber

- En la misma sesión hice un **trabajador humano** (J. Cárcamo, operador del turno C) con la misma técnica: `tools/build_worker.py` → `model/trabajador.blend` y `renders/trabajador/`.
  - Usa `GEO-body_male_realistic`.
  - La ropa es una **cáscara del cuerpo**: selección + cortes limpios con `bmesh.ops.bisect_plane` + suavizado `smooth_vert` + desplazamiento por la normal con pliegues + Solidify.
  - Las cintas reflectantes y el cinturón salen igual, cortados con planos.
  - Botas por cortes horizontales, casco con Screw (torno), y barba y bigote en el shader.
  - Es un buen ejemplo de código para técnicas de "cáscara".
- Quedó pendiente ofrecer variantes de la cuadrilla (R. Tapia supervisor, M. Herrera, L. Rivas, P. Soto, A. Vidal) usando el mismo paquete CC0.
- Sobre Windows/Git Bash: los heredoc de bash con comillas simples anidadas fallaron una vez. Para parches largos conviene escribir un .py con la herramienta de escritura de archivos y ejecutarlo.
- `blender.org` bloquea descargas con Cloudflare; el mirror oficial `mirrors.dotsrc.org/blender/blender-demo/asset-bundles/` funciona.
- Los renders de estudio se hacen con EEVEE (`BLENDER_EEVEE_NEXT`) y view transform 'Khronos PBR Neutral'.
- **No cambies el monstruo dentro del juego** (`godot/models/beriloz.glb`) hasta que yo apruebe los renders de la v2.

Empieza leyendo `tools/beriloz_skel.py`, `tools/beriloz_body.py`, `tools/beriloz_parts.py`, `tools/beriloz_stage.py` y `tools/build_beriloz.py` (la v1, para portar materiales, alas, rig, animaciones y export). Después corre la etapa del cuerpo para confirmar que todo funciona y sigue con el punto 6.1.
