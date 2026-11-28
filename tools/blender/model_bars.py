"""Modela a arquitetura de cada ponto do bar e exporta para assets/models/bar/*.glb.
Rodar dentro do Blender:

    exec(open(r"C:/Pinguco/tools/blender/model_bars.py").read())

Estilo do jogo: cartum. Peças grossas e arredondadas, cores chapadas (o Godot pinta com
toon + contorno), nada de detalhe miúdo. As medidas seguem bar_builder.gd: salão de
x -6..6, z -2.6..6.2 (em coordenadas do Godot), pé-direito 3.2 m, balcão em z 0.

Coordenadas: aqui tudo é escrito como no Godot (x, y para cima, z para o salão) e G()
converte para o Blender (x, -z, y). Peças "de cenário" saem já no lugar; peças repetidas
(tronco, mureta, coqueiro, tanque, nicho) saem na origem e o Godot espalha.
"""
import importlib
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
from common import lathe, loft, tube, box, join, export_glb, clear_scene, chaikin, TAU, T, GL, FL, EXT, dark, light
from common import G, gtube, mesh, place, ring_y, fringe, gbox, gcyl, gsphere, grot

OUT = os.path.join(ROOT, "assets", "models", "bar")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "bar")

# lugares das peças repetidas: o bar_builder.gd usa os mesmos números
PRAIA_POST_Z = [-2.45, -0.6, 0.35, 1.5, 2.65, 3.8, 4.95, 6.05]
PRAIA_FRONT_POST_X = [-4.0, 0.9, 2.1, 3.9]
PRAIA_PALMS = [(-8.6, 1.0, 20), (-9.6, 5.6, 140), (8.8, 0.4, 260), (9.4, 6.2, 80), (7.2, 9.8, 200), (-6.8, 9.6, 320)]
# rooftop: colunas do pergolado, lugar do DJ, sofá e hall do elevador (entrada x 2.1..3.9)
ROOF_COL_Z = [0.5, 3.25, 6.0]
ROOF_DJ = (-4.4, 5.35)
ROOF_SOFA = (-5.45, 3.5)
ROOF_HUT_X = (2.0, 4.0)
ROOF_HUT_Z = (6.2, 8.9)


# =================================================================== rooftop

def rooftop_pergola():
    """Cobertura do terraço: laje (marquise) por cima da área de trabalho e pergolado de
    aço com ripas de madeira por cima do salão. Tudo a 3.2 m, como o teto dos outros pontos."""
    steel, slat, slab = [], [], []
    slab.append(box("m", (12.4, 3.25, 0.25), tuple(G(0, 3.33, -1.05)), bevel=0.04))
    slab.append(box("mf", (12.5, 0.12, 0.45), tuple(G(0, 3.3, 0.55)), bevel=0.03))
    for sx in (-1, 1):
        for z in ROOF_COL_Z:
            steel.append(box("col", (0.16, 0.16, 3.2), tuple(G(sx * 5.88, 1.6, z)), bevel=0.02))
        steel.append(box("bz", (0.18, 5.7, 0.26), tuple(G(sx * 5.88, 3.3, 3.25)), bevel=0.02))
    for z in ROOF_COL_Z[1:]:
        steel.append(box("bx", (11.9, 0.18, 0.26), tuple(G(0, 3.3, z)), bevel=0.02))
    x = -5.6
    while x <= 5.61:
        slat.append(box("s", (0.12, 5.5, 0.1), tuple(G(x, 3.48, 3.25)), bevel=0.015))
        x += 0.4
    return [join("steel", steel), join("slat", slat), join("slab", slab)]


def glass_rail():
    """Guarda-corpo de 1 m: mureta de concreto, vidro e corrimão de aço (o Godot estica)."""
    concrete = box("concrete", (1.0, 0.24, 0.3), tuple(G(0, 0.15, 0)), bevel=0.03)
    glass = box("glass", (0.98, 0.03, 0.82), tuple(G(0, 0.7, 0)))
    steel = [gtube("h", [(-0.5, 1.12, 0), (0.5, 1.12, 0)], 0.035, seg=8, res=2),
             box("p", (0.05, 0.06, 0.86), tuple(G(-0.48, 0.72, 0)), bevel=0.01),
             box("c", (1.0, 0.06, 0.05), tuple(G(0, 1.08, 0)))]
    return [concrete, glass, join("steel", steel)]


def rooftop_counter():
    """Balcão moderno: tampo de pedra grosso, frente de ripas de madeira, rodapé
    recuado e fita de LED embaixo da borda (a luz da balada pinta ela)."""
    top = box("top", (8.2, 0.95, 0.09), tuple(G(0, 1.045, 0.045)), bevel=0.025, segments=3)
    slats = []
    x = -3.92
    while x <= 3.93:
        slats.append(box("s", (0.07, 0.05, 0.84), tuple(G(x, 0.56, 0.4)), bevel=0.012))
        x += 0.105
    dark = [box("k", (7.9, 0.08, 0.14), tuple(G(0, 0.07, 0.25)), bevel=0.02),
            box("bk", (7.95, 0.1, 0.86), tuple(G(0, 0.56, 0.33)))]
    for sx in (-1, 1):
        dark.append(box("end", (0.12, 0.66, 0.96), tuple(G(sx * 4.0, 0.52, 0.05)), bevel=0.03))
    led = box("led", (8.0, 0.03, 0.03), tuple(G(0, 0.985, 0.47)))
    foot = gtube("foot", [(-3.9, 0.24, 0.6), (3.9, 0.24, 0.6)], 0.025, seg=8, res=2)
    holders = [box("fh", (0.04, 0.22, 0.05), tuple(G(x, 0.24, 0.5))) for x in (-3.6, -1.2, 1.2, 3.6)]
    return [top, join("slat", slats), join("dark", dark), led, join("steel", [foot] + holders)]


def dj_booth():
    """Cabine do DJ: móvel com frente de LED, dois toca-discos, mixer e caixas de som."""
    booth = box("booth", (1.6, 0.8, 0.98), tuple(G(0, 0.49, 0)), bevel=0.04)
    deck = box("deck", (1.7, 0.7, 0.06), tuple(G(0, 1.01, 0)), bevel=0.02)
    led = [box("l", (1.5, 0.05, 0.03), tuple(G(0, 0.25 + i * 0.22, 0.41))) for i in range(4)]
    plat, vinyl = [], []
    for sx in (-1, 1):
        plat.append(box("tt", (0.46, 0.4, 0.06), tuple(G(sx * 0.48, 1.07, 0)), bevel=0.015))
        v = gcyl("v", 0.16, 0.012, (sx * 0.48, 1.1, 0.0), seg=24, bevel=0.0)
        vinyl.append(v)
        plat.append(gtube("arm", [(sx * 0.48 + 0.18, 1.12, -0.15), (sx * 0.48 + 0.12, 1.13, 0.08)], 0.008, seg=5, res=2))
    plat.append(box("mx", (0.36, 0.34, 0.07), tuple(G(0, 1.075, 0)), bevel=0.015))
    speaker, cone = [], []
    for sx in (-1, 1):
        speaker.append(box("sp", (0.6, 0.55, 1.5), tuple(G(sx * 1.2, 0.75, -0.05)), bevel=0.04))
        for y, r in ((0.5, 0.2), (1.1, 0.12)):
            c = gcyl("c", r, 0.04, (0, 0, 0), seg=20)
            grot(c, x=90)
            c.location = G(sx * 1.2, y, 0.24)
            cone.append(c)
    return [booth, deck, join("led", led), join("steel", plat), join("vinyl", vinyl), join("speaker", speaker), join("cone", cone)]


def lounge_sofa():
    """Sofá de área externa, de três lugares, com almofadas gordas. Frente em +z."""
    frame = [box("b", (2.1, 0.75, 0.3), tuple(G(0, 0.2, 0)), bevel=0.06),
             box("bk", (2.1, 0.2, 0.55), tuple(G(0, 0.6, -0.3)), bevel=0.06)]
    for sx in (-1, 1):
        frame.append(box("arm", (0.18, 0.78, 0.55), tuple(G(sx * 1.0, 0.45, 0)), bevel=0.06))
    cushion = []
    for i in range(3):
        cushion.append(box("c", (0.6, 0.58, 0.16), tuple(G(-0.6 + i * 0.6, 0.42, 0.07)), bevel=0.06, segments=3))
        cb = box("cb", (0.6, 0.16, 0.44), tuple(G(-0.6 + i * 0.6, 0.73, -0.16)), bevel=0.06, segments=3)
        cushion.append(cb)
    pillow = [box("p", (0.34, 0.12, 0.3), tuple(G(sx * 0.68, 0.66, -0.06)), bevel=0.05, segments=3) for sx in (-1, 1)]
    return [join("frame", frame), join("cushion", cushion), join("pillow", pillow)]


def bistro_table():
    """Mesa alta redonda de bar ao ar livre (gente em pé em volta)."""
    top = gcyl("top", 0.38, 0.05, (0, 1.03, 0), seg=28)
    base = [gtube("p", [(0, 0.06, 0), (0, 1.03, 0)], 0.04, seg=10, res=2), gcyl("b", 0.26, 0.05, (0, 0, 0), seg=24),
            ring_y("r", 0.14, 0.18, 0.32, 0.03, 20)]
    return [top, join("base", base)]


def planter():
    """Floreira comprida com arbustos redondos e capim."""
    box_ = box("box", (1.6, 0.5, 0.55), tuple(G(0, 0.275, 0)), bevel=0.04)
    plants = [gsphere("b", 0.32, (x, 0.75, 0), (1, 0.85, 1), seg=12) for x in (-0.5, 0.05, 0.55)]
    for i in range(8):
        x = -0.65 + i * 0.185
        plants.append(gtube("g", [(x, 0.5, 0.12), (x + 0.05, 0.95 + 0.1 * (i % 3), 0.18)], 0.025, seg=5, res=2))
    return [box_, join("plant", plants)]


def elevator_hut():
    """Hall do elevador na frente do terraço (é por ele que os fregueses chegam)."""
    x0, x1 = ROOF_HUT_X
    z0, z1 = ROOF_HUT_Z
    cx = (x0 + x1) / 2
    wall = [box("l", (0.2, z1 - z0, 3.0), tuple(G(x0 - 0.1, 1.5, (z0 + z1) / 2)), bevel=0.03),
            box("r", (0.2, z1 - z0, 3.0), tuple(G(x1 + 0.1, 1.5, (z0 + z1) / 2)), bevel=0.03),
            box("b", (x1 - x0 + 0.4, 0.2, 3.0), tuple(G(cx, 1.5, z1 + 0.1)), bevel=0.03)]
    roof = box("roof", (x1 - x0 + 0.7, z1 - z0 + 0.5, 0.22), tuple(G(cx, 3.1, (z0 + z1) / 2 + 0.1)), bevel=0.04)
    frame = [box("ft", (x1 - x0 + 0.5, 0.2, 0.3), tuple(G(cx, 2.85, z0)), bevel=0.03)]
    for sx in (x0 - 0.12, x1 + 0.12):
        frame.append(box("fp", (0.3, 0.2, 2.9), tuple(G(sx, 1.45, z0)), bevel=0.03))
    # portas do elevador abertas (folhas recolhidas dos lados) e o batente de inox
    door = [box("dl", (0.42, 0.06, 2.2), tuple(G(cx - 0.62, 1.1, z1 - 0.06))),
            box("dr", (0.42, 0.06, 2.2), tuple(G(cx + 0.62, 1.1, z1 - 0.06)))]
    frame.append(box("ef", (1.9, 0.08, 0.16), tuple(G(cx, 2.28, z1 - 0.05))))
    light = [box("li", (1.2, 0.12, 0.03), tuple(G(cx, 2.98, (z0 + z1) / 2)))]
    light.append(box("bt", (0.1, 0.03, 0.18), tuple(G(x1 - 0.12, 1.2, z1 - 0.12))))
    sign = box("sign", (1.5, 0.08, 0.36), tuple(G(cx, 3.42, z0 - 0.02)), bevel=0.02)
    return [join("wall", wall), roof, join("frame", frame), join("door", door), join("light", light), sign]




# =================================================================== praia

ROOF = dict(x0=-6.6, x1=6.6, z0=-3.2, z1=6.8, eave=3.0, k=0.45)


def roof_y(x, z):
    d = min(x - ROOF["x0"], ROOF["x1"] - x, z - ROOF["z0"], ROOF["z1"] - z)
    return ROOF["eave"] + ROOF["k"] * max(d, 0.0)


def praia_roof():
    x0, x1, z0, z1, e, k = ROOF["x0"], ROOF["x1"], ROOF["z0"], ROOF["z1"], ROOF["eave"], ROOF["k"]
    half = (z1 - z0) / 2
    zr = (z0 + z1) / 2
    yr = e + k * half
    rx0, rx1 = x0 + half, x1 - half
    A, B, C, D = (x0, e, z0), (x1, e, z0), (x1, e, z1), (x0, e, z1)
    R1, R2 = (rx0, yr, zr), (rx1, yr, zr)
    verts = [A, B, C, D, R1, R2]
    shell = mesh("s", verts, [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4)], split=60.0, solid=0.16)
    # camadas de palha: saia na beirada e mais duas em cima, cada uma menor
    tiers = [shell, fringe("f0", [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], e + 0.08, 0.34, out=0.06)]
    for d in (1.6, 3.2):
        loop = [(x0 + d, z0 + d), (x1 - d, z0 + d), (x1 - d, z1 - d), (x0 + d, z1 - d)]
        tiers.append(fringe("f%d" % d, loop, e + k * d + 0.2, 0.42, out=0.12))
    ridge = gtube("ridge", [(rx0 - 0.3, yr + 0.1, zr), (rx1 + 0.3, yr + 0.1, zr)], 0.16, seg=12)
    thatch = join("thatch", tiers + [ridge])
    # estrutura de madeira por baixo: viga de borda nos troncos, espigões e caibros
    wood = []
    for p, q in (((-6.05, -2.65), (6.05, -2.65)), ((6.05, -2.65), (6.05, 6.1)), ((6.05, 6.1), (-6.05, 6.1)),
                 ((-6.05, 6.1), (-6.05, -2.65))):
        wood.append(gtube("beam", [(p[0], 3.15, p[1]), (q[0], 3.15, q[1])], 0.11, seg=10))
    under = -0.12
    for a in (A, B, C, D):
        r = R1 if a[0] < 0 else R2
        wood.append(gtube("hip", [(a[0], a[1] + under, a[2]), (r[0], r[1] + under, r[2])], 0.085, seg=8))
    wood.append(gtube("rb", [(R1[0], R1[1] + under, R1[2]), (R2[0], R2[1] + under, R2[2])], 0.1, seg=8))
    step = 1.1
    x = x0 + step
    while x < x1 - 0.5:
        for zz, zz_end in ((z0, min(z0 + (min(x - x0, x1 - x)), zr)), (z1, max(z1 - (min(x - x0, x1 - x)), zr))):
            if abs(zz_end - zz) > 0.4:
                wood.append(gtube("raf", [(x, roof_y(x, zz + (0.05 if zz < zr else -0.05)) + under, zz),
                                          (x, roof_y(x, zz_end) + under, zz_end)], 0.05, seg=6))
        x += step
    z = z0 + step
    while z < z1 - 0.5:
        d = min(z - z0, z1 - z)
        for xx, xx_end in ((x0, x0 + d), (x1, x1 - d)):
            if abs(xx_end - xx) > 0.4:
                wood.append(gtube("raf", [(xx, roof_y(xx + (0.05 if xx < 0 else -0.05), z) + under, z),
                                          (xx_end, roof_y(xx_end, z) + under, z)], 0.05, seg=6))
        z += step
    return [thatch, join("wood", wood)]


def post():
    prof = [(0, 0), (0.13, 0), (0.125, 0.05)]
    for i in range(1, 9):
        y = i * 0.39
        prof.append((0.11 + 0.012 * math.sin(i * 2.3), y))
    prof += [(0.105, 3.2), (0, 3.22)]
    log = lathe("log", prof, seg=16, smooth_it=1)
    ropes = [ring_y("r", 0.1, 0.135, y, 0.05, 20) for y in (2.75, 2.85, 0.35)]
    return [log, join("rope", ropes)]


def _bamboo(name, length, r, nodes=3):
    prof = [(0, 0), (r, 0)]
    for i in range(nodes + 1):
        y = length * i / nodes
        if 0 < i < nodes:
            prof += [(r, y - 0.02), (r * 1.18, y), (r, y + 0.02)]
    prof += [(r, length), (r * 0.6, length + 0.004), (0, length + 0.004)]
    return lathe(name, prof, seg=10, smooth_it=1)


def bamboo_rail():
    """Mureta de bambu de 1 m (o Godot estica para o vão entre dois troncos)."""
    poles = []
    for y in (0.35, 0.68, 0.98):
        p = _bamboo("h", 1.0, 0.045, 3)
        p.rotation_euler = (0, math.radians(90), 0)
        p.location = G(-0.5, y, 0)
        poles.append(p)
    for x in (-0.25, 0.25):
        v = _bamboo("v", 0.98, 0.04, 2)
        v.location = G(x, 0.0, -0.05)
        poles.append(v)
    ropes = []
    for x in (-0.25, 0.25):
        for y in (0.35, 0.68):
            rr = ring_y("t", 0.03, 0.06, 0.0, 0.035, 12)
            rr.location = G(x, y, -0.03)
            ropes.append(rr)
    return [join("bamboo", poles), join("rope", ropes)]


def palm():
    h = 4.6
    prof = [(0, 0), (0.24, 0)]
    for i in range(14):
        y0 = 0.1 + i * (h - 0.1) / 14
        r = 0.21 - 0.07 * i / 14
        prof += [(r, y0), (r * 1.14, y0 + 0.12), (r * 0.96, y0 + (h - 0.1) / 14)]
    prof += [(0.12, h), (0, h + 0.05)]

    def bend(r, z, th):
        return r
    trunk = lathe("trunk", prof, seg=12, smooth_it=1)
    for v in trunk.data.vertices:
        t = v.co.z / h
        v.co.x += 0.9 * t * t
    top = Vector((0.9, 0, h))
    fronds = []
    for i in range(8):
        a = i * TAU / 8 + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        length = 1.9 + 0.3 * math.sin(i * 2.1)
        verts, faces = [], []
        n = 12
        for k in range(n + 1):
            s = k / n
            center = top + d * (length * s) + Vector((0, 0, 0.35 * math.sin(s * math.pi * 0.8) - 1.1 * s * s))
            wdt = 0.42 * math.sin(math.pi * min(s * 1.15, 1.0)) ** 0.7
            jag = 0.75 if k % 2 else 1.0
            verts += [center + side * wdt * jag + Vector((0, 0, -0.08 * s)), center,
                      center - side * wdt * jag + Vector((0, 0, -0.08 * s))]
        for k in range(n):
            a0 = k * 3
            faces += [(a0, a0 + 1, a0 + 4, a0 + 3), (a0 + 1, a0 + 2, a0 + 5, a0 + 4)]
        bm = bmesh.new()
        vs = [bm.verts.new(v) for v in verts]
        for f in faces:
            bm.faces.new([vs[j] for j in f])
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.025)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        fronds.append(common._finish("fr", bm, 60.0))
    nuts = []
    for i in range(3):
        a = i * TAU / 3
        c = lathe("c", [(0, -0.11)] + [(0.1 * math.sin(t), -0.1 * math.cos(t)) for t in
                                       [j * math.pi / 8 for j in range(1, 8)]] + [(0, 0.11)], seg=12, smooth_it=0)
        c.location = top + Vector((math.cos(a) * 0.14, math.sin(a) * 0.14, -0.18))
        nuts.append(c)
    return [trunk, join("frond", fronds), join("coconut", nuts)]


def bow_z(x):
    return 0.35 + 0.15 * (1.0 - min(1.0, (x / 3.95) ** 2))


def praia_counter():
    # tampo grosso acompanhando a frente curva
    outline = [(-4.05, -0.43), (4.05, -0.43), (4.1, -0.43), (4.1, bow_z(3.95) + 0.12)]
    for i in range(41):
        x = 4.05 - 8.1 * i / 40
        outline.append((x, bow_z(x) + 0.14))
    outline += [(-4.1, bow_z(-3.95) + 0.12), (-4.1, -0.43)]
    outline = chaikin(outline + [outline[0]], 2)[:-1]
    bm = bmesh.new()
    vs = [bm.verts.new(G(x, 1.0, z)) for x, z in outline]
    face = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]:
        v.co.z += 0.09
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    top = common._finish("top", bm, 40.0)
    bev = top.modifiers.new("bevel", "BEVEL")
    bev.width = 0.025
    bev.segments = 3
    bev.limit_method = "ANGLE"
    top.modifiers.move(len(top.modifiers) - 1, 0)
    # frente de bambu em pé seguindo a curva
    base = _bamboo("pole", 0.94, 0.045, 2)
    poles = []
    x = -3.92
    while x <= 3.93:
        o = base.copy()
        bpy.context.scene.collection.objects.link(o)
        o.location = G(x, 0.04, bow_z(x) + 0.045)
        poles.append(o)
        x += 0.093
    bpy.data.objects.remove(base, do_unlink=True)
    bamboo = join("bamboo", poles)
    ropes = []
    for y in (0.3, 0.82):
        pts = [(x, y, bow_z(x) + 0.095) for x in [-3.95 + 7.9 * i / 20 for i in range(21)]]
        ropes.append(gtube("rope", pts, 0.02, seg=8, res=4))
    # quiosque: dois troncos nas pontas do balcão e um toldo de palha por cima
    wood = []
    for sx in (-1, 1):
        wood.append(gtube("pp", [(sx * 4.02, 0, 0.5), (sx * 4.02, 2.98, 0.5)], 0.095, seg=10))
    wood.append(gtube("vb", [(-4.25, 2.95, 0.5), (4.25, 2.95, 0.5)], 0.1, seg=10))
    loop = [(-4.3, 0.36), (4.3, 0.36), (4.3, 0.66), (-4.3, 0.66)]
    awning = fringe("thatch", loop, 3.05, 0.42, out=0.05)
    return [top, bamboo, join("rope", ropes), join("wood", wood), awning]


MODELS = {
    "rooftop_pergola": rooftop_pergola, "glass_rail": glass_rail, "rooftop_counter": rooftop_counter, "dj_booth": dj_booth,
    "lounge_sofa": lounge_sofa, "bistro_table": bistro_table, "planter": planter, "elevator_hut": elevator_hut,
    "praia_roof": praia_roof, "post": post, "bamboo_rail": bamboo_rail, "palm": palm,
    "praia_counter": praia_counter,
}

SCENES = {
    "rooftop": ["rooftop_pergola", "glass_rail", "rooftop_counter", "dj_booth", "lounge_sofa", "bistro_table", "planter",
                "elevator_hut"],
    "praia": ["praia_roof", "post", "bamboo_rail", "palm", "praia_counter"],
}

# ------------------------------------------------------------------- materiais
STEEL = T((0.2, 0.2, 0.23), True, 0.35)
ROPE = T((0.88, 0.78, 0.52), False, 0.9)
BAMBOO = T((0.82, 0.72, 0.38), True, 0.6)
THATCH = T((0.86, 0.68, 0.36), True, 0.95)
BLACK = T((0.1, 0.1, 0.12), True, 0.6)
# madeiras de cada ponto (BarLocations: wood / wood_dark)
ROOF_WOOD, ROOF_WOOD_DARK = (0.5, 0.36, 0.24), (0.16, 0.15, 0.17)
PRAIA_WOOD, PRAIA_WOOD_DARK = (0.78, 0.62, 0.4), (0.55, 0.4, 0.24)

PAINT = {
    "rooftop_pergola": {"steel": STEEL, "slat": T((0.58, 0.4, 0.25), True, 0.7), "slab": T((0.72, 0.72, 0.74), True, 0.9)},
    "glass_rail": {"concrete": T((0.62, 0.62, 0.65), True, 0.9), "glass": GL((0.75, 0.92, 1.0), 0.18), "steel": STEEL},
    # "@balada": a luz de balada (BarChallenge) acha estes materiais e pinta com a cor do drop
    "rooftop_counter": {"top": T((0.2, 0.2, 0.23), True, 0.25), "slat": T(ROOF_WOOD, True, 0.7),
                        "dark": T(ROOF_WOOD_DARK, True, 0.6), "led": T((1.0, 0.3, 0.75), False, 0.5, 3.0, "balada"),
                        "steel": T((0.75, 0.76, 0.8), False, 0.3)},
    # os discos giram: são outro modelo (decor/dj_disc), posto pela cena
    "dj_booth": {"booth": T((0.14, 0.13, 0.18), True, 0.5), "deck": BLACK, "led": T((0.3, 0.9, 1.0), False, 0.5, 3.0, "balada"),
                 "steel": T((0.7, 0.72, 0.76), True, 0.3), "speaker": BLACK, "cone": T((0.32, 0.32, 0.36), True, 0.4),
                 "vinyl": None},
    "lounge_sofa": {"frame": T((0.9, 0.88, 0.84), True, 0.7), "cushion": T((0.2, 0.55, 0.62), True, 0.9),
                    "pillow": T((0.95, 0.3, 0.65), True, 0.9)},
    "bistro_table": {"top": T((0.2, 0.2, 0.23), True, 0.3), "base": T((0.75, 0.76, 0.8), True, 0.3)},
    "planter": {"box": T((0.3, 0.3, 0.34), True, 0.8), "plant": T((0.25, 0.58, 0.28), True, 0.9)},
    "elevator_hut": {"wall": T((0.85, 0.84, 0.8), True, 0.9), "roof": T((0.4, 0.4, 0.43), True, 0.9), "frame": STEEL,
                     "door": T((0.78, 0.8, 0.84), True, 0.25), "light": T((0.9, 0.95, 1.0), False, 0.5, 2.5),
                     "sign": T((0.06, 0.05, 0.1), True, 0.5)},
    "praia_roof": {"thatch": THATCH, "wood": T((0.6, 0.43, 0.25), True, 0.8)},
    "post": {"log": T((0.6, 0.43, 0.25), True, 0.8), "rope": ROPE},
    "bamboo_rail": {"bamboo": BAMBOO, "rope": ROPE},
    "palm": {"trunk": T((0.52, 0.37, 0.22), True, 0.9), "frond": T((0.24, 0.6, 0.24), False, 0.7),
             "coconut": T((0.42, 0.55, 0.18), True, 0.6)},
    "praia_counter": {"top": T(PRAIA_WOOD, True, 0.5), "bamboo": BAMBOO, "rope": ROPE,
                      "wood": T(PRAIA_WOOD_DARK, True, 0.8), "thatch": THATCH},
}


def _copy_into(objs, pos, yaw=0.0, scale=None):
    out = []
    for o in objs:
        c = o.copy()
        bpy.context.scene.collection.objects.link(c)
        c.location = G(*pos)
        c.rotation_euler = (0, 0, math.radians(yaw))
        if scale:
            c.scale = scale
        out.append(c)
    return out


def _layout(name, built):
    """Monta o cenário no Blender como ele fica no jogo (só para visualizar)."""
    if name == "rooftop":
        def rail(p, q):
            length = (Vector(q) - Vector(p)).length
            n = max(1, math.ceil(length / 1.25))
            yaw = 90 if abs(q[2] - p[2]) > abs(q[0] - p[0]) else 0
            for i in range(n):
                t = (i + 0.5) / n
                c = (p[0] + (q[0] - p[0]) * t, 0, p[2] + (q[2] - p[2]) * t)
                _copy_into(built["glass_rail"], c, yaw, (length / n, 1, 1))
        for sx in (-1, 1):
            rail((sx * 6.0, 0, -2.6), (sx * 6.0, 0, 6.2))
        rail((-6.0, 0, 6.2), (ROOF_HUT_X[0] - 0.2, 0, 6.2))
        rail((ROOF_HUT_X[1] + 0.2, 0, 6.2), (6.0, 0, 6.2))
        _copy_into(built["dj_booth"], (ROOF_DJ[0], 0, ROOF_DJ[1]), 180)
        _copy_into(built["lounge_sofa"], (ROOF_SOFA[0], 0, ROOF_SOFA[1]), 90)
        for x, z in ((-1.7, 4.7), (5.0, 2.5), (5.0, 4.6), (-4.6, 2.0)):
            _copy_into(built["bistro_table"], (x, 0, z))
        for x, z, yaw in ((-5.4, 5.6, 0), (5.3, 5.75, 0), (5.55, -1.6, 90), (-5.55, -0.8, 90)):
            _copy_into(built["planter"], (x, 0, z), yaw)
        for k in ("glass_rail", "dj_booth", "lounge_sofa", "bistro_table", "planter"):
            for o in built[k]:
                bpy.data.objects.remove(o, do_unlink=True)
    else:
        posts = [(sx * 6.0, z) for sx in (-1, 1) for z in PRAIA_POST_Z] + [(x, 6.05) for x in PRAIA_FRONT_POST_X]
        for x, z in posts:
            _copy_into(built["post"], (x, 0, z))
        def rail(p, q):
            # mesmo corte do bar_builder.gd: gomos de ~1.2 m entre dois troncos
            length = (Vector(q) - Vector(p)).length
            n = max(1, math.ceil(length / 1.25))
            yaw = 90 if abs(q[2] - p[2]) > abs(q[0] - p[0]) else 0
            for i in range(n):
                t = (i + 0.5) / n
                c = (p[0] + (q[0] - p[0]) * t, 0, p[2] + (q[2] - p[2]) * t)
                _copy_into(built["bamboo_rail"], c, yaw, (length / n, 1, 1))
        for sx in (-1, 1):
            for a, b in zip(PRAIA_POST_Z, PRAIA_POST_Z[1:]):
                rail((sx * 6.0, 0, a), (sx * 6.0, 0, b))
        front = [-6.0] + PRAIA_FRONT_POST_X + [6.0]
        for a, b in zip(front, front[1:]):
            if not (a == 2.1 and b == 3.9):
                rail((a, 0, 6.05), (b, 0, 6.05))
        for x, z, yaw in PRAIA_PALMS:
            _copy_into(built["palm"], (x, 0, z), yaw)
        for o in built["post"] + built["bamboo_rail"] + built["palm"]:
            bpy.data.objects.remove(o, do_unlink=True)


def build_all(only=None):
    files = common.build_models(MODELS, PAINT, OUT, BLEND_DIR, only)
    if only:
        return files
    # um .blend por cenário com as peças montadas
    for scene, names in SCENES.items():
        clear_scene()
        built = {}
        for n in names:
            objs = common.built(MODELS, PAINT, n)
            for o in objs:
                o.name = "%s_%s" % (n, o.name)
            built[n] = objs
        _layout(scene, built)
        common.showcase_camera(0.0, 1.6, 9.0, 3.0)
        common.save_copy(os.path.join(BLEND_DIR, "_cenario_%s.blend" % scene))
    return files


if not globals().get("PINGUCO_NO_BUILD"):
    result = build_all(globals().get("PINGUCO_ONLY"))
