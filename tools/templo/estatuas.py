"""Estátuas do Templo do Olimpo.  Cada função devolve {parte: (V, T)} já em studs, frente em -Z, pé no y = 0.
"X" é o mármore; "XOuro", o metal dourado; "XEscuro", o escuro."""
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

from figura import (Campo, Figura, V3, base_de_eixo, bolinhas, caixa, capsula, elipsoide, espalhar, euler, rodar, simplificar, suave,
                    torneado, uniao, unit)

ESCALA = 0.6  # studs por unidade do MakeHuman (17,5 -> 10,5 studs)
PASSO = 0.075
menor, maior = np.minimum, np.maximum


def montar(fig, nome, marmore, ouro=None, cabelos=None, folga=1.0, lo=None, hi=None, tris=(9000, 3500), passo=PASSO, cabeca=(8000, 3000)):
    """marmore/ouro: função (campo, corpo) -> distância. O chão é a planta do pé mais baixo.
    A pele da cabeça é a própria malha do MakeHuman (a grade borraria o rosto), com os olhos entalhados; cabelo, barba e
    elmo saem de uma grade fina. Os pedaços se encavalam no pescoço."""
    chao = fig.chao()

    def campo(a, b, passo):
        c = Campo(a, b, passo)
        c.chao, c.quadril = chao, fig.junta("quadril")
        corpo = c.corpo(fig.V, fig.T) - 0.05
        if passo == PASSO:  # a pele dobrada na axila e na virilha rasga: alisa (menos na cabeça, que tem grade própria)
            liso = gaussian_filter(corpo.reshape(c.forma), 1.3).ravel()
            dedos = np.minimum(*[np.linalg.norm(c.P - fig.junta(l + "mao", True), axis=1) for l in "lr"])
            corpo = corpo + (liso - corpo) * suave(dedos, 1.1, 1.8).astype(np.float32)
        return c, corpo, fig.local("cabeca", c.P)[:, 1]

    def pes(c, m):
        for l in "lr":  # pedra embaixo do pé que não chega na base
            p = fig.V[np.linalg.norm(fig.V - (fig.junta(l + "pe") + fig.junta(l + "pe", True)) / 2, axis=1) < 1.5]
            y = p[:, 1].min() - chao
            if y > 0.12:
                q = p[p[:, 1] < p[:, 1].min() + 0.5].mean(0)
                m = uniao(m, elipsoide(c.P, (q[0], chao - 0.1, q[2]), (0.95, y + 0.2, 1.25)), 0.25)
        return m

    a, b = fig.V.min(0) - folga, fig.V.max(0) + folga
    a[1] = chao - 0.9
    a, b = np.minimum(a, lo if lo is not None else a), np.maximum(b, hi if hi is not None else b)
    # o que é cabeça: perto dela e acima do pescoço
    meio = fig.ponto("cabeca", (0, 8.4, 0.45))[0]
    junto = lambda c: np.linalg.norm(c.P - meio, axis=1)  # noqa: E731
    c, corpo, alt = campo(a, b, passo)
    fora = menor(1.95 - junto(c), alt - 6.95)  # > 0 dentro da região da cabeça
    partes = {nome: [c.malha(maior(pes(c, marmore(c, corpo)), fora), tris[0])]}
    if ouro:
        g = maior(ouro(c, corpo), fora)
        partes[nome + "Ouro"] = [c.malha(g, tris[1])] if (g < 0).any() else []
    if ouro:
        c = Campo(meio - 1.95, meio + 1.95, passo * 0.4)
        c.chao, c.quadril = chao, fig.junta("quadril")
        g = maior(ouro(c, np.full(len(c.P), 9, np.float32)), maior(junto(c) - 1.95, 6.88 - fig.local("cabeca", c.P)[:, 1]))
        if (g < 0).any():
            partes[nome + "Ouro"].append(c.malha(g, cabeca[1]))
    # "Rosto": a pele, os olhos e o cabelo (com a barba)
    c = Campo(meio - (1.75, 3.6 if cabelos else 1.75, 1.9), meio + (1.75, 1.7, 1.9), passo * 0.36)
    f = rosto(c, fig, 1.0)
    if cabelos:
        f = menor(f, cabelos(c))
    cab = partes[nome + "Rosto"] = [c.malha(f, cabeca[0] if cabelos else 700)]
    # a pele, sem o que fica por dentro da cabeça (boca, fundo dos olhos)
    y0 = fig.X0[:, 1]
    T = fig.T[(y0[fig.T] > 6.7).all(1)]
    u, T = np.unique(T, return_inverse=True)
    cab.append(simplificar(fig.V[u], T.reshape(-1, 3), 5000))
    for o, r in fig.globos:
        V, T = olho(r)
        cab.append((fig.ponto("cabeca", V + o), T))
    k = V3(-ESCALA, ESCALA, -ESCALA)  # vira 180 graus em volta do Y: a frente passa a ser -Z
    sai = {}
    for n, ms in partes.items():
        V = np.concatenate([m[0] for m in ms])
        T = np.concatenate([ms[i][1] + sum(len(m[0]) for m in ms[:i]) for i in range(len(ms))])
        sai[n] = ((V - V3(0, chao - 0.6, 0)) * k, T)
    return sai


# ---------------------------------------------------------------- pedaços
def pedra(c, rx=3.9, rz=3.1, cx=0.0, cz=0.3):
    """base oval baixa da estátua."""
    d = (np.sqrt(((c.x - cx) / rx) ** 2 + ((c.z - cz) / rz) ** 2) - 1) * min(rx, rz)
    return maior(d, np.abs(c.y - (c.chao - 0.22)) - 0.38)


def olho(r):
    """globo com a íris e a pupila entalhadas, como nas estátuas romanas."""
    c = Campo((-r * 1.05,) * 3, (r * 1.05,) * 3, r / 17)
    d = np.linalg.norm(c.P, axis=1)
    f = d - r
    a = np.hypot(c.x, c.y - r * 0.04)
    frente = c.z > 0
    f = maior(f, np.where(frente, -maior(np.abs(a - r * 0.52) - r * 0.045, r * 0.86 - d), -9))
    f = maior(f, np.where(frente, -maior(a - r * 0.24, r * 0.72 - d), -9))
    return c.malha(f, 900)


def mechas(c, fig, lista):
    """mechas de cabelo: cada uma = (pontos da curva no espaço da cabeça parada, raio na raiz, lado). Três fios juntos."""
    C, R = [], []
    for pts, raio, lado in lista:
        pts = np.asarray(pts, float)
        u = np.linspace(0, len(pts) - 1, 26)
        # curva lisa pelos pontos (Catmull-Rom)
        i = np.minimum(u.astype(int), len(pts) - 2)
        t = (u - i)[:, None]
        p = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
        a, b, d, e = p[i], p[i + 1], p[i + 2], p[i + 3]
        q = 0.5 * (2 * b + (d - a) * t + (2 * a - 5 * b + 4 * d - e) * t ** 2 + (3 * b - a - 3 * d + e) * t ** 3)
        s = u / u[-1]
        fino = raio * (0.8 + 0.45 * np.sin(np.pi * s) ** 0.8 - 0.35 * s)
        for k in (-1, 0, 1):
            C.append(q + np.outer(fino * 0.72 * k, lado))
            R.append(fino * (0.56 if k else 0.7))
    return bolinhas(c.P, fig.ponto("cabeca", np.concatenate(C)), np.concatenate(R), 0.012)


def pele(fig):
    """pontos e normais da cabeça parada."""
    X, T = fig.X0, fig.T
    N = np.zeros_like(X)
    nf = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])
    for k in range(3):
        np.add.at(N, T[:, k], nf)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    m = X[:, 1] > 6.9
    return X[m], N[m]


def espalhadas(X, N, m, passo, rng):
    P = espalhar(X[m], passo, rng)
    i = cKDTree(X).query(P)[1]
    return P, N[i]


def rosto(c, fig, grossa=1.0):
    """sobrancelhas (o resto do rosto é a malha)."""
    (o, r) = fig.globos[0]
    q = fig.local("cabeca", c.P)
    a = np.c_[np.abs(q[:, 0]), q[:, 1], q[:, 2]]
    X, _ = pele(fig)
    arv = cKDTree(X[X[:, 2] > 0.5][:, :2])
    pele_z = lambda x, y: X[X[:, 2] > 0.5][arv.query((x, y), k=6)[1], 2].max()  # noqa: E731
    pts = [(o[0] - r * 1.15, o[1] + r * 1.55), (o[0] - r * 0.1, o[1] + r * 2.0), (o[0] + r * 0.95, o[1] + r * 1.95), (o[0] + r * 1.75, o[1] + r * 1.25)]
    pts = [V3(x, y, pele_z(x, y) - 0.015) for x, y in pts]
    f = np.full(len(c.P), 9, np.float32)
    for k in range(3):
        f = uniao(f, capsula(a, pts[k], pts[k + 1], 0.055 * grossa * (1 - 0.12 * k), 0.055 * grossa * (0.88 - 0.2 * k)), 0.02)
    return f


def cabelo(c, fig, rng, compr=0.5, raio=0.1, testa=9.03):
    """mechas onduladas do redemoinho para fora, com a ponta virada."""
    X, N = pele(fig)
    y, z = X[:, 1], X[:, 2]
    m = (y > testa - 0.1 * np.abs(X[:, 0])) | ((z < 0.5) & (y > 7.5 + 0.5 * suave(z, -0.2, 0.5)))
    P, Q = espalhadas(X, N, m, raio * 2.2, rng)
    alto = V3(0, 9.35, 0.0)
    lista = []
    for p, n in zip(P, Q):
        t = p - alto + (0, -0.25, 0)
        t = unit(t - n * (t @ n) + rng.normal(0, 0.12, 3))
        l = np.cross(n, t)
        s = rng.choice((-1, 1)) * compr * 0.15
        L = compr * rng.uniform(0.85, 1.15)
        p = p - n * 0.02
        lista.append(([p, p + t * L * 0.35 + l * s + n * raio * 1.1, p + t * L * 0.75 - l * s * 0.7 + n * raio * 0.9, p + t * L + l * s * 0.9 + n * raio * 1.3], raio, l))
    # touca por baixo, para não aparecer a pele entre as mechas
    touca = bolinhas(c.P, fig.ponto("cabeca", X[m] - N[m] * 0.05), 0.12)
    return menor(mechas(c, fig, lista), touca)


def barba(c, fig, rng, compr=0.8):
    """barba em mechas onduladas que saem do queixo e das faces, e o bigode por cima do lábio."""
    X, N = pele(fig)
    x, y, z = np.abs(X[:, 0]), X[:, 1], X[:, 2]
    (o, r) = fig.globos[0]
    B = _boca(X)
    m = (z > 0.35) & (N[:, 1] < 0.6) & (y < B + 0.02 + 0.75 * suave(x, 0.35, 0.85)) & (y > 6.98) & (z > 1.1 - 0.9 * suave(x, 0.35, 0.8)) & ~((x < 0.3) & (y > B - 0.13))
    P, Q = espalhadas(X, N, m, 0.17, rng)
    lista = []
    for p, n in zip(P, Q):
        perto = 1 - suave(abs(p[0]), 0.1, 0.95)
        L = (0.3 + 0.7 * perto) * compr * rng.uniform(0.85, 1.1)
        t = unit((-0.25 * p[0], -1, 0.22 * perto))
        l = unit(np.cross(n, t))
        s = rng.choice((-1, 1)) * 0.085
        lista.append(([p - n * 0.03, p + t * L * 0.3 + n * 0.1 + l * s, p + t * L * 0.68 + n * 0.09 - l * s, p + t * L + n * 0.13 + l * s * 1.3], 0.105, l))
    zb = X[(x < 0.1) & (np.abs(y - B - 0.12) < 0.06), 2].max()
    for s in (-1, 1):
        for k in range(3):  # bigode
            h = k * 0.055
            lista.append(([(s * 0.03, B + 0.17 - h * 0.5, zb), (s * 0.18, B + 0.11 - h, zb - 0.02), (s * (0.36 + h), B - 0.04 - h, zb - 0.15), (s * (0.5 + h), B - 0.2 - h * 2, zb - 0.27)], 0.055, unit((0, 1, 0.3))))
    return mechas(c, fig, lista)


def _boca(X):
    """altura da linha da boca: a reentrância entre os dois lábios."""
    m = (np.abs(X[:, 0]) < 0.06) & (X[:, 2] > 1.3)
    ys = np.linspace(7.35, 7.75, 41)
    zs = np.array([X[m][np.argmin(np.abs(X[m][:, 1] - y)), 2] for y in ys])
    d = np.convolve(zs, np.ones(3) / 3, "same")
    return float(ys[5:-5][d[5:-5].argmin()])


def cachos_atena(c, fig):
    """cabelo repartido ao meio que sai do elmo pelas têmporas e cai em mechas pelas costas e pelos ombros."""
    X, N = pele(fig)
    lista = []
    for s in (-1, 1):
        for k in range(4):
            a = V3(s * (0.62 + 0.1 * k), 8.72 - 0.1 * k, 1.12 - 0.22 * k)
            lista.append(([a, a + (s * 0.24, -0.35, -0.12), a + (s * 0.22, -0.75, -0.3), a + (s * 0.12, -1.1, -0.5)], 0.13, unit((0.3 * s, 0, 1))))
        for k in range(4):
            a = V3(s * (0.14 + 0.24 * k), 7.9, -0.62 + 0.09 * k)
            on = 0.1 * (-1) ** k
            lista.append(([a, a + (on, -0.5, -0.22), a + (-on, -1.0, -0.28), a + (on, -1.5, -0.3), a + (0, -2.0, -0.32)], 0.19, V3(1, 0, 0)))
        a = V3(s * 0.8, 7.75, 0.2)  # um cacho pela frente do ombro
        lista.append(([a, a + (s * 0.1, -0.45, 0.2), a + (s * 0.02, -0.95, 0.55), a + (s * 0.16, -1.4, 0.95), a + (s * 0.05, -1.9, 1.15)], 0.14, V3(1, 0, 0)))
    return mechas(c, fig, lista)


def saia(c, fig, topo, fundo, r1, r2, pregas=15, amp=0.12, inclina=0.0, fase=0.0, k=1.5):
    """pano em volta das duas pernas: a cada altura, uma cápsula entre os dois eixos das pernas, com pregas."""
    def eixo(l):
        p = np.array([fig.junta(l + "coxa"), fig.junta(l + "canela"), fig.junta(l + "canela", True)])
        p[0] += (-0.5 if l == "l" else 0.5, 1.6, 0)  # na cintura o pano fecha
        return p[np.argsort(p[:, 1])]
    E, D = eixo("l"), eixo("r")
    y = c.y - inclina * c.x
    a = np.c_[np.interp(y, E[:, 1], E[:, 0]), np.interp(y, E[:, 1], E[:, 2])]
    b = np.c_[np.interp(y, D[:, 1], D[:, 0]), np.interp(y, D[:, 1], D[:, 2])]
    t0 = np.clip((topo - y) / (topo - fundo), 0, 1)
    p = np.c_[c.x, c.z]
    e = b - a
    t = np.clip(np.einsum("ij,ij->i", p - a, e) / np.maximum(np.einsum("ij,ij->i", e, e), 1e-6), 0, 1)
    d = np.linalg.norm(p - a - t[:, None] * e, axis=1)
    m = (a + b) / 2
    ang = np.arctan2(c.x - m[:, 0], c.z - m[:, 1])
    onda = np.cos(pregas * ang + fase + 0.5 * np.sin(y * 0.6))
    r = r1 + (r2 - r1) * t0 ** 0.8 + amp * (0.35 + t0) * (onda + 0.3 * np.cos(2 * pregas * ang + 1))
    return maior(d - r, maior(y - topo, fundo + 0.1 * onda * t0 - y)).astype(np.float32)


def cinto(c, corpo, y0, meia=0.2, fora=0.3, inclina=0.0, k=0):
    y = c.y - y0 - inclina * c.x
    volta = 0.05 * np.cos(8 * y / max(meia, 0.1) + 3 * c.x) if k else 0
    return maior(maior(np.abs(y) - meia, corpo - fora - volta), np.hypot(c.x - c.quadril[0], c.z - c.quadril[2]) - 2.2)


def faixa_ombro(c, fig, corpo, lado=1, larg=0.75, fora=0.28):
    """pano dobrado que cruza o peito, do ombro (lado) até o quadril do outro lado."""
    q = fig.local("peito", c.P)
    n = unit((lado * 0.80, -0.60, 0))[:2]
    d = (q[:, 0] - lado * 0.15) * n[0] + (q[:, 1] - 4.4) * n[1]
    dobra = 0.09 * np.cos(d * 11 + 0.8 * np.sin(q[:, 1]))
    f = maior(np.abs(d) - larg, corpo - fora - dobra)
    return maior(f, np.abs(q[:, 0]) - 2.45)


def capa(c, fig, compr=11, larg=(1.9, 3.0), z0=-1.05, abre=1.6):
    """capa presa nos ombros, caindo atrás em pregas."""
    q = fig.local("peito", c.P)
    x, y, z = q.T
    t = np.clip((6.35 - y) / compr, 0, 1)
    onda = np.cos(x * 4.6 + 0.8 * np.sin(y * 0.6))
    folha = z - (z0 - abre * t ** 1.3 + 0.14 * onda * (0.4 + t) + 0.18 * x ** 2 * (1 - t) * 0.9)
    w = larg[0] + (larg[1] - larg[0]) * t
    return maior(np.abs(folha) * 0.8 - 0.13, maior(np.abs(x) - w, maior(y - 6.3, 6.35 - compr - y + 0.12 * onda))).astype(np.float32)


def louros(c, fig):
    q = fig.local("cabeca", c.P)
    r = np.hypot(q[:, 0] / 1.13, (q[:, 2] - 0.52) / 1.22)
    f = np.hypot((r - 1) * 1.05, q[:, 1] - 8.83) - 0.05  # o ramo
    for s in (-1, 1):
        for k in range(8):
            a = np.radians(10 + k * 21)
            p = V3(s * 1.13 * np.sin(a), 8.83, 0.52 + 1.22 * np.cos(a))
            fora = unit((s * np.sin(a), 0, np.cos(a)))
            for sobe in (-0.8, 0.8):  # folhas aos pares, apontando para a testa
                tang = unit((-s * np.cos(a), sobe, np.sin(a)))
                R = np.c_[tang, np.cross(fora, tang), fora]
                f = menor(f, elipsoide(q, p + fora * 0.05 + tang * 0.2, (0.24, 0.1, 0.06), R))
    return f


def elmo(c, fig, atico=False, crista=True):
    """elmo coríntio (ouro): casco, protetor do nariz, faces e a crista."""
    q = fig.local("cabeca", c.P)
    x, y, z = q.T
    casco = elipsoide(q, (0, 8.5, 0.42), (1.12, 1.18, 1.34))
    baixo = (np.sqrt((x / 1.1) ** 2 + ((z - 0.42) / 1.32) ** 2) - 1) * 1.1
    fora = uniao(casco, maior(maior(baixo, y - 8.5), 7.05 + 0.35 * suave(-z, -0.6, 0.3) - y), 0.05)
    olho = maior(elipsoide(np.c_[np.abs(x), y, z], (0.36, 8.24, 1.6), (0.31, 0.15, 0.9)), 0.9 - z)
    fenda = maior(maior(np.abs(x) - 0.12, y - 8.0), 0.9 - z)
    f = maior(fora, -menor(olho, fenda))
    if atico:  # só o casco com a testeira: o rosto aparece (Atena)
        f = maior(casco, 8.72 - 1.2 * suave(-z, -0.75, 0.15) - y)
        teste = maior(np.abs(casco - 0.06) - 0.1, np.abs(y - 8.86 - 0.35 * np.exp(-(x / 0.45) ** 2)) - 0.18)
        f = menor(f, maior(teste, 0.6 - z))
        fora = casco
    f = menor(f, maior(np.abs(fora) - 0.06, np.abs(y - 8.62 - 0.12 * np.abs(x)) - 0.05))
    if crista:
        ang = np.arctan2(z - 0.42, y - 8.3)
        r = np.hypot(z - 0.42, y - 8.3)
        pelo = maior(np.abs(x) - 0.13 - 0.03 * np.cos(ang * 40), maior(np.abs(r - 1.62) - 0.42 - 0.12 * np.cos(ang), np.abs(ang + 0.55) - 1.6))
        f = menor(f, pelo)
    return f


def escudo(c, centro, normal, r=2.6, grosso=0.12, emblema=None):
    n = unit(normal)
    hor = unit(np.cross((0, 1, 0), n))
    q = (c.P - centro) @ np.c_[hor, n, np.cross(n, hor)]
    d = np.hypot(q[:, 0], q[:, 2])
    h = q[:, 1] - 0.55 * (1 - (d / r) ** 2)
    f = maior(np.abs(h) - grosso, d - r)
    aro = np.hypot(d - r * 0.93, q[:, 1] - 0.08) - 0.17
    f = menor(f, aro)
    if emblema is not None:
        f = menor(f, maior(np.abs(h - grosso) - 0.2, emblema(q[:, 0], q[:, 2])))
    return f.astype(np.float32)


def lanca(c, p, d, atras, frente, r=0.13):
    d = unit(d)
    ponta = p + d * frente
    f = capsula(c.P, p - d * atras, ponta, r)
    q = (c.P - ponta) @ base_de_eixo(d)
    folha = maior(np.abs(q[:, 0]) * 1.0 + np.abs(q[:, 2]) * 2.2 - 0.36 * np.clip(1.25 - q[:, 1], 0, 1.4) / 1.25, -q[:, 1] - 0.15) * 0.4
    return menor(f, maior(folha, q[:, 1] - 1.3))


def raio(c, p, d, L=3.1, plano=None):
    """o raio de Zeus: um feixe torcido com três pontas de cada lado."""
    R = base_de_eixo(d)
    q = (c.P - p) @ R
    f = capsula(q, (0, -0.7, 0), (0, 0.7, 0), 0.24)
    for s in (-1, 1):
        for k in range(3):
            a = k * 2 * np.pi / 3 + 0.5
            u = V3(np.cos(a), 0, np.sin(a))
            pts = [V3(0, s * 0.6, 0), u * 0.8 + (0, s * 1.25, 0), u * 0.72 + (0, s * 2.1, 0), u * 0.12 + (0, s * L, 0)]
            for i, (r1, r2) in enumerate(((0.17, 0.2), (0.2, 0.18), (0.18, 0.05))):
                f = menor(f, capsula(q, pts[i], pts[i + 1], r1, r2))
        f = menor(f, capsula(q, (0, s * 0.5, 0), (0, s * (L + 0.7), 0), 0.24, 0.05))
        f = menor(f, elipsoide(q, (0, s * 0.72, 0), (0.42, 0.14, 0.42)))
    return f


# ---------------------------------------------------------------- estátuas
def zeus():
    rng = np.random.default_rng(1)
    d = unit((0.8, 0.42, 0.75))
    f = Figura({"quadril": (0, -8, 0), "ventre": (0, -4, 2), "peito": (-4, -12, 4), "cabeca": (0, 28, 0),
                "rclavicula": (-1, 0.35, -0.15), "rbraco": (-0.9, 0.42, -0.35), "rante": (0.05, 1, 0.12),
                "lbraco": (0.92, 0.05, 0.5), "lante": (0.8, 0.12, 0.75), "lmao": (0.8, 0.0, 0.7),
                "lcoxa": (0.16, -1, 0.36), "lcanela": (0.08, -1, -0.12), "rcoxa": (-0.22, -1, -0.1), "rcanela": (-0.1, -1, -0.28)},
               haste={"r": d})
    p = f.pega("r")

    def m(c, b):
        h = f.junta("quadril")[1]
        s = b
        s = uniao(s, saia(c, f, h + 0.9, h - 6.2, 1.05, 1.35, 13, 0.17, 0.10), 0.06)
        s = uniao(s, cinto(c, b, h + 1.0, 0.36, 0.42, 0.10, 1), 0.08)
        s = uniao(s, faixa_ombro(c, f, b, 1, 0.8, 0.26), 0.05)
        return uniao(s, pedra(c), 0.05)
    return montar(f, "Zeus", m, lambda c, b: menor(raio(c, p, d), louros(c, f)), lo=p - 4.2, hi=p + 4.2,
                  cabelos=lambda c: menor(cabelo(c, f, rng, 0.8, 0.13), barba(c, f, rng, 1.0)))


def poseidon():
    rng = np.random.default_rng(2)
    f = Figura({"ventre": (0, 3, -3), "peito": (-3, 6, -3), "cabeca": (4, -16, 0),
                "rclavicula": (-1, 0.2, 0.0), "rbraco": (-1, 0.12, 0.2), "rante": (-0.28, 0.72, 0.75),
                "lbraco": (0.8, -0.8, -0.1), "lante": (0.35, -0.55, 0.8), "lmao": (0.1, -0.35, 1),
                "lcoxa": (0.26, -1, 0.42), "lcanela": (0.1, -1, -0.3), "rcoxa": (-0.12, -1, 0.02), "rcanela": (-0.05, -1, -0.12)},
               haste={"r": (0.02, 1, 0.0)}, dedos=0.45)
    p = f.pega("r")
    chao = f.chao()

    def m(c, b):
        h = f.junta("quadril")[1]
        s = b
        s = uniao(s, saia(c, f, h + 0.7, h - 4.2, 1.05, 1.3, 12, 0.18, -0.16, 1.0), 0.06)
        s = uniao(s, cinto(c, b, h + 0.8, 0.4, 0.45, -0.16, 1), 0.08)
        # ondas em volta da base
        a = np.arctan2(c.x, c.z)
        r = np.hypot(c.x / 3.6, (c.z - 0.3) / 3.1)
        onda = maior(np.abs(r - 0.95) * 3.2 - 0.42, c.y - chao - 0.25 - 0.45 * np.cos(a * 7) - 0.3 * (r - 0.95) * 3)
        onda = maior(onda, chao - 0.55 - c.y)
        return uniao(uniao(s, pedra(c, 3.6, 3.1), 0.05), onda * 0.7, 0.12)

    def o(c, b):
        topo = p + V3(0.1, 6.6, 0)
        g = capsula(c.P, V3(p[0], chao, p[2]), topo, 0.15)
        g = menor(g, capsula(c.P, topo - V3(1.05, 0.5, 0), topo + V3(1.05, -0.5, 0), 0.17))
        for x, y in ((-1.05, 1.7), (0, 2.2), (1.05, 1.7)):
            a = topo + V3(x, -0.5, 0)
            g = menor(g, capsula(c.P, a, topo + V3(x, y, 0), 0.16, 0.1))
            q = c.P - (topo + V3(x, y, 0))
            g = menor(g, maior(np.abs(q[:, 0]) + np.abs(q[:, 2]) * 2 - 0.4 * np.clip(0.75 - q[:, 1], 0, 1.05), -0.3 - q[:, 1]) * 0.5)
        q = f.local("cabeca", c.P)
        r = np.hypot(q[:, 0] / 1.08, (q[:, 2] - 0.45) / 1.26)
        a = np.arctan2(q[:, 0], q[:, 2] - 0.45)
        coroa = maior(np.abs(r - 1.03) - 0.07, np.abs(q[:, 1] - 8.95 - 0.16 * np.abs(np.cos(a * 4.5))) - 0.2 - 0.16 * np.abs(np.cos(a * 4.5)))
        return menor(g, coroa)
    return montar(f, "Poseidon", m, o, lo=p - V3(1.8, 1, 1), hi=p + V3(1.8, 9.6, 1),
                  cabelos=lambda c: menor(cabelo(c, f, rng, 0.65, 0.13), barba(c, f, rng, 1.5)))


def atena():
    rng = np.random.default_rng(3)
    f = Figura({"ventre": (0, 0, 2), "peito": (0, 0, -3), "cabeca": (2, 14, 0),
                "rclavicula": (-1, 0.15, 0), "rbraco": (-1, -0.12, 0.25), "rante": (-0.25, 0.8, 0.6),
                "lbraco": (0.42, -1, 0.05), "lante": (0.35, -0.9, 0.4), "lmao": (0.3, -1, 0.3),
                "lcoxa": (0.12, -1, 0.3), "lcanela": (0.05, -1, -0.22), "rcoxa": (-0.08, -1, 0), "rcanela": (0, -1, -0.05)},
               haste={"r": (0, 1, 0.02)}, musculo=-0.5, largura=0.8, dedos=0.5, mulher=True)
    p, chao = f.pega("r"), f.chao()
    mao = f.junta("lmao", True)

    def m(c, b):
        q = f.local("peito", c.P)
        busto = menor(elipsoide(q, (0.68, 4.15, 0.95), (0.66, 0.62, 0.62)), elipsoide(q, (-0.68, 4.15, 0.95), (0.66, 0.62, 0.62)))
        s = b
        torso = maior(b - 0.16 - 0.06 * np.cos(q[:, 0] * 9 + 0.5 * np.sin(q[:, 1] * 2)), maior(np.abs(q[:, 1] - 3.3) - 2.6, np.abs(q[:, 0]) - 1.75))
        s = uniao(uniao(s, torso, 0.05), busto - 0.05 * np.cos(q[:, 0] * 9), 0.22)
        h = f.junta("quadril")[1]
        s = uniao(s, saia(c, f, h + 2.0, chao + 0.15, 0.8, 1.1, 14, 0.2), 0.12)
        s = uniao(s, saia(c, f, h + 1.9, h - 1.6, 0.95, 1.12, 13, 0.16, 0.0, 1.0), 0.05)  # apoptigma: a dobra de cima
        return uniao(s, pedra(c, 3.6, 2.8, 0.4), 0.05)

    def o(c, b):
        g = lanca(c, p, (0, 1, 0.02), p[1] - chao, 6.6)
        g = menor(g, elmo(c, f, True))

        def gorgona(x, z):  # rosto redondo no meio e raios
            r, a = np.hypot(x, z), np.arctan2(x, z)
            return menor(r - 0.7, maior(np.abs(r - 1.35) - 0.45, np.abs(np.sin(a * 6)) * r - 0.22))
        g = menor(g, escudo(c, V3(mao[0] + 0.25, chao + 3.0, mao[2] + 0.5), (0.45, 0.1, 1), 2.85, emblema=gorgona))
        q = f.local("peito", c.P)  # égide: gola de escamas nos ombros
        r = np.hypot(q[:, 0], (q[:, 1] - 6.1) * 1.0)
        esc = 0.04 * np.cos(r * 13) * np.cos(np.arctan2(q[:, 0], 6.1 - q[:, 1]) * 16)
        egide = maior(b - 0.34 - esc, maior(maior(r - 1.95, q[:, 1] - 6.75), maior(0.75 - r, np.abs(q[:, 0]) - 1.7)))
        h = f.junta("quadril")[1]
        return menor(menor(g, egide), maior(np.abs(c.y - h - 1.95) - 0.16, saia(c, f, h + 3, h, 0.92, 0.92, 1, 0.0)))
    return montar(f, "Atena", m, o, folga=1.3, hi=V3(mao[0] + 3.6, p[1] + 8.4, 4), lo=V3(p[0] - 1, chao - 0.9, -3),
                  cabelos=lambda c: cachos_atena(c, f))


def hoplita():
    f = Figura({"cabeca": (3, 0, 0), "peito": (-3, 0, 0),
                "rclavicula": (-1, 0.1, 0), "rbraco": (-0.75, -0.75, 0.1), "rante": (-0.4, 0.05, 1),
                "lbraco": (0.5, -0.85, 0.45), "lante": (-0.25, 0.12, 1),
                "lcoxa": (0.26, -1, 0.12), "lcanela": (0.12, -1, -0.12), "rcoxa": (-0.26, -1, 0), "rcanela": (-0.12, -1, -0.12)},
               haste={"r": (0, 1, 0), "l": (0.3, 1, 0)})
    p, chao, e = f.pega("r"), f.chao(), f.pega("l")

    def m(c, b):
        h = f.junta("quadril")[1]
        s = uniao(b, capa(c, f, 11.5), 0.08)
        # pteruges: o saiote de tiras
        a = np.arctan2(c.x, c.z)
        for k, (y1, y2, r1, r2) in enumerate(((h + 0.8, h - 2.2, 1.2, 1.5), (h + 0.8, h - 1.3, 1.3, 1.64))):
            t = saia(c, f, y1, y2, r1, r2, 1, 0.0)
            s = uniao(s, maior(t, 0.11 - np.abs(np.sin(a * 9 + k * 1.57)) * 0.7), 0.03)
        # couraça lisa por cima do peito, com os músculos aparecendo
        q = f.local("peito", c.P)
        s = uniao(s, maior(b - 0.17, maior(np.abs(q[:, 1] - 3.8) - 2.15, np.abs(q[:, 0]) - 1.85)), 0.03)
        return uniao(s, pedra(c, 3.7, 3.0), 0.05)

    def o(c, b):
        g = menor(elmo(c, f), lanca(c, p, (0, 1, 0), p[1] - chao, 7.6))

        def lam(x, z):  # o lambda dos espartanos
            y = z
            return maior(np.abs(np.abs(x) - (1.35 - y) * 0.52) - 0.24, np.abs(y) - 1.35)
        q = V3(e[0] + 0.1, e[1] + 0.1, e[2] + 0.45)
        g = menor(g, escudo(c, q, (0.12, 0.0, 1), 2.75, emblema=lam))
        h = f.junta("quadril")[1]
        g = menor(g, maior(np.abs(c.y - h - 0.85) - 0.2, saia(c, f, h + 3, h - 1, 1.42, 1.42, 1, 0.0)))
        for l in "lr":  # grevas
            j, t = f.junta(l + "canela"), f.junta(l + "canela", True)
            g = menor(g, maior(b - 0.12, maior(np.abs((c.y - (j[1] + t[1]) / 2)) - 1.75, np.abs(c.x - (j[0] + t[0]) / 2) - 1.1)))
        return g
    return montar(f, "Hoplita", m, o, hi=V3(5.8, p[1] + 9.4, e[2] + 1.6), lo=V3(p[0] - 1, chao - 0.9, -4), tris=(8500, 4500))


def discobolo():
    rng = np.random.default_rng(5)
    f = Figura({"quadril": (42, -18, 0), "ventre": (12, -18, 0), "peito": (10, -28, 6), "pescoco": (-10, -14, 0), "cabeca": (-6, -26, 0),
                "rclavicula": (-1, 0.5, -0.4), "rbraco": (-0.75, 0.42, -0.75), "rante": (-0.5, 0.45, -0.8),
                "lbraco": (0.15, -0.95, 0.5), "lante": (-0.5, -0.85, 0.25), "lmao": (-0.6, -0.8, 0.1),
                "rcoxa": (-0.16, -0.72, 0.78), "rcanela": (-0.02, -1, -0.62), "rpe": (0, -0.25, 1),
                "lcoxa": (0.2, -0.95, 0.38), "lcanela": (0.2, -0.5, -0.95), "lpe": (0.1, -0.95, -0.3)}, dedos=0.3)
    mao = f.junta("rmao", True)
    n = unit(np.cross(f.R["rmao"] @ unit(f.J0["r-finger-2-1"] - f.J0["r-finger-5-1"]), unit(mao - f.junta("rmao"))))

    def m(c, b):
        s = b
        h = f.junta("quadril")
        # tanga curta: o corpo engrossado entre a cintura e o meio da coxa
        q = f.local("quadril", c.P)
        s = uniao(s, maior(b - 0.17 - 0.05 * np.cos(q[:, 0] * 9 + q[:, 1] * 3), np.abs(q[:, 1] - 0.75) - 1.35), 0.04)
        # tronco de árvore de apoio atrás da perna
        t = f.junta("rcoxa") * 0.55 + f.junta("rcanela") * 0.45
        chao = c.chao
        a = V3(t[0] - 0.2, chao, h[2] - 0.7)
        tronco = capsula(c.P, a, V3(t[0], t[1] - 0.2, t[2] - 0.8), 0.85, 0.6) - 0.06 * np.cos(np.arctan2(c.x - a[0], c.z - a[2]) * 7 + c.y)
        s = uniao(s, tronco, 0.1)
        meio = (f.V.min(0) + f.V.max(0)) / 2
        return uniao(s, pedra(c, 3.1, 4.9, 0, meio[2] - 0.2), 0.05)

    def o(c, b):
        R = base_de_eixo(n)
        q = (c.P - (mao + unit(mao - f.junta("rmao")) * 0.75 + n * 0.28)) @ R
        r = np.hypot(q[:, 0], q[:, 2])
        disco = maior(r - 1.45, np.abs(q[:, 1]) - 0.3 * np.sqrt(np.clip(1 - (r / 1.6) ** 2, 0, 1)) - 0.03)
        return menor(disco, louros(c, f))
    return montar(f, "Discobolo", m, o, folga=2.6, tris=(9000, 1200),
                  cabelos=lambda c: cabelo(c, f, rng, 0.45, 0.12))


def hercules():
    rng = np.random.default_rng(6)
    f = Figura({"ventre": (4, 0, 4), "peito": (6, 4, 4), "pescoco": (6, 0, 0), "cabeca": (8, 14, 0),
                "rclavicula": (-1, 0.05, 0), "rbraco": (-0.55, -0.95, 0.25), "rante": (-0.3, -0.85, 0.5),
                "lbraco": (0.7, -0.75, -0.15), "lante": (-0.15, -0.3, 1), "lcoxa": (0.3, -1, 0.42), "lcanela": (0.15, -1, -0.3),
                "rcoxa": (-0.12, -1, 0.04), "rcanela": (-0.06, -1, -0.1)},
               haste={"r": (0.2, 1, -0.25)}, punho="l")
    p, chao = f.pega("r"), f.chao()
    fim = V3(p[0] - 0.75, chao + 0.5, p[2] + 1.0)

    def m(c, b):
        h = f.junta("quadril")[1]
        s = b
        # pele do leão: na cintura, no ombro e a cauda de pano caindo do braço esquerdo
        pelo = 0.06 * np.cos(c.x * 9 + 2 * np.sin(c.y * 4)) * np.cos(c.y * 6)
        s = uniao(s, saia(c, f, h + 0.6, h - 3.0, 1.05, 1.25, 9, 0.2, 0.14, 0.5) - pelo * 0.8, 0.06)
        s = uniao(s, faixa_ombro(c, f, b, 1, 0.55, 0.3) - pelo * 0.5, 0.05)
        e = f.junta("lante", True)
        cot = f.junta("lante")
        x = np.clip((c.z - cot[2]) / (e[2] - cot[2]), 0, 1)
        pano = maior(np.abs(c.x - (cot[0] + (e[0] - cot[0]) * x) - 0.15 * np.cos(c.z * 5)) - 0.4 + 0.1 * np.cos(c.z * 9),
                     maior(np.abs(c.z - (cot[2] + e[2]) / 2 - 0.12 * np.cos(c.y * 2)) - 0.95 + 0.05 * (cot[1] - c.y), maior(c.y - cot[1] - 0.45, cot[1] - 6.6 - c.y + 0.5 * np.cos(c.z * 4))))
        s = uniao(s, pano * 0.8 - pelo * 0.7, 0.1)
        # clava com nós
        u = unit(p - fim)
        clava = capsula(c.P, fim, p + u * 1.1, 0.72, 0.24)
        R = base_de_eixo(u)
        nos = np.array([fim + u * (0.5 + 0.75 * k) + R @ V3(np.cos(k * 2.2), 0, np.sin(k * 2.2)) * (0.68 - 0.05 * k) for k in range(7)])
        s = uniao(s, uniao(clava, bolinhas(c.P, nos, 0.24), 0.12), 0.03)
        return uniao(s, pedra(c, 4.4, 3.0, -0.8, 0.6), 0.05)
    return montar(f, "Hercules", m, lambda c, b: louros(c, f), lo=fim - V3(1, 1.3, 1), hi=V3(3, p[1], fim[2] + 1.2), tris=(10000, 300),
                  cabelos=lambda c: menor(cabelo(c, f, rng, 0.5, 0.13), barba(c, f, rng, 0.6)))


def atlas():
    """ajoelhado num joelho, segurando o mundo nos ombros."""
    rng = np.random.default_rng(7)
    f = Figura({"quadril": (14, 0, 0), "ventre": (10, 0, 0), "peito": (12, 0, 0), "pescoco": (2, 0, 0), "cabeca": (-16, 12, 0),
                "rclavicula": (-0.9, 0.6, 0), "rbraco": (-0.95, 0.55, 0.2), "rante": (0.22, 1, -0.25), "rmao": (0.5, 1, -0.5),
                "lclavicula": (0.9, 0.6, 0), "lbraco": (0.95, 0.55, 0.2), "lante": (-0.22, 1, -0.25), "lmao": (-0.5, 1, -0.5),
                "lcoxa": (0.32, 0.02, 1), "lcanela": (0.05, -1, -0.12), "lpe": (0, -0.12, 1),
                "rcoxa": (-0.3, -1, 0.22), "rcanela": (-0.05, 0.2, -1), "rpe": (0, -1, -0.5)}, dedos=0.25)
    centro = f.junta("cabeca") + V3(0, 3.6, -1.95)
    R = 3.05

    def m(c, b):
        s = b
        q = f.local("quadril", c.P)
        s = uniao(s, maior(b - 0.2 - 0.07 * np.cos(q[:, 0] * 8 + q[:, 1] * 2), np.abs(q[:, 1] - 0.6) - 1.7), 0.05)
        j = (f.junta("lcoxa") + f.junta("rcoxa")) / 2  # pano caindo entre as pernas
        y = j[1] - c.y
        pano = maior(np.abs(c.z - j[2] - 1.0 - 0.1 * np.cos(c.x * 8)) - 0.22, maior(np.abs(c.x - j[0]) - 0.95, np.abs(y - 1.4) - 2.0))
        s = uniao(s, pano * 0.85, 0.12)
        meio = (f.V.min(0) + f.V.max(0)) / 2
        return uniao(s, pedra(c, 3.4, 4.3, 0, meio[2]), 0.05)

    def o(c, b):
        q = (c.P - centro) @ euler(0, 0, 22)
        r = np.linalg.norm(q, axis=1)
        lat, lon = np.arcsin(np.clip(q[:, 1] / np.maximum(r, 1e-6), -1, 1)), np.arctan2(q[:, 0], q[:, 2])
        aneis = menor(np.abs(np.sin(lon * 4)) * np.cos(lat) / 4 * R, np.abs(np.sin(lat * 4 + 1e-3)) / 4 * R)
        g = r - R - 0.1 * (aneis < 0.13)
        zod = maior(np.abs(q[:, 1] * 0.92 + q[:, 0] * 0.39) - 0.38, np.abs(r - R - 0.1) - 0.13)  # a faixa do zodíaco
        return menor(g, zod)
    return montar(f, "Atlas", m, o, folga=0.9, lo=centro - R - 0.6, hi=centro + R + 0.6, tris=(9000, 8000),
                  cabelos=lambda c: menor(cabelo(c, f, rng, 0.6, 0.14), barba(c, f, rng, 0.9)))


ESTATUAS = dict(zeus=zeus, poseidon=poseidon, atena=atena, hoplita=hoplita, discobolo=discobolo, hercules=hercules, atlas=atlas)

if __name__ == "__main__":  # python estatuas.py pasta nomes...: prévias em .npz
    import os
    import sys
    pasta, nomes = sys.argv[1], sys.argv[2:] or list(ESTATUAS)
    for n in nomes:
        r = ESTATUAS[n]()
        np.savez(os.path.join(pasta, n + ".npz"), **{f"{k}|{a}": x for k, (V, T) in r.items() for a, x in (("V", V), ("T", T))})
        print(n, {k: (len(T), (V.max(0) - V.min(0)).round(1).tolist()) for k, (V, T) in r.items()}, flush=True)
