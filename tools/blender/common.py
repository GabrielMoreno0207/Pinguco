"""Helpers de modelagem para os scripts do Blender (rodar dentro do Blender).

Convenções para exportar ao Godot:
  * metros, origem na base apoiada no chão;
  * a frente do objeto (onde vai o rótulo) olha para -Y no Blender, que vira +Z no Godot;
  * cada objeto tem o nome do PAPEL dele ("glass", "liquid", "cap"...). O Godot escolhe
    o material pelo nome, com as cores da bebida ou do bar. Os .glb saem sem materiais.
"""
import bpy
import bmesh
import math
import os
from mathutils import Matrix, Vector

TAU = math.tau


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.curves, bpy.data.materials):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


def chaikin(pts, it=2):
    """Arredonda um perfil 2D. Ponto repetido = canto vivo preservado."""
    for _ in range(it):
        out = [pts[0]]
        for i in range(len(pts) - 1):
            a, b = Vector(pts[i]), Vector(pts[i + 1])
            if (b - a).length < 1e-9:
                out.append(tuple(a))
                out.append(tuple(a))
                continue
            out.append(tuple(a.lerp(b, 0.25)))
            out.append(tuple(a.lerp(b, 0.75)))
        out.append(pts[-1])
        pts = out
    res = [pts[0]]
    for p in pts[1:]:
        if (Vector(p) - Vector(res[-1])).length > 1e-7:
            res.append(p)
    return res


def _finish(name, bm, split_deg=35.0):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    if split_deg is not None:
        mod = obj.modifiers.new("split", "EDGE_SPLIT")
        mod.split_angle = math.radians(split_deg)
        mod.use_edge_sharp = True
    return obj


def lathe(name, prof, seg=48, rfunc=None, split_deg=35.0, smooth_it=2):
    """Malha de revolução. prof = [(raio, altura)], de baixo para cima por fora.
    rfunc(r, z, theta) -> r ou (r, z) deforma cada vértice (gomos, bico, serrilhado)."""
    if smooth_it:
        prof = chaikin(prof, smooth_it)
    bm = bmesh.new()
    rings = []
    for r, z in prof:
        if r < 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, z))])
            continue
        ring = []
        for j in range(seg):
            th = TAU * j / seg
            rr, zz = r, z
            if rfunc:
                v = rfunc(r, z, th)
                rr, zz = v if isinstance(v, tuple) else (v, z)
            ring.append(bm.verts.new((rr * math.cos(th), rr * math.sin(th), zz)))
        rings.append(ring)
    last = len(rings) - 1
    for i in range(last):
        A, B = rings[i], rings[i + 1]
        if len(A) == 1 and len(B) == 1:
            continue
        for j in range(seg):
            k = (j + 1) % seg
            if len(A) == 1:
                bm.faces.new((A[0], B[k], B[j]))
            elif len(B) == 1:
                bm.faces.new((A[j], A[k], B[0]))
            else:
                bm.faces.new((A[j], A[k], B[k], B[j]))
    return _finish(name, bm, split_deg)


def rrect(a, b, rc, n=5):
    """Contorno de retângulo arredondado (meia-largura a, meia-profundidade b)."""
    rc = max(min(rc, a * 0.999, b * 0.999), 0.0005)
    pts = []
    for cx, cy, start in ((a - rc, b - rc, 0), (-(a - rc), b - rc, 90),
                          (-(a - rc), -(b - rc), 180), (a - rc, -(b - rc), 270)):
        for k in range(n + 1):
            t = math.radians(start + 90.0 * k / n)
            pts.append((cx + rc * math.cos(t), cy + rc * math.sin(t)))
    return pts


def loft(name, rings, n=5, split_deg=35.0, cap_bottom=True, cap_top=True):
    """Seções de retângulo arredondado empilhadas: [(z, meia-largura, meia-prof., raio do canto)]."""
    bm = bmesh.new()
    loops = []
    for z, a, b, rc in rings:
        loops.append([bm.verts.new((x, y, z)) for x, y in rrect(a, b, rc, n)])
    m = len(loops[0])
    for i in range(len(loops) - 1):
        A, B = loops[i], loops[i + 1]
        for j in range(m):
            k = (j + 1) % m
            bm.faces.new((A[j], A[k], B[k], B[j]))
    if cap_bottom:
        c = bm.verts.new((0, 0, rings[0][0]))
        for j in range(m):
            bm.faces.new((c, loops[0][(j + 1) % m], loops[0][j]))
    if cap_top:
        c = bm.verts.new((0, 0, rings[-1][0]))
        for j in range(m):
            bm.faces.new((loops[-1][j], loops[-1][(j + 1) % m], c))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    return _finish(name, bm, split_deg)


def tube(name, points, radius, seg=10, resolution=8):
    """Tubo ao longo de uma curva suave (alças, canudos, arames)."""
    cu = bpy.data.curves.new(name + "_c", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = max(1, seg // 4)
    cu.use_fill_caps = True
    sp = cu.splines.new("NURBS")
    sp.points.add(len(points) - 1)
    for p, co in zip(sp.points, points):
        p.co = (co[0], co[1], co[2], 1.0)
    sp.use_endpoint_u = True
    sp.order_u = min(4, len(points))
    sp.resolution_u = resolution
    obj = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(obj)
    return to_mesh(obj)


def to_mesh(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    name = obj.name
    data = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    if isinstance(data, bpy.types.Curve):
        bpy.data.curves.remove(data)
    new = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(new)
    for p in me.polygons:
        p.use_smooth = True
    return new


def box(name, size, center, bevel=0.0, segments=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(center)
    obj = _finish(name, bm, 30.0)
    if bevel > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "NONE"
        obj.modifiers.move(len(obj.modifiers) - 1, 0)
    return obj


def join(name, objs):
    """Aplica modificadores e junta várias peças num objeto só."""
    meshes = []
    for o in objs:
        if o.type != "MESH" or o.modifiers:
            o = to_mesh_applied(o)
        meshes.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    out = bpy.context.view_layer.objects.active
    out.name = name
    out.data.name = name
    return out


def to_mesh_applied(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    name = obj.name
    mw = obj.matrix_world.copy()
    bpy.data.objects.remove(obj, do_unlink=True)
    new = bpy.data.objects.new(name, me)
    new.matrix_world = mw
    bpy.context.scene.collection.objects.link(new)
    return new


## Cópia de tudo que é salvo/exportado, para o usuário olhar fora do projeto.
MIRROR_DIR = os.path.join(os.path.expanduser("~"), "Downloads", "Pinguco_Modelos")
PROJECT_DIR = r"C:/Pinguco"


def _mirror(path):
    import shutil
    rel = os.path.relpath(path, PROJECT_DIR)
    parts = rel.replace("\\", "/").split("/")
    # assets/models/drinks/x.glb -> glb/drinks/x.glb ; art/blender/drinks/x.blend -> blend/drinks/x.blend
    sub = os.path.join("glb" if path.endswith(".glb") else "blend", *parts[-2:])
    dst = os.path.join(MIRROR_DIR, sub)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copy2(path, dst)


def bake(objs):
    """Aplica modificadores e transformações: cada peça sai com a geometria já no lugar
    (o Godot usa só a malha, sem o transform do nó)."""
    out = []
    for o in objs:
        name = o.name
        o = to_mesh_applied(o)
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix()
        o.name = name
        out.append(o)
    return out


def export_glb(path, objs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    objs = bake(objs)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_apply=True,
        export_materials="NONE", export_yup=True, export_normals=True, export_texcoords=False,
        export_animations=False, export_cameras=False, export_lights=False)
    _mirror(path)
    return objs


def save_copy(path):
    """Salva a cena atual num .blend separado sem trocar o arquivo aberto."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=path, copy=True, compress=True)
    _mirror(path)


def showcase_camera(cx, cz, dist, height=None):
    """Câmera e luzes para a vitrine (vista de frente, olhando para +Y)."""
    cam_data = bpy.data.cameras.new("Vitrine")
    cam_data.lens = 50
    cam = bpy.data.objects.new("Vitrine", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = (cx, -dist, cz + (height if height is not None else dist * 0.25))
    direction = Vector((cx, 0, cz)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    for i, (loc, energy) in enumerate((((cx - dist, -dist, dist), 300.0), ((cx + dist, -dist * 0.5, dist * 0.6), 150.0),
                                       ((cx, dist, dist), 200.0))):
        ld = bpy.data.lights.new("Luz%d" % i, "AREA")
        ld.energy = energy * dist * 0.6
        ld.size = dist
        lo = bpy.data.objects.new("Luz%d" % i, ld)
        lo.location = loc
        lo.rotation_euler = (Vector((cx, 0, cz)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.collection.objects.link(lo)


def preview_material(obj, color, alpha=1.0, metal=0.0, rough=0.5, emit=0.0):
    """Só para ver bonito no Blender; o .glb sai sem material."""
    key = "pv_%s" % obj.name
    mat = bpy.data.materials.get(key) or bpy.data.materials.new(key)
    if hasattr(mat, "use_nodes"):
        try:
            mat.use_nodes = True
        except Exception:
            pass
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None) or nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(bsdf.outputs[0], out.inputs[0])
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Alpha"].default_value = alpha
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if emit > 0:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0 and hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "BLENDED"
    mat.diffuse_color = (*color, alpha)
    obj.data.materials.clear()
    obj.data.materials.append(mat)


# =================================================================== coordenadas do Godot
# Os modelos de cenário são escritos como no Godot (x, y para cima, z para a frente) e
# G() converte para o Blender (x, -z, y).

def G(x, y, z):
    return Vector((x, -z, y))


def gtube(name, pts, r, seg=10, res=8):
    return tube(name, [tuple(G(*p)) for p in pts], r, seg=seg, resolution=res)


def mesh(name, verts, faces, split=30.0, solid=None, recalc=False):
    bm = bmesh.new()
    vs = [bm.verts.new(G(*v)) for v in verts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    if solid:
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=solid)
        recalc = True
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _finish(name, bm, split)


def place(obj, pos=(0, 0, 0), yaw_deg=0.0, axis_rot=None):
    """Posiciona em coordenadas do Godot (yaw = giro em torno do y do Godot)."""
    if axis_rot:
        obj.rotation_euler = axis_rot
    obj.location = G(*pos)
    if yaw_deg:
        obj.rotation_euler.z += math.radians(yaw_deg)
    return obj


def ring_y(name, r_in, r_out, y, h, seg=24):
    """Anel deitado (amarração de corda, faixa de metal)."""
    return lathe(name, [(r_in, y - h / 2), (r_out, y - h / 3), (r_out, y + h / 3), (r_in, y + h / 2),
                        (r_in, y - h / 2)], seg=seg, smooth_it=1)


def fringe(name, loop, top_y, length, out=0.0, step=0.11, thick=0.05):
    """Saia de palha pendurada ao longo de um contorno fechado (pontas alternadas)."""
    pts = []
    for i in range(len(loop)):
        a, b = Vector(loop[i]), Vector(loop[(i + 1) % len(loop)])
        n = max(1, int((b - a).length / step))
        for k in range(n):
            pts.append(a.lerp(b, k / n))
    c = sum(pts, Vector((0, 0))) / len(pts)
    verts, faces = [], []
    m = len(pts)
    for i, p in enumerate(pts):
        d = (p - c).normalized()
        o = p + d * out
        tip = length * (1.0 if i % 2 == 0 else 0.72) * (0.92 + 0.08 * math.sin(i * 1.7))
        verts.append((p.x, top_y, p.y))
        verts.append((o.x + d.x * 0.05, top_y - tip, o.y + d.y * 0.05))
    for i in range(m):
        j = (i + 1) % m
        faces.append((2 * i, 2 * j, 2 * j + 1, 2 * i + 1))
    return mesh(name, verts, faces, split=50.0, solid=thick)


def gbox(name, size, center, bevel=0.0, segments=2):
    """Caixa com tamanho e centro em coordenadas do Godot (a origem fica no centro, então
    grot() gira a caixa em volta dela mesma)."""
    o = box(name, (size[0], size[2], size[1]), (0, 0, 0), bevel, segments)
    o.location = G(*center)
    return o


def gcyl(name, r, h, base, seg=24, bevel=0.3):
    """Cilindro em pé (eixo y do Godot) com a base em `base`, bordas arredondadas."""
    e = min(r, h) * bevel
    prof = [(0, 0), (r - e, 0), (r, e), (r, h - e), (r - e, h), (0, h)]
    o = lathe(name, prof, seg=seg, smooth_it=1 if bevel > 0 else 0)
    o.location = G(*base)
    return o


def gsphere(name, r, center, scale=(1, 1, 1), seg=16):
    prof = [(r * math.sin(math.pi * i / 10), -r * math.cos(math.pi * i / 10)) for i in range(11)]
    o = lathe(name, prof, seg=seg, smooth_it=0)
    o.location = G(*center)
    o.scale = (scale[0], scale[2], scale[1])
    return o


def grot(obj, x=0.0, y=0.0, z=0.0):
    """Gira em graus nos eixos do Godot (x, y para cima, z para a frente)."""
    obj.rotation_mode = "XYZ"
    obj.rotation_euler = (math.radians(x), math.radians(-z), math.radians(y))
    return obj
