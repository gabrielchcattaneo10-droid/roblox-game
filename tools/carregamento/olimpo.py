"""Cenário da tela de carregamento: o Monte Olimpo em camadas, renderizado no Blender (Cycles).

    flatpak run org.blender.Blender -b -P tools/carregamento/olimpo.py -- PASTA [largura] [amostras] [camada ...]

Camadas (PNG com transparência): montanhas, templo, nuvem1..nuvem3 (soltas, passam atrás do templo), mar (nuvens da
frente). O céu, o sol e a composição final saem de artes.py. As estátuas são as de assets/templo.glb.
"""
import math
import os
import random
import re
import sys

import bpy
from mathutils import Matrix, Vector, noise

args = sys.argv[sys.argv.index("--") + 1:]
PASTA = args[0]
LARG = int(args[1]) if len(args) > 1 else 960
AMOSTRAS = int(args[2]) if len(args) > 2 else 24
QUAIS = args[3:]
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene


# ------------------------------------------------------------------------------------------------ materiais
def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (1,)


def material(nome, cor, rug=0.6, metal=0.0, cor2=None, escala=0.4, brilho=0.0, contraste=(0.35, 0.65)):
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = srgb(cor)
    b.inputs["Roughness"].default_value = rug
    b.inputs["Metallic"].default_value = metal
    if brilho:
        b.inputs["Emission Color"].default_value = srgb(cor)
        b.inputs["Emission Strength"].default_value = brilho
    if cor2:
        t = n.new("ShaderNodeTexCoord")
        r = n.new("ShaderNodeTexNoise")
        r.inputs["Scale"].default_value = escala
        r.inputs["Detail"].default_value = 5
        c = n.new("ShaderNodeValToRGB")
        c.color_ramp.elements[0].position, c.color_ramp.elements[1].position = contraste
        c.color_ramp.elements[0].color, c.color_ramp.elements[1].color = srgb(cor2), srgb(cor)
        l.new(t.outputs["Object"], r.inputs["Vector"])
        l.new(r.outputs["Fac"], c.inputs["Fac"])
        l.new(c.outputs["Color"], b.inputs["Base Color"])
    return m


M = {
    "marmore": material("marmore", "F6EBDA", 0.55, cor2="E4D2BA", escala=0.25),
    "pedra": material("pedra", "E6D3B6", 0.8, cor2="CDB592", escala=0.5),
    "degrau": material("degrau", "F0E0C6", 0.75),
    "ouro": material("ouro", "E8A838", 0.32, 0.85),
    "telha": material("telha", "C4693C", 0.75, cor2="A8512E", escala=0.8),
    "azul": material("azul", "2F5F9C", 0.6),
    "vinho": material("vinho", "8E2A34", 0.7),
    "fundo": material("fundo", "C9A878", 0.8),
    "luz": material("luz", "FFC25A", 1, brilho=7),
    "rocha": material("rocha", "A48C7C", 0.95, cor2="6E6270", escala=0.16),
    "grama": material("grama", "8DA64A", 0.95, cor2="5F8238", escala=0.3),
    "folha": material("folha", "5E8A3C", 0.9, cor2="3C662F", escala=0.7),
    "cipreste": material("cipreste", "3F6B3A", 0.9, cor2="284B30", escala=0.8),
    "oliva": material("oliva", "93A35F", 0.9, cor2="66803F", escala=0.8),
    "tronco": material("tronco", "7A5638", 0.95),
    "flor": material("flor", "D9708F", 0.9, cor2="B04A78", escala=1.2),
}


# ------------------------------------------------------------------------------------------------ geometria (tudo junto por material)
class Lote:
    def __init__(self):
        self.p = {}

    def add(self, mat, vs, fs, liso=False):
        V, F, S = self.p.setdefault(mat, ([], [], []))
        b = len(V)
        V += [tuple(v) for v in vs]
        F += [[b + i for i in f] for f in fs]
        S += [liso] * len(fs)

    def caixa(self, mat, x0, x1, y0, y1, z0, z1):
        vs = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
        self.add(mat, vs, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])

    def torno(self, mat, cx, cy, perfil, n=32, canelura=0.0, liso=True):
        """perfil: [(z, raio)]; canelura: fundo das caneluras (fração do raio), só para fustes."""
        vs, fs = [], []
        for z, r in perfil:
            for i in range(n):
                a = 2 * math.pi * i / n
                k = r * (1 - canelura * (i % 2)) if canelura else r
                vs.append((cx + k * math.cos(a), cy + k * math.sin(a), z))
        for j in range(len(perfil) - 1):
            for i in range(n):
                k = (i + 1) % n
                fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
        t = (len(perfil) - 1) * n
        fs.append(tuple(range(t, t + n)))
        self.add(mat, vs, fs, liso and not canelura)

    def prisma(self, mat, tri, y0, y1):
        n = len(tri)
        vs = [(x, y0, z) for x, z in tri] + [(x, y1, z) for x, z in tri]
        self.add(mat, vs, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)])

    def objetos(self, chanfro=0.0):
        r = []
        for mat, (V, F, S) in self.p.items():
            me = bpy.data.meshes.new(mat)
            me.from_pydata(V, [], F)
            me.polygons.foreach_set("use_smooth", S)
            me.validate()
            o = bpy.data.objects.new(mat, me)
            o.data.materials.append(M[mat])
            cena.collection.objects.link(o)
            if chanfro and mat in ("marmore", "pedra", "degrau", "ouro"):
                b = o.modifiers.new("b", "BEVEL")
                b.width, b.segments, b.limit_method, b.angle_limit = chanfro, 1, "ANGLE", 1.2
            r.append(o)
        return r


L = Lote()


def coluna(x, y, z0, h, r, n=36):
    L.torno("marmore", x, y, [(z0, r * 1.45), (z0 + 0.25, r * 1.45), (z0 + 0.3, r * 1.3), (z0 + 0.55, r * 1.3), (z0 + 0.62, r * 1.08)], 24)
    t = z0 + h
    L.torno("marmore", x, y, [(z0 + 0.6, r), (z0 + h * 0.4, r * 0.97), (t - 1.5, r * 0.82)], n, 0.13)
    # capitel dourado (cesto que abre, com folhas)
    L.torno("ouro", x, y, [(t - 1.55, r * 0.95), (t - 1.42, r * 0.95), (t - 1.4, r * 0.84), (t - 1.0, r * 1.02), (t - 0.95, r * 1.18), (t - 0.88, r * 0.98), (t - 0.5, r * 1.22), (t - 0.42, r * 1.48), (t - 0.3, r * 1.4)], 24, 0.1)
    L.caixa("marmore", x - r * 1.5, x + r * 1.5, y - r * 1.5, y + r * 1.5, t - 0.3, t)


def escada(xm, larg, y0, z0, y1, z1, n, mat="degrau"):
    """De (y0, z0) embaixo, na frente, até (y1, z1)."""
    dy, dz = (y1 - y0) / n, (z1 - z0) / n
    for i in range(n):
        L.caixa(mat, xm - larg / 2, xm + larg / 2, y0 + i * dy, y1, z0 + i * dz, z0 + (i + 1) * dz)


def balaustrada(x0, x1, y, z, eixo="x", n=None):
    a, b = min(x0, x1), max(x0, x1)
    n = n or max(2, round((b - a) / 0.75))
    c = (lambda u0, u1, w, z0, z1, m="marmore": L.caixa(m, u0, u1, y - w, y + w, z0, z1)) if eixo == "x" else (lambda u0, u1, w, z0, z1, m="marmore": L.caixa(m, y - w, y + w, u0, u1, z0, z1))
    c(a, b, 0.28, z, z + 0.25)
    c(a, b, 0.32, z + 1.25, z + 1.5)
    for i in range(n):
        u = a + (i + 0.5) * (b - a) / n
        px, py = (u, y) if eixo == "x" else (y, u)
        L.torno("marmore", px, py, [(z + 0.25, 0.12), (z + 0.6, 0.23), (z + 0.95, 0.1), (z + 1.25, 0.16)], 8)


def cupula(x, y, z, r, nerv=16, alto=1.0):
    perf = [(z + r * alto * math.sin(a), r * math.cos(a)) for a in [i * math.pi / 2 / 14 for i in range(14)]] + [(z + r * alto, 0.05)]
    L.torno("marmore", x, y, perf, 48)
    for i in range(nerv):  # nervuras de ouro
        a = 2 * math.pi * (i + 0.5) / nerv
        vs = []
        for zz, rr in perf[:-1]:
            for s in (-1, 1):
                w = 0.012 * r + 0.03
                rx = rr + 0.02 * r
                vs.append((x + rx * math.cos(a) - s * w * math.sin(a), y + rx * math.sin(a) + s * w * math.cos(a), zz))
        L.add("ouro", vs, [(2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2) for j in range(len(perf) - 2)])
    t = z + r * alto
    k = r * 0.1
    L.torno("ouro", x, y, [(t - k * 0.5, k * 2.2), (t + k * 0.3, k * 2), (t + k * 0.6, k * 0.8), (t + k * 1.6, k * 1.4), (t + k * 2.6, k * 0.9), (t + k * 3.2, k * 0.35), (t + k * 6, 0.02)], 16)
    L.torno("ouro", x, y, [(z - 0.05 * r, r * 1.05), (z + 0.06 * r, r * 1.05), (z + 0.08 * r, r)], 48)


def tholos(x, y, z, r, h, n=10):
    for k, d in enumerate((1.45, 1.32, 1.2)):
        L.torno("degrau", x, y, [(z + k * 0.4, r * d), (z + (k + 1) * 0.4, r * d)], 48, liso=False)
    z += 1.2
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        coluna(x + r * math.cos(a), y + r * math.sin(a), z, h, r * 0.12, 20)
    L.torno("fundo", x, y, [(z, r * 0.55), (z + h, r * 0.55)], 24)
    t = z + h
    L.torno("marmore", x, y, [(t, r * 1.14), (t + 0.7, r * 1.14)], 48, liso=False)
    L.torno("ouro", x, y, [(t + 0.7, r * 1.2), (t + 0.95, r * 1.2)], 48, liso=False)
    L.torno("marmore", x, y, [(t + 0.95, r * 1.15), (t + 1.3, r * 1.1), (t + 1.7, r * 0.98)], 48, liso=False)
    cupula(x, y, t + 1.7, r * 0.95, 12, 0.85)


def frontao(xm, meia, y0, y1, z, alt):
    """Telhado de duas águas com tímpano azul, cornija de ouro e acrotérios."""
    L.prisma("telha", [(xm - meia, z), (xm + meia, z), (xm, z + alt)], y0 + 0.7, y1)
    L.prisma("azul", [(xm - meia + 1, z), (xm + meia - 1, z), (xm, z + alt - 0.45)], y0 + 0.45, y0 + 0.75)
    for s in (-1, 1):
        p = [(xm + s * (meia + 0.5), z - 0.1), (xm + s * (meia + 0.5), z + 0.45), (xm, z + alt + 0.75), (xm, z + alt - 0.05)]
        q = [(xm + s * (meia + 0.55), z + 0.45), (xm + s * (meia + 0.55), z + 0.72), (xm, z + alt + 1.05), (xm, z + alt + 0.75)]
        L.prisma("marmore", p if s < 0 else p[::-1], y0 - 0.3, y0 + 0.75)
        L.prisma("ouro", q if s < 0 else q[::-1], y0 - 0.5, y0 + 0.75)
        # telhas: cumeeiras correndo para o fundo
        for i in range(1, 12):
            f = i / 12
            x, zz = xm + s * meia * (1 - f), z + alt * f
            L.caixa("telha", x - 0.12, x + 0.12, y0 + 0.7, y1, zz - 0.1, zz + 0.16)
        L.torno("ouro", xm + s * meia, y0, [(z + 0.6, 0.5), (z + 1.0, 0.2), (z + 1.5, 0.55), (z + 2.1, 0.3), (z + 2.6, 0.02)], 12)
    L.torno("ouro", xm, y0, [(z + alt + 0.9, 0.6), (z + alt + 1.4, 0.3), (z + alt + 2, 0.75), (z + alt + 2.8, 0.45), (z + alt + 3.6, 0.02)], 12)


def templo_principal(z):
    # crepidoma
    for k in range(4):
        f = 1.6 - k * 0.5
        L.caixa("degrau", -17 - f, 17 + f, 1 - f, 42, z + k * 0.45, z + (k + 1) * 0.45)
    z += 1.8
    H, R = 13.5, 0.98
    xs = [-15.4 + i * 30.8 / 7 for i in range(8)]
    xs[3] -= 0.55
    xs[4] += 0.55
    for x in xs:
        coluna(x, 3, z, H, R)
    for x in (xs[0], xs[-1]):
        for i in range(1, 7):
            coluna(x, 3 + i * 4.6, z, H, R, 24)
    for x in xs[1:3] + xs[5:7]:  # segunda fila, na sombra
        coluna(x, 7.5, z, H, R, 24)
    # cela, com a porta acesa
    L.caixa("fundo", -13, -2.9, 11, 38, z, z + H)
    L.caixa("fundo", 2.9, 13, 11, 38, z, z + H)
    L.caixa("fundo", -3, 3, 11, 38, z + 10.6, z + H)
    L.caixa("luz", -3, 3, 15, 15.2, z, z + 10.6)
    for s in (-1, 1):
        L.caixa("ouro", s * 3.1 - 0.35, s * 3.1 + 0.35, 10.6, 11.4, z, z + 10.9)
        L.caixa("vinho", s * 8 - 1.3, s * 8 + 1.3, 10.7, 10.9, z + 2.5, z + 11.5)
        L.caixa("ouro", s * 8 - 1.5, s * 8 + 1.5, 10.6, 10.95, z + 11.4, z + 11.8)
    L.caixa("ouro", -3.5, 3.5, 10.6, 11.4, z + 10.6, z + 11.3)
    # entablamento: arquitrave, friso azul com tríglifos, cornija
    t = z + H
    L.caixa("marmore", -16.8, 16.8, 1.6, 40, t, t + 1.2)
    L.caixa("ouro", -16.95, 16.95, 1.45, 40, t + 1.2, t + 1.42)
    L.caixa("azul", -16.7, 16.7, 1.7, 40, t + 1.42, t + 2.9)
    for i in range(29):
        x = -16.4 + i * 32.8 / 28
        L.caixa("marmore" if i % 2 == 0 else "ouro", x - (0.32 if i % 2 == 0 else 0.22), x + (0.32 if i % 2 == 0 else 0.22), 1.5, 2, t + (1.42 if i % 2 == 0 else 1.85), t + (2.9 if i % 2 == 0 else 2.45))
    L.caixa("marmore", -17.6, 17.6, 0.8, 40, t + 2.9, t + 3.4)
    L.caixa("ouro", -17.8, 17.8, 0.6, 40, t + 3.4, t + 3.65)
    frontao(0, 17.4, 0.9, 24, t + 3.65, 6.2)
    # emblema do tímpano: sol com raios
    c = t + 5.7
    for i in range(16):
        a, da = math.pi * i / 8, 0.09
        e = 1.75 if i % 2 == 0 else 1.35
        L.prisma("ouro", [(1.0 * math.cos(a - da), c + 1.0 * math.sin(a - da)), (e * math.cos(a), c + e * math.sin(a)), (1.0 * math.cos(a + da), c + 1.0 * math.sin(a + da))][::-1], 1.15, 1.4)
    L.prisma("ouro", [(0.85 * math.cos(i * math.pi / 12), c + 0.85 * math.sin(i * math.pi / 12)) for i in range(24)], 1.0, 1.4)
    # tambor com janelas e a grande cúpula atrás do frontão
    cy, z0 = 31, t + 3
    L.torno("marmore", 0, cy, [(z0, 13.2), (z0 + 3.4, 13.2)], 64, liso=False)
    L.torno("ouro", 0, cy, [(z0 + 3.4, 13.5), (z0 + 3.8, 13.5)], 64, liso=False)
    L.torno("fundo", 0, cy, [(z0 + 3.8, 11.2), (z0 + 9.8, 11.2)], 64)
    for i in range(24):
        a = 2 * math.pi * (i + 0.5) / 24
        coluna(12.2 * math.cos(a), cy + 12.2 * math.sin(a), z0 + 3.8, 6, 0.5, 16)
    L.torno("marmore", 0, cy, [(z0 + 9.8, 13.1), (z0 + 10.9, 13.1)], 64, liso=False)
    L.torno("ouro", 0, cy, [(z0 + 10.9, 13.5), (z0 + 11.35, 13.5)], 64, liso=False)
    cupula(0, cy, z0 + 11.35, 12.3, 24, 0.86)


def pedestal(x, y, z, h=2.4, w=1.5):
    L.caixa("degrau", x - w * 1.15, x + w * 1.15, y - w * 1.15, y + w * 1.15, z, z + 0.4)
    L.caixa("marmore", x - w, x + w, y - w, y + w, z + 0.4, z + h - 0.35)
    L.caixa("ouro", x - w * 1.08, x + w * 1.08, y - w * 1.08, y + w * 1.08, z + h - 0.35, z + h)


def braseiro(x, y, z):
    L.torno("ouro", x, y, [(z, 0.7), (z + 0.2, 0.7), (z + 0.35, 0.2), (z + 1.7, 0.18), (z + 2.0, 0.75), (z + 2.35, 0.95), (z + 2.3, 0.7)], 16)
    L.torno("luz", x, y, [(z + 2.2, 0.62), (z + 2.8, 0.66), (z + 3.4, 0.36), (z + 4.1, 0.02)], 10)


# ------------------------------------------------------------------------------------------------ natureza
def ruido(p, e, o=4):
    return noise.fractal(Vector(p) * e, 1.0, 2.0, o)


def penhasco(x0, x1, y0, y1, topo, fundo, semente, afina=0.35, grama=True):
    """Bloco de rocha facetado sob um terraço (topo plano), afinando para baixo."""
    n, h = 190, 64
    vs, fs = [], []
    cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
    for j in range(h + 1):
        f = j / h
        for i in range(n):
            a = 2 * math.pi * i / n
            ca, sa = math.cos(a), math.sin(a)
            q = max(abs(ca), abs(sa)) ** 0.75  # quadrado de cantos redondos
            z = topo + (fundo - topo) * f
            u, v = cx + rx * ca / q, cy + ry * sa / q
            k = 1 - afina * f ** 1.4
            d = (noise.voronoi(Vector((u * 0.13 + semente, v * 0.13, z * 0.07)))[0][0] - 0.4) * 4.5 + ruido((u + semente * 9, v, z * 0.6), 0.22) * 1.6
            # colunas de pedra e degraus de estrato, para a face não ficar lisa
            d += (noise.voronoi(Vector((u * 0.42 + semente, v * 0.42, z * 0.13)))[0][0] - 0.35) * 2.6
            d += 1.5 * abs(((z + 1.4 * ruido((u, v, z), 0.12)) / 5.2) % 1 - 0.5) + ruido((u, v, z), 0.9) * 0.5
            d *= min(1, f * 7)
            vs.append((cx + (u - cx) * k + ca * d, cy + (v - cy) * k + sa * d, z + (ruido((u, v, z), 0.3) * 0.8 if j else 0)))
    for j in range(h):
        for i in range(n):
            k = (i + 1) % n
            fs.append((j * n + i, (j + 1) * n + i, (j + 1) * n + k, j * n + k))
    L.add("rocha", vs, fs)
    for _ in range(26):  # mato agarrado na face da frente, mais perto do topo
        i, j = random.randrange(n), int(h * random.random() ** 1.8 * 0.62) + 2
        x, y, z = vs[j * n + i]
        if y < cy - ry * 0.55 and abs(x) > 12:
            r = random.uniform(0.6, 1.5)
            mat = random.choice(("folha", "oliva", "folha", "cipreste"))
            for k in range(4):  # cai em cascata
                bola(mat, (x + random.uniform(-0.5, 0.5) * r, y - 0.2, z - k * r * 0.75), r * (1 - k * 0.17), (1.2, 0.8, 0.8), 0.35, 1.6, 3)
    L.add("grama" if grama else "pedra", vs[:n], [tuple(range(n))])


def bola(mat, c, r, amassa=(1, 1, 1), amp=0.22, e=1.3, sub=4):
    me = _ico(sub)
    s = random.random() * 90
    vs = []
    for v in me[0]:
        d = 1 + amp * ruido((v[0] * e + s, v[1] * e, v[2] * e), 1.5, 5) + amp * 0.6 * (0.5 - noise.voronoi(Vector(v) * 4.5 + Vector((s, 0, 0)))[0][0])
        vs.append((c[0] + v[0] * r * d * amassa[0], c[1] + v[1] * r * d * amassa[1], c[2] + v[2] * r * d * amassa[2]))
    L.add(mat, vs, me[1], True)


_cache = {}


def _ico(sub):
    if sub not in _cache:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1)
        o = bpy.context.object
        _cache[sub] = ([tuple(v.co) for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
        bpy.data.objects.remove(o)
    return _cache[sub]


def cipreste(x, y, z, h):
    L.torno("tronco", x, y, [(z - 0.3, 0.25), (z + h * 0.15, 0.18)], 8)
    me = _ico(5)
    s = random.random() * 90
    vs = []
    for v in me[0]:
        t = (v[2] + 1) / 2
        r = h * 0.15 * (math.sin(math.pi * min(1, t ** 0.62)) ** 0.75 + 0.02)
        a = math.atan2(v[1], v[0])
        r *= 1 + 0.2 * noise.noise(Vector((math.cos(a) * 3 + s, math.sin(a) * 3, t * h * 0.9))) + 0.12 * noise.noise(Vector((math.cos(a) * 8, math.sin(a) * 8 + s, t * h * 2.2)))
        vs.append((x + r * math.cos(a), y + r * math.sin(a), z + h * 0.08 + t * h * 0.92))
    L.add("cipreste", vs, me[1], True)


def arvore(x, y, z, h, mat="oliva"):
    L.torno("tronco", x, y, [(z - 0.3, h * 0.07), (z + h * 0.3, h * 0.045), (z + h * 0.6, h * 0.035)], 8)
    for i in range(6):
        a = i * 1.05 + random.random()
        d = 0 if i == 0 else h * 0.24
        bola(mat, (x + d * math.cos(a), y + d * math.sin(a), z + h * (0.82 if i == 0 else 0.62 + 0.1 * random.random())), h * (0.27 if i == 0 else 0.21), (1.15, 1.15, 0.8), 0.35, 1.6)


def arbusto(x, y, z, r, mat="folha"):
    for i in range(3):
        bola(mat, (x + random.uniform(-1, 1) * r * 0.7, y + random.uniform(-1, 1) * r * 0.5, z + r * 0.35), r * random.uniform(0.55, 0.8), (1.1, 1.1, 0.8), 0.35, 1.6, 3)


def estatua(nome, x, y, z, alt, giro=0.0):
    linhas = open(os.path.join(RAIZ, "src", "shared", "TemploMalhas.luau"), encoding="utf-8").read()
    partes = [(o, re.search(rf"\t{o.name} = \{{ centro = Vector3.new\(([^)]+)\), tamanho = Vector3.new\(([^)]+)\)", linhas)) for o in MODELOS if re.fullmatch(nome + "(Ouro|Rosto)?", o.name)]
    c = {o.name: [float(v) for v in m[1].split(",")] for o, m in partes}
    t = {o.name: [float(v) for v in m[2].split(",")] for o, m in partes}
    base = min(c[n][1] - t[n][1] / 2 for n in c)
    topo = max(c[n][1] + t[n][1] / 2 for n in c)
    s = alt / (topo - base)
    for o, _ in partes:
        n = o.copy()
        cx, cy, cz = c[o.name]
        # Roblox (x, y para cima, -z na frente) -> Blender; giro acerta a frente para a câmera
        n.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(giro, 4, "Z") @ Matrix.Scale(s, 4) @ Matrix.Translation((cx, -cz, cy - base)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        n.data = o.data.copy()
        n.data.materials.clear()
        n.data.materials.append(M["ouro" if o.name.endswith("Ouro") else "marmore"])
        cena.collection.objects.link(n)
        for p in n.data.polygons:
            p.use_smooth = True


def carregar_estatuas():
    global MODELOS
    bpy.ops.import_scene.gltf(filepath=os.path.join(RAIZ, "assets", "templo.glb"))
    MODELOS = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    for o in MODELOS:
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "X"))  # volta ao Y para cima do arquivo
        for c in list(o.users_collection):
            c.objects.unlink(o)


# ------------------------------------------------------------------------------------------------ as camadas
def camada_templo():
    carregar_estatuas()
    # terraço do templo, terraço do meio e os dois laterais
    penhasco(-27, 27, -6, 48, 10, -40, 3, 0.15)
    penhasco(-34, 34, -27, 10, 0, -44, 11, 0.32)
    for s in (-1, 1):
        penhasco(s * 45 - 13, s * 45 + 13, -14, 14, 3.5, -40, 21 + s * 5, 0.5)
        tholos(s * 45, 0, 3.5, 5.2, 8)
        tholos(s * 27.5, -13.5, 0, 3.3, 5.4, 8)
        L.caixa("pedra", s * 30 - 5, s * 30 + 5, -3, 1.5, -3, 3.4)  # passagem
    # paredão do terraço de cima, com pilastras
    L.caixa("pedra", -25.5, 25.5, -7, 0, -1, 9.5)
    L.caixa("marmore", -25.9, 25.9, -7.4, 0, 9.5, 10.1)
    for s in (-1, 1):
        for i in range(5):
            x = s * (9.6 + i * 3.8)
            L.caixa("marmore", x - 0.5, x + 0.5, -7.35, -6.9, 0, 9.5)
        for i in range(4):
            x = s * (11.5 + i * 3.8)
            L.caixa("fundo", x - 1, x + 1, -7.06, -6.9, 1.2, 6.4)
            L.torno("fundo", x, -6.9, [(6.4, 1), (7.0, 0.8), (7.3, 0.35)], 16)
        balaustrada(s * 8.6, s * 25.5, -7, 10.1)
        balaustrada(-7, 14, s * 25.4, 10.1, "y")
    # escadaria grande, com patamar
    escada(0, 14, -24, 0, -15.5, 5, 12)
    L.caixa("degrau", -7, 7, -15.6, -6.5, 0, 5)
    escada(0, 14, -12.5, 5, -6.5, 10.1, 12)
    L.caixa("degrau", -7, 7, -6.6, 1, 9, 10.1)
    for s in (-1, 1):
        for y0, y1, z in ((-24.5, -15.5, 5.4), (-15.5, -6.5, 10.4)):
            L.caixa("marmore", s * 7.9 - 0.95, s * 7.9 + 0.95, y0, y1, 0, z)
            L.caixa("ouro", s * 7.9 - 1.05, s * 7.9 + 1.05, y0 - 0.1, y1, z, z + 0.22)
        pedestal(s * 7.9, -23, 5.6, 1.6, 1.2)
        pedestal(s * 7.9, -14, 10.6, 1.4, 1.1)
        braseiro(s * 7.9, -14, 12)
        braseiro(s * 11.5, -1.5, 10.1)
    estatua("Zeus", -7.9, -23, 7.2, 7.4)
    estatua("Poseidon", 7.9, -23, 7.2, 7.4)
    for s in (-1, 1):
        pedestal(s * 20, -4, 10.1, 1.8, 1.3)
    estatua("Atena", -20, -4, 11.9, 6.6)
    estatua("Hoplita", 20, -4, 11.9, 6.6)
    # praça e a escadaria que desce até as nuvens
    L.caixa("pedra", -30, 30, -27.5, -6, -0.6, 0.12)
    L.caixa("marmore", -30.4, 30.4, -28, -27.2, -1.6, 0.2)
    for s in (-1, 1):
        balaustrada(s * 11, s * 30, -27.4, 0.2)
        L.caixa("grama", s * 21 - 4.5, s * 21 + 4.5, -25, -18, 0, 0.35)
        pedestal(s * 10.4, -28, -0.2, 2.6, 1.1)
        L.torno("ouro", s * 10.4, -28, [(2.4, 0.4), (2.6, 0.9), (3.3, 1.05), (3.7, 0.6), (3.95, 0.85), (4.0, 0.6)], 16)
        bola("folha", (s * 10.4, -28, 4.5), 1.1, (1, 1, 0.9), 0.35, 1.6)
        L.caixa("marmore", s * 9.4 - 0.9, s * 9.4 + 0.9, -58, -28, -40, -14)
    L.caixa("rocha", -10, 10, -56, -27, -40, -16)
    escada(0, 17, -58, -22, -27.6, 0.1, 44)
    for s in (-1, 1):
        for k in range(5):  # muros em patamares ao lado da escada
            y1 = -27.6 - k * 6
            z = 0.1 - (k + 0.4) * 4.36
            L.caixa("marmore", s * 9.5 - 1, s * 9.5 + 1, y1 - 6, y1, -40, z)
            L.caixa("ouro", s * 9.5 - 1.1, s * 9.5 + 1.1, y1 - 6.1, y1, z, z + 0.2)
    templo_principal(10.1)
    # jardins
    for s in (-1, 1):
        for x, y, z, h in ((22.5, 3, 10, 13), (24.2, 9, 10, 15), (16.5, -10, 0, 8), (33, -22, 0, 9), (36, -6, 3, 11), (55.5, -3, 3.4, 12), (53, 5, 3.4, 14)):
            cipreste(s * x + random.uniform(-0.6, 0.6), y, z, h * random.uniform(0.9, 1.1))
        arvore(s * 21, -21.5, 0.3, 6, "oliva")
        arvore(s * 37, -9, 3.4, 6.5, "folha")
        arvore(s * 52, -8, 3.4, 6, "oliva")
        arbusto(s * 17.5, -22.5, 0.3, 1.2, "flor")
        arbusto(s * 24.5, -22, 0.3, 1.2, "flor")
        for i in range(10):
            arbusto(s * random.uniform(34, 57), random.uniform(-12, -8), 3.2, random.uniform(0.9, 1.7), random.choice(("folha", "oliva", "flor")))
        for i in range(7):
            arbusto(s * random.uniform(12, 33), -27.9 + random.uniform(-1.2, -0.4), -1.6, random.uniform(0.9, 1.6), random.choice(("folha", "oliva")))
        for i in range(4):
            arbusto(s * random.uniform(26, 28), random.uniform(0, 10), 10, random.uniform(1, 1.8))
    for o in L.objetos(0.05):
        pass


def nuvem(partes, vox, semente=0):
    """partes: [(x, y, z, raio)]. De cada bolota brotam outras menores, para cima e para os lados (couve-flor de
    cúmulo); tudo vira um volume, com a borda roída por ruído."""
    g = random.Random(semente)
    todas = []
    nivel = partes
    for filhos, k in ((9, 0.5), (6, 0.48), (0, 0)):
        todas += nivel
        prox = []
        for x, y, z, r in nivel:
            for _ in range(filhos):
                a, u = g.uniform(0, 2 * math.pi), g.uniform(-0.25, 1)
                c = math.sqrt(1 - u * u)
                q = r * k * g.uniform(0.65, 1.15)
                prox.append((x + r * 0.9 * c * math.cos(a), y + r * 0.9 * c * math.sin(a), z + r * 0.85 * u, q))
        nivel = prox
    lote = Lote()
    ico = _ico(2)
    for x, y, z, r in todas:
        lote.add("n", [(x + v[0] * r, y + v[1] * r, z + v[2] * r) for v in ico[0]], ico[1])
    V, F, _ = lote.p["n"]
    me = bpy.data.meshes.new("nuvem")
    me.from_pydata(V, [], F)
    o = bpy.data.objects.new("nuvem", me)
    cena.collection.objects.link(o)
    r = o.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size = "VOXEL", vox
    o.hide_render = True
    vol = bpy.data.objects.new("vol", bpy.data.volumes.new("vol"))
    cena.collection.objects.link(vol)
    m = vol.modifiers.new("v", "MESH_TO_VOLUME")
    m.object, m.density = o, 1.0
    m.resolution_mode, m.voxel_size = "VOXEL_SIZE", vox
    m.interior_band_width = vox * 3
    vol.data.materials.append(mat_nuvem(vox))


def mat_nuvem(vox):
    m = bpy.data.materials.new("nuvem")
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.remove(n["Principled BSDF"])
    v = n.new("ShaderNodeVolumePrincipled")
    v.inputs["Color"].default_value = (0.985, 0.985, 0.99, 1)
    v.inputs["Anisotropy"].default_value = 0.25
    i, t, r, c = n.new("ShaderNodeVolumeInfo"), n.new("ShaderNodeTexCoord"), n.new("ShaderNodeTexNoise"), n.new("ShaderNodeMath")
    r.inputs["Scale"].default_value = 0.16 / vox
    r.inputs["Detail"].default_value = 4
    l.new(t.outputs["Object"], r.inputs["Vector"])
    c.operation, c.use_clamp = "SUBTRACT", True  # densidade - ruído: rói só a casca
    k = n.new("ShaderNodeMath")
    k.operation = "MULTIPLY"
    k.inputs[1].default_value = 0.75
    l.new(r.outputs["Fac"], k.inputs[0])
    l.new(i.outputs["Density"], c.inputs[0])
    l.new(k.outputs[0], c.inputs[1])
    d = n.new("ShaderNodeMath")
    d.operation = "MULTIPLY"
    d.inputs[1].default_value = 1.6
    l.new(c.outputs[0], d.inputs[0])
    l.new(d.outputs[0], v.inputs["Density"])
    l.new(v.outputs[0], n["Material Output"].inputs["Volume"])
    return m


def cumulo(cx, cy, cz, larg, alt, n, semente):
    """Miolo de um cúmulo: base chata e larga, com torres que afinam para cima."""
    g = random.Random(semente)
    torres = [(g.uniform(-0.5, 0.5), g.uniform(0.5, 1)) for _ in range(3)]
    p = []
    for i in range(n):
        u = -1 + 2 * (i + 0.5) / n
        teto = max(0.2, max(h * math.exp(-((u - t) / 0.3) ** 2) for t, h in torres)) * (1 - abs(u) ** 2.5)
        z = 0.0
        while z <= teto:
            r = larg * (0.15 - 0.075 * z) * (1 - 0.6 * u * u) * g.uniform(0.8, 1.15)
            p.append((cx + u * larg * 0.82 + g.uniform(-1, 1) * larg * 0.05, cy + g.uniform(-1, 1) * larg * 0.1, cz + z * alt, r))
            z += 0.17
    return p


def camada_mar():
    g = random.Random(5)
    p = []
    # banco de nuvens na frente: alto nas pontas, baixo no meio (a escada mergulha nele)
    for i in range(46):
        x = -84 + 168 * (i + 0.5) / 46
        for y in (-34, -46, -58):
            r = g.uniform(3.6, 6.4)
            p.append((x + g.uniform(-2, 2), y + g.uniform(-3, 3), -25 + 15 * min(1, abs(x) / 62) ** 1.5 + (y + 46) * 0.12 + g.uniform(-2.5, 2.5), r))
    nuvem(p, 0.4, 5)


def camada_nuvens(k):
    larg, alt, n, s = NUVENS[k]
    nuvem(cumulo(0, 150, 0, larg, alt, n, s), larg / 130, s)


NUVENS = {1: (62, 44, 11, 3), 2: (62, 26, 11, 12), 3: (62, 15, 12, 25)}


def camada_montanhas():
    """Três serras ao longe; a bruma (mais clara quanto mais longe) entra pela emissão."""
    for k, (y, h, base, cor, sombra, bruma, sem) in enumerate((
        (620, 175, -90, "8E9CCB", "5E74B0", 0.55, 4.0),
        (430, 118, -80, "8A93BE", "4C5E9C", 0.24, 9.0),
        (290, 62, -70, "6F7F96", "3C5480", 0.1, 17.0),
    )):
        nx, ny = 420, 90
        lx, ly = y * 2.6, y * 0.45
        vs, fs = [], []
        for j in range(ny):
            for i in range(nx):
                x, w = (i / (nx - 1) - 0.5) * lx, j / (ny - 1)
                yy = y + (w - 0.5) * ly
                e = 3.4 / y
                cr = 1 - abs(noise.noise(Vector((x * e + sem, yy * e, sem)))) * 1.6
                cr2 = 1 - abs(noise.noise(Vector((x * e * 2.7 + sem, yy * e * 2.7, sem + 5)))) * 2
                alt = (cr * 0.72 + cr2 * 0.2 + ruido((x * e, yy * e, sem), 7) * 0.07)
                centro = 1 - 0.62 * math.exp(-(x / (y * 0.24)) ** 2)  # vale no meio: o templo fica limpo contra o céu
                vs.append((x, yy, base + (h - base * 0.6) * max(0, alt) ** 1.5 * math.sin(math.pi * w) ** 0.6 * centro))
        for j in range(ny - 1):
            for i in range(nx - 1):
                a = j * nx + i
                fs.append((a, a + 1, a + nx + 1, a + nx))
        me = bpy.data.meshes.new("serra")
        me.from_pydata(vs, [], fs)
        o = bpy.data.objects.new("serra", me)
        cena.collection.objects.link(o)
        m = material(f"serra{k}", cor, 1, cor2=sombra, escala=12 / y)
        n, l = m.node_tree.nodes, m.node_tree.links
        b = n["Principled BSDF"]
        em = n.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = srgb("7F97C6")
        mix = n.new("ShaderNodeMixShader")
        geo, sep, mr = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeMapRange")
        l.new(geo.outputs["Position"], sep.inputs[0])
        l.new(sep.outputs["Z"], mr.inputs["Value"])
        mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -20, h * 0.9
        mr.inputs["To Min"].default_value, mr.inputs["To Max"].default_value = min(1, bruma + 0.5), bruma
        l.new(mr.outputs["Result"], mix.inputs["Fac"])
        l.new(b.outputs[0], mix.inputs[1])
        l.new(em.outputs[0], mix.inputs[2])
        l.new(mix.outputs[0], n["Material Output"].inputs["Surface"])
        o.data.materials.append(m)


# ------------------------------------------------------------------------------------------------ luz, câmera, render
def ambiente():
    w = bpy.data.worlds.new("w")
    cena.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    t, s, r = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeValToRGB")
    l.new(t.outputs["Generated"], s.inputs[0])
    l.new(s.outputs["Z"], r.inputs["Fac"])
    e = r.color_ramp.elements
    e[0].position, e[0].color = 0.0, srgb("FFD9A8")
    e[1].position, e[1].color = 0.6, srgb("6F9AD6")
    l.new(r.outputs["Color"], n["Background"].inputs["Color"])
    n["Background"].inputs["Strength"].default_value = 0.62
    sol = bpy.data.lights.new("sol", "SUN")
    sol.energy, sol.angle, sol.color = 5.4, 0.03, (1, 0.76, 0.48)
    o = bpy.data.objects.new("sol", sol)
    o.rotation_euler = Vector((0.85, 0.5, -0.6)).to_track_quat("-Z", "Y").to_euler()
    cena.collection.objects.link(o)


def render(nome, larg, alt, camera):
    loc, alvo, lente, orto = camera
    c = bpy.data.cameras.new("c")
    c.lens, c.clip_end = lente, 3000
    if orto:
        c.type, c.ortho_scale = "ORTHO", orto
    o = bpy.data.objects.new("c", c)
    cena.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(alvo) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cena.camera = o
    r = cena.render
    r.engine = "CYCLES"
    r.resolution_x, r.resolution_y = larg, alt
    r.film_transparent = True
    r.threads_mode, r.threads = "FIXED", 6
    r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
    cena.view_settings.view_transform = "AgX"
    cena.view_settings.look = "AgX - Medium High Contrast"
    cena.view_settings.exposure = 0.35
    cena.cycles.samples = AMOSTRAS
    cena.cycles.use_denoising = True
    cena.cycles.max_bounces = 8
    cena.cycles.volume_bounces = 8
    cena.cycles.volume_biased = True
    r.filepath = os.path.join(PASTA, nome + ".png")
    bpy.ops.render.render(write_still=True)


FRENTE = ((0, -124, 6), (0, 0, 14.5), 28, None)
nome = QUAIS[0]
if nome == "montanhas":
    camada_montanhas()
elif nome == "templo":
    camada_templo()
elif nome == "mar":
    camada_mar()
else:
    camada_nuvens(int(nome[-1]))
ambiente()
if nome.startswith("nuvem"):
    larg = 62 * 2.3
    alt = {1: 0.56, 2: 0.42, 3: 0.32}[int(nome[-1])]
    z = larg * alt / 2 - 15
    render(nome, LARG // 2, int(LARG // 2 * alt), ((0, 0, z), (0, 150, z), 50, larg))
else:
    render(nome, LARG, LARG * 9 // 16, FRENTE)
