# INFORME TÉCNICO · Modelo 3D de Beriloz

Paquete preparado el 12-11-2026 para planificar una reconstrucción visual más fiel a la ilustración. El objetivo es conservar el rig, las animaciones y la integración con Godot. **No se modificó el modelo original:** todo lo que hay aquí son copias. El `.blend` incluido es idéntico byte a byte al del proyecto (md5 `5920e40ba839af1a4d757c90ad731647`).

## Versiones

| Herramienta | Versión |
|---|---|
| Blender | 4.5.10 LTS (`C:\Program Files\Blender Foundation\Blender 4.5\blender.exe`) |
| Godot | 4.7.2 stable (renderizador Forward+, Vulkan) |
| Python (scripts externos) | 3.14 con numpy y Pillow (solo para texturas fuera de Blender; las de Beriloz se generan dentro de Blender) |

## Contenido del paquete

```
01_MODELO_ORIGINAL/blender/beriloz.blend          personaje completo: malla, rig, 7 acciones, materiales
01_MODELO_ORIGINAL/exportados/beriloz.glb         el que usa Godot (idéntico a godot/models/beriloz.glb del proyecto)
01_MODELO_ORIGINAL/exportados/beriloz.fbx         exportación alternativa (horneada desde las pistas NLA)
02_SCRIPTS_BLENDER/build_beriloz.py               constructor del personaje: esqueleto, piezas, pesos, materiales, animaciones, exportación
02_SCRIPTS_BLENDER/sculpt.py                      cuerpo y cabeza esculpidos con modificadores (Skin, Subdivision, Displace, Solidify, Bevel)
02_SCRIPTS_BLENDER/make_textures.py               texturas procedurales (hueso, fibra, pluma)
02_SCRIPTS_BLENDER/reconstruir_modelo.bat         atajo del proyecto: ejecuta build_beriloz.py y copia el .glb a Godot
03_TEXTURAS/fuente_blender/*.png                  6 texturas (albedo y normal de bone, fiber, feather)
04_RIG_ANIMACIONES/RIG_Y_ANIMACIONES.md           esqueleto, pesos, las 7 animaciones y cómo las usa Godot
04_RIG_ANIMACIONES/jerarquia_huesos.txt           árbol de los 41 huesos
04_RIG_ANIMACIONES/datos_modelo.json              datos extraídos del .blend
05_GODOT/escenas/main.tscn + project.godot        visor 3D de animaciones (escena principal del visor)
05_GODOT/escenas/ver_beriloz.bat                  abre el visor
05_GODOT/scripts/main.gd                          visor: carga el .glb, ajusta materiales, botones 1-7, órbita de cámara
05_GODOT/scripts/monster.gd                       IA del monstruo (prototipo anterior, hoy desconectado; ver sección 10)
05_GODOT/scripts/head_turn.gd                     SkeletonModifier3D que gira torso y cabeza hacia un objetivo
05_GODOT/recursos/beriloz.glb.import              opciones de importación del .glb en Godot
05_GODOT/godot_estructura_importada.txt           árbol de nodos, animaciones, esqueleto y superficies tal como los ve Godot
06_REFERENCIAS/beriloz_ref.webp (+ .png)          ilustración original de referencia (1024×1536)
07_CAPTURAS/*.png                                 capturas nuevas de Blender (EEVEE, 1600×1600)
07_CAPTURAS/godot_visor/*.png                     capturas anteriores del visor de Godot (10-11-2026, mismo .glb)
```

**Una sola copia por archivo:**
- La copia de las texturas que vive en `godot/models/` (`beriloz_bone_albedo.png`, etc.) es idéntica a `03_TEXTURAS/fuente_blender/` y no se duplicó. Además, esas texturas ya van embebidas en el `.glb`.
- `godot/models/beriloz.glb` es el mismo archivo que `01_MODELO_ORIGINAL/exportados/beriloz.glb`.

**Elementos solicitados que no existen en el proyecto:**
- **Escena `.tscn` propia del monstruo:** no existe. El visor (`main.tscn`) y `monster.gd` instancian el `.glb` por código.
- **`AnimationTree`:** no existe. Se usa directamente el `AnimationPlayer` del `.glb`.
- **Colisión de Beriloz:** no hay `CollisionShape3D` ni cuerpo físico. En el prototipo, `monster.gd` lo movía con `global_position += ...` sobre una ruta de celdas, y el golpe se resolvía por distancia.
- **Materiales `.tres` de Godot:** no hay. Los materiales vienen en el `.glb` y se ajustan por código al cargar.
- **Recursos externos de terceros:** ninguno. Todo, texturas incluidas, se generó por código.

---

## 1. Cómo está construido el modelo actual

- El personaje es **100 % procedural**. `build_beriloz.py` construye todo dentro de Blender y no hay modelado manual. Editar el `.blend` a mano no sirve, porque el script lo sobrescribe.
- Las coordenadas salen de la ilustración (`P(px, py)` y `q(lado, px, py)`, con 1 px = 2 mm).
- Hay dos técnicas:
  - **Base esculpida (`sculpt.py`).** Es el cuerpo continuo: un esqueleto de aristas con radios por zona (tronco, brazos, piernas, cuello) al que se aplican **Skin + Subdivision Surface + Displace**. La cabeza tiene su propia malla. Sobre la base se sacan **cascarones con Solidify + Bevel**: cabello (`HairCap`), máscara (`Mask`), placa pélvica, hombreras, rótulas y placas de pie.
  - **Constructor de piezas (`build_beriloz.py`, clase `B`).** Hace tubos orgánicos (costillas, vértebras, garras, colmillos, mechones, huesos de alas y apéndices), elipsoides (pechos, rótulas, ojos) y plumas: tiras curvadas cuya silueta la da la textura con alfa.
- Al final, `sculpt.finish_all()` une todo en **un único objeto de malla**.
- Colores: cada vértice lleva un color en el atributo `Col`, que se multiplica por una textura en mosaico. Los colores provienen de la paleta medida en la ilustración.

## 2. Objetos y mallas

| Objeto | Tipo | Notas |
|---|---|---|
| `Beriloz` | MESH | Única malla, hija de `Beriloz_Rig`, con el modificador Armature. |
| `Beriloz_Rig` | ARMATURE | 41 huesos. |
| `Cam`, `Sun` | cámara y luz | Solo para las previsualizaciones del script. No se exportan. |

En Godot, la malla llega como **1 MeshInstance3D con 7 superficies**, una por material.

## 3. Vértices y polígonos

| Medida | Valor |
|---|---|
| Vértices (Blender) | **58 489** |
| Caras (Blender) | **58 228** |
| Triángulos | **113 740** |
| Vértices en Godot (con costuras UV y normales) | 69 217 en total: Bone 20 321 · Carapace 12 547 · Flesh 1 524 · Feather 1 890 · Eye 154 · Hair 24 362 · Mask 8 419 |
| Dimensiones (reposo) | 2,01 m de ancho (alas) × 0,39 m de fondo × 2,97 m de alto (con corona y alas) |

La mayor parte del presupuesto se va en el **cabello** (24 k vértices) y el **hueso** (20 k). La carne visible tiene solo 1,5 k, porque el cuerpo continuo está casi todo bajo el material `Carapace`.

## 4. Partes unidas e independientes

- Hay **un solo objeto**, pero dentro tiene **377 piezas conexas independientes** (islas de malla que no comparten vértices).
- Continuas (una sola pieza que se deforma): el cuerpo esculpido (tronco, brazos y piernas), la cabeza y los cascarones que se sacan de ellos.
- Sueltas (se mueven rígidas con su hueso): cada costilla, vértebra, garra, colmillo, mechón de cabello, hueso de ala, pluma (63 por ala: 3 capas de 21), cuchilla de la corona, ojo, placa y apéndice.
- Al no estar soldadas, en poses extremas pueden aparecer separaciones entre las piezas sueltas y el cuerpo, por ejemplo costillas que se despegan del tórax al doblarse mucho.

## 5. Organización del esqueleto

Hay 41 huesos, todos deformantes, sin IK ni restricciones. La raíz es `Root`, de la que cuelgan `Hips > Spine > Chest > Neck > Head`. De `Chest` cuelgan brazos, alas y apéndices arácnidos. De `Hips` cuelgan piernas y colmillos. De `Head` cuelga el cabello. El árbol completo está en `04_RIG_ANIMACIONES/jerarquia_huesos.txt` y las coordenadas de cada hueso en `datos_modelo.json`.

## 6. Alas

- Cada ala es una cadena de 4 huesos (`Wing1` a `Wing4`) que nace en `Chest`, en la espalda.
- La estructura ósea son tubos: un brazo del ala con articulación esférica en `Wing2` y una mano larga hasta `Wing4`, con dos espolones.
- Las plumas son tiras planas con textura alfa (`feather_albedo`) en **3 capas**: primarias largas claras, medias oscuras y coberteras blancas. Cada capa tiene 12 plumas en la mano y 9 en el brazo.
- Las plumas de la mano reparten su peso entre `Wing3` y `Wing4` según su posición. Las del brazo, entre `Wing1`, `Wing2` y un poco de `Chest`.
- En reposo, las alas cuelgan medio plegadas. La mayor apertura aparece en `Levitate`: la captura `10_alas_extendidas_*` se tomó del cuadro donde las puntas están más separadas.
- El material es doble cara con recorte alfa (`Beriloz_Feather`). En Godot se activa el `alpha_scissor` y la luz trasera por código.

## 7. Cabello

- Base: un cascarón `HairCap` sobre el cráneo, rígido a `Head`.
- Encima van **52 mechones** (`NST = 52`), tubos largos y finos.
- Los pesos los da `hair_w()`: cerca del cráneo, cada mechón es 100 % `Head`; hacia la punta pasa suavemente a `HairBack` (los de atrás) o a `HairSide.L/.R` (los laterales).
- **No hay simulación física.** El movimiento lo aportan las curvas senoidales de `secondary()` en cada animación. Por eso el cabello no reacciona a giros bruscos ni al viento, y el modificador de cabeza de `head_turn.gd` lo mueve rígido con la cabeza.

## 8. Materiales y texturas

Hay 7 materiales Principled BSDF. Cada uno multiplica el color de vértice `Col` por un albedo en mosaico y suma un mapa normal.

| Material | Textura | Ajustes en Godot (`main.gd`/`monster.gd`) |
|---|---|---|
| `Beriloz_Bone` | bone (1024²) | Rim 0,25. |
| `Beriloz_Carapace` | fiber (1024²) | — |
| `Beriloz_Flesh` | fiber | Clearcoat 0,6. |
| `Beriloz_Feather` | feather (256×1024, con alfa) | Recorte alfa 0,5, doble cara, luz trasera. |
| `Beriloz_Eye` | sin textura (emisivo) | — |
| `Beriloz_Hair` | fiber | Doble cara. |
| `Beriloz_Mask` | bone | Metálico 0,85. |

- Las texturas las genera `make_textures.py` con ruido fractal en NumPy dentro de Blender (`make_all(out)` las escribe en `textures/`). En el `.blend` se referencian con la ruta relativa `//..\textures\*.png` y en el `.glb` van embebidas.
- En Godot es **obligatorio** poner `vertex_color_use_as_albedo = true` y `vertex_color_is_srgb = true`: sin eso los colores salen lavados.
- No usar SSAO/SSIL con este modelo. En pruebas anteriores produjo bloques negros, posiblemente por triángulos de área cero en las puntas de los tubos.

## 9. Qué puede reemplazarse sin romper las animaciones

Las animaciones dependen **solo de los nombres y de la pose de reposo de los 41 huesos**, no de la malla. Por eso:

- **Se puede reemplazar la malla completa** por una nueva, siempre que se cumplan cinco condiciones:
  1. se pesa al mismo armature;
  2. se usan los mismos nombres de grupos de vértices;
  3. se conserva la pose de reposo (cabeza, cola y orientación de cada hueso, sobre todo `Hips`, `Chest`, alas y piernas);
  4. se mantiene la escala (1 unidad = 1 m) y la orientación (frente −Y en Blender);
  5. se conservan los nombres de los materiales que los scripts de Godot buscan por subcadena: `Feather`, `Hair`, `Mask`, `Flesh`, `Bone`.
- **Se pueden reemplazar por partes**: la cabeza y la máscara (todo a `Head`), el cabello (`Head`/`HairBack`/`HairSide`), las alas (cadena `Wing`), las manos (`Hand`/`Claws`) y los pies (`Foot`).
- **Se pueden agregar huesos nuevos** como hijos (dedos, mandíbula, plumas secundarias, cadenas de cabello). Las animaciones existentes los ignoran y quedan en reposo. Hay que animarlos aparte o con física.
- **Lo que rompe las animaciones:** renombrar o quitar huesos, cambiar su jerarquía o mover su pose de reposo. En ese caso, las rotaciones grabadas ya no apuntan al mismo lugar.

## 10. Limitaciones técnicas del modelo actual

- **Fidelidad:** la anatomía se aproxima con tubos y elipsoides. La máscara, las costillas, la musculatura, las manos y los pies son simplificados y no siguen las formas de la ilustración. El cabello son tubos, no tarjetas de pelo con alfa.
- **Topología:** 377 islas sueltas, sin flujo de bordes para deformar bien en codos, rodillas y hombros, y sin UV pensadas para pintar. Los UV son proyecciones automáticas para texturas en mosaico.
- **Texturas:** son en mosaico (ruido), no pintadas a mano para este personaje. Casi todo el color va por vértice.
- **Rig:** no hay IK, ni dedos individuales (las garras son un solo hueso por mano), ni mandíbula. Tampoco hay huesos de control ni física de cabello y plumas.
- **Animación:** está escrita con fórmulas senoidales. Es rígida en contactos (sin IK de pies) y sin *root motion*. Además, el glTF no marca los bucles.
- **Rendimiento:** 114 k triángulos y 7 superficies es razonable para un personaje principal, pero hay mucho gasto en el cabello.
- **Integración en el juego:** `monster.gd` es del prototipo anterior. Depende de una API que ya no existe en el nivel actual (`mine.find_path`, `mine.sfx`, `mine.freshest_scent`, `mine.on_chase`, `player.hurt`, `player.noise`...). Hoy el monstruo **no está en el juego**: está desactivado a pedido del creador. Solo puede verse en el visor (`main.tscn`).

## 11. Pasos para exportar e integrar una versión nueva

1. **Conservar el rig.** Partir del `Beriloz_Rig` de `beriloz.blend` (o regenerarlo con la sección `# esqueleto` de `build_beriloz.py`) sin cambiar nombres, jerarquía ni pose de reposo.
2. **Modelar la malla nueva** sobre la pose de reposo, en metros y con el frente en −Y. Puede ser una o varias mallas: el exportador las une bajo el mismo `Skeleton3D`.
3. **Pesar la malla** a los 41 huesos usando sus nombres como grupos de vértices, con un máximo de 4 influencias por vértice (límite de glTF/Godot).
4. **Materiales:** mantener los nombres que buscan los scripts de Godot (`*Feather*`, `*Hair*`, `*Mask*`, `*Flesh*`, `*Bone*`) o actualizar `main.gd`. Si se deja de usar color por vértice, quitar `vertex_color_use_as_albedo` en `main.gd` y `monster.gd`.
5. **Animaciones:** asignar las 7 acciones existentes (`Idle`, `Walk`, `Run`, `Levitate`, `LevitateForward`, `Attack`, `Crawl`) como pistas NLA, una por acción con su nombre exacto. Así lo espera el exportador (`export_animation_mode='NLA_TRACKS'`).
6. **Exportar a glTF binario** con las mismas opciones que `build_beriloz.py`: `export_animations=True`, `export_animation_mode='NLA_TRACKS'`, `export_skins=True`, `export_yup=True`, `export_vertex_color='MATERIAL'`.
7. **Reemplazar `godot/models/beriloz.glb`** con el mismo nombre y reimportar:
   ```bash
   godot --headless --path godot --import
   ```
8. **Verificar en el visor:** `ver_beriloz.bat`, o `godot --path godot -- --shots` para guardar una captura por vista y por animación en `renders/`.
9. Si el pipeline procedural se reemplaza por modelado manual, dejar de usar `reconstruir_modelo.bat`, porque regenera y sobrescribe el `.blend` y el `.glb`.

## 12. Capturas incluidas (`07_CAPTURAS`)

| Archivo | Vista |
|---|---|
| `01_frontal` | Frontal (ortográfica) |
| `02_trasera` | Trasera |
| `03_perfil_izquierdo`, `04_perfil_derecho` | Perfiles |
| `05_tres_cuartos` | Tres cuartos |
| `06_mascara_cabeza` | Máscara y cabeza |
| `07_torso_costillas` | Torso y costillas |
| `08_manos_garras` | Mano y garras |
| `09_piernas_pies` | Piernas y pies |
| `10_alas_extendidas_atras`, `10b_alas_extendidas_frente` | Alas en su máxima apertura (cuadro de `Levitate`) |
| `11_esqueleto_frontal`, `12_esqueleto_lateral` | Huesos en naranja sobre la malla translúcida |
| `anim_<Accion>_fNN` | Un cuadro central de cada una de las 7 animaciones |
| `godot_visor/` | Capturas anteriores del visor de Godot: 7 animaciones y 7 vistas |

Las capturas de Blender se hicieron con EEVEE en una copia temporal del `.blend`, con luz de tres puntos y sin interfaz.
