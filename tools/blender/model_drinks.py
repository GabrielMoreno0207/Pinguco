"""As bebidas do jogo, o copo americano, as guarnições e os salgados: um .glb por modelo em
assets/models/drinks/. Rodar dentro do Blender (pelo MCP ou pelo Text Editor):

    exec(open(r"C:/Pinguco/tools/blender/model_drinks.py", encoding="utf-8").read())

Primeiro vêm os RECIPIENTES (garrafas, jarra, panela, lata, copo), só a forma. Depois, cada
BEBIDA do catálogo do jogo vira um modelo completo: o recipiente pintado com as cores dela
e o rótulo com as pistas do pedido (cor, símbolo e letra). O catálogo vem de
tools/blender/data/game_data.json (gravado por tools/godot/dump_blender_data.gd).
"""
import importlib
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = r"C:/Pinguco"
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
import common
importlib.reload(common)
from common import (lathe, loft, tube, box, join, export_glb, clear_scene, TAU, T, GL, FL, dark, light, painted, Kit,
                    G, mesh, gbox, gsphere, gcone, gtorus, gflat, gmove)

OUT = os.path.join(ROOT, "assets", "models", "drinks")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "drinks")


def knurl(z0, z1, amp, count):
    """Serrilhado vertical entre z0 e z1 (tampas de rosca, tampinha)."""
    def f(r, z, th):
        if z0 <= z <= z1:
            return r + amp * max(0.0, math.cos(count * th)) ** 2
        return r
    return f


def faceted(z0, z1, sides, fade=0.004):
    """Seção poligonal (gomos) entre z0 e z1, suavizando nas pontas."""
    def f(r, z, th):
        if z <= z0 - fade or z >= z1 + fade:
            return r
        w = 1.0
        if z < z0:
            w = (z - (z0 - fade)) / fade
        elif z > z1:
            w = ((z1 + fade) - z) / fade
        seg = TAU / sides
        poly = math.cos(math.pi / sides) / math.cos((th % seg) - math.pi / sides)
        return r * (1.0 + (poly - 1.0) * w)
    return f


# ------------------------------------------------------------------ garrafas
# Estilo do jogo: cartum. Silhuetas gordinhas e exageradas, peças grossas, poucos detalhes
# grandes (que aguentam o contorno preto do toon) em vez de muitos detalhes miúdos.
# O trecho do rótulo de cada garrafa mantém o raio que o Godot espera.

def longneck():
    # barriguinha embaixo, ombro redondo, gargalo grosso e lábio de anel bem marcado
    glass = lathe("glass", [(0, 0.006), (0.03, 0.002), (0.042, 0.0), (0.0485, 0.006), (0.049, 0.02),
                            (0.0465, 0.042), (0.046, 0.06), (0.046, 0.15), (0.0468, 0.172), (0.044, 0.2),
                            (0.032, 0.228), (0.0235, 0.25), (0.0215, 0.27), (0.0215, 0.3), (0.0215, 0.3),
                            (0.026, 0.302), (0.0265, 0.313), (0.024, 0.318), (0.021, 0.319), (0, 0.319)], seg=40)
    liquid = lathe("liquid", [(0, 0.009), (0.042, 0.007), (0.0455, 0.02), (0.0435, 0.045), (0.0432, 0.17),
                              (0.04, 0.198), (0.029, 0.226), (0.02, 0.25), (0.018, 0.268), (0, 0.268)], seg=32)
    # tampinha gorda com 8 dentes bem visíveis
    def crimp(r, z, th):
        if z < 0.334:
            return r + 0.0028 * max(0.0, math.cos(8 * th)) ** 2
        return r
    cap = lathe("cap", [(0, 0.309), (0.025, 0.309), (0.025, 0.309), (0.0268, 0.3105), (0.0272, 0.316),
                        (0.0272, 0.331), (0.025, 0.3375), (0.019, 0.3395), (0, 0.34)],
                seg=48, rfunc=crimp, split_deg=60)
    return [glass, liquid, cap]


def cachaca():
    # garrafa barriguda com pescoço de anéis e rolha cogumelo enorme
    glass = lathe("glass", [(0, 0.008), (0.04, 0.002), (0.056, 0.0), (0.0625, 0.008), (0.063, 0.022),
                            (0.058, 0.045), (0.057, 0.06), (0.057, 0.2), (0.0585, 0.222), (0.054, 0.252),
                            (0.04, 0.276), (0.0275, 0.295), (0.024, 0.315), (0.024, 0.36), (0.024, 0.36),
                            (0.0285, 0.362), (0.029, 0.372), (0.0255, 0.376), (0, 0.376)], seg=40)
    liquid = lathe("liquid", [(0, 0.011), (0.057, 0.009), (0.0595, 0.022), (0.0545, 0.045), (0.054, 0.21),
                              (0, 0.21)], seg=32)
    cork = lathe("cork", [(0, 0.366), (0.02, 0.366), (0.02, 0.384), (0.02, 0.384), (0.029, 0.386),
                          (0.032, 0.395), (0.032, 0.41), (0.028, 0.418), (0, 0.42)], seg=32)
    # lacre: três voltas grossas de barbante
    twine = [(0.0, 0.322)]
    for i in range(3):
        z = 0.326 + i * 0.011
        twine += [(0.0245, z - 0.004), (0.0285, z), (0.0245, z + 0.004)]
    twine.append((0.0, 0.352))
    seal = lathe("seal", twine, seg=32, smooth_it=2)
    return [glass, liquid, cork, seal]


def tequila():
    # atarracada, saia larga na base, ombro reto e rolha de madeira hexagonal gigante
    glass = lathe("glass", [(0, 0.01), (0.05, 0.004), (0.068, 0.0), (0.071, 0.008), (0.069, 0.02),
                            (0.059, 0.036), (0.057, 0.05), (0.057, 0.185), (0.0585, 0.198), (0.054, 0.208),
                            (0.036, 0.215), (0.0265, 0.222), (0.025, 0.25), (0.0275, 0.252), (0, 0.252)], seg=40)
    liquid = lathe("liquid", [(0, 0.013), (0.064, 0.011), (0.064, 0.02), (0.055, 0.036), (0.054, 0.19),
                              (0, 0.19)], seg=32)
    stopper = lathe("stopper", [(0, 0.246), (0.036, 0.246), (0.036, 0.246), (0.04, 0.25), (0.041, 0.262),
                                (0.041, 0.288), (0.038, 0.298), (0.028, 0.304), (0, 0.305)],
                    seg=48, rfunc=faceted(0.247, 0.302, 6, 0.001), split_deg=25)
    return [glass, liquid, stopper]


def jurubeba():
    # ombro caído e gargalo comprido, tampa de rosca grandona de 12 gomos
    glass = lathe("glass", [(0, 0.008), (0.04, 0.002), (0.054, 0.0), (0.059, 0.008), (0.059, 0.022),
                            (0.0572, 0.045), (0.057, 0.06), (0.057, 0.19), (0.0565, 0.212), (0.05, 0.238),
                            (0.037, 0.265), (0.027, 0.29), (0.0235, 0.32), (0.0235, 0.36), (0, 0.36)], seg=40)
    liquid = lathe("liquid", [(0, 0.011), (0.054, 0.009), (0.0555, 0.022), (0.054, 0.045), (0.054, 0.21),
                              (0, 0.21)], seg=32)
    cap = lathe("cap", [(0, 0.35), (0.026, 0.35), (0.026, 0.35), (0.0285, 0.352), (0.029, 0.358),
                        (0.029, 0.395), (0.027, 0.401), (0.02, 0.403), (0, 0.4035)],
                seg=48, rfunc=knurl(0.356, 0.397, 0.0022, 12), split_deg=60)
    return [glass, liquid, cap]


def wine():
    # bordalesa de ombro alto, fundo com cava e cápsula gordinha com friso
    glass = lathe("glass", [(0, 0.035), (0.014, 0.031), (0.028, 0.017), (0.038, 0.004), (0.046, 0.0),
                            (0.053, 0.005), (0.054, 0.02), (0.052, 0.04), (0.052, 0.2), (0.0535, 0.222),
                            (0.05, 0.245), (0.036, 0.264), (0.0245, 0.28), (0.0205, 0.3), (0.02, 0.37),
                            (0.023, 0.373), (0.023, 0.38), (0, 0.38)], seg=40)
    foil = lathe("foil", [(0, 0.315), (0.022, 0.315), (0.022, 0.315), (0.0245, 0.318), (0.0245, 0.326),
                          (0.0235, 0.33), (0.0235, 0.33), (0.0238, 0.383), (0.0225, 0.39), (0.018, 0.393),
                          (0, 0.3935)], seg=40)
    trim = lathe("trim", [(0, 0.3325), (0.0255, 0.3325), (0.0262, 0.336), (0.0262, 0.341), (0.0255, 0.3445),
                          (0, 0.3445)], seg=40)
    return [glass, foil, trim]


def _square(rings, top):
    glass = loft("glass", rings, n=6)
    liquid = loft("liquid", [(0.014, 0.0455, 0.033, 0.008), (0.172, 0.0455, 0.033, 0.008)], n=4)
    return [glass, liquid, top]


def whisky():
    # decanter quadradão de ombro largo e a clássica rolha de bola
    rings = [(0.0, 0.047, 0.0345, 0.01), (0.004, 0.051, 0.0385, 0.012), (0.014, 0.0505, 0.0378, 0.012),
             (0.198, 0.0505, 0.0378, 0.012), (0.206, 0.051, 0.0385, 0.014), (0.214, 0.045, 0.034, 0.018),
             (0.222, 0.032, 0.027, 0.0215), (0.228, 0.0235, 0.0235, 0.0234), (0.25, 0.0225, 0.0225, 0.0224),
             (0.253, 0.0275, 0.0275, 0.0274), (0.26, 0.0275, 0.0275, 0.0274)]
    stem = lathe("s", [(0, 0.252), (0.016, 0.252), (0.016, 0.272), (0, 0.272)], seg=24, smooth_it=0)
    ball = lathe("b", [(0, 0.27)] + [(0.034 * math.sin(a), 0.304 - 0.034 * math.cos(a))
                                     for a in [i * math.pi / 12 for i in range(1, 12)]] + [(0, 0.338)],
                 seg=32, smooth_it=0)
    stopper = join("stopper", [stem, ball])
    return _square(rings, stopper)


def gin():
    # garrafa de cantos fofos, ombro arredondado e tampa prateada de 12 gomos
    rings = [(0.0, 0.047, 0.035, 0.012), (0.005, 0.0505, 0.038, 0.014), (0.016, 0.0502, 0.0378, 0.014),
             (0.188, 0.0502, 0.0378, 0.014), (0.202, 0.048, 0.036, 0.02), (0.216, 0.038, 0.031, 0.026),
             (0.226, 0.028, 0.026, 0.0259), (0.234, 0.0225, 0.0225, 0.0224), (0.262, 0.0225, 0.0225, 0.0224),
             (0.265, 0.0255, 0.0255, 0.0254), (0.27, 0.0255, 0.0255, 0.0254)]
    cap = lathe("cap", [(0, 0.262), (0.0285, 0.262), (0.0285, 0.262), (0.03, 0.266), (0.03, 0.302),
                        (0.0282, 0.308), (0.021, 0.3105), (0, 0.311)],
                seg=48, rfunc=knurl(0.268, 0.3, 0.0022, 12), split_deg=60)
    return _square(rings, cap)


# ------------------------------------------------------------------ jarra, panela, lata

def jar():
    # jarra pançuda, bico bem puxado e alça grossa
    def spout(r, z, th):
        bump = max(0.0, math.cos(th)) ** 4
        if z > 0.185:
            t = (z - 0.185) / 0.06
            return r + 0.03 * bump * t * t, z + 0.012 * bump * t * t
        return r
    # parede de fora e parede de dentro separadas: o contorno toon só vai na de fora
    # (na de dentro ele cresceria para o meio da jarra e taparia a guarnição)
    glass = lathe("glass", [(0, 0.005), (0.062, 0.001), (0.075, 0.0), (0.081, 0.008), (0.083, 0.03),
                            (0.0852, 0.06), (0.0852, 0.12), (0.084, 0.165), (0.084, 0.19), (0.091, 0.228),
                            (0.095, 0.24), (0.0935, 0.245), (0.0895, 0.244)], seg=48, rfunc=spout)
    inner = lathe("inner", [(0.0895, 0.244), (0.0855, 0.235), (0.08, 0.195),
                            (0.0805, 0.165), (0.0815, 0.12), (0.0815, 0.06), (0.079, 0.03), (0.075, 0.014),
                            (0.06, 0.011), (0, 0.011)], seg=48, rfunc=spout)
    handle = tube("handle", [(-0.083, 0, 0.215), (-0.13, 0, 0.215), (-0.15, 0, 0.165), (-0.14, 0, 0.075),
                             (-0.084, 0, 0.05)], 0.012, seg=12, resolution=10)
    glass = join("glass", [glass, handle])
    liquid = lathe("liquid", [(0, 0.013), (0.072, 0.013), (0.078, 0.03), (0.08, 0.06), (0.08, 0.12),
                              (0.0785, 0.165), (0.0775, 0.18), (0, 0.18)], seg=40)
    return [glass, inner, liquid]


def pot():
    # panelão de alumínio com borda enrolada gorda, alças grossas e fogareiro robusto
    body = lathe("pot", [(0, 0.035), (0.08, 0.035), (0.094, 0.04), (0.099, 0.055), (0.099, 0.15),
                         (0.1, 0.16), (0.105, 0.165), (0.106, 0.171), (0.101, 0.175), (0.096, 0.17)], seg=48)
    inner = lathe("inner", [(0.096, 0.17), (0.0955, 0.055), (0.09, 0.044), (0.08, 0.04), (0, 0.04)], seg=48)
    handles = []
    for s in (1, -1):
        handles.append(tube("h", [(s * 0.095, -0.03, 0.155), (s * 0.135, -0.032, 0.16), (s * 0.152, 0, 0.162),
                                  (s * 0.135, 0.032, 0.16), (s * 0.095, 0.03, 0.155)], 0.011, seg=12))
    handle = join("handle", handles)
    base = lathe("b", [(0, 0), (0.104, 0), (0.11, 0.006), (0.11, 0.022), (0.104, 0.03), (0.064, 0.031),
                       (0.064, 0.031), (0.06, 0.026), (0, 0.026)], seg=40)
    arms = []
    for i in range(4):
        a = i * TAU / 4 + TAU / 8
        o = box("arm", (0.075, 0.014, 0.014), (0, 0, 0), bevel=0.004)
        o.location = (math.cos(a) * 0.072, math.sin(a) * 0.072, 0.034)
        o.rotation_euler = (0, 0, a)
        arms.append(o)
    burner = join("burner", [base] + arms)
    ladle_bowl = lathe("lb", [(0, -0.026), (0.019, -0.02), (0.029, -0.007), (0.03, 0.0), (0.027, 0.0),
                              (0.025, -0.006), (0.017, -0.016), (0, -0.021)], seg=24)
    ladle_bowl.location = (-0.03, 0.01, 0.15)
    ladle_handle = tube("lh", [(-0.03, 0.01, 0.152), (-0.06, 0.01, 0.2), (-0.095, 0.01, 0.27),
                               (-0.115, 0.01, 0.302), (-0.13, 0.01, 0.296)], 0.0075, seg=10)
    ladle = join("ladle", [ladle_bowl, ladle_handle])
    return [body, inner, handle, burner, ladle]


def can():
    # latinha gordinha com pescoço curto e anel grande
    body = lathe("can", [(0.0405, 0.014), (0.0412, 0.022), (0.0412, 0.134), (0.0405, 0.142)], seg=40, smooth_it=1)
    bottom = lathe("m1", [(0, 0.007), (0.026, 0.002), (0.034, 0), (0.039, 0.004), (0.0405, 0.014)], seg=40)
    top = lathe("m2", [(0.0405, 0.142), (0.038, 0.149), (0.0345, 0.153), (0.0345, 0.155), (0.0358, 0.158),
                       (0.0345, 0.161), (0.0315, 0.1585), (0.0305, 0.1545), (0, 0.1545)], seg=40)
    metal = join("metal", [bottom, top])
    plate = loft("p", [(0.1546, 0.0085, 0.0135, 0.0075), (0.1562, 0.0085, 0.0135, 0.0075)], n=4)
    plate.location = (0, -0.009, 0)
    rivet = lathe("r", [(0, 0.1545), (0.0035, 0.1545), (0.003, 0.158), (0, 0.1585)], seg=12, smooth_it=1)
    ring = tube("ring", [(-0.0055, -0.013, 0.1562), (-0.0055, -0.0205, 0.1562), (0, -0.0225, 0.1562),
                         (0.0055, -0.0205, 0.1562), (0.0055, -0.013, 0.1562)], 0.0018, seg=6)
    tab = join("tab", [plate, rivet, ring])
    return [body, metal, tab]


# ------------------------------------------------------------------ copo americano

def copo():
    # fundão grosso, 10 gomos largos e boca com faixa lisa e borda gordinha
    cup = lathe("cup", [(0, 0), (0.03, 0), (0.0325, 0.003), (0.033, 0.013), (0.0315, 0.017),
                        (0.0315, 0.021), (0.034, 0.06), (0.037, 0.092), (0.0378, 0.097), (0.04, 0.105),
                        (0.041, 0.11), (0.0398, 0.1135), (0.0372, 0.112), (0.0362, 0.1), (0.0342, 0.094),
                        (0.0322, 0.06), (0.0292, 0.021), (0.0275, 0.017), (0, 0.017)],
                seg=60, rfunc=faceted(0.024, 0.09, 10, 0.003), split_deg=14)
    liquid = lathe("liquid", [(0, 0), (0.0285, 0), (0.0328, 0.076), (0.0336, 0.085), (0, 0.085)],
                   seg=60, rfunc=faceted(0.006, 0.074, 10, 0.003), split_deg=14, smooth_it=1)
    return [cup, liquid]


VESSELS = {
    "longneck": longneck, "cachaca": cachaca, "tequila": tequila, "jurubeba": jurubeba,
    "wine": wine, "whisky": whisky, "gin": gin, "jar": jar, "pot": pot, "can": can, "copo": copo,
}

# =================================================================== bebidas completas
# Cada bebida do jogo é um modelo: o recipiente (funções acima) pintado com as cores dela,
# mais o rótulo com as pistas do pedido (faixa na cor, medalhão com o símbolo e a letra),
# o brilho do vidro, as gotas de gelada e a guarnição. Os dados vêm do jogo
# (tools/blender/data/game_data.json, gravado por tools/godot/dump_blender_data.gd), para
# o rótulo ser sempre igual à ficha que aparece na tela.
# Daqui para baixo as medidas são escritas como no Godot (y para cima, frente em +z).

DATA = json.load(open(os.path.join(ROOT, "tools", "blender", "data", "game_data.json"), encoding="utf-8"))
BEVS = {b["id"]: b for b in DATA["beverages"]}
INK = tuple(DATA["colors"]["ink"])
PAPER = tuple(DATA["colors"]["paper"])
FONT_PATH = os.path.join(ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
ALU = (0.75, 0.76, 0.8)
ICE = GL((0.85, 0.97, 1.0), 0.6)


def lum(c):
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def accent(bev):
    c = tuple(bev["color"])
    return c if lum(c) < 0.8 else dark(c, 0.35)


def disc(name, r, h, center, seg=20):
    """Cilindro de pé com o centro em `center` (como o CylinderMesh do Godot)."""
    return gcone(name, r, r, h, (center[0], center[1] - h / 2, center[2]), seg=seg)


def rod_at(name, r, h, pos, euler=(0, 0, 0), seg=6, r_top=None):
    """Cilindro centrado em `pos` e girado (canudos, paus de canela, rodelas)."""
    o = gcone(name, r, r if r_top is None else r_top, h, (0, -h / 2, 0), seg=seg)
    gmove(o, pos, euler)
    return o


def cube_at(name, size, pos, euler=(0, 0, 0), bevel=0.0):
    o = gbox(name, size, (0, 0, 0), bevel)
    if bevel > 0:
        o = common.to_mesh_applied(o)
    gmove(o, pos, euler)
    return o


def ball(name, r, pos, scale=(1, 1, 1), euler=(0, 0, 0), seg=10):
    o = gsphere(name, r, (0, 0, 0), seg=seg)
    o.scale = (1, 1, 1)
    gmove(o, pos, euler, scale)
    return o


# ------------------------------------------------------------------ letra (fonte do jogo)

def letter(kit, bev, pos, r, euler=(0, 0, 0)):
    """A letra da bebida na fonte do jogo, com contorno escuro (antes era um Label3D)."""
    font = next((f for f in bpy.data.fonts if os.path.basename(f.filepath) == os.path.basename(FONT_PATH)), None)
    if font is None:
        font = bpy.data.fonts.load(FONT_PATH)

    def text(offset):
        cu = bpy.data.curves.new("txt", "FONT")
        cu.body = bev["letter"]
        cu.font = font
        cu.size = 1.0
        cu.offset = offset
        cu.resolution_u = 4
        obj = bpy.data.objects.new("txt", cu)
        bpy.context.scene.collection.objects.link(obj)
        return common.to_mesh(obj)

    fill, edge = text(0.0), text(0.075)
    xs = [v.co.x for v in fill.data.vertices]
    ys = [v.co.y for v in fill.data.vertices]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    k = (1.5 * r) / (max(ys) - min(ys))
    for o, z in ((edge, 0.0), (fill, 0.0008)):
        for v in o.data.vertices:  # do plano xy do Blender para o plano xy do Godot (frente em +z)
            v.co = G((v.co.x - cx) * k, (v.co.y - cy) * k, z)
        for p in o.data.polygons:
            p.use_smooth = False
        gmove(o, pos, euler)
    kit.add("letter_edge", FL(INK), edge)
    kit.add("letter", FL(accent(bev)), fill)


# ------------------------------------------------------------------ medalhão e rótulos

def badge(kit, bev, pos, r, euler=(0, 0, 0)):
    """Medalhão: disco na cor da bebida com o símbolo claro e borda escura."""
    sym = DATA["symbols"][bev["symbol"]]
    s = r * 0.72

    def flat_disc(rad, z):
        return gflat("d", [(math.cos(i * TAU / 24) * rad, math.sin(i * TAU / 24) * rad) for i in range(24)], 1.0, (0, 0, z))

    layers = [("badge_ring", FL(INK), flat_disc(r * 1.12, 0.0)), ("badge", FL(tuple(bev["color"])), flat_disc(r, 0.0006)),
              ("symbol_edge", FL(INK), gflat("e", sym["outline"], s, (0, 0, 0.0012))),
              ("symbol", FL(PAPER), gflat("s", sym["fill"], s, (0, 0, 0.0018)))]
    for role, key, o in layers:
        gmove(o, pos, euler)
        kit.add(role, key, o)


def _wrap(objs, R, step=0.0025):
    """Enrola no cilindro de raio R peças montadas de frente (x do Godot = distância ao
    longo da curva a partir da frente, z = altura acima do vidro). Antes corta a peça em
    fatias finas, para ela acompanhar a curva sem afundar."""
    for o in objs:
        o.data.transform(o.matrix_basis)
        o.matrix_basis = Matrix()
        bm = bmesh.new()
        bm.from_mesh(o.data)
        xs = [v.co.x for v in bm.verts]
        x = min(xs) + step
        while x < max(xs):
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(x, 0, 0), plane_no=(1, 0, 0))
            x += step
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        for v in bm.verts:
            gx, gy, gz = v.co.x, v.co.z, -v.co.y
            th, r = gx / R, R + gz
            v.co = G(math.sin(th) * r, gy, math.cos(th) * r)
        bm.to_mesh(o.data)
        bm.free()
    return objs


def _rrect(w, h, rc, n=4):
    """Retângulo de cantos redondos (pontos no plano, centrado no zero)."""
    pts = []
    for cx, cy, a0 in ((w / 2 - rc, h / 2 - rc, 0.0), (-w / 2 + rc, h / 2 - rc, 0.5), (-w / 2 + rc, -h / 2 + rc, 1.0),
                       (w / 2 - rc, -h / 2 + rc, 1.5)):
        for i in range(n + 1):
            a = (a0 + 0.5 * i / n) * math.pi
            pts.append((cx + math.cos(a) * rc, cy + math.sin(a) * rc))
    return pts


def _face(kit, bev, y, br, z=0.0):
    """A frente do rótulo, montada reta (x = 0 é o meio): plaquinha clara com contorno na
    cor da bebida, o medalhão com o símbolo e a letra ao lado. Devolve as peças para o
    rótulo enrolar (garrafa redonda) ou deixar chapado (garrafa quadrada)."""
    pieces = []
    c = tuple(bev["color"])
    w, h = br * 5.2, br * 2.8
    for role, key, ww, hh, dz in (("label_frame", FL(accent(bev)), w + br * 0.28, h + br * 0.28, 0.0002),
                                  ("label_panel", FL(light(c, 0.82)), w, h, 0.0007)):
        o = gflat("p", _rrect(ww, hh, br * 0.55), 1.0, (0, y, z + dz))
        kit.add(role, key, o)
        pieces.append(o)
    bx, lx = -w / 2 + br * 1.4, w / 2 - br * 1.2
    badge(kit, bev, (bx, y, z + 0.0012), br)
    letter(kit, bev, (lx, y, z + 0.0016), br * 1.1)
    for role in ("badge_ring", "badge", "symbol_edge", "symbol", "letter_edge", "letter"):
        pieces.append(kit.roles[role][1][-1])
    return pieces


def _bands(kit, bev, radius, y, h):
    """Faixas da borda: listra grossa na cor da bebida, filete fino logo dentro e um
    contorno escuro bem na beirada (de cima e de baixo)."""
    for sgn in (1, -1):
        kit.add("label_stripe", T(accent(bev), False), disc("st", radius + 0.0007, h * 0.14, (0, y + sgn * h * 0.43, 0), 32))
        kit.add("label_stripe", T(accent(bev), False), disc("fi", radius + 0.0007, h * 0.025, (0, y + sgn * h * 0.315, 0), 32))
        kit.add("label_edge", T(INK, False), disc("ed", radius + 0.0011, h * 0.03, (0, y + sgn * h * 0.5, 0), 32))


def round_label(kit, bev, radius, y, h, band=True, paper=None):
    """Rótulo de garrafa redonda: faixa de papel com bordas na cor da bebida e, na frente,
    a plaquinha com o medalhão e a letra ENROLADA na garrafa (lê-se de frente inteira)."""
    if band:
        kit.add("label", T(paper or PAPER, False), disc("paper", radius, h, (0, y, 0), 32))
        _bands(kit, bev, radius, y, h)
    br = min(h * 0.19, radius * 0.3)
    _wrap(_face(kit, bev, y, br, 0.0012), radius)


def flat_label(kit, bev, pos, size):
    """Rótulo chapado (garrafa quadrada): papel com as mesmas bordas e a mesma plaquinha."""
    w, h = size
    kit.add("label", T(PAPER, False), cube_at("paper", (w, h, 0.002), pos))
    for sgn in (1, -1):
        kit.add("label_stripe", T(accent(bev), False), cube_at("st", (w, h * 0.14, 0.0026), (pos[0], pos[1] + sgn * h * 0.43, pos[2])))
        kit.add("label_stripe", T(accent(bev), False), cube_at("fi", (w, h * 0.025, 0.0026), (pos[0], pos[1] + sgn * h * 0.315, pos[2])))
        kit.add("label_edge", T(INK, False), cube_at("ed", (w + 0.001, h * 0.03, 0.003), (pos[0], pos[1] + sgn * h * 0.5, pos[2])))
    br = min(h * 0.19, w * 0.17)
    gmove(_face(kit, bev, 0.0, br, 0.0012), (pos[0], pos[1], pos[2] + 0.001))


def stand_sign(kit, bev, pos, s=1.0):
    """Plaquinha de pé (panela e pratos): papel inclinado com o medalhão e a letra."""
    tilt = (-0.25, 0, 0)
    board = cube_at("board", (0.11 * s, 0.065 * s, 0.006 * s), (pos[0], pos[1] + 0.04 * s, pos[2]), tilt, bevel=0.002 * s)
    kit.add("sign", T(PAPER), board)
    kit.add("label_stripe", T(accent(bev), False),
            cube_at("st", (0.11 * s, 0.008 * s, 0.007 * s), (pos[0], pos[1] + 0.07 * s, pos[2] - 0.007 * s), tilt))
    badge(kit, bev, (pos[0] - 0.025 * s, pos[1] + 0.04 * s, pos[2] + 0.009 * s), 0.024 * s, tilt)
    letter(kit, bev, (pos[0] + 0.028 * s, pos[1] + 0.04 * s, pos[2] + 0.01 * s), 0.024 * s, tilt)


# ------------------------------------------------------------------ brilho e gotas

def shine(kit, surface, y0, y1, angle=-0.75, side_off=0.0):
    """Reflexo de vidro acima do rótulo: uma faixa clara em forma de folha colada na
    superfície (acompanha ombro e gargalo), um pontinho de luz logo acima e um reflexo
    fraco do outro lado. `surface` é a peça de vidro (ainda no lugar, sem girar)."""
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromObject(surface, bpy.context.evaluated_depsgraph_get())

    def strip(ang, off, a, b, width):
        d = Vector((math.sin(ang), 0.0, math.cos(ang)))
        side = Vector((d.z, 0.0, -d.x))
        n = max(3, math.ceil((b - a) / 0.008))
        pts = []
        for i in range(n + 1):
            t = i / n
            o = side * off + d * 0.6 + Vector((0.0, a + (b - a) * t, 0.0))
            hit = bvh.ray_cast(G(*o), -G(*d))
            if hit[0] is None:
                pts.append(None)
                continue
            w = width * math.sin(math.pi * min(max(t, 0.03), 0.97)) ** 0.6
            pts.append((o - d * (hit[3] - 0.0012), w))
        verts, faces = [], []
        for i in range(n):
            if pts[i] is None or pts[i + 1] is None:
                continue
            (p, wp), (q, wq) = pts[i], pts[i + 1]
            if abs((q - p).dot(d)) > 0.012:  # degrau (lábio, anel do gargalo): não liga
                continue
            base = len(verts)
            verts += [tuple(p - side * wp), tuple(p + side * wp), tuple(q + side * wq), tuple(q - side * wq)]
            faces.append((base, base + 1, base + 2, base + 3))
        return mesh("shine", verts, faces, split=None) if faces else None

    kit.add("fx_shine", FL((1, 1, 1), 0.55), strip(angle, side_off, y0, y1, 0.0045),
            strip(angle, side_off, y1 + 0.012, y1 + 0.03, 0.004))
    if side_off == 0.0:
        kit.add("fx_shine_soft", FL((1, 1, 1), 0.22),
                strip(angle + 1.5, 0.0, y0 + (y1 - y0) * 0.1, y0 + (y1 - y0) * 0.55, 0.003))


def droplets(kit, radius, y0, y1):
    """Gotinhas de condensação (bebida gelada)."""
    for i in range(9):
        a = -1.3 + i * 0.6 + math.sin(i * 3.1) * 0.15
        y = y0 + (y1 - y0) * math.fmod(i * 0.618, 1.0)
        r = 0.0025 + math.fmod(i * 0.37, 1.0) * 0.002
        kit.add("fx_drops", GL((0.8, 0.92, 1.0), 0.4),
                ball("d", r, (math.sin(a) * (radius + r * 0.4), y, math.cos(a) * (radius + r * 0.4)), (1, 1.3, 1), seg=6))


# ------------------------------------------------------------------ guarnições

def lime_wheel(kit, pos, r, euler=(0, 0, 0), scale=(1, 1, 1)):
    """Rodela de limão: casca, parte branca, polpa e os gomos."""
    parts = [("lime_rind", (0.3, 0.65, 0.12), disc("r", r, 0.006, (0, 0, 0), 14)),
             ("lime_pith", (0.95, 0.97, 0.8), disc("p", r * 0.84, 0.0065, (0, 0, 0), 14)),
             ("lime_pulp", (0.62, 0.88, 0.3), disc("u", r * 0.76, 0.007, (0, 0, 0), 14))]
    for k in range(4):
        parts.append(("lime_pith", (0.95, 0.97, 0.8), cube_at("s", (r * 1.5, 0.0072, 0.0015), (0, 0, 0), (0, k * math.pi / 4, 0))))
    for role, col, o in parts:
        gmove(o, pos, euler, scale)
        kit.add(role, T(col, False), o)


def strawberry(kit, pos, r):
    kit.add("berry", T((0.88, 0.1, 0.2), False), ball("b", r, pos, (1.0, 1.15, 1.0), seg=10))
    for k in range(5):
        a = k * TAU / 5
        kit.add("berry_leaf", T((0.2, 0.6, 0.2), False),
                ball("l", r * 0.5, (pos[0] + math.cos(a) * r * 0.5, pos[1] + r * 1.05, pos[2] + math.sin(a) * r * 0.5),
                     (1.0, 0.3, 0.5), (0, -a, 0), seg=6))
    for k in range(6):
        a = k * 2.2
        kit.add("berry_seed", T((1.0, 0.9, 0.4), False),
                ball("s", r * 0.12, (pos[0] + math.cos(a) * r * 0.98, pos[1] + math.sin(k * 1.3) * r * 0.5,
                                     pos[2] + math.sin(a) * r * 0.98), seg=4))


def ice(kit, pos, size, seed):
    kit.add("ice", ICE, cube_at("ice", (size, size, size), pos, (0.4 * seed, 0.7 * seed + 0.3, 0.2 * seed), bevel=size * 0.12))


# ------------------------------------------------------------------ salgados

COX_PROF = [(0.0, 0.0), (0.036, 0.0), (0.047, 0.012), (0.048, 0.03), (0.04, 0.055), (0.026, 0.08), (0.013, 0.1),
            (0.006, 0.112), (0.0, 0.116)]


def _radius_on(prof, y):
    for i in range(1, len(prof)):
        if prof[i][1] >= y:
            a, b = prof[i - 1], prof[i]
            return a[0] + (b[0] - a[0]) * (y - a[1]) / max(b[1] - a[1], 0.0001)
    return prof[-1][0]


def snack(kit, bev, pos=(0, 0, 0), yaw=0.0):
    """Só o salgado (sem prato): vai na estufa, no pratinho e na mão do freguês."""
    col = tuple(bev["color"])
    made = []
    if bev["symbol"] == "coxinha":
        # gota gorducha com bico torto, empanada, com farelo e uma pontinha de recheio
        body = lathe("body", COX_PROF, seg=16, smooth_it=1)
        gmove(body, (0, 0, 0), (0, 0, 0.08))
        made.append(("snack", T(col, True, 0.9), body))
        for i in range(16):
            a = i * 2.4
            y = 0.008 + (i % 6) * 0.015
            r = _radius_on(COX_PROF, y)
            made.append(("crumb_a" if i % 2 == 0 else "crumb_b", T(dark(col, 0.3 if i % 2 == 0 else 0.15), False),
                         ball("c", 0.0055, (math.cos(a) * r, y, math.sin(a) * r), seg=4)))
        made.append(("filling", T((0.98, 0.9, 0.6), False), ball("f", 0.012, (0.02, 0.045, -0.034), (1, 1, 0.4), seg=6)))
    else:
        # pastel: travesseirinho estufado, borda com marca de garfo e bolhas de fritura
        made.append(("snack", T(col), ball("body", 0.06, (0, 0.017, 0), (1.05, 0.28, 0.65), seg=14)))
        made.append(("snack_edge", T(dark(col, 0.08), False), cube_at("e", (0.135, 0.006, 0.09), (0, 0.006, 0), bevel=0.002)))
        for i in range(9):
            for z in (-0.042, 0.042):
                made.append(("crumb_a", T(dark(col, 0.3), False), cube_at("m", (0.004, 0.008, 0.01), (-0.06 + i * 0.015, 0.008, z))))
        for i in range(5):
            a = i * 1.7
            made.append(("crumb_b", T(light(col, 0.15), False),
                         ball("b", 0.007, (math.cos(a) * 0.035, 0.03, math.sin(a) * 0.018), (1, 0.5, 1), seg=6)))
    for role, key, o in made:
        gmove(o, pos, (0, yaw, 0))
        kit.add(role, key, o)


# ------------------------------------------------------------------ recipientes pintados

def _take(kit, parts, table):
    """Põe no kit as peças de um recipiente (o papel é o nome do objeto). None = não usa."""
    by_role = {}
    for o in parts:
        role = o.name.split(".")[0]
        if table.get(role) is None:
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        by_role[role] = kit.add(role, table[role], o)
    return by_role


def _longneck(kit, bev):
    bc, c = tuple(bev["bottle_color"]), tuple(bev["color"])
    clear = lum(bc) > 0.6
    cap = (0.2, 0.45, 0.95) if bev["id"] == "agua" else (0.88, 0.72, 0.2)
    p = _take(kit, longneck(), {"glass": GL(bc, 0.45 if clear else 0.88, True),
                                "liquid": T(c, False, 0.2) if clear else None, "cap": T(cap, True, 0.3)})
    kit.add("neck_label", T(dark(c, 0.15), False), gcone("n", 0.024, 0.021, 0.03, (0, 0.255, 0), seg=24))
    round_label(kit, bev, 0.048, 0.095, 0.1)
    shine(kit, p["glass"], 0.15, 0.225)
    if bev["station"] == "fridge":
        droplets(kit, 0.047, 0.02, 0.2)


def _bottle(kit, bev):
    # três garrafas com o mesmo corpo de rótulo: pinga (rolha e barbante), tequila (base
    # pesada e rolha de madeira facetada) e jurubeba (ombro caído e tampa de rosca)
    bc, c = tuple(bev["bottle_color"]), tuple(bev["color"])
    fn = {"tequila": tequila, "jurubeba": jurubeba}.get(bev["id"], cachaca)
    p = _take(kit, fn(), {"glass": GL(bc, 0.55, True), "liquid": GL(c, 0.75, prio=-1) if lum(c) > 0.85 else T(c, False, 0.2),
                          "stopper": T((0.45, 0.26, 0.12), True, 0.6), "cap": T((0.85, 0.7, 0.25), True, 0.3),
                          "cork": T((0.72, 0.5, 0.3), True, 0.9), "seal": T(dark(c, 0.35), False, 0.9)})
    round_label(kit, bev, 0.059, 0.115, 0.13)
    shine(kit, p["glass"], 0.185, 0.245)


def _wine(kit, bev):
    p = _take(kit, wine(), {"glass": GL(tuple(bev["bottle_color"]), 0.92, True), "foil": T((0.6, 0.06, 0.12), True, 0.35),
                            "trim": T((0.9, 0.75, 0.3), False, 0.3)})
    round_label(kit, bev, 0.054, 0.11, 0.11)
    shine(kit, p["glass"], 0.17, 0.25)


def _square_bottle(kit, bev):
    # whisky: decanter de ombro reto e rolha de madeira; gin: cantos macios e tampa prateada
    p = _take(kit, (gin if bev["id"] == "gin" else whisky)(),
              {"glass": GL(tuple(bev["bottle_color"]), 0.5, True), "liquid": T(tuple(bev["color"]), False, 0.15),
               "cap": T((0.85, 0.85, 0.88), True, 0.25), "stopper": T((0.3, 0.17, 0.08), True, 0.6)})
    flat_label(kit, bev, (0, 0.1, 0.0385), (0.085, 0.09))
    shine(kit, p["glass"], 0.15, 0.19, 0.0, -0.022)


def _jar(kit, bev):
    c = tuple(bev["color"])
    p = _take(kit, jar(), {"glass": GL((0.9, 1, 1), 0.22, True), "inner": GL((0.9, 1, 1), 0.22, prio=-1), "liquid": GL(c, 0.82, prio=-2)})
    kit.add("liquid_top", T(light(c, 0.3), False, 0.2, 0.2), disc("top", 0.0775, 0.003, (0, 0.181, 0), 32))
    if bev["id"] == "caipirinha":
        for i in range(4):
            a = i * TAU / 4 + 0.3
            lime_wheel(kit, (math.cos(a) * 0.04, 0.184 + (i % 2) * 0.006, math.sin(a) * 0.04), 0.024,
                       (0.3 * math.cos(a), a, 0.3 * math.sin(a)))
        for i in range(4):
            ice(kit, (-0.025 + i * 0.018, 0.186, -0.03 + i * 0.02), 0.026, i)
    else:
        for i in range(3):
            a = i * TAU / 3
            strawberry(kit, (math.cos(a) * 0.04, 0.19, math.sin(a) * 0.04), 0.022)
        kit.add("straw", T((1, 0.3, 0.5), False), rod_at("straw", 0.005, 0.22, (0.03, 0.23, 0.0), (0, 0, -0.3)))
    shine(kit, p["glass"], 0.13, 0.175)
    round_label(kit, bev, 0.086, 0.09, 0.07)


def _pot(kit, bev):
    # panela de alumínio no fogareiro, com canela e laranja boiando e a concha na borda
    _take(kit, pot(), {"burner": T((0.2, 0.2, 0.22), True, 0.6), "pot": T(ALU, True, 0.35),
                       "inner": T(dark(ALU, 0.15), False, 0.35), "handle": T((0.15, 0.12, 0.1), True, 0.5),
                       "ladle": T(ALU, True, 0.3)})
    kit.add("flame", T((1.0, 0.5, 0.1), False, 0.5, 2.0), disc("flame", 0.058, 0.006, (0, 0.03, 0), 24))
    kit.add("liquid", T(tuple(bev["color"]), False), disc("liquid", 0.095, 0.01, (0, 0.15, 0), 32))
    kit.add("cinnamon", T((0.5, 0.25, 0.1), False), rod_at("c", 0.006, 0.09, (0.02, 0.158, 0.02), (0, 0, 1.4)))
    for i in range(2):
        kit.add("orange", T((1.0, 0.6, 0.1), False),
                rod_at("o", 0.02, 0.006, (-0.03 + i * 0.05, 0.157, -0.025 + i * 0.03), (0.1, 0, 0), seg=12))
    stand_sign(kit, bev, (0, 0.0, 0.128))


def _can(kit, bev):
    # corpo pintado, pescoço e fundo de alumínio, anel de abrir e a faixa branca de refri
    p = _take(kit, can(), {"can": T(tuple(bev["bottle_color"]), True, 0.3), "metal": T((0.82, 0.82, 0.85), True, 0.25),
                           "tab": T((0.72, 0.72, 0.77), False, 0.25)})
    kit.add("label", T(PAPER, False), disc("band", 0.0418, 0.018, (0, 0.11, 0), 32))
    round_label(kit, bev, 0.0418, 0.065, 0.06, band=False)
    droplets(kit, 0.0418, 0.02, 0.13)
    shine(kit, p["can"], 0.02, 0.095)


def _plate(kit, bev):
    # pratinho com guardanapo e o salgado em cima
    kit.add("plate", T((0.97, 0.97, 0.95)), lathe("plate", [(0, 0), (0.07, 0), (0.09, 0.004), (0.1, 0.012), (0.096, 0.014),
                                                              (0.07, 0.008), (0, 0.008)], seg=24, smooth_it=1))
    kit.add("plate_inner", T((0.85, 0.88, 0.95), False), disc("in", 0.07, 0.004, (0, 0.011, 0), 24))
    kit.add("napkin", T((1, 1, 1), False), cube_at("napkin", (0.08, 0.003, 0.08), (0, 0.016, 0), (0, 0.4, 0)))
    snack(kit, bev, (0, 0.018, 0))
    stand_sign(kit, bev, (0, 0.0, 0.1), 0.7)


# ------------------------------------------------------------------ absinto (garrafa rara)

NEON = (0.3, 1.0, 0.2)


def absinto_bottle():
    # garrafa alta de bruxaria: corpo reto para o rótulo, ombro em cone comprido, gargalo
    # fino e tampa de prata de seis lados
    glass = lathe("glass", [(0, 0.008), (0.036, 0.002), (0.049, 0.0), (0.054, 0.007), (0.054, 0.02),
                            (0.0505, 0.036), (0.05, 0.05), (0.05, 0.172), (0.0515, 0.186), (0.047, 0.2),
                            (0.034, 0.232), (0.024, 0.262), (0.0195, 0.29), (0.0185, 0.335), (0.0185, 0.335),
                            (0.023, 0.337), (0.0235, 0.347), (0.02, 0.351), (0, 0.351)], seg=40)
    liquid = lathe("liquid", [(0, 0.011), (0.049, 0.009), (0.0505, 0.02), (0.047, 0.038), (0.047, 0.18),
                              (0.043, 0.198), (0.031, 0.23), (0.021, 0.26), (0.0165, 0.288), (0, 0.288)], seg=32)
    cap = lathe("cap", [(0, 0.343), (0.03, 0.343), (0.033, 0.347), (0.033, 0.372), (0.029, 0.381),
                        (0.018, 0.392), (0.008, 0.398), (0.0, 0.4)], seg=6, smooth_it=0, split_deg=20)
    return [glass, liquid, cap]


def _flask(kit, bev):
    # o absinto: vidro esmeralda, líquido que brilha sozinho, tampa e anéis de prata
    c = tuple(bev["color"])
    p = _take(kit, absinto_bottle(), {"glass": GL(tuple(bev["bottle_color"]), 0.38, True),
                                      "liquid": T(c, False, 0.2, 0.7), "cap": T((0.8, 0.86, 0.8), True, 0.3)})
    for y in (0.272, 0.3):
        kit.add("ring", T((0.82, 0.88, 0.82), False, 0.25), gtorus("ring", 0.0215, 0.0055, (0, y, 0), seg=24, tube=8))
    round_label(kit, bev, 0.0508, 0.11, 0.1)
    shine(kit, p["glass"], 0.19, 0.25)


BUILDERS = {"longneck": _longneck, "bottle": _bottle, "wine": _wine, "square": _square_bottle, "jar": _jar,
            "pot": _pot, "can": _can, "plate": _plate, "flask": _flask}


# ------------------------------------------------------------------ garrafas da sorte e do azar
# As garrafas que aparecem na tela para o jogador escolher no meio do expediente (ver
# scripts/systems/shift_perks.gd). O jogo pinta a peça "liquid" com a cor de cada efeito.

def circle_pts(r, cx=0.0, cy=0.0, n=16):
    return [(cx + math.cos(i * TAU / n) * r, cy + math.sin(i * TAU / n) * r) for i in range(n)]


def perk_sorte():
    """Garrafa da sorte: garrafão baixinho e barrigudo de rolha, fita vermelha no gargalo
    e etiqueta redonda com um trevo de quatro folhas."""
    kit = Kit()
    glass = lathe("glass", [(0, 0.006), (0.04, 0.001), (0.055, 0.0), (0.068, 0.01), (0.075, 0.035),
                            (0.076, 0.06), (0.07, 0.09), (0.052, 0.118), (0.032, 0.14), (0.024, 0.158),
                            (0.0225, 0.19), (0.0225, 0.19), (0.027, 0.192), (0.0275, 0.202), (0.024, 0.206),
                            (0, 0.206)], seg=40)
    liquid = lathe("liquid", [(0, 0.009), (0.055, 0.006), (0.07, 0.035), (0.071, 0.06), (0.065, 0.088),
                              (0.048, 0.115), (0, 0.115)], seg=32)
    cork = lathe("cork", [(0, 0.196), (0.019, 0.196), (0.019, 0.212), (0.019, 0.212), (0.027, 0.214),
                          (0.03, 0.222), (0.03, 0.236), (0.026, 0.243), (0, 0.245)], seg=24)
    kit.add("glass", GL((0.85, 1.0, 0.95), 0.3, True), glass)
    kit.add("liquid", T((1.0, 0.8, 0.2), False, 0.2, 0.5), liquid)
    kit.add("cork", T((0.72, 0.5, 0.3), True, 0.9), cork)
    kit.add("ribbon", T((0.85, 0.15, 0.15), False), gtorus("rb", 0.0235, 0.006, (0, 0.166, 0), seg=24, tube=8))
    for s in (1, -1):  # as duas pontas da fita
        kit.add("ribbon", T((0.85, 0.15, 0.15), False),
                cube_at("tip", (0.012, 0.04, 0.003), (s * 0.012, 0.146, 0.03), (0.35, 0, s * 0.35)))
    z, cy, green = 0.0775, 0.062, (0.2, 0.62, 0.22)
    kit.add("tag_ring", FL(INK), gflat("t", circle_pts(0.036, 0, cy, 24), 1.0, (0, 0, z), flip_y=False))
    kit.add("tag", FL(PAPER), gflat("t", circle_pts(0.032, 0, cy, 24), 1.0, (0, 0, z + 0.0006), flip_y=False))
    for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        kit.add("clover", FL(green), gflat("c", circle_pts(0.0105, sx * 0.0095, cy + 0.004 + sy * 0.0095), 1.0,
                                           (0, 0, z + 0.0012), flip_y=False))
    kit.add("clover", FL(green), gflat("stem", [(-0.002, cy - 0.004), (0.002, cy - 0.004), (0.008, cy - 0.024),
                                                (0.004, cy - 0.025)], 1.0, (0, 0, z + 0.0012), flip_y=False))
    shine(kit, glass, 0.1, 0.15)
    return kit.done()


def perk_azar():
    """Garrafa do azar: garrafa torta de vidro roxo-escuro, rolha preta escorrendo e
    rótulo de caveira."""
    kit = Kit()
    glass = lathe("glass", [(0, 0.007), (0.034, 0.002), (0.046, 0.0), (0.052, 0.008), (0.052, 0.022),
                            (0.049, 0.04), (0.049, 0.15), (0.05, 0.165), (0.045, 0.185), (0.03, 0.215),
                            (0.0215, 0.24), (0.02, 0.3), (0.02, 0.3), (0.0245, 0.302), (0.025, 0.312),
                            (0.0215, 0.316), (0, 0.316)], seg=40)
    liquid = lathe("liquid", [(0, 0.01), (0.046, 0.008), (0.048, 0.022), (0.046, 0.04), (0.046, 0.13),
                              (0, 0.13)], seg=32)
    cork = lathe("cork", [(0, 0.306), (0.0175, 0.306), (0.0175, 0.32), (0.0175, 0.32), (0.026, 0.322),
                          (0.0285, 0.33), (0.0285, 0.342), (0.024, 0.349), (0, 0.351)], seg=24)
    drips = [cork]
    for a, h in ((0.4, 0.05), (2.3, 0.032), (4.1, 0.065)):  # gosma escorrendo da rolha
        x, y = math.cos(a) * 0.0225, math.sin(a) * 0.0225
        drips.append(tube("d", [(x, y, 0.324), (x * 1.05, y * 1.05, 0.324 - h * 0.6), (x * 1.05, y * 1.05, 0.324 - h)], 0.005, seg=8))
    cork = join("cork", drips)
    for o in (glass, liquid, cork):  # entorta do meio para cima
        o = o
        for v in o.data.vertices:
            k = max(0.0, v.co.z - 0.13)
            v.co.x += 1.15 * k * k
    kit.add("glass", GL((0.3, 0.12, 0.38), 0.6, True), glass)
    kit.add("liquid", T((0.6, 0.9, 0.2), False, 0.2, 0.5), liquid)
    kit.add("cork", T((0.1, 0.08, 0.1), True, 0.5), cork)
    z, cy = 0.0505, 0.092
    kit.add("tag_ring", FL(INK), gflat("t", circle_pts(0.034, 0, cy, 24), 1.0, (0, 0, z), flip_y=False))
    kit.add("tag", FL((0.75, 0.1, 0.1)), gflat("t", circle_pts(0.03, 0, cy, 24), 1.0, (0, 0, z + 0.0006), flip_y=False))
    kit.add("skull", FL(PAPER), gflat("s", circle_pts(0.019, 0, cy + 0.004, 20), 1.0, (0, 0, z + 0.0012), flip_y=False),
            gflat("jaw", [(-0.011, cy - 0.022), (0.011, cy - 0.022), (0.012, cy - 0.006), (-0.012, cy - 0.006)], 1.0,
                  (0, 0, z + 0.0012), flip_y=False))
    for s in (1, -1):
        kit.add("skull_eyes", FL(INK), gflat("e", circle_pts(0.0062, s * 0.008, cy + 0.003, 12), 1.0,
                                             (0, 0, z + 0.0018), flip_y=False))
    kit.add("skull_eyes", FL(INK), gflat("n", [(0, cy - 0.004), (0.003, cy - 0.01), (-0.003, cy - 0.01)], 1.0,
                                         (0, 0, z + 0.0018), flip_y=False))
    for x in (-0.005, 0.0, 0.005):
        kit.add("skull_eyes", FL(INK), gflat("tooth", [(x - 0.0007, cy - 0.022), (x + 0.0007, cy - 0.022),
                                                       (x + 0.0007, cy - 0.014), (x - 0.0007, cy - 0.014)], 1.0,
                                             (0, 0, z + 0.0018), flip_y=False))
    return kit.done()


def beverage(bev_id):
    """A bebida (ou o salgado no pratinho) completa, como fica na prateleira e na mão."""
    def build():
        bev = BEVS[bev_id]
        kit = Kit()
        BUILDERS[bev["vessel"]](kit, bev)
        return kit.done()
    return build


def snack_alone(bev_id):
    def build():
        kit = Kit()
        snack(kit, BEVS[bev_id])
        return kit.done()
    return build


def snack_tray(bev_id):
    """Bandeja de salgados da estufa."""
    def build():
        kit = Kit()
        kit.add("tray", T((0.85, 0.85, 0.88)), cube_at("tray", (0.3, 0.012, 0.38), (0, 0.006, 0), bevel=0.004))
        kit.add("paper", T((1.0, 0.95, 0.85), False), cube_at("paper", (0.28, 0.006, 0.36), (0, 0.014, 0)))
        spots = [(-0.07, -0.1), (0.07, -0.1), (-0.07, 0.03), (0.07, 0.03), (0.0, 0.13)]
        for i, (x, z) in enumerate(spots):
            snack(kit, BEVS[bev_id], (x, 0.016, z), i * 1.3)
        return kit.done()
    return build


# ------------------------------------------------------------------ copo e guarnições

GLASS_TOP = 0.016 + 0.085  # nível do líquido com o copo cheio


def glass():
    """Copo americano. O líquido ("liquid") nasce na origem: o jogo sobe ele para dentro do
    copo, pinta com a cor da bebida e estica conforme a dose; "surface" é a superfície."""
    kit = Kit()
    _take(kit, copo(), {"cup": GL((0.88, 0.96, 1.0), 0.2), "liquid": T((1, 1, 1), False, 0.2)})
    kit.add("surface", T((1, 1, 1), False, 0.1), disc("surface", 0.0336, 0.002, (0, 0, 0), 32))
    return kit.done()


def glass_stack():
    """Bandeja com a pilha de copos limpos."""
    kit = Kit()
    kit.add("tray", T((0.75, 0.75, 0.78)), lathe("tray", [(0, 0), (0.15, 0), (0.16, 0.004), (0.165, 0.016), (0.158, 0.016),
                                                          (0.152, 0.008), (0, 0.008)], seg=28, smooth_it=1))
    spots = [(-0.06, 0.015, -0.05), (0.06, 0.015, -0.05), (0, 0.015, 0.06), (-0.08, 0.015, 0.06), (0.08, 0.015, 0.06),
             (0, 0.125, 0.0)]
    for pos in spots:
        for o in copo():
            if o.name.split(".")[0] != "cup":
                bpy.data.objects.remove(o, do_unlink=True)
                continue
            gmove(o, pos)
            kit.add("cup", GL((0.88, 0.96, 1.0), 0.2), o)
    return kit.done()


def garnish(bev_id):
    """O enfeite do copo servido de cada bebida (o jogo põe por cima do copo cheio)."""
    def build():
        bev = BEVS[bev_id]
        c = tuple(bev["color"])
        top = GLASS_TOP
        kit = Kit()
        if bev_id == "cerveja":
            # colarinho cremoso transbordando um pouco + bolhinhas subindo
            kit.add("foam", T((1, 0.98, 0.9), False), gcone("foam", 0.0375, 0.04, 0.018, (0, top - 0.004, 0), seg=24))
            for i in range(4):
                a = i * 1.6
                kit.add("foam", T((1, 0.98, 0.9), False),
                        ball("f", 0.012, (math.cos(a) * 0.022, top + 0.016, math.sin(a) * 0.022), (1, 0.6, 1), seg=8))
            for i in range(5):
                kit.add("bubble", T((1, 0.95, 0.7), False), ball("b", 0.0025, (-0.015 + i * 0.008, 0.035 + (i % 3) * 0.02, 0.026), seg=4))
        elif bev_id == "caipirinha":
            lime_wheel(kit, (0.012, top - 0.004, 0.008), 0.017, (0.4, 0.3, 0.2))
            lime_wheel(kit, (-0.012, top - 0.01, -0.006), 0.016, (-0.5, 1.2, 0.3))
            for i in range(3):
                ice(kit, (-0.012 + i * 0.012, top - 0.004, 0.012 - i * 0.01), 0.016, i)
            kit.add("stirrer", T((0.95, 0.85, 0.2), False), rod_at("s", 0.0035, 0.13, (0.012, 0.11, -0.005), (0, 0, -0.22)))
        elif bev_id == "batida":
            kit.add("straw", T((1, 0.3, 0.5), False), rod_at("s", 0.004, 0.14, (0.015, 0.11, 0), (0, 0, -0.25)))
            strawberry(kit, (-0.034, 0.112, 0.0), 0.012)
            kit.add("cream", T(light(c, 0.45), False), ball("c", 0.02, (-0.004, top + 0.004, 0.004), (1.3, 0.45, 1.3), seg=10))
        elif bev_id in ("whisky", "gin", "refrigerante"):
            for i in range(2):
                ice(kit, (-0.01 + i * 0.018, top - 0.005, 0.005 - i * 0.01), 0.022, i + 1)
            if bev_id == "gin":
                p, e = (0.018, top - 0.002, -0.012), (1.3, 0, 0)
                kit.add("cucumber", T((0.25, 0.55, 0.2), False), rod_at("c", 0.02, 0.004, p, e, seg=14))
                kit.add("cucumber_in", T((0.75, 0.92, 0.6), False), rod_at("c", 0.017, 0.0045, p, e, seg=14))
            elif bev_id == "refrigerante":
                for i in range(6):
                    kit.add("bubble", T((1, 1, 1), False), ball("b", 0.003, (-0.015 + i * 0.006, 0.03 + (i % 3) * 0.022, 0.027), seg=4))
                kit.add("straw", T((0.95, 0.95, 0.95), False), rod_at("s", 0.004, 0.14, (-0.012, 0.11, 0.0), (0, 0, 0.22)))
        elif bev_id == "tequila":
            # borda com sal + gomo de limão espetado
            kit.add("salt", T((1, 1, 1), False), gtorus("salt", 0.0395, 0.0035, (0, 0.11, 0), seg=24, tube=6))
            for i in range(10):
                a = i * TAU / 10
                kit.add("salt", T((1, 1, 1), False), cube_at("g", (0.004, 0.004, 0.004), (math.cos(a) * 0.043, 0.107, math.sin(a) * 0.043)))
            lime_wheel(kit, (0.04, 0.108, 0), 0.02, (0, 0, math.pi / 2), (1, 1, 0.5))
        elif bev_id == "quentao":
            kit.add("cinnamon", T((0.5, 0.25, 0.1), False), rod_at("s", 0.005, 0.1, (0.012, 0.11, 0), (0, 0, -0.3)))
            kit.add("orange", T((1.0, 0.6, 0.1), False), rod_at("o", 0.016, 0.004, (-0.01, top + 0.001, 0.008), seg=12))
            for i in range(3):
                kit.add("clove", T((0.35, 0.18, 0.08), False), ball("c", 0.004, (0.008 - i * 0.008, top + 0.002, -0.01), seg=4))
        elif bev_id == "absinto":
            # colher de prata atravessada na boca do copo, torrão de açúcar e a chama verde
            kit.add("spoon", T((0.82, 0.86, 0.82), False, 0.25), cube_at("s", (0.105, 0.0025, 0.016), (0.008, 0.1155, 0), bevel=0.001))
            kit.add("sugar", T((1, 1, 1), False), cube_at("c", (0.017, 0.013, 0.017), (0, 0.1235, 0), (0, 0.5, 0)))
            kit.add("fx_flame", T((0.45, 1.0, 0.3), False, 0.3, 2.5), gcone("f", 0.0085, 0.0, 0.03, (0, 0.13, 0), seg=8))
            kit.add("fx_flame_core", T((0.9, 1.0, 0.7), False, 0.3, 2.5), gcone("f", 0.0045, 0.0, 0.017, (0, 0.13, 0), seg=6))
        elif bev_id == "agua":
            ice(kit, (0.006, top - 0.006, 0.0), 0.02, 2)
            lime_wheel(kit, (-0.01, top - 0.002, 0.008), 0.014, (0.2, 0.0, 0.1))
        return kit.done()
    return build


GARNISHED = ["cerveja", "caipirinha", "batida", "whisky", "gin", "refrigerante", "tequila", "quentao", "agua",
             "absinto"]

MODELS = {}
for _b in DATA["beverages"]:
    MODELS[_b["id"]] = beverage(_b["id"])
    if _b["food"]:
        MODELS["snack_" + _b["id"]] = snack_alone(_b["id"])
        MODELS["snack_tray_" + _b["id"]] = snack_tray(_b["id"])
MODELS["glass"] = glass
MODELS["perk_sorte"] = perk_sorte
MODELS["perk_azar"] = perk_azar
MODELS["glass_stack"] = glass_stack
for _id in GARNISHED:
    MODELS["garnish_" + _id] = garnish(_id)


def build_all(only=None):
    """Para cada modelo: exporta o .glb do jogo e salva um .blend só dele. No fim monta a
    vitrine com as bebidas lado a lado e os copos servidos na frente."""
    files = common.build_models(MODELS, None, OUT, BLEND_DIR, only)
    if only:
        return files
    clear_scene()
    x = 0.0
    for b in DATA["beverages"]:
        for o in common.built(MODELS, None, b["id"]):
            o.name = "%s__%s" % (b["id"], o.name)
            o.location = G(x, 0, 0)
        if not b["food"]:
            for o in common.built(MODELS, None, "glass"):
                o.name = "%s__copo_%s" % (b["id"], o.name)
                o.location = G(x, 0, 0.22)
                if o.name.endswith("liquid"):
                    o.location = G(x, 0.016, 0.22)
                    o.data.materials.clear()
                    o.data.materials.append(common.material(T(tuple(b["color"]), False, 0.15, 0.25)))
                elif o.name.endswith("surface"):
                    o.location = G(x, GLASS_TOP, 0.22)
                    o.data.materials.clear()
                    o.data.materials.append(common.material(T(light(tuple(b["color"]), 0.28), False, 0.1, 0.35)))
            if b["id"] in GARNISHED:
                for o in common.built(MODELS, None, "garnish_" + b["id"]):
                    o.name = "%s__guarnicao_%s" % (b["id"], o.name)
                    o.location = G(x, 0, 0.22)
        x += 0.26
    common.showcase_camera((x - 0.26) / 2.0, 0.16, x * 1.3, 0.5)
    common.save_copy(os.path.join(BLEND_DIR, "_vitrine_bebidas.blend"))
    return files


if not globals().get("PINGUCO_NO_BUILD"):
    result = build_all(globals().get("PINGUCO_ONLY"))
