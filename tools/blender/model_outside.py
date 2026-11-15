"""O que fica lá fora de cada ponto, para a vista ter "um mundo de verdade" atrás:
  * rua do boteco: casas, sobrado, padaria, lanchonete, carro, poste com fiação,
    árvore, ponto de ônibus e orelhão;
  * praia: posto de salva-vidas, barco de pesca, guarda-sol com cadeiras e pedras;
  * centro (rooftop): arranha-céus, caixa d'água e ar-condicionado de telhado.
Exporta para assets/models/outside/*.glb. Rodar dentro do Blender:

    exec(open(r"C:/Pinguco/tools/blender/model_outside.py", encoding="utf-8").read())

Mesmo estilo cartum do resto (o Godot pinta cada peça pelo nome). A fachada olha para +z;
o Godot gira 180° para ela encarar o bar.
"""
import importlib
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

ROOT = r"C:/Pinguco"
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
import common
importlib.reload(common)
from common import (lathe, loft, join, export_glb, clear_scene, TAU, T, TX, GL, FL, EXT, dark, light,
                    G, gtube, mesh, ring_y, gbox, gcyl, gsphere, grot)

OUT = os.path.join(ROOT, "assets", "models", "outside")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "outside")


def window(parts, x, y, w, h, z, lit=True, grille=False, sill=True):
    """Janela na fachada (plano z): vidro + moldura grossa + peitoril (+ grade)."""
    parts["window" if lit else "window_dark"].append(gbox("w", (w, h, 0.04), (x, y, z + 0.01)))
    f = 0.08
    for dx, dy, sw, sh in ((0, h / 2 + f / 2, w + 2 * f, f), (0, -h / 2 - f / 2, w + 2 * f, f),
                           (-w / 2 - f / 2, 0, f, h), (w / 2 + f / 2, 0, f, h)):
        parts["frame"].append(gbox("f", (sw, sh, 0.1), (x + dx, y + dy, z + 0.03), bevel=0.015))
    if sill:
        parts["trim"].append(gbox("s", (w + 0.3, 0.07, 0.18), (x, y - h / 2 - 0.11, z + 0.07), bevel=0.02))
    if grille:
        for i in range(1, 4):
            parts["frame"].append(gtube("g", [(x - w / 2 + w * i / 4, y - h / 2, z + 0.06), (x - w / 2 + w * i / 4, y + h / 2, z + 0.06)],
                                        0.018, seg=6, res=2))
        parts["frame"].append(gtube("g", [(x - w / 2, y, z + 0.06), (x + w / 2, y, z + 0.06)], 0.018, seg=6, res=2))


def facade(w, h, d=4.0):
    """Corpo da construção (caixa) com platibanda na frente."""
    parts = {k: [] for k in ("wall", "trim", "roof", "window", "window_dark", "frame", "door", "steel", "awning", "sign",
                             "tank", "gate")}
    parts["wall"].append(gbox("body", (w, h, d), (0, h / 2, -d / 2), bevel=0.06))
    parts["trim"].append(gbox("plat", (w + 0.16, 0.22, 0.24), (0, h + 0.05, 0.02), bevel=0.04))
    parts["trim"].append(gbox("base", (w + 0.06, 0.3, 0.12), (0, 0.15, 0.02), bevel=0.03))
    return parts


def finish(parts):
    return [join(k, v) for k, v in parts.items() if v]


def roll_door(parts, x, w, h, open_frac=0.0):
    """Porta de aço de enrolar (com as listras) e o rolo em cima."""
    y0 = h * open_frac
    hh = h - y0
    if hh > 0.05:
        parts["steel"].append(gbox("rd", (w, hh, 0.05), (x, y0 + hh / 2, 0.02)))
        n = max(2, int(hh / 0.16))
        for i in range(n):
            parts["frame"].append(gbox("rl", (w, 0.025, 0.03), (x, y0 + (i + 0.5) * hh / n, 0.06)))
    parts["steel"].append(gbox("box", (w + 0.2, 0.3, 0.3), (x, h + 0.15, 0.1), bevel=0.04))


def house_sobrado():
    w, h = 6.2, 6.0
    p = facade(w, h)
    roll_door(p, -1.4, 2.6, 2.4)
    p["door"].append(gbox("d", (1.0, 2.2, 0.06), (1.6, 1.1, 0.02), bevel=0.02))
    p["trim"].append(gbox("knob", (0.08, 0.08, 0.08), (1.95, 1.05, 0.08), bevel=0.02))
    # sacadinha e janelas do andar de cima
    p["trim"].append(gbox("bal", (3.0, 0.14, 0.9), (-0.6, 3.15, 0.45), bevel=0.04))
    for i in range(7):
        p["frame"].append(gtube("gr", [(-2.0 + i * 0.47, 3.22, 0.85), (-2.0 + i * 0.47, 4.0, 0.85)], 0.025, seg=6, res=2))
    p["frame"].append(gtube("hr", [(-2.05, 4.0, 0.85), (0.85, 4.0, 0.85)], 0.035, seg=6, res=2))
    window(p, -1.4, 4.1, 1.1, 1.3, 0.0, lit=True)
    window(p, 0.3, 4.1, 0.8, 1.3, 0.0, lit=False)
    window(p, 2.0, 4.3, 1.0, 1.0, 0.0, lit=True, grille=True)
    # caixa d'água azul em cima da laje (clássica)
    p["tank"].append(gcyl("t", 0.7, 0.9, (1.6, h + 0.15, -1.5), seg=20))
    p["tank"].append(gcyl("tl", 0.74, 0.12, (1.6, h + 1.03, -1.5), seg=20))
    return finish(p)


def house_terrea():
    w, h = 5.6, 3.3
    p = facade(w, h)
    bpy.data.objects.remove(p["trim"].pop(0), do_unlink=True)  # sem platibanda: telhado de barro aparecendo
    # telhado de duas águas (cumeeira paralela à rua): um prisma fechado e maciço, com
    # beiral dos quatro lados. (A versão antiga eram duas placas finas "engrossadas", e as
    # normais saíam viradas: o telhado aparecia furado/escuro no jogo.)
    X = w / 2 + 0.35
    ze, zr, zb = 0.5, -2.0, -4.5       # beiral da frente, cumeeira, beiral de trás
    y0, y1, th = h - 0.02, h + 1.5, 0.16
    verts, faces = [], []
    for x in (-X, X):
        verts += [(x, y0, ze), (x, y0 + th, ze), (x, y1 + th, zr), (x, y0 + th, zb), (x, y0, zb)]
    faces = [(1, 6, 7, 2), (2, 7, 8, 3), (0, 5, 6, 1), (3, 8, 9, 4), (0, 4, 9, 5),
             (0, 1, 2, 3, 4), (5, 9, 8, 7, 6)]
    p["roof"].append(mesh("roof", verts, faces, split=30.0, recalc=True))
    # capas de telha: fileiras gordinhas descendo a água da frente + cumeeira
    for i in range(9):
        x = -X + 0.15 + (2 * X - 0.3) * i / 8
        p["roof"].append(gtube("tile", [(x, y0 + th + 0.03, ze - 0.02), (x, y1 + th + 0.03, zr)], 0.06, seg=8, res=2))
    p["roof"].append(gtube("ridge", [(-X - 0.03, y1 + th + 0.03, zr), (X + 0.03, y1 + th + 0.03, zr)], 0.09, seg=8, res=2))
    # empena (triângulo de parede) fechando embaixo do telhado, nas duas laterais
    for sx in (-1, 1):
        x = sx * (w / 2 - 0.03)
        p["wall"].append(mesh("gable", [(x, h - 0.05, 0.0), (x, y1, zr), (x, h - 0.05, -4.0)], [(0, 1, 2)], solid=0.06))
    window(p, -1.3, 1.6, 1.3, 1.1, 0.0, lit=True, grille=True)
    p["door"].append(gbox("d", (0.95, 2.1, 0.06), (1.4, 1.05, 0.02), bevel=0.02))
    # muro baixo com portão de grade na frente
    for sx in (-1, 1):
        p["gate"].append(gbox("m", (2.0, 1.0, 0.2), (sx * 1.8, 0.5, 1.4), bevel=0.04))
    for i in range(9):
        p["frame"].append(gtube("pg", [(-0.8 + 1.6 * i / 8, 0.05, 1.4), (-0.8 + 1.6 * i / 8, 1.15, 1.4)], 0.02, seg=6, res=2))
    p["frame"].append(gtube("pt", [(-0.8, 1.15, 1.4), (0.8, 1.15, 1.4)], 0.03, seg=6, res=2))
    return finish(p)


def shop_padaria():
    w, h = 7.0, 4.4
    p = facade(w, h)
    # porta de aço meio aberta mostrando o salão aceso, e a vitrine do lado
    roll_door(p, -1.2, 3.6, 2.6, open_frac=0.72)
    p["window"].append(gbox("in", (3.5, 1.9, 0.04), (-1.2, 0.95, 0.005)))  # 2,5 cm à frente da parede (não pisca)
    window(p, 2.2, 1.35, 1.8, 1.4, 0.0, lit=True, sill=False)
    # toldo inclinado
    aw = mesh("aw", [(-w / 2 + 0.1, 3.2, 0.0), (w / 2 - 0.1, 3.2, 0.0), (w / 2 - 0.1, 2.75, 1.1), (-w / 2 + 0.1, 2.75, 1.1)],
              [(0, 1, 2, 3)], solid=0.06)
    p["awning"].append(aw)
    for i in range(14):
        x = -w / 2 + 0.35 + i * (w - 0.7) / 13
        p["awning"].append(gsphere("sc", 0.25, (x, 2.72, 1.1), (1, 0.6, 0.3), seg=10))
    p["sign"].append(gbox("sg", (5.6, 0.9, 0.12), (0, 3.75, 0.08), bevel=0.05))
    return finish(p)


def shop_lanchonete():
    w, h = 5.0, 3.9
    p = facade(w, h)
    roll_door(p, -0.9, 2.6, 2.5)
    p["door"].append(gbox("d", (1.0, 2.2, 0.06), (1.6, 1.1, 0.02), bevel=0.02))
    window(p, 1.6, 2.95, 0.9, 0.5, 0.0, lit=True, sill=False)
    p["sign"].append(gbox("sg", (3.4, 0.7, 0.12), (-0.6, 3.15, 0.08), bevel=0.05))
    return finish(p)


# --------------------------------------------------------------- rua

def car():
    """Carrinho compacto de cartum: corpo gordo, cabine de vidro, rodas grandes."""
    body = loft("body", [(0.28, 1.62, 0.74, 0.3), (0.42, 1.72, 0.8, 0.36), (0.82, 1.7, 0.79, 0.36), (0.95, 1.55, 0.72, 0.3)], n=6)
    glass = loft("glass", [(0.94, 1.05, 0.68, 0.26), (1.3, 0.8, 0.6, 0.24)], n=6, cap_bottom=False, cap_top=False)
    glass.location = G(-0.15, 0, 0)
    roof = loft("roof", [(1.28, 0.84, 0.63, 0.25), (1.38, 0.78, 0.6, 0.24), (1.43, 0.7, 0.54, 0.2)], n=6)
    roof.location = G(-0.15, 0, 0)
    tires, hubs = [], []
    for sx in (-1, 1):
        for sz in (-1, 1):
            t = lathe("t", [(0, -0.12), (0.26, -0.12), (0.32, -0.08), (0.32, 0.08), (0.26, 0.12), (0, 0.12)], seg=20, smooth_it=1)
            grot(t, x=90)
            t.location = G(sx * 1.08, 0.32, sz * 0.72)
            tires.append(t)
            hb = gcyl("h", 0.16, 0.04, (0, 0, 0), seg=16)
            grot(hb, x=90)
            hb.location = G(sx * 1.08, 0.32, sz * 0.85)
            hubs.append(hb)
    chrome = [gbox("bf", (0.16, 0.18, 1.5), (1.72, 0.38, 0), bevel=0.06), gbox("br", (0.16, 0.18, 1.5), (-1.72, 0.38, 0), bevel=0.06)]
    head = [gsphere("hl", 0.12, (1.68, 0.7, sz * 0.52), (0.5, 1, 1), seg=12) for sz in (-1, 1)]
    tail = [gbox("tl", (0.06, 0.16, 0.26), (-1.72, 0.7, sz * 0.55), bevel=0.03) for sz in (-1, 1)]
    return [body, glass, roof, join("tire", tires), join("hub", hubs), join("chrome", chrome), join("headlight", head),
            join("taillight", tail)]


def power_pole():
    """Poste de concreto com cruzeta, isoladores, transformador e luminária virada para a rua (+z)."""
    pole = lathe("pole", [(0, 0), (0.17, 0), (0.15, 0.3), (0.1, 7.6), (0.08, 7.8), (0, 7.82)], seg=12, smooth_it=1)
    arm = [gbox("ca", (1.8, 0.14, 0.14), (0, 7.3, 0), bevel=0.02)]
    ins = [gcyl("in", 0.05, 0.16, (x, 7.37, 0), seg=10) for x in (-0.8, -0.3, 0.3, 0.8)]
    trafo = [gcyl("tr", 0.32, 0.8, (0, 5.4, -0.42), seg=16), gcyl("trc", 0.34, 0.08, (0, 6.2, -0.42), seg=16)]
    arm.append(gtube("la", [(0, 6.0, 0.1), (0, 6.35, 0.8), (0, 6.4, 1.6)], 0.05, seg=8, res=6))
    head = gbox("lh", (0.3, 0.14, 0.6), (0, 6.38, 1.75), bevel=0.05)
    lamp = gbox("lamp", (0.22, 0.04, 0.46), (0, 6.3, 1.75))
    return [pole, join("arm", arm + [head]), join("insulator", ins), join("transformer", trafo), lamp]


def tree():
    trunk = gtube("trunk", [(0, 0, 0), (0.1, 1.2, 0.05), (-0.05, 2.2, 0), (0.05, 2.8, 0.05)], 0.16, seg=10, res=6)
    branches = [gtube("b", [(0, 2.0, 0), (0.7, 2.6, 0.2)], 0.08, seg=8, res=2), gtube("b", [(0, 2.2, 0), (-0.6, 2.9, -0.2)], 0.08, seg=8, res=2)]
    rnd = random.Random(7)
    leaves = []
    for i in range(7):
        a = i * TAU / 7
        r = 0.9 if i else 0.0
        leaves.append(gsphere("l", rnd.uniform(0.75, 1.0), (math.cos(a) * r * 0.8, 3.1 + rnd.uniform(-0.2, 0.4), math.sin(a) * r * 0.8),
                              (1, 0.85, 1), seg=14))
    leaves.append(gsphere("l", 0.95, (0, 3.9, 0), (1, 0.85, 1), seg=14))
    curb = ring_y("curb", 0.5, 0.62, 0.06, 0.12, 20)
    return [join("trunk", [trunk] + branches), join("leaves", leaves), curb]


def bus_stop():
    frame = []
    for x in (-1.5, 1.5):
        frame.append(gtube("p", [(x, 0, -0.5), (x, 2.45, -0.5)], 0.05, seg=8, res=2))
        frame.append(gtube("p", [(x, 0, 0.5), (x, 2.3, 0.5)], 0.05, seg=8, res=2))
    roof = gbox("roof", (3.4, 0.1, 1.5), (0, 2.42, 0.05), bevel=0.04)
    grot(roof, x=-5)
    bench = [gbox("s", (2.4, 0.07, 0.4), (0, 0.48, -0.25), bevel=0.02)] + [gbox("l", (0.06, 0.48, 0.3), (x, 0.24, -0.25)) for x in (-1.0, 1.0)]
    panel = gbox("panel", (1.3, 1.8, 0.06), (-0.75, 1.25, -0.52), bevel=0.03)
    glass = gbox("glass", (1.4, 1.8, 0.03), (0.75, 1.25, -0.52))
    return [join("frame", frame), roof, join("bench", bench), panel, glass]


def orelhao():
    """Orelhão: concha oval aberta na frente, em cima de um pé de cano."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * 0.5, v.co.y * 0.46, v.co.z * 0.62))
    dead = [f for f in bm.faces if f.calc_center_median().y < -0.12]  # -y do Blender = +z do Godot
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.04)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    shell = common._finish("shell", bm, 60.0)
    shell.location = G(0, 2.0, 0)
    pole = gtube("pole", [(0, 0, -0.15), (0, 1.45, -0.15)], 0.06, seg=10, res=2)
    phone = [gbox("ph", (0.24, 0.42, 0.14), (0, 1.75, -0.28), bevel=0.04), gbox("hs", (0.07, 0.3, 0.07), (-0.16, 1.8, -0.2), bevel=0.03)]
    return [shell, pole, join("phone", phone)]


# --------------------------------------------------------------- praia

def lifeguard_tower():
    wood = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            wood.append(gtube("leg", [(sx * 0.95, 0, sz * 0.8), (sx * 0.8, 2.3, sz * 0.65)], 0.08, seg=8, res=2))
        wood.append(gtube("x", [(sx * 0.92, 0.3, -0.75), (sx * 0.83, 2.0, 0.7)], 0.05, seg=6, res=2))
    wood.append(gbox("deck", (2.2, 0.12, 1.9), (0, 2.36, 0.15), bevel=0.03))
    for i in range(8):
        wood.append(gbox("st", (0.7, 0.05, 0.12), (0, 0.3 * i + 0.1, 1.15 + i * 0.12)))
    wood.append(gtube("r1", [(-0.38, 0, 1.12), (-0.38, 2.4, 2.05)], 0.04, seg=6, res=2))
    wood.append(gtube("r2", [(0.38, 0, 1.12), (0.38, 2.4, 2.05)], 0.04, seg=6, res=2))
    cabin = [gbox("cb", (1.8, 1.3, 0.1), (0, 3.07, -0.6), bevel=0.03), gbox("cl", (0.1, 1.3, 1.3), (-0.85, 3.07, -0.05), bevel=0.03),
             gbox("cr", (0.1, 1.3, 1.3), (0.85, 3.07, -0.05), bevel=0.03), gbox("cf", (1.8, 0.5, 0.1), (0, 2.65, 0.6), bevel=0.03)]
    roof = mesh("roof", [(-1.25, 3.7, 1.0), (1.25, 3.7, 1.0), (1.25, 4.1, -1.0), (-1.25, 4.1, -1.0)], [(0, 1, 2, 3)], solid=0.12)
    flag = [gtube("fp", [(1.0, 2.4, 0.8), (1.0, 5.2, 0.8)], 0.03, seg=6, res=2)]
    cloth = mesh("flag", [(1.0, 5.15, 0.8), (1.0, 4.65, 0.8), (1.8, 4.85, 0.95), (1.75, 5.25, 0.9)], [(0, 1, 2, 3)], solid=0.02)
    return [join("wood", wood), join("cabin", cabin), roof, join("pole", flag), cloth]


def boat():
    """Barco de pesca de madeira encalhado na areia (casco aberto, bancos e remos)."""
    L, W, H = 3.6, 1.3, 0.75
    n = 14
    m = 9
    bm = bmesh.new()
    rows = []
    for i in range(n + 1):
        t = i / n
        x = -L / 2 + L * t
        half = W / 2 * math.sin(math.pi * min(max(t, 0.04), 0.96)) ** 0.6
        rise = 0.25 * (2 * t - 1) ** 4
        row = []
        for j in range(m + 1):
            s = j / m
            a = math.pi * s
            z = -half * math.cos(a)
            y = H + rise - (H - 0.05) * math.sin(a) ** 0.8 * (0.25 + 0.75 * math.sin(math.pi * t) ** 0.4)
            row.append(bm.verts.new(G(x, y, z)))
        rows.append(row)
    for i in range(n):
        for j in range(m):
            bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.05)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    hull = common._finish("hull", bm, 50.0)
    stripe = []
    for sz in (-1, 1):
        pts = []
        for i in range(1, n):
            t = i / n
            x = -L / 2 + L * t
            half = W / 2 * math.sin(math.pi * t) ** 0.6
            pts.append((x, H + 0.25 * (2 * t - 1) ** 4 - 0.02, sz * (half + 0.02)))
        stripe.append(gtube("st", pts, 0.035, seg=6, res=3))
    wood = [gbox("b1", (0.25, 0.05, W * 0.9), (-0.5, H - 0.15, 0)), gbox("b2", (0.25, 0.05, W * 0.85), (0.6, H - 0.15, 0))]
    wood.append(gtube("o1", [(-1.2, H - 0.1, 0.2), (1.0, H - 0.05, 0.45)], 0.025, seg=6, res=2))
    wood.append(gbox("pa", (0.4, 0.02, 0.16), (1.15, H - 0.04, 0.5), bevel=0.01))
    return [hull, join("stripe", stripe), join("wood", wood)]


def beach_umbrella():
    """Guarda-sol de gomos (duas cores alternadas) com duas cadeiras de praia."""
    R, top, low = 1.3, 2.35, 2.0
    seg = 8
    panels = {0: [], 1: []}
    for k in range(seg):
        a0, a1 = TAU * k / seg, TAU * (k + 1) / seg
        am = (a0 + a1) / 2
        verts = [(0, top, 0), (R * math.cos(a0), low, R * math.sin(a0)), (R * 0.93 * math.cos(am), low + 0.06, R * 0.93 * math.sin(am)),
                 (R * math.cos(a1), low, R * math.sin(a1))]
        panels[k % 2].append(mesh("p", verts, [(0, 1, 2), (0, 2, 3)], split=60.0, solid=0.03))
    pole = gtube("pole", [(0, 0, 0), (0, top + 0.1, 0)], 0.03, seg=8, res=2)
    chair, fabric = [], []
    for sx, yaw in ((-0.8, 20), (0.85, -25)):
        c_parts, f_parts = [], []
        for side in (-0.22, 0.22):
            c_parts.append(gtube("a", [(side, 0, 0.35), (side, 0.32, 0.1), (side, 0.85, -0.3)], 0.016, seg=6, res=4))
            c_parts.append(gtube("b", [(side, 0, -0.15), (side, 0.32, 0.25)], 0.016, seg=6, res=2))
        f_parts.append(mesh("f", [(-0.22, 0.32, 0.25), (0.22, 0.32, 0.25), (0.22, 0.25, 0.0), (-0.22, 0.25, 0.0),
                                  (0.22, 0.82, -0.28), (-0.22, 0.82, -0.28)], [(0, 1, 2, 3), (3, 2, 4, 5)], split=60.0, solid=0.015))
        for o in c_parts + f_parts:
            o.location = G(sx, 0, 0.7)
            o.rotation_euler.z = math.radians(yaw)
        chair += c_parts
        fabric += f_parts
    return [join("canopy", panels[0]), join("canopy2", panels[1]), pole, join("chair", chair), join("fabric", fabric)]


def rock():
    rnd = random.Random(3)
    out = []
    for i, (x, z, r) in enumerate(((0, 0, 1.0), (1.1, 0.4, 0.65), (-0.9, 0.5, 0.55), (0.4, -0.7, 0.5))):
        o = gsphere("r", r, (x, r * 0.35, z), (1.2, 0.75, 1.0), seg=10)
        for v in o.data.vertices:
            v.co *= rnd.uniform(0.86, 1.1)
        out.append(o)
    return [join("rock", out)]


# --------------------------------------------------------------- centro (vista do rooftop)

def tower_a():
    """Torre escalonada com coroa e antena (pisca-pisca vermelho no topo)."""
    facade = [gbox("t1", (9, 26, 9), (0, 13, 0), bevel=0.3), gbox("t2", (7, 10, 7), (0, 31, 0), bevel=0.3),
              gbox("t3", (4.5, 5, 4.5), (0, 38.5, 0), bevel=0.3)]
    roof = [gbox("c1", (9.4, 0.5, 9.4), (0, 26.1, 0), bevel=0.1), gbox("c2", (7.4, 0.5, 7.4), (0, 36.1, 0), bevel=0.1),
            gbox("c3", (4.9, 0.6, 4.9), (0, 41.1, 0), bevel=0.1)]
    detail = [gtube("ant", [(0, 41.3, 0), (0, 47, 0)], 0.15, seg=6, res=2)]
    beacon = [gsphere("bc", 0.35, (0, 47.1, 0), seg=10)]
    return [join("facade", facade), join("roof", roof), join("detail", detail), join("beacon", beacon)]


def tower_b():
    """Prédio laminar com caixa d'água e casa de máquinas no topo."""
    facade = [gbox("t", (14, 22, 7), (0, 11, 0), bevel=0.3)]
    roof = [gbox("c", (14.4, 0.5, 7.4), (0, 22.1, 0), bevel=0.1), gbox("m", (4, 2.5, 3), (-3, 23.5, 0), bevel=0.15)]
    detail = [gcyl("tk", 1.4, 2.0, (3.5, 22.3, 0), seg=16), gtube("ant", [(-3, 24.7, 0), (-3, 28, 0)], 0.1, seg=6, res=2)]
    beacon = [gsphere("bc", 0.3, (-3, 28.1, 0), seg=10)]
    return [join("facade", facade), join("roof", roof), join("detail", detail), join("beacon", beacon)]


def tower_c():
    """Torre redonda de cantos chanfrados com heliponto."""
    facade = lathe("facade", [(0, 0), (5, 0), (5, 34), (0, 34)], seg=12, smooth_it=0, split_deg=20.0)
    roof = [lathe("rf", [(0, 34), (5.3, 34), (5.3, 34.6), (0, 34.6)], seg=12, smooth_it=0)]
    detail = [lathe("hp", [(0, 34.6), (3.6, 34.6), (3.6, 35.0), (0, 35.0)], seg=24, smooth_it=0)]
    beacon = [gsphere("bc", 0.3, (x, 35.2, z), seg=8) for x, z in ((3.4, 0), (-3.4, 0), (0, 3.4), (0, -3.4))]
    return [facade, join("roof", roof), join("detail", detail), join("beacon", beacon)]


def water_tank():
    tank = [gcyl("t", 0.9, 1.3, (0, 1.2, 0), seg=18), gcyl("l", 0.95, 0.15, (0, 2.5, 0), seg=18)]
    legs = [gtube("lg", [(sx * 0.6, 0, sz * 0.6), (sx * 0.6, 1.2, sz * 0.6)], 0.06, seg=6, res=2) for sx in (-1, 1) for sz in (-1, 1)]
    legs.append(gbox("pl", (1.5, 0.08, 1.5), (0, 1.18, 0)))
    return [join("tank", tank), join("legs", legs)]


def ac_unit():
    box = gbox("box", (0.9, 0.7, 0.4), (0, 0.35, 0), bevel=0.05)
    fan = gcyl("fan", 0.26, 0.04, (0, 0, 0), seg=20)
    grot(fan, x=90)
    fan.location = G(0.12, 0.37, 0.2)
    return [box, fan]


MODELS = {
    "house_sobrado": house_sobrado, "house_terrea": house_terrea, "shop_padaria": shop_padaria,
    "shop_lanchonete": shop_lanchonete, "car": car, "power_pole": power_pole, "tree": tree, "bus_stop": bus_stop,
    "orelhao": orelhao, "lifeguard_tower": lifeguard_tower, "boat": boat, "beach_umbrella": beach_umbrella, "rock": rock,
    "tower_a": tower_a, "tower_b": tower_b, "tower_c": tower_c, "water_tank": water_tank, "ac_unit": ac_unit,
}


# ------------------------------------------------------------------- materiais
# Cada modelo sai com a cor "padrão" dele. Onde o jogo quer outra cor (as casas da rua, os
# carros, os guarda-sóis), a cena do Godot troca o material daquela peça na instância.

def house_paint(wall, accent=(1.0, 1.0, 1.0)):
    return {"wall": TX("reboco", wall), "trim": T((0.95, 0.93, 0.86), True, 0.8), "roof": TX("telha", (0.78, 0.33, 0.2)),
            "window": T((1.0, 0.82, 0.48), False, 0.5, 1.6), "window_dark": T((0.16, 0.2, 0.3), False, 0.3),
            "frame": T((0.22, 0.2, 0.2), True, 0.6), "door": TX("madeira", (0.5, 0.3, 0.16)),
            "steel": TX("portao", (0.58, 0.6, 0.64)), "awning": T(accent, True, 0.7), "sign": T(accent, True, 0.7),
            "tank": T((0.25, 0.5, 0.88), True, 0.6), "gate": TX("portao", dark(wall, 0.15))}


def car_paint(color):
    return {"body": TX("lataria", color), "roof": TX("lataria", light(color, 0.15)),
            "glass": T((0.35, 0.5, 0.65), True, 0.2), "tire": T((0.1, 0.1, 0.1), True, 0.9),
            "hub": T((0.82, 0.82, 0.85), False, 0.3), "chrome": T((0.82, 0.82, 0.85), True, 0.3),
            "headlight": T((1.0, 0.95, 0.75), False, 0.5, 2.0), "taillight": T((0.95, 0.15, 0.1), False, 0.5, 1.0)}


def umbrella_paint(color):
    return {"canopy": T(color, True, 0.7), "canopy2": T((0.98, 0.97, 0.92), True, 0.7),
            "pole": T((0.9, 0.9, 0.88), True, 0.5), "chair": T((0.9, 0.9, 0.92), True, 0.4),
            "fabric": T(dark(color, 0.1), True, 0.8)}


TOWER = {"facade": EXT("predio", (0.3, 0.32, 0.42)), "roof": T((0.22, 0.22, 0.26), True, 0.9),
         "detail": T((0.45, 0.45, 0.5), True, 0.5), "beacon": T((1.0, 0.15, 0.1), False, 0.5, 4.0)}

PAINT = {
    "house_sobrado": house_paint((0.55, 0.78, 0.6)),
    "house_terrea": house_paint((0.98, 0.62, 0.5)),
    "shop_padaria": house_paint((0.98, 0.88, 0.62), (0.85, 0.2, 0.2)),
    "shop_lanchonete": house_paint((0.62, 0.75, 0.95), (0.95, 0.75, 0.2)),
    "car": car_paint((0.95, 0.35, 0.25)),
    "power_pole": {"pole": T((0.72, 0.72, 0.7), True, 0.9), "arm": T((0.42, 0.42, 0.45), True, 0.6),
                   "insulator": T((0.45, 0.65, 0.5), False, 0.4), "transformer": T((0.5, 0.52, 0.56), True, 0.5),
                   "lamp": T((1.0, 0.85, 0.55), False, 0.5, 3.0)},
    "tree": {"trunk": TX("casca", (0.45, 0.3, 0.2)), "leaves": TX("folhagem", (0.28, 0.58, 0.25)),
             "curb": T((0.72, 0.72, 0.7), True, 0.9)},
    "bus_stop": {"frame": T((0.3, 0.32, 0.36), True, 0.5), "roof": T((0.25, 0.45, 0.75), True, 0.6),
                 "bench": TX("madeira", (0.6, 0.38, 0.2)), "panel": T((1.0, 0.92, 0.65), False, 0.5, 1.4),
                 "glass": GL((0.8, 0.95, 1.0), 0.2)},
    "orelhao": {"shell": T((1.0, 0.55, 0.12), True, 0.6), "pole": T((0.5, 0.5, 0.52), True, 0.5),
                "phone": T((0.2, 0.22, 0.26), True, 0.5)},
    "lifeguard_tower": {"wood": TX("madeira", (0.62, 0.45, 0.28)), "cabin": T((0.95, 0.3, 0.2), True, 0.7),
                        "roof": T((0.98, 0.95, 0.88), True, 0.7), "pole": T((0.85, 0.85, 0.85), True, 0.5),
                        "flag": T((0.95, 0.85, 0.2), True, 0.7)},
    "boat": {"hull": T((0.2, 0.52, 0.78), True, 0.6), "stripe": T((0.98, 0.35, 0.22), True, 0.6),
             "wood": TX("madeira", (0.6, 0.42, 0.25))},
    "beach_umbrella": umbrella_paint((1.0, 0.45, 0.3)),
    "rock": {"rock": T((0.5, 0.47, 0.44), True, 0.9)},
    "tower_a": TOWER, "tower_b": TOWER, "tower_c": TOWER,
    "water_tank": {"tank": T((0.25, 0.5, 0.85), True, 0.6), "legs": T((0.35, 0.35, 0.38), True, 0.5)},
    "ac_unit": {"box": T((0.86, 0.86, 0.84), True, 0.6), "fan": T((0.25, 0.25, 0.28), True, 0.5)},
}

GROUPS = {
    "rua": ["house_sobrado", "house_terrea", "shop_padaria", "shop_lanchonete", "car", "power_pole", "tree", "bus_stop", "orelhao"],
    "praia": ["lifeguard_tower", "boat", "beach_umbrella", "rock"],
    "centro": ["tower_a", "tower_b", "tower_c", "water_tank", "ac_unit"],
}
WIDTH = {"house_sobrado": 7, "house_terrea": 6.5, "shop_padaria": 7.5, "shop_lanchonete": 5.5, "car": 4, "power_pole": 2.5,
         "tree": 3, "bus_stop": 3.8, "orelhao": 1.5, "lifeguard_tower": 3.5, "boat": 4.5, "beach_umbrella": 3.2, "rock": 3.5,
         "tower_a": 12, "tower_b": 16, "tower_c": 12, "water_tank": 2.5, "ac_unit": 1.5}


def build_all(only=None):
    files = common.build_models(MODELS, PAINT, OUT, BLEND_DIR, only)
    if only:
        return files
    for group, names in GROUPS.items():
        clear_scene()
        x = 0.0
        for n in names:
            x += WIDTH[n] / 2
            for o in common.built(MODELS, PAINT, n):
                o.name = "%s__%s" % (n, o.name)
                o.location = G(x, 0, 0)
            x += WIDTH[n] / 2
        tall = group == "centro"
        common.showcase_camera(x / 2, 20.0 if tall else 2.0, x * (0.9 if tall else 0.75), 8.0 if tall else 3.0)
        common.save_copy(os.path.join(BLEND_DIR, "_vitrine_%s.blend" % group))
    return files


if not globals().get("PINGUCO_NO_BUILD"):
    result = build_all(globals().get("PINGUCO_ONLY"))
