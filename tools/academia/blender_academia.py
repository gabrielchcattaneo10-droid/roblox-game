"""Renderiza a academia exportada por tools/academia/mock.luau (peças, luzes e hora do dia). Uso: veja ver.sh."""
import sys, math
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
linhas = [l.strip() for l in open(sys.argv[1]) if l.startswith(("P|", "L|", "S|"))]
saida = sys.argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
M = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x, y, z) -> Blender (x, -z, y)
mats = {}
def material(cor, mat, transp, refl):
    k = (round(cor[0], 3), round(cor[1], 3), round(cor[2], 3), mat, transp, refl)
    if k in mats: return mats[k]
    m = bpy.data.materials.new(str(len(mats)))
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in cor], 1)
    mat = mat.replace("Enum.", "")
    rough = {"Material.Marble": 0.3, "Material.Metal": 0.35, "Material.Glass": 0.05, "Material.Slate": 0.7}.get(mat, 0.6)
    b.inputs["Roughness"].default_value = rough
    if mat == "Material.Metal": b.inputs["Metallic"].default_value = 0.9
    if mat == "Material.Glass": b.inputs["Metallic"].default_value = 0.8
    if mat == "Material.Neon":
        b.inputs["Emission Color"].default_value = (*cor, 1)
        b.inputs["Emission Strength"].default_value = 8
    mats[k] = m
    return m
def cubo():
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); return bm
def cil():
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.5, radius2=0.5, depth=1)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))  # eixo z -> x
    return bm
def bola():
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.5); return bm
def cunha():
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (-.5, .5, .5), (.5, .5, .5)]]
    for f in [(0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2), (0, 4, 5, 1)]:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm
formas = {}
for l in linhas:
    c = l.split("|")
    if c[0] == "P":
        classe, nome, forma = c[1], c[2], c[3]
        S = [float(v) for v in c[4].split(",")]; P = [float(v) for v in c[5].split(",")]
        R = [float(v) for v in c[6].split(",")]; cor = [float(v) for v in c[7].split(",")]
        transp = float(c[9])
        if transp >= 0.99: continue
        if classe == "WedgePart": bm = cunha(); S2 = S
        elif forma.endswith("Cylinder"): bm = cil(); d = min(S[1], S[2]); S2 = [S[0], d, d]
        elif forma.endswith("Ball"): bm = bola(); d = min(S); S2 = [d, d, d]
        else: bm = cubo(); S2 = S
        bmesh.ops.scale(bm, vec=S2, verts=bm.verts)
        Rm = Matrix(((R[0], R[1], R[2]), (R[3], R[4], R[5]), (R[6], R[7], R[8])))
        T = (M @ Rm).to_4x4(); T.translation = M @ Vector(P)
        bm.transform(T)
        me = bpy.data.meshes.new(nome); bm.to_mesh(me); bm.free()
        me.materials.append(material(cor, c[8], transp, float(c[10])))
        ob = bpy.data.objects.new(nome, me); sc.collection.objects.link(ob)
    elif c[0] == "L":
        P = [float(v) for v in c[2].split(",")]
        if c[1] == "PointLight":
            lz = bpy.data.objects.new("luz", bpy.data.lights.new("luz", "POINT"))
            lz.data.energy = 2500; lz.data.color = (1, 0.65, 0.35); lz.data.shadow_soft_size = 0.6
            lz.location = M @ Vector((P[0], P[1] + 1.2, P[2])); sc.collection.objects.link(lz)
    elif c[0] == "S":
        hora = float(c[1])
sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", "SUN"))
sol.data.energy = 4.5; sol.data.color = (1, 0.85, 0.65); sol.data.angle = math.radians(2)
# fim de tarde: sol baixo vindo do oeste (Roblox -X) e um pouco do sul
sol.rotation_euler = (math.radians(58), 0, math.radians(-70))
sc.collection.objects.link(sol)
w = bpy.data.worlds.new("w"); w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.75, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 1.2
sc.world = w
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
try:
    sc.cycles.denoiser = "OPENIMAGEDENOISE"
except Exception: pass
sc.render.resolution_x, sc.render.resolution_y = 1280, 720
sc.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
def olhar(de, para, lente=18):
    de, para = M @ Vector(de), M @ Vector(para)
    cam.location = de; cam.data.lens = lente
    cam.rotation_euler = (para - de).to_track_quat("-Z", "Y").to_euler()
for nome, de, para, lente in (("dentro", (0, 9, 33), (0, 6, -30), 16), ("fora", (30, 14, 105), (0, 10, 30), 24),
                               ("lado", (-30, 8, 20), (20, 4, -15), 16)):
    olhar(de, para, lente)
    sc.render.filepath = f"{saida}_{nome}.png"
    bpy.ops.render.render(write_still=True)
