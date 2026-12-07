"""Confere o corpo do jogo como o Roblox vai usar: importa o corpo.glb, faz a pele crescer igual ao
src/client/pele.client.luau (lendo src/shared/MusculosPele.luau) e tira fotos de vários treinos, com pose de andar.

Uso: /opt/bpy-venv/bin/python -I tools/tronco/blender_jogo.py assets/corpo.glb saida_prefixo
"""
import base64
import math
import os
import re
import sys

import bpy
import numpy as np

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
DEPOIS_DO_100 = 1.2
texto = open(os.path.join(RAIZ, "src", "shared", "MusculosPele.luau")).read()
grupos = re.findall(r'\{ nome = "(\w+)", musculos = \{ ([^}]*) \} \}', texto)
grupos = [(n, re.findall(r'"(\w+)"', m)) for n, m in grupos]
partes = {}
for nome, dados in re.findall(r'\t(\w+) = \{ n = \d+,.*?dados = "([^"]*)"', texto, re.S):
    reg = np.frombuffer(base64.b64decode(dados), dtype=[("p", "<i2", 3), ("d", "<i2", 3), ("e", "<i2", 3),
                                                           ("m", "u1", 2), ("b", "u1")])
    partes[nome] = reg
PERNA = {"Gluteo", "RetoFemoral", "VastoLateral", "VastoMedial", "Adutores", "BicepsFemoral", "Semitendinoso",
         "GastrocnemioMedial", "GastrocnemioLateral", "Soleo", "TibialAnterior"}
CENAS = [
    ("0%", lambda m: 0.0), ("só perna 100%", lambda m: 1.0 if m in PERNA else 0.0),
    ("só cima 100%", lambda m: 0.0 if m in PERNA else 1.0), ("50%", lambda m: 0.5),
    ("100%", lambda m: 1.0), ("150%", lambda m: 1.5),
]
pose = "--pose" in sys.argv
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
for i, (titulo, valor) in enumerate(CENAS):
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=sys.argv[1])
    novos = [o for o in bpy.data.objects if o not in antes]
    g = [np.mean([valor(m) for m in ms]) for _, ms in grupos]
    arm = None
    for ob in novos:
        if ob.type == "ARMATURE":
            arm = ob
        if ob.type != "MESH":
            continue
        nome = ob.name.split("_Geo")[0]
        if nome not in partes:
            continue
        r = partes[nome]
        p = r["p"] / 10000.0
        d1, d2 = r["d"] / 10000.0, r["e"] / 10000.0
        gv = np.array([g[a - 1] * (1 - bb / 255) + g[c - 1] * bb / 255 for (a, c), bb in zip(r["m"], r["b"])])
        ate50 = np.clip(gv * 2, 0, 1)
        ate100 = np.clip(gv * 2 - 1, 0, 1) + DEPOIS_DO_100 * np.maximum(gv - 1, 0)
        novo = p + d1 * ate50[:, None] + d2 * ate100[:, None]
        V = np.array([v.co[:] for v in ob.data.vertices])
        Vj = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)   # Blender -> arquivo (y em cima)
        # cada ponto da malha acha o registro dele (mesma posição no 0%)
        from mathutils import kdtree
        kd = kdtree.KDTree(len(p))
        for k, q in enumerate(p):
            kd.insert(q, k)
        kd.balance()
        for v, q in zip(ob.data.vertices, Vj):
            co, k, dist = kd.find(q)
            if dist < 0.002:
                n = novo[k]
                v.co = (n[0], -n[2], n[1])
        ob.data.update()
    alvo = arm if arm else novos[0]
    raiz = [o for o in novos if o.parent is None]
    for o in raiz:
        o.location.x += (i - (len(CENAS) - 1) / 2) * 3.3
    if pose and arm:
        pb = arm.pose.bones
        for nome, eixo, ang in (("RightUpperLeg", 0, 30), ("LeftUpperLeg", 0, -25), ("RightLowerLeg", 0, -35),
                                ("RightUpperArm", 0, -25), ("LeftUpperArm", 0, 25), ("LeftLowerArm", 0, 30)):
            if nome in pb:
                pb[nome].rotation_mode = "XYZ"
                r_ = [0, 0, 0]
                r_[eixo] = math.radians(ang)
                pb[nome].rotation_euler = r_
mat_cor = (0.78, 0.6, 0.5, 1)
for m in bpy.data.materials:
    if m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = mat_cor
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 24
sc.render.resolution_x, sc.render.resolution_y = 2400, 720
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.14, 0.17, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
sc.world = w
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = 3.3 * len(CENAS)
sc.collection.objects.link(cam)
sc.camera = cam
for nome, energia, rot in (("chave", 3.5, (math.radians(50), 0, math.radians(-35))),
                           ("fundo", 1.5, (math.radians(65), 0, math.radians(150)))):
    lz = bpy.data.objects.new(nome, bpy.data.lights.new(nome, "SUN"))
    lz.data.energy = energia
    lz.rotation_euler = rot
    sc.collection.objects.link(lz)
for vista, y, rz in (("frente", -30, 0), ("costas", 30, math.pi)):
    cam.location = (0, y, 0.35)
    cam.rotation_euler = (math.pi / 2, 0, rz)
    sc.render.filepath = f"{sys.argv[2]}_{vista}.png"
    bpy.ops.render.render(write_still=True)
