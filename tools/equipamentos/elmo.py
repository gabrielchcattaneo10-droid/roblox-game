"""Elmo de guerra espartano (referência do usuário: o elmo escuro de "A Odisseia"), no espaço da Head (studs)."""
from comum import *

# a luz do ginásio é bem laranja e sem muito reflexo: aço claro e azulado, metal não total, para não virar preto
ACO = rgb(82, 90, 106)
ACO_CLARO = rgb(112, 120, 138)
CRINA = rgb(22, 22, 26)

ABERTURA = [(0, 0.06), (0.07, 0.075), (0.15, 0.115), (0.30, 0.185), (0.44, 0.20), (0.50, 0.14), (0.44, 0.03), (0.30, -0.065),
            (0.18, -0.12), (0.145, -0.24), (0.115, -0.45), (0.085, -0.66), (0.06, -1.3), (0, -1.3)]
NARIZ = [(0, 0.3), (0.10, 0.2), (0.062, 0.06), (0.042, -0.06), (0.05, -0.18), (0.078, -0.28), (0.045, -0.345), (0, -0.37)]


def _superficie(X, Y, Z):
    s = np.clip(-Y / 0.9, 0, 1.1)
    frente = suave(-Z, -0.2, 0.35)
    a = 0.68 - 0.06 * s * frente + 0.10 * s ** 2 * (1 - frente)
    b = np.where(Z < 0, 0.70 + 0.07 * s, 0.70 + 0.20 * s ** 2)
    ro = (np.abs(X / a) ** 2.3 + np.abs(Z / b) ** 2.3) ** (1 / 2.3)
    h = np.maximum(Y - 0.02, 0) / 0.76
    q = (ro ** 2.5 + h ** 2.5) ** (1 / 2.5)
    return (q - 1) * 0.68


def _beirada(a):
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator([0, 0.12, 0.45, 0.85, 1.2, 1.5, 1.8, 2.3, 3.2], [-0.93, -0.92, -0.80, -0.64, -0.47, -0.40, -0.45, -0.60, -0.62])(a)


def elmo(passo=0.0085):
    g = Grade((-0.95, -1.02, -0.95), (0.95, 1.06, 1.05), passo)
    X, Y, Z = g.X, g.Y, g.Z
    th = np.arctan2(X, -Z)
    a = np.abs(th)
    base = _superficie(X, Y, Z)
    ybot = _beirada(a).astype(np.float32)
    ab = np.maximum(poligono(np.abs(X[:, :, 0]), Y[:, :, 0], ABERTURA) - 0.012, -(poligono(np.abs(X[:, :, 0]), Y[:, :, 0], NARIZ) - 0.008))
    ab = np.maximum(ab[:, :, None], Z + 0.1).astype(np.float32)
    corte = ybot - Y
    borda = np.minimum(ab, -corte)  # distância até a borda mais perto (positiva no metal)
    perto = (np.abs(base) < 0.12)
    P = np.c_[X[perto], Y[perto], Z[perto]]
    x2, y2, fr = np.abs(P[:, 0]), P[:, 1], suave(-P[:, 2], 0.05, 0.25)
    h = np.zeros(len(P))
    # sobrancelhas: uma lâmina grossa de quina viva que nasce no nariz e sobe para a têmpora
    d = dist_curva(np.c_[x2, y2], curva([(0, 0.135), (0.10, 0.165), (0.28, 0.265), (0.46, 0.285), (0.60, 0.20), (0.67, 0.04)]))
    h += 0.065 * np.clip(1 - d / 0.062, 0, 1) ** 0.8 * fr
    # segunda lâmina, mais fina, por cima, e o bico no meio da testa
    d = dist_curva(np.c_[x2, y2], curva([(0, 0.33), (0.12, 0.31), (0.30, 0.375), (0.48, 0.39), (0.62, 0.31), (0.69, 0.16)]))
    h += 0.032 * np.clip(1 - d / 0.03, 0, 1) ** 0.7 * fr
    h *= 1 - 0.9 * suave(x2, 0.58, 0.67)
    # rosácea na têmpora, onde as lâminas morrem (a dobradiça das faces)
    ut, vt = np.abs(np.arctan2(P[:, 0], -P[:, 2])) * 0.68 - 0.93, y2 - 0.08
    rt, at = np.hypot(ut, vt), np.arctan2(vt, ut)
    petala = 0.105 * (0.62 + 0.38 * np.abs(np.cos(at * 4)) ** 0.6)
    ros = 0.03 * np.clip((petala - rt) / 0.035, 0, 1) ** 0.6 + 0.03 * np.clip(1 - (rt / 0.036) ** 2, 0, 1) ** 0.5
    ros += 0.034 * np.exp(-((rt - 0.128) / 0.011) ** 2)
    h = np.where(rt < 0.15, np.maximum(ros, 0), h)
    # quina do protetor do nariz e das maçãs do rosto
    h += 0.03 * np.clip(1 - x2 / 0.05, 0, 1) * (y2 < 0.14) * (y2 > -0.36) * fr
    d = dist_curva(np.c_[x2, y2], curva([(0.60, 0.02), (0.46, -0.16), (0.36, -0.36), (0.27, -0.62), (0.14, -0.88)]))
    h += 0.04 * np.clip(1 - d / 0.10, 0, 1) ** 1.2 * fr
    # moldura em volta das aberturas e da beirada: friso alto, sulco e um fio
    bd = borda[perto]
    h += 0.026 * suave(0.060 - bd, 0, 0.01) - 0.012 * np.exp(-((bd - 0.072) / 0.008) ** 2) + 0.010 * np.exp(-((bd - 0.092) / 0.008) ** 2)
    # gravuras no casco: raios finos saindo da crista e uma grega na faixa de trás
    ang = np.arctan2(P[:, 0], np.maximum(P[:, 1] + 0.1, 0.01))
    lado = (np.abs(ang) > 0.42) & (np.abs(ang) < 1.25) & (P[:, 2] > -0.25)
    for k in (0.42, 0.47, 1.2, 1.25):
        h -= 0.012 * np.exp(-((np.abs(ang) - k) / 0.012) ** 2) * (P[:, 1] > 0.1)
    u = np.arctan2(P[:, 2], np.hypot(P[:, 0], P[:, 1] + 0.1)) * 0.72
    v = (np.abs(ang) - 0.835) * 0.72
    h += 0.013 * grega(u, v / 0.36, 0.30) * lado * (P[:, 1] > 0.12)
    # martelado bem leve
    h += 0.0035 * ruido(P, 0.07, 2, 3)
    fora = base.copy()
    fora[perto] -= h
    metal = np.maximum(np.maximum(np.maximum(fora, -(base + 0.05)), corte), -ab)
    V, T = g.malha(metal, SEM_LIMITE)
    saida = [pintar(V, T, ACO, 0.36, 0.65, quina=0.7, sulco=0.6, mancha=0.16, tam=0.25)]
    lim = {"Elmo": (V, T, 11000)}

    # rebites na moldura das faces
    c = []
    for s in (1, -1):
        for p in curva([(0.21, -0.17), (0.18, -0.30), (0.155, -0.46), (0.125, -0.66)], 5):
            c.append((s * p[0], p[1]))
        for p in curva([(0.30, -0.86 + 0.10), (0.46, -0.665)], 3):
            c.append((s * p[0], p[1]))
    c = np.array([(x, y, _achar_z(x, y)) for x, y in c])
    P = np.c_[X.ravel(), Y.ravel(), Z.ravel()]
    reb = esferas(P, c, 0.024).reshape(X.shape).astype(np.float32)

    # suporte da crista: quilha de aço em degraus, com costelas e a ponta enrolada na testa
    phi = np.arctan2(-Z, Y + 0.05)  # 0 = topo, + = testa, - = nuca
    dentro = np.maximum(phi - 0.98, -1.95 - phi) * 0.7
    cost = 0.014 * (np.sin(phi * 34) > 0.2)
    alt = 0.17 * np.clip(1 - np.maximum(phi - 0.55, 0) / 0.9, 0.5, 1)
    q1 = np.maximum(np.maximum(np.abs(X) - 0.115, casca(base, 0.02, 0.055)), dentro)
    q2 = np.maximum(np.maximum(np.abs(X) - 0.075 - cost, casca(base, 0.02, alt - 0.03)), dentro + 0.02)
    q3 = np.maximum(np.maximum(np.abs(X) - 0.10, np.abs(base - alt) - 0.026), dentro)
    voluta = np.maximum(np.hypot(Y - 0.49, Z + 0.60) - 0.085, np.abs(X) - 0.12)
    voluta = np.maximum(voluta, -np.maximum(np.abs(np.hypot(Y - 0.49, Z + 0.60) - 0.05) - 0.010, 0.10 - np.abs(X)))
    sup = np.minimum(np.minimum(np.minimum(q1, q2), np.minimum(q3, voluta)), reb)
    V2, T2 = g.malha(np.maximum(sup, -(base + 0.03)), SEM_LIMITE)
    saida.append(pintar(V2, T2, ACO_CLARO, 0.3, 0.65, quina=0.6, sulco=0.7, mancha=0.12))
    lim["Suporte"] = (V2, T2, 4600)
    baixa = [simplificar(V, T, n) for V, T, n in lim.values()]
    return juntar(*saida), baixa


def grega(u, v, periodo):
    """meandro grego: 1 no traço, 0 fora; v de -0.5 a 0.5 na altura da faixa."""
    x = np.mod(u / periodo, 1) * 7
    y = (v + 0.5) * 7
    i, j = np.floor(x), np.floor(y)
    desenho = np.array([[1, 1, 1, 1, 1, 1, 1], [0, 0, 0, 0, 0, 0, 1], [0, 1, 1, 1, 1, 0, 1], [0, 1, 0, 0, 1, 0, 1],
                        [0, 1, 0, 1, 1, 0, 1], [0, 1, 0, 0, 0, 0, 1], [1, 1, 1, 1, 1, 1, 1]])[::-1]
    ok = (j >= 0) & (j < 7)
    return np.where(ok, desenho[np.clip(j, 0, 6).astype(int), np.clip(i, 0, 6).astype(int)], 0)


def _achar_z(x, y):
    z = np.linspace(-1, -0.2, 1600)
    f = _superficie(np.full_like(z, x), np.full_like(z, y), z)
    return z[np.argmin(np.abs(f - 0.03))]


def crista(semente=5):
    """crina preta curta e espetada: fios grossos em leque, em cinco fileiras."""
    rng = np.random.default_rng(semente)
    raiz, dire, nor, com = [], [], [], []
    for fila in np.linspace(-1, 1, 5):
        for phi in np.arange(-1.9, 0.93, 0.052):
            phi = phi + rng.uniform(-0.02, 0.02)
            r = 0.2
            for r in np.linspace(0.5, 1.4, 400):  # topo do suporte nesse ângulo
                if _superficie(np.array(0.0), np.array(r * math.cos(phi) - 0.05), np.array(-r * math.sin(phi))) > 0.13:
                    break
            e = np.array([0, math.cos(phi), -math.sin(phi)])
            tg = np.array([0, -math.sin(phi), -math.cos(phi)])
            raiz.append(e * r + [fila * 0.06, -0.05, 0])
            dire.append(e + [fila * 0.16, 0, 0] - tg * 0.22 + rng.normal(0, 0.05, 3))
            nor.append([1 if fila >= 0 else -1, 0, 0] if fila else tg)
            com.append((0.40 + 0.10 * math.cos(phi + 0.3) + rng.uniform(-0.05, 0.05)) * (1 - 0.15 * abs(fila)))
    com = np.array(com)
    return mechas(np.array(raiz), np.array(dire), np.array(nor, float), com, np.full(len(com), 0.085), np.full(len(com), 0.05),
                  queda=0.05, erguer=0.04, segs=3, semente=semente, torcer=0.12)
