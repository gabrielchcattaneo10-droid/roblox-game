"""Colar de Hércules (referência do usuário): medalhão de ouro vazado com grega, raios e o busto de cabelo cacheado,
argola com grega e corrente de elos. Medalhão no espaço dele (raio 1, frente -Z); o jogo põe no peito."""
from comum import *
from elmo import grega

OURO = rgb(255, 208, 96)
RAIO = 0.36  # raio do medalhão no jogo (studs)


def _elipsoide(P, c, r, rot=None):
    Q = [P[k] - c[k] for k in range(3)]
    if rot is not None:
        Q = [rot[0, k] * Q[0] + rot[1, k] * Q[1] + rot[2, k] * Q[2] for k in range(3)]
    k0 = np.sqrt((Q[0] / r[0]) ** 2 + (Q[1] / r[1]) ** 2 + (Q[2] / r[2]) ** 2)
    return (k0 - 1) * min(r)


def _capsula(P, a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    t = np.clip(sum((P[k] - a[k]) * d[k] for k in range(3)) / (d @ d), 0, 1)
    return np.sqrt(sum((P[k] - a[k] - t * d[k]) ** 2 for k in range(3))) - (ra + (rb - ra) * t)


def _tira(f, d, k):  # subtração suave
    return -uniao(-f, d, k)


def busto(passo=0.0085):
    """cabeça virada de leve, rosto clássico, cachos em saca-rolha e o manto cruzado no ombro."""
    g = Grade((-0.72, -0.98, -0.82), (0.72, 0.84, 0.12), passo)
    c, s = math.cos(0.28), math.sin(0.28)
    cy = 0.07
    # espaço da cabeça: girada em Y, frente -Z
    x = c * g.X + s * (g.Z + 0.28)
    z = -s * g.X + c * (g.Z + 0.28)
    y = g.Y - cy
    P = (x, y, z)
    Pa = (np.abs(x), y, z)
    f = _elipsoide(P, (0, 0.10, 0.02), (0.29, 0.33, 0.30))  # crânio
    f = uniao(f, _elipsoide(P, (0, -0.14, -0.08), (0.205, 0.25, 0.20)), 0.10)  # face
    f = uniao(f, _elipsoide(P, (0, -0.345, -0.175), (0.085, 0.06, 0.075)), 0.07)  # queixo
    f = uniao(f, _elipsoide(Pa, (0.135, -0.09, -0.20), (0.075, 0.06, 0.06)), 0.06)  # maçãs
    f = uniao(f, _capsula(Pa, (0.02, 0.065, -0.275), (0.16, 0.055, -0.225), 0.028, 0.022), 0.035)  # sobrancelha
    f = _tira(f, _elipsoide(Pa, (0.095, 0.0, -0.295), (0.062, 0.036, 0.05)), 0.03)  # órbita
    f = uniao(f, _elipsoide(Pa, (0.092, -0.002, -0.232), (0.047, 0.030, 0.038)), 0.006)  # olho
    f = uniao(f, _capsula(Pa, (0.048, 0.008, -0.262), (0.10, 0.030, -0.268), 0.009, 0.009), 0.008)  # pálpebras
    f = uniao(f, _capsula(Pa, (0.10, 0.030, -0.268), (0.145, 0.002, -0.24), 0.009, 0.007), 0.008)
    f = uniao(f, _capsula(Pa, (0.05, -0.022, -0.262), (0.135, -0.018, -0.245), 0.008, 0.007), 0.008)
    f = uniao(f, _capsula(P, (0, 0.055, -0.285), (0, -0.10, -0.355), 0.026, 0.034), 0.028)  # nariz
    f = uniao(f, _elipsoide(Pa, (0.034, -0.125, -0.325), (0.026, 0.022, 0.032)), 0.015)
    f = uniao(f, _capsula(Pa, (0.0, -0.205, -0.302), (0.062, -0.215, -0.272), 0.020, 0.009), 0.014)  # lábio de cima
    f = uniao(f, _capsula(Pa, (0.0, -0.243, -0.296), (0.05, -0.236, -0.272), 0.024, 0.010), 0.014)  # lábio de baixo
    f = _tira(f, _capsula(Pa, (0, -0.2235, -0.325), (0.068, -0.222, -0.285), 0.006, 0.005), 0.008)  # boca
    # pescoço, ombros e peito
    G = (g.X, g.Y, g.Z)
    co = _capsula(G, (0.0, -0.05, -0.22), (0.0, -0.62, -0.20), 0.15, 0.175)
    cp = _elipsoide(G, (0, -0.88, -0.16), (0.56, 0.32, 0.26))
    co = uniao(co, cp, 0.12)
    co = uniao(co, _capsula((np.abs(g.X), g.Y, g.Z), (0.04, -0.585, -0.375), (0.30, -0.60, -0.27), 0.018, 0.015), 0.07)
    f = uniao(f, co, 0.05)
    # manto: dobras diagonais por cima dos ombros
    u = g.X * 0.45 + (g.Y + 0.80)
    dobra = 0.030 * np.sin(u * 48 + 2 * np.sin(g.X * 5)) + 0.016 * np.sin(u * 91 + g.X * 9)
    man = np.maximum(cp - 0.055 - dobra, (g.Y + 0.735) - 0.42 * np.abs(g.X) + 0.10 * np.cos(g.X * 3) * (np.abs(g.X) < 0.5))
    f = np.minimum(f, man)
    # cachos: saca-rolhas caindo em camadas em volta da cabeça
    rng = np.random.default_rng(4)
    pts = []
    n = 120
    for i in range(n):
        v = 1 - (i + 0.5) / n * 1.28  # do topo até abaixo da orelha
        r = math.sqrt(max(0, 1 - v * v)) if v > -1 else 0
        a = i * 2.39996
        e = np.array([r * math.sin(a), v, -r * math.cos(a)])
        if e[2] < 0 and abs(e[0]) < 0.62 and e[1] < 0.36:
            continue  # o rosto fica livre
        centro = np.array([0, 0.10, 0.03]) + e * [0.335, 0.385, 0.335]
        eixo = e * [0.7, 0.35, 0.7] + np.array([0, -0.75, 0]) if v < 0.75 else np.array([e[0], -0.35, e[2] - 0.25])
        eixo /= np.linalg.norm(eixo)
        l1 = np.cross(eixo, [0.3, 0.2, 1]); l1 /= np.linalg.norm(l1)
        l2 = np.cross(eixo, l1)
        fase, comp = rng.uniform(0, 6.28), rng.uniform(0.13, 0.18)
        t = np.linspace(0, 1, 70)
        ang = fase + t * 2 * math.pi * 2.6
        ra = 0.034 * (1 - 0.45 * t)
        pts.append(centro + eixo * ((t - 0.35) * comp)[:, None] + (np.cos(ang) * ra)[:, None] * l1 + (np.sin(ang) * ra)[:, None] * l2)
    from scipy.spatial import cKDTree
    perto = np.abs(_elipsoide(P, (0, 0.10, 0.03), (0.34, 0.39, 0.34))) < 0.16
    Q = np.c_[x[perto], y[perto], z[perto]]
    d = cKDTree(np.concatenate(pts)).query(Q, workers=-1)[0] - 0.026
    cab = np.ones_like(f)
    cab[perto] = d
    cab = np.minimum(cab, np.maximum(_elipsoide(P, (0, 0.12, 0.05), (0.325, 0.37, 0.325)), -(z + 0.16) * (y < 0.36) - 9 * (y >= 0.36)))
    f = np.minimum(f, cab)
    return g.malha(np.maximum(f, g.Z - 0.02), SEM_LIMITE)


def aro(passo=0.011):
    g = Grade((-1.06, -1.06, -0.18), (1.06, 1.46, 0.14), passo)
    X, Y, Z = g.X, g.Y, g.Z
    ro, an = np.hypot(X, Y), np.arctan2(Y, X)
    f = np.maximum(np.abs(ro - 0.98) - 0.035, np.abs(Z) - 0.075)  # bordas de fora e de dentro
    f = np.hypot(np.maximum(np.abs(ro - 0.975) - 0.02, 0), np.maximum(np.abs(Z) - 0.055, 0)) - 0.024
    f = np.minimum(f, np.hypot(np.maximum(np.abs(ro - 0.715) - 0.012, 0), np.maximum(np.abs(Z) - 0.05, 0)) - 0.02)
    n = 26
    m = grega(an * 0.85, (ro - 0.845) / 0.235, 2 * math.pi * 0.85 / n)
    from scipy.ndimage import gaussian_filter
    m2 = gaussian_filter(m[:, :, 0].astype(float), 0.8)
    f = np.minimum(f, np.maximum((0.5 - m2)[:, :, None] * 0.04, np.maximum(np.abs(Z) - 0.035, np.abs(ro - 0.845) - 0.14)))
    # raios: varetas do centro até o aro de dentro
    k = 72
    da = (np.mod(an / (2 * math.pi / k), 1) - 0.5) * 2 * math.pi / k
    f = np.minimum(f, np.maximum(np.hypot(ro * np.sin(da), Z) - 0.0155, ro - 0.72))
    f = np.minimum(f, np.maximum(ro - 0.2, np.abs(Z) - 0.03))
    # argola (por onde passa a corrente): anel largo com grega vazada
    yy, zz = Y - 1.20, Z
    r2, a2 = np.hypot(yy, zz * 1.35), np.arctan2(zz * 1.35, yy)
    ban = np.abs(r2 - 0.20) - 0.022
    f = np.minimum(f, np.maximum(ban, np.abs(np.abs(X) - 0.115) - 0.02))
    m = grega(a2 * 0.2, X / 0.21, 2 * math.pi * 0.2 / 6)
    f = np.minimum(f, np.maximum(np.maximum(ban, np.abs(X) - 0.115), (0.5 - m) * 0.03))
    return g.malha(f, SEM_LIMITE)


def medalhao():
    V1, T1 = busto()
    V2, T2 = aro()
    altas, baixas = [], []
    for (V, T), n in (((V1, T1), 8200), ((V2, T2), 11000)):
        V = V * RAIO
        p = pintar(V, T, OURO, 0.26, 0.55, quina=0.25, sulco=0.6, mancha=0.05, tam=0.1)
        sombra = p["C"].mean(1) / OURO.mean()
        p["C"] = np.clip(p["C"] * (np.array([1, 0.94, 0.8]) ** np.clip((1 - sombra) * 3, 0, 1)[:, None]), 0, 1)
        altas.append(p)
        baixas.append(simplificar(V, T, n))
    return juntar(*altas), baixas


# caminho da corrente no espaço do UpperTorso do "Man" (do fecho na nuca até a argola): x, y, z
CAMINHO = [(0, 1.03, 0.40), (0.30, 1.07, 0.34), (0.50, 1.07, 0.12), (0.53, 1.02, -0.12), (0.47, 0.90, -0.40), (0.33, 0.70, -0.55),
           (0.15, 0.50, -0.60), (0.0, 0.40, -0.60)]


def corrente():
    """elos ovais (rosca), um deitado e outro em pé. Devolve alta e baixa."""
    metade = curva(CAMINHO, 600)
    linha = np.concatenate([metade, (metade * [-1, 1, 1])[::-1][1:]])
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(linha, axis=0), axis=1))]
    n = int(t[-1] / 0.082) // 2 * 2
    em = np.stack([np.interp((np.arange(n) + 0.5) / n * t[-1], t, linha[:, k]) for k in range(3)], 1)
    tg = np.stack([np.interp((np.arange(n) + 0.9) / n * t[-1], t, linha[:, k]) for k in range(3)], 1) - em

    def fazer(na, nb, r):
        Vs, Ts, base = [], [], 0
        for i in range(n):
            e1 = tg[i] / np.linalg.norm(tg[i])
            fora = em[i] - np.array([0, 0.5, 0.0]); fora[1] *= 0.6
            e2 = np.cross(e1, fora); e2 /= np.linalg.norm(e2)
            e3 = np.cross(e1, e2)
            a45 = math.pi / 4 + (math.pi / 2 if i % 2 else 0)
            lado, nor = e2 * math.cos(a45) + e3 * math.sin(a45), -e2 * math.sin(a45) + e3 * math.cos(a45)
            a, b = np.meshgrid(np.arange(na) / na * 2 * math.pi, np.arange(nb) / nb * 2 * math.pi, indexing="ij")
            ce = np.cos(a)[..., None] * e1 * 0.042 + np.sin(a)[..., None] * lado * 0.027 + np.sign(np.cos(a))[..., None] * e1 * 0.008
            ra = np.cos(a)[..., None] * e1 + np.sin(a)[..., None] * lado
            V = em[i] + ce + (np.cos(b)[..., None] * ra + np.sin(b)[..., None] * nor) * r
            idx = np.arange(na * nb).reshape(na, nb)
            p, q, u, w = idx, np.roll(idx, -1, 0), np.roll(np.roll(idx, -1, 0), -1, 1), np.roll(idx, -1, 1)
            T = np.concatenate([np.stack([p, q, u], -1).reshape(-1, 3), np.stack([p, u, w], -1).reshape(-1, 3)])
            V = V.reshape(-1, 3)
            vol = np.einsum("ij,ij->i", V[T[:, 0]] - em[i], np.cross(V[T[:, 1]] - em[i], V[T[:, 2]] - em[i])).sum()
            Vs.append(V); Ts.append((T if vol > 0 else T[:, ::-1]) + base); base += len(V)
        return np.concatenate(Vs), np.concatenate(Ts)

    V, T = fazer(28, 12, 0.0115)
    alta = dict(V=V, T=T, C=np.tile(OURO, (len(V), 1)), R=np.full(len(V), 0.26), M=np.full(len(V), 0.55))
    return alta, [fazer(12, 5, 0.0125)]
