"""Prévia das estátuas:  blender -b -P ver_blender.py -- pasta_npz saida.png [nome...]   (cada .npz: V, T por parte)"""
import glob, math, os, sys
import bpy, mathutils
import numpy as np
pasta, saida, *nomes = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
mats = {}
for k, c, metal, rug in (("M", (0.62, 0.57, 0.48), 0, .6), ("O", (0.83, 0.55, 0.16), 1, .35), ("E", (0.08, 0.06, 0.05), 0, .6), ("W", (0.2, 0.1, 0.05), 0, .7), ("B", (0.5, 0.2, 0.08), 0, .7)):
    m = bpy.data.materials.new(k); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rug; mats[k] = m
arqs = [os.path.join(pasta, n + ".npz") for n in nomes] or sorted(glob.glob(pasta + "/*.npz"))
passo = float(os.environ.get("PASSO", 9.5))
VISTAS = [int(v) for v in os.environ.get("VISTAS", "20,-60").split(",")]
ALTO = float(os.environ.get("ALTO", 15.5))
for i, a in enumerate(arqs):
    d = np.load(a)
    for parte in sorted({k.split("|")[0] for k in d.files}):
        V, T = d[parte + "|V"], d[parte + "|T"]
        for j, giro in enumerate(VISTAS):   # três vistas
            g = math.radians(giro); c, s = math.cos(g), math.sin(g)
            X = np.c_[V[:, 0] * c + V[:, 2] * s, V[:, 1], -V[:, 0] * s + V[:, 2] * c]
            B = np.c_[-X[:, 0] + (i * len(VISTAS) + j) * passo, X[:, 2], X[:, 1]]  # frente (-Z) para -Y
            m = bpy.data.meshes.new("m"); m.from_pydata(B.tolist(), [], T[:, ::-1].tolist()); m.shade_smooth()
            o = bpy.data.objects.new("o", m); sc.collection.objects.link(o)
            m.materials.append(mats["O" if parte.endswith("Ouro") else "E" if parte.endswith("Escuro") else "W" if parte.endswith("Madeira") else "B" if parte.endswith("Barro") else "M"])
n = len(arqs) * len(VISTAS)
sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.render.threads_mode = "FIXED"; sc.render.threads = 10
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.45, 0.6, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.45
sol = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sol.data.energy = 2.4; sol.rotation_euler = (0.8, 0.15, -0.6); sc.collection.objects.link(sol)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(n * passo, ALTO)
cam.location = ((n - 1) * passo / 2, -60, float(os.environ.get("MEIO", ALTO / 2 - 0.4))); cam.rotation_euler = (math.radians(90), 0, 0)
sc.render.resolution_x = min(1900, 480 * n); sc.render.resolution_y = int(sc.render.resolution_x * ALTO / (n * passo))
sc.view_settings.view_transform = "Standard"
sc.render.filepath = saida; bpy.ops.render.render(write_still=True)
