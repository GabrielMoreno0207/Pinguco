"""Decoração e mobília solta do bar: letreiro, cartazes, calendário, relógio, cortina de
miçanga, bandeirinhas, enfeites de Halloween e de Natal, ventilador, luminárias, o que cada reforma
compra (varal de lâmpadas, neon, plantas, quadros, toalha com vela) e as peças de cada
ponto (guarda-sol, espreguiçadeira, pranchas, engradados...). Também o chão lá de fora
(rua, areia e mar, cidade). Exporta para assets/models/decor/*.glb. Rodar no Blender:

    exec(open(r"C:/Pinguco/tools/blender/model_decor.py", encoding="utf-8").read())

Coordenadas escritas como no Godot (x, y para cima, z para a frente); G() converte.
Peças de parede têm a origem no centro e olham para +z; peças de chão, na base.
Os textos (nome do bar, cartazes, "COZINHA"...) são Label3D na cena do Godot.
"""
import importlib
import json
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
from common import (lathe, loft, join, clear_scene, TAU, T, TX, GL, FL, EXT, dark, light, mix, painted, paint,
                    G, gtube, mesh, ring_y, gbox, gcyl, gsphere, grot, gcone, gtorus, grod, gflat, gcord, sag_points)

OUT = os.path.join(ROOT, "assets", "models", "decor")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "decor")
DATA = json.load(open(os.path.join(ROOT, "tools", "blender", "data", "game_data.json"), encoding="utf-8"))

WOOD = (0.55, 0.3, 0.16)
WOOD_DARK = (0.36, 0.19, 0.1)
INK = tuple(DATA["colors"]["ink"])
RED = tuple(DATA["colors"]["red"])
WHITE = (0.98, 0.98, 0.95)


def centered_cone(name, r0, r1, h, center, seg=16):
    """Como o CylinderMesh do Godot: centro em `center`."""
    return gcone(name, r0, r1, h, (center[0], center[1] - h / 2, center[2]), seg=seg)


def facing_z(obj, center):
    """Deita um disco/anel (eixo y) para ele olhar para +z, com o centro em `center`."""
    grot(obj, x=90)
    obj.location = G(*center)
    return obj


# =================================================================== paredes

def sign_board():
    """Placa do letreiro do bar (o nome e o subtítulo são Label3D na cena)."""
    board = gbox("board", (3.6, 0.9, 0.06), (0, 0, 0), bevel=0.02)
    return [painted("board", board, T((0.12, 0.08, 0.16)))]


def _poster(h):
    return [painted("paper", gbox("paper", (0.8, h, 0.02), (0, 0, 0), bevel=0.004), T((1.0, 0.95, 0.75)))]


def poster_2():
    """Cartaz de duas linhas (a cena troca a cor do papel)."""
    return _poster(0.22 + 2 * 0.16)


def poster_3():
    """Cartaz de três linhas."""
    return _poster(0.22 + 3 * 0.16)


def calendar():
    """Folhinha de mercadinho."""
    sheet = gbox("sheet", (0.42, 0.6, 0.01), (0, 0, 0), bevel=0.003)
    header = gbox("header", (0.42, 0.22, 0.012), (0, 0.19, 0))
    cells = [gbox("c", (0.045, 0.035, 0.012), (-0.15 + c * 0.06, -0.08 - r * 0.06, 0)) for r in range(3) for c in range(6)]
    nail = gsphere("nail", 0.012, (0, 0.285, 0.008), seg=8)
    return [painted("sheet", sheet, T((0.98, 0.98, 0.95))), painted("header", header, T((0.2, 0.6, 0.9), False)),
            painted("cell", cells, T((0.85, 0.85, 0.82), False)), painted("nail", nail, T((0.3, 0.3, 0.32), False))]


def wall_clock():
    """Relógio de parede (sem os ponteiros: eles giram, são clock_hand_hour/minute)."""
    face = facing_z(gcyl("face", 0.22, 0.04, (0, 0, 0), seg=32, bevel=0.2), (0, 0, -0.02))
    rim = facing_z(gtorus("rim", 0.22, 0.018, (0, 0, 0), seg=32, tube=8), (0, 0, 0.012))
    ticks = []
    for i in range(12):
        a = i * TAU / 12
        t = gbox("t", (0.02, 0.04 if i % 3 == 0 else 0.028, 0.01), (math.sin(a) * 0.17, math.cos(a) * 0.17, 0.025))
        grot(t, z=-math.degrees(a))
        ticks.append(t)
    hub = facing_z(gcyl("hub", 0.018, 0.02, (0, 0, 0), seg=10), (0, 0, 0.025))
    return [painted("face", face, T((0.98, 0.97, 0.92))), painted("rim", rim, T(WOOD_DARK, False)),
            painted("tick", ticks, T(INK, False)), painted("hub", hub, T(INK, False))]


def clock_hand_hour():
    return [painted("hand", gbox("hand", (0.022, 0.11, 0.008), (0, 0.05, 0), bevel=0.003), T(INK, False))]


def clock_hand_minute():
    return [painted("hand", gbox("hand", (0.014, 0.16, 0.008), (0, 0.075, 0), bevel=0.003), T(RED, False))]


BEADS = [(0.95, 0.3, 0.3), (1.0, 0.8, 0.2), (0.2, 0.7, 0.4), (0.3, 0.5, 0.95)]


def bead_curtain():
    """Porta falsa da "cozinha" na divisória, com cortina de miçanga. Origem no chão, no
    meio do vão; olha para +x."""
    doorway = gbox("doorway", (0.1, 2.1, 0.9), (0.02, 1.05, 0))
    frame = [gbox("f", (0.12, 0.1, 1.05), (0.04, 2.15, 0), bevel=0.01)]
    for s in (-1, 1):
        frame.append(gbox("f", (0.12, 2.2, 0.08), (0.04, 1.1, s * 0.49), bevel=0.01))
    groups = [[] for _ in BEADS]
    strings = []
    for i in range(7):
        z = -0.36 + i * 0.12
        strings.append(grod("s", (0.09, 2.08, z), (0.09, 0.2, z), 0.003, seg=4))
        for k in range(12):
            groups[(i + k) % 4].append(gsphere("b", 0.018, (0.09, 2.0 - k * 0.16, z), seg=8))
    out = [painted("doorway", doorway, T((0.3, 0.12, 0.08), False)), painted("frame", frame, T(WOOD_DARK)),
           painted("string", strings, T((0.85, 0.82, 0.75), False))]
    for i, objs in enumerate(groups):
        out.append(painted("bead_%d" % i, objs, T(BEADS[i], False)))
    return out


def pennant():
    """Flâmula do time (o texto é Label3D na cena)."""
    back = gflat("back", [(-1, -0.45), (1, 0), (-1, 0.45)], 0.45)
    front = gflat("front", [(-0.9, -0.36), (0.8, 0), (-0.9, 0.36)], 0.45, (0, 0, 0.004))
    return [painted("back", back, FL((0.1, 0.1, 0.1))), painted("front", front, FL((1, 1, 1)))]


def picture_frame():
    """Quadrinho de paisagem (a cena troca a cor do céu)."""
    frame = gbox("frame", (0.5, 0.4, 0.03), (0, 0, 0), bevel=0.01)
    sky = gbox("sky", (0.42, 0.18, 0.01), (0, 0.07, 0.016))
    ground = gbox("ground", (0.42, 0.14, 0.01), (0, -0.09, 0.016))
    sun = gsphere("sun", 0.04, (0.1, 0.1, 0.02), (1, 1, 0.2), seg=12)
    return [painted("frame", frame, T((0.8, 0.62, 0.25))), painted("sky", sky, T((0.45, 0.7, 0.95), False)),
            painted("ground", ground, T((0.3, 0.6, 0.3), False)), painted("sun", sun, T((1.0, 0.9, 0.4), False))]


def neon_board():
    """Fundo escuro do letreiro de neon "ABERTO" (o texto aceso é Label3D na cena)."""
    board = gbox("board", (1.2, 0.42, 0.03), (0, 0, 0), bevel=0.01)
    return [painted("board", board, T((0.06, 0.05, 0.08)))]


def life_ring():
    """Boia salva-vidas (beach club)."""
    ring = facing_z(gtorus("ring", 0.2, 0.06, (0, 0, 0), seg=28, tube=10), (0, 0, 0))
    bands = []
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        b = gbox("b", (0.06, 0.13, 0.13), (math.cos(a) * 0.2, math.sin(a) * 0.2, 0), bevel=0.01)
        grot(b, z=math.degrees(a))
        bands.append(b)
    return [painted("ring", ring, T((1.0, 0.35, 0.25))), painted("band", bands, T((0.98, 0.98, 0.95), False))]


# =================================================================== penduricalhos do teto

def _bunting(colors, seed):
    """Fileira de bandeirinhas num barbante com barriga. Origem no meio do vão, na altura
    das pontas; vai de x = -5.8 a 5.8 e avança 0.3 em z (como no jogo)."""
    rng = random.Random(seed)
    a, b = (-5.8, 0.0, -0.15), (5.8, 0.0, 0.15)
    count = 26
    yaw = math.atan2(b[0] - a[0], b[2] - a[2]) + math.pi / 2
    groups = [([], []) for _ in colors]
    tri = [(-0.11, 0.022), (0.11, 0.022), (0.0, -0.132)]
    for i in range(count):
        t = (i + 0.5) / count
        p = (a[0] + (b[0] - a[0]) * t, -math.sin(t * math.pi) * 0.35, a[2] + (b[2] - a[2]) * t)
        roll = rng.uniform(-0.12, 0.12)
        verts, faces = groups[i % len(colors)]
        base = len(verts)
        for x, y in tri:
            rx = x * math.cos(roll) - y * math.sin(roll)
            ry = x * math.sin(roll) + y * math.cos(roll)
            verts.append((p[0] + rx * math.cos(yaw), p[1] + ry, p[2] - rx * math.sin(yaw)))
        faces.append((base, base + 1, base + 2))
    out = [painted("cord", gcord("cord", a, b, 0.35), T((0.9, 0.9, 0.85), False))]
    for i, (verts, faces) in enumerate(groups):
        out.append(painted("flag_%d" % i, mesh("flag_%d" % i, verts, faces, split=None), FL(colors[i])))
    return out


def bunting_halloween():
    """Bandeirinhas do boteco (laranja, preto e roxo)."""
    return _bunting([(1.0, 0.5, 0.08), (0.08, 0.06, 0.1), (0.5, 0.2, 0.65)], 31)


def bunting_praia():
    """Bandeirinhas do beach club."""
    return _bunting([(0.15, 0.6, 0.7), (1.0, 0.98, 0.9), (1.0, 0.8, 0.2), (1.0, 0.45, 0.3)], 7)


BAT = [(0, -0.15), (0.1, -0.35), (0.15, -0.1), (0.5, -0.3), (1.0, -0.15), (0.85, 0.0), (0.7, 0.1), (0.55, 0.0),
       (0.4, 0.15), (0.25, 0.05), (0.12, 0.3), (0, 0.2), (-0.12, 0.3), (-0.25, 0.05), (-0.4, 0.15), (-0.55, 0.0),
       (-0.7, 0.1), (-0.85, 0.0), (-1.0, -0.15), (-0.5, -0.3), (-0.15, -0.1), (-0.1, -0.35)]


def bat():
    """Morceguinho de papel pendurado (Halloween). Origem no meio do corpo."""
    body = gflat("body", BAT, 0.2)
    eyes = [gsphere("e", 0.008, (s * 0.018, 0.035, 0.006), seg=6) for s in (-1, 1)]
    return [painted("body", body, FL((0.07, 0.05, 0.09))), painted("eye", eyes, FL((1.0, 0.8, 0.2)))]


def jack_o_lantern():
    """Abóbora de Halloween com o rosto aceso virado para -z (o lado do jogador). Origem
    no chão; raio 0.13 (a cena escala para as outras)."""
    r = 0.13
    cy = r * 0.8
    lobes = []
    for i in range(6):
        a = i * TAU / 6
        lobes.append(gsphere("l", r * 0.62, (math.cos(a) * r * 0.42, cy, math.sin(a) * r * 0.42), (1, 1.25, 1), seg=14))
    core = gsphere("core", r * 0.75, (0, cy, 0), (1, 1.05, 1), seg=14)
    stem = gtube("stem", [(0, cy + r * 0.7, 0), (0.005, cy + r * 0.95, 0), (0.02, cy + r * 1.08, 0)], r * 0.08, seg=6, res=4)
    front = -r * 1.06
    tri = [(-1, 0.6), (1, 0.6), (0, -0.8)]
    shapes = [(tri, (-r * 0.32, r * 0.22)), (tri, (r * 0.32, r * 0.22)), ([(-1, 0.6), (1, 0.6), (0, -0.6)], (0, 0.0)),
              ([(-3, -0.3), (-2, 0.2), (-1, -0.2), (0, 0.3), (1, -0.2), (2, 0.2), (3, -0.3), (2, 0.9), (0, 1.2), (-2, 0.9)],
               (0, -r * 0.3))]
    face = [gflat("f", pts, r * 0.16, (c[0], cy + c[1], front)) for pts, c in shapes]
    return [painted("lobe", lobes, T((1.0, 0.5, 0.1))), painted("core", core, T((0.95, 0.45, 0.08), False)),
            painted("stem", stem, T((0.3, 0.4, 0.15), False)), painted("face", face, FL((1.0, 0.85, 0.25)))]


# ------------------------------------------------------------------- Natal

XMAS = [(0.85, 0.12, 0.12), (0.1, 0.5, 0.22), (1.0, 0.98, 0.92), (1.0, 0.78, 0.2)]
PINE = [(0.1, 0.42, 0.2), (0.14, 0.5, 0.24), (0.08, 0.36, 0.17)]


def bunting_natal():
    """Bandeirinhas de Natal (vermelho, verde, branco e dourado)."""
    return _bunting(XMAS, 25)


def _star(r, center, depth=0.012):
    pts = []
    for i in range(10):
        a = math.pi / 2 + i * TAU / 10
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((math.cos(a) * rr, math.sin(a) * rr))
    return gflat("star", pts, 1.0, center)


def christmas_tree():
    """Pinheirinho de Natal num vaso, com bolas, festão e estrela. Origem no chão; 1.5 m."""
    pot = gcyl("pot", 0.2, 0.28, (0, 0, 0), seg=20)
    trunk = gcyl("trunk", 0.05, 0.2, (0, 0.26, 0), seg=10)
    tiers = []
    rng = random.Random(12)
    balls = [[] for _ in XMAS]
    garland = []
    layers = [(0.42, 0.42, 0.55), (0.33, 0.72, 0.48), (0.24, 0.98, 0.42), (0.15, 1.2, 0.33)]
    for li, (r, y, h) in enumerate(layers):
        tiers.append(gcone("t", r, 0.0, h, (0, y, 0), seg=18))
        # bolas na barra de cada camada
        n = 5 + 2 * (3 - li)
        for k in range(n):
            a = k * TAU / n + li * 0.6
            rr = r * 0.88
            balls[(k + li) % len(XMAS)].append(gsphere("b", 0.032 - li * 0.003, (math.cos(a) * rr, y + 0.04, math.sin(a) * rr), seg=10))
    # festão em espiral
    pts = []
    for i in range(60):
        t = i / 59
        y = 0.5 + t * 0.85
        r = 0.42 * (1 - t) + 0.08
        a = t * TAU * 2.6
        pts.append((math.cos(a) * r, y, math.sin(a) * r))
    garland.append(gtube("g", pts, 0.012, seg=6, res=2))
    star = _star(0.09, (0, 1.6, -0.0))
    out = [painted("pot", pot, T((0.7, 0.15, 0.12))), painted("trunk", trunk, T(WOOD_DARK, False)),
           painted("pine", tiers, T(PINE[0])), painted("garland", garland, T((1.0, 0.82, 0.25), False, 0.4, 0.6)),
           painted("star", star, FL((1.0, 0.85, 0.2)))]
    for i, objs in enumerate(balls):
        out.append(painted("ball_%d" % i, objs, T(XMAS[i], False, 0.3, 0.15)))
    return out


def christmas_lights():
    """Pisca-pisca atravessando o salão (como string_lights, com lâmpadas coloridas e
    menores). As cores ficam em bulb_0..3, para o jogo piscar cada grupo."""
    a, b = (-5.8, 0.0, 0.3), (5.8, 0.0, -0.3)
    cols = [(1.0, 0.2, 0.2), (0.2, 1.0, 0.35), (0.3, 0.5, 1.0), (1.0, 0.85, 0.25)]
    groups = [[] for _ in cols]
    for i in range(40):
        t = (i + 0.5) / 40.0
        p = (a[0] + (b[0] - a[0]) * t, -math.sin(t * math.pi) * 0.28 - 0.03, a[2] + (b[2] - a[2]) * t)
        groups[i % len(cols)].append(gsphere("b", 0.022, p, (1, 1.4, 1), seg=8))
    out = [painted("cord", [gcord("cord", a, b, 0.28)], T((0.1, 0.3, 0.12), False))]
    for i, objs in enumerate(groups):
        out.append(painted("bulb_%d" % i, objs, T(cols[i], False, 0.5, 4.0)))
    return out


def wreath():
    """Guirlanda de porta/parede, olhando para +z. Origem no centro; raio 0.22."""
    leaves = []
    rng = random.Random(4)
    for i in range(22):
        a = i * TAU / 22
        p = (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.0)
        leaves.append(gsphere("l", 0.065, p, (1.1, 0.8, 0.6), seg=8))
    berries = [gsphere("b", 0.018, (math.cos(a) * 0.17 + rng.uniform(-0.03, 0.03), math.sin(a) * 0.17, 0.05), seg=6)
               for a in [k * TAU / 7 + 0.3 for k in range(7)]]
    bow = [gsphere("bw", 0.05, (s * 0.05, -0.19, 0.05), (1.3, 0.7, 0.4), seg=8) for s in (-1, 1)]
    bow.append(gsphere("k", 0.025, (0, -0.19, 0.06), seg=8))
    tails = [grod("t", (s * 0.01, -0.2, 0.05), (s * 0.05, -0.32, 0.05), 0.014, seg=4) for s in (-1, 1)]
    return [painted("leaves", leaves, T(PINE[1])), painted("berry", berries, T((0.85, 0.1, 0.1), False, 0.3)),
            painted("bow", bow + tails, T((0.85, 0.12, 0.12)))]


def gift_box():
    """Pacote de presente com fita e laço. Origem na base; 0.3 m de lado (a cena escala e
    troca a cor pelo nó)."""
    box = gbox("box", (0.3, 0.24, 0.3), (0, 0.12, 0), bevel=0.01)
    ribbon = [gbox("r1", (0.06, 0.245, 0.305), (0, 0.12, 0)), gbox("r2", (0.305, 0.245, 0.06), (0, 0.12, 0))]
    bow = [gsphere("bw", 0.055, (s * 0.05, 0.26, 0), (1.2, 0.6, 0.5), seg=8) for s in (-1, 1)]
    return [painted("box", box, T((0.85, 0.12, 0.12))), painted("ribbon", ribbon + bow, T((1.0, 0.82, 0.25), True, 0.4))]


def santa_hat():
    """Gorro de Papai Noel (para o balcão ou a cabeça do pinguim). Origem na base; aro 0.1."""
    cone = gtube("c", [(0, 0.03, 0), (0.0, 0.1, 0.0), (-0.02, 0.17, 0.02), (-0.08, 0.2, 0.06), (-0.13, 0.16, 0.08)],
                 0.06, seg=12, res=6)
    brim = gtorus("brim", 0.085, 0.03, (0, 0.02, 0), seg=20, tube=8)
    pom = gsphere("pom", 0.035, (-0.14, 0.14, 0.085), seg=10)
    return [painted("hat", cone, T((0.85, 0.12, 0.12))), painted("fur", [brim, pom], T(WHITE))]


def cobweb():
    """Teia de canto: os fios saem da origem (o canto) entre +x e -y. A cena gira para os
    outros cantos."""
    strands = 5
    dirs = []
    rods = []
    for i in range(strands):
        a = i / (strands - 1) * math.pi / 2
        d = Vector((math.cos(a), -math.sin(a), 0.0))
        dirs.append(d)
        rods.append(grod("s", (0, 0, 0), tuple(d * 0.6), 0.003, seg=4))
    for rr in (0.18, 0.33, 0.48):
        for i in range(strands - 1):
            # anel levemente caído para o canto, como teia de verdade
            mid = (dirs[i] + dirs[i + 1]).normalized() * rr * 0.9
            rods.append(grod("s", tuple(dirs[i] * rr), tuple(mid), 0.003, seg=4))
            rods.append(grod("s", tuple(mid), tuple(dirs[i + 1] * rr), 0.003, seg=4))
    return [painted("web", rods, T((0.92, 0.92, 0.95), False))]


def fan_body():
    """Ventilador de teto: haste e motor (origem no teto; as pás giram, são fan_blades)."""
    rod = gcone("rod", 0.02, 0.02, 0.4, (0, -0.4, 0), seg=8)
    cup = gcone("cup", 0.05, 0.03, 0.05, (0, -0.05, 0), seg=12)
    hub = lathe("hub", [(0, -0.52), (0.07, -0.52), (0.12, -0.49), (0.125, -0.42), (0.09, -0.385), (0, -0.385)], seg=20, smooth_it=1)
    return [painted("rod", [rod, cup], T((0.3, 0.3, 0.3), False)), painted("hub", hub, T((0.85, 0.85, 0.8)))]


def fan_blades():
    """As quatro pás do ventilador (origem no eixo; o nó gira em y)."""
    blades, arms = [], []
    for i in range(4):
        a = i * TAU / 4
        b = gbox("b", (0.7, 0.015, 0.15), (0, 0, 0), bevel=0.006)
        b.location = G(math.cos(a) * 0.45, 0, -math.sin(a) * 0.45)
        b.rotation_euler = (0.15, 0, a)  # pá inclinada, depois girada em volta do eixo
        blades.append(b)
        arms.append(grod("a", (0, 0, 0), (math.cos(a) * 0.14, 0, -math.sin(a) * 0.14), 0.012, seg=6))
    return [painted("blade", blades, T(WOOD)), painted("arm", arms, T((0.3, 0.3, 0.3), False))]


def pendant_lamp():
    """Pendente de cobre sobre as mesas do rooftop (origem no meio da cúpula)."""
    shade = lathe("shade", [(0.03, 0.1), (0.05, 0.09), (0.11, 0.0), (0.16, -0.085), (0.163, -0.092), (0.155, -0.085),
                            (0.1, 0.0), (0.04, 0.08)], seg=20, smooth_it=1)
    bulb = gsphere("bulb", 0.045, (0, -0.08, 0), seg=12)
    return [painted("shade", shade, T((0.88, 0.52, 0.26))), painted("bulb", bulb, T((1.0, 0.85, 0.6), False, 0.5, 5.0))]


def party_spot():
    """Canhão de luz da balada, preso na viga (rooftop). A lente é "@balada": muda de cor
    no drop do DJ."""
    can = lathe("can", [(0, 0.1), (0.055, 0.1), (0.062, 0.09), (0.09, -0.09), (0.09, -0.1), (0, -0.1)], seg=16, smooth_it=1)
    yoke = gtube("yoke", [(-0.1, -0.02, 0), (-0.1, 0.13, 0), (0.1, 0.13, 0), (0.1, -0.02, 0)], 0.01, seg=6, res=3)
    lens = gcone("lens", 0.085, 0.085, 0.02, (0, -0.12, 0), seg=16)
    return [painted("can", can, T((0.12, 0.12, 0.14))), painted("yoke", yoke, T((0.12, 0.12, 0.14), False)),
            painted("lens", lens, T((1.0, 0.3, 0.7), False, 0.5, 4.0, "balada"))]


def dj_disc():
    """Disco de vinil da cabine do DJ (gira)."""
    vinyl = gcone("vinyl", 0.16, 0.16, 0.012, (0, -0.006, 0), seg=28)
    label = gcone("label", 0.055, 0.055, 0.014, (0, -0.007, 0), seg=16)
    mark = gbox("mark", (0.02, 0.016, 0.1), (0, 0, 0.09))
    return [painted("vinyl", vinyl, T((0.05, 0.05, 0.06), False)), painted("label", label, T((0.95, 0.3, 0.65), False)),
            painted("mark", mark, T((0.9, 0.9, 0.9), False))]


# =================================================================== reformas

BULB_COLORS = [(1.0, 0.8, 0.45), (1.0, 0.6, 0.4), (1.0, 0.92, 0.7)]


def string_lights():
    """Varal de lâmpadas atravessando o salão (reforma "iluminação"). Origem no meio do vão."""
    a, b = (-5.8, 0.0, 0.4), (5.8, 0.0, -0.4)
    groups = [[] for _ in BULB_COLORS]
    sockets = []
    for i in range(18):
        t = (i + 0.5) / 18.0
        p = (a[0] + (b[0] - a[0]) * t, -math.sin(t * math.pi) * 0.22 - 0.05, a[2] + (b[2] - a[2]) * t)
        groups[i % 3].append(gsphere("b", 0.035, p, seg=10))
        sockets.append(gcone("s", 0.014, 0.014, 0.035, (p[0], p[1] + 0.02, p[2]), seg=6))
    out = [painted("cord", [gcord("cord", a, b, 0.22)] + sockets, T((0.12, 0.12, 0.12), False))]
    for i, objs in enumerate(groups):
        out.append(painted("bulb_%d" % i, objs, T(BULB_COLORS[i], False, 0.5, 5.0)))
    return out


def neon_tube():
    """Um metro de tubo de neon ao longo de x (a cena estica e troca a cor)."""
    return [painted("tube", grod("tube", (-0.5, 0, 0), (0.5, 0, 0), 0.02, seg=8), T((1.0, 0.3, 0.7), False, 0.5, 4.0))]


GREENS = [(0.2, 0.55, 0.25), (0.28, 0.65, 0.3), (0.15, 0.45, 0.2)]


def potted_plant():
    """Vaso de barro com planta (reforma "decoração")."""
    pot = lathe("pot", [(0, 0), (0.19, 0), (0.2, 0.01), (0.24, 0.36), (0.255, 0.365), (0.255, 0.4), (0.225, 0.4), (0.22, 0.37),
                        (0, 0.37)], seg=20, smooth_it=1)
    groups = [[], [], []]
    for i in range(6):
        a = i * TAU / 6
        leaf = gsphere("l", 0.16, (math.cos(a) * 0.14, 0.62 + (i % 2) * 0.2, math.sin(a) * 0.14), (0.7, 1.4, 0.7), seg=12)
        grot(leaf, x=math.degrees(math.sin(a) * 0.5), z=math.degrees(-math.cos(a) * 0.5))
        groups[i % 3].append(leaf)
    groups[1].append(gsphere("top", 0.18, (0, 0.95, 0), (0.8, 1.3, 0.8), seg=12))
    out = [painted("pot", pot, T((0.75, 0.38, 0.22)))]
    for i, objs in enumerate(groups):
        out.append(painted("leaf_%d" % i, objs, T(GREENS[i])))
    return out


def tablecloth():
    """Toalha com vela para as mesas do salão (reforma "mobília nova"). Origem no tampo."""
    cloth = gcone("cloth", 0.5, 0.5, 0.012, (0, 0, 0), seg=28)
    center = gcone("center", 0.36, 0.36, 0.014, (0, 0.001, 0), seg=24)
    candle = gcyl("candle", 0.025, 0.08, (-0.3, 0.01, -0.25), seg=10, bevel=0.2)
    flame = gsphere("flame", 0.014, (-0.3, 0.105, -0.25), (1, 1.7, 1), seg=8)
    return [painted("cloth", cloth, T((0.95, 0.95, 0.92), False)), painted("center", center, T(dark(RED, 0.1), False)),
            painted("candle", candle, T((1.0, 0.97, 0.9), False)), painted("flame", flame, T((1.0, 0.7, 0.3), False, 0.5, 6.0))]


# =================================================================== salão: boteco

def crates():
    """Pilha de engradados de cerveja com os gargalos aparecendo."""
    groups = {"yellow": [], "red": []}
    bottles = []
    for i in range(3):
        ox, oy, yaw = (i % 2) * 0.05, i * 0.3, math.radians(i * 7.0)
        c = gbox("c", (0.6, 0.3, 0.42), (ox, oy + 0.15, 0), bevel=0.015)
        grot(c, y=i * 7.0)
        groups["yellow" if i % 2 == 0 else "red"].append(c)
        if i == 2:
            for k in range(6):
                x, z = -0.2 + (k % 3) * 0.2, -0.1 + (k // 3) * 0.2
                wx = ox + x * math.cos(yaw) + z * math.sin(yaw)
                wz = -x * math.sin(yaw) + z * math.cos(yaw)
                bottles.append(gcone("b", 0.02, 0.012, 0.08, (wx, oy + 0.29, wz), seg=8))
    return [painted("crate_yellow", groups["yellow"], T((0.95, 0.75, 0.1))),
            painted("crate_red", groups["red"], T((0.85, 0.15, 0.15))),
            painted("bottle", bottles, T((0.35, 0.18, 0.06), False))]


# =================================================================== salão: beach club

def parasol_table():
    """Mesa de plástico com guarda-sol listrado e um coco com canudinho (as cadeiras são
    props/bar_chair, postas pela cena). A cena troca a cor das faixas."""
    top = gcyl("top", 0.45, 0.04, (0, 0.7, 0), seg=28, bevel=0.3)
    leg = [gcone("leg", 0.05, 0.04, 0.7, (0, 0, 0), seg=10), gcone("foot", 0.2, 0.06, 0.03, (0, 0, 0), seg=16)]
    pole = gcone("pole", 0.03, 0.03, 2.3, (0, 0, 0), seg=8)
    knob = gsphere("knob", 0.04, (0, 2.4, 0), seg=10)
    # copa de 8 gomos: faixas na cor do guarda-sol alternando com branco
    n = 8
    tip, rim_y, r = (0.0, 2.38, 0.0), 2.02, 1.15
    wedges = ([], [])
    for i in range(n):
        a0, a1 = i * TAU / n, (i + 1) * TAU / n
        am = (a0 + a1) / 2
        verts = [tip, (math.cos(a0) * r, rim_y, math.sin(a0) * r), (math.cos(am) * r * 1.02, rim_y - 0.05, math.sin(am) * r * 1.02),
                 (math.cos(a1) * r, rim_y, math.sin(a1) * r)]
        wedges[i % 2].append(mesh("w", verts, [(0, 2, 1), (0, 3, 2)], split=30.0, solid=0.012))
    coconut = gsphere("coconut", 0.08, (0.12, 0.82, 0.05), seg=12)
    a = math.radians(15)
    straw = grod("straw", (0.12, 0.86, 0.05), (0.12 - math.sin(a) * 0.16, 0.86 + math.cos(a) * 0.16, 0.05), 0.006, seg=6)
    return [painted("top", top, T((0.97, 0.97, 0.94))), painted("leg", leg, T((0.9, 0.9, 0.88), False)),
            painted("pole", [pole, knob], T((0.85, 0.78, 0.6), False)),
            painted("canopy", wedges[0], T((1.0, 0.45, 0.3))), painted("canopy2", wedges[1], T((0.98, 0.98, 0.95))),
            painted("coconut", coconut, T((0.45, 0.6, 0.2))), painted("straw", straw, T((1.0, 0.4, 0.5), False))]


def lounge_chair():
    """Espreguiçadeira (a cena troca a cor do colchão)."""
    frame = [gbox("f", (1.3, 0.05, 0.55), (0, 0.3, 0), bevel=0.015)]
    for sx in (-0.55, 0.5):
        for sz in (-0.22, 0.22):
            frame.append(gbox("leg", (0.04, 0.3, 0.04), (sx, 0.15, sz)))
    seat = gbox("s", (1.0, 0.06, 0.5), (-0.15, 0.35, 0), bevel=0.02, segments=3)
    back = gbox("b", (0.55, 0.06, 0.5), (0.6, 0.55, 0), bevel=0.02, segments=3)
    grot(back, z=40)
    return [painted("frame", frame, T((0.95, 0.95, 0.92))), painted("cushion", [seat, back], T((0.15, 0.6, 0.7)))]


SURF = [(1.0, 0.45, 0.3), (0.2, 0.7, 0.85), (1.0, 0.85, 0.25)]


def surfboards():
    """Três pranchas encostadas no tronco (origem no chão, junto do tronco)."""
    out, stripes = [], []
    for i, col in enumerate(SURF):
        b = gsphere("board_%d" % i, 0.9, (0.08, 0.95, i * 0.5), (0.06, 1.0, 0.27), seg=18)
        grot(b, z=-8)
        out.append(painted("board_%d" % i, b, T(col)))
        s = gbox("s", (0.02, 1.4, 0.04), (0.14, 0.95, i * 0.5))
        grot(s, z=-8)
        stripes.append(s)
    out.append(painted("stripe", stripes, T((1, 1, 1), False)))
    return out


def cooler():
    """Caixa térmica."""
    body = gbox("body", (0.7, 0.45, 0.45), (0, 0.225, 0), bevel=0.03, segments=3)
    lid = gbox("lid", (0.72, 0.08, 0.47), (0, 0.48, 0), bevel=0.02, segments=3)
    handle = gbox("handle", (0.3, 0.04, 0.06), (0, 0.54, 0), bevel=0.012)
    return [painted("body", body, T((0.95, 0.95, 0.95))), painted("lid", lid, T((0.15, 0.45, 0.85))),
            painted("handle", handle, T((0.95, 0.95, 0.95), False))]


def coconuts():
    """Monte de cocos verdes."""
    nuts = []
    for i in range(6):
        a = i * 1.3
        r = 0.0 if i == 5 else 0.18
        nuts.append(gsphere("n", 0.12, (math.cos(a) * r, 0.12 + (0.18 if i == 5 else 0.0), math.sin(a) * r), (1, 1.08, 1), seg=12))
    return [painted("coconut", nuts, T((0.4, 0.55, 0.18)))]


def tiki_torch():
    """Tocha tiki de bambu."""
    pole = gcone("pole", 0.035, 0.03, 1.6, (0, 0, 0), seg=8)
    cup = lathe("cup", [(0, 1.55), (0.06, 1.55), (0.07, 1.57), (0.09, 1.72), (0.092, 1.74), (0.08, 1.74), (0.06, 1.62), (0, 1.62)],
                seg=14, smooth_it=1)
    flame = lathe("flame", [(0, 1.69), (0.05, 1.72), (0.068, 1.78), (0.05, 1.86), (0.018, 1.92), (0, 1.94)], seg=10, smooth_it=1)
    return [painted("pole", pole, T((0.6, 0.45, 0.25), False)), painted("cup", cup, T((0.35, 0.25, 0.15))),
            painted("flame", flame, T((1.0, 0.6, 0.2), False, 0.5, 6.0))]


# =================================================================== lá fora (na posição do mundo)

STREET_Z = (9.2, 15.4)
POLES = [(-12.5, 0, 8.95), (-0.5, 0, 8.95), (11.5, 0, 8.95)]


def street_ground():
    """Rua do boteco: as duas calçadas com meio-fio, o asfalto, o chão lá longe e a fiação
    entre os postes (com o fio que desce até a fachada do bar)."""
    walk = [gbox("w", (44, 0.14, 2.8), (1.0, -0.05, 7.8)), gbox("w", (44, 0.14, 3.0), (1.0, -0.05, STREET_Z[1] + 1.5))]
    curb = [gbox("c", (44, 0.18, 0.22), (1.0, -0.03, 9.1)), gbox("c", (44, 0.18, 0.22), (1.0, -0.03, STREET_Z[1] + 0.1))]
    zc = (STREET_Z[0] + STREET_Z[1]) / 2
    hz = (STREET_Z[1] - STREET_Z[0]) / 2
    road = mesh("road", [(-29, -0.1, zc - hz), (31, -0.1, zc - hz), (31, -0.1, zc + hz), (-29, -0.1, zc + hz)], [(3, 2, 1, 0)], split=None)
    far = gbox("far", (120, 0.1, 120), (0, -0.25, 20))
    wires = []
    for i in range(len(POLES) - 1):
        for wx in (-0.8, -0.3, 0.3, 0.8):
            p, q = POLES[i], POLES[i + 1]
            wires.append(gcord("wire", (p[0] + wx, 7.42, p[2]), (q[0] + wx, 7.42, q[2]), 0.5))
    wires.append(gcord("wire", (POLES[1][0] + 0.3, 7.42, POLES[1][2]), (1.0, 3.25, 6.45), 0.35))
    return [painted("sidewalk", walk, TX("calcada", (0.5, 0.5, 0.52), False)), painted("curb", curb, T((0.72, 0.72, 0.7), False)),
            painted("road", road, EXT("rua", (0.18, 0.18, 0.2))), painted("far", far, T((0.2, 0.2, 0.22), False)),
            painted("wire", wires, T((0.08, 0.08, 0.08), False))]


SAND_MIN, SAND_MAX = (-12.5, -8.0), (12.5, 15.0)


def beach_ground():
    """Praia: a areia em volta do quiosque e o mar (o shader desenha ondas e espuma)."""
    sx, sz = SAND_MAX[0] - SAND_MIN[0], SAND_MAX[1] - SAND_MIN[1]
    sand = gbox("sand", (sx, 0.12, sz), ((SAND_MIN[0] + SAND_MAX[0]) / 2, -0.08, (SAND_MIN[1] + SAND_MAX[1]) / 2))
    sea = mesh("sea", [(-200, -0.2, -180), (200, -0.2, -180), (200, -0.2, 220), (-200, -0.2, 220)], [(3, 2, 1, 0)], split=None)
    return [painted("sand", sand, TX("areia", dark((0.9, 0.8, 0.58), 0.08), False)), painted("sea", sea, EXT("mar", (0.07, 0.36, 0.44)))]


NEIGHBORS = [((-15.0, -6.0, 2.0), (14, 16)), ((16.0, -9.0, 4.0), (15, 18)), ((0.0, -12.0, 20.0), (26, 14)),
             ((-14.0, -4.0, -12.0), (14, 12)), ((15.0, -7.0, -11.0), (14, 12))]


def city_ground():
    """Centro, visto do rooftop: o chão lá embaixo e os cinco prédios vizinhos mais baixos
    (as janelas são o shader "predio"; a cena dá uma cor e um sorteio de luzes a cada um)."""
    out = [painted("ground", gbox("ground", (400, 0.5, 400), (0, -45.5, 0)), T((0.08, 0.08, 0.1), False))]
    for i, (top, (sx, sz)) in enumerate(NEIGHBORS):
        b = gbox("building_%d" % (i + 1), (sx, 45.0 + top[1], sz), (top[0], (top[1] - 45.0) / 2, top[2]))
        out.append(painted("building_%d" % (i + 1), b, EXT("predio", (0.3, 0.32, 0.42))))
    return out


# =================================================================== salão de jogos e troféus

GOLD = (1.0, 0.78, 0.2)
SILVER = (0.8, 0.83, 0.88)
BRONZE = (0.78, 0.47, 0.22)
CHALK = (0.16, 0.22, 0.18)


def _cup(x, y, z, s):
    """Taça com alças (base em y). Devolve (taça, alças)."""
    cup = lathe("cup", [(0, 0), (0.05 * s, 0), (0.05 * s, 0.012 * s), (0.016 * s, 0.03 * s), (0.013 * s, 0.1 * s),
                        (0.03 * s, 0.12 * s), (0.068 * s, 0.16 * s), (0.084 * s, 0.215 * s), (0.078 * s, 0.215 * s),
                        (0.058 * s, 0.165 * s), (0, 0.15 * s)], seg=20, smooth_it=1)
    cup.location = G(x, y, z)
    handles = [gtube("h", [(x + k * 0.075 * s, y + 0.2 * s, z), (x + k * 0.115 * s, y + 0.195 * s, z),
                           (x + k * 0.112 * s, y + 0.15 * s, z), (x + k * 0.05 * s, y + 0.135 * s, z)], 0.006 * s, seg=6, res=6)
               for k in (-1, 1)]
    return [cup], handles


def _column_trophy(x, y, z, s):
    """Troféu de coluna com a bola no alto (base de mármore, coluna e bola)."""
    base = [gbox("base", (0.11 * s, 0.05 * s, 0.09 * s), (x, y + 0.025 * s, z), bevel=0.006),
            gbox("base2", (0.08 * s, 0.035 * s, 0.065 * s), (x, y + 0.067 * s, z), bevel=0.005)]
    col = [gcyl("col", 0.018 * s, 0.17 * s, (x, y + 0.085 * s, z), seg=10)]
    ball = [gsphere("ball", 0.045 * s, (x, y + 0.3 * s, z), seg=14)]
    return base, col, ball


def trophy_shelf():
    """Estante de troféus de parede: painel de madeira com plaqueta de latão no alto (o texto
    "CAMPEÕES DO BAIRRO" é Label3D na cena) e duas prateleiras cheias de taças, troféus de
    coluna e uma medalha pendurada. Origem no centro do painel; olha para +z; 1.5 x 1.0 m."""
    wood = [gbox("panel", (1.5, 1.0, 0.03), (0, 0, 0.015), bevel=0.01)]
    for y in (-0.42, -0.02):
        wood.append(gbox("shelf", (1.44, 0.03, 0.22), (0, y, 0.13), bevel=0.006))
        for x in (-0.66, 0.66):
            wood.append(gbox("bracket", (0.03, 0.08, 0.16), (x, y - 0.05, 0.1)))
    plate = [gbox("plate", (0.95, 0.13, 0.012), (0, 0.38, 0.036), bevel=0.004)]
    gold, silver, bronze, marble = [], [], [], []
    # prateleira de baixo: taças grandes
    for x, s, metal in ((-0.48, 1.25, gold), (-0.12, 1.6, gold), (0.24, 1.15, silver), (0.55, 0.95, bronze)):
        c, h = _cup(x, -0.405, 0.13, s)
        metal += c + h
    # prateleira de cima: troféus de coluna e taça pequena
    for x, s, metal in ((-0.52, 0.8, gold), (-0.25, 0.9, silver), (0.3, 0.85, gold)):  # abaixo da plaqueta
        b, col, ball = _column_trophy(x, -0.005, 0.13, s)
        marble += b
        metal += col + ball
    c, h = _cup(0.02, -0.005, 0.13, 0.9)
    bronze += c + h
    # medalha pendurada na ponta da prateleira, com fita
    ribbon = [gflat("ribbon", [(-0.025, 0.0), (0.025, 0.0), (0.012, -0.12), (-0.012, -0.12)], 1.0, (0.58, -0.04, 0.245), flip_y=False)]
    medal = [facing_z(gcyl("medal", 0.035, 0.008, (0, -0.004, 0), seg=18), (0.58, -0.2, 0.25))]
    gold += medal
    return [painted("wood", wood, T(WOOD_DARK)), painted("plate", plate, T((0.85, 0.66, 0.3), True, 0.35)),
            painted("gold", gold, T(GOLD, True, 0.35)), painted("silver", silver, T(SILVER, True, 0.3)),
            painted("bronze", bronze, T(BRONZE, True, 0.4)), painted("marble", marble, T((0.18, 0.16, 0.2))),
            painted("ribbon", ribbon, FL((0.1, 0.45, 0.25)))]


def cue_rack():
    """Porta-tacos de parede: painel com cinco tacos em pé (pontas em cima, presos numa barra
    com encaixes), o apoio dos cabos embaixo e dois gizes azuis. Origem no centro; olha
    para +z; 0.6 x 1.4 m."""
    wood = [gbox("panel", (0.6, 1.4, 0.025), (0, 0, 0.0125), bevel=0.008),
            gbox("bar", (0.56, 0.05, 0.07), (0, 0.45, 0.06), bevel=0.008),
            gbox("tray", (0.56, 0.05, 0.1), (0, -0.62, 0.075), bevel=0.008)]
    shafts, butts, tips = [], [], []
    for i in range(5):
        x = -0.22 + i * 0.11
        # cones em pé (curva na vertical sai achatada no Blender)
        shafts.append(gcone("shaft", 0.0085, 0.0068, 0.78, (x, -0.12, 0.07), seg=10))
        butts.append(gcone("butt", 0.014, 0.0085, 0.48, (x, -0.6, 0.07), seg=12))
        tips.append(gcone("tip", 0.0068, 0.0064, 0.016, (x, 0.66, 0.07), seg=10))
    chalk = [gbox("chalk", (0.022, 0.022, 0.022), (x, -0.584, 0.1)) for x in (0.18, 0.22)]
    return [painted("wood", wood, T(WOOD)), painted("shaft", shafts, T((0.95, 0.85, 0.62), True, 0.4)),
            painted("butt", butts, T((0.28, 0.12, 0.06), True, 0.35)), painted("tip", tips + chalk, T((0.2, 0.42, 0.85), False))]


def dart_scoreboard():
    """Placar de giz dos dardos: lousa com moldura e a canaleta do giz (os números são
    Label3D na cena). Origem no centro; olha para +z; 0.55 x 0.7 m."""
    frame = [gbox("frame", (0.55, 0.7, 0.03), (0, 0, 0.015), bevel=0.008),
             gbox("tray", (0.5, 0.025, 0.05), (0, -0.36, 0.035), bevel=0.004)]
    board = [gbox("board", (0.47, 0.62, 0.01), (0, 0.0, 0.032))]
    chalk = [grod("chalk", (-0.1, -0.338, 0.045), (0.0, -0.338, 0.045), 0.006, seg=6)]
    return [painted("frame", frame, T(WOOD)), painted("board", board, T(CHALK, False, 0.95)),
            painted("chalk", chalk, T(WHITE, False))]


def framed_jersey():
    """Camisa de time emoldurada (o número é Label3D na cena). Origem no centro; olha para
    +z; 0.62 x 0.78 m."""
    frame = [gbox("frame", (0.62, 0.78, 0.035), (0, 0, 0.0175), bevel=0.01)]
    back = [gbox("back", (0.54, 0.7, 0.01), (0, 0, 0.036))]
    shirt = [gflat("shirt", [(-0.13, 0.25), (-0.05, 0.27), (0.0, 0.24), (0.05, 0.27), (0.13, 0.25), (0.24, 0.15),
                             (0.19, 0.08), (0.14, 0.12), (0.14, -0.27), (-0.14, -0.27), (-0.14, 0.12), (-0.19, 0.08),
                             (-0.24, 0.15)], 1.0, (0, 0.02, 0.043), flip_y=False)]
    trim = [gflat("collar", [(-0.05, 0.27), (0.0, 0.2), (0.05, 0.27), (0.0, 0.235)], 1.0, (0, 0.02, 0.046), flip_y=False),
            gflat("sleeve_l", [(-0.24, 0.15), (-0.215, 0.12), (-0.165, 0.05), (-0.19, 0.08)], 1.0, (0, 0.02, 0.046), flip_y=False),
            gflat("sleeve_r", [(0.24, 0.15), (0.19, 0.08), (0.165, 0.05), (0.215, 0.12)], 1.0, (0, 0.02, 0.046), flip_y=False)]
    return [painted("frame", frame, T(WOOD_DARK)), painted("back", back, T((0.9, 0.88, 0.8), False)),
            painted("shirt", shirt, T((1.0, 0.82, 0.1), False)), painted("trim", trim, T((0.1, 0.5, 0.25), False))]


def barrel_table():
    """Barril de chope usado de mesa alta, com tampo redondo de madeira. Origem no chão; 1.05 m."""
    prof = [(0, 0), (0.26, 0), (0.29, 0.2), (0.305, 0.47), (0.29, 0.74), (0.26, 0.95), (0, 0.95)]
    barrel = lathe("barrel", prof, seg=24, smooth_it=1)
    hoops = [gtorus("hoop", r, 0.012, (0, y, 0), seg=28, tube=6) for r, y in ((0.272, 0.1), (0.3, 0.32), (0.3, 0.62), (0.272, 0.85))]
    top = [gcyl("top", 0.4, 0.05, (0, 0.95, 0), seg=28, bevel=0.2)]
    return [painted("barrel", barrel, T(WOOD)), painted("hoop", hoops, T((0.25, 0.24, 0.26), True, 0.5)),
            painted("top", top, T(WOOD_DARK))]


def wall_ledge():
    """Balcão de encosto preso na parede (para beber em pé), 2 m ao longo de x, tampo a
    1.05 m e mãos-francesas. Origem no chão, rente à parede; o tampo sai para +z."""
    top = [gbox("top", (2.0, 0.045, 0.32), (0, 1.03, 0.16), bevel=0.01)]
    brackets = []
    for x in (-0.85, 0.0, 0.85):
        brackets.append(gbox("arm", (0.03, 0.03, 0.26), (x, 0.99, 0.13)))
        brackets.append(grod("brace", (x, 0.75, 0.01), (x, 0.99, 0.24), 0.012, seg=6))
    rail = [grod("rail", (-0.95, 0.22, 0.2), (0.95, 0.22, 0.2), 0.015, seg=8)]
    rail += [grod("leg", (x, 0.0, 0.01), (x, 0.22, 0.2), 0.012, seg=6) for x in (-0.95, 0.95)]
    return [painted("top", top, T(WOOD)), painted("metal", brackets + rail, T((0.25, 0.24, 0.26), True, 0.5))]


FELT = (0.07, 0.4, 0.22)
LEATHER = (0.09, 0.08, 0.1)
CHIP_COLORS = [(0.85, 0.15, 0.15), (0.15, 0.35, 0.85), (0.08, 0.08, 0.1), (0.95, 0.93, 0.86), (0.1, 0.55, 0.3)]


def _oval(o, sx, sz):
    """Achata uma peça redonda (eixo y) em oval: sx em x e sz em z do Godot."""
    o.scale = (sx, sz, 1.0)
    return o


def poker_table():
    """Mesa de pôquer oval (1.9 x 1.2 m, tampo a 0.78): feltro verde, borda acolchoada de
    couro preto, saia de madeira, pé central. Em cima: o baralho, o botão do dealer e as
    pilhas de fichas na frente de cada lugar. Origem no chão, no centro."""
    sx, sz = 1.58, 1.0
    rim = _oval(gtorus("rim", 0.56, 0.065, (0, 0.76, 0), seg=48, tube=10), sx, sz)
    felt = _oval(gcyl("felt", 0.53, 0.02, (0, 0.735, 0), seg=48, bevel=0.0), sx, sz)
    rail = _oval(gcyl("rail", 0.6, 0.012, (0, 0.735, 0), seg=48, bevel=0.0), sx, sz)
    apron = _oval(gcyl("apron", 0.6, 0.09, (0, 0.645, 0), seg=48), sx, sz)
    post = gcone("post", 0.1, 0.075, 0.6, (0, 0.05, 0), seg=16)
    foot = _oval(gcyl("foot", 0.32, 0.05, (0, 0, 0), seg=32), 1.3, 1.0)
    # linha dourada do feltro (onde se aposta)
    line = _oval(gtorus("line", 0.36, 0.004, (0, 0.756, 0), seg=48, tube=4), sx, sz)
    chips = {i: [] for i in range(len(CHIP_COLORS))}
    rnd = random.Random(7)
    seats = [(-0.62, 0.0), (-0.3, 0.33), (0.3, 0.33), (0.62, 0.0), (0.3, -0.33), (-0.3, -0.33)]
    for k, (x, z) in enumerate(seats):
        for st in range(rnd.randint(1, 3)):
            ox, oz = x + (st - 1) * 0.05, z * 0.92
            ci = (k + st) % len(CHIP_COLORS)
            n = rnd.randint(3, 9)
            chips[ci].append(gcyl("chip", 0.02, 0.0045 * n, (ox, 0.756, oz), seg=14, bevel=0.15))
    deck = [gbox("deck", (0.063, 0.02, 0.088), (0.12, 0.766, -0.02), bevel=0.003)]
    grot(deck[0], y=18)
    button = [gcyl("button", 0.025, 0.008, (-0.12, 0.756, 0.05), seg=16, bevel=0.2)]
    out = [painted("felt", felt, T(FELT, False, 0.95)), painted("line", line, FL((0.85, 0.72, 0.35))),
           painted("rim", rim, T(LEATHER, True, 0.5)), painted("wood", [apron, rail, foot], T(WOOD_DARK)),
           painted("metal", post, T((0.25, 0.24, 0.26), True, 0.5)),
           painted("deck", deck, T((0.12, 0.42, 0.3), False)), painted("button", button, T(WHITE, False))]
    for i, objs in chips.items():
        if objs:
            out.append(painted("chips_%d" % i, objs, T(CHIP_COLORS[i], False, 0.5)))
    return out


def poker_chair():
    """Cadeira da mesa de pôquer: assento e encosto estofados de couro, pés de metal.
    Origem no chão; quem senta olha para -z (a cena gira para a mesa)."""
    seat = [gbox("seat", (0.46, 0.08, 0.44), (0, 0.48, 0), bevel=0.03)]
    back = gbox("back", (0.44, 0.42, 0.07), (0, 0.78, 0.2), bevel=0.03)
    grot(back, x=-8)
    legs = [gcone("leg", 0.018, 0.015, 0.44, (x, 0, z), seg=8) for x in (-0.19, 0.19) for z in (-0.18, 0.18)]
    posts = [gbox("post", (0.03, 0.16, 0.03), (x, 0.58, 0.19)) for x in (-0.17, 0.17)]
    return [painted("leather", seat + [back], T(LEATHER, True, 0.45)), painted("metal", legs + posts, T((0.7, 0.7, 0.74), True, 0.3))]


MODELS = {
    "trophy_shelf": trophy_shelf, "cue_rack": cue_rack, "dart_scoreboard": dart_scoreboard,
    "framed_jersey": framed_jersey, "barrel_table": barrel_table, "wall_ledge": wall_ledge,
    "poker_table": poker_table, "poker_chair": poker_chair,
    "sign_board": sign_board, "poster_2": poster_2, "poster_3": poster_3, "calendar": calendar,
    "wall_clock": wall_clock, "clock_hand_hour": clock_hand_hour, "clock_hand_minute": clock_hand_minute,
    "bead_curtain": bead_curtain, "pennant": pennant, "picture_frame": picture_frame, "neon_board": neon_board,
    "life_ring": life_ring,
    "bunting_halloween": bunting_halloween, "bunting_praia": bunting_praia, "bat": bat, "jack_o_lantern": jack_o_lantern,
    "bunting_natal": bunting_natal, "christmas_tree": christmas_tree, "christmas_lights": christmas_lights,
    "wreath": wreath, "gift_box": gift_box, "santa_hat": santa_hat,
    "cobweb": cobweb, "fan_body": fan_body, "fan_blades": fan_blades, "pendant_lamp": pendant_lamp,
    "party_spot": party_spot, "dj_disc": dj_disc,
    "string_lights": string_lights, "neon_tube": neon_tube, "potted_plant": potted_plant, "tablecloth": tablecloth,
    "crates": crates, "parasol_table": parasol_table, "lounge_chair": lounge_chair, "surfboards": surfboards,
    "cooler": cooler, "coconuts": coconuts, "tiki_torch": tiki_torch,
    "street_ground": street_ground, "beach_ground": beach_ground, "city_ground": city_ground,
}

# vitrine: peças lado a lado em fileiras (x, y, z)
SHOWCASE = {
    "sign_board": (0, 2.6, 0), "poster_2": (-3.2, 2.6, 0), "poster_3": (-4.3, 2.6, 0), "calendar": (3.0, 2.6, 0),
    "wall_clock": (3.9, 2.6, 0), "clock_hand_hour": (3.9, 2.6, 0.03), "clock_hand_minute": (3.9, 2.6, 0.035),
    "pennant": (5.0, 2.6, 0), "picture_frame": (6.0, 2.6, 0), "neon_board": (7.2, 2.6, 0), "life_ring": (8.4, 2.6, 0),
    "bunting_halloween": (0, 4.2, 0), "bunting_praia": (0, 3.7, 0), "string_lights": (0, 4.8, 0),
    "bat": (-5.2, 2.6, 0), "cobweb": (-6.5, 3.0, 0), "neon_tube": (0, 1.9, 0),
    "bead_curtain": (-6.0, 0, 0), "jack_o_lantern": (-5.0, 0, 0), "crates": (-4.0, 0, 0), "potted_plant": (-3.0, 0, 0),
    "fan_body": (-1.8, 1.6, 0), "fan_blades": (-1.8, 1.12, 0), "pendant_lamp": (-0.6, 1.4, 0), "party_spot": (0.2, 1.4, 0),
    "dj_disc": (1.0, 1.0, 0), "tablecloth": (2.2, 0.75, 0), "parasol_table": (4.2, 0, 0), "lounge_chair": (6.4, 0, 0),
    "surfboards": (7.6, 0, 0), "cooler": (8.8, 0, 0), "coconuts": (9.8, 0, 0), "tiki_torch": (10.6, 0, 0),
    "bunting_natal": (0, 5.4, 0), "christmas_lights": (0, 6.0, 0), "christmas_tree": (11.8, 0, 0),
    "wreath": (9.6, 2.6, 0), "gift_box": (12.8, 0, 0), "santa_hat": (13.6, 0, 0),
}


def build_all(only=None):
    files = common.build_models(MODELS, None, OUT, BLEND_DIR, only)
    if only:
        return files
    clear_scene()
    for name, pos in SHOWCASE.items():
        for o in common.built(MODELS, None, name):
            o.name = "%s__%s" % (name, o.name)
            o.location = G(*pos)
    common.showcase_camera(2.0, 2.0, 16.0, 3.0)
    common.save_copy(os.path.join(BLEND_DIR, "_vitrine_decoracao.blend"))
    return files


if not globals().get("PINGUCO_NO_BUILD"):
    result = build_all(globals().get("PINGUCO_ONLY"))
