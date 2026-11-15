"""Móveis e equipamentos do bar: mesa de bar com cadeira, sinuca (com luminária),
jukebox e cervejeira. Exporta para assets/models/props/*.glb.
Rodar dentro do Blender:

    exec(open(r"C:/Pinguco/tools/blender/model_props.py", encoding="utf-8").read())

Estilo do jogo: cartum. Peças gordas e arredondadas, poucos detalhes e grandes, cores
chapadas (o Godot pinta cada peça com toon + contorno). Coordenadas escritas como no
Godot (x, y para cima, z para a frente) e G() converte. A frente olha para +z.
"""
import importlib
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

ROOT = r"C:/Pinguco"
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
import common
importlib.reload(common)
from common import (lathe, loft, join, export_glb, clear_scene, chaikin, TAU, T, GL, FL, EXT, dark, light, mix,
                    G, gtube, mesh, ring_y, gbox, gcyl, gsphere, grot)

OUT = os.path.join(ROOT, "assets", "models", "props")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "props")


def extrude_xy(name, outline, z0, z1, bevel=0.0, seg=3, split=40.0):
    """Placa: contorno 2D no plano xy do Godot, extrudado de z0 a z1."""
    bm = bmesh.new()
    vs = [bm.verts.new(G(x, y, z0)) for x, y in outline]
    face = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]:
        v.co += G(0, 0, z1 - z0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = common._finish(name, bm, split)
    if bevel > 0:
        m = o.modifiers.new("bevel", "BEVEL")
        m.width = bevel
        m.segments = seg
        m.limit_method = "ANGLE"
        o.modifiers.move(len(o.modifiers) - 1, 0)
    return o


def arch_outline(w, h, n=24):
    """Retângulo com topo em meio círculo (largura w, altura total h), base em y=0."""
    r = w / 2
    pts = [(-r, 0.0), (r, 0.0)]
    for i in range(n + 1):
        a = math.pi * i / n
        pts.append((r * math.cos(a), h - r + r * math.sin(a)))
    return pts


# =================================================================== mesa de bar

TABLE_H = 0.74


def bar_table():
    """Mesa de bar dobrável de metal: tampo quadrado com a borda virada para baixo,
    pernas de tubo com pezinho de borracha e travessa dos lados."""
    s = 0.36
    top = loft("top", [(TABLE_H - 0.07, s - 0.02, s - 0.02, 0.06), (TABLE_H - 0.02, s, s, 0.07),
                       (TABLE_H, s, s, 0.07), (TABLE_H + 0.012, s - 0.012, s - 0.012, 0.06)], n=6)
    # o loft é feito em z do Blender = y do Godot (tampo deitado, simétrico): ok
    frame = []
    inset = s - 0.06
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.append(gtube("leg", [(sx * inset, TABLE_H - 0.05, sz * inset), (sx * (inset + 0.02), 0.35, sz * (inset + 0.025)),
                                       (sx * (inset + 0.04), 0.02, sz * (inset + 0.05))], 0.017, seg=8, res=6))
        # travessa do lado (onde a mesa dobra)
        frame.append(gtube("bar", [(sx * (inset + 0.025), 0.2, -(inset + 0.035)), (sx * (inset + 0.025), 0.2, inset + 0.035)],
                           0.013, seg=8, res=2))
    # aro de reforço embaixo do tampo
    ring = [(-inset, TABLE_H - 0.06, -inset), (inset, TABLE_H - 0.06, -inset), (inset, TABLE_H - 0.06, inset),
            (-inset, TABLE_H - 0.06, inset), (-inset, TABLE_H - 0.06, -inset)]
    for q0, q1 in zip(ring, ring[1:]):
        frame.append(gtube("ring", [q0, q1], 0.012, seg=6, res=2))
    feet = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            feet.append(gsphere("f", 0.026, (sx * (inset + 0.04), 0.016, sz * (inset + 0.05)), (1, 0.6, 1), seg=10))
    return [top, join("frame", frame), join("feet", feet)]


def bar_chair():
    """Cadeira de bar de metal (par da mesa): assento quadrado, encosto de duas ripas
    largas. Encosto em +z (o Godot gira para a cadeira olhar a mesa)."""
    seat = loft("seat", [(0.43, 0.2, 0.19, 0.05), (0.46, 0.21, 0.2, 0.06), (0.47, 0.2, 0.19, 0.05)], n=5)
    seat.location = G(0, 0, -0.01)
    slats = []
    for y, hh in ((0.63, 0.1), (0.8, 0.12)):
        sl = gbox("slat", (0.42, hh, 0.03), (0, y, 0.2), bevel=0.012)
        grot(sl, x=-8)
        slats.append(sl)
    frame = []
    for sx in (-1, 1):
        x = sx * 0.18
        # perna de trás que sobe e vira o encosto
        frame.append(gtube("back", [(x, 0.02, 0.24), (x, 0.44, 0.19), (x, 0.7, 0.215), (x, 0.88, 0.235)], 0.016, seg=8, res=6))
        frame.append(gtube("front", [(x, 0.02, -0.21), (x, 0.44, -0.17)], 0.016, seg=8, res=2))
    frame.append(gtube("x", [(-0.18, 0.12, -0.2), (0.18, 0.12, -0.2)], 0.012, seg=6, res=2))
    frame.append(gtube("x", [(-0.18, 0.12, 0.225), (0.18, 0.12, 0.225)], 0.012, seg=6, res=2))
    feet = [gsphere("f", 0.022, (sx * 0.18, 0.012, z), (1, 0.6, 1), seg=8) for sx in (-1, 1) for z in (-0.21, 0.24)]
    return [seat, join("slat", slats), join("frame", frame), join("feet", feet)]


# =================================================================== sinuca

POOL_L = 2.1      # comprimento total (x)
POOL_W = 1.2      # largura total (z)
POOL_H = 0.8      # altura do pano
BALL_R = 0.03
BALLS = [  # cor de cada bola do triângulo (1-2-3-4) + branca
    "yellow", "blue", "red", "purple", "black", "orange", "green", "maroon", "yellow", "blue",
]


def pool_table():
    a, b = POOL_L / 2, POOL_W / 2
    rail = 0.13
    ia, ib = a - rail, b - rail
    # caixa de madeira (saia) com cantos redondos
    body = loft("wood", [(POOL_H - 0.2, a - 0.04, b - 0.04, 0.08), (POOL_H - 0.16, a, b, 0.1),
                         (POOL_H + 0.06, a, b, 0.1), (POOL_H + 0.075, a - 0.012, b - 0.012, 0.09)], n=6)
    # pernas torneadas, gordinhas
    legs = []
    prof = [(0, 0), (0.09, 0), (0.1, 0.04), (0.07, 0.1), (0.06, 0.25), (0.085, 0.38), (0.06, 0.5), (0.075, POOL_H - 0.18),
            (0, POOL_H - 0.18)]
    for sx in (-1, 1):
        for sz in (-1, 1):
            lg = lathe("leg", prof, seg=16, smooth_it=2)
            lg.location = G(sx * (a - 0.16), 0, sz * (b - 0.14))
            legs.append(lg)
    # pano: mesa + tabelas (perfil triangular de borracha encostado na madeira)
    bed = gbox("bed", (2 * ia + 0.02, 0.04, 2 * ib + 0.02), (0, POOL_H + 0.06, 0))
    cushions = []
    for (p0, p1, n) in (((-ia, -ib), (ia, -ib), (0, 1)), ((-ia, ib), (ia, ib), (0, -1)),
                        ((-ia, -ib), (-ia, ib), (1, 0)), ((ia, -ib), (ia, ib), (-1, 0))):
        ln = math.dist(p0, p1)
        c = mesh("cush", [(0, 0, 0), (0, 0.045, 0), (0.035, 0.03, 0), (0, 0, 1), (0, 0.045, 1), (0.035, 0.03, 1)],
                 [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (0, 2, 5, 3)], split=40.0, recalc=True)
        # eixo local: x = para dentro (normal), z = ao longo
        mx = Vector((n[0], 0, n[1]))
        along = Vector((p1[0] - p0[0], 0, p1[1] - p0[1])).normalized()
        for v in c.data.vertices:
            gx, gy, gz = v.co.x, v.co.z, -v.co.y  # de volta para Godot
            pos = Vector((p0[0], POOL_H + 0.08, p0[1])) + mx * gx + Vector((0, gy, 0)) + along * (gz * ln)
            v.co = G(*pos)
        cushions.append(c)
    cloth = join("cloth", [bed] + cushions)
    # bolsos: 4 cantos + 2 no meio do comprido
    pockets = []
    for px, pz in [(-ia, -ib), (ia, -ib), (-ia, ib), (ia, ib), (0, -ib - 0.01), (0, ib + 0.01)]:
        pk = gcyl("pk", 0.06, 0.09, (px, POOL_H, pz), seg=16, bevel=0.3)
        pockets.append(pk)
        ring = ring_y("rim", 0.055, 0.075, POOL_H + 0.08, 0.03, 16)
        ring.location = G(px, 0, pz)
        pockets.append(ring)
    # losangos de madrepérola no tampo das tabelas
    diamonds = []
    for i in (1, 2, 3, 5, 6, 7):
        x = -a + 0.065 + (2 * a - 0.13) * i / 8
        for sz in (-1, 1):
            d = gsphere("d", 0.016, (x, POOL_H + 0.077, sz * (b - 0.065)), (1, 0.25, 0.6), seg=8)
            diamonds.append(d)
    for i in (1, 3):
        z = -b + 0.065 + (2 * b - 0.13) * i / 4
        for sx in (-1, 1):
            diamonds.append(gsphere("d", 0.016, (sx * (a - 0.065), POOL_H + 0.077, z), (0.6, 0.25, 1), seg=8))
    out = [body, join("legs", legs), cloth, join("pocket", pockets), join("diamond", diamonds)]
    # bolas: triângulo armado do lado direito, branca do lado esquerdo
    by = POOL_H + 0.08 + BALL_R
    groups = {}
    k = 0
    for row in range(4):
        for j in range(row + 1):
            x = 0.42 + row * BALL_R * 1.75
            z = (j - row / 2) * BALL_R * 2.05
            groups.setdefault(BALLS[k], []).append(gsphere("b", BALL_R, (x, by, z), seg=14))
            k += 1
    groups["white"] = [gsphere("b", BALL_R, (-0.5, by, 0.05), seg=14)]
    for col, objs in groups.items():
        out.append(join("ball_" + col, objs))
    # taco deitado no pano e o giz azul na tabela
    cue = gtube("cue", [(-0.62, by + 0.005, 0.3), (0.55, by + 0.02, -0.22)], 0.012, seg=10, res=2)
    butt = gtube("cue_butt", [(-0.95, by + 0.002, 0.45), (-0.62, by + 0.005, 0.3)], 0.017, seg=10, res=2)
    out += [cue, butt, gbox("chalk", (0.035, 0.03, 0.035), (a - 0.06, POOL_H + 0.093, -b + 0.2), bevel=0.006)]
    return out


def pool_lamp():
    """Luminária comprida de sinuca: cúpula de lata com três lâmpadas e correntinha.
    Origem no teto (y=0); pendura para baixo até y=-1.2."""
    y0 = -1.2
    shade = loft("shade", [(0, 0.5, 0.15, 0.06), (0.04, 0.52, 0.17, 0.07), (0.18, 0.44, 0.1, 0.05), (0.2, 0.42, 0.09, 0.05)],
                 n=5, cap_bottom=False)
    shade.location = G(0, y0, 0)
    inner = loft("inner", [(0.005, 0.505, 0.155, 0.06), (0.17, 0.43, 0.09, 0.05)], n=5, cap_bottom=False, cap_top=True)
    inner.location = G(0, y0, 0)
    bulbs = [gsphere("bulb", 0.045, (x, y0 + 0.02, 0), seg=12) for x in (-0.3, 0.0, 0.3)]
    chain = []
    for x in (-0.3, 0.3):
        for i in range(12):
            r = ring_y("c", 0.008, 0.016, 0, 0.012, 8)
            r.location = G(x, y0 + 0.21 + i * 0.083, 0)
            r.rotation_euler = (math.radians(90), 0, math.radians(90 * (i % 2)))
            chain.append(r)
    return [shade, inner, join("bulb", bulbs), join("chain", chain)]


# =================================================================== jukebox

def jukebox():
    """Jukebox de arco: gabinete de madeira com topo redondo, arco e colunas de luz,
    janela dos discos, grade do alto-falante e botoeira. Frente em +z."""
    w, h, d = 0.86, 1.52, 0.55
    body = extrude_xy("body", arch_outline(w, h), -d / 2, d / 2 - 0.06, bevel=0.04)
    # moldura cromada da frente acompanhando o arco + pilastras
    outer = arch_outline(w + 0.02, h + 0.01)
    rim = gtube("rim", [(x, y + 0.0, d / 2 - 0.05) for x, y in outer[2:]], 0.03, seg=10, res=2)
    chrome = [rim]
    for sx in (-1, 1):
        chrome.append(gtube("p", [(sx * 0.42, 0.04, d / 2 - 0.05), (sx * 0.42, h - w / 2, d / 2 - 0.05)], 0.03, seg=10, res=2))
    # tubos de luz: arco interno e duas colunas
    glow = []
    inner = arch_outline(w - 0.2, h - 0.12, 20)
    glow.append(gtube("arc", [(x, y, d / 2 - 0.04) for x, y in inner[2:]], 0.035, seg=10, res=2))
    glow2 = []
    for sx in (-1, 1):
        glow2.append(gtube("col", [(sx * 0.31, 0.12, d / 2 - 0.035), (sx * 0.31, h - w / 2 - 0.02, d / 2 - 0.035)], 0.04, seg=12, res=2))
    # janela dos discos (meia-lua)
    win_o = arch_outline(0.48, 0.38, 16)
    win = extrude_xy("glass", [(x, y + 0.92) for x, y in win_o], d / 2 - 0.06, d / 2 - 0.05)
    records = []
    for i in range(5):
        rc = gcyl("rec", 0.1, 0.008, (0, 0, 0), seg=24, bevel=0.0)
        grot(rc, x=90)
        rc.location = G(-0.16 + i * 0.08, 1.08 + 0.02 * math.sin(i), d / 2 - 0.16 + i * 0.012)
        records.append(rc)
    labels = []
    for i in range(5):
        lb = gcyl("lab", 0.035, 0.012, (0, 0, 0), seg=16, bevel=0.0)
        grot(lb, x=90)
        lb.location = G(-0.16 + i * 0.08, 1.08 + 0.02 * math.sin(i), d / 2 - 0.157 + i * 0.012)
        labels.append(lb)
    # painel da seleção com botões
    panel = gbox("panel", (0.5, 0.18, 0.05), (0, 0.78, d / 2 - 0.05), bevel=0.02)
    grot(panel, x=-12)
    buttons = []
    for i in range(8):
        bt = gbox("bt", (0.045, 0.035, 0.03), (-0.19 + i * 0.054, 0.75, d / 2 - 0.02), bevel=0.01)
        grot(bt, x=-12)
        buttons.append(bt)
    # grade do alto-falante com barras cromadas
    grille = gbox("grille", (0.5, 0.34, 0.03), (0, 0.38, d / 2 - 0.055), bevel=0.03)
    for i in range(5):
        chrome.append(gtube("g", [(-0.24, 0.24 + i * 0.07, d / 2 - 0.03), (0.24, 0.24 + i * 0.07, d / 2 - 0.03)], 0.01, seg=6, res=2))
    base = gbox("base", (w + 0.04, 0.06, d + 0.02), (0, 0.03, -0.02), bevel=0.02)
    chrome.append(base)
    return [body, join("chrome", chrome), join("glow", glow), join("glow2", glow2), win, join("record", records),
            join("label", labels), panel, join("button", buttons), grille]


# =================================================================== cervejeira

FR_W, FR_H, FR_D = 1.1, 2.0, 0.7
FR_SHELVES = (0.6, 1.02, 1.44)


def cervejeira():
    """Cervejeira de porta de vidro, do mesmo tamanho da geladeira do jogo (os lugares das
    bebidas ficam nas prateleiras de 0.6/1.02/1.44). A boca da frente fica livre: o vidro
    é uma peça à parte, sem colisão no Godot."""
    w, h, d = FR_W, FR_H, FR_D
    a, b = w / 2, d / 2
    t = 0.07
    shell = [
        gbox("l", (t, h, d), (-a + t / 2, h / 2, 0), bevel=0.03),
        gbox("r", (t, h, d), (a - t / 2, h / 2, 0), bevel=0.03),
        gbox("top", (w, 0.1, d), (0, h - 0.05, 0), bevel=0.03),
        gbox("bot", (w, 0.3, d), (0, 0.15, 0), bevel=0.03),
        gbox("back", (w, h, 0.05), (0, h / 2, -b + 0.025), bevel=0.02),
    ]
    body = join("body", shell)
    # forro de dentro (claro, sem contorno no Godot)
    inner = join("inner", [
        gbox("ib", (w - 2 * t, h - 0.4, 0.01), (0, 0.3 + (h - 0.4) / 2, -b + 0.055)),
        gbox("il", (0.01, h - 0.4, d - 0.08), (-a + t + 0.005, 0.3 + (h - 0.4) / 2, 0)),
        gbox("ir", (0.01, h - 0.4, d - 0.08), (a - t - 0.005, 0.3 + (h - 0.4) / 2, 0)),
        gbox("it", (w - 2 * t, 0.01, d - 0.08), (0, h - 0.105, 0)),
    ])
    # prateleiras aramadas, de arame grosso (cartum): moldura de barras e varetas de ponta a ponta
    shelf = []
    sw = w - 2 * t - 0.01
    zf, zb = b - 0.06, -b + 0.07
    for y in FR_SHELVES:
        yy = y - 0.012
        shelf.append(gbox("sf", (sw, 0.024, 0.024), (0, yy, zf), bevel=0.006))
        shelf.append(gbox("sb", (sw, 0.024, 0.024), (0, yy, zb), bevel=0.006))
        for sx in (-1, 1):
            shelf.append(gbox("ss", (0.024, 0.024, zf - zb), (sx * (sw / 2 - 0.012), yy, (zf + zb) / 2), bevel=0.006))
        for i in range(1, 12):
            x = -sw / 2 + sw * i / 12
            shelf.append(gbox("sr", (0.014, 0.014, zf - zb), (x, yy, (zf + zb) / 2)))
    # moldura cromada da porta + puxador grandão
    fo = 0.035
    frame = [
        gbox("ft", (w - 0.06, fo, 0.04), (0, h - 0.12, b + 0.01), bevel=0.012),
        gbox("fb", (w - 0.06, fo, 0.04), (0, 0.32, b + 0.01), bevel=0.012),
        gbox("fl", (fo, h - 0.44, 0.04), (-a + 0.05, h / 2 + 0.1, b + 0.01), bevel=0.012),
        gbox("fr", (fo, h - 0.44, 0.04), (a - 0.05, h / 2 + 0.1, b + 0.01), bevel=0.012),
    ]
    frame.append(gtube("hd", [(a - 0.1, 0.8, b + 0.03), (a - 0.1, 0.84, b + 0.08), (a - 0.1, 1.36, b + 0.08), (a - 0.1, 1.4, b + 0.03)],
                       0.018, seg=8, res=4))
    glass = gbox("glass", (w - 0.1, h - 0.44, 0.012), (0, h / 2 + 0.1, b + 0.01))
    # caixa de luz no topo (o Godot escreve GELADA na frente, em z 0.335)
    header = loft("header", [(h, a, b - 0.02, 0.05), (h + 0.02, a + 0.01, b - 0.01, 0.06), (h + 0.3, a + 0.01, b - 0.01, 0.06),
                             (h + 0.32, a, b - 0.02, 0.05)], n=5)
    header.location = G(0, 0, -0.01)
    led = join("led", [gbox("lt", (w - 2 * t - 0.04, 0.025, 0.03), (0, h - 0.13, b - 0.08)),
                       gbox("ll", (0.02, h - 0.5, 0.025), (-a + t + 0.02, h / 2 + 0.05, b - 0.06)),
                       gbox("lr", (0.02, h - 0.5, 0.025), (a - t - 0.02, h / 2 + 0.05, b - 0.06))])
    # grade de ventilação e pezinhos
    vent = [gbox("v", (0.8, 0.025, 0.02), (0, 0.08 + i * 0.05, b + 0.005), bevel=0.008) for i in range(3)]
    feet = [gcyl("ft", 0.04, 0.04, (sx * (a - 0.08), -0.03, sz * (b - 0.08)), seg=12) for sx in (-1, 1) for sz in (-1, 1)]
    return [body, inner, join("shelf", shelf), join("frame", frame), glass, header, led, join("vent", vent),
            join("feet", feet)]


# =================================================================== TVs

def tv_crt():
    """TV de tubo de boteco numa bandeja pendurada do teto (haste de 1 m acima do centro da tela): caixa gordinha, moldura da
    tela, painel com dois botões e alto-falante, antena de orelha de coelho.
    Origem no centro da tela (0,5 x 0,38 m), que olha para +z; o Godot põe a imagem."""
    body = join("body", [gbox("b", (0.76, 0.54, 0.46), (0.06, 0.0, -0.25), bevel=0.05, segments=3),
                         gbox("bk", (0.5, 0.4, 0.16), (0.06, 0.0, -0.52), bevel=0.05, segments=3)])
    bezel = [gbox("scr", (0.52, 0.4, 0.02), (0, 0, -0.012))]
    for cx, cy, sx, sy in ((0, 0.215, 0.6, 0.05), (0, -0.215, 0.6, 0.05), (-0.275, 0, 0.05, 0.48), (0.275, 0, 0.05, 0.48)):
        bezel.append(gbox("bz", (sx, sy, 0.07), (cx, cy, 0.0), bevel=0.02))
    knobs = []
    for y in (0.13, 0.02):
        k = gcyl("k", 0.04, 0.04, (0, 0, 0), seg=16)
        grot(k, x=90)
        k.location = G(0.37, y, -0.02)
        knobs.append(k)
        knobs.append(gbox("ki", (0.012, 0.05, 0.012), (0.37, y, 0.022)))
    grille = [gbox("g", (0.09, 0.016, 0.02), (0.37, -0.09 - i * 0.035, -0.012), bevel=0.005) for i in range(4)]
    ant = [gsphere("ab", 0.06, (0.06, 0.27, -0.25), (1, 0.6, 1), seg=12),
           gtube("a1", [(0.04, 0.29, -0.25), (-0.3, 0.78, -0.22)], 0.012, seg=6, res=2),
           gtube("a2", [(0.08, 0.29, -0.25), (0.42, 0.74, -0.22)], 0.012, seg=6, res=2),
           gsphere("t1", 0.025, (-0.3, 0.78, -0.22), seg=8), gsphere("t2", 0.025, (0.42, 0.74, -0.22), seg=8)]
    bracket = [gbox("sh", (0.8, 0.035, 0.56), (0.06, -0.29, -0.27), bevel=0.012),
               gtube("arm", [(0.06, -0.3, -0.5), (0.06, -0.3, -0.66), (0.06, -0.12, -0.7), (0.06, 1.0, -0.7)], 0.03, seg=8, res=6),
               gbox("pl", (0.3, 0.04, 0.3), (0.06, 1.0, -0.7), bevel=0.012)]
    return [body, join("bezel", bezel), join("knob", knobs), join("grille", grille), join("antenna", ant),
            join("bracket", bracket)]


def tv_flat():
    """Telão de parede (tela de 1,5 x 0,86 m; o Godot escala para outros tamanhos): moldura
    fina, costas com o calombo dos circuitos, luzinha de ligado e braço articulado."""
    w, h = 1.5, 0.86
    frame = []
    for cx, cy, sx, sy in ((0, h / 2 + 0.018, w + 0.07, 0.036), (0, -h / 2 - 0.03, w + 0.07, 0.06),
                           (-w / 2 - 0.018, 0, 0.036, h + 0.04), (w / 2 + 0.018, 0, 0.036, h + 0.04)):
        frame.append(gbox("f", (sx, sy, 0.05), (cx, cy, 0.0), bevel=0.012))
    back = [gbox("b", (w + 0.06, h + 0.08, 0.04), (0, -0.01, -0.035), bevel=0.012),
            gbox("b2", (0.9, 0.5, 0.07), (0, -0.05, -0.08), bevel=0.03)]
    led = gbox("led", (0.03, 0.014, 0.01), (w / 2 - 0.08, -h / 2 - 0.03, 0.026))
    logo = gbox("logo", (0.16, 0.02, 0.01), (0, -h / 2 - 0.03, 0.026), bevel=0.004)
    # suporte de teto: a haste sobe por trás até 1 m acima do centro da tela
    bracket = [gtube("arm", [(0, -0.05, -0.1), (0, 0.0, -0.2), (0, 0.3, -0.2), (0, 1.0, -0.2)], 0.03, seg=8, res=6),
               gbox("pl", (0.3, 0.04, 0.3), (0, 1.0, -0.2), bevel=0.012)]
    return [join("frame", frame), join("back", back), led, logo, join("bracket", bracket)]


MODELS = {
    "bar_table": bar_table, "bar_chair": bar_chair, "pool_table": pool_table, "pool_lamp": pool_lamp,
    "jukebox": jukebox, "cervejeira": cervejeira, "tv_crt": tv_crt, "tv_flat": tv_flat,
}

# ------------------------------------------------------------------- materiais
# Cores do boteco (o ponto original). Nos outros pontos a cena do Godot troca o material
# das peças que mudam de cor (a cervejeira, a madeira da jukebox...).
WOOD_DARK = (0.36, 0.19, 0.1)
RUBBER = T((0.1, 0.1, 0.1), False, 0.9)
TV_DARK = T((0.1, 0.1, 0.12), True, 0.4)
TV_METAL = T((0.25, 0.25, 0.28), True, 0.5)
FRIDGE = (0.85, 0.15, 0.15)


def table_paint(color):
    """Mesa e cadeira de metal pintado (amarela ou vermelha, de cervejaria)."""
    return {"top": T(color, True, 0.4), "seat": T(color, True, 0.4), "slat": T(color, True, 0.4),
            "frame": T(dark(color, 0.25), True, 0.4), "feet": RUBBER}


def ball(color):
    return T(color, False, 0.2)


PAINT = {
    "bar_table": table_paint((1.0, 0.82, 0.1)),
    "bar_chair": table_paint((1.0, 0.82, 0.1)),
    "pool_table": {
        "wood": T(WOOD_DARK, True, 0.5), "legs": T(dark(WOOD_DARK, 0.15), True, 0.5),
        "cloth": T((0.1, 0.5, 0.25), False, 0.95), "pocket": T((0.05, 0.04, 0.04), False, 0.9),
        "diamond": T((0.95, 0.92, 0.8), False, 0.3),
        "ball_white": ball((0.98, 0.97, 0.92)), "ball_yellow": ball((1.0, 0.8, 0.1)), "ball_blue": ball((0.1, 0.25, 0.8)),
        "ball_red": ball((0.85, 0.1, 0.1)), "ball_purple": ball((0.5, 0.15, 0.6)), "ball_orange": ball((1.0, 0.5, 0.1)),
        "ball_green": ball((0.1, 0.55, 0.25)), "ball_maroon": ball((0.5, 0.1, 0.1)), "ball_black": ball((0.05, 0.05, 0.06)),
        "cue": T((0.9, 0.75, 0.5), False, 0.5), "cue_butt": T((0.25, 0.12, 0.06), False, 0.5),
        "chalk": T((0.2, 0.45, 0.9), False, 0.8)},
    "pool_lamp": {"shade": T((0.1, 0.42, 0.25), True, 0.4), "inner": T((1.0, 0.95, 0.8), False, 0.5, 0.8),
                  "bulb": T((1.0, 0.92, 0.7), False, 0.5, 5.0), "chain": T((0.7, 0.7, 0.72), False, 0.3)},
    "jukebox": {"body": T(mix(WOOD_DARK, (0.55, 0.16, 0.12), 0.5), True, 0.5), "chrome": T((0.86, 0.87, 0.92), True, 0.2),
                "glow": T((1.0, 0.6, 0.15), False, 0.5, 3.5), "glow2": T((1.0, 0.3, 0.6), False, 0.5, 3.5),
                "glass": GL((0.85, 0.95, 1.0), 0.2), "record": T((0.05, 0.05, 0.06), False, 0.3),
                "label": T((1.0, 0.8, 0.2), False, 0.5), "panel": T((0.96, 0.92, 0.78), True, 0.5),
                "button": T((0.88, 0.16, 0.16), False, 0.4), "grille": T((0.16, 0.1, 0.08), False, 0.8)},
    "cervejeira": {"body": T(FRIDGE, True, 0.5), "header": T(light(FRIDGE, 0.08), True, 0.5),
                   "inner": T((0.85, 0.92, 1.0), False, 0.4, 0.35), "shelf": T((0.78, 0.8, 0.85), False, 0.3),
                   "frame": T((0.84, 0.85, 0.9), True, 0.25), "glass": GL((0.8, 0.95, 1.0), 0.14),
                   "led": T((0.75, 0.92, 1.0), False, 0.5, 3.0), "vent": T(dark(FRIDGE, 0.45), False, 0.6),
                   "feet": T((0.12, 0.12, 0.13), False, 0.8)},
    "tv_crt": {"body": T((0.62, 0.5, 0.38), True, 0.6), "bezel": TV_DARK, "knob": T((0.88, 0.86, 0.8), True, 0.3),
               "grille": T((0.22, 0.18, 0.14), False, 0.8), "antenna": T((0.82, 0.83, 0.88), False, 0.3),
               "bracket": TV_METAL},
    "tv_flat": {"frame": TV_DARK, "back": T((0.14, 0.14, 0.16), True, 0.6), "led": T((1.0, 0.2, 0.15), False, 0.5, 4.0),
                "logo": T((0.7, 0.7, 0.75), False, 0.3), "bracket": TV_METAL},
}


def build_all(only=None):
    files = common.build_models(MODELS, PAINT, OUT, BLEND_DIR, only)
    if only:
        return files
    # vitrine com tudo lado a lado (a luminária pendurada em cima da sinuca)
    clear_scene()
    spots = {"bar_table": (0.0, 0, 0.0), "bar_chair": (0.0, 0, -0.75), "pool_table": (2.2, 0, 0.0),
             "pool_lamp": (2.2, 2.3, 0.0), "jukebox": (4.2, 0, 0.0), "cervejeira": (5.5, 0, 0.0),
             "tv_crt": (0.0, 2.2, 0.0), "tv_flat": (4.6, 2.6, 0.0)}
    for name in MODELS:
        for o in common.built(MODELS, PAINT, name):
            o.name = "%s__%s" % (name, o.name)
            o.location = G(*spots[name])
            if name == "bar_chair":
                o.rotation_euler.z = math.radians(180)
    common.showcase_camera(2.75, 0.9, 8.0, 1.6)
    common.save_copy(os.path.join(BLEND_DIR, "_vitrine_moveis.blend"))
    return files


if not globals().get("PINGUCO_NO_BUILD"):
    result = build_all(globals().get("PINGUCO_ONLY"))
