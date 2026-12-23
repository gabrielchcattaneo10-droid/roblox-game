"""Círculos mágicos da invocação de classe: 3 camadas independentes por raridade + efeitos soltos. Ver docs/icones.md.

  <raridade>_externa.png  1024  anel grande com a inscrição grega       (gira devagar, horário)
  <raridade>_media.png    1024  símbolos geométricos                    (gira ao contrário)
  <raridade>_interna.png   512  runas pequenas                          (gira mais rápido e pulsa)
  fx_*.png                      raios, feixe, clarão, relâmpagos, onda, faísca, chama, fragmentos

As camadas já vêm coloridas (o miolo das linhas é branco-quente e o halo é da cor: tingir uma imagem branca não dá isso).
Os fx são brancos, para a tela tingir; só os fragmentos de pedra têm cor. Fundo transparente em tudo.
Cada camada ocupa o quadro inteiro; no círculo montado elas têm os tamanhos de ESCALA.

Uso (numpy, scipy e pillow num venv):  python -I tools/icones/circulos.py pasta_de_saida [raridade | raridade_camada | fx ...]
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

FONTE = "/usr/share/fonts/urw-base35/C059-Bold.otf"  # serifa com grego
ESCALA = {"externa": 1.0, "media": 0.73, "interna": 0.45}

N = 2048  # grade; o PNG sai com metade (ou menos)
_e = np.linspace(-1, 1, N, dtype=np.float32)
X, Y = np.meshgrid(_e, _e[::-1])
R = np.hypot(X, Y)
A = np.arctan2(Y, X)  # -pi..pi, anti-horário
PX = 2 / N
TAU = 2 * math.pi


# ------------------------------------------------------------------------------------------------ máscaras (0 a 1)
def cobre(d):
    return np.clip(0.5 - d / PX, 0, 1)


def uni(*ms):
    r = ms[0]
    for m in ms[1:]:
        r = np.maximum(r, m)
    return r


def anel(r, w):
    return cobre(np.abs(R - r) - w)


def faixa(r0, r1):
    return cobre(np.maximum(r0 - R, R - r1))


def pol(r, graus):
    t = math.radians(graus)
    return (r * math.cos(t), r * math.sin(t))


def tracos(linhas, cheio=()):
    """linhas: [(pontos, largura)], cheio: [pontos] de polígonos. Coordenadas de -1 a 1."""
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    q = lambda p: ((p[0] + 1) * N / 2, (1 - p[1]) * N / 2)  # noqa: E731
    for pts, w in linhas:
        g = max(1, w * N)
        qs = [q(p) for p in pts]
        d.line(qs, fill=255, width=round(g), joint="curve")
        for x, y in (qs[0], qs[-1]):
            d.ellipse([x - g / 2, y - g / 2, x + g / 2, y + g / 2], fill=255)
    for pts in cheio:
        d.polygon([q(p) for p in pts], fill=255)
    return np.asarray(im, dtype=np.float32) / 255


def girar(n, f, fase=90.0):
    """f(graus, i) -> lista; junta as n cópias em volta do círculo."""
    r = []
    for i in range(n):
        r += f(fase - i * 360 / n, i)
    return r


def local(r, g, pts, s):
    """Leva pontos de um desenho (x para o lado, y para fora) ao raio r e ângulo g."""
    t = math.radians(g)
    c, sn = math.cos(t), math.sin(t)
    return [((r + y * s) * c + x * s * sn, (r + y * s) * sn - x * s * c) for x, y in pts]


def discos(n, r, raio, fase=90.0):
    m = np.zeros_like(R)
    for i in range(n):
        x, y = pol(r, fase - i * 360 / n)
        m = np.maximum(m, cobre(np.hypot(X - x, Y - y) - raio))
    return m


def estrela(n, k, r, w, fase=90.0):
    return tracos([([pol(r, fase + i * 360 / n), pol(r, fase + (i + k) * 360 / n)], w) for i in range(n)])


def losangos(n, r, alt, larg, fase=90.0, vazado=0.0):
    forma = [(0, 1), (larg / alt, 0), (0, -1), (-larg / alt, 0)]
    cheio = tracos([], girar(n, lambda g, i: [local(r, g, forma, alt)], fase))
    if vazado:
        cheio = cheio * (1 - tracos([], girar(n, lambda g, i: [local(r, g, forma, alt * vazado)], fase)))
    return cheio


def pontas(n, r0, r1, larg, fase=90.0):
    """Triângulos finos saindo de r0 até r1 (r1 < r0: para dentro)."""
    return tracos([], girar(n, lambda g, i: [[pol(r0, g - larg), pol(r1, g), pol(r0, g + larg)]], fase))


def ruido(celulas, semente, oitavas=3):
    """Ruído de 0 a 1, no plano (sem emenda no ângulo)."""
    rng = np.random.default_rng(semente)
    s = np.zeros((N, N), np.float32)
    f = 1.0
    for _ in range(oitavas):
        g = rng.random((celulas + 3, celulas + 3)).astype(np.float32)
        z = zoom(g, N / celulas, order=3)[:N, :N]
        s += z * f
        f *= 0.5
        celulas *= 2
    s -= s.min()
    return s / s.max()


def polar(tira, r0, r1):
    """Enrola uma tira (a de cima é a borda de fora; começa no topo e corre no sentido horário)."""
    h, w = tira.shape
    u = ((math.pi / 2 - A) / TAU % 1.0) * w
    v = (r1 - R) / (r1 - r0) * h
    dentro = (R > r0) & (R < r1)
    s = np.zeros_like(R)
    s[dentro] = map_coordinates(tira, [v[dentro] - 0.5, u[dentro] - 0.5], order=1, mode="grid-wrap")
    return s


def inscricao(frase, r0, r1, vezes):
    """A frase grega em volta do anel, 'vezes' vezes, com um losango entre as repetições."""
    alt = round((r1 - r0) * N / 2)
    larg = round(TAU * (r0 + r1) / 2 * N / 2)
    fonte = ImageFont.truetype(FONTE, round(alt * 1.28))
    tira = Image.new("L", (larg, alt), 0)
    d = ImageDraw.Draw(tira)
    passo = larg / vezes
    corte = alt * 0.9
    total = sum(fonte.getlength(c) for c in frase)
    folga = (passo - corte - total) / len(frase)
    assert folga > -0.02 * alt, f"a inscrição não cabe: {frase} ({folga:.1f})"
    base = alt * 0.955
    for v in range(vezes):
        x0 = v * passo
        c, m, t = x0 + corte / 2, alt / 2, alt * 0.2
        d.polygon([(c, m - t * 1.5), (c + t, m), (c, m + t * 1.5), (c - t, m)], fill=255)
        x = x0 + corte
        for ch in frase:
            d.text((x + folga / 2, base), ch, font=fonte, fill=255, anchor="ls")
            x += fonte.getlength(ch) + folga
    return polar(np.asarray(tira, np.float32) / 255, r0, r1)


def grega(r0, r1, n):
    """Meandro (a grega) em volta do anel."""
    u = (A / TAU * n) % 1.0
    v = (R - r0) / (r1 - r0)
    w = 0.14
    h = lambda a, b, c, d: (u >= a) & (u <= b) & (v >= c) & (v <= d)  # noqa: E731
    m = h(0, 1, 0, w) | h(0, w, 0, 1) | h(0, 1 - 1.6 * w, 1 - w, 1) | h(1 - 2.6 * w, 1 - 1.6 * w, 2.2 * w, 1) | h(2.2 * w, 1 - 1.6 * w, 2.2 * w, 3.2 * w)
    return gaussian_filter(m.astype(np.float32) * ((R > r0) & (R < r1)), 0.8)


# runas próprias, no espírito do Linear B (a escrita grega mais antiga): traços numa caixa de -1 a 1
RUNAS = [
    [[(0, -1), (0, 1)], [(-.6, .5), (0, 1), (.6, .5)], [(-.5, -.2), (.5, -.2)]],
    [[(-.6, -1), (-.6, 1), (.6, 1), (.6, -1)], [(-.6, 0), (.6, 0)]],
    [[(0, -1), (0, .2)], [(-.65, 1), (0, .2), (.65, 1)], [(-.5, -.5), (.5, -.5)]],
    [[(-.7, -.8), (0, 1), (.7, -.8), (-.7, -.8)], [(0, -.8), (0, .1)]],
    [[(-.6, 1), (.6, 1), (-.6, -1), (.6, -1)]],
    [[(0, -1), (0, 1)], [(-.7, .4), (.7, .4)], [(-.7, .4), (-.7, -.2)], [(.7, .4), (.7, -.2)]],
    [[(0, 1), (.7, 0), (0, -1), (-.7, 0), (0, 1)], [(0, .35), (0, -.35)]],
    [[(-.6, -1), (-.6, .6), (0, 1), (.6, .6), (.6, -1)], [(-.25, -.2), (.25, -.2)]],
    [[(-.7, 1), (.7, -1)], [(.7, 1), (-.7, -1)], [(-.7, 0), (.7, 0)]],
    [[(-.6, 1), (-.6, -.1), (.6, -.1), (.6, 1)], [(0, 1), (0, -1)]],
    [[(-.5, -1), (-.5, 1), (.6, .55), (-.5, .1), (.6, -1)]],
    [[(0, -1), (0, 1)], [(-.6, 1), (.6, 1)], [(-.6, -1), (.6, -1)], [(-.45, .3), (.45, -.3)]],
]


def runas(n, r, s, w, semente=0, fase=90.0):
    ordem = np.random.default_rng(semente).permutation(len(RUNAS))
    return tracos(girar(n, lambda g, i: [(local(r, g, [(x * .8, y) for x, y in t], s), w) for t in RUNAS[ordem[i % len(RUNAS)]]], fase))


# ------------------------------------------------------------------------------------------------ energia
def pincelada(meio, compr, r0, sobe, larg, ond=0.0, fase=0.0):
    """Chama comprida que nasce no ângulo 'meio' e se enrola (sentido horário), saindo do anel e afinando."""
    s = ((meio - A) % TAU) / compr
    v = s < 1
    s = np.where(v, s, 0)
    rc = r0 + sobe * s ** 2.2 + ond * np.sin(s * 9 + fase) * s
    hw = larg * np.sqrt(np.clip(s * 6, 0, 1)) * (1 - s) ** 0.8
    return np.where(v, cobre(np.abs(R - rc) - hw), 0).astype(np.float32)


def raio_pts(a, b, rng, desvio=0.22, passos=6):
    """Linha quebrada de relâmpago entre dois pontos (deslocamento do ponto do meio)."""
    pts = [np.array(a, float), np.array(b, float)]
    amp = desvio * np.linalg.norm(pts[1] - pts[0])
    for _ in range(passos):
        novo = [pts[0]]
        for p, q in zip(pts, pts[1:]):
            d = q - p
            nrm = np.array([-d[1], d[0]]) / (np.linalg.norm(d) + 1e-9)
            novo += [(p + q) / 2 + nrm * rng.uniform(-amp, amp), q]
        pts = novo
        amp *= 0.52
    return pts


def relampago(a, b, rng, w, ramos=6, desvio=0.16):
    """Tronco que afina + ramos. Devolve traços."""
    p = raio_pts(a, b, rng, desvio)
    n = len(p) - 1
    ls = [([tuple(p[i]), tuple(p[i + 1])], w * (1 - 0.55 * i / n)) for i in range(n)]
    eixo = np.array(b, float) - np.array(a, float)
    for _ in range(ramos):
        i = rng.integers(n // 8, int(n * 0.85))
        t = rng.choice([-1, 1]) * rng.uniform(0.35, 0.95)
        c, s = math.cos(t), math.sin(t)
        d = np.array([eixo[0] * c - eixo[1] * s, eixo[0] * s + eixo[1] * c]) * rng.uniform(0.12, 0.32)
        q = raio_pts(p[i], p[i] + d, rng, 0.2, 5)
        m = len(q) - 1
        ls += [([tuple(q[k]), tuple(q[k + 1])], w * 0.5 * (1 - 0.85 * k / m)) for k in range(m)]
    return ls


def arco_eletrico(r, g0, g1, rng, w, amp=0.05):
    """Relâmpago que corre em volta do anel."""
    k = np.linspace(0, 1, 90)
    o = np.zeros_like(k)
    for f in (3, 7, 15, 31):
        o += np.interp(k, np.linspace(0, 1, f + 1), rng.uniform(-1, 1, f + 1)) / (f ** 0.6)
    return [([pol(r + o[i] * amp, g0 + (g1 - g0) * k[i]), pol(r + o[i + 1] * amp, g0 + (g1 - g0) * k[i + 1])],
             w * (0.35 + 0.65 * math.sin(math.pi * k[i]))) for i in range(len(k) - 1)]


def poeira(n, r0, r1, semente, tam=0.0035, junto=0.0):
    """Pó de estrelas, mais denso perto de 'junto' (se dado)."""
    rng = np.random.default_rng(semente)
    m = np.zeros((N, N), np.float32)
    for _ in range(n):
        r = np.clip(rng.normal(junto, (r1 - r0) / 5), r0, r1) if junto else rng.uniform(r0, r1)
        x, y = pol(r, rng.uniform(0, 360))
        s = tam * rng.uniform(0.35, 1) ** 2 * N / 2
        cx, cy = (x + 1) * N / 2, (1 - y) * N / 2
        k = int(s * 3) + 2
        a, b = int(cx) - k, int(cy) - k
        if a < 0 or b < 0 or a + 2 * k >= N or b + 2 * k >= N:
            continue
        gx, gy = np.meshgrid(np.arange(a, a + 2 * k), np.arange(b, b + 2 * k))
        g = np.exp(-((gx - cx) ** 2 + (gy - cy) ** 2) / (s * s)) * rng.uniform(0.35, 1)
        m[b:b + 2 * k, a:a + 2 * k] = np.maximum(m[b:b + 2 * k, a:a + 2 * k], g)
    return m


def brilho_ponto(x, y, tam, forca=1.0, cruz=True):
    """Estrela de lente: miolo + cruz fina."""
    dx, dy = X - x, Y - y
    d = np.hypot(dx, dy)
    m = np.exp(-(d / (tam * 0.16)) ** 2) + 0.35 * np.exp(-(d / (tam * 0.42)) ** 2)
    if cruz:
        for u, v in ((dx, dy), (dy, dx)):
            m = m + 0.8 * np.exp(-(np.abs(v) / (tam * 0.03)) ** 1.2) * np.clip(1 - np.abs(u) / tam, 0, 1) ** 2.2
    return np.clip(m * forca, 0, 1)


# ------------------------------------------------------------------------------------------------ pintura
def cor3(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255


BRANCO = cor3("ffffff")


class Tela:
    """Camadas empilhadas (cor pré-multiplicada)."""

    def __init__(self):
        self.c = np.zeros((N, N, 3), np.float32)
        self.a = np.zeros((N, N), np.float32)
        self.fundo = BRANCO  # cor guardada onde tudo é transparente

    def por(self, cor, alfa):
        a = np.clip(alfa, 0, 1)[..., None]
        self.c = cor * a + self.c * (1 - a)
        self.a = a[..., 0] + self.a * (1 - a[..., 0])

    def luz(self, m, cor, quente=BRANCO, halo=1.0, calor=None, forca=1.0):
        """Linhas acesas: halo largo e curto na cor; o miolo vai da cor ao 'quente' conforme 'calor' (0 a 1)."""
        cor, quente = np.asarray(cor), np.asarray(quente)
        self.fundo = cor
        g = [gaussian_filter(m, s) for s in (5, 16, 46)]
        h = 1 - (1 - np.clip(g[0] * 0.75, 0, 1)) * (1 - np.clip(g[1] * 0.62, 0, 1)) * (1 - np.clip(g[2] * 0.6, 0, 1))
        borda = np.clip((0.985 - R) / 0.07, 0, 1)  # o halo morre antes da beira do quadro
        self.por(cor, h * halo * borda)
        k = np.full_like(R, 0.55) if calor is None else calor
        k = np.clip(k + g[1] * 0.35, 0, 1)[..., None]
        self.por(cor * (1 - k) + quente * k, m * forca * np.clip((1 - R) / 0.02, 0, 1))

    def metal(self, m, escuro, claro, semente=1, relevo=9, alfa=1.0):
        """Metal ou pedra gasta em relevo: luz pelo lado de fora/dentro do anel (não 'anda' quando a camada gira)."""
        alt = gaussian_filter(m, relevo)
        gy, gx = np.gradient(alt)
        fora = np.clip(-(gx * X - gy * Y) / (R + 1e-3) * relevo * 2.2, -1, 1)
        t = 0.34 + 0.55 * fora + 0.34 * (ruido(26, semente, 5) - 0.5) + 0.1 * np.cos(A * 4)
        t = np.clip(t, 0, 1)[..., None]
        self.fundo = claro
        self.por(escuro * (1 - t) + claro * t, m * alfa)

    def salvar(self, caminho, lado):
        """Reduz com a cor pré-multiplicada (sem beirada escura)."""
        f = N // lado
        c = self.c.reshape(lado, f, lado, f, 3).mean((1, 3))
        a = self.a.reshape(lado, f, lado, f).mean((1, 3))
        rgb = np.where(a[..., None] > 1 / 512, c / np.maximum(a, 1e-4)[..., None], self.fundo)
        rgba = np.dstack([rgb, a])
        Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(caminho, optimize=True)


def manchas(semente, base=0.25, forca=0.95, celulas=5):
    """Calor irregular: trechos do círculo quase brancos, outros na cor."""
    return np.clip(base + (ruido(celulas, semente, 3) - 0.35) * forca * 1.6, 0, 1)


# ------------------------------------------------------------------------------------------------ COMUM: bronze, o disco de um escudo
def comum_externa():
    c, e, o = cor3("e0924e"), cor3("2a160b"), cor3("a8683a")
    t = Tela()
    texto = inscricao("ΝΟΥΣ ΥΓΙΗΣ ΕΝ ΣΩΜΑΤΙ ΥΓΙΕΙ", 0.785, 0.865, 2)
    t.metal(faixa(0.74, 0.91), e, cor3("6b3f22"), 3)
    t.metal(uni(faixa(0.90, 0.935), faixa(0.725, 0.752)), cor3("4a2814"), cor3("d99a63"), 4, 5)
    t.metal(discos(72, 0.9175, 0.0085), o, cor3("ffd7a4"), 5, 3)
    t.luz(texto, c, cor3("fff0d8"), 0.65, manchas(6, 0.3, 0.5))
    t.luz(uni(anel(0.882, 0.002), anel(0.768, 0.002)), c, cor3("ffe3bd"), 0.4)
    return t


def comum_media():
    c = cor3("d98a48")
    t = Tela()
    t.metal(uni(anel(0.9, 0.016), anel(0.665, 0.012)), cor3("4a2814"), cor3("d99a63"), 7, 5)
    t.luz(grega(0.715, 0.855, 28), c, cor3("ffe6c4"), 0.55, manchas(8, 0.15, 0.6))
    t.luz(uni(estrela(16, 3, 0.655, 0.003), discos(16, 0.655, 0.012)), c, cor3("ffe6c4"), 0.6)
    return t


def comum_interna():
    c = cor3("e0924e")
    t = Tela()
    t.luz(uni(anel(0.88, 0.006), anel(0.56, 0.005), runas(10, 0.72, 0.085, 0.007, 1), discos(10, 0.72, 0.012, 72)), c, cor3("fff0d8"), 0.7)
    t.luz(tracos(girar(40, lambda g, i: [([pol(0.5, g), pol(0.535, g)], 0.0035)])), c, cor3("fff0d8"), 0.4)
    return t


# ------------------------------------------------------------------------------------------------ RARA: azul, o mapa das estrelas
def rara_externa():
    c, q = cor3("1f9bff"), cor3("e8faff")
    t = Tela()
    t.por(cor3("0b4fa8"), faixa(0.74, 0.93) * (0.12 + 0.3 * ruido(7, 11, 4)))
    t.luz(np.clip(poeira(1500, 0.66, 0.985, 12, 0.0055, 0.84), 0, 1), c, q, 0.9)
    t.luz(inscricao("ΓΝΩΘΙ ΣΑΥΤΟΝ", 0.795, 0.865, 4), c, q, 0.9, manchas(13, 0.35))
    t.luz(uni(anel(0.93, 0.0065), anel(0.905, 0.0025), anel(0.765, 0.003), anel(0.74, 0.0055)), c, q, 1.0, manchas(14, 0.3, 1.2))
    for g, s in ((72, .13), (198, .09), (318, .11), (140, .06)):
        x, y = pol(0.93 if s > .1 else 0.74, g)
        t.por(q, brilho_ponto(x, y, s, 1.0, False) * np.clip((0.99 - R) / .04, 0, 1))
    return t


def rara_media():
    c, q = cor3("2ba4ff"), cor3("e8faff")
    t = Tela()
    t.por(cor3("0b4fa8"), faixa(0.55, 0.9) * (0.05 + 0.22 * ruido(6, 21, 4)))
    t.luz(poeira(420, 0.5, 0.93, 22, 0.006), c, q, 0.8)
    linhas = uni(anel(0.9, 0.006), anel(0.875, 0.0025), anel(0.6, 0.004), estrela(12, 5, 0.87, 0.0022))
    t.luz(linhas * np.clip((R - 0.55) / 0.05, 0, 1), c, q, 0.9, manchas(23, 0.2, 1.0))
    t.luz(uni(discos(12, 0.875, 0.018), losangos(12, 0.735, 0.05, 0.022, 75, 0.55)), c, q, 1.0)
    # fases da lua nos quatro cantos do mapa
    lua = np.zeros_like(R)
    for i in range(4):
        x, y = pol(0.735, 90 - i * 90)
        d = np.hypot(X - x, Y - y) - 0.045
        u, v = pol(0.735 + 0.028, 90 - i * 90)
        lua = np.maximum(lua, cobre(np.maximum(d, 0.04 - np.hypot(X - u, Y - v))))
    t.luz(lua, c, q, 1.0)
    return t


def rara_interna():
    c, q = cor3("39b0ff"), cor3("f2fdff")
    t = Tela()
    t.luz(uni(anel(0.9, 0.008), anel(0.63, 0.006), runas(12, 0.765, 0.075, 0.0075, 2)), c, q, 0.9)
    t.luz(uni(pontas(4, 0.05, 0.6, 38), pontas(4, 0.04, 0.4, 34, 45)), c, q, 0.8)
    t.luz(tracos(girar(8, lambda g, i: [([pol(0.45, g), pol(0.63, g)], 0.0035)], 67.5)), c, q, 0.6)
    return t


# ------------------------------------------------------------------------------------------------ MÍTICA: rubi, os escudos de Esparta
def mitica_externa():
    c, q = cor3("ff2f3f"), cor3("ffe9d6")
    t = Tela()
    t.metal(faixa(0.70, 0.85), cor3("22060a"), cor3("6b1a20"), 31)
    lanca = girar(24, lambda g, i: [local(0.862, g, [(-.16, 0), (-.3, .35), (0, 1), (.3, .35), (.16, 0)], 0.075 if i % 2 else 0.115)])
    t.luz(tracos([], lanca), c, q, 0.8, manchas(32, 0.1, 0.7))
    t.luz(inscricao("ΜΟΛΩΝ ΛΑΒΕ", 0.74, 0.812, 5), c, q, 0.75, manchas(33, 0.45, 0.6))
    t.luz(uni(anel(0.853, 0.006), anel(0.70, 0.006), anel(0.832, 0.002), anel(0.72, 0.002)), c, q, 0.9, manchas(34, 0.25, 0.9))
    return t


def mitica_media():
    c, q = cor3("ff3a40"), cor3("ffe9d6")
    t = Tela()
    t.luz(uni(estrela(8, 2, 0.8, 0.008), estrela(8, 2, 0.845, 0.0028), anel(0.8, 0.005)), c, q, 0.75, manchas(41, 0.2, 0.8))
    # escudos com o lambda nas oito pontas
    m = discos(8, 0.8, 0.105)
    t.por(cor3("22060a"), m)
    t.metal(discos(8, 0.8, 0.1) * (1 - discos(8, 0.8, 0.078)), cor3("6b3010"), cor3("ffc890"), 42, 5)
    lam = girar(8, lambda g, i: [(local(0.8, g, [(-.75, -.8), (0, .9), (.75, -.8)], 0.052), 0.009)])
    t.luz(tracos(lam), c, q, 0.8)
    return t


def mitica_interna():
    c, q = cor3("ff3a40"), cor3("fff0e0")
    t = Tela()
    t.luz(uni(anel(0.88, 0.009), anel(0.6, 0.006), runas(9, 0.74, 0.085, 0.0095, 3)), c, q, 0.85)
    t.luz(pontas(9, 0.585, 0.44, 7, 70), c, q, 0.6)
    t.luz(pontas(18, 0.89, 0.95, 2.4), c, q, 0.4)
    return t


# ------------------------------------------------------------------------------------------------ LENDÁRIA: ouro, o sol de Apolo
def lendaria_externa():
    c, q = cor3("ffb21c"), cor3("fffbe0")
    t = Tela()
    rng = np.random.default_rng(51)
    raios = []
    for i in range(60):
        g = 90 - i * 6
        a, b = 0.665 + rng.uniform(0, .03), (0.965 if i % 2 == 0 else 0.90) - rng.uniform(0, .035)
        raios.append([pol(a, g), pol((a + b) / 2, g - .45), pol(b, g), pol((a + b) / 2, g + .45)])
    m = tracos([], raios) * (1 - faixa(0.735, 0.845) * 0.94)
    t.luz(m, c, q, 0.9, np.clip(1 - np.abs(R - 0.71) / 0.2, 0, 1))
    t.luz(inscricao("ΚΛΕΟΣ ΑΦΘΙΤΟΝ", 0.755, 0.825, 4), c, q, 0.8, manchas(52, 0.4))
    t.luz(uni(anel(0.848, 0.005), anel(0.732, 0.005), anel(0.66, 0.0025)), c, q, 0.9, manchas(53, 0.4, 1))
    t.luz(poeira(260, 0.62, 0.98, 54, 0.007), c, q, 0.8)
    return t


def lendaria_media():
    c, q = cor3("ffb21c"), cor3("fffbe0")
    t = Tela()
    # coroa de louros: dois ramos que sobem de baixo e se encontram no topo
    folhas, veios = [], []
    f = [(.3 * math.sin(math.pi * k) ** 0.9 * (1.15 - .5 * k), 1.15 * k) for k in np.linspace(0, 1, 12)]
    f += [(-x, y) for x, y in f[::-1]]
    for lado in (-1, 1):
        for i in range(19):
            g = -90 + lado * (7 + i * 8.7)
            for abre, s in ((44, .15), (-44, .15)):
                t0 = math.radians(g + lado * 90 + abre * lado)
                bx, by = pol(0.76, g)
                cs, sn = math.cos(t0), math.sin(t0)
                leva = lambda x, y: (bx + (y * cs - x * sn) * s, by + (y * sn + x * cs) * s)  # noqa: E731,B023
                folhas.append([leva(x, y) for x, y in f])
                veios.append(([leva(0, .1), leva(0, .95)], 0.0022))
        veios.append(([pol(0.76, -90 + lado * a) for a in np.linspace(4, 168, 60)], 0.0055))
    m = tracos([], folhas)
    t.luz(m, c, c, 0.95, np.zeros_like(R), 0.0)
    t.metal(m, cor3("c07a10"), cor3("fff0a8"), 61, 6)
    t.luz(tracos(veios), cor3("ffcf5a"), q, 0.25)
    t.luz(uni(anel(0.945, 0.0035), anel(0.56, 0.006), anel(0.535, 0.002)), c, q, 0.9, manchas(62, 0.4, 1))
    return t


def lendaria_interna():
    c, q = cor3("ffbe32"), cor3("fffce8")
    t = Tela()
    t.luz(uni(anel(0.9, 0.007), anel(0.65, 0.007), runas(12, 0.775, 0.07, 0.008, 4)), c, q, 0.85)
    t.luz(uni(pontas(12, 0.42, 0.63, 6), pontas(12, 0.42, 0.55, 3.5, 75), anel(0.41, 0.006)), c, q, 0.8)
    return t


# ------------------------------------------------------------------------------------------------ ÉPICA: roxo, o fogo que nunca apaga
def fogo(semente, n, r0, larg, sobe, compr):
    rng = np.random.default_rng(semente)
    m = np.zeros_like(R)
    for i in range(n):
        g = TAU * (i + rng.uniform(-.4, .4)) / n
        k = rng.uniform(0.5, 1)
        m = np.maximum(m, pincelada(g, compr * k * rng.uniform(.6, 1.2), r0 + rng.uniform(-.022, .022), sobe * rng.uniform(.25, 1.1),
                                    larg * k, rng.uniform(0, .014), rng.uniform(0, 6)))
    return m


def epica_externa():
    c, f, q = cor3("a02bff"), cor3("5a10d8"), cor3("ffffff")
    t = Tela()
    t.por(cor3("2a0660"), faixa(0.60, 0.80) * (0.45 + 0.4 * ruido(8, 71, 4)))
    t.luz(fogo(72, 34, 0.79, 0.034, 0.165, 1.0), f, cor3("b04dff"), 1.0, np.full_like(R, 0.35))
    m = fogo(73, 30, 0.785, 0.018, 0.12, 1.15)
    t.luz(uni(m, fogo(74, 14, 0.782, 0.016, 0.02, 2.4)), c, q, 0.9, np.clip(1.5 - np.abs(R - 0.79) / 0.07, 0.1, 1))
    t.luz(fogo(75, 12, 0.60, 0.008, -0.015, 1.7), c, q, 0.7, manchas(76, 0.4))
    t.luz(inscricao("ΠΥΡ ΑΕΙΖΩΟΝ", 0.645, 0.715, 4), c, q, 0.85, manchas(77, 0.6, 0.5))
    # lascas de chama soltas
    rng = np.random.default_rng(78)
    lascas = []
    for _ in range(46):
        g, r, s = rng.uniform(0, 360), rng.uniform(0.86, 0.95), rng.uniform(.012, .034)
        forma = local(r, g, [(-1.1, -.5), (-.1, .32), (1.1, .75), (.15, -.12)], s)
        lascas.append(forma)
    t.luz(tracos([], lascas), c, q, 0.8, np.full_like(R, 0.5))
    return t


def epica_media():
    c, q = cor3("a838ff"), cor3("ffffff")
    t = Tela()
    # seis sigilos de tridente (foice, haste e olho), ligados por arcos
    ls, ch = [], []
    for i in range(6):
        g = 90 - i * 60
        ls += [(local(0.69, g, [(0, -1.15), (0, .55)], 0.09), 0.0105)]
        for l in (-1, 1):
            arco = [(l * .62 * math.sin(k), .42 - .62 * math.cos(k) + .1) for k in np.linspace(0, 1.9, 16)]
            ls += [(local(0.69, g, arco, 0.09), 0.0095), (local(0.69, g, [(0, -.5), (l * .32, -.78), (0, -1.06)], 0.09), 0.0075)]
        ch += [local(0.69, g, [(0, 1.35), (.22, .8), (0, .5), (-.22, .8)], 0.09)]
    t.luz(tracos(ls, ch), c, q, 0.9, manchas(81, 0.6, 0.5))
    los = losangos(6, 0.69, 0.07, 0.042, 60, 0.6)
    t.luz(uni(los, losangos(6, 0.69, 0.027, 0.016, 60)), c, q, 0.9)
    t.luz(fogo(82, 10, 0.565, 0.010, -0.02, 2.0), c, q, 0.8, manchas(84, 0.4))
    return t


def epica_interna():
    c, q = cor3("b045ff"), cor3("ffffff")
    t = Tela()
    t.luz(fogo(91, 12, 0.88, 0.020, 0.05, 1.5), c, q, 0.9, manchas(92, 0.4))
    t.luz(uni(runas(9, 0.725, 0.09, 0.012, 5), anel(0.58, 0.006)), c, q, 0.85)
    t.luz(estrela(3, 1, 0.575, 0.007), c, q, 0.7)
    t.luz(estrela(3, 1, 0.575, 0.007, 30), c, q, 0.7)
    return t


# ------------------------------------------------------------------------------------------------ GOD: ouro e branco, a tempestade de Zeus
def god_externa():
    c, q, e = cor3("ffbe3c"), cor3("fffdf0"), cor3("bfe4ff")
    t = Tela()
    t.metal(faixa(0.765, 0.885), cor3("1d1408"), cor3("4d3610"), 101, alfa=0.92)
    t.metal(uni(faixa(0.88, 0.905), faixa(0.742, 0.768)), cor3("8a5a12"), cor3("fff0b0"), 102, 5)
    t.luz(inscricao("ΤΑ ΔΕ ΠΑΝΤΑ ΟΙΑΚΙΖΕΙ ΚΕΡΑΥΝΟΣ", 0.79, 0.86, 2), c, q, 0.9, manchas(103, 0.65, 0.4))
    # pontas de raio de sol em volta e oito joias
    t.luz(uni(pontas(8, 0.905, 0.985, 2.6), pontas(40, 0.905, 0.93, 1.0)), c, q, 0.8, manchas(104, 0.4))
    t.metal(losangos(8, 0.915, 0.062, 0.04, 67.5), cor3("8a5a12"), cor3("fff0b0"), 105, 5)
    t.luz(losangos(8, 0.915, 0.038, 0.022, 67.5), e, BRANCO, 0.9, np.full_like(R, 0.7))
    # a tempestade corre pelo anel
    rng = np.random.default_rng(106)
    ar = []
    for g in (20, 105, 150, 215, 290, 335):
        ar += arco_eletrico(rng.choice([0.755, 0.895]), g, g + rng.uniform(55, 95), rng, 0.0085, 0.055)
        a = g + rng.uniform(10, 50)
        ar += relampago(pol(0.9, a), pol(0.63, a + rng.uniform(-28, 28)), rng, 0.007, 4, 0.2)
        ar += relampago(pol(0.9, a - 14), pol(0.97, a - 14 - rng.uniform(12, 20)), rng, 0.006, 2, 0.2)
    t.luz(tracos(ar), cor3("4aa8ff"), BRANCO, 1.0, np.full_like(R, 0.85))
    return t


def god_media():
    c, q = cor3("ffc24a"), cor3("fffdf0")
    t = Tela()
    # constelações nos nós da estrela de nove pontas
    t.luz(estrela(9, 4, 0.86, 0.0024) * np.clip((R - 0.6) / 0.05, 0, 1), c, q, 0.7, manchas(111, 0.3))
    t.metal(uni(anel(0.60, 0.028)), cor3("8a5a12"), cor3("fff0b0"), 112, 7)
    t.luz(uni(anel(0.60, 0.004), anel(0.86, 0.004), anel(0.9, 0.0016)), c, q, 0.8, manchas(113, 0.5))
    # nove raios estilizados (o kerykeion de Zeus: o feixe do raio, com asas)
    raio = [(.12, 1.0), (-.42, -.05), (-.04, -.05), (-.2, -1.0), (.42, .18), (.04, .18), (.34, 1.0)]
    t.luz(tracos([], girar(9, lambda g, i: [local(0.735, g, raio, 0.085)], 70)), c, q, 1.0, np.full_like(R, 0.7))
    t.metal(discos(9, 0.86, 0.03), cor3("8a5a12"), cor3("fff0b0"), 114, 4)
    t.luz(discos(9, 0.86, 0.014), cor3("8fd0ff"), BRANCO, 0.9)
    rng = np.random.default_rng(115)
    ar = []
    for g in (10, 130, 250):
        ar += arco_eletrico(0.61, g, g + 80, rng, 0.0065, 0.05)
    t.luz(tracos(ar), cor3("5db4ff"), BRANCO, 0.8, np.full_like(R, 0.85))
    return t


def god_interna():
    c, q = cor3("ffc85a"), BRANCO
    t = Tela()
    t.luz(uni(anel(0.9, 0.009), anel(0.64, 0.006), runas(12, 0.77, 0.078, 0.0095, 6)), c, q, 0.95, np.full_like(R, 0.7))
    t.luz(uni(pontas(12, 0.655, 0.44, 4), pontas(12, 0.655, 0.54, 3, 75)), c, q, 0.7)
    return t


# ------------------------------------------------------------------------------------------------ DEV: roxo intenso, o anel de pedra que o Caos partiu
def dev_externa():
    c, q = cor3("8a1cff"), cor3("f6e4ff")
    t = Tela()
    rng = np.random.default_rng(121)
    n1 = ruido(9, 122, 4) - 0.5
    # o anel partido: cortes em ângulos soltos, com a beirada quebrada, e cada pedaço fora do lugar
    cortes = np.sort((np.arange(9) + rng.uniform(-.3, .3, 9)) * TAU / 9)
    texto_t = inscricao("ΠΡΩΤΙΣΤΑ ΧΑΟΣ ΓΕΝΕΤΟ", 0.755, 0.83, 3)
    pedra, texto = np.zeros_like(R), np.zeros_like(R)
    ang = (A + n1 * 0.10) % TAU
    for i in range(9):
        a0, a1 = cortes[i], cortes[(i + 1) % 9] + (TAU if i == 8 else 0)
        folga = rng.uniform(.012, .035)
        d = (ang - a0) % TAU
        dentro = cobre(np.maximum(folga - d, d - (a1 - a0 - folga)) * 0.8)
        meio = (a0 + a1) / 2
        k = rng.uniform(-.012, .03)
        dx, dy = math.cos(meio) * k * N / 2, -math.sin(meio) * k * N / 2
        p = dentro * cobre(np.maximum(0.71 + n1 * .03 - R, R - 0.875 - n1 * .03))
        mv = lambda z: np.roll(z, (round(dy), round(dx)), (0, 1))  # noqa: E731,B023
        pedra, texto = np.maximum(pedra, mv(p)), np.maximum(texto, mv(texto_t * dentro))
    halo = Tela()
    t.luz(uni(anel(0.795, 0.012), anel(0.72, 0.004)), c, q, 1.0)  # a energia que segura os pedaços
    t.metal(pedra, cor3("120a1c"), cor3("6a5480"), 123, 8)
    t.luz(texto, c, q, 0.9, manchas(124, 0.55, 0.6))
    # cacos
    cacos = []
    for _ in range(54):
        g, r, s = rng.uniform(0, 360), rng.choice([rng.uniform(.895, .96), rng.uniform(.62, .69)]), rng.uniform(.008, .026)
        k = np.sort(rng.uniform(0, 360, 6))
        cacos.append([tuple(np.array(pol(r, g)) + np.array(pol(s * rng.uniform(.6, 1.1), a))) for a in k])
    t.metal(tracos([], cacos), cor3("1c1029"), cor3("a58cc4"), 125, 4)
    del halo
    return t


def dev_media():
    c, q = cor3("9a2cff"), cor3("f6e4ff")
    t = Tela()
    # três argolas inclinadas, como um giroscópio, com runas na faixa
    for i in range(3):
        g = math.radians(30 + i * 60)
        u, v = X * math.cos(g) + Y * math.sin(g), -X * math.sin(g) + Y * math.cos(g)
        el = np.hypot(u / 0.9, v / 0.34)
        # distância aproximada até a elipse
        d = (el - 1) * el / (np.hypot(u / 0.81, v / 0.1156) + 1e-4)
        frente = np.abs(d) - 0.034
        t.por(cor3("0e0618"), cobre(np.abs(d) - 0.046) * 0.9)
        t.metal(cobre(frente), cor3("160a26"), cor3("5b4180"), 131 + i, 6)
        ls = []
        for k in range(26):
            f = TAU * k / 26
            px, py = 0.9 * math.cos(f), 0.34 * math.sin(f)
            tx, ty = -0.9 * math.sin(f), 0.34 * math.cos(f)
            h = math.hypot(tx, ty)
            tx, ty = tx / h, ty / h
            for tr in RUNAS[(k * 5 + i) % len(RUNAS)]:
                pts = [(px + (x * tx * .7 + y * ty) * .021, py + (x * ty * .7 - y * tx) * .021) for x, y in tr]
                ls.append(([(a * math.cos(g) - b * math.sin(g), a * math.sin(g) + b * math.cos(g)) for a, b in pts], 0.0042))
        t.luz(uni(tracos(ls), cobre(np.abs(np.abs(d) - 0.04) - 0.0028)), c, q, 0.65)
    return t


def dev_interna():
    c, q = cor3("9a2cff"), BRANCO
    t = Tela()
    # disco de acreção em volta do buraco negro
    t.por(cor3("08000f"), np.clip((0.5 - R) / 0.03, 0, 1))
    esp = np.zeros_like(R)
    rng = np.random.default_rng(141)
    for i in range(44):
        esp = np.maximum(esp, pincelada(TAU * i / 44 + rng.uniform(-.1, .1), rng.uniform(1.2, 2.6), rng.uniform(.5, .62), rng.uniform(.1, .34),
                                        rng.uniform(.005, .02)) * rng.uniform(.45, 1))
    t.luz(esp, c, q, 0.9, np.clip(1.25 - (R - 0.5) / 0.22, 0.05, 1))
    t.luz(anel(0.5, 0.011), c, q, 1.0, np.full_like(R, 0.9))
    return t


# ------------------------------------------------------------------------------------------------ efeitos soltos (brancos)
def _alfa(m, caminho, lado):
    t = Tela()
    t.por(BRANCO, m)
    t.salvar(caminho, lado)


def _retrato(m, caminho, tam):
    """Recorta a faixa central da grade e salva no tamanho (largura, altura)."""
    w = int(N * tam[0] / tam[1])
    a = (np.clip(m[:, (N - w) // 2:(N + w) // 2], 0, 1) * 255).astype(np.uint8)
    im = Image.new("RGBA", (w, N), (255, 255, 255, 0))
    im.putalpha(Image.fromarray(a))
    im.putalpha(im.getchannel("A"))
    alfa = im.getchannel("A").resize(tam, Image.LANCZOS)
    fim = Image.new("RGBA", tam, (255, 255, 255, 255))
    fim.putalpha(alfa)
    fim.save(caminho, optimize=True)


def efeitos(p):
    rng = np.random.default_rng(200)
    # raios de luz saindo do centro (girar duas cópias em sentidos opostos dá o brilho vivo)
    m = np.zeros_like(R)
    for _ in range(46):
        g, w, r1 = rng.uniform(0, TAU), rng.uniform(.012, .075), rng.uniform(.6, 1)
        d = np.abs((A - g + math.pi) % TAU - math.pi)
        m += np.exp(-(d / w) ** 2) * np.clip(1 - R / r1, 0, 1) ** 1.3 * rng.uniform(.5, 1.1)
    _alfa(np.clip(m, 0, 1) * np.clip(R / .05, 0, 1) + np.exp(-(R / .09) ** 2) * .5, p("fx_raios"), 1024)
    # feixe vertical: miolo, corpo e fios
    fios = sum(np.exp(-((X - x + .012 * np.sin(Y * f + x * 40)) / .0035) ** 2) * .55 for x, f in zip(np.linspace(-.17, .17, 9), rng.uniform(1, 5, 9)))
    m = np.exp(-(X / .035) ** 2) + .55 * np.exp(-(X / .1) ** 2) + fios * np.exp(-(X / .13) ** 2)
    _retrato(np.clip(m, 0, 1) * np.clip((.25 - np.abs(X)) / .06, 0, 1) * np.clip((1 - np.abs(Y)) / .12, 0, 1), p("fx_feixe"), (256, 1024))
    # clarão de lente: risco horizontal comprido, vertical curto e miolo
    m = np.exp(-(np.abs(Y) / .008) ** 1.1) * np.clip(1 - np.abs(X), 0, 1) ** 1.6 + .8 * np.exp(-(np.abs(X) / .006) ** 1.1) * np.clip(1 - np.abs(Y) / .55, 0, 1) ** 2
    m += np.exp(-(R / .06) ** 2) + .5 * np.exp(-(R / .15) ** 2) + .25 * np.exp(-(np.abs(Y) / .03)) * np.clip(1 - np.abs(X) / .8, 0, 1) ** 2
    _alfa(np.clip(m, 0, 1) * np.clip((1 - R) / .1, 0, 1), p("fx_clarao"), 1024)
    # onda de choque
    m = np.exp(-((R - .88) / .012) ** 2) + .55 * np.where(R < .88, np.exp(-(.88 - R) / .09), 0) * (.55 + .6 * ruido(12, 201, 4))
    _alfa(np.clip(m, 0, 1) * np.clip((.99 - R) / .05, 0, 1), p("fx_onda"), 512)
    # faísca de quatro pontas
    _alfa(brilho_ponto(0, 0, .95) * np.clip((1 - R) / .1, 0, 1), p("fx_faisca"), 256)
    # chama: três labaredas curvas que nascem juntas (discos ao longo de uma curva: contorno liso)
    d = np.full_like(R, 9.0)
    for x0, alt_, vira, g in ((0, 1.66, .20, .235), (-.13, 1.02, -.30, .15), (.15, 1.2, .34, .14)):
        for k in np.linspace(0, 1, 130) ** 0.8 * 0.985:
            cx = x0 + vira * k ** 1.7 + .13 * math.sin(k * 5.4) * k * (1 if vira > 0 else -1)
            d = np.minimum(d, np.hypot(X - cx, Y + .68 - alt_ * k) - g * (1 - k) ** 1.05)
    f = cobre(d).astype(np.float32)
    dentro = np.clip(-d / .17, 0, 1)
    m = f * (.72 + .28 * dentro) + gaussian_filter(f, 40) * .4 * (1 - f)
    _alfa(np.clip(m, 0, 1) * np.clip((1 - R) / .06, 0, 1), p("fx_chama"), 256)
    # dois relâmpagos em pé, de cima a baixo
    for i, sem in ((1, 211), (2, 219)):
        rg = np.random.default_rng(sem)
        m = tracos(relampago((rg.uniform(-.1, .1), 1.0), (rg.uniform(-.06, .06), -.97), rg, .017, 11, .13))
        h = np.clip(m + gaussian_filter(m, 7) * .8 + gaussian_filter(m, 26) * .75, 0, 1)
        _retrato(h * np.clip((.5 - np.abs(X)) / .08, 0, 1), p(f"fx_relampago{i}"), (512, 1024))
    # quatro fragmentos de pedra (folha 2x2: usar ImageRectSize 256)
    alt = np.full((N, N), -9.0, np.float32)
    for i in range(4):
        cx, cy = (-.5, .5)[i % 2], (.5, -.5)[i // 2]
        x, y = X - cx, Y - cy
        planos = []
        for k in range(8):  # pedra = interseção de planos inclinados: dá facetas de verdade
            a = TAU * (k + rng.uniform(-.3, .3)) / 8
            planos.append((rng.uniform(.22, .38) - (x * math.cos(a) + y * math.sin(a) * .8)) * rng.uniform(.8, 1.7))
        planos.append(rng.uniform(.14, .2) + x * rng.uniform(-.25, .25) + y * rng.uniform(-.25, .25))
        h = np.min(planos, axis=0)
        alt = np.where((np.abs(x) < .49) & (np.abs(y) < .49), h, alt)
    m = cobre(-alt * .7)
    z = np.clip(alt, 0, 1) + (ruido(40, 202, 4) - .5) * .03
    gy, gx = np.gradient(z, PX)
    l = np.clip((-gx * .5 + gy * .6 * 1 + .75) / np.sqrt(gx ** 2 + gy ** 2 + 1), 0, 1)
    l = np.clip(l * 1.15 + .06 + (ruido(60, 203, 3) - .5) * .15, 0, 1)[..., None]
    t = Tela()
    t.por(cor3("1f1a22") * (1 - l) + cor3("d8c6ae") * l, m)
    t.fundo = cor3("7a6a5c")
    t.salvar(p("fx_fragmentos"), 512)


RARIDADES = ("comum", "rara", "epica", "lendaria", "mitica", "god", "dev")


def main():
    saida = sys.argv[1]
    quais = sys.argv[2:] or list(RARIDADES) + ["fx"]
    os.makedirs(saida, exist_ok=True)
    p = lambda n: os.path.join(saida, n + ".png")  # noqa: E731
    for q in quais:
        if q == "fx":
            efeitos(p)
        else:
            # "god" faz as três camadas; "god_media" só uma
            q, _, so = q.partition("_")
            for camada in ([so] if so else ESCALA):
                globals()[f"{q}_{camada}"]().salvar(p(f"{q}_{camada}"), 512 if camada == "interna" else 1024)
        print(q, "ok", flush=True)


if __name__ == "__main__":
    main()
