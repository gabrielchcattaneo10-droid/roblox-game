"""Fotos de vários corpos lado a lado (mesma malha): frente, lado e costas.

Uso: /opt/bpy-venv/bin/python -I tools/tronco/blender_niveis.py corpos.npz saida_prefixo [normal.png]
corpos.npz: F (faces), L (cantos), UV e C0, C1, ... (pontos de cada corpo, coordenadas do script).
"""
import math
import sys

import bpy
import numpy as np

d = np.load(sys.argv[1], allow_pickle=True)
saida = sys.argv[2]
normal = sys.argv[3] if len(sys.argv) > 3 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
mat = bpy.data.materials.new("pele")
mat.use_nodes = True
b = mat.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.62, 0.62, 0.64, 1)
b.inputs["Roughness"].default_value = 0.5
if normal:
    nos = mat.node_tree.nodes
    im = nos.new("ShaderNodeTexImage")
    im.image = bpy.data.images.load(normal)
    im.image.colorspace_settings.name = "Non-Color"
    nm = nos.new("ShaderNodeNormalMap")
    mat.node_tree.links.new(im.outputs["Color"], nm.inputs["Color"])
    mat.node_tree.links.new(nm.outputs["Normal"], b.inputs["Normal"])
F = [list(f) for f in d["F"]]
L = [list(c) for c in d["L"]]
uv = d["UV"]
nomes = sorted([k for k in d.files if k.startswith("C")], key=lambda k: int(k[1:]))
obs = []
larg = 0
for i, k in enumerate(nomes):
    V = d[k]
    Vb = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1)
    me = bpy.data.meshes.new(k)
    me.from_pydata(Vb.tolist(), [], F)
    uvl = me.uv_layers.new()
    for f, cs in zip(me.polygons, L):
        for li, c in zip(f.loop_indices, cs):
            uvl.data[li].uv = uv[c]
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(k, me)
    sc.collection.objects.link(ob)
    obs.append(ob)
    larg = max(larg, np.ptp(V[:, 0]))
esp = larg * 1.08
alt = max(np.ptp(d[k][:, 1]) for k in nomes) * 1.06
y0 = min(d[k][:, 1].min() for k in nomes)
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 24
sc.cycles.use_denoising = False
sc.render.resolution_y = 800
sc.render.resolution_x = int(800 * esp * len(nomes) / alt)
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.14, 0.17, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
sc.world = w
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(esp * len(nomes), alt)
sc.collection.objects.link(cam)
sc.camera = cam
cam.location = (0, -30, y0 + alt / 2 - 0.05)
cam.rotation_euler = (math.pi / 2, 0, 0)
for nome, energia, rot in (("chave", 3.5, (math.radians(50), 0, math.radians(-35))),
                           ("fundo", 1.5, (math.radians(65), 0, math.radians(150))),
                           ("topo", 1.2, (math.radians(10), 0, 0))):
    lz = bpy.data.objects.new(nome, bpy.data.lights.new(nome, "SUN"))
    lz.data.energy = energia
    lz.rotation_euler = rot
    sc.collection.objects.link(lz)
for vista, ang in (("frente", 0), ("lado", 90), ("costas", 180)):
    for i, ob in enumerate(obs):
        ob.location = ((i - (len(obs) - 1) / 2) * esp, 0, 0)
        ob.rotation_euler = (0, 0, math.radians(ang))
    sc.render.filepath = f"{saida}_{vista}.png"
    bpy.ops.render.render(write_still=True)
