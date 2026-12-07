"""Retopologia (QuadriFlow) e fotos do tronco: frente, 45°, lado e costas.

Uso: /opt/bpy-venv/bin/python -I tools/tronco/blender_tronco.py tronco_raw.npz saida_prefixo [faces]
Salva saida_prefixo.glb (malha em quadrados) e saida_prefixo.png (4 vistas).
"""
import math
import sys

import bpy
import numpy as np

d = np.load(sys.argv[1])
saida = sys.argv[2]
FACES = int(sys.argv[3]) if len(sys.argv) > 3 else 8000
TEXTURA = 2048
VOXELS = (0.018, 0.02, 0.016, 0.022, 0.025, 0.019, 0.03)   # tamanhos tentados no QuadriFlow

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
V = d["V"]
Vb = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1)     # Blender: z em cima, frente em -y
me = bpy.data.meshes.new("tronco")
me.from_pydata(Vb.tolist(), [], d["Q"].tolist())
me.validate()
me.update()
ob = bpy.data.objects.new("tronco", me)
sc.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=1e-5)
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
# alisa o "degrau" dos voxels sem perder volume
m = ob.modifiers.new("liso", "CORRECTIVE_SMOOTH")
m.iterations, m.factor, m.use_only_smooth = 2, 0.5, True
bpy.ops.object.modifier_apply(modifier=m.name)
# cópia com todo o detalhe: a malha nova encosta nela no fim
detalhe = ob.copy()
detalhe.data = ob.data.copy()
sc.collection.objects.link(detalhe)
detalhe.hide_render = True
import bmesh  # noqa: E402


def preparar(voxel):
    """Malha fechada, lisa e limpa para o QuadriFlow (o detalhe volta depois pelo encaixe)."""
    ob.data = detalhe.data.copy()
    m = ob.modifiers.new("liso", "SMOOTH")
    m.factor, m.iterations = 1.0, 3
    bpy.ops.object.modifier_apply(modifier=m.name)
    m = ob.modifiers.new("voxel", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    bpy.ops.object.modifier_apply(modifier=m.name)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    pedacos, visto = [], set()
    for v in bm.verts:
        if v.index in visto:
            continue
        pilha, grupo = [v], []
        visto.add(v.index)
        while pilha:
            u = pilha.pop()
            grupo.append(u)
            for e in u.link_edges:
                w = e.other_vert(u)
                if w.index not in visto:
                    visto.add(w.index)
                    pilha.append(w)
        pedacos.append(grupo)
    pedacos.sort(key=len)
    for g in pedacos[:-1]:
        bmesh.ops.delete(bm, geom=g, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    bpy.ops.object.mode_set(mode="EDIT")
    # pontos onde o voxel colou duas peles (não "manifold"): tira e fecha o buraco
    for _ in range(4):
        bpy.ops.mesh.select_mode(type="VERT")
        bpy.ops.mesh.select_all(action="DESELECT")
        bpy.ops.mesh.select_non_manifold(extend=False, use_wire=True, use_boundary=False,
                                         use_multi_face=True, use_non_contiguous=True, use_verts=True)
        if ob.data.total_vert_sel == 0:
            break
        bpy.ops.mesh.select_more()
        bpy.ops.mesh.delete(type="VERT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.fill_holes(sides=0)
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.dissolve_degenerate(threshold=1e-4)   # faces quase sem área fazem o QuadriFlow recusar
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")


# retopologia em quadrados; se o QuadriFlow recusar, tenta outro tamanho de voxel
for voxel in VOXELS:
    preparar(voxel)
    antes = len(ob.data.polygons)
    bpy.ops.object.quadriflow_remesh(target_faces=FACES, use_preserve_sharp=False, use_mesh_symmetry=False, seed=1)
    if len(ob.data.polygons) != antes and len(ob.data.polygons) < 1.5 * FACES:
        print("QuadriFlow ok com voxel", voxel)
        break
m = ob.modifiers.new("encaixe", "SHRINKWRAP")
m.target, m.wrap_method = detalhe, "NEAREST_SURFACEPOINT"
bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.shade_smooth()
assert len(ob.data.polygons) < 1.5 * FACES, "QuadriFlow falhou"
print("retopo:", len(ob.data.polygons), "faces,", len(ob.data.vertices), "pontos")

# material neutro
mat = bpy.data.materials.new("neutro")
mat.use_nodes = True
b = mat.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.62, 0.62, 0.64, 1)
b.inputs["Roughness"].default_value = 0.5
ob.data.materials.append(mat)

# fibras e detalhe fino: "assados" num mapa de normais (textura) a partir da malha detalhada
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.012)
bpy.ops.object.mode_set(mode="OBJECT")
img = bpy.data.images.new("normais", TEXTURA, TEXTURA)
nos = mat.node_tree.nodes
no_img = nos.new("ShaderNodeTexImage")
no_img.image = img
no_img.image.colorspace_settings.name = "Non-Color"
nos.active = no_img
detalhe.hide_render = False
bpy.ops.object.select_all(action="DESELECT")
detalhe.select_set(True)
ob.select_set(True)
bpy.context.view_layer.objects.active = ob
sc.render.bake.use_selected_to_active = True
sc.render.bake.cage_extrusion = 0.04
sc.render.bake.max_ray_distance = 0.08
sc.render.bake.margin = 24
bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
img.filepath_raw = saida + "_normal.png"
img.file_format = "PNG"
img.save()
bpy.data.objects.remove(detalhe)
nmap = nos.new("ShaderNodeNormalMap")
mat.node_tree.links.new(no_img.outputs["Color"], nmap.inputs["Color"])
mat.node_tree.links.new(nmap.outputs["Normal"], b.inputs["Normal"])
ob.select_set(True)

bpy.ops.export_scene.gltf(filepath=saida + ".glb", use_selection=True, export_apply=True)

# malha pronta (para o jogo): pontos nas coordenadas do script, faces e UV de cada canto
me = ob.data
Vr = np.array([v.co[:] for v in me.vertices])
F = [list(p.vertices) for p in me.polygons]
uv = np.array([d.uv[:] for d in me.uv_layers.active.data])
cantos = [list(p.loop_indices) for p in me.polygons]
np.savez(saida + "_retopo.npz", V=np.stack([Vr[:, 0], Vr[:, 2], -Vr[:, 1]], 1),
         F=np.array(F, dtype=object), L=np.array(cantos, dtype=object), UV=uv)
if "--sem-fotos" in sys.argv:
    sys.exit(0)

sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 32
sc.cycles.use_denoising = False
Vf = np.array([v.co[:] for v in ob.data.vertices])
lo_, hi_ = Vf.min(0), Vf.max(0)
larg, alt = (hi_[0] - lo_[0]) * 1.1, (hi_[2] - lo_[2]) * 1.08
sc.render.resolution_y = 900 if alt > 4 else 700
sc.render.resolution_x = int(sc.render.resolution_y * max(larg, alt * 0.6) / alt)
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.14, 0.17, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
sc.world = w
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(larg, alt)
sc.collection.objects.link(cam)
sc.camera = cam
cam.location = (0, -20, (lo_[2] + hi_[2]) / 2)
cam.rotation_euler = (math.pi / 2, 0, 0)
for nome, energia, rot in (("chave", 3.5, (math.radians(50), 0, math.radians(-35))),
                           ("fundo", 1.5, (math.radians(65), 0, math.radians(150))),
                           ("topo", 1.2, (math.radians(10), 0, 0))):
    lz = bpy.data.objects.new(nome, bpy.data.lights.new(nome, "SUN"))
    lz.data.energy = energia
    lz.rotation_euler = rot
    sc.collection.objects.link(lz)
fotos = []
for nome, ang in (("frente", 0), ("45", 45), ("lado", 90), ("costas", 180)):
    ob.rotation_euler = (0, 0, math.radians(ang))
    sc.render.filepath = f"{saida}_{nome}.png"
    bpy.ops.render.render(write_still=True)
