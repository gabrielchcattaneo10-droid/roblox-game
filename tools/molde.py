"""Molde do Gabriel (assets/molde_100.glb): o corpo no tamanho máximo (100%).

Lê o arquivo, põe no sistema do nosso corpo (frente = +Z, cima = +Y, direita do personagem = -X,
pés em y = -2.56, escala ESCALA) e oferece ferramentas: normais, vizinhos e raios contra a malha.
"""
import json
import os
import struct

import numpy as np

ARQUIVO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "molde_100.glb")
ESCALA = 0.85            # o molde tem ~6.3 de altura; assim fica do tamanho de um R15 comum
PE_NO_CHAO = -2.56       # y dos pés no nosso arquivo


def para_corpo(p):
    """Ponto(s) do molde (cima = +Z, frente = -Y) -> nosso sistema."""
    p = np.asarray(p, float)
    return np.stack([p[..., 0] * ESCALA, (p[..., 2] - 0.17) * ESCALA + PE_NO_CHAO, -p[..., 1] * ESCALA], -1)


def ponto(x, y, z):
    """Atalho: ponto escrito em coordenadas do molde já virado (x, altura, frente) -> nosso sistema."""
    return np.array([x * ESCALA, (y - 0.17) * ESCALA + PE_NO_CHAO, z * ESCALA])


def ler(caminho=ARQUIVO):
    """{nome da malha: (V, I)} no nosso sistema."""
    d = open(caminho, "rb").read()
    tam = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + tam])
    b = d[20 + tam + 8:]

    def acc(i, n):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        tipo = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]]
        x = np.frombuffer(b, tipo, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        return x.reshape(-1, n) if n > 1 else x

    saida = {}
    for no in j["nodes"]:
        if "mesh" not in no:
            continue
        prim = j["meshes"][no["mesh"]]["primitives"][0]
        P = acc(prim["attributes"]["POSITION"], 3).astype(float)
        I = acc(prim["indices"], 1).reshape(-1, 3).astype(np.int64)
        V = para_corpo(P)
        # garante triângulos virados para fora (volume positivo)
        f = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]])
        if np.sum(f * V[I[:, 0]]) < 0:
            I = I[:, [0, 2, 1]]
        saida[no["name"]] = (V, I)
    return saida


def normais(V, I):
    N = np.zeros_like(V)
    f = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]])
    for c in range(3):
        np.add.at(N, I[:, c], f)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)


def vizinhos(n, I):
    """Lista de arestas (a, b) sem repetição."""
    e = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]])
    e = np.sort(e, axis=1)
    return np.unique(e, axis=0)


def suavizar(valores, arestas, n, vezes):
    """Média com os vizinhos, várias vezes (valores: (n, k))."""
    v = valores.copy()
    grau = np.bincount(arestas.ravel(), minlength=n).astype(float)[:, None]
    for _ in range(vezes):
        soma = np.zeros_like(v)
        np.add.at(soma, arestas[:, 0], v[arestas[:, 1]])
        np.add.at(soma, arestas[:, 1], v[arestas[:, 0]])
        v = 0.5 * v + 0.5 * soma / np.maximum(grau, 1)
    return v


class Raio:
    """Raios contra uma malha (Möller–Trumbore), só com os triângulos perto da região pedida."""

    def __init__(self, V, I):
        self.T = V[I]
        self.centro = self.T.mean(1)

    def cruzar(self, O, D, alvo_t, folga=0.6):
        """Para cada raio O + t*D, o cruzamento com t mais perto de alvo_t (NaN se nenhum)."""
        cmin, cmax = O.min(0) - folga - abs(alvo_t) - 0.6, O.max(0) + folga + abs(alvo_t) + 0.6
        sel = np.all((self.centro > cmin) & (self.centro < cmax), axis=1)
        T = self.T[sel]
        v0, e1, e2 = T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
        saida = np.full(len(O), np.nan)
        for k in range(0, len(O), 48):
            o, d = O[k:k + 48, None, :], D[k:k + 48, None, :]
            pv = np.cross(d, e2[None])
            det = (e1[None] * pv).sum(-1)
            ok = np.abs(det) > 1e-12
            inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
            tv = o - v0[None]
            u = (tv * pv).sum(-1) * inv
            qv = np.cross(tv, e1[None])
            v = (d * qv).sum(-1) * inv
            t = (e2[None] * qv).sum(-1) * inv
            hit = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (np.abs(t - alvo_t) < folga)
            dist = np.where(hit, np.abs(t - alvo_t), np.inf)
            m = dist.argmin(1)
            idx = np.arange(len(m))
            saida[k:k + 48] = np.where(np.isfinite(dist[idx, m]), t[idx, m], np.nan)
        return saida


def simplificar(V, I, alvo_vertices):
    """Reduz a malha (colapso de arestas por erro quádrico), mantendo o formato."""
    import heapq
    V = V.copy()
    nV = len(V)
    I = I.copy()
    vivo_f = np.ones(len(I), bool)
    faces_de = [set() for _ in range(nV)]
    for f, t in enumerate(I):
        for v in t:
            faces_de[v].add(f)
    Q = np.zeros((nV, 4, 4))
    a, b, c = V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]
    n = np.cross(b - a, c - a)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    p = np.concatenate([n, -np.sum(n * a, axis=1, keepdims=True)], 1)
    K = p[:, :, None] * p[:, None, :]
    for k in range(3):
        np.add.at(Q, I[:, k], K)
    vivo_v = np.ones(nV, bool)
    versao = np.zeros(nV, np.int64)

    def vizinhos_de(v):
        s = set()
        for f in faces_de[v]:
            s.update(I[f])
        s.discard(v)
        return s

    def custo(u, w):
        q = Q[u] + Q[w]
        melhor = None
        for x in (V[u], V[w], (V[u] + V[w]) / 2):
            h = np.append(x, 1.0)
            e = h @ q @ h
            if melhor is None or e < melhor[0]:
                melhor = (e, x)
        return melhor

    heap = []

    def empurrar(u, w):
        e, _ = custo(u, w)
        heapq.heappush(heap, (e, u, w, versao[u], versao[w]))

    for u in range(nV):
        for w in vizinhos_de(u):
            if u < w:
                empurrar(u, w)
    restantes = nV
    while restantes > alvo_vertices and heap:
        e, u, w, vu, vw = heapq.heappop(heap)
        if not (vivo_v[u] and vivo_v[w]) or versao[u] != vu or versao[w] != vw:
            continue
        Nu, Nw = vizinhos_de(u), vizinhos_de(w)
        if w not in Nu or len(Nu & Nw) != 2:
            continue
        _, x = custo(u, w)
        # não deixa nenhum triângulo virar
        ok = True
        for v in (u, w):
            for f in faces_de[v]:
                t = I[f]
                if u in t and w in t:
                    continue
                P = V[t].copy()
                n0 = np.cross(P[1] - P[0], P[2] - P[0])
                P[list(t).index(v)] = x
                n1 = np.cross(P[1] - P[0], P[2] - P[0])
                if np.dot(n0, n1) <= 0.2 * np.linalg.norm(n0) * np.linalg.norm(n1):
                    ok = False
                    break
            if not ok:
                break
        if not ok:
            continue
        V[u] = x
        Q[u] += Q[w]
        for f in list(faces_de[w]):
            t = I[f]
            if u in t:
                vivo_f[f] = False
                for v in t:
                    faces_de[v].discard(f)
            else:
                t[t == w] = u
                faces_de[u].add(f)
        faces_de[w] = set()
        vivo_v[w] = False
        restantes -= 1
        versao[u] += 1
        for v in vizinhos_de(u):
            empurrar(min(u, v), max(u, v))
    # reindexa
    usados = np.flatnonzero(vivo_v)
    mapa = -np.ones(nV, np.int64)
    mapa[usados] = np.arange(len(usados))
    return V[usados], mapa[I[vivo_f]]
