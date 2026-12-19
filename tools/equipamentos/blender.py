"""Chamado por gerar.py: grava as texturas das peças e exporta o .glb.  blender -b -P blender.py -- pasta saida.glb"""
import glob
import os
import sys

import bpy
import numpy as np

pasta, saida = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene
cena.render.engine = "CYCLES"
cena.cycles.samples = 1
cena.render.bake.margin = 8
ESPELHAR = ("Sandalia", "Tornozeleira", "Cadarco")


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def malha(nome, V, T, UV=None):
    V = np.c_[V[:, 0], -V[:, 2], V[:, 1]]  # Roblox -> Blender (o glTF desfaz)
    m = bpy.data.meshes.new(nome)
    m.vertices.add(len(V)); m.vertices.foreach_set("co", V.astype(np.float32).ravel())
    m.loops.add(len(T) * 3); m.loops.foreach_set("vertex_index", T.astype(np.int32).ravel())
    m.polygons.add(len(T)); m.polygons.foreach_set("loop_start", np.arange(0, len(T) * 3, 3, dtype=np.int32))
    if UV is not None:
        m.uv_layers.new(name="UV").data.foreach_set("uv", UV[T.ravel()].astype(np.float32).ravel())
    m.update(); m.validate(); m.shade_smooth()
    o = bpy.data.objects.new(nome, m)
    cena.collection.objects.link(o)
    return o


def imagem(nome, dados, dado=True):
    n = dados.shape[0]
    i = bpy.data.images.new(nome, n, n)
    if dado:
        i.colorspace_settings.name = "Non-Color"
    i.pixels.foreach_set(np.dstack([dados, np.ones((n, n))]).astype(np.float32).ravel())
    i.filepath_raw = os.path.join(pasta, nome + ".jpg")
    i.file_format = "JPEG"
    i.save(quality=95)  # o envio aceita até 20 MB
    i.pack()
    return i


def material(nome, cor, normal, rm):
    """cor (sRGB 0 a 1), normal (0 a 1) e aspereza/metal (n, n, 2)."""
    mat = bpy.data.materials.new(nome); mat.use_nodes = True
    nt = mat.node_tree; b = nt.nodes["Principled BSDF"]

    def tex(img):
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = img
        return t
    nt.links.new(tex(imagem(nome + "_Cor", cor, False)).outputs[0], b.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(imagem(nome + "_Normal", normal)).outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    s = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex(imagem(nome + "_ORM", np.dstack([np.ones(rm.shape[:2]), rm]))).outputs[0], s.inputs[0])
    nt.links.new(s.outputs[1], b.inputs["Roughness"]); nt.links.new(s.outputs[2], b.inputs["Metallic"])
    return mat


def assar(nome, z):
    alta, baixa = malha(nome + "_alta", z["V"], z["T"]), malha(nome, z["bV"], z["bT"])
    n = int(z["res"])
    me = alta.data
    for k, v in (("Cor", z["C"]), ("RM", np.c_[z["C"][:, 0] * 0, z["R"], z["M"]])):
        a = me.color_attributes.new(k, "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.c_[v, np.ones(len(v))].astype(np.float32).ravel())
    mat = bpy.data.materials.new("alta"); mat.use_nodes = True
    nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission"); vc = nt.nodes.new("ShaderNodeVertexColor")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.12; ao.samples = 32; ao.only_local = True
    nt.links.new(em.outputs[0], out.inputs[0]); nt.links.new(vc.outputs[0], em.inputs[0])
    me.materials.append(mat)
    # UV da baixa
    bpy.ops.object.select_all(action="DESELECT")
    baixa.select_set(True); bpy.context.view_layer.objects.active = baixa
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.003, margin_method="FRACTION")
    bpy.ops.object.mode_set(mode="OBJECT")
    mb = bpy.data.materials.new("baixa"); mb.use_nodes = True
    alvo = mb.node_tree.nodes.new("ShaderNodeTexImage"); mb.node_tree.nodes.active = alvo
    baixa.data.materials.append(mb)
    alta.select_set(True); bpy.context.view_layer.objects.active = baixa

    def passe(tipo, camada=None):
        img = bpy.data.images.new("t", n, n, float_buffer=True); img.colorspace_settings.name = "Non-Color"
        alvo.image = img
        nt.links.new((vc if camada else ao).outputs[0], em.inputs[0])
        if camada:
            vc.layer_name = camada
        cena.cycles.samples = 1 if camada or tipo == "NORMAL" else 8
        bpy.ops.object.bake(type=tipo, use_selected_to_active=True, cage_extrusion=0.012, max_ray_distance=0.035, normal_space="TANGENT")
        p = np.empty(n * n * 4, np.float32); img.pixels.foreach_get(p); bpy.data.images.remove(img)
        return p.reshape(n, n, 4)[..., :3].astype(float)
    cor, rm, sombra, normal = passe("EMIT", "Cor"), passe("EMIT", "RM"), passe("EMIT"), passe("NORMAL")
    cor = np.clip(cor * (0.65 + 0.35 * np.clip(sombra, 0, 1)), 0, 1)
    bpy.data.objects.remove(alta); bpy.data.meshes.remove(me)
    baixa.data.materials.clear(); baixa.data.materials.append(material(nome, cor, normal, rm[..., 1:]))
    return baixa


def centrar(o):
    V = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get("co", V); V = V.reshape(-1, 3)
    o.data.vertices.foreach_set("co", (V - (V.min(0) + V.max(0)) / 2).ravel()); o.data.update()


finais = []
for a in sorted(glob.glob(os.path.join(pasta, "assar_*.npz"))):
    nome = os.path.basename(a)[6:-4]
    print("assando", nome, flush=True)
    o = assar(nome, np.load(a)); finais.append(o)
    if nome in ESPELHAR:
        e = o.copy(); e.data = o.data.copy(); e.name = e.data.name = nome + "_E"
        cena.collection.objects.link(e)
        V = np.empty(len(e.data.vertices) * 3, np.float32); e.data.vertices.foreach_get("co", V)
        V[0::3] *= -1; e.data.vertices.foreach_set("co", V); e.data.flip_normals(); e.data.update()
        finais.append(e)
mats = {}
for a in sorted(glob.glob(os.path.join(pasta, "mecha_*.npz"))):
    z = np.load(a); nome = os.path.basename(a)[6:-4]; at = str(z["atlas"])
    if at not in mats:
        t = np.load(os.path.join(pasta, f"atlas_{at}.npz"))
        mats[at] = material("Pelo_" + at, t["cor"], t["normal"], np.dstack([t["asp"], np.zeros_like(t["asp"])]))
    o = malha(nome, z["V"], z["T"], z["UV"]); o.data.materials.append(mats[at]); finais.append(o)
for o in finais:
    centrar(o)
bpy.ops.object.select_all(action="DESELECT")
for o in finais:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=saida, export_format="GLB", use_selection=True, export_image_format="AUTO", export_yup=True, export_tangents=False)
