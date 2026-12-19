"""Prévia rápida no Blender das malhas altas (cor por vértice), vestidas no corpo. Uso interno de ver.sh:
blender -b -P previa.py -- pasta saida.png "x,y,z>x,y,z;..." [largura] arquivo.npz[@dx,dy,dz] ..."""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

pasta, saida, cams, larg, *arqs = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def malha(nome, V, T, C=None, R=None, M=None, cor=None):
    # Roblox (Y para cima, frente -Z) -> Blender (Z para cima, frente -Y): (x, y, z) -> (-x, z, y)?? mantém a mão: (x, z, y) espelha
    V = np.c_[V[:, 0], -V[:, 2], V[:, 1]]
    m = bpy.data.meshes.new(nome)
    m.vertices.add(len(V)); m.vertices.foreach_set("co", V.astype(np.float32).ravel())
    m.loops.add(len(T) * 3); m.loops.foreach_set("vertex_index", T.astype(np.int32).ravel())
    m.polygons.add(len(T)); m.polygons.foreach_set("loop_start", np.arange(0, len(T) * 3, 3, dtype=np.int32))
    m.update(); m.validate()
    m.shade_smooth()
    mat = bpy.data.materials.new(nome); mat.use_nodes = True
    nt = mat.node_tree; b = nt.nodes["Principled BSDF"]
    if C is not None:
        a = m.color_attributes.new("Cor", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.c_[lin(C), np.ones(len(C))].astype(np.float32).ravel())
        rm = m.color_attributes.new("RM", "FLOAT_COLOR", "POINT")
        rm.data.foreach_set("color", np.c_[R, M, M, M].astype(np.float32).ravel())
        n1 = nt.nodes.new("ShaderNodeVertexColor"); n1.layer_name = "Cor"
        n2 = nt.nodes.new("ShaderNodeVertexColor"); n2.layer_name = "RM"
        s = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(n1.outputs[0], b.inputs["Base Color"]); nt.links.new(n2.outputs[0], s.inputs[0])
        nt.links.new(s.outputs[0], b.inputs["Roughness"]); nt.links.new(s.outputs[1], b.inputs["Metallic"])
    else:
        b.inputs["Base Color"].default_value = (*lin(cor), 1); b.inputs["Roughness"].default_value = 0.6
    m.materials.append(mat)
    o = bpy.data.objects.new(nome, m); cena.collection.objects.link(o)
    return o


corpo = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "musculos", "corpo_man.json")))
PELE = (0.85, 0.62, 0.45)
for nome, p in corpo.items():
    for lado in ((1, -1) if "Right" in nome else (1,)):
        V = (np.array(p["v"]) + p["pos"]) * [lado, 1, 1]
        T = np.array(p["f"])
        malha(nome, V, T if lado == 1 else T[:, ::-1], cor=PELE)
# cabeça de bloco arredondado do avatar (1,16 x 1,18 x 1,17), com olhos só para dar a escala
bpy.ops.mesh.primitive_cylinder_add(radius=0.58, depth=1.18, location=(0, 0, 1.585), vertices=64)
h = bpy.context.object
mod = h.modifiers.new("b", "BEVEL"); mod.width = 0.14; mod.segments = 5; mod.limit_method = "ANGLE"
mt = bpy.data.materials.new("cab"); mt.use_nodes = True; mt.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*lin(PELE), 1)
h.data.materials.append(mt); h.data.shade_smooth()
for s in (1, -1):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.06, location=(0.2 * s, -0.545, 1.63)); bpy.context.object.scale = (1, 0.4, 0.8)
    mo = bpy.data.materials.new("olho"); mo.use_nodes = True; mo.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.01, 0.01, 0.01, 1)
    bpy.context.object.data.materials.append(mo)

if arqs[0] == "glb":  # o .glb final, com as texturas, vestido pelo EquipamentosMalhas.luau
    import re
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    txt = open(os.path.join(raiz, "src", "shared", "EquipamentosMalhas.luau"), encoding="utf-8").read()
    pos = {k: np.array(v["pos"]) for k, v in corpo.items()}
    pos["Head"] = np.array([0, 1.585, 0.02])
    for k in list(pos):
        if k.startswith("Right"):
            pos["Left" + k[5:]] = pos[k] * [-1, 1, 1]
    bpy.ops.import_scene.gltf(filepath=os.path.join(raiz, "assets", "equipamentos.glb"))
    fora = [a[1:] for a in arqs[1:]]
    for nome, parte, c in re.findall(r'(\w+) = \{ parte = "(\w+)", centro = Vector3.new\(([^)]*)\)', txt):
        o = bpy.data.objects[nome]
        if any(nome.startswith(f) for f in fora):
            bpy.data.objects.remove(o); continue
        p = pos[parte] + np.array([float(x) for x in c.split(",")])
        if nome == "Medalhao":
            p = p + [0, -0.04, -0.58]
        if nome == "LeaoCapa":
            p = p + [0, 0.80, 0.52]
        o.location = (p[0], -p[2], p[1])
    arqs = []
for a in arqs:
    a, _, d = a.partition("@")
    d = np.array([float(x) for x in d.split(",")]) if d else 0
    z = np.load(os.path.join(pasta, a))
    malha(a, z["V"] + d, z["T"], z["C"], z["R"], z["M"])

w = bpy.data.worlds.new("w"); cena.world = w; w.use_nodes = True
nt = w.node_tree
bg = nt.nodes["Background"]
tc = nt.nodes.new("ShaderNodeTexCoord"); gr = nt.nodes.new("ShaderNodeTexGradient"); mp = nt.nodes.new("ShaderNodeMapping")
mp.inputs["Rotation"].default_value = (0, math.radians(90), 0)
ra = nt.nodes.new("ShaderNodeValToRGB")
ra.color_ramp.elements[0].color = (0.9, 0.95, 1.0, 1); ra.color_ramp.elements[1].color = (0.10, 0.08, 0.07, 1)
ra.color_ramp.elements[0].position = 0.1; ra.color_ramp.elements[1].position = 0.75
nt.links.new(tc.outputs["Generated"], mp.inputs[0]); nt.links.new(mp.outputs[0], gr.inputs[0]); nt.links.new(gr.outputs[0], ra.inputs[0])
nt.links.new(ra.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = 0.7
for loc, e, t in (((-4, -5, 6), 450, 2), ((5, -3, 3), 200, 2), ((2, 5, 5), 350, 2)):
    l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = t
    o = bpy.data.objects.new("l", l); o.location = loc; cena.collection.objects.link(o)
    o.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

cena.render.engine = "CYCLES"; cena.cycles.samples = 24; cena.cycles.use_denoising = True
cena.view_settings.view_transform = "Standard"
cena.render.resolution_x = cena.render.resolution_y = int(larg)
cam = bpy.data.cameras.new("c"); cam.lens = 60; co = bpy.data.objects.new("c", cam); cena.collection.objects.link(co); cena.camera = co
fotos = []
for k, c in enumerate(cams.split(";")):
    p, q = [Vector((v[0], -v[2], v[1])) for v in ([float(x) for x in y.split(",")] for y in c.split(">"))]
    co.location = p; co.rotation_euler = (q - p).to_track_quat("-Z", "Y").to_euler()
    cena.render.filepath = f"{pasta}/_f{k}.png"; bpy.ops.render.render(write_still=True)
    i = bpy.data.images.load(cena.render.filepath); n = int(larg)
    b = np.empty(n * n * 4, np.float32); i.pixels.foreach_get(b); fotos.append(b.reshape(n, n, 4))
t = np.concatenate(fotos, axis=1)
i = bpy.data.images.new("s", t.shape[1], t.shape[0]); i.pixels.foreach_set(t.ravel()); i.filepath_raw = saida; i.file_format = "PNG"; i.save()
