"""Relíquias do Templo do Olimpo, já em studs (pé no y = 0, frente em -Z). Material pelo fim do nome: Ouro, Escuro,
Madeira, Barro."""
import numpy as np

import estatuas as e
from figura import Campo, V3, base_de_eixo, bolinhas, caixa, capsula, elipsoide, rodar, torneado, uniao, unit

menor, maior = np.minimum, np.maximum


def no_chao(V):
    return V - V3(0, V[:, 1].min(), 0)


def raio():
    c = Campo((-1.2, -4.3, -1.2), (1.2, 4.3, 1.2), 0.055)
    V, T = c.malha(e.raio(c, V3(0, 0, 0), (0, 1, 0)), 5000)
    return {"RaioOuro": (no_chao(V) * 0.62, T)}


def tridente():
    c = Campo((-1.7, -0.1, -0.5), (1.7, 9.6, 0.5), 0.06)
    P = c.P
    g = capsula(P, (0, 0.2, 0), (0, 6.6, 0), 0.13)
    for y in (0.3, 4.6, 6.3):
        g = menor(g, elipsoide(P, (0, y, 0), (0.24, 0.16, 0.24)))
    for s in (-1, 1):
        pts = [V3(0, 6.4, 0), V3(s * 0.8, 6.55, 0), V3(s * 1.15, 7.1, 0), V3(s * 1.1, 8.3, 0)]
        for a, b in zip(pts, pts[1:]):
            g = uniao(g, capsula(P, a, b, 0.14), 0.03)
    g = uniao(g, capsula(P, (0, 6.4, 0), (0, 8.7, 0), 0.14), 0.03)
    for x, y in ((-1.1, 8.3), (0, 8.7), (1.1, 8.3)):
        q = P - V3(x, y, 0)
        g = menor(g, maior(np.abs(q[:, 0]) + np.abs(q[:, 2]) * 2.2 - 0.36 * np.clip(0.8 - q[:, 1], 0, 1.1), -0.3 - q[:, 1]) * 0.5)
    return {"TridenteOuro": c.malha(g, 3500)}


def lira():
    c = Campo((-1.7, -0.1, -0.7), (1.7, 3.9, 0.7), 0.035)
    P, y = c.P, c.y
    a = np.c_[np.abs(P[:, 0]), P[:, 1], P[:, 2]]
    caixa_ = elipsoide(P, (0, 0.95, 0), (1.0, 0.85, 0.42))
    q = np.hypot(P[:, 0], y - 0.95)
    caixa_ = caixa_ - 0.035 * np.cos(q * 14) * (P[:, 2] > 0)
    g = menor(caixa_, maior(np.hypot(P[:, 0] / 0.62, (y - 0.75) / 0.12) - 1, P[:, 2] + 0.2) * 0.3 + 0.2)
    pts = [V3(0.7, 1.3, 0), V3(1.25, 1.9, 0), V3(1.35, 2.5, 0), V3(1.0, 3.0, 0), V3(0.98, 3.4, 0), V3(1.25, 3.65, 0)]
    for p, r, i in zip(pts, pts[1:], range(9)):
        g = uniao(g, capsula(a, p, r, 0.2 - 0.02 * i, 0.18 - 0.02 * i), 0.04)
    g = menor(g, capsula(P, (-1.3, 3.05, 0), (1.3, 3.05, 0), 0.1))
    g = menor(g, elipsoide(a, (1.35, 3.05, 0), (0.12, 0.18, 0.18)))
    g = uniao(g, maior(np.abs(y - 0.12) - 0.1, np.hypot(P[:, 0] / 0.7, P[:, 2] / 0.45) * 0.45 - 0.45), 0.05)
    for k in range(5):
        x = (k - 2) * 0.2
        g = menor(g, capsula(P, (x * 0.8, 0.7, -0.42), (x, 3.05, -0.06), 0.036))
    return {"LiraOuro": c.malha(g, 6000)}


def anfora():
    c = Campo((-1.5, -0.1, -1.3), (1.5, 3.7, 1.3), 0.035)
    perfil = [(0.5, 0), (0.52, 0.12), (0.3, 0.3), (0.42, 0.5), (0.85, 1.0), (1.1, 1.6), (1.08, 2.05), (0.8, 2.45), (0.42, 2.7),
              (0.34, 3.0), (0.36, 3.25), (0.55, 3.4), (0.56, 3.5), (0.4, 3.52)]
    corpo = torneado(c.P, perfil)
    a = np.c_[np.abs(c.x), c.y, c.z]
    b = corpo
    pts = [V3(0.38, 3.2, 0), V3(0.85, 3.25, 0), V3(1.08, 2.85, 0), V3(1.0, 2.2, 0)]
    for p, q in zip(pts, pts[1:]):
        b = uniao(b, capsula(a, p, q, 0.1), 0.03)
    # pintura: faixas, gregas e raios da base numa casca por cima do barro
    ang = np.arctan2(c.x, c.z)
    y = c.y
    faixas = np.minimum.reduce([np.abs(y - 1.2) - 0.05, np.abs(y - 2.15) - 0.05, np.abs(y - 2.9) - 0.1, np.abs(y - 3.45) - 0.12, np.abs(y - 0.08) - 0.12])
    grega = maior(np.abs(y - 2.3) - 0.07, 0.35 - np.abs(np.sin(ang * 9))) * 0.5
    raios = maior(np.abs(np.sin(ang * 6)) - (1.05 - y) * 1.1, maior(0.45 - y, y - 1.0)) * 0.3
    losango = np.abs(np.abs(np.sin(ang * 4)) * 0.9 + np.abs(y - 1.68) * 2.6 - 0.62) * 0.3 - 0.03
    e_ = maior(corpo - 0.035, np.minimum.reduce([faixas, grega, raios, losango]))
    return {"AnforaBarro": c.malha(b, 4000), "AnforaEscuro": c.malha(maior(e_, -corpo - 0.04), 6000)}


def bau():
    c = Campo((-2.1, -0.1, -1.6), (2.1, 3.9, 2.0), 0.045)
    P, x, y, z = c.P, c.x, c.y, c.z
    fora = caixa(P, (0, 0.95, 0), (1.8, 0.85, 1.15), canto=0.05)
    oco = caixa(P, (0, 1.4, 0), (1.62, 0.9, 0.97))
    tabuas = 0.03 * (np.abs(np.mod(y, 0.55) - 0.275) > 0.25)
    m = maior(fora + tabuas, -oco)
    # tampa em meia-cana, aberta para trás
    R = rodar((1, 0, 0), 68)
    q = (P - V3(0, 1.85, 1.1)) @ R.T.T + V3(0, 0, 0)
    q = (P - V3(0, 1.85, 1.1)) @ R
    r = np.hypot(q[:, 1], q[:, 2] + 1.15)
    tampa = maior(maior(r - 1.15, -q[:, 1]), np.abs(q[:, 0]) - 1.8)
    dentro = maior(r - 0.98, np.abs(q[:, 0]) - 1.62)
    m = menor(m, maior(tampa + 0.02 * (np.abs(np.mod(np.arctan2(q[:, 1], q[:, 2] + 1.15), 0.5) - 0.25) > 0.23), -dentro))
    # ferragens de ouro, a fechadura e o tesouro
    tiras = np.minimum.reduce([np.abs(np.abs(x) - 1.72) - 0.13, np.abs(np.abs(x) - 0.7) - 0.1, np.abs(y - 0.2) - 0.13, np.abs(y - 1.72) - 0.1])
    g = maior(maior(fora - 0.05, -oco - 0.02), tiras)
    tq = menor(np.abs(np.abs(q[:, 0]) - 1.72) - 0.13, np.abs(np.abs(q[:, 0]) - 0.7) - 0.1)
    g = menor(g, maior(maior(maior(r - 1.2, -q[:, 1] - 0.01), np.abs(q[:, 0]) - 1.86), maior(tq, 1.0 - r)))
    g = menor(g, caixa(P, (0, 1.45, -1.2), (0.3, 0.36, 0.1), canto=0.05))
    g = menor(g, menor(np.hypot(np.hypot(x - 1.98, z) * 0 + np.hypot(y - 1.0, z) - 0.3, x - 1.9), np.hypot(np.hypot(y - 1.0, z) - 0.3, x + 1.9)) - 0.06)
    monte = elipsoide(P, (0, 1.35, 0), (1.55, 0.85, 0.92))
    rng = np.random.default_rng(4)
    moedas = np.full(len(P), 9.0)
    for _ in range(95):
        a, b = rng.uniform(-1.4, 1.4), rng.uniform(-0.82, 0.82)
        h = 1 - (a / 1.62) ** 2 - (b / 1.0) ** 2
        if h < 0.05:
            continue
        n = unit((a * 0.5 + rng.normal(0, 0.5), 1.0, b * 0.5 + rng.normal(0, 0.5)))
        p = (P - V3(a, 1.35 + 0.85 * np.sqrt(h) + 0.02, b))
        h2 = p @ n
        moedas = menor(moedas, maior(np.abs(h2) - 0.05, np.sqrt(np.maximum((p * p).sum(1) - h2 ** 2, 0)) - 0.23))
    return {"BauMadeira": c.malha(m, 3500), "BauOuro": c.malha(np.minimum.reduce([g, monte, moedas]), 9000)}


def cornucopia():
    c = Campo((-2.3, -0.1, -1.6), (2.6, 3.0, 1.4), 0.04)
    pts = np.array([[1.0, 0.95, 0], [0.2, 0.85, 0], [-0.6, 0.75, 0.05], [-1.25, 0.95, 0.1], [-1.6, 1.5, 0.1], [-1.45, 2.1, 0.1], [-1.05, 2.3, 0.1]])
    rs = [0.92, 0.78, 0.6, 0.44, 0.3, 0.18, 0.08]
    g = np.full(len(c.P), 9.0)
    for i in range(6):
        g = uniao(g, capsula(c.P, pts[i], pts[i + 1], rs[i], rs[i + 1]), 0.06)
    g = g - 0.04 * np.cos(np.hypot(c.x + 0.2, c.y - 3) * 11 + np.arctan2(c.z, c.y - 0.9))
    R = base_de_eixo((1, 0.1, 0))
    q = (c.P - V3(1.35, 1.0, 0)) @ R
    g = menor(g, np.hypot(np.hypot(q[:, 0], q[:, 2]) - 0.9, q[:, 1]) - 0.15)
    rng = np.random.default_rng(9)
    C = np.array([[1.5 + rng.uniform(0, 0.75), 0, 0] for _ in range(16)])
    C[:, 1], C[:, 2] = 0.3 + rng.uniform(0, 1.15, 16) * (1 - (C[:, 0] - 1.5)) + 0.1, rng.uniform(-0.75, 0.75, 16)
    g = menor(g, bolinhas(c.P, C, rng.uniform(0.22, 0.38, 16)))
    uvas = np.array([[2.0 + 0.22 * i + (j % 2) * 0.08, 0.22 + 0.2 * (j // 3) * (1 - i / 4), -0.7 + 0.2 * (j % 3)] for i in range(3) for j in range(6)])
    g = menor(g, bolinhas(c.P, uvas, 0.16))
    return {"CornucopiaOuro": c.malha(maior(g, 0.02 - c.y), 7000)}


def coruja():
    c = Campo((-1.5, -0.1, -1.4), (1.5, 3.7, 1.5), 0.04)
    P = c.P
    a = np.c_[np.abs(c.x), c.y, c.z]
    f = uniao(elipsoide(P, (0, 1.55, 0.1), (0.92, 1.25, 0.85)), elipsoide(P, (0, 2.75, -0.05), (0.88, 0.72, 0.76)), 0.12)
    penas = 0.05 * np.maximum(np.cos(c.x * 11) * np.cos(c.y * 8), 0) * (c.y < 2.2)
    f = f - penas
    asa = elipsoide(a, (0.88, 1.55, 0.25), (0.26, 1.1, 0.7), rodar((1, 0, 0), 14)) - 0.05 * np.cos(c.y * 9 + c.z * 5)
    f = uniao(f, asa, 0.04)
    f = uniao(f, capsula(P, (0, 0.95, 0.75), (0, 0.25, 1.15), 0.34, 0.22), 0.06)  # rabo
    f = uniao(f, capsula(a, (0.55, 3.2, -0.15), (0.78, 3.55, -0.1), 0.2, 0.05), 0.08)  # tufos
    q = a - V3(0.38, 2.8, -0.72)
    disco = maior(np.hypot(q[:, 0], q[:, 1]) - 0.4, np.abs(q[:, 2]) - 0.14)
    f = uniao(f, disco - 0.02 * np.cos(np.arctan2(q[:, 1], q[:, 0]) * 14), 0.03)
    f = menor(f, np.linalg.norm(q - V3(0, 0, -0.08), axis=1) - 0.22)
    f = uniao(f, capsula(P, (0, 2.72, -0.8), (0, 2.42, -0.98), 0.13, 0.03), 0.02)  # bico
    for k in (-0.17, 0, 0.17):  # garras
        f = uniao(f, capsula(a, (0.42 + k, 0.32, -0.45), (0.42 + k * 1.3, 0.24, -0.85), 0.11, 0.07), 0.02)
    f = uniao(f, capsula(P, (-1.2, 0.17, -0.5), (1.2, 0.17, -0.5), 0.17), 0.02)
    f = uniao(f, maior(np.hypot(c.x, c.z) - 1.0, np.abs(c.y - 0.1) - 0.1), 0.05)
    return {"CorujaOuro": c.malha(f, 7000)}


def macas():
    """o ramo do jardim das Hespérides: três maçãs de ouro numa taça."""
    c = Campo((-1.5, -0.1, -1.5), (1.5, 2.7, 1.5), 0.04)
    taca = torneado(c.P, [(0.7, 0), (0.7, 0.1), (0.22, 0.25), (0.18, 0.7), (0.4, 0.9), (1.1, 1.15), (1.35, 1.45), (1.25, 1.47), (1.0, 1.28), (0.05, 1.12)])
    f = taca
    for k in range(3):
        an = k * 2 * np.pi / 3 + 0.4
        p = c.P - V3(0.56 * np.sin(an), 1.72, 0.56 * np.cos(an))
        r = np.hypot(p[:, 0], p[:, 2])
        f = menor(f, np.sqrt((r - 0.18) ** 2 + (p[:, 1] * 0.95) ** 2) - 0.34)
        f = menor(f, capsula(p, (0, 0.18, 0), (0.06, 0.55, 0), 0.045))
        f = menor(f, elipsoide(p, (0.26, 0.5, 0), (0.24, 0.05, 0.12), rodar((0, 0, 1), 20)))
    return {"MacasOuro": c.malha(f, 5000)}


RELIQUIAS = dict(raio=raio, tridente=tridente, lira=lira, anfora=anfora, bau=bau, cornucopia=cornucopia, coruja=coruja, macas=macas)

if __name__ == "__main__":
    import sys
    pasta = sys.argv[1]
    for n in sys.argv[2:] or RELIQUIAS:
        r = RELIQUIAS[n]()
        np.savez(f"{pasta}/{n}.npz", **{f"{k}|{a}": x for k, (V, T) in r.items() for a, x in (("V", V), ("T", T))})
        print(n, {k: (len(T), V.min(0).round(1).tolist(), V.max(0).round(1).tolist()) for k, (V, T) in r.items()}, flush=True)
