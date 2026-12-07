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
m.iterations, m.factor, m.use_only_smooth = 8, 0.5, True
bpy.ops.object.modifier_apply(modifier=m.name)
# malha fechada e limpa (o QuadriFlow precisa), depois retopologia em quadrados
m = ob.modifiers.new("voxel", "REMESH")
m.mode, m.voxel_size = "VOXEL", 0.02
bpy.ops.object.modifier_apply(modifier=m.name)
import bmesh  # noqa: E402
bm = bmesh.new()
bm.from_mesh(ob.data)
# fica só o maior pedaço e tira pontos/arestas soltos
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
ruins = [e for e in bm.edges if not e.is_manifold]
print("pedaços:", len(pedacos), "arestas ruins:", len(ruins))
bm.to_mesh(ob.data)
bm.free()
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_mode(type="VERT")
bpy.ops.mesh.select_all(action="DESELECT")
bpy.ops.mesh.select_non_manifold(extend=False, use_wire=True, use_boundary=True, use_multi_face=True,
                                 use_non_contiguous=True, use_verts=True)
print("pontos ruins:", ob.data.total_vert_sel)
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.quadriflow_remesh(target_faces=FACES, use_preserve_sharp=False, use_mesh_symmetry=False, seed=1)
m = ob.modifiers.new("encaixe", "SHRINKWRAP")
bpy.ops.object.shade_smooth()
assert len(ob.data.polygons) < 3 * FACES, "QuadriFlow falhou"
print("retopo:", len(ob.data.polygons), "faces,", len(ob.data.vertices), "pontos")

# material neutro
mat = bpy.data.materials.new("neutro")
mat.use_nodes = True
b = mat.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.62, 0.62, 0.64, 1)
b.inputs["Roughness"].default_value = 0.5
ob.data.materials.append(mat)
ob.modifiers.remove(m)

bpy.ops.export_scene.gltf(filepath=saida + ".glb", use_selection=True, export_apply=True)

sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 32
sc.cycles.use_denoising = False
sc.render.resolution_x, sc.render.resolution_y = 600, 700
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.14, 0.17, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
sc.world = w
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = 4.4
sc.collection.objects.link(cam)
sc.camera = cam
cam.location = (0, -20, 0.9)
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
