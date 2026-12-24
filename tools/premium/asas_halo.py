"""Asas de Nike e Halo solar (visuais da loja de Robux). Espaço da parte do corpo (Roblox): x direita, y cima, +z costas.
  flatpak run org.blender.Blender -b -P tools/premium/asas_halo.py -- assets/premium/visuais.glb previa.png"""
import math
import sys

import bpy
import numpy as np
from mathutils import Vector

glb, previa = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene
PARTES = {}


def juntar(nome, V, F):
    v, f = PARTES.setdefault(nome, ([], []))
    b = len(v)
    v.extend(V)
    f.extend([tuple(b + i for i in q) for q in F])


def tubo(nome, pts, raios, lados=10, achata=1.0):
    """tubo por pontos; achata < 1 deixa fino em z"""
    pts = [np.array(p, float) for p in pts]
    V, F = [], []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        a = np.cross(d, [0, 0, 1.0]); a /= np.linalg.norm(a)
        b = np.cross(d, a)
        for k in range(lados):
            t = 2 * math.pi * k / lados
            V.append(p + (a * math.cos(t) + b * math.sin(t) * achata) * raios[i])
    for i in range(len(pts) - 1):
        for k in range(lados):
            q = (k + 1) % lados
            F.append((i * lados + k, i * lados + q, (i + 1) * lados + q, (i + 1) * lados + k))
    V += [pts[0], pts[-1]]
    n, u = len(V) - 2, (len(pts) - 1) * lados
    for k in range(lados):
        q = (k + 1) % lados
        F += [(n, q, k), (n + 1, u + k, u + q)]
    juntar(nome, V, F)


def pena(nome, base, ang, comp, larg, z, curva=0.18, esp=0.03):
    """lâmina curva: raiz em base, apontando para ang (0 = para fora, -90 graus = para baixo)"""
    n = 11
    linhas = []
    for i in range(n):
        t = i / (n - 1)
        a = ang - curva * t * t
        d = np.array([math.cos(a), math.sin(a), 0.0])
        lado = np.array([-d[1], d[0], 0.0])
        w = larg * (0.35 + 0.65 * min(1, t * 3.2)) * math.sqrt(max(0, 1 - max(0, (t - 0.72) / 0.28) ** 2))
        c = np.array(base, float) + d * comp * t + np.array([0, 0, z + 0.16 * comp * t * t])
        linhas.append((c, lado, max(w, 0.004)))
    V, F = [], []
    for c, lado, w in linhas:
        for s, h in ((-1, 0), (-0.5, esp * 0.8), (0, esp), (0.5, esp * 0.8), (1, 0), (0, -esp * 0.6)):
            V.append(c + lado * w * s + np.array([0, 0, h]))
    for i in range(n - 1):
        for k in range(6):
            q = (k + 1) % 6
            F.append((i * 6 + k, i * 6 + q, i * 6 + 6 + q, i * 6 + 6 + k))
    F += [tuple(range(5, -1, -1)), tuple(range((n - 1) * 6, n * 6))]
    juntar(nome, V, F)
    # a haste de ouro no meio da pena
    if nome == "Asas_Pena" and comp > 1:
        tubo("Asas_Ouro", [linhas[i][0] + np.array([0, 0, esp + 0.002]) for i in (0, 3, 6, 8)], [0.016, 0.014, 0.01, 0.005], 5)


# ---------------------------------------------------------------- asa direita (a esquerda é espelhada no fim)
BRACO = [(0.16, 0.0, 0.0), (0.34, 0.5, 0.06), (0.7, 0.98, 0.16), (1.16, 1.24, 0.28), (1.62, 1.26, 0.4)]


def no_braco(t):
    x = t * (len(BRACO) - 1)
    i = min(int(x), len(BRACO) - 2)
    return np.array(BRACO[i]) * (1 - (x - i)) + np.array(BRACO[i + 1]) * (x - i)


graus = math.radians
for k in range(15):  # penas longas
    t = k / 14
    pena("Asas_Pena", no_braco(0.08 + 0.92 * t), graus(-98 + 104 * t ** 1.25), 1.05 + 0.95 * math.sin(math.pi * (0.18 + 0.62 * t)), 0.15, 0.02 + 0.004 * (k % 2))
for k in range(12):  # cobertura
    t = k / 11
    pena("Asas_Pena2", no_braco(0.06 + 0.92 * t), graus(-92 + 96 * t ** 1.2), 0.66 + 0.3 * math.sin(math.pi * t), 0.13, 0.07 + 0.004 * (k % 2))
for k in range(12):  # ombro dourado
    t = k / 11
    pena("Asas_Ouro", no_braco(0.04 + 0.92 * t), graus(-86 + 88 * t ** 1.2), 0.36 + 0.12 * math.sin(math.pi * t), 0.1, 0.12 + 0.004 * (k % 2))
finos = [no_braco(i / 16) + np.array([0, 0.01, 0.12]) for i in range(17)]
tubo("Asas_Ouro", finos, [0.1 - 0.05 * i / 16 for i in range(17)], 10)
# (cada lado é uma malha: batem na dobradiça do ombro, src/client/asas.client.luau)
for nome in list(PARTES):
    V, F = PARTES.pop(nome)
    PARTES[nome + "_D"] = (V, F)
    PARTES[nome + "_E"] = ([v * np.array([-1, 1, 1]) for v in V], [tuple(q[::-1]) for q in F])


# ---------------------------------------------------------------- halo (centro na origem, no plano xy)
def anel(nome, r, meia, esp, n=72):
    pts = [np.array([math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n), 0]) for i in range(n)]
    V, F = [], []
    perfil = [(-meia, -esp), (-meia, esp * 0.6), (-meia * 0.5, esp), (meia * 0.5, esp), (meia, esp * 0.6), (meia, -esp)]
    for p in pts:
        for a, h in perfil:
            V.append(p * (r + a) + np.array([0, 0, -h]))  # a face trabalhada olha para a frente (-z)
    m = len(perfil)
    for i in range(n):
        j = (i + 1) % n
        for k in range(m):
            q = (k + 1) % m
            F.append((i * m + k, j * m + k, j * m + q, i * m + q))
    juntar(nome, V, F)


anel("Halo_Ouro", 0.98, 0.1, 0.045)
anel("Halo_Ouro", 0.76, 0.03, 0.03)
anel("Halo_Luz", 0.865, 0.02, 0.03)
for i in range(32):
    a = 2 * math.pi * i / 32
    d, l = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0])
    grande = i % 4 == 0
    ponta, w = (1.72, 0.085) if grande else ((1.44, 0.06) if i % 2 == 0 else (1.26, 0.04))
    r0 = 1.05
    V = [d * r0 + l * w, d * r0 - l * w, d * (r0 + (ponta - r0) * 0.3) + l * w * 1.25, d * (r0 + (ponta - r0) * 0.3) - l * w * 1.25, d * ponta,
         d * (r0 + 0.06) + np.array([0, 0, -0.05]), d * (r0 + (ponta - r0) * 0.3) + np.array([0, 0, -0.05]), d * r0 + np.array([0, 0, 0.03]), d * (r0 + (ponta - r0) * 0.3) + np.array([0, 0, 0.03])]
    F = [(0, 2, 6, 5), (3, 1, 5, 6), (2, 4, 6), (4, 3, 6), (1, 0, 5), (2, 0, 7, 8), (1, 3, 8, 7), (4, 2, 8), (3, 4, 8), (0, 1, 7)]
    juntar("Halo_Ouro", V, F)
for i in range(16):  # contas no anel
    a = 2 * math.pi * (i + 0.5) / 16
    c = np.array([math.cos(a) * 0.98, math.sin(a) * 0.98, -0.05])
    tubo("Halo_Luz" if i % 2 else "Halo_Ouro", [c + np.array([0, 0, 0.02]), c + np.array([0, 0, -0.012]), c + np.array([0, 0, -0.022])], [0.045, 0.042, 0.022], 8)

COR = {"Asas_Pena": (0.93, 0.88, 0.76, 0, 0.55), "Asas_Pena2": (0.98, 0.95, 0.88, 0, 0.55), "Asas_Ouro": (0.76, 0.47, 0.07, 1, 0.3), "Halo_Ouro": (0.76, 0.47, 0.07, 1, 0.3), "Halo_Luz": (1, 0.8, 0.35, 0, 0.4)}
objs = {}
for nome, (V, F) in PARTES.items():
    m = bpy.data.meshes.new(nome)
    m.from_pydata([(v[0], -v[2], v[1]) for v in V], [], F)  # Roblox -> Blender
    m.validate(); m.update()
    o = bpy.data.objects.new(nome, m); cena.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.shade_auto_smooth(angle=math.radians(40))
    mat = bpy.data.materials.new(nome); mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    r, g, z, metal, asp = COR[nome.removesuffix("_D").removesuffix("_E")]
    b.inputs["Base Color"].default_value = (r, g, z, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = asp
    m.materials.append(mat)
    objs[nome] = o
    c, t = [(min(v[i] for v in V) + max(v[i] for v in V)) / 2 for i in range(3)], [max(v[i] for v in V) - min(v[i] for v in V) for i in range(3)]
    print("MALHA", nome, "tris", sum(len(f) - 2 for f in F), "centro", [round(x, 4) for x in c], "tamanho", [round(x, 4) for x in t])
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_apply=True)
# prévia: as asas e o halo lado a lado, de costas
for nome, o in objs.items():
    if nome.startswith("Halo"):
        o.location.x = 4.2; o.location.z = 0.4; o.rotation_euler.z = math.pi
cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 9.5
c = bpy.data.objects.new("c", cam); cena.collection.objects.link(c); cena.camera = c
c.location = (1.4, -12, 0.6); c.rotation_euler = (math.radians(90), 0, 0)
for ang, e in (((50, 10, 30), 4), ((70, 0, -40), 2)):
    l = bpy.data.lights.new("s", "SUN"); l.energy = e
    lo = bpy.data.objects.new("s", l); lo.rotation_euler = [math.radians(a) for a in ang]; cena.collection.objects.link(lo)
w = bpy.data.worlds.new("w"); cena.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.2, 0.24, 0.32, 1)
cena.render.engine = "CYCLES"; cena.cycles.samples = 24
cena.render.resolution_x, cena.render.resolution_y = 1300, 620
cena.render.filepath = previa
bpy.ops.render.render(write_still=True)
