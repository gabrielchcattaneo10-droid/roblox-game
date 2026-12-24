"""Moldura do minimapa (anel de bronze com a grega e o frontão do Norte) e a placa do nome do lugar.
  flatpak run --filesystem=home org.blender.Blender -b --python-exit-code 1 -P CAMINHO/moldura_blender.py -- PASTA FONTE.ttf [amostras]
(o Blender do flatpak não vê as fontes do sistema: copie a Noto Serif Bold para a PASTA)
Sai moldura.png (1024: o buraco do mapa tem raio 0,775 da metade) e placa.png (1024 x 256), com fundo transparente."""
import math
import os
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
PASTA, FONTE, AMOSTRAS = args[0], args[1], int(args[2]) if len(args) > 2 else 96
bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene


def material(nome, cor, aspero=0.32, escuro=0.25, metal=1.0):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metal
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.05
    ru = nt.nodes.new("ShaderNodeTexNoise"); ru.inputs["Scale"].default_value = 9; ru.inputs["Detail"].default_value = 6
    rampa = nt.nodes.new("ShaderNodeValToRGB")
    rampa.color_ramp.elements[0].position, rampa.color_ramp.elements[1].position = 0.35, 0.95
    rampa.color_ramp.elements[0].color = [c * escuro for c in cor] + [1]
    rampa.color_ramp.elements[1].color = list(cor) + [1]
    mult = nt.nodes.new("ShaderNodeMath"); mult.operation = "MULTIPLY_ADD"
    mult.inputs[1].default_value, mult.inputs[2].default_value = 0.35, 0.80
    vezes = nt.nodes.new("ShaderNodeMath"); vezes.operation = "MULTIPLY"
    nt.links.new(ru.outputs[0], mult.inputs[0]); nt.links.new(mult.outputs[0], vezes.inputs[0]); nt.links.new(ao.outputs["AO"], vezes.inputs[1])
    nt.links.new(vezes.outputs[0], rampa.inputs[0]); nt.links.new(rampa.outputs[0], b.inputs["Base Color"])
    asp = nt.nodes.new("ShaderNodeMath"); asp.operation = "MULTIPLY_ADD"
    asp.inputs[1].default_value, asp.inputs[2].default_value = 0.35, aspero - 0.12
    nt.links.new(ru.outputs[0], asp.inputs[0]); nt.links.new(asp.outputs[0], b.inputs["Roughness"])
    return m


BRONZE = material("bronze", (0.50, 0.25, 0.10), 0.36)
OURO = material("ouro", (1.0, 0.66, 0.22), 0.27, 0.3)
FUNDO = material("fundo", (0.030, 0.022, 0.024), 0.5, 0.5, 0.4)
RUBI = material("rubi", (0.40, 0.012, 0.03), 0.16, 0.5, 0.35)


def obj(nome, verts, faces, mat, liso=False, chanfro=0.0):
    me = bpy.data.meshes.new(nome); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(nome, me); cena.collection.objects.link(o); me.materials.append(mat)
    if liso:
        me.shade_smooth()
    if chanfro:
        b = o.modifiers.new("b", "BEVEL"); b.width, b.segments, b.limit_method = chanfro, 3, "ANGLE"
    return o


def torno(perfil, mat, n=256):
    """perfil: (raio, altura) em volta de Z"""
    k = len(perfil); v, f = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        v += [(r * math.cos(a), r * math.sin(a), z) for r, z in perfil]
    for i in range(n):
        for j in range(k - 1):
            p, q = i * k + j, ((i + 1) % n) * k + j
            f.append((p, q, q + 1, p + 1))
    return obj("torno", v, f, mat, True)


def cordao(r, z, raio, mat):
    return torno([(r + raio * math.cos(t), z + raio * math.sin(t)) for t in [math.pi * (1 - i / 12) for i in range(13)]], mat)


def extrudar(pts, z0, z1, mat, chanfro=0.006):
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    if area < 0:
        pts = pts[::-1]
    v = [(x, y, z0) for x, y in pts] + [(x, y, z1) for x, y in pts]
    f = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return obj("ext", v, f, mat, False, chanfro)


def bola(x, y, z, r, mat, achata=0.6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=(x, y, z))
    o = bpy.context.object; o.scale.z = achata; o.data.materials.append(mat); o.data.shade_smooth()


def texto(t, x, y, z, tam, mat):
    c = bpy.data.curves.new("t", "FONT"); c.body = t; c.size = tam; c.align_x, c.align_y = "CENTER", "CENTER"
    c.extrude, c.bevel_depth = 0.012, 0.004
    c.font = bpy.data.fonts.load(FONTE)
    o = bpy.data.objects.new("t", c); o.location = (x, y, z); cena.collection.objects.link(o); c.materials.append(mat)


# uma volta da grega em quadradinhos: (u0, u1, v0, v1) de 0 a 1
GREGA = [(0.0, 1.0, 0.0, 0.14), (0.0, 0.13, 0.0, 1.0), (0.0, 0.76, 0.86, 1.0), (0.63, 0.76, 0.30, 1.0), (0.32, 0.76, 0.30, 0.44), (0.32, 0.45, 0.30, 0.66)]


def grega_em_volta(r0, r1, voltas, z0, z1, mat, pular):
    passo = 2 * math.pi / voltas
    for i in range(voltas):
        a0 = i * passo
        if pular(a0 + passo / 2):
            continue
        for u0, u1, v0, v1 in GREGA:
            u1 = min(u1, 1.0)
            ra, rb = r0 + (r1 - r0) * v0, r0 + (r1 - r0) * v1
            m = 4
            pts = [(ra, a0 + passo * (u0 + (u1 - u0) * k / m)) for k in range(m + 1)] + [(rb, a0 + passo * (u1 - (u1 - u0) * k / m)) for k in range(m + 1)]
            extrudar([(r * math.cos(a), r * math.sin(a)) for r, a in pts], z0, z1, mat, 0.003)


def moldura():
    # corpo: filete de dentro, canal escuro com a grega e o cordão de fora
    torno([(0.775, 0.0), (0.775, 0.045), (0.785, 0.062), (0.800, 0.066), (0.812, 0.050), (0.815, 0.030)], OURO)
    torno([(0.812, 0.030), (0.905, 0.030)], FUNDO)
    torno([(0.902, 0.030), (0.906, 0.060), (0.918, 0.078), (0.935, 0.078), (0.948, 0.060), (0.952, 0.02), (0.952, 0.0)], BRONZE)
    cordao(0.927, 0.076, 0.010, OURO)
    norte = math.pi / 2

    def longe(a, onde, folga):
        return abs((a - onde + math.pi) % (2 * math.pi) - math.pi) > folga
    grega_em_volta(0.822, 0.898, 44, 0.028, 0.050, OURO, lambda a: not all(longe(a, b, f) for b, f in ((norte, 0.25), (0, 0.105), (math.pi, 0.105), (-norte, 0.105))))
    # leste, sul e oeste: um broche em losango com o botão de ouro
    for a in (0, math.pi, -norte):
        c, s = math.cos(a), math.sin(a)

        def p(r, t):
            return (r * c - t * s, r * s + t * c)
        extrudar([p(0.772, 0), p(0.865, -0.075), p(0.965, 0), p(0.865, 0.075)], 0.02, 0.092, BRONZE, 0.012)
        x, y = p(0.865, 0)
        bola(x, y, 0.094, 0.030, OURO)
    # norte: um frontão de templo com acrotérios e a letra
    y0 = 0.775
    extrudar([(-0.205, y0), (0.205, y0), (0.205, y0 + 0.045), (-0.205, y0 + 0.045)], 0.02, 0.105, BRONZE, 0.008)
    extrudar([(-0.215, y0 + 0.045), (0.215, y0 + 0.045), (0.0, 0.975)], 0.02, 0.120, OURO, 0.010)
    extrudar([(-0.150, y0 + 0.060), (0.150, y0 + 0.060), (0.0, 0.942)], 0.105, 0.126, FUNDO, 0.004)
    bola(-0.205, y0 + 0.058, 0.118, 0.022, OURO); bola(0.205, y0 + 0.058, 0.118, 0.022, OURO); bola(0, 0.973, 0.115, 0.020, OURO)
    texto("N", 0, y0 + 0.099, 0.128, 0.140, OURO)


def placa():
    # tábua romana com alças em rabo de andorinha
    L, A = 0.80, 0.150

    def corpo(l, a, abre):
        return [(-l, -a), (l, -a), (l, -a * 0.34), (l + abre, -a * 0.86), (l + abre, a * 0.86), (l, a * 0.34), (l, a), (-l, a), (-l, a * 0.34), (-l - abre, a * 0.86), (-l - abre, -a * 0.86), (-l, -a * 0.34)]
    extrudar(corpo(L, A, 0.150), 0.0, 0.055, BRONZE, 0.014)
    extrudar([(-L + 0.03, -A + 0.028), (L - 0.03, -A + 0.028), (L - 0.03, A - 0.028), (-L + 0.03, A - 0.028)], 0.05, 0.068, OURO, 0.006)
    extrudar([(-L + 0.044, -A + 0.042), (L - 0.044, -A + 0.042), (L - 0.044, A - 0.042), (-L + 0.044, A - 0.042)], 0.06, 0.071, FUNDO, 0.003)
    for s in (-1, 1):
        bola(s * (L + 0.092), 0, 0.055, 0.034, RUBI, 0.8)
        cordao_x = s * (L + 0.092)
        o = cordao(0.040, 0.054, 0.009, OURO); o.location.x = cordao_x


def luzes():
    w = bpy.data.worlds.new("w"); cena.world = w; w.use_nodes = True
    nt = w.node_tree; g = nt.nodes.new("ShaderNodeTexGradient"); co = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (0, math.radians(-90), math.radians(35))
    r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color = (0.10, 0.07, 0.05, 1); r.color_ramp.elements[1].color = (1.0, 0.92, 0.8, 1)
    r.color_ramp.elements[0].position, r.color_ramp.elements[1].position = 0.2, 0.8
    nt.links.new(co.outputs["Generated"], mp.inputs[0]); nt.links.new(mp.outputs[0], g.inputs[0]); nt.links.new(g.outputs[0], r.inputs[0])
    nt.links.new(r.outputs[0], nt.nodes["Background"].inputs[0]); nt.nodes["Background"].inputs[1].default_value = 1.1
    for pos, forca, tam in (((-2.2, 2.6, 2.6), 150, 1.4), ((2.5, -1.5, 3), 45, 2.5), ((0, 0, 4.5), 40, 3)):
        l = bpy.data.lights.new("l", "AREA"); l.energy, l.size = forca, tam
        o = bpy.data.objects.new("l", l); o.location = pos; cena.collection.objects.link(o)
        d = -o.location; o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def render(nome, larg, alt, escala):
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = escala
    o = bpy.data.objects.new("c", c); o.location = (0, 0, 5); cena.collection.objects.link(o); cena.camera = o
    r = cena.render; r.engine = "CYCLES"; cena.cycles.samples = AMOSTRAS; cena.cycles.use_denoising = True
    r.resolution_x, r.resolution_y, r.film_transparent = larg, alt, True
    r.image_settings.color_mode = "RGBA"; cena.view_settings.view_transform = "Standard"
    r.filepath = os.path.join(PASTA, nome); bpy.ops.render.render(write_still=True)


for fazer, nome, larg, alt, escala in ((moldura, "moldura.png", 1024, 1024, 2.0), (placa, "placa.png", 1024, 192, 2.0)):
    for o in list(cena.collection.objects):
        bpy.data.objects.remove(o)
    fazer(); luzes(); render(nome, larg, alt, escala)
