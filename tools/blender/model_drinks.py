"""Modela os recipientes das bebidas e o copo americano e exporta um .glb por modelo
para assets/models/drinks/. Rodar dentro do Blender (pelo MCP ou pelo Text Editor):

    exec(open(r"C:/Pinguco/tools/blender/model_drinks.py").read())

As medidas seguem os encaixes do jogo: o rótulo, o medalhão e a letra são postos pelo
Godot em raios e alturas fixos (ver beverage_models.gd), então a parte "de rótulo" de
cada garrafa precisa manter o mesmo raio.
"""
import importlib
import math
import os
import sys

ROOT = r"C:/Pinguco"
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
import common
importlib.reload(common)
from common import lathe, loft, tube, box, join, export_glb, preview_material, clear_scene, TAU

OUT = os.path.join(ROOT, "assets", "models", "drinks")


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


MODELS = {
    "longneck": longneck, "cachaca": cachaca, "tequila": tequila, "jurubeba": jurubeba,
    "wine": wine, "whisky": whisky, "gin": gin, "jar": jar, "pot": pot, "can": can, "copo": copo,
}

# cores só para a vitrine no Blender
PREVIEW = {
    "glass": ((0.55, 0.3, 0.08), 0.6, 0.0, 0.05), "liquid": ((1.0, 0.78, 0.16), 1.0, 0.0, 0.2),
    "cup": ((0.88, 0.96, 1.0), 0.25, 0.0, 0.05), "inner": ((0.8, 0.9, 0.95), 0.3, 0.3, 0.1), "cap": ((0.88, 0.72, 0.2), 1.0, 1.0, 0.3),
    "cork": ((0.72, 0.5, 0.3), 1.0, 0.0, 0.8), "seal": ((0.6, 0.45, 0.25), 1.0, 0.0, 0.9),
    "stopper": ((0.35, 0.2, 0.1), 1.0, 0.0, 0.6), "foil": ((0.6, 0.06, 0.12), 1.0, 0.8, 0.3),
    "trim": ((0.9, 0.75, 0.3), 1.0, 1.0, 0.3), "pot": ((0.75, 0.76, 0.8), 1.0, 1.0, 0.35),
    "handle": ((0.12, 0.1, 0.1), 1.0, 0.0, 0.5), "burner": ((0.2, 0.2, 0.22), 1.0, 0.6, 0.6),
    "ladle": ((0.75, 0.76, 0.8), 1.0, 1.0, 0.3), "can": ((0.85, 0.1, 0.1), 1.0, 0.6, 0.3),
    "metal": ((0.82, 0.82, 0.85), 1.0, 1.0, 0.25), "tab": ((0.75, 0.75, 0.8), 1.0, 1.0, 0.25),
}


def _paint(objs):
    for o in objs:
        key = o.name.split(".")[0]
        if key in PREVIEW:
            col, a, m, r = PREVIEW[key]
            preview_material(o, col, a, m, r)


def build_all():
    """Para cada modelo: exporta o .glb do jogo e salva um .blend só dele (para abrir e
    olhar depois). No fim monta a vitrine com todos lado a lado e salva também."""
    import bpy
    os.makedirs(BLEND_DIR, exist_ok=True)
    for name, fn in MODELS.items():
        clear_scene()
        objs = fn()
        objs = export_glb(os.path.join(OUT, name + ".glb"), objs)
        _paint(objs)
        common.save_copy(os.path.join(BLEND_DIR, name + ".blend"))
    clear_scene()
    x = 0.0
    for name, fn in MODELS.items():
        objs = fn()
        _paint(objs)
        for o in objs:
            o.name = "%s_%s" % (name, o.name)
            o.location.x += x
        x += 0.24
    common.showcase_camera((x - 0.24) / 2.0, 0.16, x * 1.45, 0.5)
    common.save_copy(os.path.join(BLEND_DIR, "_vitrine_bebidas.blend"))
    return sorted(os.listdir(OUT))


BLEND_DIR = os.path.join(ROOT, "art", "blender", "drinks")


result = build_all()
