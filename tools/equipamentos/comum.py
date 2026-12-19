"""Ferramentas da escultura dos equipamentos (tools/equipamentos): usa a grade SDF de tools/armadura/armadura.py e
acrescenta cor, metal e aspereza por vértice, ruído, desgaste (quina clara, sulco escuro) e mechas de pelo.

Uma "alta" é dict(V, T, C, R, M): vértices, triângulos, cor sRGB, aspereza e metal por vértice.
"""
import math
import os
import sys

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, "..", "armadura"))
from armadura import Grade, casca, suave, uniao, amostrar, simplificar, normais_suaves  # noqa: E402,F401

SEM_LIMITE = 10 ** 9


def rgb(r, g, b):
    return np.array([r, g, b], float) / 255


def ruido(P, escala, oitavas=3, semente=0):
    """ruído suave de -1 a 1 nos pontos P (escala = tamanho da mancha)."""
    from scipy.ndimage import map_coordinates
    g = np.random.default_rng(semente).uniform(-1, 1, (32, 32, 32)).astype(np.float32)
    soma, peso, total = 0.0, 1.0, 0.0
    for k in range(oitavas):
        q = P / escala * 2 ** k + 7.3 * k
        soma = soma + peso * map_coordinates(g, q.T, order=1, mode="grid-wrap")
        total += peso
        peso *= 0.5
    return soma / total


def curvatura(V, T, voltas=4):
    """-1 (sulco) a 1 (quina), alisada: serve de desgaste do metal e de sujeira nos cantos."""
    from scipy.sparse import coo_matrix, diags
    n = len(V)
    i = np.concatenate([T[:, 0], T[:, 1], T[:, 2], T[:, 1], T[:, 2], T[:, 0]])
    j = np.concatenate([T[:, 1], T[:, 2], T[:, 0], T[:, 0], T[:, 1], T[:, 2]])
    A = coo_matrix((np.ones(len(i), np.float32), (i, j)), (n, n)).tocsr()
    A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    S = V
    for _ in range(voltas):
        S = A @ S
    c = np.einsum("ij,ij->i", V - S, normais_suaves(V, T))
    for _ in range(2):
        c = A @ c
    return np.clip(c / (np.percentile(np.abs(c), 93) + 1e-9), -1, 1)


def pintar(V, T, cor, aspereza, metal, quina=0.0, sulco=0.0, mancha=0.0, tam=0.2, semente=1):
    """cor: fixa ou (n, 3). quina/sulco: quanto a quina clareia e o sulco escurece; mancha: variação de tom."""
    C = np.tile(cor, (len(V), 1)) if np.ndim(cor) == 1 else np.array(cor)
    c = curvatura(V, T)
    tom = 1 + quina * np.clip(c, 0, 1) - sulco * np.clip(-c, 0, 1)
    if mancha:
        tom = tom + mancha * ruido(V, tam, 4, semente)
    C = np.clip(C * tom[:, None], 0, 1)
    R = np.clip(aspereza - 0.5 * quina * np.clip(c, 0, 1) * 0.4 + sulco * 0.3 * np.clip(-c, 0, 1)
                + mancha * 0.6 * ruido(V, tam * 0.4, 3, semente + 1), 0.08, 1)
    return dict(V=V, T=T, C=C, R=np.broadcast_to(R, len(V)).copy(), M=np.full(len(V), float(metal)))


def juntar(*partes):
    sai = {k: np.concatenate([p[k] for p in partes]) for k in ("V", "C", "R", "M")}
    base, ts = 0, []
    for p in partes:
        ts.append(p["T"] + base)
        base += len(p["V"])
    sai["T"] = np.concatenate(ts)
    return sai


def poligono(x, y, pts):
    """distância com sinal (2D) até o polígono (negativa dentro)."""
    pts = np.asarray(pts, float)
    d = np.full(np.shape(x), 1e9)
    s = np.ones(np.shape(x))
    j = len(pts) - 1
    for i in range(len(pts)):
        e, w = pts[j] - pts[i], (x - pts[i][0], y - pts[i][1])
        t = np.clip((w[0] * e[0] + w[1] * e[1]) / (e @ e), 0, 1)
        d = np.minimum(d, (w[0] - e[0] * t) ** 2 + (w[1] - e[1] * t) ** 2)
        c1, c2 = y >= pts[i][1], y < pts[j][1]
        c3 = e[0] * w[1] > e[1] * w[0]
        troca = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        s = np.where(troca, -s, s)
        j = i
    return s * np.sqrt(d)


def curva(pts, n=200):
    """curva suave (pchip por comprimento) pelos pontos."""
    from scipy.interpolate import PchipInterpolator
    pts = np.asarray(pts, float)
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    return PchipInterpolator(t, pts)(np.linspace(0, t[-1], n))


def dist_curva(P, pts, passo=0.004):
    from scipy.spatial import cKDTree
    return cKDTree(amostrar(pts, passo)).query(P, workers=-1)[0]


def esferas(P_grade, centros, r):
    """distância até bolinhas (rebites) nos centros dados."""
    from scipy.spatial import cKDTree
    return cKDTree(centros).query(P_grade, workers=-1)[0] - r


def mechas(raiz, direcao, normal, compr, larg, grossura, queda=0.35, erguer=0.25, faixa=None, segs=5, semente=0, torcer=0.5):
    """mechas de pelo: cada uma sai de raiz, vai por "direcao" colada na "normal", sobe um pouco e cai (queda).
    Seção em losango achatado, ponta fina. Devolve V, T, UV (u = ao longo da largura dentro da faixa, v = raiz->ponta)."""
    rng = np.random.default_rng(semente)
    n = len(raiz)
    d = direcao / np.linalg.norm(direcao, axis=1, keepdims=True)
    m = normal / np.linalg.norm(normal, axis=1, keepdims=True)
    faixa = rng.integers(0, 8, n) if faixa is None else faixa
    ts = np.linspace(0, 1, segs + 1)
    perfil = np.interp(ts, [0, 0.15, 0.4, 0.75, 1], [0.75, 1.0, 0.92, 0.52, 0.02])
    tor = rng.uniform(-torcer, torcer, n)
    V = np.zeros((n, segs + 1, 4, 3))
    for k, t in enumerate(ts):
        sobe = erguer * np.sin(t * math.pi * 0.75)
        p = raiz + d * (compr * t)[:, None] + m * (compr * sobe)[:, None]
        p[:, 1] -= compr * queda * t ** 2
        lado = np.cross(d, m)
        lado /= np.linalg.norm(lado, axis=1, keepdims=True)
        p = p + lado * (np.sin(t * 3) * tor * compr * 0.3)[:, None]
        w, h = (larg * perfil[k] / 2)[:, None], (grossura * perfil[k] / 2)[:, None]
        V[:, k, 0], V[:, k, 1], V[:, k, 2], V[:, k, 3] = p - lado * w, p + m * h, p + lado * w, p - m * h * 0.6
    u = np.array([0.02, 0.5, 0.98, 0.5])
    UV = np.zeros((n, segs + 1, 4, 2))
    UV[..., 0] = (faixa[:, None, None] + 0.03 + 0.94 * u[None, None]) / 8
    UV[..., 1] = (0.01 + 0.98 * ts)[None, :, None]
    quad = []
    for k in range(segs):
        for a in range(4):
            b = (a + 1) % 4
            i0, i1, i2, i3 = k * 4 + a, k * 4 + b, (k + 1) * 4 + b, (k + 1) * 4 + a
            quad += [[i0, i1, i2], [i0, i2, i3]]
    quad = np.array(quad)
    T = (quad[None] + (np.arange(n) * (segs + 1) * 4)[:, None, None]).reshape(-1, 3)
    V, UV = V.reshape(-1, 3), UV.reshape(-1, 2)
    tri = V[T[: len(quad)]]
    vol = np.einsum("ij,ij->i", tri[:, 0] - tri[0, 0], np.cross(tri[:, 1] - tri[0, 0], tri[:, 2] - tri[0, 0])).sum()
    return V, (T if vol > 0 else T[:, ::-1]), UV
