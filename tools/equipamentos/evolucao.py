"""Acessórios em CINCO NÍVEIS: 1 básico, 2 reforçado, 3 aprimorado, 4 lendário, 5 divino. Os seis novos têm uma malha por
nível; os quatro antigos (elmo, colar, sandálias, manto do leão: gerar.py) ganham uma peça de enfeite do nível 2 em diante.
  python -I tools/equipamentos/evolucao.py assets/acessorios_evolucao.glb [src/shared/EvolucaoMalhas.luau] [só estes, separados por vírgula]
(numpy, scipy, pillow). Prévia: evolucao_previa.py no Blender. Medidas na parte do corpo "Man" sem músculos."""
import json
import math
import os
import struct
import sys

import numpy as np
from scipy.ndimage import gaussian_filter1d, gaussian_filter

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
sys.path.insert(0, os.path.join(AQUI, "..", "icones"))
import sdf  # noqa: E402
from casca import Peca, Tela, glb, quadro_em, ruido  # noqa: E402

RAIZ = os.path.join(AQUI, "..", "..")
CORPO = json.load(open(os.path.join(AQUI, "..", "musculos", "corpo_man.json")))
PI = math.pi


# ------------------------------------------------------------------ superfícies
def corte(parte, ys, folga=0.0):
    """meio e meia-largura da parte em cada altura (corte de verdade dos triângulos), alisado"""
    v, f = np.array(CORPO[parte]["v"]).reshape(-1, 3), np.array(CORPO[parte]["f"]).reshape(-1, 3)
    a, b = np.concatenate([v[f[:, i]] for i in range(3)]), np.concatenate([v[f[:, (i + 1) % 3]] for i in range(3)])
    s = []
    for y in ys:
        m = (a[:, 1] - y) * (b[:, 1] - y) < 0
        t = ((y - a[m, 1]) / (b[m, 1] - a[m, 1]))[:, None]
        p = a[m] + (b[m] - a[m]) * t
        lo, hi = p.min(0), p.max(0)
        s.append([(lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2, (hi[0] - lo[0]) / 2 + folga, (hi[2] - lo[2]) / 2 + folga])
    return gaussian_filter1d(np.array(s), 1.5, axis=0, mode="nearest")


def anel(ys, s, vira=0.0, volta=1.0, exp=2.4, abre=None):
    """casca em volta de um eixo vertical. ys: alturas; s: [cx, cz, ax, az] em cada uma. u = 0,5 olha para a frente (-z)
    girado de "vira" (radianos; -pi/2 = lado de fora do membro direito); volta: quanto do contorno cobre.
    abre(u, v) -> (soma no raio, soma na altura)"""
    ys, s = np.asarray(ys, float), np.asarray(s, float)
    if s.ndim == 1:
        s = np.repeat(s[None], len(ys), 0)

    def P(u, v):
        t = 2 * PI * (u - 0.5) * volta + vira
        y = ys[0] + (ys[-1] - ys[0]) * v
        dr = 0.0
        if abre:
            dr, dy = abre(u, v)
            y = y + dy
        q = np.clip(y, ys[0], ys[-1])
        cx, cz, ax, az = [np.interp(q, ys, s[:, i]) for i in range(4)]
        c, d = -np.sin(t), -np.cos(t)
        r = (np.abs(c) ** exp + np.abs(d) ** exp) ** (-1 / exp)
        return np.stack([cx + c * r * (ax + dr), y, cz + d * r * (az + dr)], -1)
    return P


# ------------------------------------------------------------------ desenhos
CHAVE = sdf.uniao(sdf.segmento(-0.5, -0.42, 0.5, -0.42, 0.085), sdf.trilha([(-0.28, -0.42), (-0.28, 0.42), (0.3, 0.42), (0.3, -0.12), (0.02, -0.12), (0.02, 0.14)], 0.085))


def grega(t, u, y, h, n, altura, mat, larg=None):
    """faixa de chaves gregas na altura y, com h de altura e n repetições na volta"""
    x = (u * n) % 1 - 0.5
    larg = larg or h * 1.0
    d = CHAVE(x, (t.Y - y) / h) * min(h, larg)
    d = np.maximum(d, np.abs(t.Y - y) - h * 0.52)
    return t.alto(d, altura, mat, 0.012)


def filete(t, y, w, altura, mat, redondo=True):
    return t.alto(np.abs(t.Y - y) - w, altura, mat, w if redondo else 0.012, redondo)


def rebites(t, y, n, r, altura, mat, L, ini=0.5):
    xs = (np.arange(n) + ini) / n * L - L / 2
    return t.contas(xs, [y] * n, r, altura, mat)


def chama(x=0, y=0, e=1.0):
    a = sdf.poligono([(x + e * p, y + e * q) for p, q in [(0, 1.0), (0.16, 0.62), (0.30, 0.78), (0.44, 0.30), (0.50, -0.10), (0.36, -0.48), (0, -0.62), (-0.36, -0.48), (-0.50, -0.06), (-0.36, 0.42), (-0.22, 0.28), (-0.10, 0.56)]])
    b = sdf.poligono([(x + e * p, y + e * q) for p, q in [(0.03, 0.34), (0.20, -0.02), (0.16, -0.34), (0, -0.44), (-0.18, -0.32), (-0.20, -0.02), (-0.08, 0.10)]])
    return sdf.menos(a, b)


def raio(x=0, y=0, e=1.0, ang=0.0):
    p = [(0.10, 1.0), (-0.34, 0.02), (-0.04, 0.10), (-0.20, -0.42), (-0.06, -0.38), (-0.14, -1.0), (0.32, -0.16), (0.06, -0.22), (0.28, 0.30), (0.08, 0.24)]
    c, s = math.cos(ang), math.sin(ang)
    return sdf.poligono([(x + e * (a * c - b * s), y + e * (a * s + b * c)) for a, b in p])


def globo(x, y, r, w=0.012):
    """o céu que Atlas carrega: esfera de anéis"""
    return sdf.uniao(sdf.anel(x, y, r, w), sdf.borda(sdf.elipse(x, y, r, r * 0.36, 0.42), w * 0.8), sdf.borda(sdf.elipse(x, y, r * 0.36, r, 0.42), w * 0.8), sdf.circulo(x, y, r * 0.17))


def labris(x, y, e):
    lam = sdf.poligono([(x + e * p, y + e * q) for p, q in [(0.05, 0.42), (0.40, 0.82), (0.72, 0.66), (0.86, 0.30), (0.72, -0.06), (0.40, -0.18), (0.05, 0.20)]])
    f = lambda X, Y: lam(np.abs(X - x) + x, Y)  # noqa: E731
    return sdf.uniao(f, sdf.segmento(x, y - e, x, y + 0.92 * e, 0.065 * e))


def palmeta(x, y, e, n=7):
    fs = []
    for i in range(n):
        a = (i - (n - 1) / 2) * 0.40
        c = 1.0 - 0.045 * abs(i - (n - 1) / 2) ** 2
        fs.append(sdf.trilha([(x + math.sin(a) * e * k * c, y + math.cos(a) * e * k * c) for k in (0.22, 0.55, 0.92)], [0.025 * e, 0.075 * e, 0.105 * e]))
    return sdf.uniao(*fs, sdf.circulo(x, y, 0.14 * e))


def sol(x, y, r, n=12):
    return sdf.uniao(sdf.circulo(x, y, r * 0.52), sdf.menos(sdf.estrela(x, y, r, r * 0.56, n), sdf.circulo(x, y, r * 0.60)))


def aguia(x, y, e):
    """águia de asas abertas, como nos estandartes"""
    asa = sdf.poligono([(0.06, 0.24), (0.24, 0.42), (0.52, 0.60), (0.80, 0.86), (1.02, 1.00), (0.99, 0.80), (1.07, 0.70), (0.98, 0.56), (1.02, 0.44), (0.88, 0.34), (0.88, 0.21), (0.72, 0.15), (0.68, 0.02), (0.52, 0.0), (0.45, -0.12), (0.30, -0.08), (0.10, -0.20)])
    veios = [sdf.segmento(0.34 + 0.09 * i, 0.30 + 0.075 * i, 0.42 + 0.115 * i, 0.02 + 0.115 * i, 0.012) for i in range(5)]
    asa = sdf.menos(asa, *veios, sdf.trilha([(0.20, 0.27), (0.46, 0.42), (0.80, 0.70)], 0.013))
    cauda = [sdf.trilha([(0.02 * i, -0.20), (0.115 * i, -0.66 + 0.05 * i * i)], [0.05, 0.065]) for i in range(3)]
    garra = sdf.trilha([(0.10, -0.24), (0.24, -0.42), (0.17, -0.54)], [0.045, 0.035, 0.02])
    meio = sdf.uniao(asa, *cauda, garra, sdf.elipse(0, 0.06, 0.155, 0.36))
    cab = sdf.uniao(sdf.circulo(0.02, 0.47, 0.105), sdf.poligono([(0.06, 0.57), (0.20, 0.54), (0.245, 0.43), (0.17, 0.46), (0.06, 0.42)]))
    return lambda X, Y: np.minimum(meio(np.abs(X - x) / e, (Y - y) / e), cab((X - x) / e, (Y - y) / e)) * e


def coroa_folhas(pc, P, us, v, compr, larg, mat, giro=0.5, inclina=0.35, alto=0.012):
    for i, u in enumerate(us):
        lado = -1 if u > 0.5 else 1
        for k in (-1, 1):
            pc.folha(quadro_em(P, u, v, alto, giro=lado * (PI / 2 - 0.15) + k * giro, inclina=inclina), compr, larg, larg * 0.16, mat, curva=0.10)


def rosto_sol(pc, q, r, mat, claro, nivel):
    """disco do sol (a marca da coroa): raios em volta de um botão"""
    o, x, y, z = q
    n = 12 if nivel >= 3 else 8
    for i in range(n):
        a = i * 2 * PI / n
        d = np.array(y) * math.cos(a) + np.array(x) * math.sin(a)
        l = np.array(x) * math.cos(a) - np.array(y) * math.sin(a)
        pc.ponta((o + d * r * 0.62 + z * r * 0.10, l, d, z), r * 0.17, r * (0.62 if i % 2 == 0 else 0.42) * (1.25 if nivel >= 4 else 1), claro if i % 2 == 0 else mat)
    pc.disco((o, x, y, z), r * 0.80, r * 0.26, mat)
    pc.disco((o + z * r * 0.22, x, y, z), r * 0.62, r * 0.14, claro)


# ------------------------------------------------------------------ 1. COROA DE APOLO (cabeça; o cabelo continua aparecendo)
def coroa(n):
    pc = Peca(512)
    base, orna = {1: ("bronze", "bronze_polido"), 2: ("bronze_polido", "ouro"), 3: ("esmalte_azul", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("marfim", "ouro_claro")}[n]
    alt = [0.10, 0.12, 0.15, 0.17, 0.18][n - 1]
    R = 0.635
    sobe = [0.0, 0.03, 0.06, 0.08, 0.09][n - 1]
    f = lambda u, v: (v * 0.012, v * sobe * np.exp(-((u - 0.5) / 0.09) ** 2))  # noqa: E731
    P = anel([0.26, 0.26 + alt], [0, 0.0, R, R], exp=2.25, abre=f)
    L = 2 * PI * R

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 10 + n)
        h = alt / 2
        filete(t, h - 0.016, 0.014, 0.020, orna); filete(t, -h + 0.016, 0.014, 0.020, orna)
        if n == 2:
            rebites(t, 0, 40, 0.014, 0.012, orna, L)
        if n >= 3:
            grega(t, u, 0, alt * 0.50, 30, 0.012, orna)
        if n >= 4:
            for k in (0.18, 0.30, 0.70, 0.82):
                t.gema((k - 0.5) * L, 0, 0.036, 0.046, "rubi" if n == 4 else "safira", orna)
        return t
    pc.casca(P, d, (120, 8), fechada=True, borda=0.03)
    q = quadro_em(P, 0.5, 0.62, 0.012)
    rosto_sol(pc, q, [0.105, 0.125, 0.145, 0.165, 0.18][n - 1], base if n in (1, 2, 4) else "ouro", orna, n)
    o, x, y, z = q
    r = [0.105, 0.125, 0.145, 0.165, 0.18][n - 1]
    if n >= 4:
        pc.gema((o + z * r * 0.34, x, y, z), r * 0.40, r * 0.40, r * 0.30, "rubi", acesa=n == 5)
    if n >= 2:  # louros dos dois lados
        k = np.linspace(0.06, [0, 0.20, 0.26, 0.30, 0.34][n - 1], [0, 4, 5, 6, 7][n - 1])
        us = np.r_[0.5 - k - 0.02, 0.5 + k + 0.02]
        coroa_folhas(pc, P, us, 0.62, 0.15 + 0.012 * n, 0.060, "bronze_polido" if n == 2 else "ouro" if n < 5 else "ouro_claro", inclina=0.30)
    if n >= 3:  # os raios do sol, em pé na faixa
        m = [0, 0, 9, 13, 17][n - 1]
        for i in range(m):
            a = (i - (m - 1) / 2) / ((m - 1) / 2)
            u = 0.5 + a * [0, 0, 0.17, 0.27, 0.36][n - 1]
            if abs(a) < 0.02 and n < 5:
                continue
            c = [0, 0, 0.16, 0.25, 0.34][n - 1] * (1 - 0.45 * abs(a)) * (1.0 if i % 2 == 0 else 0.68)
            pc.ponta(quadro_em(P, u, 0.93, 0.0, inclina=0.10), 0.034, c, "ouro" if i % 2 else "ouro_claro")
            if n == 5 and i % 2 == 0:
                qq = quadro_em(P, u, 0.93, 0.0, inclina=0.10)
                pc.gema((qq[0] + np.array(qq[2]) * (c + 0.035), qq[1], qq[2], qq[3]), 0.019, 0.026, 0.02, "luz", acesa=True, n=8)
    return pc


# ------------------------------------------------------------------ 2. BRACELETES DE HEFESTO (antebraço)
def bracelete(n):
    pc = Peca(512)
    y0, y1 = [(-0.30, 0.16), (-0.36, 0.22), (-0.38, 0.26), (-0.40, 0.28), (-0.40, 0.28)][n - 1]
    ys = np.linspace(y0, y1, 24)
    s = corte("RightLowerArm", ys, 0.045)
    aba = [0.0, 0.01, 0.025, 0.045, 0.05][n - 1]
    pico = [0, 0, 0.05, 0.09, 0.12][n - 1]
    f = lambda u, v: (aba * v ** 5 + aba * 0.6 * (1 - v) ** 7, pico * v ** 2 * np.clip(1 - np.abs(u - 0.5) / 0.20, 0, 1))  # noqa: E731
    P = anel(ys, s, vira=-PI / 2, exp=2.3, abre=f)
    h = (y1 - y0) / 2
    L = 2.35
    base, orna = {1: ("couro", "bronze"), 2: ("bronze", "bronze_polido"), 3: ("aco", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("aco_escuro", "ouro")}[n]

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 20 + n)
        filete(t, h - 0.024, 0.022, 0.022, orna); filete(t, -h + 0.024, 0.022, 0.022, orna)
        if n == 1:
            for y in (-0.11, 0.09):  # duas correias afiveladas
                t.alto(np.abs(Y - y) - 0.038, 0.020, "couro_escuro", 0.012)
                rebites(t, y, 12, 0.014, 0.014, orna, L)
            t.alto(chama(0, -0.02, 0.10), 0.014, "bronze", 0.008)
            return t
        cx = np.abs(X)
        # placa do meio com a chama da forja
        placa = sdf.elipse(0, 0, 0.25, h * 0.86)
        t.alto(placa, 0.016, None, 0.02)
        t.alto(sdf.borda(placa, 0.013), 0.018, orna, 0.012, True)
        t.alto(chama(0, -0.03, 0.17), 0.030, {2: "bronze_polido", 3: "ouro", 4: "esmalte_vinho", 5: "brasa"}[n], 0.016, True)
        if n == 2:
            rebites(t, h - 0.075, 22, 0.016, 0.016, orna, L); rebites(t, -h + 0.075, 22, 0.016, 0.016, orna, L)
            for k in (0.42, 0.62, 0.82):
                t.alto(np.maximum(np.abs(cx - k) - 0.012, np.abs(Y) - h * 0.60), 0.014, orna, 0.010, True)
        if n >= 3:
            for y in (h - 0.105, -h + 0.105):
                m = np.where(sdf.elipse(0, 0, 0.27, h * 0.92)(X, Y) > 0, 0.0, 1.0)
                a = Tela(X, Y, base); a.H[:] = 0
                xk = (u * 26) % 1 - 0.5
                dd = np.maximum(CHAVE(xk, (Y - y) / 0.075) * 0.075, m)
                t.alto(dd, 0.012, orna, 0.010)
                filete(t, y - math.copysign(0.052, y), 0.007, 0.010, orna)
        if n >= 3:  # martelo e bigorna gravados dos lados
            for sx in (-1, 1):
                x = 0.56 * sx
                m = sdf.uniao(sdf.caixa(x, 0.045, 0.075, 0.032), sdf.caixa(x, -0.03, 0.014, 0.085))
                t.alto(m, -0.014 if n == 3 else 0.018, None if n == 3 else orna, 0.010)
        if n == 4:
            for x, y in ((0, h * 0.70), (0.40, 0), (-0.40, 0), (0.74, 0), (-0.74, 0)):
                t.gema(x, y, 0.036, 0.046, "rubi", orna)
        if n == 5:  # metal rachado com a brasa por dentro
            r = np.abs(ruido(X, Y, 0.30, 77, 3))
            t.alto(np.maximum(0.012 - 0, 0) + r * 0.35 - 0.020, -0.012, "brasa", 0.008)
            filete(t, h - 0.024, 0.022, 0.012, "ouro"); filete(t, -h + 0.024, 0.022, 0.012, "ouro")
        return t
    pc.casca(P, d, (72, 26), fechada=True, borda=0.03)
    if n >= 4:  # labaredas de metal saindo do punho para cima
        for i, u in enumerate(np.linspace(0.34, 0.66, 5)):
            c = [0.14, 0.20, 0.26, 0.20, 0.14][i] * (1.2 if n == 5 else 1)
            pc.folha(quadro_em(P, u, 0.90, 0.0, giro=(0.5 - u) * 1.2, inclina=0.42), c, 0.085, 0.02, "ouro_claro" if n == 4 else "brasa" if i % 2 else "ouro", curva=0.25)
    if n == 5:
        q = quadro_em(P, 0.5, 0.46, 0.035)
        pc.chapa(q, [(0, 0.17), (0.05, 0.08), (0.085, 0.10), (0.095, -0.01), (0.06, -0.09), (0, -0.115), (-0.06, -0.09), (-0.095, 0.0), (-0.06, 0.07), (-0.03, 0.05)], 0.03, "luz", acesa=True)
        for u in (0.20, 0.80):
            pc.gema(quadro_em(P, u, 0.5, 0.012), 0.035, 0.05, 0.03, "brasa", acesa=True, n=10)
    return pc


# ------------------------------------------------------------------ 3. OMBREIRAS DE ATLAS (ombro)
def ombreira(n):
    pc = Peca(512)
    C = np.array([0.0, 0.14, 0.0])
    ab = [1.65, 1.85, 1.95, 2.05, 2.05][n - 1]
    lam = [1, 2, 3, 3, 3][n - 1]
    desce = [0.02, 0.12, 0.20, 0.24, 0.26][n - 1]
    rx, ry, rz = 0.565, 0.600, 0.515

    def P(u, v):
        t = (0.5 - u) * 2 * ab            # em volta do braço; 0 = para fora (+x)
        k = 0.42                          # até aqui (v) são as lâminas de baixo; dali para cima, a cúpula
        w = np.clip(v / k, 0, 1)
        g = np.clip((v - k) / (1 - k), 0, 1) * PI / 2 * 0.985
        r = np.cos(g)
        saia = (1 - w)
        dente = np.where(v < k, (1 - (w * lam) % 1) * 0.035, 0.0)
        x, z = np.cos(t) * r, -np.sin(-t) * r
        q = (np.abs(np.cos(t)) ** 2.3 + np.abs(np.sin(t)) ** 2.3) ** (-1 / 2.3)
        x, z = x * q * (rx + dente + 0.03 * saia), z * q * (rz + dente + 0.03 * saia)
        y = np.sin(g) * ry - saia * desce * (0.55 + 0.45 * np.cos(t * 0.8))
        # inclina a cúpula para fora do corpo
        a = -0.30
        X, Y = x * math.cos(a) - y * math.sin(a) * 1.0, x * math.sin(a) + y * math.cos(a)
        return np.stack([C[0] + X - 0.06, C[1] + Y + 0.06, C[2] + z], -1)
    base, orna = {1: ("couro", "bronze"), 2: ("bronze", "bronze_polido"), 3: ("aco", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("esmalte_azul", "ouro_claro")}[n]

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 30 + n)
        k = 0.42
        vy = np.interp(v[:, 0], v[::-1, 0], Y[::-1, X.shape[1] // 2])[:, None] * np.ones_like(X)
        for i in range(lam + 1):  # filete na beirada de cada lâmina
            vv = k * i / lam
            dd = np.abs(v - vv - 0.022) * 1.35 - 0.018
            t.alto(dd, 0.018 if i < lam else 0.022, orna, 0.015, True)
        t.alto(np.abs(np.minimum(u, 1 - u) - 0.012) * 2.0 - 0.018, 0.018, orna, 0.015, True)
        if n >= 2:
            for i in range(lam):
                yy = float(np.interp(k * (i + 0.55) / lam, v[::-1, 0], Y[::-1, X.shape[1] // 2]))
                m = 13
                t.contas(np.linspace(-0.9, 0.9, m), [yy] * m, 0.018, 0.016, orna)
        y0 = float(np.interp(0.66, v[::-1, 0], Y[::-1, X.shape[1] // 2]))
        r = [0.11, 0.135, 0.16, 0.165, 0.17][n - 1]
        if n >= 2:
            t.alto(sdf.circulo(0, y0, r * 1.32), 0.016, None if n < 5 else "esmalte_azul", 0.02)
            t.alto(sdf.anel(0, y0, r * 1.32, 0.014), 0.018, orna, 0.012, True)
        t.alto(globo(0, y0, r, 0.011 if n > 1 else 0.013), 0.018, orna if n > 1 else "bronze", 0.010, True)
        if n >= 3:
            for sx in (-1, 1):  # ondas do mundo dos lados do globo
                for j in range(3):
                    f = sdf.trilha([(sx * (0.27 + 0.05 * q), y0 - 0.10 + 0.09 * j + 0.022 * math.sin(q * 2.0)) for q in range(7)], 0.010)
                    t.alto(f, 0.012, orna, 0.010, True)
        if n == 4:
            for sx in (-1, 1):
                t.gema(sx * 0.26, y0 + 0.17, 0.035, 0.035, "safira", orna)
            t.gema(0, y0, 0.05, 0.05, "safira", orna)
        if n == 5:  # o céu estrelado
            g = np.random.default_rng(5)
            xs, vs = g.uniform(-0.85, 0.85, 60), g.uniform(0.46, 0.94, 60)
            ysx = np.interp(vs, v[::-1, 0], Y[::-1, X.shape[1] // 2])
            m = np.hypot(xs, ysx - y0) > r * 1.5
            t.contas(xs[m], ysx[m], 0.010, 0.006, "ouro_claro")
        return t
    pc.casca(P, d, (64, 40), borda=0.035)
    if n >= 4:  # crista em pé, como a muralha que segura o céu
        m = 7
        for i in range(m):
            a = (i - (m - 1) / 2) / ((m - 1) / 2)
            c = (0.24 if n == 4 else 0.32) * (1 - 0.5 * a * a)
            pc.folha(quadro_em(P, 0.5 + a * 0.24, 0.84, -0.01, giro=-a * 0.55, inclina=-0.05), c, 0.11, 0.022, "ouro_claro" if i % 2 else "ouro", curva=0.12)
    if n == 5:
        q = quadro_em(P, 0.5, 0.66, 0.035)
        pc.gema(q, 0.055, 0.055, 0.05, "luz_azul", acesa=True)
        for u, v in ((0.33, 0.60), (0.67, 0.60), (0.38, 0.76), (0.62, 0.76), (0.27, 0.50), (0.73, 0.50)):
            o, x, y, z = quadro_em(P, u, v, 0.012)
            e = 0.042
            pc.chapa((o, x, y, z), [(e * (1 if k % 2 == 0 else 0.36) * math.sin(k * PI / 4), e * (1 if k % 2 == 0 else 0.36) * math.cos(k * PI / 4)) for k in range(8)], 0.014, "luz", acesa=True)
    return pc


# ------------------------------------------------------------------ 4. CINTURÃO DE HIPÓLITA (cintura, por cima do cinto da tanga)
def cinturao(n):
    pc = Peca(512)
    h = [0.115, 0.135, 0.150, 0.160, 0.165][n - 1]
    y = 0.165
    fr = [0.02, 0.03, 0.05, 0.06, 0.07][n - 1]
    f = lambda u, v: (0.012, fr * np.exp(-((u - 0.5) / 0.075) ** 2) * (v * 2 - 1))  # noqa: E731
    P = anel([y - h, y + h], [0.0188, -0.032, 0.995, 0.690], exp=2.5, abre=f)
    L = 5.5
    base, orna = {1: ("couro", "bronze"), 2: ("couro_escuro", "bronze_polido"), 3: ("aco", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("marfim", "ouro_claro")}[n]

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 40 + n)
        filete(t, h - 0.018, 0.016, 0.018, orna if n > 1 else "couro_escuro"); filete(t, -h + 0.018, 0.016, 0.018, orna if n > 1 else "couro_escuro")
        fora = np.abs(X) > 0.30
        if n == 1:
            rebites(t, 0, 24, 0.022, 0.018, orna, L)
        if n == 2:  # placas quadradas pregadas
            x = ((u * 18) % 1 - 0.5) * L / 18
            t.alto(np.where(fora, sdf.caixa(0, 0, 0.105, h * 0.62, 0, 0.02)(x, Y), 1), 0.022, "bronze", 0.016)
            t.alto(np.where(fora, sdf.circulo(0, 0, 0.034)(x, Y), 1), 0.022, orna, 0.03, True)
        if n >= 3:
            g = np.where(fora, 0, 1)
            xk = (u * 34) % 1 - 0.5
            t.alto(np.maximum(CHAVE(xk, Y / (h * 0.95)) * h * 0.95, g), 0.014, orna, 0.010)
        if n >= 4:
            for k in np.r_[np.arange(0.62, 2.6, 0.48), -np.arange(0.62, 2.6, 0.48)]:
                t.alto(sdf.elipse(k, 0, 0.085, h * 0.80), 0.016, orna, 0.012)
                t.gema(k, 0, 0.044, 0.062, "rubi" if n == 4 else "safira", "ouro")
        return t
    pc.casca(P, d, (110, 10), fechada=True, borda=0.05)
    # a fivela redonda com o machado de duas lâminas das amazonas
    r = [0.20, 0.23, 0.26, 0.285, 0.30][n - 1]
    o, x, yv, z = quadro_em(P, 0.5, 0.5, 0.0)
    m1, m2 = {1: ("bronze", "bronze_polido"), 2: ("bronze_polido", "bronze"), 3: ("ouro", "aco"), 4: ("ouro_claro", "esmalte_vinho"), 5: ("ouro_claro", "esmalte_azul")}[n]
    pc.disco((o, x, yv, z), r, 0.055, m1, 36)
    pc.disco((o + z * 0.045, x, yv, z), r * 0.80, 0.022, m2, 36)
    e = r * 0.70
    met = [(0.05, 0.42), (0.40, 0.82), (0.72, 0.66), (0.86, 0.30), (0.72, -0.06), (0.40, -0.18), (0.05, 0.20)]
    for sx in (-1, 1):
        pc.chapa((o + z * 0.062, x, yv, z), [(a * e * sx, b * e) for a, b in met], 0.022, m1 if n > 1 else "bronze_polido")
    pc.chapa((o + z * 0.060, x, yv, z), [(-0.07 * e, -e), (0.07 * e, -e), (0.07 * e, 0.98 * e), (-0.07 * e, 0.98 * e)], 0.030, m1 if n > 1 else "bronze_polido")
    if n >= 3:
        for i in range(16):
            a = i * PI / 8
            pc.disco((o + (np.array(x) * math.cos(a) + np.array(yv) * math.sin(a)) * r * 0.90 + z * 0.045, x, yv, z), r * 0.065, 0.022, "ouro" if n != 4 else "rubi", 8)
    if n >= 4:
        pc.gema((o + z * 0.085, x, yv, z), r * 0.17, r * 0.17, 0.04, "rubi", acesa=n == 5)
    if n >= 2:  # pontas de metal penduradas na frente
        q = [0, 2, 4, 6, 8][n - 1]
        for i in range(q):
            a = (i - (q - 1) / 2)
            u = 0.5 + a * 0.034 + math.copysign(0.030, a)
            c = 0.24 - 0.012 * abs(a) + 0.02 * n
            oo, xx, yy, zz = quadro_em(P, u, 0.10, 0.012)
            esc = lambda k: [(-0.052 * k, 0.02), (-0.052 * k, -c + 0.07), (0, -c), (0.052 * k, -c + 0.07), (0.052 * k, 0.02)]  # noqa: E731
            pc.chapa((oo, xx, yy, zz), esc(1), 0.022, "couro_escuro" if n == 2 else "aco" if n == 3 else "ouro")
            pc.disco((oo + yy * (-c + 0.075) + zz * 0.018, xx, yy, zz), 0.030, 0.018, orna, 10)
    if n == 5:  # asas da vitória nos dois lados da fivela
        for sx in (-1, 1):
            for i in range(5):
                qx = quadro_em(P, 0.5 + sx * 0.045, 0.45, 0.035, giro=-sx * (0.75 + i * 0.22), inclina=0.10)
                pc.folha(qx, 0.44 - 0.05 * i, 0.085, 0.018, "ouro_claro" if i % 2 == 0 else "marfim", curva=0.06)
    return pc


# ------------------------------------------------------------------ 5. GREVAS DE AQUILES (canela)
def greva(n):
    pc = Peca(512)
    y0, y1 = [(-0.34, 0.26), (-0.36, 0.34), (-0.38, 0.38), (-0.38, 0.40), (-0.38, 0.40)][n - 1]
    ys = np.linspace(y0, y1, 24)
    s = corte("RightLowerLeg", ys, 0.060)
    joelho = [0.05, 0.10, 0.18, 0.24, 0.28][n - 1]
    volta = [0.62, 0.70, 0.76, 0.80, 0.80][n - 1]
    vinco = lambda u: np.clip(1 - np.abs(u - 0.5) / 0.10, 0, 1)  # noqa: E731
    f = lambda u, v: (0.030 * vinco(u) + 0.035 * v ** 6 + 0.02 * (1 - v) ** 8, joelho * v ** 2 * np.exp(-((u - 0.5) / 0.17) ** 2))  # noqa: E731
    P = anel(ys, s, volta=volta, exp=5.0, abre=f)
    base, orna = {1: ("couro", "bronze"), 2: ("bronze", "bronze_polido"), 3: ("aco", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("aco_escuro", "ouro_claro")}[n]
    h = (y1 - y0) / 2

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 50 + n)
        b = np.minimum(np.minimum(u, 1 - u) * 2.0, np.minimum(v, 1 - v) * (2 * h))
        t.alto(np.abs(b - 0.030) - 0.020, 0.020, orna, 0.016, True)
        cx = np.abs(X)
        if n == 1:
            for y in (-0.22, 0.06):
                t.alto(np.abs(Y - y) - 0.036, 0.018, "couro_escuro", 0.012)
            t.alto(np.maximum(cx - 0.050, np.abs(Y) - h * 0.84), 0.022, "bronze", 0.02)
            t.alto(palmeta(0, 0.10, 0.14, 5), 0.012, "bronze_polido", 0.008, True)
            return t
        # músculos da canela martelados no metal
        for sx in (-1, 1):
            t.alto(sdf.trilha([(sx * 0.20, h * 0.52), (sx * 0.27, 0.02), (sx * 0.17, -h * 0.66)], [0.05, 0.085, 0.035]), 0.026, None, 0.07, True)
        t.alto(palmeta(0, h * 0.42, 0.20 + 0.012 * n, 7), 0.020, orna, 0.012, True)
        if n >= 3:  # tornozelo com grega e ondas de Tétis, a mãe dele
            m = np.maximum(b * -1 + 0.075, -1)
            y = -h + 0.115
            dd = np.maximum(CHAVE((u * 18) % 1 - 0.5, (Y - y) / 0.085) * 0.085, m)
            t.alto(dd, 0.012, orna, 0.010)
            filete(t, y + 0.062, 0.008, 0.012, orna)
            for j in range(3 if n < 5 else 5):
                yy = -h + 0.24 + 0.075 * j
                w = np.abs(Y - yy - 0.018 * np.sin(X * 26 + j * 1.6)) - 0.008
                t.alto(np.maximum(np.maximum(w, m), 0.42 - cx), 0.012, orna, 0.008, True)
        if n >= 4:
            t.gema(0, h * 0.42, 0.042, 0.042, "rubi" if n == 4 else "safira", orna)
            t.gema(0, -h * 0.30, 0.034, 0.055, "rubi" if n == 4 else "safira", orna)
        if n == 5:
            t.alto(sdf.trilha([(0, h * 0.20), (0, -h * 0.12)], 0.012), 0.014, "ouro_claro", 0.01, True)
        return t
    pc.casca(P, d, (64, 32), borda=0.032)
    if n >= 2:  # correias atrás da perna
        for y in (-0.26, 0.10):
            ya = np.linspace(y - 0.035, y + 0.035, 3)
            sb = corte("RightLowerLeg", ya, 0.022)
            B = anel(ya, sb, vira=PI, volta=1 - volta + 0.10, exp=5.0)
            g = np.linspace(0, 1, 15)
            for k in range(14):  # (tira simples, de couro)
                a, b2, c, e = [B(np.array([[uu]]), np.array([[vv]]))[0, 0] for uu, vv in ((g[k], 0), (g[k + 1], 0), (g[k + 1], 1), (g[k], 1))]
                pc.solido([a, b2, c, e], [[0, 1, 2], [0, 2, 3]], "couro_escuro")
    if n >= 4:  # leque de penas no joelho (a crista do elmo dele)
        m = 7 if n == 5 else 5
        for i in range(m):
            a = (i - (m - 1) / 2) / ((m - 1) / 2)
            pc.folha(quadro_em(P, 0.5 + a * 0.09, 0.93, 0.0, giro=-a * 0.75, inclina=0.12), (0.17 if n == 4 else 0.23) * (1 - 0.3 * a * a), 0.075, 0.018, "ouro_claro" if i % 2 == 0 else "ouro", curva=0.15)
    if n == 5:
        pc.gema(quadro_em(P, 0.5, 0.71, 0.030), 0.048, 0.060, 0.045, "luz_azul", acesa=True)
        for sx in (-1, 1):
            for i in range(4):  # barbatanas de onda na panturrilha
                pc.folha(quadro_em(P, 0.5 + sx * 0.33, 0.42 + 0.13 * i, 0.0, giro=-sx * 0.95, inclina=0.55), 0.20 - 0.02 * i, 0.075, 0.016, "ouro_claro" if i % 2 else "ouro", curva=0.2)
    return pc


# ------------------------------------------------------------------ 6. MANTO DE ZEUS (costas). Origem da capa: a dobradiça nos ombros
def manto(n):
    pc = Peca(768)
    alt = [2.55, 2.75, 2.95, 3.10, 3.20][n - 1]
    l0, l1 = 0.86, [1.02, 1.10, 1.20, 1.28, 1.34][n - 1]
    dob = 7

    def P(u, v):
        w = 1 - v  # de cima para baixo
        x = (0.5 - u) * -2
        amp = 0.030 + 0.075 * w ** 0.8
        larg = l0 + (l1 - l0) * w ** 0.8
        fold = np.sin(x * PI * dob / 2 + 0.6 * np.sin(w * 3)) * amp + 0.35 * amp * np.sin(x * 17 + w * 2)
        cur = 0.10 * x * x * w  # (em cima fica reta: não entra nas costas)
        z = 0.17 + 0.16 * w ** 1.5 + fold - cur
        y = 0.13 * np.exp(-(w / 0.06) ** 2) * 0 - alt * w - 0.05 * np.cos(x * PI * dob / 2) * w ** 3 + 0.10 * (1 - x * x) * v ** 8
        return np.stack([x * larg, y + 0.04, z], -1)
    base = {1: "la", 2: "la", 3: "la_fina", 4: "la_fina", 5: "la_fina"}[n]
    fio = {1: "linha_clara", 2: "linha_clara", 3: "linha_ouro", 4: "linha_ouro", 5: "linha_ouro"}[n]

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 60 + n)
        if n == 5:  # a noite descendo pela barra
            k = np.clip((v - 0.15) / 0.75, 0, 1)[..., None]
            t.C = t.C * (0.62 + 0.45 * k) + np.array([0.10, 0.02, 0.20], np.float32) * (1 - k) * 0.35
        # (medidas pelo pano esticado: x de u, y de v)
        x, y = (u - 0.5) * 2.4, (v - 0.5) * alt
        S = Tela(x, y, base); S.px = 2.4 / X.shape[1]; S.H, S.C, S.R, S.M, S.man, S.q, S.s = t.H, t.C, t.R, t.M, t.man, t.q, t.s
        b = np.minimum(1.2 - np.abs(x), y + alt / 2)
        w = [0.05, 0.07, 0.17, 0.20, 0.22][n - 1]
        if n >= 3:
            S.tinta(b - w, "esmalte_azul" if n < 5 else "la_fina", 0.0)
            S.alto(np.abs(b - w) - 0.014, 0.004, fio, 0.01); S.alto(np.abs(b - 0.022) - 0.014, 0.004, fio, 0.01)
            m = np.where(np.abs(b - (w + 0.022) / 2) < w * 0.42, 0, 1)
            h = w * 0.58
            baixo = y + alt / 2 < 1.2 - np.abs(x)
            tb = CHAVE((x / (h * 1.15)) % 1 - 0.5, (y + alt / 2 - (w + 0.022) / 2) / h) * h
            tl = CHAVE((y / (h * 1.15)) % 1 - 0.5, (1.2 - np.abs(x) - (w + 0.022) / 2) / h) * h
            S.alto(np.maximum(np.where(baixo, tb, tl), m), 0.004, fio, 0.008)
        else:
            S.alto(np.abs(b - w) - 0.012 * n, 0.004, fio, 0.01)
            if n == 2:
                S.alto(np.abs(b - w - 0.06) - 0.010, 0.004, fio, 0.01)
        if n >= 2:  # o raio de Zeus; do nível 4 em diante, nas garras da águia
            e = {2: 0.34, 3: 0.46, 4: 0.30, 5: 0.34}[n]
            yy = {2: 0.20, 3: 0.15, 4: -0.30, 5: -0.34}[n]
            if n >= 4:
                S.alto(aguia(0, 0.42, 0.72 if n == 4 else 0.80), 0.006, fio, 0.012)
            S.alto(raio(0, yy, e), 0.006, fio, 0.012)
            if n == 3:
                S.alto(sdf.anel(0, yy, 0.56, 0.014), 0.004, fio, 0.01); S.alto(sdf.anel(0, yy, 0.61, 0.007), 0.004, fio, 0.008)
        if n >= 4:  # estrelas espalhadas
            g = np.random.default_rng(9)
            for _ in range(26 if n == 5 else 12):
                sx, sy = g.uniform(-0.88, 0.88), g.uniform(-alt / 2 + 0.35, alt / 2 - 0.25)
                if abs(sx) < 0.80 and -0.75 < sy < 1.05:
                    continue
                S.alto(sdf.estrela(sx, sy, g.uniform(0.03, 0.055), 0.013, 4), 0.004, fio, 0.006)
        # trama do tecido
        t.H, t.C, t.R, t.M, t.man, t.q, t.s = S.H, S.C, S.R, S.M, S.man, S.q, S.s
        t.H = t.H + 0.0010 * np.sin(x * 2 * PI / 0.022) * np.sin(y * 2 * PI / 0.022)
        return t
    pc.casca(P, d, (56, 26), avesso=0.03, borda=0.03)
    if n == 5:  # franja de contas de ouro
        for i in range(21):
            q = quadro_em(P, (i + 0.5) / 21, 0.004, -0.012)
            pc.ponta((q[0], np.array(q[1]), -np.array(q[2]), np.array(q[3])), 0.022, 0.12, "ouro")
    return pc


def gola(n):
    """o pano enrolado nos ombros e os broches (UpperTorso; estica com medirTronco)"""
    pc = Peca(256)
    # caminho: do broche direito, por cima do trapézio, atrás do pescoço, ao broche esquerdo
    k = np.array([[0.62, 0.70, -0.60], [0.66, 0.90, -0.42], [0.66, 1.05, -0.08], [0.60, 1.04, 0.26], [0.40, 0.98, 0.50], [0, 0.95, 0.58]])
    k = np.r_[k, k[-2::-1] * [-1, 1, 1]]
    from scipy.interpolate import CubicSpline
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(k, axis=0), axis=1))]; s /= s[-1]
    cs = CubicSpline(s, k)
    r0 = 0.115 + 0.006 * n

    def P(u, v):
        p, t = cs(u), cs(u, 1); t = t / np.linalg.norm(t, axis=-1, keepdims=True)
        fora = p * [1, 0.25, 1] + [0, 0.35, 0]; fora = fora - (fora * t).sum(-1, keepdims=True) * t
        fora /= np.linalg.norm(fora, axis=-1, keepdims=True)
        lado = np.cross(fora, t)
        a = v * 2 * PI
        r = (r0 * (0.55 + 0.45 * np.sin(PI * u) ** 0.5) * (1 + 0.13 * np.sin(a * 5 + u * 26)))[..., None]
        return p + (fora * np.cos(a)[..., None] + lado * np.sin(a)[..., None]) * r * [1.0, 0.8, 1.0]
    base = "la" if n < 3 else "la_fina"

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 70 + n)
        fio = "linha_clara" if n < 3 else "linha_ouro"
        t.tinta((np.abs((v * 5 + u * 21) % 1 - 0.5) - 0.08) * 0.14, fio, 0.9 if n > 1 else 0.0)
        t.H = t.H + 0.0010 * np.sin(X * 2 * PI / 0.03) * np.sin(v * 2 * PI * 24)
        return t
    pc.casca(P, d, (64, 20), borda=0)
    m1, m2 = {1: ("bronze", "bronze_polido"), 2: ("bronze_polido", "bronze"), 3: ("ouro", "aco"), 4: ("ouro", "ouro_claro"), 5: ("ouro_claro", "ouro")}[n]
    r = [0.11, 0.125, 0.14, 0.155, 0.165][n - 1]
    bro = []
    for sx in (-1, 1):
        o = np.array([sx * 0.62, 0.69, -0.685]); z = np.array([sx * 0.22, 0.12, -1.0]); z /= np.linalg.norm(z)
        x = np.cross([0, 1, 0], z); x /= np.linalg.norm(x); y = np.cross(z, x)
        if n >= 3:
            for i in range(12):
                a = i * PI / 6
                dd = y * math.cos(a) + x * math.sin(a)
                pc.ponta((o + dd * r * 0.8 + z * 0.01, x * math.cos(a) - y * math.sin(a), dd, z), r * 0.16, r * (0.45 if n < 5 else 0.62), m2)
        pc.disco((o, x, y, z), r, 0.045, m1, 24); pc.disco((o + z * 0.036, x, y, z), r * 0.74, 0.016, m2, 24)
        e = r * 0.62
        p = [(0.10, 1.0), (-0.34, 0.02), (-0.04, 0.10), (-0.14, -1.0), (0.32, -0.16), (0.06, -0.10)]
        pc.chapa((o + z * 0.050, x, y, z), [(a * e, b * e) for a, b in p], 0.018, m1 if n > 1 else "bronze_polido", acesa=n == 5)
        bro.append(o)
    if n >= 2:  # corrente de um broche ao outro
        voltas = 1 if n < 4 else 2
        for j in range(voltas):
            q = 17
            for i in range(q):
                t = (i + 0.5) / q
                x = -0.56 + 1.12 * t
                c = 1 - (2 * t - 1) ** 2
                o = np.array([x, 0.66 - (0.10 + 0.11 * j) * c, -0.685 - 0.075 * c])
                pc.disco((o, np.array([-1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, -1.0])), 0.030, 0.026, m1 if i % 2 else m2, 8)
            if n >= 4 and j == 1:
                pc.gema((np.array([0, 0.66 - 0.21 - 0.055, -0.775]), np.array([-1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, -1.0])), 0.05, 0.066, 0.04, "safira", acesa=n == 5)
    return pc


# ------------------------------------------------------------------ os antigos: enfeite que se soma à malha deles (níveis 2 a 5)
def ler_glb(nomes):
    b = open(os.path.join(RAIZ, "assets", "equipamentos.glb"), "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    g, o = json.loads(b[20:20 + n]), 28 + n
    r = {}
    for no in g["nodes"]:
        if no.get("name") in nomes and "mesh" in no:
            a = g["accessors"][g["meshes"][no["mesh"]]["primitives"][0]["attributes"]["POSITION"]]
            v = g["bufferViews"][a["bufferView"]]
            r[no["name"]] = np.frombuffer(b, np.float32, a["count"] * 3, o + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3).copy()
    return r


CENTROS = {"Elmo": (-0.0021, 0.0391, 0.0636), "Cadarco": (-0.0001, 0.2961, -0.0059)}


def por_cima(V, ys, folga, nu=72, exclui=None):
    """anel que segue a superfície de fora de uma malha pronta: raio máximo por ângulo e altura"""
    a = np.arctan2(-V[:, 0], -V[:, 2])
    r = np.hypot(V[:, 0], V[:, 2])
    R = np.zeros((len(ys), nu))
    for j, y in enumerate(ys):
        for i in range(nu):
            t = -PI + 2 * PI * i / nu
            m = (np.abs(V[:, 1] - y) < 0.05) & (np.abs((a - t + PI) % (2 * PI) - PI) < 0.09)
            R[j, i] = r[m].max() if m.any() else np.nan
    for j in range(len(ys)):
        ok = np.isfinite(R[j]); R[j] = np.interp(np.arange(nu), np.where(ok)[0], R[j][ok], period=nu)
    R = gaussian_filter(np.maximum(R, gaussian_filter(R, (0.7, 1.2), mode=("nearest", "wrap"))), (0.8, 1.4), mode=("nearest", "wrap")) + folga
    return R


def elmo_enfeite(n):
    """diadema de guerra na testa do elmo (a crina continua preta)"""
    pc = Peca(512)
    V = ler_glb({"Elmo"})["Elmo"]
    V = V - (V.min(0) + V.max(0)) / 2
    y0, y1 = [(0, 0), (0.30, 0.40), (0.27, 0.43), (0.24, 0.46), (0.22, 0.48)][n - 1]
    # a malha do arquivo sai girada 180 graus em relação ao jogo? a viseira aberta (a frente) decide
    V = V + CENTROS["Elmo"]
    ys = np.linspace(y0 - 0.06, y1 + 0.10, 9)
    R = por_cima(V, ys, 0.018)
    volta = [0, 0.50, 0.62, 0.72, 0.80][n - 1]
    pico = [0, 0.03, 0.06, 0.09, 0.11][n - 1]

    def P(u, v):
        t = 2 * PI * (u - 0.5) * volta
        y = y0 + (y1 - y0) * v + pico * (v * 2 - 1) * np.exp(-((u - 0.5) / (0.07 / volta)) ** 2)
        j = np.interp(y, ys, np.arange(len(ys))); i = ((t + PI) / (2 * PI) * 72) % 72
        from scipy.ndimage import map_coordinates
        r = map_coordinates(R, [j, i], order=1, mode="grid-wrap")
        return np.stack([-np.sin(t) * r, y, -np.cos(t) * r], -1)
    base, orna = {2: ("bronze", "bronze_polido"), 3: ("bronze_polido", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("ouro_claro", "ouro")}[n]
    h = (y1 - y0) / 2

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 80 + n)
        b = np.minimum(np.minimum(u, 1 - u) * 3, np.minimum(v, 1 - v) * 2 * h)
        t.alto(np.abs(b - 0.014) - 0.012, 0.014, orna, 0.012, True)
        if n == 2:
            t.contas(np.linspace(-1.0, 1.0, 15), [0] * 15, 0.017, 0.014, orna)
        else:
            t.alto(np.maximum(CHAVE((u * 20) % 1 - 0.5, Y / (h * 0.95)) * h * 0.95, 0.20 - np.abs(X)), 0.012, orna, 0.010)
        if n >= 4:
            for x in (-0.95, -0.55, 0.55, 0.95):
                t.gema(x, 0, 0.040, 0.052, "rubi" if n == 4 else "safira", orna)
        return t
    pc.casca(P, d, (72, 10), borda=0.02)
    o, x, y, z = quadro_em(P, 0.5, 0.5, 0.01)
    r = 0.062 + 0.014 * n
    pc.disco((o, x, y, z), r, 0.03, base, 24)
    # o lambda de Esparta
    e = r * 0.62
    pc.chapa((o + z * 0.024, x, y, z), [(0, e), (e * 0.85, -e * 0.8), (e * 0.45, -e * 0.8), (0, e * 0.25), (-e * 0.45, -e * 0.8), (-e * 0.85, -e * 0.8)], 0.022, orna if n < 5 else "luz", acesa=n == 5)
    if n >= 4:  # louros de vitória subindo dos lados
        k = np.linspace(0.10, 0.34, 5 if n == 4 else 7)
        coroa_folhas(pc, P, np.r_[0.5 - k, 0.5 + k], 0.85, 0.17, 0.062, "ouro_claro", inclina=0.35)
    return pc


def medalha_enfeite(n):
    """aro em volta do medalhão de Hércules (o disco dele é 0,73 x 0,88: o aro abraça por fora). Origem: o meio do disco"""
    pc = Peca(256)
    r = 0.385
    base, orna = {2: ("bronze", "bronze_polido"), 3: ("aco", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("ouro_claro", "ouro")}[n]
    w = [0, 0.035, 0.045, 0.055, 0.055][n - 1]
    zc = -0.055

    def P(u, v):  # toro: u em volta do disco, v em volta do aro
        a, b = 2 * PI * u, 2 * PI * v
        q = r + w * np.cos(b)
        return np.stack([-np.sin(a) * q, np.cos(a) * q, zc + 0.7 * w * np.sin(b)], -1)

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 90 + n)
        L = 2 * PI * r
        t.H = t.H + 0.010 * np.sin(u * 2 * PI * 26 + v * 2 * PI) * (n != 3)
        if n == 3:
            t.alto(np.abs((u * 24) % 1 - 0.5) * L / 24 - 0.016, 0.010, orna, 0.01, True)
        return t
    pc.casca(P, d, (72, 10), borda=0)
    X, Yv, Z = np.array([-1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, -1.0])

    def em(a, q, z=0.0):
        dd = Yv * math.cos(a) + X * math.sin(a)
        return (dd * q + Z * (-zc + z), X * math.cos(a) - Yv * math.sin(a), dd, Z)
    if n == 2:
        for a in (PI / 4, 3 * PI / 4, -PI / 4, -3 * PI / 4):
            pc.disco(em(a, r, 0.02), 0.045, 0.03, orna, 12)
    if n >= 3:  # raios
        m = {3: 12, 4: 16, 5: 20}[n]
        for i in range(m):
            a = (i + 0.5) * 2 * PI / m
            if math.cos(a) > 0.93:  # (em cima passa a argola)
                continue
            pc.ponta(em(a, r + w * 0.7), 0.030, {3: 0.09, 4: 0.13, 5: 0.17}[n] * (1 if i % 2 else 0.7), orna)
    if n >= 4:
        for i in range(8):
            a = (i + 0.5) * PI / 4
            pc.gema(em(a, r, 0.030), 0.030, 0.030, 0.026, "rubi", acesa=n == 5, n=10)
    return pc


def canela_enfeite(n):
    """perneira alada por cima do cadarço das sandálias (LowerLeg)"""
    pc = Peca(256)
    y0, y1 = [(0, 0), (0.40, 0.50), (0.37, 0.52), (0.34, 0.54), (0.33, 0.55)][n - 1]
    ys = np.linspace(y0, y1, 8)
    s = corte("RightLowerLeg", ys, 0.0)
    s[:, 2:] = np.maximum(s[:, 2:] + 0.03, [0.395, 0.465])
    P = anel(ys, s, exp=5.0)
    base, orna = {2: ("couro_escuro", "bronze_polido"), 3: ("bronze_polido", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("marfim", "ouro_claro")}[n]
    h = (y1 - y0) / 2

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 100 + n)
        filete(t, h - 0.014, 0.013, 0.014, orna); filete(t, -h + 0.014, 0.013, 0.014, orna)
        if n == 2:
            rebites(t, 0, 16, 0.017, 0.014, orna, 2.6)
        else:
            grega(t, u, 0, h * 1.15, 18, 0.012, orna)
        return t
    pc.casca(P, d, (56, 8), fechada=True, borda=0.02)
    q = quadro_em(P, 0.5, 0.5, 0.012)
    pc.disco(q, 0.05 + 0.008 * n, 0.03, orna, 16)
    if n >= 4:
        pc.gema((q[0] + q[3] * 0.028, *q[1:]), 0.04, 0.04, 0.035, "safira", acesa=n == 5, n=12)
    if n >= 3:  # asinhas do lado de fora
        for i in range({3: 3, 4: 4, 5: 6}[n]):
            pc.folha(quadro_em(P, 0.27, 0.35, 0.012, giro=-0.35 - i * 0.30, inclina=0.18), (0.26 if n < 5 else 0.34) - 0.028 * i, 0.075, 0.014, "marfim" if n > 3 else orna, curva=0.08)
    return pc


def leao_enfeite(n):
    """peitoral entre os dois broches do manto do leão (UpperTorso): corrente, garras do bicho e o sol de Nemeia"""
    pc = Peca(256)
    base, orna = {2: ("bronze", "bronze_polido"), 3: ("bronze_polido", "ouro"), 4: ("ouro", "ouro_claro"), 5: ("ouro_claro", "ouro")}[n]
    w = [0, 0.030, 0.042, 0.052, 0.058][n - 1]

    def P(u, v):
        x = (0.5 - u) * 0.98
        c = 1 - (2 * u - 1) ** 2
        y = 0.68 - 0.17 * c
        return np.stack([x, y + (v - 0.5) * 2 * w * (0.65 + 0.35 * c), -0.655 - 0.085 * c + 0 * v - 0.012 * np.sin(PI * v)], -1)

    def d(X, Y, u, v):
        t = Tela(X, Y, base, 110 + n)
        t.alto((0.10 - np.minimum(v, 1 - v)) * 2 * w, 0.010, orna, 0.006, True)
        t.alto(np.abs((u * 17) % 1 - 0.5) * 1.05 / 17 - 0.010, 0.010 if n > 2 else -0.008, orna, 0.008, True)
        return t
    pc.casca(P, d, (40, 6), avesso=0.03, borda=0.03)
    m = {2: 5, 3: 7, 4: 9, 5: 9}[n]
    for i in range(m):  # as garras
        a = (i - (m - 1) / 2) / ((m - 1) / 2)
        o, x, y, z = quadro_em(P, 0.5 + a * 0.40, 0.10, 0.008)
        pc.folha((o, -x, -y, z), (0.13 if n < 5 else 0.17) * (1 - 0.35 * a * a), 0.050, 0.020, "marfim", curva=0.35)
    if n >= 3:
        o, x, y, z = quadro_em(P, 0.5, 0.5, 0.012)
        rosto_sol(pc, (o, x, y, z), 0.075 + 0.008 * n, base, orna, n)
        if n >= 4:
            pc.gema((o + z * 0.040, x, y, z), 0.045, 0.045, 0.035, "rubi", acesa=n == 5, n=12)
    return pc


ITENS = {  # nome: (função, parte, tem par do outro lado, níveis)
    "Coroa": (coroa, "Head", False, (1, 2, 3, 4, 5)), "Bracelete": (bracelete, "RightLowerArm", True, (1, 2, 3, 4, 5)),
    "Ombreira": (ombreira, "RightUpperArm", True, (1, 2, 3, 4, 5)), "Cinturao": (cinturao, "LowerTorso", False, (1, 2, 3, 4, 5)),
    "Greva": (greva, "RightLowerLeg", True, (1, 2, 3, 4, 5)), "ZeusCapa": (manto, "UpperTorso", False, (1, 2, 3, 4, 5)),
    "ZeusGola": (gola, "UpperTorso", False, (1, 2, 3, 4, 5)), "ElmoNivel": (elmo_enfeite, "Head", False, (2, 3, 4, 5)),
    "MedalhaNivel": (medalha_enfeite, "UpperTorso", False, (2, 3, 4, 5)), "CanelaNivel": (canela_enfeite, "RightLowerLeg", True, (2, 3, 4, 5)),
    "LeaoNivel": (leao_enfeite, "UpperTorso", False, (2, 3, 4, 5)),
}


def fazer(arg):
    nome, n = arg
    pc = ITENS[nome][0](n)
    return nome, n, pc.pronta(), pc.luzes()


if __name__ == "__main__":
    from multiprocessing import Pool
    so = sys.argv[3].split(",") if len(sys.argv) > 3 else list(ITENS)
    tarefas = [(k, n) for k in so for n in ITENS[k][3]]
    malhas, tab = [], []
    with Pool(4) as p:
        for nome, n, m, luz in p.map(fazer, tarefas, chunksize=1):
            parte, par = ITENS[nome][1:3]
            for suf, g, mat in (("", m, f"{nome}_{n}"), ("_Luz", luz, None)):
                if g is None:
                    continue
                c, t = (g["V"].min(0) + g["V"].max(0)) / 2, g["V"].max(0) - g["V"].min(0)
                for lado in ((False, True) if par else (False,)):
                    id_ = f"{nome}_{n}{suf}{'_E' if lado else ''}"
                    malhas.append((id_, g, mat, lado))
                    pp = parte.replace("Right", "Left") if lado else parte
                    tab.append((id_, pp, (-c[0] if lado else c[0], c[1], c[2]), t))
            print(nome, n, len(m["T"]), "tri", 0 if luz is None else len(luz["T"]), "luz", np.round(m["V"].max(0) - m["V"].min(0), 2), flush=True)
    glb(sys.argv[1], malhas, None)
    print(round(os.path.getsize(sys.argv[1]) / 1e6, 1), "MB", len(malhas), "malhas")
    if len(sys.argv) > 2 and sys.argv[2] != "-":
        with open(sys.argv[2], "w") as f:
            f.write("--!strict\n-- GERADO por tools/equipamentos/evolucao.py (não edite à mão: mude lá e gere de novo).\n-- Malhas dos acessórios por nível (assets/acessorios_evolucao.glb em ServerStorage > ModelosEquipamentos): a parte do\n"
                    "-- corpo, o centro no espaço dela (corpo \"Man\" sem músculos) e o tamanho. MedalhaNivel: a partir do meio do medalhão;\n-- ZeusCapa: a partir da dobradiça nos ombros. _E = lado esquerdo; _Luz = pedras acesas (Neon).\nreturn {\n")
            for i, p, c, t in tab:
                f.write(f'\t{i} = {{ parte = "{p}", centro = Vector3.new({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}), tamanho = Vector3.new({t[0]:.4f}, {t[1]:.4f}, {t[2]:.4f}) }},\n')
            f.write("}\n")
