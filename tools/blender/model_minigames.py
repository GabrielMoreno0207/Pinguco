"""Peças dos minijogos do bar fechado (scripts/minigames): bolas de sinuca numeradas e o taco,
o alvo de dardos com o armário de portas de lousa e o dardo, os limões (inteiro, com folha
e cortado ao meio) e a pimenta. Exporta para assets/models/minigames/*.glb. Rodar no Blender:

    exec(open(r"C:/Pinguco/tools/blender/model_minigames.py", encoding="utf-8").read())

Coordenadas escritas como no Godot (x, y para cima, z para a frente); G() converte.
As peças ficam soltas, cada uma com a origem no centro, para o jogo montar e animar.
"""
import importlib
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = r"C:/Pinguco"
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
import common
importlib.reload(common)
from common import (lathe, join, clear_scene, TAU, T, FL, G, gtube, mesh, gbox, gsphere, grot, grod, gtorus,
                    gflat, painted, to_mesh)

OUT = os.path.join(ROOT, "assets", "models", "minigames")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "minigames")

INK = (0.08, 0.07, 0.07)
WHITE = (0.97, 0.96, 0.9)


def _apply(o):
    """Grava a transformação na malha (para mexer nos vértices depois)."""
    bpy.context.view_layer.update()
    o.data.transform(o.matrix_basis)
    o.matrix_basis.identity()
    return o


def _arc_cap(name, R, half_angle, seg=24, steps=5):
    """Calota de esfera em volta do eixo +z do Godot (o círculo branco do número)."""
    prof = [(R * math.sin(half_angle * k / steps), R * math.cos(half_angle * k / steps)) for k in range(steps, -1, -1)]
    o = lathe(name, prof, seg=seg, smooth_it=0, split_deg=None)
    grot(o, x=90)
    return _apply(o)


def _text_on_sphere(text, R, size, back=False):
    """Número escrito na esfera, centrado no polo +z (ou -z), colado na superfície."""
    cu = bpy.data.curves.new("num", "FONT")
    cu.body = text
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.size = size
    try:
        cu.font = bpy.data.fonts.load(r"C:/Windows/Fonts/arialbd.ttf", check_existing=True)
    except Exception:
        pass
    obj = bpy.data.objects.new("num", cu)
    bpy.context.scene.collection.objects.link(obj)
    m = to_mesh(obj)
    for v in m.data.vertices:
        x, y = v.co.x, v.co.y
        if back:
            x = -x
        # no plano do Godot de frente para +z: (x, y, R) -> Blender (x, -R, y)
        p = Vector((x, (R if back else -R), y))
        v.co = p.normalized() * R
    for p in m.data.polygons:
        p.use_smooth = False
    return m


# ------------------------------------------------------------------- sinuca

def _ball_sphere(R):
    """Esfera lisa (muitos anéis e sombreado suave), para a bola brilhar redondinha."""
    prof = [(R * math.sin(math.pi * i / 24), -R * math.cos(math.pi * i / 24)) for i in range(25)]
    return lathe("ball", prof, seg=40, smooth_it=0, split_deg=None)


BALL_R = 0.03
BALL_COLORS = {1: (1.0, 0.78, 0.08), 2: (0.12, 0.28, 0.85), 3: (0.88, 0.12, 0.1), 4: (0.42, 0.14, 0.62),
               5: (1.0, 0.48, 0.08), 6: (0.08, 0.52, 0.25), 7: (0.5, 0.1, 0.12), 8: (0.06, 0.06, 0.06),
               9: (1.0, 0.78, 0.08), 10: (0.12, 0.28, 0.85)}


def pool_ball(n):
    """Bola de sinuca número n (1 a 8 lisas, 9 e 10 listradas; 0 = branca com pintas)."""
    R = BALL_R
    if n == 0:
        body = _ball_sphere(R)
        dots = []
        for d in [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]:
            c = Vector(d) * R
            dots.append(_arc_cap("dot", R * 1.004, math.radians(9), seg=16, steps=2))
            # a calota nasce no +z: gira para a direção da pinta
            dots[-1].data.transform(Vector((0, -1, 0)).rotation_difference(Vector(G(*d))).to_matrix().to_4x4())
        return [painted("ball", body, T(WHITE, False, 0.12)), painted("dots", dots, T((0.85, 0.1, 0.1), False, 0.15))]
    color = BALL_COLORS[n]
    out = []
    if n >= 9:
        body = _ball_sphere(R)
        lat = math.radians(38)
        prof = [(R * 1.003 * math.cos(lat * k / 4), R * 1.003 * math.sin(lat * k / 4)) for k in range(-4, 5)]
        band = lathe("band", prof, seg=48, smooth_it=0, split_deg=None)
        out += [painted("ball", body, T(WHITE, False, 0.12)), painted("band", band, T(color, False, 0.12))]
    else:
        out.append(painted("ball", _ball_sphere(R), T(color, False, 0.12)))
    caps = [_arc_cap("cap", R * 1.006, math.radians(31), seg=32, steps=6)]
    back = _arc_cap("cap", R * 1.006, math.radians(31), seg=32, steps=6)
    back.data.transform(Matrix.Rotation(math.pi, 4, "Z"))  # Blender z = Godot y
    caps.append(back)
    out.append(painted("cap", caps, T(WHITE, False, 0.25)))
    size = R * (0.78 if n < 10 else 0.62)
    nums = [_text_on_sphere(str(n), R * 1.012, size), _text_on_sphere(str(n), R * 1.012, size, back=True)]
    out.append(painted("number", nums, FL(INK)))
    return out


def pool_cue():
    """Taco no eixo z: a sola azul na origem, o cabo em +z (o jogo aponta o -z para a bola).
    Sola, virola branca, haste de marfim, junta de metal, antebraço escuro com pontas
    claras, empunhadura enrolada e o pé de borracha. 1.45 m."""
    L = 1.45
    parts = {
        "tip": ([(0, -0.008), (0.0058, -0.008), (0.0062, 0.0), (0, 0.0)], T((0.2, 0.42, 0.85), False)),
        "ferrule": ([(0, 0.0), (0.0062, 0.0), (0.0063, 0.022), (0, 0.022)], T(WHITE, False, 0.3)),
        "shaft": ([(0, 0.022), (0.0063, 0.022), (0.0072, 0.4), (0.0098, 0.72), (0, 0.72)], T((0.95, 0.85, 0.62), True, 0.4)),
        "joint": ([(0, 0.72), (0.0108, 0.72), (0.0108, 0.745), (0, 0.745)], T((0.8, 0.8, 0.82), True, 0.2)),
        "forearm": ([(0, 0.745), (0.0108, 0.745), (0.0128, 1.04), (0, 1.04)], T((0.28, 0.12, 0.06), True, 0.35)),
        "wrap": ([(0, 1.04), (0.0131, 1.04), (0.0136, 1.3), (0, 1.3)], T((0.1, 0.1, 0.12), True, 0.8)),
        "sleeve": ([(0, 1.3), (0.0137, 1.3), (0.0142, L - 0.012), (0, L - 0.012)], T((0.28, 0.12, 0.06), True, 0.35)),
        "bumper": ([(0, L - 0.012), (0.0138, L - 0.012), (0.012, L), (0, L)], T(INK, False)),
    }
    out = []
    for name, (prof, mat) in parts.items():
        o = lathe(name, prof, seg=14, smooth_it=0)
        grot(o, x=90)
        out.append(painted(name, o, mat))
    # pontas de marfim subindo no antebraço e anéis na empunhadura
    points = []
    for k in range(4):
        a = k * TAU / 4
        c, s = math.cos(a), math.sin(a)
        r = 0.0112
        verts = [(c * r, s * r, 0.76), (c * r * 1.08 - s * 0.006, s * r * 1.08 + c * 0.006, 0.92),
                 (c * 0.0122, s * 0.0122, 0.98), (c * r * 1.08 + s * 0.006, s * r * 1.08 - c * 0.006, 0.92)]
        points.append(mesh("pt", verts + verts, [(0, 1, 2, 3), (7, 6, 5, 4)], split=None))
    rings = [gtorus("r", 0.0137, 0.0012, (0, 0, 0), seg=14, tube=4) for _ in range(2)]
    for r, z in zip(rings, (1.04, 1.3)):
        grot(r, x=90)
        r.location = G(0, 0, z)
    out.append(painted("inlay", points, T((0.95, 0.9, 0.78), False, 0.3)))
    out.append(painted("rings", rings, T((0.8, 0.8, 0.82), False, 0.2)))
    return out


def chalk():
    """Giz de taco (cubinho azul com a cavidade gasta em cima)."""
    box = gbox("chalk", (0.022, 0.022, 0.022), (0, 0.011, 0), bevel=0.003)
    dent = gsphere("dent", 0.008, (0, 0.023, 0), (1, 0.3, 1), seg=10)
    return [painted("chalk", box, T((0.2, 0.42, 0.85), True, 0.9)), painted("dent", dent, T((0.12, 0.28, 0.65), False))]


# ------------------------------------------------------------------- dardos

DART_RINGS = [0.00635, 0.016, 0.099, 0.107, 0.162, 0.170]


def _ring_sector(name, r0, r1, a0, a1, z, n=4):
    verts, faces = [], []
    for k in range(n + 1):
        a = a0 + (a1 - a0) * k / n
        verts += [(math.cos(a) * r0, math.sin(a) * r0, z), (math.cos(a) * r1, math.sin(a) * r1, z)]
    for k in range(n):
        i = 2 * k
        faces.append((i, i + 1, i + 3, i + 2))
    return mesh(name, verts, faces, split=None)


def dartboard():
    """Alvo de sisal, de frente para +z, origem no centro (pontos até raio 0.17; o aro preto,
    onde o jogo escreve os números, vai até 0.225). O 20 fica em cima."""
    back = lathe("back", [(0, 0), (0.225, 0), (0.232, 0.01), (0.232, 0.03), (0.225, 0.04), (0, 0.04)], seg=48, smooth_it=0)
    grot(back, x=90)
    back.location = G(0, 0, -0.04)
    groups = {"dark": [], "light": [], "red": [], "green": []}
    z = 0.0005
    for i in range(20):
        c = math.pi / 2 - i * TAU / 20
        a0, a1 = c - TAU / 40, c + TAU / 40
        even = i % 2 == 0
        groups["dark" if even else "light"].append(_ring_sector("s", DART_RINGS[1], DART_RINGS[2], a0, a1, z))
        groups["dark" if even else "light"].append(_ring_sector("s", DART_RINGS[3], DART_RINGS[4], a0, a1, z))
        groups["red" if even else "green"].append(_ring_sector("t", DART_RINGS[2], DART_RINGS[3], a0, a1, z))
        groups["red" if even else "green"].append(_ring_sector("d", DART_RINGS[4], DART_RINGS[5], a0, a1, z))
    bull = [_ring_sector("b", 0.0, DART_RINGS[0], 0, TAU, z + 0.0004, 16)]
    outer = [_ring_sector("o", DART_RINGS[0], DART_RINGS[1], 0, TAU, z, 16)]
    wires = []
    for i in range(20):
        a = math.pi / 2 - i * TAU / 20 + TAU / 40
        wires.append(grod("w", (math.cos(a) * DART_RINGS[1], math.sin(a) * DART_RINGS[1], 0.002),
                          (math.cos(a) * DART_RINGS[5], math.sin(a) * DART_RINGS[5], 0.002), 0.0012, seg=4))
    for r in DART_RINGS[1:]:
        t = gtorus("wr", r, 0.0012, (0, 0, 0.002), seg=48, tube=4)
        grot(t, x=90)
        wires.append(t)
    # parafusos do aro de números
    bolts = [gsphere("bolt", 0.006, (math.cos(a) * 0.215, math.sin(a) * 0.215, 0.001), (1, 1, 0.5), seg=8)
             for a in [k * TAU / 4 + TAU / 8 for k in range(4)]]
    return [painted("back", back, T((0.1, 0.1, 0.1))),
            painted("dark", groups["dark"], FL((0.12, 0.11, 0.1))),
            painted("light", groups["light"], FL((0.95, 0.88, 0.68))),
            painted("red", groups["red"] + bull, FL((0.85, 0.15, 0.12))),
            painted("green", groups["green"] + outer, FL((0.12, 0.55, 0.25))),
            painted("wire", wires + bolts, T((0.8, 0.8, 0.82), False, 0.3))]


def dart_cabinet():
    """Armário do alvo: fundo de madeira, moldura e as duas portas abertas, com lousa por
    dentro (o placar de giz é Label3D no jogo). Origem no centro do alvo; o alvo encosta no
    fundo (z = -0.04). A porta da esquerda vai de x = -0.33 a -0.62, a da direita espelhada."""
    W, H = 0.33, 0.34
    wood = (0.42, 0.22, 0.1)
    back = gbox("back", (2 * W, 2 * H, 0.02), (0, 0, -0.05), bevel=0.004)
    frame = [gbox("f", (2 * W + 0.04, 0.04, 0.1), (0, H + 0.02, -0.01), bevel=0.006),
             gbox("f", (2 * W + 0.04, 0.04, 0.1), (0, -H - 0.02, -0.01), bevel=0.006),
             gbox("f", (0.04, 2 * H, 0.1), (-W - 0.02 + 0.0, 0, -0.01), bevel=0.006),
             gbox("f", (0.04, 2 * H, 0.1), (W + 0.02, 0, -0.01), bevel=0.006)]
    doors, slate, trims, hinges = [], [], [], []
    ang = math.radians(15)
    for side in (-1, 1):
        # porta aberta 165 graus: deitada quase rente à parede, a ponta solta um pouco à frente
        hinge = Vector((side * (W + 0.04), 0.0, 0.04))
        yaw = -side * ang  # giro em y do Godot (= z do Blender)
        out_dir = Vector((side * math.cos(ang), 0.0, math.sin(ang)))
        center = hinge + out_dir * (W / 2)
        local = [("door", gbox("door", (W, 2 * H + 0.04, 0.022), (0, 0, 0), bevel=0.004), doors),
                 ("slate", gbox("slate", (W - 0.05, 2 * H - 0.04, 0.004), (0, 0, 0.012)), slate),
                 ("knob", gsphere("knob", 0.01, (side * (W / 2 - 0.03), 0, 0.02), seg=8), hinges)]
        for y in (H - 0.008, -H + 0.008):
            local.append(("t", gbox("t", (W - 0.03, 0.012, 0.01), (0, y, 0.012)), trims))
        for x in (W / 2 - 0.022, -W / 2 + 0.022):
            local.append(("t", gbox("t", (0.012, 2 * H - 0.02, 0.01), (x, 0, 0.012)), trims))
        rot = Matrix.Rotation(yaw, 4, "Z")
        place = Matrix.Translation(G(*center)) @ rot
        for _, o, bucket in local:
            _apply(o)
            o.data.transform(place)
            bucket.append(o)
        for y in (H - 0.08, -H + 0.08):
            hinges.append(gbox("h", (0.02, 0.05, 0.01), (hinge.x, y, 0.045)))
    return [painted("wood", [back] + frame + doors, T(wood)), painted("trim", trims, T((0.3, 0.15, 0.07), False)),
            painted("slate", slate, T((0.1, 0.16, 0.13), False, 0.95)), painted("metal", hinges, T((0.8, 0.7, 0.4), False, 0.3))]


def dart_stand():
    """Pedestal do armário do alvo, para os pontos sem parede boa (praia, rooftop): um poste
    atrás do armário e o pé em cruz no chão. Origem no centro do alvo (1.73 m do chão)."""
    h = 1.73
    wood = (0.36, 0.18, 0.08)
    post = gbox("post", (0.1, h + 0.25, 0.08), (0, -h / 2 + 0.12, -0.12), bevel=0.01)
    feet = [gbox("foot", (0.75, 0.06, 0.1), (0, -h + 0.03, -0.12), bevel=0.01),
            gbox("foot", (0.1, 0.06, 0.6), (0, -h + 0.03, -0.12), bevel=0.01)]
    braces = []
    for s in (-1, 1):
        braces.append(grod("brace", (s * 0.3, -h + 0.06, -0.12), (0, -h + 0.45, -0.12), 0.018, seg=6))
        braces.append(grod("brace", (0, -h + 0.06, -0.12 + s * 0.26), (0, -h + 0.45, -0.12), 0.018, seg=6))
    pads = [gsphere("pad", 0.03, (x, -h + 0.005, z), (1, 0.3, 1), seg=8)
            for x, z in [(-0.36, -0.12), (0.36, -0.12), (0, 0.16), (0, -0.4)]]
    return [painted("wood", [post] + feet, T(wood)), painted("brace", braces, T((0.3, 0.15, 0.07), False)),
            painted("pad", pads, T(INK, False))]


def dart():
    """Dardo com a ponta na origem apontando para -z e as penas em +z. 0.15 m."""
    point = lathe("point", [(0, 0), (0.0011, 0.002), (0.0014, 0.032), (0, 0.032)], seg=8, smooth_it=0)
    prof = [(0, 0.032), (0.0035, 0.033)]
    z = 0.036
    while z < 0.074:
        prof += [(0.0052, z), (0.0058, z + 0.002), (0.0058, z + 0.004), (0.0052, z + 0.006)]
        z += 0.007
    prof += [(0.0042, 0.079), (0.0028, 0.082), (0, 0.082)]
    barrel = lathe("barrel", prof, seg=14, smooth_it=0)
    shaft = lathe("shaft", [(0, 0.082), (0.0028, 0.082), (0.0026, 0.118), (0.0034, 0.124), (0, 0.124)], seg=10, smooth_it=0)
    for o in (point, barrel, shaft):
        grot(o, x=90)
    fin = [(0.0, 0.098), (0.008, 0.1), (0.024, 0.128), (0.024, 0.15), (0.0, 0.152)]
    stripe = [(0.002, 0.131), (0.0215, 0.131), (0.0215, 0.137), (0.002, 0.137)]

    def cross(pts, lift=0.0):
        verts, faces = [], []
        for k in range(4):
            a = k * TAU / 4
            ca, sa = math.cos(a), math.sin(a)
            # na frente de cada face um pouquinho afastada (a faixa fica em cima da pena)
            nx, ny = -sa * lift, ca * lift
            ring = [(ca * w + nx, sa * w + ny, zz) for w, zz in pts]
            ring2 = [(ca * w - nx, sa * w - ny, zz) for w, zz in pts]
            b = len(verts)
            verts += ring + ring2
            n = len(pts)
            faces.append(tuple(range(b, b + n)))
            faces.append(tuple(range(b + 2 * n - 1, b + n - 1, -1)))
        return mesh("fl", verts, faces, split=None)
    return [painted("point", point, T((0.78, 0.78, 0.8), False, 0.25)),
            painted("barrel", barrel, T((0.45, 0.45, 0.5), True, 0.3)),
            painted("shaft", shaft, T((0.1, 0.1, 0.12), False, 0.4)),
            painted("flight", cross(fin), FL((0.9, 0.2, 0.15))),
            painted("stripe", cross(stripe, 0.0006), FL(WHITE))]


# ------------------------------------------------------------------- limões

LIME_RIND = (0.36, 0.7, 0.14)
LIME_RX, LIME_RY = 0.045, 0.054


def _lime_profile(top=True, bottom=True):
    prof = []
    for k in range(0, 17):
        t = -math.pi / 2 + math.pi * k / 16
        prof.append((LIME_RX * math.cos(t), LIME_RY * math.sin(t)))
    if bottom:
        prof[0] = (0.0, -LIME_RY - 0.006)
        prof.insert(1, (0.006, -LIME_RY - 0.003))
    if top:
        prof[-1] = (0.0, LIME_RY + 0.008)
        prof.insert(-1, (0.007, LIME_RY + 0.004))
    return prof


def _dimples(r, z, th):
    # casquinha cheia de poros (sem mexer nas pontas)
    k = min(1.0, r / (LIME_RX * 0.5))
    return r * (1.0 + 0.012 * k * (math.sin(th * 19 + z * 260) * math.sin(z * 410 + th * 7)))


def lime_whole():
    """Limão inteiro, comprido em y, com poros na casca e o cabinho. Origem no centro."""
    body = lathe("rind", _lime_profile(), seg=30, rfunc=_dimples, smooth_it=1, split_deg=None)
    stem = gtube("stem", [(0, LIME_RY + 0.006, 0), (0.002, LIME_RY + 0.012, 0)], 0.0035, seg=6, res=2)
    spot = gsphere("spot", 0.012, (LIME_RX * 0.75, 0.01, LIME_RX * 0.55), (1, 1.4, 0.4), seg=8)
    grot(spot, y=35)
    return [painted("rind", body, T(LIME_RIND, True, 0.35)),
            painted("light", spot, T((0.62, 0.82, 0.26), False, 0.35)),
            painted("stem", stem, T((0.4, 0.3, 0.12), False))]


def lime_leaf():
    """Limão com cabinho e uma folha (o enfeite das ondas do minijogo)."""
    out = lime_whole()
    pts = [(0, 0), (0.012, -0.01), (0.022, -0.03), (0.02, -0.055), (0.0, -0.075), (-0.02, -0.055), (-0.022, -0.03),
           (-0.012, -0.01)]
    leaf = gflat("leaf", pts, 1.0, (0, 0, 0))
    grot(leaf, x=-60, z=-30)
    leaf.location = G(0.004, LIME_RY + 0.01, 0.0)
    vein = grod("vein", (0, 0, 0), (0, 0.072, 0), 0.0012, seg=4)
    grot(vein, x=-60 + 90, z=-30)
    vein.location = G(0.004, LIME_RY + 0.012, 0.0)
    # a folha tem as duas faces
    leaf2 = leaf.copy()
    leaf2.data = leaf.data.copy()
    bpy.context.scene.collection.objects.link(leaf2)
    _apply(leaf2)
    for p in leaf2.data.polygons:
        p.flip()
    out += [painted("leaf", [leaf, leaf2], T((0.16, 0.5, 0.18), True, 0.5))]
    return out


def lime_half():
    """Meio limão: a casca é a cúpula em -y e o corte olha para +y. No corte: o aro verde da
    casca, a parte branca, nove gomos com os gominhos riscados, o miolo e as sementes.
    Origem no meio do corte."""
    r = LIME_RX
    prof = [(0.0, -LIME_RY - 0.006), (0.006, -LIME_RY - 0.003)]
    for k in range(1, 9):
        t = -math.pi / 2 + (math.pi / 2) * k / 8
        prof.append((r * math.cos(t), LIME_RY * math.sin(t)))
    prof[-1] = (r, 0.0)
    dome = lathe("dome", prof, seg=30, rfunc=_dimples, smooth_it=1, split_deg=None)
    rind_ring = _ring_sector("ring", r * 0.93, r * 1.005, 0, TAU, 0.0, 30)
    pith = _ring_sector("pith", 0.0, r * 0.93, 0, TAU, 0.0004, 30)
    pulp, lines, seeds = [], [], []
    n = 9
    rng = random.Random(3)
    for i in range(n):
        a0, a1 = i * TAU / n + 0.045, (i + 1) * TAU / n - 0.045
        pulp.append(_ring_sector("p", r * 0.13, r * 0.83, a0, a1, 0.0009, 4))
        for j in range(4):
            a = a0 + (a1 - a0) * (j + 0.5) / 4
            r0, r1 = r * rng.uniform(0.2, 0.35), r * rng.uniform(0.6, 0.78)
            tri = [(math.cos(a) * r0, math.sin(a) * r0, 0.0013), (math.cos(a + 0.035) * r1, math.sin(a + 0.035) * r1, 0.0013),
                   (math.cos(a - 0.035) * r1, math.sin(a - 0.035) * r1, 0.0013)]
            lines.append(mesh("l", tri + tri, [(0, 1, 2), (5, 4, 3)], split=None))
    for a in (0.4, 2.6, 4.4):
        seeds.append(gsphere("seed", 0.0035, (math.cos(a) * r * 0.42, math.sin(a) * r * 0.42, 0.0016), (1.6, 1, 0.5), seg=8))
    face = [rind_ring, pith] + pulp + lines + seeds
    for o in face:
        grot(o, x=-90)  # o corte olha para +y
    return [painted("rind", [dome, rind_ring], T(LIME_RIND, True, 0.35)), painted("pith", pith, FL((0.96, 0.97, 0.82))),
            painted("pulp", pulp, T((0.7, 0.9, 0.3), False, 0.15, 0.08)), painted("vesicle", lines, FL((0.58, 0.8, 0.22))),
            painted("seed", seeds, T((0.95, 0.9, 0.7), False))]


def chili():
    """Pimenta malagueta brilhante (a que não se corta). Origem no meio, comprida em x."""
    pts = [(-0.06, 0.0, 0), (-0.03, 0.009, 0), (0.0, 0.008, 0), (0.03, 0.0, 0), (0.058, -0.016, 0)]
    body = gtube("body", pts, 0.016, seg=12, res=8)
    for v in body.data.vertices:
        # afina até a ponta
        x = v.co.x
        k = min(1.0, max(0.0, (x + 0.06) / 0.12))
        c = Vector((x, v.co.y, 0.0))
        # aproxima do eixo da curva (aproximação boa o bastante para uma pimenta)
        axis_z = -0.016 * max(0.0, (x - 0.02) / 0.04) if x > 0.02 else 0.009 * math.sin((x + 0.06) / 0.09 * math.pi)
        off = Vector((0.0, v.co.y, v.co.z - axis_z))
        v.co = Vector((x, 0.0, axis_z)) + off * (1.0 - 0.75 * k ** 2)
    tipc = gsphere("tip", 0.004, (0.062, -0.019, 0), seg=6)
    cap = gsphere("cap", 0.017, (-0.062, 0.0, 0), (0.6, 1, 1), seg=12)
    stem = gtube("stem", [(-0.066, 0.0, 0), (-0.08, 0.004, 0), (-0.09, 0.016, 0), (-0.092, 0.026, 0)], 0.0035, seg=6, res=4)
    shine = gsphere("shine", 0.01, (-0.02, 0.018, 0.009), (2.0, 0.4, 0.6), seg=8)
    return [painted("body", [body, tipc], T((0.86, 0.08, 0.05), True, 0.2)), painted("stem", [cap, stem], T((0.2, 0.5, 0.15))),
            painted("shine", shine, FL((1.0, 0.6, 0.55)))]


MODELS = {"pool_cue": pool_cue, "chalk": chalk, "dartboard": dartboard, "dart_cabinet": dart_cabinet,
          "dart_stand": dart_stand, "dart": dart,
          "lime_whole": lime_whole, "lime_leaf": lime_leaf, "lime_half": lime_half, "chili": chili}
for _n in range(11):
    MODELS["pool_ball_%d" % _n] = (lambda n=_n: pool_ball(n))


def build_all(only=None):
    files = common.build_models(MODELS, None, OUT, BLEND_DIR, only)
    if only:
        return files
    clear_scene()
    x = 0.0
    for name in MODELS:
        for o in common.built(MODELS, None, name):
            o.name = "%s__%s" % (name, o.name)
            o.location = G(x, 1.0, 0)
        x += 0.25 if name.startswith("pool_ball") else 0.6
    common.showcase_camera(x / 2, 1.0, 6.0, 1.3)
    common.save_copy(os.path.join(BLEND_DIR, "_vitrine_minijogos.blend"))
    return files


if not globals().get("PINGUCO_NO_BUILD"):
    result = build_all(globals().get("PINGUCO_ONLY"))
