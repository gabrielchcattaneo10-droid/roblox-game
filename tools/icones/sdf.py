"""Desenho 2D por campos de distância (SDF) e o sombreamento comum de todos os ícones.

Espaço do desenho: x e y de -1 a 1, y para cima. Cada forma é uma função f(x, y) -> distância (negativa dentro).
"""
import numpy as np

N = 512  # lado da grade (o PNG final sai com a metade: 2x de superamostragem)
_xs = np.linspace(-1, 1, N)
_ys = np.linspace(1, -1, N)
X, Y = np.meshgrid(_xs, _ys)
PX = 2 / (N - 1)


# ------------------------------------------------------------------------------------------------ formas
def circulo(cx, cy, r):
    return lambda x, y: np.hypot(x - cx, y - cy) - r


def elipse(cx, cy, a, b, ang=0.0):
    c, s = np.cos(-ang), np.sin(-ang)

    def f(x, y):
        dx, dy = x - cx, y - cy
        u, v = dx * c - dy * s, dx * s + dy * c
        return (np.hypot(u / a, v / b) - 1) * min(a, b)

    return f


def caixa(cx, cy, hx, hy, ang=0.0, raio=0.0):
    c, s = np.cos(-ang), np.sin(-ang)

    def f(x, y):
        dx, dy = x - cx, y - cy
        u, v = dx * c - dy * s, dx * s + dy * c
        qx, qy = np.abs(u) - hx + raio, np.abs(v) - hy + raio
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - raio

    return f


def segmento(ax, ay, bx, by, r):
    def f(x, y):
        px, py = x - ax, y - ay
        ex, ey = bx - ax, by - ay
        h = np.clip((px * ex + py * ey) / (ex * ex + ey * ey), 0, 1)
        return np.hypot(px - ex * h, py - ey * h) - r

    return f


def trilha(pts, r):
    """Cápsulas emendadas ao longo de uma linha; r pode ser um número ou uma lista (um por ponto: afina)."""
    rs = r if isinstance(r, (list, tuple)) else [r] * len(pts)

    def f(x, y):
        d = None
        for i in range(len(pts) - 1):
            (ax, ay), (bx, by) = pts[i], pts[i + 1]
            px, py = x - ax, y - ay
            ex, ey = bx - ax, by - ay
            h = np.clip((px * ex + py * ey) / (ex * ex + ey * ey), 0, 1)
            di = np.hypot(px - ex * h, py - ey * h) - (rs[i] + (rs[i + 1] - rs[i]) * h)
            d = di if d is None else np.minimum(d, di)
        return d

    return f


def poligono(pts):
    v = np.array(pts, dtype=float)

    def f(x, y):
        d = (x - v[0, 0]) ** 2 + (y - v[0, 1]) ** 2
        s = np.ones_like(x)
        n = len(v)
        j = n - 1
        for i in range(n):
            ex, ey = v[j, 0] - v[i, 0], v[j, 1] - v[i, 1]
            wx, wy = x - v[i, 0], y - v[i, 1]
            h = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1)
            bx, by = wx - ex * h, wy - ey * h
            d = np.minimum(d, bx * bx + by * by)
            c1 = y >= v[i, 1]
            c2 = y < v[j, 1]
            c3 = ex * wy > ey * wx
            troca = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
            s = np.where(troca, -s, s)
            j = i
        return s * np.sqrt(d)

    return f


def anel(cx, cy, r, w):
    return lambda x, y: np.abs(np.hypot(x - cx, y - cy) - r) - w


def estrela(cx, cy, r_fora, r_dentro, pontas, ang=np.pi / 2):
    pts = []
    for i in range(pontas * 2):
        a = ang + i * np.pi / pontas
        r = r_fora if i % 2 == 0 else r_dentro
        pts.append((cx + np.cos(a) * r, cy + np.sin(a) * r))
    return poligono(pts)


# ------------------------------------------------------------------------------------------------ operações
def uniao(*fs):
    def f(x, y):
        d = fs[0](x, y)
        for g in fs[1:]:
            d = np.minimum(d, g(x, y))
        return d

    return f


def suave(k, *fs):
    def f(x, y):
        d = fs[0](x, y)
        for g in fs[1:]:
            e = g(x, y)
            h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - h) + d * h - k * h * (1 - h)
        return d

    return f


def menos(a, *bs):
    def f(x, y):
        d = a(x, y)
        for b in bs:
            d = np.maximum(d, -b(x, y))
        return d

    return f


def corte(a, b):  # interseção
    return lambda x, y: np.maximum(a(x, y), b(x, y))


def mover(f, dx=0.0, dy=0.0, ang=0.0, esc=1.0, cx=0.0, cy=0.0):
    """Gira (em volta de cx, cy), escala e move a forma."""
    c, s = np.cos(-ang), np.sin(-ang)

    def g(x, y):
        u, v = (x - dx - cx) / esc, (y - dy - cy) / esc
        return f(u * c - v * s + cx, u * s + v * c + cy) * esc

    return g


def espelho(f):  # simétrico em x
    return lambda x, y: f(np.abs(x), y)


def borda(f, w):  # casca
    return lambda x, y: np.abs(f(x, y)) - w


# ------------------------------------------------------------------------------------------------ materiais
def _c(*v):
    return np.array(v, dtype=float) / 255


MAT = {
    "ouro": (_c(120, 70, 8), _c(232, 172, 38), _c(255, 240, 150), 1.0),
    "bronze": (_c(84, 44, 18), _c(180, 108, 50), _c(242, 194, 124), 0.8),
    "aco": (_c(56, 62, 74), _c(150, 160, 176), _c(238, 242, 250), 1.0),
    "ferro": (_c(26, 28, 34), _c(76, 80, 92), _c(150, 156, 170), 0.7),
    "madeira": (_c(66, 34, 16), _c(140, 86, 44), _c(204, 146, 84), 0.1),
    "vinho": (_c(64, 14, 22), _c(140, 34, 46), _c(214, 92, 96), 0.25),
    "pele": (_c(128, 68, 38), _c(222, 158, 110), _c(255, 216, 172), 0.15),
    "osso": (_c(146, 132, 106), _c(226, 214, 188), _c(255, 252, 240), 0.2),
    "assado": (_c(104, 46, 10), _c(200, 108, 38), _c(252, 184, 92), 0.35),
    "vermelho": (_c(86, 8, 12), _c(198, 32, 36), _c(255, 116, 104), 0.3),
    "branco": (_c(140, 142, 154), _c(222, 226, 234), _c(255, 255, 255), 0.2),
    "papel": (_c(176, 164, 140), _c(240, 234, 218), _c(255, 255, 250), 0.0),
    "oliva": (_c(36, 48, 18), _c(92, 110, 46), _c(162, 180, 98), 0.35),
    "fogo": (_c(176, 30, 0), _c(252, 116, 18), _c(255, 214, 96), 0.0),
    "brasa": (_c(250, 150, 20), _c(255, 214, 70), _c(255, 250, 206), 0.0),
    "raio_azul": (_c(10, 64, 176), _c(64, 162, 255), _c(214, 246, 255), 0.6),
    "roxo": (_c(36, 8, 74), _c(118, 48, 200), _c(222, 172, 255), 0.6),
    "roxo_claro": (_c(90, 40, 170), _c(170, 110, 250), _c(242, 220, 255), 0.6),
    "roxo_escuro": (_c(20, 4, 44), _c(70, 24, 130), _c(150, 90, 220), 0.6),
    "pedra": (_c(58, 60, 70), _c(120, 124, 136), _c(192, 196, 208), 0.1),
    "neve": (_c(168, 188, 214), _c(234, 242, 250), _c(255, 255, 255), 0.2),
    "mar": (_c(10, 48, 108), _c(38, 108, 190), _c(140, 202, 255), 0.4),
    "folha": (_c(20, 66, 28), _c(60, 140, 60), _c(152, 212, 120), 0.3),
    "escuro": (_c(8, 6, 6), _c(28, 22, 20), _c(64, 54, 48), 0.3),
    "juba": (_c(104, 46, 10), _c(188, 98, 30), _c(242, 162, 72), 0.2),
    "leao": (_c(158, 98, 40), _c(226, 172, 92), _c(255, 222, 152), 0.2),
    "amarelo": (_c(200, 148, 0), _c(255, 220, 40), _c(255, 250, 182), 0.4),
    "marrom": (_c(58, 28, 14), _c(120, 64, 32), _c(182, 112, 62), 0.2),
    "couro": (_c(60, 32, 14), _c(132, 78, 36), _c(196, 136, 76), 0.25),
    "luva": (_c(110, 6, 10), _c(214, 30, 34), _c(255, 128, 116), 0.5),
    "verde_gema": (_c(4, 70, 40), _c(20, 170, 100), _c(160, 255, 200), 0.9),
    "rubi": (_c(90, 0, 20), _c(220, 20, 60), _c(255, 160, 180), 0.9),
    "safira": (_c(4, 30, 110), _c(30, 90, 230), _c(170, 210, 255), 0.9),
}
CONTORNO = _c(22, 14, 12)


# ------------------------------------------------------------------------------------------------ pintura
def _cobre(d, macio=1.0):
    return np.clip(0.5 - d / (PX * macio), 0, 1)


def _sobre(fundo, cor, alfa):
    """fundo: RGBA pré-multiplicado; cor: (N,N,3) ou (3,); alfa: (N,N)."""
    a = alfa[..., None]
    fundo[..., :3] = cor * a + fundo[..., :3] * (1 - a)
    fundo[..., 3:] = a + fundo[..., 3:] * (1 - a)


LUZ = np.array([-0.5, 0.6, 0.62])
LUZ /= np.linalg.norm(LUZ)
MEIO = LUZ + np.array([0, 0, 1.0])
MEIO /= np.linalg.norm(MEIO)


def _tinta(d, mat, bisel, chapado):
    escuro, medio, claro, metal = MAT[mat]
    dentro = d < 0
    if dentro.any():
        linhas = np.where(dentro.any(axis=1))[0]
        topo, base = _ys[linhas[0]], _ys[linhas[-1]]
    else:
        topo, base = 1, -1
    t = np.clip((Y - base) / max(topo - base, 1e-6), 0, 1)[..., None]  # 1 em cima, 0 embaixo
    cor = np.where(t > 0.5, medio + (claro - medio) * (t - 0.5) * 2 * 0.75, escuro + (medio - escuro) * (0.35 + t * 1.3))
    if chapado:
        return np.clip(cor, 0, 1)
    h = np.clip(-d / bisel, 0, 1)
    h = h * (2 - h)
    gy, gx = np.gradient(h, _ys, _xs)
    k = bisel * 1.6
    n = np.stack([-gx * k, -gy * k, np.ones_like(h)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lamb = np.clip(n @ LUZ, 0, 1)[..., None]
    brilho = np.clip(n @ MEIO, 0, 1)[..., None] ** 24 * metal
    cor = cor * (0.45 + 0.78 * lamb) + brilho * 0.85
    return np.clip(cor, 0, 1)


class Icone:
    """Camadas de baixo para cima. Cada uma: forma + material; contorno escuro em volta de cada camada."""

    def __init__(self):
        self.camadas = []
        self.brilho = None

    def add(self, forma, mat, linha=0.022, bisel=0.06, chapado=False, alfa=1.0):
        self.camadas.append((forma, mat, linha, bisel, chapado, alfa))
        return self

    def aura(self, cor, alcance=0.16, forca=0.8):
        self.brilho = (np.array(cor, dtype=float) / 255, alcance, forca)
        return self

    def pintar(self):
        img = np.zeros((N, N, 4))
        ds = [(f(X, Y), m, l, b, c, a) for f, m, l, b, c, a in self.camadas]
        tudo = ds[0][0]
        for d, *_ in ds[1:]:
            tudo = np.minimum(tudo, d)
        if self.brilho is not None:
            cor, alcance, forca = self.brilho
            janela = np.clip((0.97 - np.hypot(X, Y)) / 0.25, 0, 1)  # some antes da beirada: nada de quadrado
            _sobre(img, cor, forca * np.exp(-np.maximum(tudo, 0) / alcance) * janela)
        # sombra (deslocada para baixo e para a direita, sem dar a volta na imagem)
        sx, sy = int(0.035 / PX), int(0.045 / PX)
        sombra = np.full_like(tudo, 10.0)
        sombra[sy:, sx:] = tudo[:-sy, :-sx]
        _sobre(img, np.zeros(3), 0.38 * np.clip((0.03 - sombra) / 0.07, 0, 1))
        # contorno de fora (mais grosso)
        _sobre(img, CONTORNO, _cobre(tudo - 0.045))
        for d, mat, linha, bisel, chapado, alfa in ds:
            if linha > 0:
                _sobre(img, CONTORNO, _cobre(d - linha) * alfa)
            _sobre(img, _tinta(d, mat, bisel, chapado), _cobre(d) * alfa)
        return img


def salvar(img, caminho, lado=256):
    from PIL import Image

    rgba = img.copy()
    a = rgba[..., 3:]
    rgba[..., :3] = np.where(a > 1e-6, rgba[..., :3] / np.maximum(a, 1e-6), 0)
    im = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    im = im.resize((lado, lado), Image.LANCZOS)
    im.save(caminho)
    return im
