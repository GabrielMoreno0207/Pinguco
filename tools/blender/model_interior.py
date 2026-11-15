"""O bar por dentro: a sala de cada ponto (piso, paredes, teto), os balcões, a bancada de
trás com as prateleiras, o cardápio, a estufa, as banquetas e os equipamentos em que o
jogador mexe (pia, caixa registradora, tapete de preparo). Exporta para
assets/models/interior/*.glb. Rodar dentro do Blender:

    exec(open(r"C:/Pinguco/tools/blender/model_interior.py", encoding="utf-8").read())

Estilo do jogo: cartum, peças gordas e cantos arredondados. Coordenadas escritas como no
Godot (x, y para cima, z para a frente) e G() converte.

As peças FIXAS da arquitetura (sala, balcão, bancada, prateleiras) são modeladas já na
posição do mundo: na cena do Godot elas ficam na origem. As peças SOLTAS (banqueta,
porta-guardanapo, lâmpada...) têm a origem na base, e a cena põe cada uma no lugar.
As cores são as do boteco; nos outros pontos a cena troca o material das peças que mudam
(madeira, estofado...).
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
from common import (lathe, loft, join, clear_scene, TAU, T, GL, FL, EXT, dark, light, mix, painted, paint,
                    G, gtube, mesh, ring_y, gbox, gcyl, gsphere, grot, gcone, gtorus, grod, gflat)

OUT = os.path.join(ROOT, "assets", "models", "interior")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "interior")
DATA = json.load(open(os.path.join(ROOT, "tools", "blender", "data", "game_data.json"), encoding="utf-8"))

# ------------------------------------------------------------------- medidas (iguais às do jogo)
ROOM_MIN = (-6.0, 0.0, -2.6)
ROOM_MAX = (6.0, 3.2, 6.2)
COUNTER_TOP = 1.05
BACK_TOP = 0.95
WALL_T = 0.2

# ------------------------------------------------------------------- cores
WOOD = (0.55, 0.3, 0.16)
WOOD_DARK = (0.36, 0.19, 0.1)
BRASS = (0.85, 0.7, 0.3)
CHROME = (0.8, 0.8, 0.85)
STEEL = (0.75, 0.75, 0.78)
STOOL = (0.85, 0.15, 0.15)
INK = tuple(DATA["colors"]["ink"])
PAPER = tuple(DATA["colors"]["paper"])
MUSTARD = tuple(DATA["colors"]["mustard"])
CHALK = tuple(DATA["colors"]["chalk"])


def luminance(c):
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


# =================================================================== sala

def _room_base(loc):
    """O que todo ponto tem: piso, parede do fundo e as duas divisórias atrás do balcão."""
    sx, sy, sz = (ROOM_MAX[i] - ROOM_MIN[i] for i in range(3))
    cz = (ROOM_MAX[2] + ROOM_MIN[2]) / 2
    floor = [gbox("floor", (sx, 0.2, sz), (0, -0.1, cz))]
    walls = [gbox("w", (sx, sy, WALL_T), (0, sy / 2, ROOM_MIN[2] - WALL_T / 2)),
             gbox("w", (WALL_T, sy, 2.95), (-3.95 - WALL_T / 2, sy / 2, -1.125)),
             gbox("w", (WALL_T, sy, 2.95), (3.95 + WALL_T / 2, sy / 2, -1.125))]
    return floor, walls


def _roll_door(parts, x, width):
    """Batente de metal e porta de enrolar recolhida lá em cima (vão de `width` m)."""
    z = ROOM_MAX[2] + 0.1
    half = width / 2 + 0.04
    for s in (-1, 1):
        parts["door_frame"].append(gbox("jamb", (0.12, 2.4, 0.3), (x + s * half, 1.2, z), bevel=0.015))
    roll = gcyl("roll", 0.2, width + 0.24, (0, 0, 0), seg=20, bevel=0.15)
    grot(roll, z=90)
    roll.location = G(x + (width + 0.24) / 2, 2.25, z + 0.05)
    parts["door_roll"].append(roll)
    for i in range(3):
        parts["door_slat"].append(gbox("slat", (width, 0.06, 0.04), (x, 2.05 - i * 0.07, z + 0.12)))


def boteco_room():
    """Boteco: caixa de azulejo com teto baixo de vigas e duas portas de aço na fachada."""
    sx, sy, sz = (ROOM_MAX[i] - ROOM_MIN[i] for i in range(3))
    cz = (ROOM_MAX[2] + ROOM_MIN[2]) / 2
    floor, walls = _room_base("boteco")
    for s in (-1, 1):
        walls.append(gbox("w", (WALL_T, sy, sz), (s * (ROOM_MAX[0] + WALL_T / 2), sy / 2, cz)))
    fz = ROOM_MAX[2] + WALL_T / 2
    # fachada: duas portas (x -5.6..-3.4 e 2.2..3.8) com pilastra no meio
    for size, pos in (((0.4, sy, WALL_T), (-5.8, sy / 2, fz)), ((5.6, sy, WALL_T), (-0.6, sy / 2, fz)),
                      ((2.2, sy, WALL_T), (4.9, sy / 2, fz)), ((2.2, 0.8, WALL_T), (-4.5, 2.8, fz)),
                      ((1.6, 0.8, WALL_T), (3.0, 2.8, fz))):
        walls.append(gbox("w", size, pos))
    ceiling = gbox("ceiling", (sx, 0.1, sz), (0, ROOM_MAX[1] + 0.05, cz))
    beams = [gbox("beam", (sx, 0.14, 0.14), (0, ROOM_MAX[1] - 0.07, ROOM_MIN[2] + 0.6 + i * 1.3), bevel=0.012)
             for i in range(7)]
    parts = {"door_frame": [], "door_roll": [], "door_slat": []}
    _roll_door(parts, -4.5, 2.2)
    _roll_door(parts, 3.0, 1.6)
    return [painted("floor", floor, EXT("piso_boteco", (0.72, 0.16, 0.12))),
            painted("wall", walls, EXT("parede_boteco", (0.98, 0.84, 0.45))),
            painted("ceiling", ceiling, T((0.5, 0.32, 0.2), False)),
            painted("beam", beams, T(WOOD_DARK, False)),
            painted("door_frame", parts["door_frame"], T((0.45, 0.48, 0.5))),
            painted("door_roll", parts["door_roll"], T((0.55, 0.58, 0.6))),
            painted("door_slat", parts["door_slat"], T((0.5, 0.52, 0.55), False))]


def praia_room():
    """Beach club: só o piso e o fundo do bar; o resto é o quiosque (bar/praia_roof, post...)."""
    floor, walls = _room_base("praia")
    return [painted("floor", floor, EXT("piso_praia", (0.93, 0.82, 0.6))),
            painted("wall", walls, EXT("parede_praia", (0.98, 0.94, 0.86)))]


def rooftop_room():
    """Rooftop: o deck avança até o hall do elevador e o prédio desce lá embaixo."""
    extra = 2.8
    floor, walls = _room_base("rooftop")
    # o deck começa onde o piso do salão acaba (duas faces no mesmo plano ficariam piscando)
    floor.append(gbox("deck", (12.0, 0.2, extra + 0.2), (0, -0.1, ROOM_MAX[2] + (extra + 0.2) / 2)))
    building = gbox("building", (12.8, 44.0, 12.0 + extra), (0, -22.2, (ROOM_MIN[2] + ROOM_MAX[2] + extra) / 2 - 0.1))
    return [painted("floor", floor, EXT("piso_rooftop", (0.36, 0.3, 0.27))),
            painted("wall", walls, EXT("parede_rooftop", (0.16, 0.15, 0.22))),
            painted("building", building, EXT("predio_rooftop", (0.32, 0.3, 0.38)))]


# =================================================================== balcões

def boteco_counter():
    """Balcão de boteco em L: corpo de azulejo, tampo de madeira envernizada e, na frente
    principal, rodapé e apoio de pé cromado. O retorno avança pelo salão na ponta esquerda."""
    length = 7.9
    h = COUNTER_TOP
    tile = [gbox("t", (length, h - 0.06, 0.66), (0, (h - 0.06) / 2, 0)),
            gbox("t", (0.7, h - 0.06, 1.36), (-4.3, (h - 0.06) / 2, 0.35))]
    top = [gbox("top", (length + 0.1, 0.07, 0.92), (0, h + 0.005, 0.03), bevel=0.02),
           gbox("top", (0.84, 0.07, 1.52), (-4.3, h + 0.005, 0.37), bevel=0.02)]
    trim = gbox("trim", (length + 0.12, 0.05, 0.06), (0, h - 0.02, 0.5), bevel=0.012)
    kick = [gbox("k", (length, 0.12, 0.04), (0, 0.06, 0.36)), gbox("k", (0.7, 0.12, 1.38), (-4.3, 0.06, 0.35))]
    rail = [grod("r", (-(length - 0.2) / 2, 0.25, 0.48), ((length - 0.2) / 2, 0.25, 0.48), 0.025, seg=10)]
    for x in (-3.6, -1.2, 1.2, 3.6):
        rail.append(gbox("b", (0.04, 0.22, 0.12), (x, 0.17, 0.42), bevel=0.008))
    return [painted("tile", tile, EXT("azulejo_balcao_boteco", (0.18, 0.5, 0.38))),
            painted("top", top, T(WOOD)), painted("trim", trim, T(WOOD_DARK)),
            painted("kick", kick, T(WOOD_DARK, False)), painted("rail", rail, T(CHROME, False))]


def counter_cabinet():
    """Gabinete do lado do jogador nos balcões da praia e do rooftop (a frente bonita do
    balcão, virada pro salão, é outro modelo: bar/praia_counter e bar/rooftop_counter)."""
    body = gbox("body", (7.9, 1.0, 0.62), (0, 0.5, -0.04))
    doors, knobs = [], []
    for x in (-2.6, 0.0, 2.6):
        doors.append(gbox("d", (2.4, 0.72, 0.02), (x, 0.5, -0.36), bevel=0.006))
        knobs.append(gsphere("k", 0.02, (x + 1.0, 0.62, -0.38), seg=10))
    return [painted("body", body, T((0.55, 0.4, 0.24))), painted("door", doors, T((0.78, 0.62, 0.4), False)),
            painted("knob", knobs, T(BRASS, False))]


# =================================================================== área de trabalho

BACK_X0, BACK_X1, BACK_Z = -3.95, 2.75, -2.27


def back_counter():
    """Bancada de trás: armário com portinhas e tampo de pedra escura."""
    w = BACK_X1 - BACK_X0
    cx = (BACK_X0 + BACK_X1) / 2
    body = gbox("body", (w, BACK_TOP, 0.66), (cx, BACK_TOP / 2, BACK_Z))
    doors, knobs = [], []
    for i in range(int(w / 0.6)):
        doors.append(gbox("d", (0.52, 0.7, 0.02), (BACK_X0 + 0.33 + i * 0.6, 0.45, BACK_Z + 0.335), bevel=0.006))
        knobs.append(gsphere("k", 0.018, (BACK_X0 + 0.53 + i * 0.6, 0.6, BACK_Z + 0.35), seg=10))
    top = gbox("top", (w + 0.04, 0.05, 0.7), (cx, BACK_TOP + 0.025, BACK_Z), bevel=0.012)
    return [painted("body", body, T(WOOD_DARK)), painted("door", doors, T(WOOD, False)),
            painted("knob", knobs, T(BRASS, False)), painted("top", top, T((0.22, 0.24, 0.26)))]


def shelves():
    """Duas prateleiras na parede do fundo, com mão-francesa."""
    boards, brackets = [], []
    for i in range(2):
        y = 1.42 + i * 0.45
        boards.append(gbox("b", (4.6, 0.04, 0.26), (-1.2, y, -2.47), bevel=0.008))
        for bx in (-3.4, 1.0):
            brackets.append(mesh("br", [(bx - 0.015, y - 0.02, -2.6), (bx - 0.015, y - 0.02, -2.4), (bx - 0.015, y - 0.16, -2.6),
                                        (bx + 0.015, y - 0.02, -2.6), (bx + 0.015, y - 0.02, -2.4), (bx + 0.015, y - 0.16, -2.6)],
                                 [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], recalc=True))
    return [painted("board", boards, T(WOOD)), painted("bracket", brackets, T(WOOD_DARK, False))]


DECO_GLASS = {"brown": (0.5, 0.3, 0.1), "green": (0.2, 0.45, 0.2), "clear": (0.85, 0.85, 0.9), "red": (0.6, 0.15, 0.1),
              "amber": (0.9, 0.6, 0.1), "purple": (0.3, 0.2, 0.5)}


def deco_bottles():
    """Garrafas decorativas na prateleira de cima (só enfeite, ninguém serve delas)."""
    rng = random.Random(1987)
    order = ["green", "red", "purple", "amber", "brown", "clear", "green"]
    groups = {}
    labels = []
    for k, col in enumerate(order):
        i = 1 + 2 * k
        x = -3.2 + i * 0.32 + rng.uniform(-0.05, 0.05)
        h = rng.uniform(0.22, 0.32)
        r = 0.045
        b = lathe("b", [(0, 0), (r * 0.8, 0), (r, 0.01), (r, h * 0.82), (r * 0.9, h * 0.94), (0.019, h + 0.02),
                        (0.017, h + 0.04), (0.017, h + 0.085), (0.02, h + 0.088), (0.02, h + 0.095), (0, h + 0.095)],
                  seg=16, smooth_it=1)
        b.location = G(x, 1.89, -2.48)
        groups.setdefault(col, []).append(b)
        labels.append(gbox("l", (0.07, 0.07, 0.005), (x, 1.89 + h * 0.45, -2.48 + 0.046)))
    out = [painted("glass_" + col, objs, GL(DECO_GLASS[col], 0.8)) for col, objs in groups.items()]
    out.append(painted("label", labels, T((0.95, 0.92, 0.8), False)))
    return out


def menu_board():
    """Cardápio de giz: moldura, lousa e o símbolo de cada bebida (os textos e preços são
    Label3D na cena, porque o preço muda com o ponto e com as melhorias). Origem no centro."""
    out = [painted("frame", gbox("frame", (3.2, 0.95, 0.04), (0, 0, 0), bevel=0.012), T(WOOD_DARK)),
           painted("chalk", gbox("chalk", (3.05, 0.82, 0.02), (0, 0, 0.02)), T(CHALK, False))]
    for i, bev in enumerate(DATA["beverages"]):
        col, row = i % 4, i // 4
        c = tuple(bev["color"])
        if luminance(c) >= 0.85:
            c = (0.7, 0.85, 1.0)
        sym = gflat("sym_" + bev["id"], DATA["symbols"][bev["symbol"]]["fill"], 0.05,
                    (-1.42 + col * 0.76, 0.15 - row * 0.15, 0.035))
        out.append(painted("sym_" + bev["id"], sym, FL(c)))
    return out


# =================================================================== em cima do balcão

def snack_case():
    """Estufa de salgados: base e tampa de inox, caixa de vidro e a lâmpada que esquenta."""
    steel = [gbox("s", (0.75, 0.04, 0.55), (0, 0.02, 0), bevel=0.01), gbox("s", (0.75, 0.03, 0.55), (0, 0.43, 0), bevel=0.01)]
    for sx in (-1, 1):
        for sz in (-1, 1):
            steel.append(gbox("p", (0.02, 0.38, 0.02), (sx * 0.36, 0.23, sz * 0.26)))
    glass = gbox("glass", (0.73, 0.38, 0.53), (0, 0.23, 0))
    lamp = gbox("lamp", (0.6, 0.02, 0.04), (0, 0.41, 0), bevel=0.006)
    return [painted("steel", steel, T(STEEL)), painted("glass", glass, GL((0.85, 0.95, 1.0), 0.18)),
            painted("lamp", lamp, T((1.0, 0.75, 0.4), False, 0.5, 2.5))]


def napkin_holder():
    steel = [gbox("s", (0.12, 0.02, 0.07), (0, 0.01, 0), bevel=0.004), gbox("s", (0.12, 0.1, 0.008), (0, 0.06, 0.03), bevel=0.003),
             gbox("s", (0.12, 0.1, 0.008), (0, 0.06, -0.03), bevel=0.003)]
    paper = gbox("paper", (0.11, 0.09, 0.05), (0, 0.06, 0))
    return [painted("steel", steel, T((0.8, 0.8, 0.82), False)), painted("paper", paper, T((1, 1, 1), False))]


def peanut_bowl():
    """Tigelinha de amendoim (no balcão; nas mesas é a mesma, um pouco maior)."""
    bowl = lathe("bowl", [(0, 0), (0.055, 0), (0.07, 0.006), (0.09, 0.04), (0.084, 0.04), (0.066, 0.012), (0, 0.012)],
                 seg=20, smooth_it=1)
    nuts = []
    for i in range(7):
        a = i * 1.1
        r = 0.035 if i < 6 else 0.0
        nuts.append(gsphere("n", 0.018, (math.cos(a) * r, 0.04 + (0.008 if i == 6 else 0.0), math.sin(a) * r), (1.4, 1, 1), seg=8))
        nuts[-1].rotation_euler.z = a
    return [painted("bowl", bowl, T((0.95, 0.95, 0.9), False)), painted("peanut", nuts, T((0.75, 0.45, 0.25), False))]


def mixer():
    """Liquidificador da bancada."""
    base = lathe("base", [(0, 0), (0.105, 0), (0.113, 0.01), (0.11, 0.09), (0.09, 0.12), (0, 0.12)], seg=4, smooth_it=1,
                 split_deg=30)
    base.rotation_euler.z = math.radians(45)
    dial = gcyl("dial", 0.02, 0.012, (0, 0, 0), seg=12)
    grot(dial, x=90)
    dial.location = G(0, 0.055, 0.076)
    cup = lathe("cup", [(0, 0.12), (0.052, 0.12), (0.055, 0.13), (0.075, 0.34), (0.071, 0.34), (0.051, 0.135), (0, 0.135)],
                seg=20, smooth_it=1)
    lid = gcyl("lid", 0.08, 0.03, (0, 0.34, 0), seg=20)
    return [painted("base", base, T((0.9, 0.9, 0.92))), painted("dial", dial, T((0.2, 0.2, 0.22), False)),
            painted("cup", cup, GL((1.0, 0.7, 0.85), 0.4)), painted("lid", lid, T((0.2, 0.2, 0.22), False))]


def lime_board():
    """Tábua com limões e a faca."""
    board = gbox("board", (0.36, 0.025, 0.22), (0, 0.012, 0), bevel=0.008)
    limes = [gsphere("l", 0.03, (-0.12 + i * 0.06, 0.045, math.sin(i * 2.0) * 0.05), (1.2, 1, 1), seg=12) for i in range(5)]
    blade = gbox("blade", (0.11, 0.004, 0.025), (0, 0, 0), bevel=0.0015)
    handle = gbox("handle", (0.07, 0.014, 0.022), (0, 0, 0), bevel=0.005)
    a = math.radians(20)  # a faca fica atravessada na tábua
    for o, x, y in ((blade, 0.035, 0.028), (handle, -0.055, 0.03)):
        o.location = G(0.05 + x * math.cos(a), y, 0.08 - x * math.sin(a))
        grot(o, y=20)
    return [painted("board", board, T((0.75, 0.55, 0.35))), painted("lime", limes, T((0.4, 0.78, 0.15), False)),
            painted("blade", blade, T((0.8, 0.8, 0.85), False)), painted("handle", handle, T((0.25, 0.15, 0.1), False))]


def radio():
    """Radinho de pilha da prateleira (é ele que "toca" a música do boteco)."""
    body = gbox("body", (0.32, 0.18, 0.12), (0, 0.09, 0), bevel=0.02, segments=3)
    speaker = gcyl("speaker", 0.055, 0.01, (0, 0, 0), seg=20)
    grot(speaker, x=90)
    speaker.location = G(-0.07, 0.09, 0.057)
    dial = [gbox("dial", (0.1, 0.05, 0.01), (0.08, 0.12, 0.062), bevel=0.004)]
    knob = gcyl("knob", 0.016, 0.012, (0, 0, 0), seg=12)
    grot(knob, x=90)
    knob.location = G(0.08, 0.05, 0.06)
    antenna = grod("antenna", (0.1, 0.18, 0), (0.1 + 0.3 * math.sin(math.radians(25)), 0.18 + 0.3 * math.cos(math.radians(25)), 0),
                   0.005, seg=6)
    tip = gsphere("tip", 0.009, (0.1 + 0.3 * math.sin(math.radians(25)), 0.18 + 0.3 * math.cos(math.radians(25)), 0), seg=8)
    return [painted("body", body, T((0.55, 0.35, 0.2))), painted("speaker", speaker, T((0.2, 0.15, 0.12), False)),
            painted("dial", dial, T((1.0, 0.85, 0.5), False)), painted("knob", knob, T((0.2, 0.15, 0.12), False)),
            painted("antenna", [antenna, tip], T((0.8, 0.8, 0.85), False))]


def trophy():
    """Troféu do campeonato de bairro."""
    base = gbox("base", (0.12, 0.05, 0.12), (0, 0.025, 0), bevel=0.008)
    cup = lathe("cup", [(0, 0.05), (0.03, 0.05), (0.034, 0.058), (0.016, 0.07), (0.014, 0.14), (0.03, 0.16), (0.07, 0.2),
                        (0.09, 0.25), (0.084, 0.25), (0.062, 0.2), (0, 0.185)], seg=20, smooth_it=1)
    handles = []
    for s in (-1, 1):
        handles.append(gtube("h", [(s * 0.08, 0.235, 0), (s * 0.125, 0.23, 0), (s * 0.125, 0.19, 0), (s * 0.06, 0.18, 0)],
                             0.008, seg=6, res=6))
    return [painted("base", base, T((0.3, 0.2, 0.12))), painted("gold", [cup] + handles, T((1.0, 0.8, 0.2), True, 0.4))]


# =================================================================== banquetas

def _stool_base():
    foot = gcyl("foot", 0.23, 0.03, (0, 0, 0), seg=24)
    pole = gcone("pole", 0.035, 0.035, 0.72, (0, 0.02, 0), seg=10)
    ring = gtorus("ring", 0.165, 0.015, (0, 0.3, 0), seg=24, tube=8)
    spokes = [grod("sp", (0, 0.3, 0), (math.cos(a) * 0.165, 0.3, math.sin(a) * 0.165), 0.01, seg=6)
              for a in (0.0, TAU / 3, 2 * TAU / 3)]
    return [painted("foot", foot, T((0.75, 0.75, 0.8))), painted("metal", [pole, ring] + spokes, T(CHROME, False))]


def stool():
    """Banqueta de balcão: pé cromado e assento de corino."""
    seat = lathe("seat", [(0, 0.725), (0.2, 0.725), (0.22, 0.74), (0.222, 0.79), (0.205, 0.815), (0, 0.822)], seg=24, smooth_it=1)
    return _stool_base() + [painted("seat", seat, T(STOOL))]


def stool_padded():
    """Banqueta estofada com encosto baixo (reforma "mobília nova"): não pode tapar a visão
    do salão de quem está atrás do balcão."""
    c = dark(STOOL, 0.15)
    seat = lathe("s", [(0, 0.73), (0.23, 0.73), (0.25, 0.75), (0.252, 0.82), (0.235, 0.85), (0, 0.86)], seg=24, smooth_it=1)
    back = gbox("b", (0.34, 0.12, 0.05), (0, 0.98, 0.26), bevel=0.02, segments=3)
    posts = [grod("p", (sx, 0.82, 0.25), (sx, 0.96, 0.25), 0.012, seg=6) for sx in (-0.14, 0.14)]
    base = _stool_base()
    return base[:1] + [painted("metal", [base[1]] + posts, T(CHROME, False)), painted("seat", [seat, back], T(c))]


# =================================================================== interativos

def sink():
    """Pia da bancada (onde se joga fora o copo errado)."""
    rim = gbox("rim", (0.5, 0.06, 0.4), (0, 0, 0), bevel=0.012)
    basin = gbox("basin", (0.42, 0.02, 0.32), (0, 0.025, 0), bevel=0.006)
    faucet = [gtube("f", [(0, 0.02, -0.16), (0, 0.2, -0.16), (0, 0.285, -0.15), (0, 0.285, -0.08), (0, 0.24, -0.05)],
                    0.015, seg=8, res=8),
              gcyl("b", 0.028, 0.03, (0, 0.025, -0.16), seg=12)]
    for sx in (-1, 1):
        faucet.append(gcyl("h", 0.018, 0.035, (sx * 0.07, 0.03, -0.16), seg=10))
    return [painted("rim", rim, T((0.75, 0.77, 0.8))), painted("basin", basin, T((0.35, 0.38, 0.42), False)),
            painted("faucet", faucet, T((0.8, 0.8, 0.85), False))]


def cash_register():
    """Caixa registradora. A gaveta ("drawer") é uma peça à parte: o jogo a abre quando o
    jogador recolhe a féria. O visor é um Label3D na cena."""
    body = gbox("body", (0.36, 0.14, 0.3), (0, 0.07, 0), bevel=0.015)
    top = gbox("top", (0.34, 0.12, 0.16), (0, 0.18, -0.05), bevel=0.015)
    grot(top, x=-25)
    display = gbox("display", (0.18, 0.06, 0.02), (0, 0.27, -0.1), bevel=0.004)
    # teclas na face inclinada (a da frente do topo, que olha para cima e para o jogador)
    keys = []
    a = math.radians(25)
    n = (0.0, math.sin(a), math.cos(a))
    up = (0.0, math.cos(a), -math.sin(a))
    fc = (0.0, 0.18 + 0.08 * n[1], -0.05 + 0.08 * n[2])
    for r in range(3):
        for c in range(4):
            u = 0.034 - r * 0.034
            k = gbox("k", (0.05, 0.022, 0.012), (0, 0, 0), bevel=0.004)
            k.location = G(-0.105 + c * 0.07, fc[1] + up[1] * u + n[1] * 0.004, fc[2] + up[2] * u + n[2] * 0.004)
            grot(k, x=-25)
            keys.append(k)
    drawer = [gbox("d", (0.3, 0.05, 0.02), (0, 0.035, 0.152), bevel=0.004),
              gbox("h", (0.08, 0.012, 0.012), (0, 0.035, 0.166), bevel=0.003)]
    return [painted("body", body, T((0.75, 0.2, 0.18))), painted("top", top, T((0.8, 0.25, 0.2))),
            painted("display", display, T((0.15, 0.3, 0.15), False)), painted("keys", keys, T((0.96, 0.92, 0.8), False)),
            painted("drawer", drawer, T((0.6, 0.15, 0.13), False))]


def prep_mat():
    """Tapetinho de borracha de bar (área de preparo)."""
    mat = gbox("mat", (0.42, 0.012, 0.3), (0, 0.006, 0), bevel=0.004)
    # a faixa da frente (z = -0.11) fica lisa: é onde o Godot escreve "PREPARO"
    ribs = [gbox("r", (0.38, 0.004, 0.018), (0, 0.014, -0.11 + i * 0.055), bevel=0.0015) for i in range(1, 5)]
    return [painted("mat", mat, T((0.1, 0.32, 0.22), False)), painted("rib", ribs, T((0.15, 0.42, 0.3), False))]


def slot_marker():
    """Círculo amarelo que marca um lugar vazio para guardar garrafa (bar fechado)."""
    ring = gtorus("ring", 0.075, 0.01, (0, 0.008, 0), seg=24, tube=6)
    disc = gcone("disc", 0.065, 0.065, 0.004, (0, 0.002, 0), seg=24)
    return [painted("ring", ring, T(MUSTARD, False)), painted("disc", disc, T(dark(MUSTARD, 0.3), False))]


# =================================================================== luzes

def bulb_lamp():
    """Lâmpada pendurada com cúpula verde (origem no centro do bulbo; o fio é interior/wire)."""
    shade = lathe("shade", [(0.018, 0.155), (0.025, 0.15), (0.04, 0.1), (0.075, 0.03), (0.078, 0.022), (0.07, 0.03),
                            (0.034, 0.1), (0.018, 0.14)], seg=16, smooth_it=1)
    socket = gcyl("socket", 0.02, 0.05, (0, 0.045, 0), seg=10)
    bulb = gsphere("bulb", 0.055, (0, 0, 0), seg=14)
    return [painted("shade", shade, T((0.15, 0.35, 0.25))), painted("socket", socket, T((0.2, 0.2, 0.2), False)),
            painted("bulb", bulb, T((1.0, 0.9, 0.7), False, 0.5, 6.0))]


def tube_lamp():
    """Luminária fluorescente comprida sobre a bancada (origem no centro do tubo)."""
    housing = gbox("housing", (1.7, 0.03, 0.12), (0, 0.035, 0), bevel=0.008)
    tube = grod("tube", (-0.8, 0, 0), (0.8, 0, 0), 0.028, seg=10)
    caps = [gbox("c", (0.04, 0.06, 0.08), (sx * 0.82, 0.01, 0), bevel=0.006) for sx in (-1, 1)]
    return [painted("housing", [housing] + caps, T((0.85, 0.86, 0.88), False)),
            painted("tube", tube, T((0.9, 1.0, 1.0), False, 0.5, 3.0))]


def wire():
    """Um metro de fio preto, da origem para cima. A cena estica (escala em y) até o teto."""
    return [painted("wire", gcone("wire", 0.007, 0.007, 1.0, (0, 0, 0), seg=6), T((0.1, 0.1, 0.1), False))]


MODELS = {
    "boteco_room": boteco_room, "praia_room": praia_room, "rooftop_room": rooftop_room,
    "boteco_counter": boteco_counter, "counter_cabinet": counter_cabinet,
    "back_counter": back_counter, "shelves": shelves, "deco_bottles": deco_bottles, "menu_board": menu_board,
    "snack_case": snack_case, "napkin_holder": napkin_holder, "peanut_bowl": peanut_bowl,
    "mixer": mixer, "lime_board": lime_board, "radio": radio, "trophy": trophy,
    "stool": stool, "stool_padded": stool_padded,
    "sink": sink, "cash_register": cash_register, "prep_mat": prep_mat, "slot_marker": slot_marker,
    "bulb_lamp": bulb_lamp, "tube_lamp": tube_lamp, "wire": wire,
}

# onde cada peça solta aparece na vitrine (as fixas já vêm no lugar)
SHOWCASE = {
    "menu_board": (-1.2, 2.55, -2.56), "snack_case": (3.45, 1.09, 0.05), "napkin_holder": (1.1, 1.09, 0.3),
    "peanut_bowl": (0.5, 1.09, 0.28), "mixer": (-1.72, 1.0, -2.32), "lime_board": (-1.2, 1.0, -2.22),
    "radio": (0.6, 1.91, -2.45), "trophy": (-2.1, 1.91, -2.45), "stool": (0.8, 0, 0.9), "stool_padded": (-0.8, 0, 0.9),
    "sink": (-3.35, 1.0, -2.22), "cash_register": (2.42, 1.0, -2.32), "prep_mat": (0, 1.09, -0.17),
    "slot_marker": (-0.75, 1.0, -2.17), "bulb_lamp": (0, 2.35, 0.05), "tube_lamp": (-1.0, 3.08, -1.8), "wire": (0, 2.35, 0.05),
}


def build_all(only=None):
    files = common.build_models(MODELS, None, OUT, BLEND_DIR, only)
    if only:
        return files
    # vitrine: o boteco por dentro, com as peças soltas no lugar
    clear_scene()
    for name in MODELS:
        if name in ("praia_room", "rooftop_room", "counter_cabinet"):
            continue
        for o in common.built(MODELS, None, name):
            o.name = "%s__%s" % (name, o.name)
            if name in SHOWCASE:
                o.location = G(*SHOWCASE[name])
            if name == "boteco_room" and o.name.endswith("ceiling"):
                o.hide_set(True)
    common.showcase_camera(0.0, 1.4, 9.0, 3.0)
    common.save_copy(os.path.join(BLEND_DIR, "_vitrine_interior.blend"))
    return files


if not globals().get("PINGUCO_NO_BUILD"):
    result = build_all(globals().get("PINGUCO_ONLY"))
