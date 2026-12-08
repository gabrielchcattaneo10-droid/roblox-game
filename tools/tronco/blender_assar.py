"""Mapa de normais (fibras e detalhe fino) do corpo de 50%, na malha do jogo (mesmas UV em todos os níveis).

Uso: /opt/bpy-venv/bin/python -I tools/tronco/blender_assar.py niveis.npz corpo50_detalhado.npz saida.png
"""
import sys

import bpy
import numpy as np

TEXTURA = 2048
n = np.load(sys.argv[1], allow_pickle=True)
raw = np.load(sys.argv[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def malha(nome, V, F):
    Vb = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1)
    me = bpy.data.meshes.new(nome)
    me.from_pydata(Vb.tolist(), [], [list(f) for f in F])
    me.validate()
    ob = bpy.data.objects.new(nome, me)
    sc.collection.objects.link(ob)
    return ob


det = malha("detalhe", raw["V"], raw["Q"])
bpy.context.view_layer.objects.active = det
det.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=1e-5)
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
m = det.modifiers.new("liso", "CORRECTIVE_SMOOTH")
m.iterations, m.factor, m.use_only_smooth = 2, 0.5, True
bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.shade_smooth()

ob = malha("jogo", n["P50"], n["F"])
uvl = ob.data.uv_layers.new()
uv = n["UV"]
for p, cs in zip(ob.data.polygons, n["L"]):
    for li, c in zip(p.loop_indices, cs):
        uvl.data[li].uv = uv[c]
for p in ob.data.polygons:
    p.use_smooth = True
mat = bpy.data.materials.new("pele")
mat.use_nodes = True
ob.data.materials.append(mat)
img = bpy.data.images.new("normais", TEXTURA, TEXTURA)
no = mat.node_tree.nodes.new("ShaderNodeTexImage")
no.image = img
img.colorspace_settings.name = "Non-Color"
mat.node_tree.nodes.active = no
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
bpy.ops.object.select_all(action="DESELECT")
det.select_set(True)
ob.select_set(True)
bpy.context.view_layer.objects.active = ob
sc.render.bake.use_selected_to_active = True
sc.render.bake.cage_extrusion = 0.04
sc.render.bake.max_ray_distance = 0.08
sc.render.bake.margin = 24
bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
img.filepath_raw = sys.argv[3]
img.file_format = "PNG"
img.save()
