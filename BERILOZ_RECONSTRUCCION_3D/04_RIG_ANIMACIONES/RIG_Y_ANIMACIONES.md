# Beriloz · Rig y animaciones

Archivos de esta carpeta:

| Archivo | Contenido |
|---|---|
| `jerarquia_huesos.txt` | Árbol de los 41 huesos del armature `Beriloz_Rig` (extraído del `.blend`). |
| `datos_modelo.json` | Datos extraídos del `.blend`: objetos, mallas, materiales, imágenes, huesos (cabeza, cola, largo, padre, deforma), acciones (rango, curvas, huesos animados) y vértices por grupo de pesos. |
| este documento | Explicación de las animaciones y de los pesos. |

**Dónde están el rig y las animaciones (no se duplicaron):**
- En el `.blend`: `01_MODELO_ORIGINAL/blender/beriloz.blend` contiene el objeto `Beriloz_Rig` (ARMATURE), sus 7 acciones (*Action*, con fake user) y una pista NLA por acción.
- En los exportados: `01_MODELO_ORIGINAL/exportados/beriloz.glb` y `beriloz.fbx` llevan el armature, la piel (*skin*) y las 7 animaciones horneadas.
- Las animaciones **se generan por código**: `02_SCRIPTS_BLENDER/build_beriloz.py`, desde la sección `# ===== ANIMACIONES` (`LR`, `key_pose`, `cyclic`, `secondary`, `idle`, `walk`, `run`, `wings_flap`, `levitate`, `levitate_fwd`, `crawl`, y los fotogramas clave de `Attack`).

## Esqueleto

- 41 huesos y una sola raíz (`Root`). Todos deforman. No hay restricciones (*constraints*), IK, huesos de control ni de dirección (*pole*): las poses se escriben directamente en cuaternión sobre cada hueso.
- Convención del personaje: el frente mira a **−Y** y arriba es **+Z** (Blender). En el glTF, Godot lo recibe con Y arriba y el frente en +Z.
- Las coordenadas de construcción están en píxeles de la ilustración `06_REFERENCIAS/beriloz_ref.png` (1024×1536), con 1 px = 2 mm (`P()`/`q()` en el script). La altura total con alas y corona es de unos 2,97 m (dimensiones de la malla: 2,01 × 0,39 × 2,97 m).
- Grupos de huesos:
  - Cuerpo: `Root > Hips > Spine > Chest > Neck > Head`.
  - Brazos: `UpperArm > ForeArm > Hand > Claws` (.L/.R), que cuelgan de `Chest`.
  - Piernas: `Thigh > Shin > Foot` (.L/.R), que cuelgan de `Hips`.
  - Colmillos de cadera: `HipTusk.L/.R`, que cuelgan de `Hips`.
  - Cabello: `HairBack`, `HairSide.L/.R`, que cuelgan de `Head`.
  - Alas: `Wing1 > Wing2 > Wing3 > Wing4` (.L/.R), que cuelgan de `Chest`.
  - Apéndices arácnidos de la espalda: `Spider1 > Spider2 > Spider3 > Spider4` (.L/.R), que cuelgan de `Chest`.

## Pesos de vértices

- Una sola malla, `Beriloz`, con 41 grupos de vértices (uno por hueso) y el modificador `Armature`.
- Cada vértice tiene como máximo **3 influencias**; el promedio es de **1,34**. La mayoría de las piezas son rígidas (1 hueso) y solo las transiciones mezclan 2.
- Los pesos se asignan por código. `auto_w()` calcula la distancia a los 2 huesos más cercanos y aplica una caída 1/d³. Hay reglas explícitas por pieza: `body_w()` para el cuerpo esculpido, `hair_w()` para el cabello y pesos fijos para cada pluma.
- Vértices por hueso (en `datos_modelo.json`, `vertices_por_hueso`): `Head` 32 578 (cabeza, máscara, corona y la mayor parte del cabello), `Chest` 7 125, `Hips` 5 503, `HairBack` 1 746, `HairSide.L/.R` 1 117 cada uno, `Wing1` a `Wing4` entre 351 y 594 por lado, `Spider1` a `Spider3` 148 por lado y `Spider4` 332 por lado.
- **Deformación:** el cuerpo esculpido es continuo (Skin + Subdivision) y se dobla con mezclas suaves en cintura, hombros y caderas. Costillas, vértebras, placas, garras y plumas son piezas sueltas dentro de la misma malla y se mueven rígidas con su hueso. No hay *shape keys* ni correctivos.

## Las 7 animaciones

Todas están a 24 fps en Blender. El glTF guarda tiempos en segundos; Godot las importa con 1 pista de posición (`Hips`) y 40 de rotación.

| Acción (Blender/Godot) | Nombre en el juego | Fotogramas | Duración | Tipo | Cómo se construye |
|---|---|---|---|---|---|
| `Idle` | reposo | 0–60 (clave cada 5) | 2,5 s | ciclo | Respiración del pecho, cabeza que oscila, garras y alas que se mueven poco, más `secondary()`. |
| `Walk` | caminar | 0–32 (cada 2) | 1,33 s | ciclo | Cadera que balancea, piernas con rodilla y tobillo, brazos alternos, aleteo leve. |
| `Run` | correr | 0–20 (cada 2) | 0,83 s | ciclo | Cuerpo inclinado adelante, zancadas amplias, brazos atrás y alas plegadas. |
| `Levitate` | levitar | 0–60 (cada 4) | 2,5 s | ciclo | `wings_flap(base 22°, amplitud 18°)`, piernas colgando y cabeza erguida. |
| `LevitateForward` | avanzar levitando | 0–40 (cada 4) | 1,67 s | ciclo | Aleteo amplio (amplitud 30°, barrido 14°) con el cuerpo inclinado. |
| `Attack` | atacar | 0, 9, 13, 16, 23, 36 | 1,5 s | una vez | Anticipación, zarpazo de la garra derecha, punzada de los apéndices y recuperación; la cadera avanza hasta 14 cm. |
| `Crawl` | arrastrarse | 0–48 (cada 3) | 2,0 s | ciclo | Cuerpo cerca del suelo, brazos que alternan alcance y arrastre, piernas abiertas. |

- **Movimiento secundario:** cabello, colmillos de cadera y apéndices *no tienen física*. `secondary(p, ph, hair, amp, tusk)` les suma oscilaciones senoidales desfasadas dentro de cada ciclo.
- **Desplazamiento:** solo `Hips` lleva traslación (rebote y avance). No hay *root motion*: el desplazamiento por el mundo lo hace el código del juego.

## Cómo reproduce Godot las animaciones

1. `beriloz.glb` se importa como escena (`05_GODOT/recursos/beriloz.glb.import`, a 30 fps al hornear; las duraciones se conservan). Queda este árbol: `beriloz > Beriloz_Rig > Skeleton3D > Beriloz (MeshInstance3D con skin)` + `AnimationPlayer` (ver `05_GODOT/godot_estructura_importada.txt`).
2. **No existe `AnimationTree`.** Se usa directamente el `AnimationPlayer` con mezcla cruzada: `player.play(nombre, 0.25)` en el visor y `anim.play(nombre, blend, velocidad)` en `monster.gd`.
3. El glTF no marca bucles (`loop_mode = 0` al importar). El bucle se activa por código: en `main.gd` todas son `LOOP_LINEAR` salvo `Attack`; `monster.gd` hace lo mismo.
4. `head_turn.gd` es un `SkeletonModifier3D` que, encima de la animación, gira `Spine`, `Chest`, `Neck` y `Head` (pesos 0,10 / 0,18 / 0,30 / 0,42) para que mire a un objetivo.
5. Al cargar, los materiales se ajustan por código: color por vértice en sRGB, plumas con recorte alfa y doble cara, metal en la máscara y *clearcoat* en la carne (ver el informe, sección 8).
