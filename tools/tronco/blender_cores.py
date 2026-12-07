"""Fotos (frente e costas) da malha pintada por ponto: confere partes do R15 e regiões dos músculos.

Uso: /opt/bpy-venv/bin/python -I tools/tronco/blender_cores.py cores.npz saida_prefixo
cores.npz: V (pontos, coordenadas do script), F (faces) e C (cor RGB de cada ponto, 0..1).
"""
import math
import sys

import bpy
import numpy as np

d = np.load(sys.argv[1], allow_pickle=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
V = d["V"]
me = bpy.data.meshes.new("m")
me.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1).tolist(), [], [list(f) for f in d["F"]])
cor = me.color_attributes.new("cor", "FLOAT_COLOR", "POINT")
for i, c in enumerate(d["C"]):
    cor.data[i].color = (*c, 1)
for p in me.polygons:
    p.use_smooth = True
mat = bpy.data.materials.new("c")
mat.use_nodes = True
nos = mat.node_tree.nodes
at = nos.new("ShaderNodeVertexColor")
at.layer_name = "cor"
mat.node_tree.links.new(at.outputs["Color"], nos["Principled BSDF"].inputs["Base Color"])
me.materials.append(mat)
obs = []
for i in range(2):
    ob = bpy.data.objects.new(f"m{i}", me)
    sc.collection.objects.link(ob)
    obs.append(ob)
larg, alt = np.ptp(V[:, 0]) * 1.1, np.ptp(V[:, 1]) * 1.06
obs[0].location = (-larg / 2, 0, 0)
obs[1].location = (larg / 2, 0, 0)
obs[1].rotation_euler = (0, 0, math.pi)
sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "CYCLES"
sc.render.engine = "CYCLES"
sc.cycles.samples = 16
sc.render.resolution_y = 800
sc.render.resolution_x = int(800 * 2 * larg / alt)
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
sc.world = w
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(2 * larg, alt)
sc.collection.objects.link(cam)
sc.camera = cam
cam.location = (0, -30, V[:, 1].min() + alt / 2)
cam.rotation_euler = (math.pi / 2, 0, 0)
lz = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
lz.data.energy = 2
lz.rotation_euler = (math.radians(30), 0, math.radians(-20))
sc.collection.objects.link(lz)
sc.render.filepath = sys.argv[2] + ".png"
bpy.ops.render.render(write_still=True)
