"""Peças de metal, couro e pano feitas como CASCAS: uma superfície (volta do braço, da cabeça, da cintura...) com um
relevo desenhado em 2D por cima. O mesmo desenho dá a malha, a cor, o relevo fino (normal map), a aspereza e o metal, sem
precisar assar no Blender. É o que permite cinco versões da mesma peça só mudando o desenho (evolucao.py).

Convenção (espaço da parte do corpo, studs): x = direita do corpo, y = cima, -z = frente. No desenho, X cresce para a
direita de quem OLHA a peça de fora e Y para cima.
"""
import math
import os
import sys

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, "..", "icones"))
import sdf  # noqa: E402,F401


def cor(r, g, b):
    return np.array([r, g, b], np.float32) / 255


# material: cor, aspereza, metal, mancha (variação de tom), quina (desgaste claro), sulco (sujeira)
MAT = {
    "bronze": (cor(164, 112, 66), 0.52, 0.6, 0.20, 0.45, 0.55),
    "bronze_polido": (cor(206, 142, 78), 0.34, 0.65, 0.10, 0.45, 0.6),
    "aco": (cor(142, 152, 170), 0.34, 0.65, 0.12, 0.5, 0.6),
    "aco_escuro": (cor(70, 78, 98), 0.36, 0.6, 0.14, 0.8, 0.5),
    "ouro": (cor(255, 206, 96), 0.24, 0.6, 0.05, 0.25, 0.6),
    "ouro_claro": (cor(255, 228, 150), 0.18, 0.55, 0.03, 0.15, 0.5),
    "marfim": (cor(240, 232, 214), 0.42, 0.0, 0.05, 0.1, 0.35),
    "couro": (cor(140, 94, 58), 0.68, 0.0, 0.22, 0.4, 0.5),
    "couro_escuro": (cor(84, 54, 38), 0.62, 0.0, 0.2, 0.5, 0.4),
    "esmalte_azul": (cor(34, 74, 140), 0.22, 0.15, 0.08, 0.2, 0.4),
    "esmalte_vinho": (cor(136, 28, 42), 0.22, 0.15, 0.08, 0.2, 0.4),
    "rubi": (cor(206, 24, 48), 0.08, 0.1, 0.02, 0.0, 0.0),
    "safira": (cor(40, 104, 226), 0.08, 0.1, 0.02, 0.0, 0.0),
    "brasa": (cor(255, 150, 60), 0.4, 0.0, 0.10, 0.0, 0.0),
    "luz": (cor(255, 240, 190), 0.3, 0.0, 0.0, 0.0, 0.0),
    "luz_azul": (cor(170, 225, 255), 0.3, 0.0, 0.0, 0.0, 0.0),
    "la": (cor(70, 92, 140), 0.92, 0.0, 0.10, 0.15, 0.35),
    "la_fina": (cor(48, 78, 148), 0.80, 0.0, 0.07, 0.15, 0.35),
    "linha_ouro": (cor(240, 196, 100), 0.5, 0.25, 0.10, 0.2, 0.4),
    "linha_clara": (cor(226, 220, 204), 0.8, 0.0, 0.08, 0.2, 0.3),
}
AMOSTRAS = ["bronze", "bronze_polido", "aco", "aco_escuro", "ouro", "ouro_claro", "marfim", "couro", "couro_escuro", "rubi", "safira", "brasa", "luz", "luz_azul", "esmalte_azul", "esmalte_vinho"]
FAIXA = 0.0625  # pedaço de baixo da textura com uma amostra de cada material (as peças soltas usam)


def ruido(X, Y, tam, semente=0, oitavas=4):
    g = np.random.default_rng(semente).uniform(-1, 1, (64, 64)).astype(np.float32)
    s, p, t = 0.0, 1.0, 0.0
    for k in range(oitavas):
        s = s + p * map_coordinates(g, [Y / tam * 2 ** k + 3.1 * k, X / tam * 2 ** k + 7.7 * k], order=1, mode="grid-wrap")
        t += p
        p *= 0.55
    return s / t


class Tela:
    """O desenho de uma peça: X, Y em studs (matrizes da textura), altura do relevo e material."""

    def __init__(self, X, Y, base, semente=1):
        self.X, self.Y = X, Y
        n = X.shape
        self.H = np.zeros(n, np.float32)
        self.semente = semente
        self.px = float(max(np.median(np.abs(np.diff(X, axis=1))), np.median(np.abs(np.diff(Y, axis=0)))))
        c, a, m, man, q, s = MAT[base]
        self.C = np.tile(c, n + (1,)).astype(np.float32)
        self.R, self.M = np.full(n, a, np.float32), np.full(n, m, np.float32)
        self.man, self.q, self.s = np.full(n, man, np.float32), np.full(n, q, np.float32), np.full(n, s, np.float32)

    def _d(self, f):
        return f(self.X, self.Y) if callable(f) else f

    def tinta(self, d, mat, alfa=1.0):
        a = np.clip(0.5 - self._d(d) / (1.5 * self.px), 0, 1) * alfa
        c, r, m, man, q, s = MAT[mat]
        self.C = self.C * (1 - a[..., None]) + c * a[..., None]
        for campo, v in (("R", r), ("M", m), ("man", man), ("q", q), ("s", s)):
            setattr(self, campo, getattr(self, campo) * (1 - a) + v * a)
        return self

    def alto(self, d, altura, mat=None, bisel=0.02, redondo=False):
        """levanta (ou afunda, com altura negativa) a forma d; bisel = largura da rampa da borda"""
        d = self._d(d)
        t = np.clip(-d / bisel, 0, 1)
        self.H = self.H + altura * (np.sqrt(1 - (1 - t) ** 2) if redondo else t * t * (3 - 2 * t))
        if mat:
            self.tinta(d, mat)
        return self

    def gema(self, x, y, a, b, mat="rubi", aro="ouro", alto=0.05):
        d = sdf.elipse(x, y, a, b)(self.X, self.Y)
        self.alto(d - 0.022, 0.030, aro, 0.012)
        self.tinta(d, mat)
        q = np.clip(1 - ((self.X - x) / a) ** 2 - ((self.Y - y) / b) ** 2, 0, 1)
        self.H = self.H + alto * np.sqrt(q) * (d < 0)
        return self

    def contas(self, xs, ys, r, altura, mat):
        for x, y in zip(xs, ys):
            c = (np.abs(self.X - x) < r * 1.6) & (np.abs(self.Y - y) < r * 1.6)
            if not c.any():
                continue
            i, j = np.where(c)
            s = np.s_[i.min():i.max() + 1, j.min():j.max() + 1]
            d = np.hypot(self.X[s] - x, self.Y[s] - y) - r
            self.H[s] += altura * np.sqrt(np.clip(1 - (np.clip(d + r, 0, None) / r) ** 2, 0, 1))
            a = np.clip(0.5 - d / (1.5 * self.px), 0, 1)
            m = MAT[mat]
            self.C[s] = self.C[s] * (1 - a[..., None]) + m[0] * a[..., None]
            for campo, v in (("R", m[1]), ("M", m[2]), ("man", m[3]), ("q", m[4]), ("s", m[5])):
                getattr(self, campo)[s] = getattr(self, campo)[s] * (1 - a) + v * a
        return self

    def acabar(self, sx, sy):
        """cor final, normal (0 a 1) e aspereza. sx, sy: studs por pixel (matrizes ou números)"""
        H, px = self.H, self.px
        fino = H - gaussian_filter(H, 3)
        largo = H - gaussian_filter(H, max(4.0, 0.035 / px))
        c = np.clip(fino / 0.0022, -1, 1) * 0.5 + np.clip(largo / 0.012, -1, 1) * 0.5
        n = ruido(self.X, self.Y, 0.35, self.semente) * self.man + ruido(self.X, self.Y, 0.035, self.semente + 5, 2) * self.man * 0.45
        tom = 1 + self.q * np.clip(c, 0, 1) - self.s * np.clip(-c, 0, 1) + n
        C = np.clip(self.C * tom[..., None], 0, 1)
        R = np.clip(self.R + self.s * 0.25 * np.clip(-c, 0, 1) - self.q * 0.18 * np.clip(c, 0, 1) + ruido(self.X, self.Y, 0.12, self.semente + 2) * self.man * 0.5, 0.06, 1)
        micro = ruido(self.X, self.Y, 0.03, self.semente + 9, 2) * 0.0009 * np.clip(self.man * 5, 0, 1)
        return C, R, self.M, micro


def amostras(C, N, R, M):
    """a faixa de baixo da textura: uma casa por material das peças soltas"""
    h, w = R.shape
    k = int(round(h * FAIXA))
    yy, xx = np.mgrid[0:k, 0:w]
    cel = np.minimum(xx * len(AMOSTRAS) // w, len(AMOSTRAS) - 1)
    r = ruido(xx / w * 8, yy / w * 8, 0.4, 3)
    for i, nome in enumerate(AMOSTRAS):
        m = cel == i
        c, a, me, man, _q, _s = MAT[nome]
        C[h - k:][m] = np.clip(c * (1 + r[m] * man * 0.8)[:, None], 0, 1)
        R[h - k:][m], M[h - k:][m] = np.clip(a + r[m] * man * 0.4, 0.05, 1), me
    N[h - k:] = [0.5, 0.5, 1.0]


class Peca:
    """malha + texturas. Junta a casca com as peças soltas (folhas, pontas, gemas em volume)."""

    def __init__(self, res=512):
        self.V, self.N, self.UV, self.T = [], [], [], []
        self.base, self.res = 0, res
        self.tex = None
        self.luz = []  # (V, T) das gemas acesas: viram uma malha separada

    def _junta(self, V, N, UV, T):
        self.V.append(V); self.N.append(N); self.UV.append(UV); self.T.append(np.asarray(T) + self.base)
        self.base += len(V)

    def casca(self, P, desenho, grade=(96, 28), fechada=False, avesso=None, borda=0.035, faixa=(0.0, 1.0), pontas=True):
        """P(u, v) -> pontos (u de 0 a 1 para a direita de quem olha, v de baixo para cima).
        desenho(X, Y, u, v) -> Tela. faixa: pedaço vertical da textura (várias cascas podem dividir a mesma)."""
        w = self.res
        h = int(round(self.res * (1 - FAIXA)))
        y0, y1 = int(round(h * faixa[0])), int(round(h * faixa[1]))
        alt = y1 - y0
        u, v = np.meshgrid((np.arange(w) + 0.5) / w, 1 - (np.arange(alt) + 0.5) / alt)
        Q = P(u, v)
        du, dv = np.gradient(Q, axis=1), np.gradient(Q, axis=0)
        sx, sy = np.linalg.norm(du, axis=-1), np.linalg.norm(dv, axis=-1)
        X = np.cumsum(sx, axis=1); X -= X[:, w // 2:w // 2 + 1]
        X = np.broadcast_to(X, u.shape)
        Y = np.cumsum(sy[::-1], axis=0)[::-1]
        Y = Y - Y[alt // 2:alt // 2 + 1]
        t = desenho(X, Y, u, v)
        nu, nv = grade
        Hs = gaussian_filter(t.H, (alt / nv * 0.45, w / nu * 0.45), mode=("nearest", "wrap" if fechada else "nearest"))
        C, R, M, micro = t.acabar(sx, sy)
        fino = t.H - Hs + micro
        gx = (np.roll(fino, -1, 1) - np.roll(fino, 1, 1)) / (2 * np.maximum(sx, 1e-5))
        gy = -np.gradient(fino, axis=0) / np.maximum(sy, 1e-5)
        N = np.stack([-gx, -gy, np.ones_like(gx)], -1)
        N /= np.linalg.norm(N, axis=-1, keepdims=True)
        if self.tex is None:
            self.tex = [np.zeros((w, w, 3), np.float32), np.full((w, w, 3), 0.5, np.float32), np.ones((w, w), np.float32), np.zeros((w, w), np.float32)]
        for dest, orig in zip(self.tex, (C, N * 0.5 + 0.5, R, M)):
            dest[y0:y1] = orig
        # malha
        gu, gv = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
        B = P(gu, gv)
        e = 1e-3
        tu, tv = P(np.clip(gu + e, 0, 1), gv) - P(np.clip(gu - e, 0, 1), gv), P(gu, np.clip(gv + e, 0, 1)) - P(gu, np.clip(gv - e, 0, 1))
        nn = np.cross(tu, tv); nn /= np.maximum(np.linalg.norm(nn, axis=-1, keepdims=True), 1e-9)
        amostra = map_coordinates(Hs, [np.clip((1 - gv) * alt - 0.5, 0, alt - 1), np.clip(gu * w - 0.5, 0, w - 1)], order=1)
        if fechada:
            amostra[:, -1] = amostra[:, 0] = (amostra[:, 0] + amostra[:, -1]) / 2
        D = B + nn * amostra[..., None]
        du2, dv2 = np.gradient(D, axis=1), np.gradient(D, axis=0)
        if fechada:
            du2[:, 0] = du2[:, -1] = (D[:, 1] - D[:, -2]) / 2
        m = np.cross(du2, dv2); m /= np.maximum(np.linalg.norm(m, axis=-1, keepdims=True), 1e-9)
        yt = lambda vv: (y0 + (1 - vv) * alt * 0.998 + 0.001 * alt) / w  # noqa: E731
        UV = np.stack([np.clip(gu, 0.0015, 0.9985), yt(gv)], -1)
        idx = np.arange((nu + 1) * (nv + 1)).reshape(nv + 1, nu + 1)
        a, b, c, d = idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, 1:].ravel(), idx[1:, :-1].ravel()
        T = np.r_[np.c_[a, b, c], np.c_[a, c, d]]
        # (degenerados no polo de uma cúpula)
        p = D.reshape(-1, 3)
        T = T[np.linalg.norm(np.cross(p[T[:, 1]] - p[T[:, 0]], p[T[:, 2]] - p[T[:, 0]]), axis=1) > 1e-8]
        self._junta(p, m.reshape(-1, 3), UV.reshape(-1, 2), T)
        if avesso:  # pano: o lado de dentro
            q = (D - m * avesso).reshape(-1, 3)
            self._junta(q, -m.reshape(-1, 3), UV.reshape(-1, 2), T[:, ::-1])
        if borda:
            lados = []
            if pontas:
                lados += [idx[0], idx[-1][::-1]]
            if not fechada:
                lados += [idx[:, -1], idx[:, 0][::-1]]
            for L in lados:
                if np.linalg.norm(np.diff(p[L], axis=0), axis=1).sum() < 0.05:  # o polo de uma cúpula
                    continue
                topo, uv = p[L], UV.reshape(-1, 2)[L]
                fundo = topo - m.reshape(-1, 3)[L] * (borda + amostra.ravel()[L][:, None] * (0 if avesso else 1))
                self._tira(topo, fundo, uv)
        return t

    def _tira(self, a, b, uv):
        n = len(a)
        t = np.gradient(a, axis=0)
        m = np.cross(t, a - b); m = -m / np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-9)
        # (o lado certo: para fora da casca = do lado contrário do meio dela)
        V = np.r_[a, b]
        i = np.arange(n - 1)
        T = np.r_[np.c_[i, i + n, i + 1], np.c_[i + 1, i + n, i + n + 1]]
        g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]).sum(0)
        if g @ m.sum(0) < 0:
            m = -m
        self._junta(V, np.r_[m, m], np.r_[uv, uv], T)

    # ------------------------------------------------------------------ peças soltas: (origem, x, y, z) = moldura
    def _uv(self, mat, V2):
        i = AMOSTRAS.index(mat)
        c = np.clip(V2 * 0.35 / 1.0, -0.35, 0.35)
        return np.stack([(i + 0.5 + c[:, 0]) / len(AMOSTRAS), 1 - FAIXA * (0.5 + c[:, 1])], -1)

    def solido(self, V, T, mat, quadro=None):
        """faces planas (cada triângulo com a sua normal)"""
        V = np.asarray(V, float); T = np.asarray(T)
        V2 = V[:, :2] / max(np.abs(V[:, :2]).max(), 1e-6)
        W = V if quadro is None else quadro[0] + V @ np.array(quadro[1:])
        P = W[T].reshape(-1, 3)
        n = np.cross(P[1::3] - P[0::3], P[2::3] - P[0::3])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self._junta(P, np.repeat(n, 3, 0), self._uv(mat, V2[T].reshape(-1, 2)), np.arange(len(P)).reshape(-1, 3))

    def folha(self, quadro, compr, larg, alto, mat, curva=0.0, segs=6):
        """folha, pena ou pétala: nasce na origem e vai em +y, com a nervura no meio e a ponta fina"""
        t = np.linspace(0, 1, segs + 1)
        w = larg / 2 * np.sin(np.pi * np.clip(t, 0.0, 1) ** 0.75) ** 0.8
        w[0], w[-1] = larg * 0.08, 0.0
        z = curva * compr * t ** 2
        E, D, M, B = [np.stack([s * w, t * compr, z + a], -1) for s, a in ((-1, 0), (1, 0), (0, alto), (0, -alto * 0.7))]
        V = np.concatenate([E, D, M, B]); k = segs + 1
        T = []
        for i in range(segs):
            e, d, m, b = i, i + k, i + 2 * k, i + 3 * k
            T += [[e, m, e + 1], [e + 1, m, m + 1], [m, d, m + 1], [m + 1, d, d + 1], [d, b, d + 1], [d + 1, b, b + 1], [b, e, b + 1], [b + 1, e, e + 1]]
        self.solido(V, T, mat, quadro)

    def ponta(self, quadro, base, compr, mat, lados=4, achata=0.6):
        """espigão: pirâmide que nasce na origem e sobe em +y"""
        a = np.arange(lados) * 2 * np.pi / lados
        V = np.r_[np.c_[np.cos(a) * base, np.zeros(lados), np.sin(a) * base * achata], [[0, compr, 0]]]
        T = [[(i + 1) % lados, i, lados] for i in range(lados)]
        self.solido(V, T, mat, quadro)

    def disco(self, quadro, raio, alto, mat, n=24, furo=0.0):
        """botão com a borda chanfrada, de frente para +z"""
        a = np.arange(n) * 2 * np.pi / n
        aneis = [(raio, 0.0), (raio, alto * 0.6), (raio * 0.88, alto)]
        V = np.concatenate([np.c_[np.cos(a) * r, np.sin(a) * r, np.full(n, z)] for r, z in aneis] + [[[0, 0, alto]]])
        T = []
        for k in range(2):
            for i in range(n):
                j = (i + 1) % n
                T += [[k * n + i, k * n + j, (k + 1) * n + j], [k * n + i, (k + 1) * n + j, (k + 1) * n + i]]
        T += [[2 * n + i, 2 * n + (i + 1) % n, 3 * n] for i in range(n)]
        self.solido(V, T, mat, quadro)

    def gema(self, quadro, a, b, alto, mat, acesa=False, n=16):
        """cabochão lapidado (acesa: vai para a malha que brilha)"""
        t = np.arange(n) * 2 * np.pi / n
        aneis = [(1.0, 0.0), (0.92, 0.45), (0.60, 0.88)]
        V = np.concatenate([np.c_[np.cos(t) * a * r, np.sin(t) * b * r, np.full(n, alto * z)] for r, z in aneis] + [[[0, 0, alto]]])
        T = []
        for k in range(2):
            for i in range(n):
                j = (i + 1) % n
                T += [[k * n + i, k * n + j, (k + 1) * n + j], [k * n + i, (k + 1) * n + j, (k + 1) * n + i]]
        T += [[2 * n + i, 2 * n + (i + 1) % n, 3 * n] for i in range(n)]
        if acesa:
            self.luz.append((quadro[0] + V @ np.array(quadro[1:]), np.array(T)))
        else:
            self.solido(V, T, mat, quadro)

    def chapa(self, quadro, pts, esp, mat, acesa=False, chanfro=0.25):
        """polígono com espessura (raio, estrela, chama), de frente para +z. Côncavo pode (triangula por orelhas)"""
        pts = np.asarray(pts, float)
        if np.sum(pts[:, 0] * np.roll(pts[:, 1], -1) - np.roll(pts[:, 0], -1) * pts[:, 1]) < 0:
            pts = pts[::-1]
        n = len(pts); T2 = orelhas(pts)
        V = np.r_[np.c_[pts, np.zeros(n)], np.c_[pts, np.full(n, esp)]]
        i = np.arange(n); j = (i + 1) % n
        T = np.r_[T2 + n, T2[:, ::-1], np.c_[i, j, j + n], np.c_[i, j + n, i + n]]
        if acesa:
            self.luz.append((quadro[0] + V @ np.array(quadro[1:]), T))
        else:
            self.solido(V, T, mat, quadro)

    def pronta(self):
        C, N, R, M = self.tex
        amostras(C, N, R, M)
        V, Nn, UV, T = np.concatenate(self.V), np.concatenate(self.N), np.concatenate(self.UV), np.concatenate(self.T)
        return dict(V=V, N=Nn, UV=UV, T=T, C=C, Nm=N, R=R, M=M)

    def luzes(self):
        if not self.luz:
            return None
        V, T, b = [], [], 0
        for v, t in self.luz:
            p = v[t].reshape(-1, 3)
            V.append(p); T.append(np.arange(len(p)).reshape(-1, 3) + b); b += len(p)
        V, T = np.concatenate(V), np.concatenate(T)
        n = np.cross(V[1::3] - V[0::3], V[2::3] - V[0::3]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        return dict(V=V, N=np.repeat(n, 3, 0), T=T)


def orelhas(p):
    idx, T = list(range(len(p))), []

    def area(a, b, c):
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    while len(idx) > 3:
        for k in range(len(idx)):
            i, j, l = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]
            if area(p[i], p[j], p[l]) <= 1e-12:
                continue
            if any(area(p[i], p[j], p[q]) >= 0 and area(p[j], p[l], p[q]) >= 0 and area(p[l], p[i], p[q]) >= 0 for q in idx if q not in (i, j, l)):
                continue
            T.append([i, j, l]); idx.pop(k)
            break
        else:
            break
    T.append(idx[:3])
    return np.array(T)


def quadro_em(P, u, v, alto=0.0, giro=0.0, inclina=0.0):
    """moldura encostada na superfície P em (u, v): x = direita de quem olha, y = cima, z = para fora.
    giro: em volta de z (anti-horário); inclina: deita o y para fora"""
    e = 2e-3
    f = lambda a, b: P(np.array([[np.clip(a, 0, 1)]]), np.array([[np.clip(b, 0, 1)]]))[0, 0]  # noqa: E731
    o, tu, tv = f(u, v), f(u + e, v) - f(u - e, v), f(u, v + e) - f(u, v - e)
    z = np.cross(tu, tv); z /= np.linalg.norm(z)
    x = tu / np.linalg.norm(tu); y = np.cross(z, x)
    c, s = math.cos(giro), math.sin(giro)
    x, y = x * c + y * s, y * c - x * s
    c, s = math.cos(inclina), math.sin(inclina)
    y, z = y * c + z * s, z * c - y * s
    return (o + z * 0 + np.cross(tu, tv) / np.linalg.norm(np.cross(tu, tv)) * alto, x, y, z)


# ---------------------------------------------------------------------------------------------- escrever o .glb
def glb(caminho, malhas, pasta):
    """malhas: lista de (nome, dict(V, N, UV, T) ou sem UV, material ou None, espelha). materiais iguais saem uma vez só"""
    import io
    import json
    import struct
    from PIL import Image
    bin_, vistas, acess = bytearray(), [], []
    g = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[], materials=[], textures=[], images=[], samplers=[{}])

    def vista(b, alvo=None):
        while len(bin_) % 4:
            bin_.append(0)
        vistas.append(dict(buffer=0, byteOffset=len(bin_), byteLength=len(b), **({"target": alvo} if alvo else {})))
        bin_.extend(b)
        return len(vistas) - 1

    def ac(a, tipo, comp, alvo, lim=False):
        d = dict(bufferView=vista(a.tobytes(), alvo), componentType=comp, count=len(a) if tipo != "SCALAR" else a.size, type=tipo)
        if lim:
            d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        acess.append(d)
        return len(acess) - 1

    def img(a, q):
        im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
        b = io.BytesIO(); im.save(b, "JPEG", quality=q, subsampling=0)
        g["images"].append(dict(bufferView=vista(b.getvalue()), mimeType="image/jpeg")); g["textures"].append(dict(source=len(g["images"]) - 1, sampler=0))
        return dict(index=len(g["textures"]) - 1)
    mats = {}
    for nome, m, mat, espelha in malhas:
        if mat is not None and mat not in mats:
            r = np.stack([np.ones_like(m["R"]), m["R"], m["M"]], -1)
            g["materials"].append(dict(name=mat, pbrMetallicRoughness=dict(baseColorTexture=img(m["C"], 88), metallicRoughnessTexture=img(r, 80)), normalTexture=img(m["Nm"], 84)))
            mats[mat] = len(g["materials"]) - 1
        V, N, T = m["V"].copy(), m["N"].copy(), m["T"].copy()
        V = V - (V.min(0) + V.max(0)) / 2
        if espelha:
            V[:, 0] *= -1; N[:, 0] *= -1; T = T[:, ::-1]
        at = dict(POSITION=ac(V.astype(np.float32), "VEC3", 5126, 34962, True), NORMAL=ac(N.astype(np.float32), "VEC3", 5126, 34962))
        if "UV" in m:
            at["TEXCOORD_0"] = ac(m["UV"].astype(np.float32), "VEC2", 5126, 34962)
        pr = dict(attributes=at, indices=ac(T.astype(np.uint32).ravel(), "SCALAR", 5125, 34963))
        if mat is not None:
            pr["material"] = mats[mat]
        g["meshes"].append(dict(name=nome, primitives=[pr])); g["nodes"].append(dict(name=nome, mesh=len(g["meshes"]) - 1)); g["scenes"][0]["nodes"].append(len(g["nodes"]) - 1)
    g["bufferViews"], g["accessors"] = vistas, acess
    while len(bin_) % 4:
        bin_.append(0)
    g["buffers"] = [dict(byteLength=len(bin_))]
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(caminho, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(bin_)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))
