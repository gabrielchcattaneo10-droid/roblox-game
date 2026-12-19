"""Manto do Leão de Nemeia (referência do usuário): a cabeça do leão como capuz (presas na altura da testa, juba em
volta do rosto), a pele nos ombros, dois broches de bronze com a correia gravada e a capa de pelo nas costas.
  Rosto e juba -> espaço da Head; ombros, broche e capa -> espaço do UpperTorso."""
from comum import *
from colar import _elipsoide, _capsula, _tira

PELO = rgb(224, 172, 98)
PELO_CLARO = rgb(255, 238, 200)
PELO_ESCURO = rgb(176, 122, 64)
PRETO = rgb(34, 24, 20)
MARFIM = rgb(240, 230, 204)
OURO_VELHO = rgb(242, 194, 100)
COURO = rgb(132, 92, 60)


# ---------------------------------------------------------------- rosto
def rosto(passo=0.0095):
    g = Grade((-0.86, 0.02, -1.30), (0.86, 1.50, 0.55), passo)
    X, Y, Z = g.X, g.Y, g.Z
    P, A = (X, Y, Z), (np.abs(X), Y, Z)
    f = _elipsoide(P, (0, 0.70, -0.08), (0.62, 0.54, 0.62))  # crânio
    f = uniao(f, _capsula(P, (0, 1.00, -0.46), (0, 0.75, -0.98), 0.215, 0.155), 0.12)  # ponte do focinho, larga
    f = uniao(f, _elipsoide(P, (0, 0.62, -0.80), (0.31, 0.19, 0.30)), 0.10)
    f = uniao(f, _elipsoide(A, (0.135, 0.565, -0.985), (0.155, 0.125, 0.165)), 0.045)  # bochechas do bigode
    f = uniao(f, _elipsoide(A, (0.40, 0.66, -0.50), (0.21, 0.20, 0.22)), 0.12)  # maçãs
    f = uniao(f, _capsula(A, (0.11, 1.00, -0.725), (0.36, 1.115, -0.53), 0.066, 0.060), 0.10)  # cenho franzido
    f = _tira(f, _capsula(P, (0, 1.22, -0.70), (0, 1.00, -0.80), 0.035, 0.030), 0.06)  # vinco da testa
    f = _tira(f, _elipsoide(A, (0.255, 0.965, -0.775), (0.115, 0.075, 0.11)), 0.05)  # órbita
    # rugas do rosnado, dos lados do focinho
    for k in range(3):
        f = _tira(f, _capsula(A, (0.115 + 0.02 * k, 0.80 + 0.055 * k, -1.03 + 0.085 * k), (0.235 + 0.02 * k, 0.725 + 0.05 * k, -0.93 + 0.085 * k), 0.004, 0.004), 0.035)
    f = _tira(f, _capsula(P, (0, 0.67, -1.165), (0, 0.46, -1.16), 0.010, 0.012), 0.03)  # sulco do lábio
    # boca: céu da boca por dentro e o lábio de cima; a cabeça de quem veste fica livre
    ab = np.maximum(np.abs(X) - 0.335 + 0.16 * suave(-Z, 0.75, 1.15), Y - 0.505 - 0.02 * np.cos(Z * 70) * (np.abs(X) < 0.2))
    ab = np.maximum(ab, Z - 0.2)
    f = np.maximum(f, -uniao(ab, Y - 0.425 - 0.10 * suave(np.abs(X), 0.05, 0.42) * suave(-Z, 0.3, 1.0), 0.02))
    ro = np.hypot(X, Z)
    cab = np.sqrt(np.maximum(ro - 0.46, 0) ** 2 + np.maximum(Y - 0.46, 0) ** 2) - 0.165
    f = np.maximum(f, -cab)
    f = np.maximum(f, np.maximum(0.30 - Y, -9))
    pele = f.copy()
    # orelhas redondas, em concha virada para a frente
    ox, oy, oz = np.abs(X) - 0.555, Y - 1.16, Z + 0.10
    c, s = math.cos(0.5), math.sin(0.5)
    ou, ow = c * ox + s * oz, -s * ox + c * oz
    ore = (np.sqrt((ou / 0.205) ** 2 + (oy / 0.215) ** 2 + (ow / 0.115) ** 2) - 1) * 0.12
    ore = np.maximum(ore, -((np.sqrt((ou / 0.155) ** 2 + ((oy + 0.02) / 0.165) ** 2 + ((ow + 0.10) / 0.13) ** 2) - 1) * 0.13))
    f = uniao(f, ore, 0.05)
    # pelo curto: fios em relevo correndo da ponta do nariz para trás
    perto = np.abs(f) < 0.05
    Q = np.c_[X[perto], Y[perto], Z[perto]]
    f[perto] -= 0.0075 * _fios(Q)
    V, T = g.malha(f, SEM_LIMITE)
    p = pintar(V, T, _cor_rosto(V), 0.72, 0, quina=0.12, sulco=0.28, mancha=0.10, tam=0.12)

    def detalhe(campo, cor, asp, quina=0.1, sulco=0.4):
        W, U = g.malha(campo, SEM_LIMITE)
        return pintar(W, U, cor, asp, 0, quina=quina, sulco=sulco, mancha=0.05, tam=0.1), (W, U)

    # nariz: triângulo arredondado com as narinas
    na = _elipsoide(P, (0, 0.735, -1.125), (0.125, 0.062, 0.075))
    na = uniao(na, _elipsoide(P, (0, 0.685, -1.14), (0.05, 0.065, 0.05)), 0.04)
    na = uniao(na, _elipsoide(A, (0.085, 0.715, -1.10), (0.055, 0.05, 0.07)), 0.03)
    na = _tira(na, _elipsoide(A, (0.062, 0.708, -1.185), (0.032, 0.020, 0.045)), 0.012)
    nariz, b_n = detalhe(na, rgb(120, 72, 66), 0.35)
    # presas, incisivos e dentes do fundo
    den = np.minimum(_capsula(A, (0.185, 0.50, -0.995), (0.200, 0.31, -1.035), 0.056, 0.040), _capsula(A, (0.200, 0.31, -1.035), (0.190, 0.125, -0.985), 0.040, 0.006))
    for k in range(3):
        den = np.minimum(den, _capsula(A, (0.025 + 0.048 * k, 0.47, -1.085 + 0.012 * k), (0.025 + 0.048 * k, 0.365, -1.095 + 0.012 * k), 0.024, 0.012))
    for k in range(4):
        z0 = -0.88 + 0.105 * k
        den = np.minimum(den, _capsula(A, (0.275 + 0.032 * k, 0.53, z0), (0.270 + 0.032 * k, 0.385 - 0.012 * (k == 1), z0), 0.045, 0.010))
    dentes, b_d = detalhe(den, MARFIM, 0.3, 0.1, 0.5)
    dentes["C"] *= (1 - 0.32 * suave(dentes["V"][:, 1], 0.36, 0.47))[:, None] * np.array([1, 0.96, 0.88]) ** suave(dentes["V"][:, 1], 0.3, 0.45)[:, None]
    # olhos âmbar com a pupila
    co = np.array([0.245, 0.965, -0.70])
    olho, b_o = detalhe(_elipsoide(A, co, (0.082, 0.082, 0.082)), rgb(225, 150, 30), 0.12, 0, 0)
    W = olho["V"] * [1, 1, 1]
    d = (np.abs(W[:, 0]) - co[0] + 0.012, W[:, 1] - co[1] + 0.008)
    r = np.hypot(*d)
    cor = np.where((r < 0.056)[:, None], rgb(255, 205, 60) * (0.75 + 0.25 * np.cos(np.arctan2(d[1], d[0]) * 24))[:, None], rgb(60, 36, 20))
    cor = np.where((r < 0.022)[:, None], rgb(8, 6, 6), cor)
    cor = np.where((np.hypot(d[0] + 0.022, d[1] - 0.026) < 0.011)[:, None], rgb(255, 255, 250), cor)
    olho["C"], olho["R"] = cor, np.full(len(W), 0.1)
    # pálpebras pesadas (o olhar bravo)
    pal = np.maximum(np.abs(_elipsoide(A, co, (0.096, 0.096, 0.096))) - 0.009, -np.maximum(np.abs(Y - 0.958 - 0.32 * (np.abs(X) - 0.245)) - 0.043, Z + 0.69))
    palp, b_p = detalhe(np.maximum(pal, -(pele + 0.06)), rgb(70, 40, 22), 0.5)
    baixas = [simplificar(V, T, 11500), simplificar(*b_n, 900), simplificar(*b_d, 3000), simplificar(*b_o, 700), simplificar(*b_p, 1100)]
    bi = _bigodes()
    baixas.append(bi)
    n = len(bi[0])
    branco = dict(V=bi[0], T=bi[1], C=np.tile(rgb(250, 246, 236), (n, 1)), R=np.full(n, 0.5), M=np.zeros(n))
    return juntar(p, nariz, dentes, olho, palp, branco), baixas


def _fluxo(Q):
    """(volta, distância) em torno do nariz: o pelo do rosto corre para trás a partir dele."""
    d = Q - [0, 0.74, -1.10]
    return np.arctan2(d[:, 0], d[:, 1] + 0.35 * np.abs(d[:, 2])), np.linalg.norm(d, axis=1)


def _fios(Q):
    a, r = _fluxo(Q)
    alto = suave(r, 0.12, 0.5)
    fio = ruido(np.c_[a * np.maximum(r, 0.15) * 46, r * 5, np.zeros(len(a))], 1.0, 2, 11)
    tufo = ruido(np.c_[a * np.maximum(r, 0.15) * 15, r * 5, np.ones(len(a))], 1.0, 2, 12)
    return (0.35 + 0.65 * alto) * (0.9 * fio + 0.7 * tufo * alto)


def _cor_rosto(V):
    x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]

    def mancha(c, r):
        return np.clip(1.25 - np.sqrt(((x - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 + ((z - c[2]) / r[2]) ** 2), 0, 1)[:, None]
    C = np.tile(PELO, (len(V), 1))

    def misturar(cor, m):
        nonlocal C
        C = C * (1 - m) + cor * m
    misturar(PELO_ESCURO, 0.55 * mancha((0, 1.18, -0.55), (0.16, 0.30, 0.4)))  # testa
    misturar(rgb(246, 204, 134), 0.7 * mancha((0, 0.90, -0.85), (0.13, 0.25, 0.4)))
    misturar(PELO_CLARO, mancha((0.13, 0.54, -1.02), (0.19, 0.15, 0.24)))  # bigode
    misturar(PELO_CLARO, 0.85 * mancha((0.30, 0.82, -0.72), (0.15, 0.065, 0.2)))  # debaixo do olho
    misturar(PELO_CLARO, 0.7 * mancha((0.22, 1.10, -0.72), (0.12, 0.05, 0.2)))  # em cima
    misturar(PRETO, 0.9 * mancha((0.245, 0.965, -0.76), (0.105, 0.070, 0.11)))  # contorno do olho
    misturar(PRETO, 0.6 * mancha((0.145, 0.90, -0.84), (0.035, 0.06, 0.09)))  # lágrima
    misturar(rgb(70, 34, 28), np.clip(1.2 - (y - 0.40) / 0.045, 0, 1)[:, None] * (z < -0.5)[:, None])  # lábio
    misturar(rgb(120, 48, 46), ((y < 0.53) & (np.hypot(V[:, 0] / 0.31, (z + 0.75) / 0.36) < 1) & (y > 0.44))[:, None] * 1.0)  # céu da boca
    misturar(PRETO, 0.8 * mancha((0.52, 1.14, -0.20), (0.12, 0.13, 0.07)))  # dentro da orelha
    # pintinhas do bigode
    for k in range(4):
        for j in range(3):
            misturar(PRETO, 0.8 * (np.hypot(x - 0.10 - 0.045 * k, y - 0.535 - 0.038 * j + 0.006 * k) < 0.0085)[:, None] * (z < -0.95)[:, None])
    a, r = _fluxo(V)
    fio = ruido(np.c_[a * np.maximum(r, 0.15) * 46, r * 5, np.zeros(len(a))], 1.0, 2, 11)
    return np.clip(C * (1 + 0.13 * fio)[:, None], 0, 1)


def _bigodes():
    Vs, Ts, base = [], [], 0
    for s in (1, -1):
        for k in range(5):
            p0 = np.array([0.20 * s, 0.50 + 0.028 * k, -1.05 + 0.012 * k])
            t = np.linspace(0, 1, 5)
            L = 0.46 - 0.03 * abs(k - 2)
            linha = p0 + np.c_[s * L * t, (0.10 * (k - 2) * 0.5) * t - 0.10 * t ** 2, 0.16 * t ** 2 + 0.05 * t]
            for i, q in enumerate(linha):
                r = 0.0075 * (1 - 0.85 * t[i])
                Vs.append(q + r * np.array([[0, 1, 0], [0, -0.5, 0.87], [0, -0.5, -0.87]]))
            for i in range(4):
                for a in range(3):
                    b = (a + 1) % 3
                    i0, i1, i2, i3 = base + i * 3 + a, base + i * 3 + b, base + (i + 1) * 3 + b, base + (i + 1) * 3 + a
                    Ts += [[i0, i1, i2], [i0, i2, i3]] if s > 0 else [[i0, i2, i1], [i0, i3, i2]]
            base += 15
    V, T = np.concatenate(Vs), np.array(Ts)
    n = T[0]
    if np.cross(V[n[1]] - V[n[0]], V[n[2]] - V[n[0]]) @ (V[n].mean(0) - Vs[0].mean(0)) < 0:
        T = T[:, ::-1]
    return V, T


ORDEM = np.array([6, 0, 1, 2, 3, 4, 5])  # faixas do atlas, do mais claro ao mais escuro


def tom(P, claro, rng, semente=0):
    """faixa do atlas de cada mecha: claro (0 a 6, menor = mais claro) + manchas vizinhas + um pouco de sorte."""
    k = np.asarray(claro, float) + 1.3 * ruido(P, 0.45, 2, semente) * 1.6 + rng.normal(0, 0.45, len(P))
    return ORDEM[np.clip(np.round(k), 0, 6).astype(int)]


# ---------------------------------------------------------------- mechas (UV na faixa do atlas de pelo, ver atlas())
FAIXA_COURO = 7


def _base(V, T, faixa):
    """malha lisa por baixo das mechas: o UV corre pela faixa do atlas."""
    u = np.mod(V[:, 0] * 0.37 + V[:, 2] * 0.21, 1)
    u = 0.15 + 0.7 * np.abs(2 * u - 1)
    v = np.clip((V[:, 1].max() - V[:, 1]) / np.ptp(V[:, 1]), 0.03, 0.97) * 0.6 + 0.02
    return V, T, np.c_[(faixa + u) / 8, v]


def _somar(*ms):
    Vs, Ts, Us, b = [], [], [], 0
    for V, T, U in ms:
        Vs.append(V); Ts.append(T + b); Us.append(U); b += len(V)
    return np.concatenate(Vs), np.concatenate(Ts), np.concatenate(Us)


def juba(semente=8):
    """capuz por baixo + mechas: coroa em pé entre as orelhas, lados caindo em volta do rosto, nuca até as costas."""
    rng = np.random.default_rng(semente)
    g = Grade((-0.95, -0.95, -0.62), (0.95, 1.35, 1.05), 0.03)
    X, Y, Z = g.X, g.Y, g.Z
    c0, r0 = np.array([0, 0.30, 0.14]), np.array([0.74, 0.90, 0.72])
    s = np.clip(-(Y - 0.1), 0, 1.1)
    f = (np.sqrt((X / (r0[0] + 0.06 * s)) ** 2 + ((Y - c0[1]) / np.where(Y < c0[1], 1.7, r0[1])) ** 2 + ((Z - c0[2]) / (r0[2] + 0.06 * s)) ** 2) - 1) * 0.72
    f = np.maximum(f, -(np.sqrt((X / 0.625) ** 2 + (np.maximum(Y - 0.45, 0) / 0.2) ** 2 + (Z / 0.64) ** 2) - 1) * 0.6)
    f = np.maximum(f, -np.maximum(np.maximum(np.abs(X) - 0.52, Z + 0.10), Y - 0.40))  # rosto de quem veste
    f = np.maximum(f, -0.82 - Y)
    casco = simplificar(*g.malha(f, SEM_LIMITE), 1500)
    R, D, N, L, W, F, Q, U = ([] for _ in range(8))

    def por(p, d, n, comp, larg, faixa, queda, erguer):
        R.append(p); D.append(d); N.append(n); L.append(comp); W.append(larg); F.append(faixa); Q.append(queda); U.append(erguer)
    # manto da cabeça: filas de cima para baixo, em volta de tudo menos o rosto
    for fila, v in enumerate(np.linspace(0.93, -0.98, 11)):
        n = int(11 + 23 * math.sqrt(max(0, 1 - max(v, 0) ** 2)))
        for k in range(n):
            a = (k + 0.5 * (fila % 2)) / n * 2 * math.pi + rng.uniform(-0.07, 0.07)
            e = np.array([math.sin(a) * math.sqrt(max(0, 1 - max(v, 0) ** 2)), v, -math.cos(a) * math.sqrt(max(0, 1 - max(v, 0) ** 2))])
            p = c0 + e * [r0[0], r0[1] if v > 0 else 1.05, r0[2]]
            if p[2] < -0.12 and p[1] > 0.45:
                continue  # o rosto do leão
            if abs(p[0]) < 0.56 and p[2] < -0.05:
                continue  # o rosto de quem veste
            h = np.array([e[0], 0, e[2]]); h /= np.linalg.norm(h) + 1e-6
            nn = e * [1, 0.6, 1] + [0, 0.05, 0]
            d = h * (0.55 if v > 0.5 else 0.30) + np.array([0, -1.0, 0]) + np.array([0, 0, 0.25]) + rng.normal(0, 0.10, 3)
            escuro = p[2] > 0.3 or v < -0.4
            por(p, d, nn, rng.uniform(0.50, 0.68), rng.uniform(0.11, 0.16), 4.3 if escuro else 3.2, 0.18, 0.16)
    # moldura do rosto do leão: mechas saindo das maçãs e da testa, para fora e para trás
    for camada in range(3):
        for a in np.linspace(-2.45, 2.45, 38):
            a = a + rng.uniform(-0.05, 0.05)
            e = np.array([math.sin(a), math.cos(a), 0])
            raio = np.array([0.55, 0.60]) + 0.06 * camada
            p = np.array([e[0] * raio[0], 0.72 + e[1] * raio[1], -0.36 + 0.13 * camada + 0.10 * e[1]])
            if p[1] < 0.42 and abs(p[0]) < 0.54:
                p[0] = math.copysign(0.56, p[0])
            d = e * 0.8 + np.array([0, -0.45 if abs(a) > 0.9 else 0.22, 0.75]) + rng.normal(0, 0.10, 3)
            topo = abs(a) < 0.85
            por(p, d, e * 0.8 + np.array([0, 0.1, -0.6]), rng.uniform(0.40, 0.54) * (0.85 if topo else 1.1), rng.uniform(0.10, 0.14),
                0.8 + 0.9 * camada, 0.05 if topo else 0.30, 0.18)
    # lados do rosto de quem veste: mechas compridas caindo até o peito
    for s in (1, -1):
        for j, y in enumerate(np.linspace(0.42, -0.52, 9)):
            for k in range(4):
                p = np.array([s * (0.575 + 0.06 * k), y + rng.uniform(-0.04, 0.04), -0.34 + 0.11 * k])
                d = np.array([s * (0.10 + 0.10 * k), -1, -0.12 + 0.06 * k]) + rng.normal(0, 0.07, 3)
                por(p, d, np.array([s * 0.8, 0, -0.7 + 0.25 * k]), rng.uniform(0.50, 0.68), rng.uniform(0.10, 0.14),
                    0.8 + 0.9 * k, 0.05, 0.12)
    # coroa: topete em pé entre as orelhas
    for j, z in enumerate(np.linspace(-0.40, 0.25, 6)):
        for x in np.linspace(-0.40, 0.40, 7):
            p = np.array([x + rng.uniform(-0.03, 0.03), 1.20 - 0.35 * x * x - 0.05 * j * (j > 2), z])
            d = np.array([x * 0.9, 0.75 - 0.10 * j, 0.75]) + rng.normal(0, 0.10, 3)
            por(p, d, np.array([x * 0.3, 1, -0.5]), rng.uniform(0.36, 0.50), rng.uniform(0.10, 0.14), 2.2 + 0.35 * j, 0.10, 0.18)
    R, D, N, L, W = map(lambda v: np.array(v, float), (R, D, N, L, W))
    locks = mechas(R, D, N, L, W, W * 0.45, np.array(Q), np.array(U), tom(R, F, rng, 1), segs=4, semente=semente)
    return _somar(_base(*casco, 5), locks)


def _torso(X, Y, Z, folga=0.0):
    """caixa arredondada do tronco (Man), só a parte de cima: meia-largura 0,89, frente -0,54, trás 0,54, topo 1,01."""
    q = (np.abs(X) - 0.80, np.abs(Y + 0.1) - 1.00, np.abs(Z - 0.02) - 0.42)
    return np.sqrt(sum(np.maximum(v, 0) ** 2 for v in q)) + np.minimum(np.maximum.reduce(q), 0) - 0.12 - folga


def ombros(semente=21):
    """a pele por cima dos ombros: gola grossa no pescoço, caindo curta na frente (aberta no meio) e atrás."""
    rng = np.random.default_rng(semente)
    g = Grade((-1.12, 0.30, -0.80), (1.12, 1.35, 0.85), 0.025)
    X, Y, Z = g.X, g.Y, g.Z
    baixo = np.where(Z < 0, 0.74 - 0.10 * np.abs(X), 0.45)
    f = np.maximum(np.maximum(_torso(X, Y, Z, 0.07), -_torso(X, Y, Z, -0.02)), baixo - Y)
    f = np.maximum(f, -np.maximum(np.hypot(X / 1.0, (Z + 0.02) / 1.0) - 0.50, 0.8 - Y))
    f = np.maximum(f, -np.maximum(np.abs(X) - 0.50, Z + 0.05))  # frente aberta
    casco = simplificar(*g.malha(f, SEM_LIMITE), 1500)
    R, D, N, L, W, F = ([] for _ in range(6))
    # filas: da barra de baixo até a gola
    for fila, k in enumerate(np.linspace(1, 0, 8)):
        n = 72
        for i in range(n):
            a = (i + 0.5 * (fila % 2)) / n * 2 * math.pi + rng.uniform(-0.03, 0.03)
            e = np.array([math.sin(a), 0, -math.cos(a)])
            # do círculo da gola até a beira do ombro
            gola = np.array([e[0] * 0.50, 1.12, e[2] * 0.46 + 0.02])
            lim = min(0.90 / max(abs(e[0]), 1e-6), 0.54 / max(abs(e[2]), 1e-6))
            beira = np.array([e[0] * lim, 1.07, e[2] * lim + 0.02])
            p = gola + (beira - gola) * min(k * 1.6, 1) + np.array([0, -0.45 * max(k - 0.62, 0) / 0.38, 0])
            if p[2] < -0.02 and abs(p[0]) < 0.40:
                continue
            lado = abs(e[0]) > 0.75
            d = e * (0.9 if k < 0.6 else 0.35) + np.array([0, -0.35 if k < 0.6 else -1, 0]) + rng.normal(0, 0.10, 3)
            R.append(p + np.array([0, 0.02, 0])); D.append(d); N.append(e * (0.35 + 0.8 * k) + np.array([0, 1 - 0.7 * k, 0]))
            L.append(rng.uniform(0.36, 0.50) * (0.8 if lado else 1)); W.append(rng.uniform(0.10, 0.145))
            F.append(1.2 if fila > 4 else 2.4)
    R, D, N, L, W = map(lambda v: np.array(v, float), (R, D, N, L, W))
    return _somar(_base(*casco, 3), mechas(R, D, N, L, W, W * 0.45, 0.30, 0.14, tom(R, F, rng, 2), segs=4, semente=semente))


CAPA_TOPO = np.array([0, 0.80, 0.52])  # a dobradiça da capa (espaço do UpperTorso)


def _pano(u, v):
    """superfície da capa: u de -1 a 1 (largura), v de 0 (ombros) a 1 (barra). Espaço da dobradiça."""
    meia = 0.86 + 0.34 * v ** 0.8
    barra = 2.62 - 0.30 * np.abs(u) ** 2 + 0.07 * np.sin(u * 9) + 0.05 * np.sin(u * 23 + 1)
    x = u * meia
    y = -v * barra
    z = 0.10 + 0.17 * v + 0.075 * np.sin(u * 8.5 + 0.6) * v ** 1.2 - 0.06 * np.abs(u) ** 3 * (0.4 + 0.6 * v)
    return np.stack([x, y, z], -1)


def capa(semente=33):
    rng = np.random.default_rng(semente)
    nu, nv = 27, 18
    u, v = np.meshgrid(np.linspace(-1, 1, nu), np.linspace(0, 1, nv), indexing="ij")
    tras = _pano(u, v)
    du, dv = np.gradient(tras, axis=0), np.gradient(tras, axis=1)
    nor = np.cross(du, dv); nor /= np.linalg.norm(nor, axis=-1, keepdims=True)
    if nor[..., 2].mean() < 0:
        nor = -nor
    frente = tras - nor * 0.05  # o couro, virado para o corpo
    idx = np.arange(nu * nv).reshape(nu, nv)
    a, b, c, d = idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]
    quad = np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])
    Vt = tras.reshape(-1, 3)
    n0 = np.cross(Vt[quad[:, 1]] - Vt[quad[:, 0]], Vt[quad[:, 2]] - Vt[quad[:, 0]])
    if n0[:, 2].mean() < 0:
        quad = quad[:, ::-1]
    uv1 = np.c_[(4 + 0.1 + 0.8 * np.abs(np.mod((u.ravel() + 1) * 2, 2) - 1)) / 8, 0.05 + 0.5 * v.ravel()]
    uv2 = np.c_[(FAIXA_COURO + 0.08 + 0.84 * (u.ravel() + 1) / 2) / 8, 0.02 + 0.96 * v.ravel()]
    folhas = [(Vt, quad, uv1), (frente.reshape(-1, 3), quad[:, ::-1], uv2)]
    R, D, N, L, W, F, Q = ([] for _ in range(7))
    filas = 19
    for j, vv in enumerate(np.linspace(0.985, -0.01, filas)):
        n = 24
        for i in range(n):
            uu = np.clip(-1 + 2 * (i + 0.5 * (j % 2) + rng.uniform(-0.2, 0.2)) / (n - 0.5), -1, 1)
            p = _pano(np.array(uu), np.array(np.clip(vv + rng.uniform(-0.015, 0.015), 0, 1)))
            q = _pano(np.array(uu), np.array(min(vv + 0.06, 1.05)))
            p2 = _pano(np.array(uu + 0.02), np.array(max(vv, 0)))
            nn = np.cross(p2 - p, q - p) if vv >= 0 else np.array([0, 0, 1.0])
            nn = nn / (np.linalg.norm(nn) + 1e-9); nn = nn if nn[2] > 0 else -nn
            R.append(p); D.append((q - p) / np.linalg.norm(q - p) + [0.45 * uu ** 3, 0, 0] + rng.normal(0, 0.10, 3)); N.append(nn)
            L.append(rng.uniform(0.38, 0.54)); W.append(rng.uniform(0.11, 0.155))
            F.append(1.7 + 2.6 * math.exp(-(uu / 0.2) ** 2) + 1.8 * max(vv - 0.75, 0) / 0.25)  # risca escura no dorso, barra escura
    # beiradas dos lados: mechas para fora, que escondem a espessura
    for s in (-1, 1):
        for vv in np.linspace(0.02, 1, 20):
            p = _pano(np.array(float(s)), np.array(vv)); R.append(p - [0, 0, 0.03]); D.append(np.array([0.55 * s, -1, 0.05]) + rng.normal(0, 0.08, 3))
            N.append(np.array([s * 0.5, 0, 0.8])); L.append(rng.uniform(0.28, 0.38)); W.append(0.13); F.append(2.5)
    R, D, N, L, W = map(lambda v: np.array(v, float), (R, D, N, L, W))
    return _somar(*folhas, mechas(R, D, N, L, W, W * 0.42, 0.05, 0.12, tom(R, F, rng, 3), segs=4, semente=semente))


def atlas(tom="leao", n=1024, semente=3):
    """8 faixas verticais de pelo pintado (raiz em v = 0, ponta em v = 1). Devolve cor sRGB, altura (normal), aspereza."""
    from scipy.ndimage import gaussian_filter1d, gaussian_filter
    rng = np.random.default_rng(semente)
    w = n // 8
    cor, alto, asp = np.zeros((n, n, 3)), np.zeros((n, n)), np.full((n, n), 0.62)
    if tom == "crina":
        tons = [(rgb(16, 16, 19), rgb(40, 40, 46), rgb(66, 66, 74))] * 8
    else:
        # claros e puxados para o amarelo: a luz laranja do ginásio avermelha e escurece
        tons = [(rgb(170, 122, 66), rgb(240, 196, 124), rgb(255, 236, 184)), (rgb(160, 112, 58), rgb(232, 182, 106), rgb(255, 222, 158)),
                (rgb(150, 102, 52), rgb(222, 166, 92), rgb(250, 206, 136)), (rgb(134, 88, 44), rgb(204, 144, 76), rgb(240, 188, 116)),
                (rgb(114, 74, 38), rgb(178, 120, 62), rgb(222, 166, 98)), (rgb(88, 58, 32), rgb(142, 94, 50), rgb(190, 138, 82)),
                (rgb(188, 144, 88), rgb(250, 216, 152), rgb(255, 246, 212)), None]
    v = np.linspace(0, 1, n)[:, None]
    for k in range(8):
        sl = slice(k * w, (k + 1) * w)
        if tons[k] is None:  # couro curtido: o avesso da pele
            r = gaussian_filter(rng.normal(size=(n, w)), 3); r /= r.std()
            r2 = gaussian_filter(rng.normal(size=(n, w)), 22); r2 /= r2.std()
            cor[:, sl] = rgb(176, 132, 92) * (1 + 0.05 * r + 0.10 * r2)[..., None]
            alto[:, sl] = 0.25 * r; asp[:, sl] = 0.85
            continue
        # fios: colunas de ruído que ondulam ao longo da mecha, em dois tamanhos
        col = np.arange(w)[None, :] + 5 * np.sin(v * 5 + k) + 2.5 * np.sin(v * 13 + 2 * k)
        fino = gaussian_filter1d(rng.normal(size=w * 3), 0.9); grosso = gaussian_filter1d(rng.normal(size=w * 3), 4.5)
        fino /= fino.std(); grosso /= grosso.std()
        f1, f2 = np.interp(col + w, np.arange(w * 3), fino), np.interp(col + w, np.arange(w * 3), grosso)
        h = 0.45 * f1 + 0.9 * f2
        raiz, meio, ponta = tons[k]
        t = np.clip(v + 0.07 * f2, 0, 1)[..., None]
        c = np.where(t < 0.5, raiz + (meio - raiz) * (t / 0.5), meio + (ponta - meio) * ((t - 0.5) / 0.5))
        u = np.abs(np.linspace(-1, 1, w))[None, :]
        c = c * [0.95, 0.92, 0.88] * (1 + 0.10 * f1 + 0.10 * f2)[..., None] * (1 - 0.22 * (1 - suave(v, 0, 0.25)) - 0.12 * u ** 4)[..., None]
        cor[:, sl], alto[:, sl] = c, h
        asp[:, sl] = 0.60 - 0.05 * f2
    return np.clip(cor, 0, 1), alto, np.clip(asp, 0.3, 1)


def broche():
    """dois medalhões de bronze com a cara do leão em relevo e a correia de couro gravada entre eles."""
    g = Grade((-0.62, 0.40, -0.95), (0.62, 1.02, -0.38), 0.0065)
    X, Y, Z = g.X, g.Y, g.Z
    ax = np.abs(X)
    cy = 0.70 - 0.22 * (1 - (X / 0.40) ** 2) * 0.5
    sup = -0.575 - 0.02 * np.cos(X * 3)  # a frente do peito
    corr = np.maximum(np.maximum(np.abs(Y - cy) - 0.070, np.abs(Z - sup) - 0.022 + 0.008 * np.exp(-((np.abs(Y - cy) - 0.052) / 0.006) ** 2)), ax - 0.36)
    V, T = g.malha(corr, SEM_LIMITE)
    couro = pintar(V, T, COURO, 0.6, 0, quina=0.4, sulco=0.5, mancha=0.2, tam=0.1)
    # xis e barras de bronze na correia
    per = 0.115
    m = np.mod(X + per / 2, per) - per / 2
    d = np.minimum(np.abs(np.abs(m) * 1.1 - np.abs(Y - cy)) * 0.7, 9)
    xis = np.maximum(np.maximum(d - 0.0085, np.abs(Y - cy) - 0.045), np.abs(Z - sup + 0.022) - 0.009)
    xis = np.minimum(xis, np.maximum(np.maximum(np.abs(np.abs(Y - cy) - 0.066) - 0.009, np.abs(Z - sup + 0.01) - 0.022), ax - 0.36))
    # medalhões
    mx, my, mz = ax - 0.42, Y - 0.71, Z + 0.625
    r, an = np.hypot(mx, my), np.arctan2(my, mx)
    h = 0.030 + 0.022 * np.exp(-((r - 0.152) / 0.013) ** 2) + 0.012 * np.exp(-((r - 0.118) / 0.006) ** 2)
    h += 0.010 * (np.cos(an * 30) > 0) * (np.abs(r - 0.134) < 0.009)
    # cara do leão: juba em raios, testa, focinho, olhos
    juba_ = 0.016 * (1 + np.cos(an * 14 + 2 * np.sin(r * 40))) * suave(0.112 - r, 0, 0.012) * suave(r, 0.045, 0.06)
    cara = 0.040 * np.sqrt(np.clip(1 - (mx / 0.062) ** 2 - ((my - 0.005) / 0.072) ** 2, 0, 1))
    cara += 0.024 * np.sqrt(np.clip(1 - (mx / 0.032) ** 2 - ((my + 0.022) / 0.030) ** 2, 0, 1)) + 0.010 * np.exp(-(mx / 0.011) ** 2) * (np.abs(my - 0.015) < 0.04)
    cara -= 0.018 * np.exp(-(((np.abs(mx) - 0.028) / 0.010) ** 2 + ((my - 0.018) / 0.007) ** 2)) + 0.014 * np.exp(-((mx / 0.022) ** 2 + ((my + 0.048) / 0.005) ** 2))
    h += np.maximum(juba_, cara)
    med = np.maximum(r - 0.168, np.maximum(-mz - h, mz - 0.03))
    V2, T2 = g.malha(np.minimum(med, xis), SEM_LIMITE)
    bronze = pintar(V2, T2, OURO_VELHO, 0.32, 0.55, quina=0.3, sulco=0.65, mancha=0.12, tam=0.06)
    return juntar(couro, bronze), [simplificar(V, T, 1500), simplificar(V2, T2, 8500)]
