"""Leva os pontos da malha do 50% (retopologia) para os outros níveis, mantendo cada ponto no mesmo lugar do corpo.

Cada ponto anda aos poucos (o nível muda de 0.05 em 0.05) e a cada passo volta para a pele do campo
(passos de Newton no gradiente). Assim o mesmo ponto do peito continua no peito em 0%, 50% e 100%.
Uso: python3 -I tools/tronco/niveis.py b50_retopo.npz saida.npz
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import tronco as T  # noqa: E402

H = 0.004


FACES = []
GRUPO = {}   # índices dos pontos de cada parte ("braco", "corpo", None = junto)
T.FIBRA = 0.0   # as fibras ficam no mapa de normais; na malha só atrapalham a projeção


def f(P, nivel):
    if not GRUPO:
        return T.campo(P[None], nivel)[0]
    v = np.empty(len(P))
    for parte, ids in GRUPO.items():
        T.PARTE[0] = parte
        v[ids] = T.campo(P[ids][None], nivel)[0]
    T.PARTE[0] = None
    return v


def vizinhos(F, n):
    a, b = [], []
    for face in F:
        k = len(face)
        for i in range(k):
            a.append(face[i])
            b.append(face[(i + 1) % k])
    a, b = np.array(a + b), np.array(b + a)
    return a, b, np.bincount(a, minlength=n)


def alisar(D, viz, vezes):
    a, b, grau = viz
    for _ in range(vezes):
        soma = np.zeros_like(D)
        np.add.at(soma, a, D[b])
        D = 0.5 * D + 0.5 * soma / np.maximum(grau, 1)[:, None]
    return D


def grad(P, nivel):
    g = np.zeros_like(P)
    for k in range(3):
        d = np.zeros(3)
        d[k] = H
        g[:, k] = (f(P + d, nivel) - f(P - d, nivel)) / (2 * H)
    return g


def projetar(P, nivel, vezes=4, maximo=0.03):
    for _ in range(vezes):
        v = f(P, nivel)
        g = grad(P, nivel)
        passo = -(v / np.maximum((g * g).sum(1), 1e-6))[:, None] * g
        n = np.linalg.norm(passo, axis=1, keepdims=True)
        P = P + passo * np.minimum(1, maximo / np.maximum(n, 1e-9))
    return P


def esqueleto_braco(P, t0, t1):
    """No 100% o braço abre (e o ombro sai): move os pontos do braço junto antes de projetar."""
    x, y = P[:, 0], P[:, 1]
    ax = np.abs(x)
    braco = 1 / (1 + np.exp(-(ax - 1.05) / 0.04)) * T.abaixo(y, 1.6, 0.1)
    if "corpo" in GRUPO:
        braco[GRUPO["corpo"]] = 0   # só o braço (a coxa grande não abre junto)
    dt = t1 - t0
    # ombro: -0.1 t; cotovelo: -0.18 t; punho e mão: -0.216 t (em x, para fora)
    u = np.clip((1.42 - y) / (1.42 + 0.88), 0, 1)
    dx = np.where(y > 0.22, 0.1 + (0.18 - 0.1) * np.clip((1.42 - y) / 1.2, 0, 1),
                  0.18 + 0.036 * np.clip((0.22 - y) / 1.1, 0, 1)) * dt
    del u
    Q = P.copy()
    Q[:, 0] += -np.sign(x) * dx * braco
    return Q


def normais(P, F):
    N = np.zeros_like(P)
    for face in F:
        k = len(face)
        for i in range(1, k - 1):
            a, b, c = P[face[0]], P[face[i]], P[face[i + 1]]
            n = np.cross(b - a, c - a)
            for v in (face[0], face[i], face[i + 1]):
                N[v] += n
    return N


def no_raio(P, N, nivel, maximo=0.08):
    """Acha a pele andando só na direção da normal (o ponto não escorrega para os lados)."""
    s = np.zeros(len(P))
    for _ in range(6):
        Q = P + s[:, None] * N
        v = f(Q, nivel)
        dv = (f(Q + H * N, nivel) - f(Q - H * N, nivel)) / (2 * H)
        ds = -v / np.where(np.abs(dv) > 0.2, dv, np.sign(dv + 1e-12) * 0.2)
        s = np.clip(s + np.clip(ds, -0.03, 0.03), -maximo, maximo)
    return P + s[:, None] * N


def relaxar(P, nivel, viz, vezes=2, forca=0.5):
    """Espalha os pontos por igual na pele (sem sair dela): média dos vizinhos só na direção da pele."""
    a, b, grau = viz
    for _ in range(vezes):
        media = np.zeros_like(P)
        np.add.at(media, a, P[b])
        media /= np.maximum(grau, 1)[:, None]
        g = grad(P, nivel)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        m = media - P
        m -= (m * g).sum(1, keepdims=True) * g
        P = projetar(P + forca * m, nivel, 2)
    return P


def caminho(P, nivel, alvo, viz, passo=0.025):
    s = 1 if alvo > nivel else -1
    while abs(alvo - nivel) > 1e-9:
        novo = nivel + s * min(passo, abs(alvo - nivel))
        if nivel >= 0.5 and novo >= 0.5:
            P = esqueleto_braco(P, (nivel - 0.5) / 0.5, (novo - 0.5) / 0.5)
        Pn = projetar(P, novo)
        P = projetar(P + alisar(Pn - P, viz, 4), novo, 2)   # anda junto com os vizinhos (malha não embola)
        P = relaxar(P, novo, viz)
        nivel = novo
    return projetar(P, alvo, 3, 0.005)


def main():
    d = np.load(sys.argv[1], allow_pickle=True)
    base = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0   # nível em que a malha foi feita
    V = d["V"].astype(float)
    viz = vizinhos(d["F"], len(V))
    FACES.extend(d["F"])
    # embaixo da axila, braço e corpo são projetados cada um no seu campo (a mão não pula para a coxa)
    T.PARTE[0] = "braco"
    fb = T.campo(V[None], base)[0]
    T.PARTE[0] = "corpo"
    fc = T.campo(V[None], base)[0]
    T.PARTE[0] = None
    baixo = V[:, 1] < 1.1
    braco = baixo & (np.abs(fb) < np.abs(fc))
    GRUPO.update({"braco": np.where(braco)[0], "corpo": np.where(baixo & ~braco)[0], None: np.where(~baixo)[0]})
    print({k: len(v) for k, v in GRUPO.items()})
    Pb = projetar(V, base, 6, 0.01)
    niveis = {base: Pb}
    for alvo in (0.0, 0.5, 1.0):
        if alvo in niveis:
            continue
        perto = min(niveis, key=lambda k: abs(k - alvo))
        niveis[alvo] = caminho(niveis[perto], perto, alvo, viz)
        print(f"erro {alvo:.0%}:", np.abs(f(niveis[alvo], alvo)).max())
    np.savez(sys.argv[2], P0=niveis[0.0], P50=niveis[0.5], P100=niveis[1.0], F=d["F"], L=d["L"], UV=d["UV"])


if __name__ == "__main__":
    main()
