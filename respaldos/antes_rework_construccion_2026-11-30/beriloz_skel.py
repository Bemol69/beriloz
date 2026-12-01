"""Esqueleto de Beriloz (41 huesos) en coordenadas de la imagen de referencia refs/beriloz_ref.webp.
1 px = 2 mm; frente = -Y; lado 'R' = x negativo (izquierda de la imagen)."""
from mathutils import Vector

S = 0.002


def P(px, py, d=0.0):
    return Vector(((px - 512) * S, d, (1500 - py) * S))


def q(sd, px, py, d=0.0):
    sg = 1 if sd == 'R' else -1
    return Vector(((px - 512) * S * sg, d, (1500 - py) * S))


def R(px):
    return px * S


BONES = {}    # nombre -> (cabeza, cola)
PARENT = {}   # nombre -> (padre, conectado)


def bone(name, head, tail, parent=None, connect=False):
    BONES[name] = (Vector(head), Vector(tail))
    PARENT[name] = (parent, connect)


bone('Root', (0, 0, 0), (0, 0.3, 0))
bone('Hips', P(512, 800), P(512, 715), 'Root')
bone('Spine', P(512, 715), P(512, 560), 'Hips', True)
bone('Chest', P(512, 560), P(512, 340), 'Spine', True)
bone('Neck', P(512, 340), P(512, 285), 'Chest', True)
bone('Head', P(512, 285), P(512, 150), 'Neck', True)
bone('HairBack', P(512, 300, 0.11), P(512, 620, 0.13), 'Head')
for sd in ('R', 'L'):
    n = lambda b: f'{b}.{sd}'
    bone(n('HairSide'), q(sd, 450, 300, -0.02), q(sd, 432, 600, -0.04), 'Head')
    bone(n('UpperArm'), q(sd, 378, 348), q(sd, 305, 600), 'Chest')
    bone(n('ForeArm'), q(sd, 305, 600), q(sd, 285, 790), n('UpperArm'), True)
    bone(n('Hand'), q(sd, 285, 790), q(sd, 280, 838), n('ForeArm'), True)
    bone(n('Claws'), q(sd, 280, 838), q(sd, 272, 965), n('Hand'), True)
    bone(n('Thigh'), q(sd, 450, 835), q(sd, 454, 1088), 'Hips')
    bone(n('Shin'), q(sd, 454, 1088), q(sd, 456, 1392), n('Thigh'), True)
    bone(n('Foot'), q(sd, 456, 1392), q(sd, 446, 1496, -0.15), n('Shin'), True)
    bone(n('HipTusk'), q(sd, 395, 840, 0.02), q(sd, 350, 1060, 0.03), 'Hips')
    bone(n('Wing1'), q(sd, 440, 340, 0.10), q(sd, 330, 265, 0.16), 'Chest')
    bone(n('Wing2'), q(sd, 330, 265, 0.16), q(sd, 238, 152, 0.18), n('Wing1'), True)
    bone(n('Wing3'), q(sd, 238, 152, 0.18), q(sd, 75, 380, 0.18), n('Wing2'), True)
    bone(n('Wing4'), q(sd, 75, 380, 0.18), q(sd, 22, 575, 0.18), n('Wing3'), True)
    bone(n('Spider1'), q(sd, 430, 330, 0.10), q(sd, 352, 318, 0.13), 'Chest')
    bone(n('Spider2'), q(sd, 352, 318, 0.13), q(sd, 300, 160, 0.15), n('Spider1'), True)
    bone(n('Spider3'), q(sd, 300, 160, 0.15), q(sd, 378, 25, 0.13), n('Spider2'), True)
    bone(n('Spider4'), q(sd, 378, 25, 0.13), q(sd, 480, 150, 0.04), n('Spider3'), True)


# cola (agregada 2026-11-13): nace de la base de la columna, atras de la pelvis, y baja curvandose hasta el suelo.
# Huesos NUEVOS (no cambian los nombres existentes que usa el juego).
TAIL_PATH = [Vector(p) for p in ((0, 0.10, 1.47), (0, 0.30, 1.30), (0, 0.55, 1.02), (0, 0.85, 0.68), (0.04, 1.17, 0.40), (0.10, 1.50, 0.24))]
_tj = [TAIL_PATH[0], TAIL_PATH[1], TAIL_PATH[2], TAIL_PATH[3], TAIL_PATH[5]]
for _i in range(4):
    bone(f'Tail{_i + 1}', _tj[_i], _tj[_i + 1], 'Hips' if _i == 0 else f'Tail{_i}', _i > 0)


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


# Huesos del cuerpo base humano (malla femenina realista de Human Base Meshes, pose A) con los MISMOS nombres.
# Medidos sobre la malla (nivel 1). Lado L = x positivo.
HUMAN = {
    'Hips': ((0, 0.0, 0.86), (0, 0.0, 0.98)),
    'Spine': ((0, 0.0, 0.98), (0, 0.0, 1.12)),
    'Chest': ((0, 0.0, 1.12), (0, 0.0, 1.38)),
    'Neck': ((0, -0.01, 1.38), (0, -0.02, 1.45)),
    'Head': ((0, -0.02, 1.45), (0, -0.03, 1.641)),
}
_HL = {
    'UpperArm': ((0.165, 0.015, 1.33), (0.245, 0.02, 1.07)),
    'ForeArm': ((0.245, 0.02, 1.07), (0.325, -0.01, 0.905)),
    'Hand': ((0.325, -0.01, 0.905), (0.36, -0.045, 0.83)),
    'Claws': ((0.36, -0.045, 0.83), (0.42, -0.095, 0.70)),
    'Thigh': ((0.09, 0.0, 0.86), (0.11, -0.007, 0.47)),
    'Shin': ((0.11, -0.007, 0.47), (0.12, 0.035, 0.08)),
    'Foot': ((0.12, 0.035, 0.08), (0.15, -0.12, 0.02)),
}
HPARENT = {'Hips': None, 'Spine': 'Hips', 'Chest': 'Spine', 'Neck': 'Chest', 'Head': 'Neck'}
for _sd, _sg in (('L', 1), ('R', -1)):
    for _n, (_h, _t) in _HL.items():
        HUMAN[f'{_n}.{_sd}'] = ((_h[0] * _sg, _h[1], _h[2]), (_t[0] * _sg, _t[1], _t[2]))
    HPARENT.update({f'UpperArm.{_sd}': 'Chest', f'ForeArm.{_sd}': f'UpperArm.{_sd}', f'Hand.{_sd}': f'ForeArm.{_sd}',
                    f'Claws.{_sd}': f'Hand.{_sd}', f'Thigh.{_sd}': 'Hips', f'Shin.{_sd}': f'Thigh.{_sd}', f'Foot.{_sd}': f'Shin.{_sd}'})
