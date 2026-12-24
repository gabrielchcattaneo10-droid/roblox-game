"""Folha de prévia: os níveis de um item, lado a lado, no corpo "Man".
  blender -b -P evolucao_previa.py -- arquivo.glb tabela.luau saida.png Item[,Item2] "x,y,z>x,y,z" [largura de cada um]
(câmera no espaço do tronco: x = direita do corpo, y = cima, -z = frente)"""
import json
import math
import os
import re
import sys

import bpy
import numpy as np
from mathutils import Vector

arq, tab, saida, itens, cam, *resto = sys.argv[sys.argv.index("--") + 1:]
larg = int(resto[0]) if resto else 340
icone = int(resto[1]) if len(resto) > 1 else 0  # nível: em vez da folha, só ele, sem o corpo e com fundo transparente (ícone)
bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=arq)
T = {}
for m in re.finditer(r"(\w+) = \{ parte = \"(\w+)\", centro = Vector3.new\(([^)]*)\)", open(tab).read()):
    T[m[1]] = (m[2], [float(x) for x in m[3].split(",")])
corpo = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "musculos", "corpo_man.json")))
pos = {}
for k, p in corpo.items():
    pos[k] = np.array(p["pos"], float)
    if "Right" in k:
        pos[k.replace("Right", "Left")] = pos[k] * [-1, 1, 1]
pos["Head"] = np.array([0, 1.585, 0.0])
bl = lambda v: Vector((v[0], -v[2], v[1]))  # noqa: E731
pele = bpy.data.materials.new("pele"); pele.use_nodes = True
pele.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.60, 0.33, 0.19, 1)
pele.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.6
objs = []
for k, p in corpo.items():
    for l in ((1, -1) if "Right" in k else (1,)):
        V = (np.array(p["v"]).reshape(-1, 3) + p["pos"]) * [l, 1, 1]
        F = np.array(p["f"]).reshape(-1, 3)
        m = bpy.data.meshes.new(k); m.from_pydata([tuple(bl(v)) for v in V], [], (F if l == 1 else F[:, ::-1]).tolist()); m.materials.append(pele)
        o = bpy.data.objects.new("corpo_" + k, m); cena.collection.objects.link(o)
bpy.ops.mesh.primitive_cylinder_add(radius=0.58, depth=1.18, location=(0, 0, 1.585), vertices=48)
h = bpy.context.object; h.data.materials.append(pele); mo = h.modifiers.new("b", "BEVEL"); mo.width = 0.14; mo.segments = 4; mo.limit_method = "ANGLE"
luz = bpy.data.materials.new("luz"); luz.use_nodes = True
b = luz.node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value = (1, 0.75, 0.35, 1); b.inputs["Emission Strength"].default_value = 4
nossos = {}
for o in list(bpy.data.objects):
    if o.name in T:
        parte, c = T[o.name]
        extra = np.array([0, 0.8, 0.52]) if o.name.startswith("ZeusCapa") else np.array([0, -0.04, -0.60]) if o.name.startswith("MedalhaNivel") else 0
        o.location = bl(pos[parte] + c + extra)
        if "_Luz" in o.name:
            o.data.materials.clear(); o.data.materials.append(luz)
        nossos[o.name] = o; o.hide_render = True
w = bpy.data.worlds.new("w"); cena.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.47, 0.55, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
for e, a, f in ((4.0, (0.8, 0.1, 0.6), 0.1), (1.8, (0.9, 0, -2.0), 0.3), (2.2, (1.0, 0, 2.8), 0.2)):
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.angle = f
    o = bpy.data.objects.new("s", l); o.rotation_euler = a; cena.collection.objects.link(o)
if icone:
    cena.render.film_transparent = True; cena.render.image_settings.color_mode = "RGBA"
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name not in nossos:
            o.hide_render = True
C = bpy.data.cameras.new("c"); C.lens = 60; co = bpy.data.objects.new("c", C); cena.collection.objects.link(co); cena.camera = co
de, para = [bl([float(x) for x in s.split(",")]) for s in cam.split(">")]
co.location = de; co.rotation_euler = (para - de).to_track_quat("-Z", "Y").to_euler()
cena.render.engine = "CYCLES"; cena.cycles.samples = 20; cena.cycles.use_denoising = True; cena.cycles.max_bounces = 3
cena.render.threads_mode = "FIXED"; cena.render.threads = 2
cena.render.resolution_x = larg; cena.render.resolution_y = int(larg * (1 if icone else 1.15))
cena.view_settings.view_transform = "Standard"
ims = []
for n in ([icone] if icone else range(1, 6)):
    for nome, o in nossos.items():
        i, k = nome.split("_")[:2]
        o.hide_render = not (i in itens.split(",") and int(k) == n) or bool(icone and nome.endswith("_E"))
    cena.render.filepath = f"{saida}.{n}.png"; bpy.ops.render.render(write_still=True)
