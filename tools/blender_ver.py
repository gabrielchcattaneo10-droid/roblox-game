"""Render no Blender do corpo em vários níveis (frente, lado, costas).

Uso: /opt/bpy-venv/bin/python -I tools/blender_ver.py cena.npz saida_prefixo
cena.npz: P (k, n, 3) posições de cada nível (sistema do jogo: y em cima, z frente), I (m, 3), short (m,) bool.
"""
import math
import sys

import bpy
import numpy as np

d = np.load(sys.argv[1])
P, I, short = d["P"], d["I"], d["short"]
saida = sys.argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 24
sc.cycles.use_denoising = False
k = len(P)
sc.render.resolution_x, sc.render.resolution_y = (1200 if k > 1 else 600), 800
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.14, 0.17, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
sc.world = w


def material(nome, cor, rough):
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = cor
    b.inputs["Roughness"].default_value = rough
    return m


pele = material("pele", (0.75, 0.48, 0.33, 1), 0.55)
verm = material("short", (0.6, 0.03, 0.03, 1), 0.7)
k = len(P)
objs = []
for j in range(k):
    V = P[j]
    Vb = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1)
    me = bpy.data.meshes.new(f"c{j}")
    me.from_pydata(Vb.tolist(), [], I.tolist())
    me.materials.append(pele)
    me.materials.append(verm)
    me.polygons.foreach_set("material_index", short.astype(np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(I), bool))
    me.update()
    ob = bpy.data.objects.new(f"c{j}", me)
    sc.collection.objects.link(ob)
    ob.location.x = (j - (k - 1) / 2) * 2.6
    objs.append(ob)

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(2.6 * k + 0.4, 6.0)
sc.collection.objects.link(cam)
sc.camera = cam
cam.location = (0, -20, 0.1)
cam.rotation_euler = (math.pi / 2, 0, 0)
for nome, energia, rot in (("chave", 4.0, (math.radians(55), 0, math.radians(-35))),
                           ("fundo", 1.5, (math.radians(60), 0, math.radians(150))),
                           ("lado", 1.2, (math.radians(80), 0, math.radians(80)))):
    lz = bpy.data.objects.new(nome, bpy.data.lights.new(nome, "SUN"))
    lz.data.energy = energia
    lz.rotation_euler = rot
    sc.collection.objects.link(lz)

for nome, ang in (("frente", 0.0), ("lado", math.pi / 2), ("costas", math.pi)):
    for ob in objs:
        ob.rotation_euler = (0, 0, ang)
    sc.render.filepath = f"{saida}_{nome}.png"
    bpy.ops.render.render(write_still=True)
