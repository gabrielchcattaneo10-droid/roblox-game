"""Ferramentas de escultura por campo de distância (SDF) e malha por "surface nets".

Tudo em numpy: o volume é um campo f(x, y, z) (negativo dentro, positivo fora); a pele é f = 0.
"""
import numpy as np


def elipsoide(P, c, r):
    """Distância aproximada até um elipsoide (centro c, raios r)."""
    q = (P - np.asarray(c, float)) / np.asarray(r, float)
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q / np.asarray(r, float), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def capsula(P, a, b, r):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(P - (a + t[..., None] * ab), axis=-1) - r


def uniao_suave(a, b, k):
    """União lisa (smooth min polinomial): funde dois volumes sem emenda."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def corte_suave(a, b, k):
    """Tira b de a com borda lisa."""
    return -uniao_suave(-a, b, k)


def surface_nets(F, origem, passo):
    """Malha de quadrados da superfície F = 0 (um ponto por célula cortada)."""
    nx, ny, nz = F.shape
    dentro = F < 0
    # pontos de cruzamento em cada aresta, acumulados nas células vizinhas
    soma = np.zeros((nx - 1, ny - 1, nz - 1, 3))
    cont = np.zeros((nx - 1, ny - 1, nz - 1))
    eixos = np.eye(3, dtype=int)
    for e in range(3):
        sl0 = [slice(None)] * 3
        sl1 = [slice(None)] * 3
        sl0[e] = slice(0, -1)
        sl1[e] = slice(1, None)
        f0, f1 = F[tuple(sl0)], F[tuple(sl1)]
        corta = (f0 < 0) != (f1 < 0)
        idx = np.argwhere(corta)
        t = f0[corta] / (f0[corta] - f1[corta])
        pos = idx.astype(float)
        pos[:, e] += t
        # a aresta (i,j,k) no eixo e toca as células com os outros dois índices i-1..i
        outros = [o for o in range(3) if o != e]
        for d0 in (0, -1):
            for d1 in (0, -1):
                c = idx.copy()
                c[:, outros[0]] += d0
                c[:, outros[1]] += d1
                ok = np.all((c >= 0) & (c < np.array([nx - 1, ny - 1, nz - 1])), axis=1)
                np.add.at(soma, tuple(c[ok].T), pos[ok])
                np.add.at(cont, tuple(c[ok].T), 1)
    ativa = cont > 0
    num = -np.ones(cont.shape, np.int64)
    num[ativa] = np.arange(ativa.sum())
    V = soma[ativa] / cont[ativa][:, None] * passo + np.asarray(origem, float)
    Q = []
    for e in range(3):
        sl0 = [slice(None)] * 3
        sl1 = [slice(None)] * 3
        sl0[e] = slice(0, -1)
        sl1[e] = slice(1, None)
        d0, d1 = dentro[tuple(sl0)], dentro[tuple(sl1)]
        corta = d0 != d1
        idx = np.argwhere(corta)
        o1, o2 = [o for o in range(3) if o != e]
        ok = (idx[:, o1] > 0) & (idx[:, o2] > 0) & (idx[:, o1] < [nx, ny, nz][o1] - 1) & (idx[:, o2] < [nx, ny, nz][o2] - 1)
        ok &= idx[:, e] < [nx, ny, nz][e] - 1
        idx = idx[ok]
        sinal = d0[corta][ok]
        cs = []
        for a, b in ((0, 0), (-1, 0), (-1, -1), (0, -1)):
            c = idx.copy()
            c[:, o1] += a
            c[:, o2] += b
            cs.append(num[tuple(c.T)])
        q = np.stack(cs, 1)
        q = np.where(sinal[:, None], q, q[:, ::-1])
        if e == 1:
            q = q[:, ::-1]
        Q.append(q)
    Q = np.concatenate(Q)
    Q = Q[np.all(Q >= 0, axis=1)]
    return V, Q
