"""Sandálias de Hermes: sola e tiras de couro moldadas no pé do "Man", tornozeleira com grega de ouro, cadarço cruzado
na canela e uma asa de penas no lado de fora. Só o pé DIREITO é esculpido (o esquerdo é o espelho).
  Sandalia -> espaço do RightFoot; Tornozeleira (com a asa) e Cadarco -> espaço do RightLowerLeg. São duas porque a
  panturrilha engrossa só em cima: o jogo alarga o cadarço e deixa a tornozeleira justa."""
import json

from comum import *
from elmo import grega

COURO = rgb(150, 104, 66)
COURO_CLARO = rgb(198, 152, 100)
OURO = rgb(255, 208, 96)
PENA = rgb(255, 255, 255)

CORPO = json.load(open(os.path.join(AQUI, "..", "musculos", "corpo_man.json")))
PE = np.array(CORPO["RightFoot"]["pos"])
PERNA = np.array(CORPO["RightLowerLeg"]["pos"])


def _malha(nome):
    return np.array(CORPO[nome]["v"]) + CORPO[nome]["pos"] - PE, np.array(CORPO[nome]["f"])


def _sdf(g, nomes):
    """distância com sinal até as partes do corpo (amostras da superfície + normal), só perto da pele."""
    from scipy.spatial import cKDTree
    rng = np.random.default_rng(1)
    P = np.c_[g.X.ravel(), g.Y.ravel(), g.Z.ravel()]
    total = np.full(len(P), 9.0, np.float32)
    for nome in nomes:
        V, F = _malha(nome)
        a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
        n = np.cross(b - a, c - a)
        area = np.linalg.norm(n, axis=1)
        ok = area > 1e-9
        i = rng.choice(np.flatnonzero(ok), 60000, p=area[ok] / area[ok].sum())
        r = np.sort(rng.uniform(size=(60000, 2)), axis=1)
        S = a[i] * r[:, :1] + b[i] * (r[:, 1:] - r[:, :1]) + c[i] * (1 - r[:, 1:])
        N = n[i] / area[i][:, None]
        if np.einsum("ij,ij->i", S - V.mean(0), N).mean() < 0:
            N = -N
        d, j = cKDTree(S).query(P, k=6, workers=-1)
        s = np.einsum("nkj,nkj->nk", P[:, None] - S[j], N[j]).mean(1)
        total = np.minimum(total, np.where(s > 0, d[:, 0], -d[:, 0]))
    return total.reshape(g.X.shape).astype(np.float32)


def _couro(pele, faixa, meia, alto=0.045, fundo=0.02):
    """tira de couro na pele: faixa = distância ao meio da tira; borda abaulada e costura dos dois lados."""
    e = np.clip(np.abs(faixa) / meia, 0, 1)
    h = alto * (1 - 0.35 * e ** 6) - 0.010 * np.exp(-((e - 0.72) / 0.07) ** 2)
    return np.maximum(np.maximum(pele - h, -(pele + fundo)), np.abs(faixa) - meia)


def _pintar_couro(V, T, semente=2):
    return pintar(V, T, COURO, 0.62, 0, quina=0.5, sulco=0.55, mancha=0.22, tam=0.16, semente=semente)


def _pintar_ouro(V, T):
    return pintar(V, T, OURO, 0.26, 0.55, quina=0.25, sulco=0.6, mancha=0.05)


def sandalia(passo=0.0075):
    g = Grade((-0.50, -0.52, -0.76), (0.50, 0.34, 0.76), passo)
    X, Y, Z = g.X, g.Y, g.Z
    pele = _sdf(g, ("RightFoot",))
    perna = _sdf(g, ("RightLowerLeg", "RightUpperLeg"))
    pele = np.minimum(pele, perna)
    # sola: o contorno do pé embaixo, com a borda um pouco para fora, duas camadas e um sulco no meio
    j = int(round((-0.36 - g.lo[1]) / passo))
    cont = np.minimum(pele[:, j, :], pele[:, j + 4, :])[:, None, :]
    sulco = 0.018 * np.exp(-((Y + 0.425) / 0.010) ** 2)
    sola = np.maximum(cont - 0.062 + sulco + 0.02 * suave(Y, -0.39, -0.36), np.abs(Y + 0.42) - 0.052)
    palmilha = np.maximum(cont - 0.045, np.abs(Y + 0.372) - 0.02)
    # tiras: dedos, peito do pé, a do meio (em T), calcanhar e as laterais que sobem para a tornozeleira
    x = np.abs(X)
    t1 = _couro(pele, Z + 0.455 - 0.30 * x ** 2, 0.052)
    t2 = _couro(pele, Z + 0.275 + 0.25 * x ** 2, 0.052)
    t3 = np.maximum(_couro(pele, X, 0.045, 0.058), np.maximum(Z + 0.18, -(Z + 0.49)))
    volta = np.maximum(_couro(pele, Z - 0.05 - 0.10 * (Y + 0.4), 0.05), Y - 0.2)
    topo = -0.10 + 0.20 * suave(Z, 0.30, 0.60)
    calc = np.maximum(_couro(pele, (Y - topo) * 0.5 + 0.17, 0.17, 0.05), -(Z - 0.22 - 0.25 * np.clip(Y + 0.4, 0, 1)))
    couro = np.minimum.reduce([sola, palmilha, t1, t2, t3, volta, calc])
    V, T = g.malha(np.maximum(couro, Y - 0.2), SEM_LIMITE)
    p = _pintar_couro(V, T)
    clara = V[:, 1] < -0.425  # a camada de baixo da sola é mais clara
    p["C"][clara] *= COURO_CLARO / COURO
    # ouro: medalha no cruzamento, ponteira dos dedos, friso no calcanhar e rebites na sola
    from scipy.spatial import cKDTree
    pts, nor = [], []
    sup = np.argwhere(np.abs(pele - 0.05) < passo * 0.6)
    W = sup * passo + g.lo
    arv = cKDTree(W)

    def na_pele(q):
        return W[arv.query(q)[1]]
    centro = na_pele([0, 0.10, -0.30]); ponta = na_pele([0, 0.05, -0.49])
    Pg = np.c_[X.ravel(), Y.ravel(), Z.ravel()]
    d1 = np.linalg.norm(Pg - centro, axis=1).reshape(X.shape)
    med = np.maximum(d1 - 0.085, np.abs(pele - 0.052) - 0.022 - 0.014 * np.exp(-((d1 - 0.068) / 0.010) ** 2) - 0.026 * np.clip(1 - (d1 / 0.042) ** 2, 0, 1) ** 0.5)
    d2 = np.linalg.norm(Pg - ponta, axis=1).reshape(X.shape)
    med = np.minimum(med, np.maximum(d2 - 0.052, np.abs(pele - 0.052) - 0.02 - 0.018 * np.clip(1 - (d2 / 0.04) ** 2, 0, 1) ** 0.5))
    friso = np.maximum(np.maximum(np.abs(pele - 0.045) - 0.018, np.abs((Y - topo) * 0.8) - 0.018), -(Z - 0.30))
    # rebites ao longo da beira da sola
    from skimage.measure import find_contours
    c = max(find_contours(cont[:, 0, :], 0.060), key=len) * passo + [g.lo[0], g.lo[2]]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
    q = np.linspace(0, s[-1], int(s[-1] / 0.105), endpoint=False)
    reb = esferas(Pg, np.c_[np.interp(q, s, c[:, 0]), np.full(len(q), -0.392), np.interp(q, s, c[:, 1])], 0.016).reshape(X.shape)
    V2, T2 = g.malha(np.minimum(np.minimum(med, friso), reb), SEM_LIMITE)
    return juntar(p, _pintar_ouro(V2, T2)), [simplificar(V, T, 8500), simplificar(V2, T2, 3800)]


def _asa():
    """asa em (s = para trás, t = para cima, d = para fora): penas longas, médias e cobertura, com o braço dourado."""
    g = Grade((-0.16, -0.16, -0.06), (0.98, 1.02, 0.13), 0.0055)
    S, Tt, D = g.X, g.Y, g.Z
    s2, t2 = S[:, :, 0], Tt[:, :, 0]
    penas = np.full(S.shape, 9.0, np.float32)

    def pena(b, ang, comp, larg, prof, curv):
        nonlocal penas
        e = np.array([math.cos(ang), math.sin(ang)])
        u = (s2 - b[0]) * e[0] + (t2 - b[1]) * e[1]
        k = np.clip(u / comp, 0, 1)
        v = -(s2 - b[0]) * e[1] + (t2 - b[1]) * e[0] - curv * comp * k ** 2
        w = larg * np.interp(k, [0, 0.1, 0.5, 0.82, 0.94, 1], [0.45, 0.75, 1.0, 0.92, 0.62, 0.0])
        # corte na barba da pena (as fendas típicas)
        fora = np.maximum(np.abs(v) - w, np.maximum(-u, u - comp))
        raquis = 0.011 * np.exp(-(v / (0.008 + 0.006 * (1 - k))) ** 2)
        barbas = 0.0042 * np.sin((u - np.abs(v) * 1.5) * 2 * math.pi / 0.021) * (np.abs(v) > 0.012)
        alto = prof + 0.016 * (1 - (v / np.maximum(w, 1e-3)) ** 2) + raquis + barbas
        f = np.maximum(fora[:, :, None], np.abs(D - (prof + alto)[:, :, None] / 2) - ((alto - prof) / 2 + 0.006)[:, :, None])
        penas = np.minimum(penas, f.astype(np.float32))

    arco = curva([(0, 0), (0.02, 0.16), (0.10, 0.32), (0.24, 0.43), (0.36, 0.46)], 60)
    for i, k in enumerate(np.linspace(0, 1, 9)):  # longas
        b = arco[int(10 + k * 49)]
        pena(b, math.radians(-14 + 82 * k), 0.34 + 0.26 * math.sin(k * 2.2), 0.052, 0.002 * (i % 2) + 0.004 * k, 0.10)
    for i, k in enumerate(np.linspace(0, 1, 9)):  # médias
        b = arco[int(6 + k * 53)]
        pena(b, math.radians(-8 + 72 * k), 0.23 + 0.14 * math.sin(k * 2.2), 0.044, 0.026 + 0.002 * (i % 2) + 0.002 * k, 0.09)
    for i, k in enumerate(np.linspace(0, 1, 10)):  # cobertura
        b = arco[int(3 + k * 56)]
        pena(b, math.radians(-4 + 66 * k), 0.125 + 0.07 * math.sin(k * 2.2), 0.034, 0.047 + 0.002 * (i % 2), 0.06)
    V, T = g.malha(penas, SEM_LIMITE)
    branco = pintar(V, T, PENA, 0.55, 0, quina=0.12, sulco=0.22, mancha=0.04, tam=0.1)
    # ponta das penas longas dourada, de leve
    longe = dist_curva(V[:, :2], arco)
    k = suave(longe, 0.30, 0.50)[:, None]
    branco["C"] = np.clip(branco["C"] * (1 - 0.55 * k) + branco["C"] * OURO * 1.08 * 0.55 * k, 0, 1)
    branco["C"] *= (1 - 0.18 * suave(0.10 - longe, 0, 0.1))[:, None]
    # braço: rolo de ouro na frente, com a voluta embaixo
    esp = curva([(0.36, 0.46), (0.24, 0.43), (0.10, 0.32), (0.02, 0.16), (0.0, 0.0), (0.03, -0.07), (0.10, -0.08), (0.13, -0.02),
                 (0.095, 0.025), (0.06, 0.0)], 300)
    from scipy.spatial import cKDTree
    d, i = cKDTree(esp).query(np.c_[s2.ravel(), t2.ravel()])
    r = np.interp(i, [0, 40, 180, 299], [0.010, 0.026, 0.036, 0.018]) * (1 + 0.10 * (np.sin(i * 0.42) > 0.3) * (i < 175))
    rolo = np.sqrt((d.reshape(s2.shape)[:, :, None]) ** 2 + (D - 0.045) ** 2) - r.reshape(s2.shape)[:, :, None]
    V2, T2 = g.malha(rolo, SEM_LIMITE)
    return branco, _pintar_ouro(V2, T2)


def _por_asa(V):
    """(s, t, d) -> espaço do pé: presa do lado de fora da tornozeleira, aberta para trás e para fora."""
    a, c = math.radians(32), math.radians(12)
    s, t, d = V[:, 0] * 1.12, V[:, 1] * 1.12, V[:, 2]
    x = s * math.sin(a) + d * math.cos(a) + t * math.sin(c)
    z = s * math.cos(a) - d * math.sin(a)
    return np.c_[x + 0.395, t * math.cos(c) + 0.20, z - 0.02]


def tornozeleira():
    return _canela(True)


def cadarco():
    return _canela(False)


def _canela(baixo, passo=0.0075):
    g = Grade((-0.50, 0.02, -0.40), (0.50, 1.02, 0.80), passo)
    X, Y, Z = g.X, g.Y, g.Z
    pele = _sdf(g, ("RightFoot", "RightLowerLeg", "RightUpperLeg"))
    # acima do tornozelo, a seção da perna (as malhas da coxa e da canela se trocam ali e deixam um degrau)
    zc = 0.195
    th = np.arctan2(X, -(Z - zc))
    u = th * 0.40
    punho = _couro(pele, Y - 0.20, 0.115, 0.055)
    a = np.abs(th) / math.pi
    tiras = []
    for k in range(2):
        meio = 0.36 + 0.26 * k + 0.26 * (a if k % 2 == 0 else 1 - a)
        tiras.append(_couro(pele, (Y - meio) * 0.95, 0.034, 0.042 + 0.004 * k))
    tiras.append(_couro(pele, Y - 0.91, 0.040, 0.050))
    V, T = g.malha(punho if baixo else np.minimum.reduce(tiras), SEM_LIMITE)
    couro = _pintar_couro(V, T, 5)
    chapa = np.abs(pele - 0.052) - 0.014
    ouro = np.minimum(np.maximum(chapa - 0.006, np.abs(Y - 0.105) - 0.018), np.maximum(chapa - 0.006, np.abs(Y - 0.295) - 0.018))
    per = 2 * math.pi * 0.40 / 18
    ouro = np.minimum(ouro, np.maximum(chapa, (0.5 - grega(u, (Y - 0.20) / 0.125, per)) * 0.03))
    if not baixo:
        ouro = np.maximum(chapa, np.abs(np.abs(Y - 0.91) - 0.036) - 0.008)
    # broche na frente do cadarço de cima e nos cruzamentos
    for y0, r in (((0.20, 0.085),) if baixo else ((0.91, 0.06), (0.62, 0.045), (0.36, 0.045))):
        for z0 in ((-0.22,) if y0 != 0.62 else (0.61,)):
            d = np.sqrt(X ** 2 + (Y - y0) ** 2 + ((Z - z0) * 0.6) ** 2)
            ouro = np.minimum(ouro, np.maximum(d - r, np.abs(pele - 0.055) - 0.022 - 0.014 * np.exp(-((d - r * 0.78) / 0.009) ** 2)
                                               - 0.025 * np.clip(1 - (d / (r * 0.5)) ** 2, 0, 1) ** 0.5))
    V2, T2 = g.malha(ouro, SEM_LIMITE)
    d = PE - PERNA
    if not baixo:
        alta = juntar(couro, _pintar_ouro(V2, T2))
        alta["V"] = alta["V"] + d
        return alta, [(simplificar(V, T, 5000)[0] + d, simplificar(V, T, 5000)[1]), (simplificar(V2, T2, 2600)[0] + d, simplificar(V2, T2, 2600)[1])]
    branco, rolo = _asa()
    for p in (branco, rolo):
        p["V"] = _por_asa(p["V"])
        tri = p["V"][p["T"]]
        if np.einsum("ij,ij->i", tri[:, 0] - tri[0, 0], np.cross(tri[:, 1] - tri[0, 0], tri[:, 2] - tri[0, 0])).sum() < 0:
            p["T"] = p["T"][:, ::-1]
    alta = juntar(couro, _pintar_ouro(V2, T2), branco, rolo)
    baixa = [simplificar(V, T, 1500), simplificar(V2, T2, 5200), simplificar(branco["V"], branco["T"], 7600), simplificar(rolo["V"], rolo["T"], 1300)]
    alta["V"] = alta["V"] + d
    return alta, [(V + d, T) for V, T in baixa]
