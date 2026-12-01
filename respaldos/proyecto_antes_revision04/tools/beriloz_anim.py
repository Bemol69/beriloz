"""Animaciones de Beriloz (portadas tal cual de la v1, tools/build_beriloz.py).
Idle, Walk, Run, Levitate, LevitateForward, Crawl (en loop) y Attack (sin loop), como pistas NLA."""
import bpy
from math import sin, cos, pi, radians
from mathutils import Matrix, Vector

rig = AD = None
REST = {}
ACTIONS = {}


def LR(pose, name, rx=0, ry=0, rz=0, r=None):
    """Angulos dados para el lado L (x+); R se refleja salvo que se pase r=(rx,ry,rz) ya en convencion L."""
    pose[name + '.L'] = (rx, ry, rz)
    a = r if r is not None else (rx, ry, rz)
    pose[name + '.R'] = (a[0], -a[1], -a[2])


def key_pose(frame, pose, loc=(0, 0, 0), prev=None):
    prev = {} if prev is None else prev
    for pb in rig.pose.bones:
        rx, ry, rz = pose.get(pb.name, (0, 0, 0))
        D = Matrix.Rotation(radians(rz), 3, 'Z') @ Matrix.Rotation(radians(ry), 3, 'Y') @ Matrix.Rotation(radians(rx), 3, 'X')
        Rm = REST[pb.name]
        qt = (Rm.inverted() @ D @ Rm).to_quaternion()
        if pb.name in prev and prev[pb.name].dot(qt) < 0:
            qt.negate()
        prev[pb.name] = qt.copy()
        pb.rotation_quaternion = qt
        pb.keyframe_insert('rotation_quaternion', frame=frame)
    hp = rig.pose.bones['Hips']
    hp.location = REST['Hips'].inverted() @ Vector(loc)
    hp.keyframe_insert('location', frame=frame)


def new_action(name):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    AD.action = act
    ACTIONS[name] = act
    return act


def finish_action(name, end):
    act = ACTIONS[name]
    try:
        act.use_frame_range = True
        act.frame_start, act.frame_end = 0, end
    except Exception:
        pass
    AD.action = None
    tr = AD.nla_tracks.new()
    tr.name = name
    tr.strips.new(name, 0, act)


def cyclic(name, N, step, fn):
    new_action(name)
    prev = {}
    for f in range(0, N + 1, step):
        pose, loc = fn(2 * pi * (f % N) / N)
        key_pose(f, pose, loc, prev)
    finish_action(name, N)


def secondary(p, ph, hair=5, amp=1.0, tusk=6):
    p['HairBack'] = (hair + 4 * amp * sin(2 * ph - 1), 0, 2 * sin(ph))
    LR(p, 'HairSide', hair * 0.6 + 3 * amp * sin(2 * ph - 1.3), 0, 0)
    LR(p, 'HipTusk', tusk + 5 * amp * sin(2 * ph - 0.8), -2, 0)
    LR(p, 'Spider2', 0, 3 * amp * sin(ph + 0.5), 0)
    LR(p, 'Spider4', 4 * amp * sin(ph + 1.5), 0, 0)
    tail_sway(p, ph, amp)


def tail_sway(p, ph, amp=1.0, lift=0.0, lash=0.0):
    """Cola: balanceo lateral (giro en Z) que se propaga de la raiz a la punta con desfase, y un leve sube-baja."""
    for i in range(4):
        p[f'Tail{i + 1}'] = (lift * (1 - i * 0.2) + 3 * amp * sin(2 * ph - 0.7 * i),
                             0,
                             lash * (1 + 0.3 * i) + (5 + 3 * i) * amp * sin(ph - 0.8 * i))


def idle(ph):
    s = sin(ph); p = {}
    p['Chest'] = (1.5 * s, 0, 0); p['Head'] = (-1.5 * s + 2, 0, 2 * sin(ph - 1))
    LR(p, 'UpperArm', 2 * s, -3 - 1.5 * s, 0)
    LR(p, 'ForeArm', -6 - 2 * s, 0, 0)
    LR(p, 'Claws', -6 * sin(ph - 1), 0, 0)
    LR(p, 'Wing1', 0, -3 - 3 * s, 0); LR(p, 'Wing3', 0, -3 * sin(ph - 0.8), 0)
    secondary(p, ph / 2, hair=1, amp=0.5, tusk=0)
    return p, (0, 0, -0.008 + 0.008 * s)


def walk(ph):
    s, c = sin(ph), cos(ph); p = {}
    p['Hips'] = (3, 2 * c, -6 * s)
    p['Spine'] = (2, 0, 5 * s); p['Chest'] = (3, -1.5 * c, 6 * s); p['Neck'] = (-3, 0, -3 * s); p['Head'] = (-4, 0, -2 * s)
    p['Thigh.L'] = (-4 - 28 * s, -2, 0); p['Thigh.R'] = (-4 + 28 * s, 2, 0)
    p['Shin.L'] = (8 + 42 * max(0, c) ** 1.3, 0, 0); p['Shin.R'] = (8 + 42 * max(0, -c) ** 1.3, 0, 0)
    p['Foot.L'] = (-6 + 14 * max(0, c) - 10 * max(0, s), 0, 0); p['Foot.R'] = (-6 + 14 * max(0, -c) - 10 * max(0, -s), 0, 0)
    p['UpperArm.L'] = (16 * s, -6, 0); p['UpperArm.R'] = (-16 * s, 6, 0)
    p['ForeArm.L'] = (-14 + 8 * s, 0, 0); p['ForeArm.R'] = (-14 - 8 * s, 0, 0)
    LR(p, 'Claws', -8, 0, 0)
    LR(p, 'Wing1', 0, -2 + 3 * sin(2 * ph), 4); LR(p, 'Wing3', 0, 3 * sin(2 * ph - 0.9), 0)
    secondary(p, ph)
    return p, (0, 0, -0.03 + 0.022 * cos(2 * ph))


def run(ph):
    s, c = sin(ph), cos(ph); p = {}
    p['Hips'] = (20, 3 * c, -9 * s)
    p['Spine'] = (5, 0, 8 * s); p['Chest'] = (8, -2 * c, 9 * s); p['Neck'] = (-12, 0, -5 * s); p['Head'] = (-16, 0, -4 * s)
    p['Thigh.L'] = (-32 - 46 * s, -2, 0); p['Thigh.R'] = (-32 + 46 * s, 2, 0)
    p['Shin.L'] = (16 + 80 * max(0, c) ** 1.2, 0, 0); p['Shin.R'] = (16 + 80 * max(0, -c) ** 1.2, 0, 0)
    p['Foot.L'] = (10 + 25 * max(0, c) - 20 * max(0, s), 0, 0); p['Foot.R'] = (10 + 25 * max(0, -c) - 20 * max(0, -s), 0, 0)
    p['UpperArm.L'] = (28 + 24 * s, -22, 0); p['UpperArm.R'] = (28 - 24 * s, 22, 0)
    p['ForeArm.L'] = (-45 + 12 * s, 0, 0); p['ForeArm.R'] = (-45 - 12 * s, 0, 0)
    LR(p, 'Claws', -25, 0, 0)
    LR(p, 'Wing1', 0, -14 + 6 * sin(2 * ph), 22); LR(p, 'Wing2', 0, -6, 6); LR(p, 'Wing3', 0, -10 + 6 * sin(2 * ph - 0.9), 8)
    secondary(p, ph, hair=32, amp=1.5, tusk=24)
    LR(p, 'Spider1', -20, 0, 0); LR(p, 'Spider3', 12, 0, 0)
    return p, (0, 0, -0.07 + 0.05 * cos(2 * ph))


def wings_flap(p, ph, base, amp, sweep=0):
    LR(p, 'Wing1', 0, -base - amp * sin(ph), sweep)
    LR(p, 'Wing2', 0, -8 - 0.5 * amp * sin(ph - 0.5), 0)
    LR(p, 'Wing3', 0, -30 - 0.9 * amp * sin(ph - 1.0), 0)
    LR(p, 'Wing4', 0, -14 - 0.7 * amp * sin(ph - 1.5), 0)


def levitate(ph):
    s = sin(ph); p = {}
    p['Hips'] = (-3, 0, 0); p['Spine'] = (-3, 0, 0); p['Chest'] = (-3 + 2 * s, 0, 0); p['Head'] = (6, 0, 0)
    p['Thigh.L'] = (-10 + 2 * s, -3, 0); p['Thigh.R'] = (6 + 2 * sin(ph - 0.6), 3, 0)
    p['Shin.L'] = (28 - 3 * s, 0, 0); p['Shin.R'] = (10, 0, 0)
    LR(p, 'Foot', 38 + 3 * s, 0, 0)
    LR(p, 'UpperArm', 4, -20 - 4 * sin(ph - 0.7), 0)
    LR(p, 'ForeArm', -14, -6, 0)
    LR(p, 'Claws', -12 - 6 * sin(ph - 1.2), 0, 0)
    wings_flap(p, ph, 22, 18)
    secondary(p, ph / 2 + 0.4, hair=-2, amp=1.0, tusk=4)
    LR(p, 'Spider2', 0, -6 - 5 * sin(ph - 1), 0)
    return p, (0, 0, 0.42 + 0.06 * sin(ph - 0.9))


def levitate_fwd(ph):
    s = sin(ph); p = {}
    p['Hips'] = (36, 0, 0); p['Spine'] = (4, 0, 0); p['Chest'] = (6 + 2 * s, 0, 0); p['Neck'] = (-16, 0, 0); p['Head'] = (-24, 0, 0)
    p['Thigh.L'] = (18 + 3 * s, -3, 0); p['Thigh.R'] = (6 + 3 * sin(ph - 0.8), 3, 0)
    p['Shin.L'] = (32, 0, 0); p['Shin.R'] = (16, 0, 0)
    LR(p, 'Foot', 45, 0, 0)
    LR(p, 'UpperArm', 30 + 4 * s, -26, 0)
    LR(p, 'ForeArm', -22, 0, 0)
    LR(p, 'Claws', -20, 0, 0)
    wings_flap(p, ph, 18, 30, sweep=14)
    secondary(p, ph, hair=28, amp=1.2, tusk=26)
    LR(p, 'Spider1', -25, 0, 0); LR(p, 'Spider3', 20, 0, 0)
    return p, (0, 0, 0.36 + 0.05 * sin(ph - 0.9))


def crawl(ph):
    s, c = sin(ph), cos(ph); p = {}
    p['Hips'] = (80, 0, 7 * s)
    p['Spine'] = (-5, 0, -5 * s); p['Chest'] = (-9, 0, -6 * s); p['Neck'] = (-28, 0, 0); p['Head'] = (-38, 0, 5 * s)
    p['UpperArm.L'] = (-128 - 26 * s, -24, 0); p['UpperArm.R'] = (-128 + 26 * s, 24, 0)
    p['ForeArm.L'] = (-26 + 22 * s + 14 * max(0, c), 0, 0); p['ForeArm.R'] = (-26 - 22 * s + 14 * max(0, -c), 0, 0)
    p['Hand.L'] = (30, 0, 0); p['Hand.R'] = (30, 0, 0)
    p['Claws.L'] = (25 - 20 * max(0, c), 0, 0); p['Claws.R'] = (25 - 20 * max(0, -c), 0, 0)
    p['Thigh.L'] = (2 + 14 * s, -24 - 8 * s, 0); p['Thigh.R'] = (2 - 14 * s, 24 - 8 * s, 0)
    p['Shin.L'] = (10 - 8 * s, 0, 0); p['Shin.R'] = (10 + 8 * s, 0, 0)
    LR(p, 'Foot', 55, 0, 0)
    LR(p, 'Wing1', 0, 8 + 3 * sin(2 * ph), 10); LR(p, 'Wing3', 0, 6 + 4 * sin(2 * ph - 1), 0)
    LR(p, 'HipTusk', -10 + 5 * sin(2 * ph), -8, 0)
    p['HairBack'] = (-20 + 4 * sin(2 * ph), 0, 0); LR(p, 'HairSide', 6 * sin(2 * ph - 1), 0, 0)
    LR(p, 'Spider1', 0, 0, 0); LR(p, 'Spider2', 0, 5 * sin(ph), 0); LR(p, 'Spider4', 25 + 10 * s, 0, 0, r=(25 - 10 * s, 0, 0))
    tail_sway(p, ph, 1.4, lift=-55)          # gateando la cadera gira 80 grados: la cola se baja para arrastrarse
    return p, (0, 0.35, -1.16 + 0.02 * sin(2 * ph))


def attack():
    new_action('Attack')
    prev = {}
    k0 = {}
    LR(k0, 'UpperArm', 0, -4, 0); LR(k0, 'ForeArm', -8, 0, 0)
    k1 = {}  # anticipacion
    k1['Hips'] = (-6, 0, -8); k1['Spine'] = (-4, 0, -12); k1['Chest'] = (-6, 0, -24); k1['Head'] = (4, 0, 22)
    k1['UpperArm.R'] = (-150, 28, 0); k1['ForeArm.R'] = (-65, 0, 0); k1['Claws.R'] = (-25, 0, 0)
    k1['UpperArm.L'] = (-22, -10, 0); k1['ForeArm.L'] = (-50, 0, 0)
    k1['Thigh.L'] = (-18, -3, 0); k1['Shin.L'] = (16, 0, 0); k1['Thigh.R'] = (10, 4, 0); k1['Shin.R'] = (8, 0, 0)
    LR(k1, 'Wing1', 0, -30, 12); LR(k1, 'Wing3', 0, -35, 0); LR(k1, 'Wing4', 0, -15, 0)
    LR(k1, 'Spider1', -25, 0, 0); LR(k1, 'Spider2', -10, -8, 0); LR(k1, 'Spider4', -15, 0, 0)
    k1['HairBack'] = (-6, 0, 0); LR(k1, 'HipTusk', -6, 0, 0)
    k2 = {}  # impacto
    k2['Hips'] = (10, 0, 6); k2['Spine'] = (8, 0, 10); k2['Chest'] = (16, 0, 22); k2['Head'] = (-10, 0, -14)
    k2['UpperArm.R'] = (-72, -8, 0); k2['ForeArm.R'] = (-18, 0, 0); k2['Claws.R'] = (10, 0, 0)
    k2['UpperArm.L'] = (20, -18, 0); k2['ForeArm.L'] = (-30, 0, 0)
    k2['Thigh.L'] = (-30, -3, 0); k2['Shin.L'] = (30, 0, 0); k2['Thigh.R'] = (16, 4, 0); k2['Shin.R'] = (14, 0, 0)
    LR(k2, 'Wing1', 0, -10, -14); LR(k2, 'Wing3', 0, -20, -10)
    LR(k2, 'Spider1', 30, 0, 0); LR(k2, 'Spider2', 20, 6, 0); LR(k2, 'Spider3', 25, 0, 0); LR(k2, 'Spider4', 25, 0, 0)
    k2['HairBack'] = (18, 0, 0); LR(k2, 'HairSide', 14, 0, 0); LR(k2, 'HipTusk', 16, 0, 0)
    k3 = dict(k2)  # remate cruzando el cuerpo
    k3['Chest'] = (22, 0, 32); k3['Spine'] = (10, 0, 14); k3['Head'] = (-14, 0, -22)
    k3['UpperArm.R'] = (-28, -34, 0); k3['ForeArm.R'] = (-12, 0, 0); k3['Claws.R'] = (28, 0, 0)
    LR(k3, 'Spider1', 42, 0, 0); LR(k3, 'Spider2', 28, 8, 0); LR(k3, 'Spider3', 30, 0, 0); LR(k3, 'Spider4', 30, 0, 0)
    LR(k3, 'Wing1', 0, -4, -22); LR(k3, 'Wing3', 0, -12, -14)
    tail_sway(k1, 0, 0.0, lift=8, lash=-14)      # coletazo: se carga a un lado y azota al otro
    tail_sway(k2, 0, 0.0, lift=4, lash=18)
    tail_sway(k3, 0, 0.0, lift=2, lash=24)
    k4 = {}
    for kname in set(k3) | set(k0):
        a, b = k3.get(kname, (0, 0, 0)), k0.get(kname, (0, 0, 0))
        k4[kname] = tuple(a[i] * 0.55 + b[i] * 0.45 for i in range(3))
    key_pose(0, k0, (0, 0, 0), prev)
    key_pose(9, k1, (0, 0.04, -0.03), prev)
    key_pose(13, k2, (0, -0.10, -0.08), prev)
    key_pose(16, k3, (0, -0.14, -0.11), prev)
    key_pose(23, k4, (0, -0.08, -0.07), prev)
    key_pose(36, k0, (0, 0, 0), prev)
    finish_action('Attack', 36)


def build(the_rig, scene):
    global rig, AD
    rig = the_rig
    scene.render.fps = 24
    rig.animation_data_create()
    AD = rig.animation_data
    REST.clear()
    REST.update({pb.name: pb.bone.matrix_local.to_3x3() for pb in rig.pose.bones})
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
    cyclic('Idle', 60, 5, idle)
    cyclic('Walk', 32, 2, walk)
    cyclic('Run', 20, 2, run)
    cyclic('Levitate', 60, 4, levitate)
    cyclic('LevitateForward', 40, 4, levitate_fwd)
    cyclic('Crawl', 48, 3, crawl)
    attack()
    return ACTIONS


def use(action, frame, scene):
    if action is None:
        AD.action = None
        for pb in rig.pose.bones:
            pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    else:
        AD.action = ACTIONS[action]
        try:
            if AD.action_slot is None:
                AD.action_slot = ACTIONS[action].slots[0]
        except Exception:
            pass
    scene.frame_set(frame)
