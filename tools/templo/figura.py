"""Base das estátuas do Templo do Olimpo: o corpo do MakeHuman (CC0, assets/makehuman) posto em pose e levado para um
campo de distância (SDF), onde barba, cabelo, panos e armas se fundem com ele.

Espaço da escultura: unidades do MakeHuman (o corpo tem 17,5 de altura), y para cima, +z a frente, +x a ESQUERDA da
figura. exportar() em estatuas.py vira tudo para o Roblox (frente em -Z) e põe em studs.
"""
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, ".."))
sys.path.insert(0, os.path.join(AQUI, "..", "armadura"))
import makehuman as mh  # noqa: E402
from armadura import Grade, uniao, suave, simplificar  # noqa: E402,F401

V3 = lambda *a: np.array(a, float)  # noqa: E731


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def rodar(eixo, graus):
    a, (x, y, z) = np.radians(graus), unit(eixo)
    c, s = np.cos(a), np.sin(a)
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * K + (1 - c) * K @ K


def euler(x=0, y=0, z=0):
    return rodar((0, 1, 0), y) @ rodar((1, 0, 0), x) @ rodar((0, 0, 1), z)


def alinhar(a, b):
    a, b = unit(a), unit(b)
    e = np.cross(a, b)
    s, c = np.linalg.norm(e), a @ b
    if s < 1e-6:
        return np.eye(3) if c > 0 else rodar((1, 0, 0), 180)
    return rodar(e, np.degrees(np.arctan2(s, c)))


_cache, _globos = {}, {}


def base(musculo=1.0, largura=1.0, mulher=False):
    """corpo parado (pose A) com ossos e pesos. musculo: -1 magro, 0 normal, 1 forte. mulher: rosto feminino."""
    chave = (musculo, largura, mulher)
    if chave in _cache:
        return _cache[chave]
    V, F, G = mh.ler_obj()
    n = len(V)
    X = V + mh.ler_alvo("homem", n) + (1 - abs(musculo)) * mh.ler_alvo("normal", n) \
        + abs(musculo) * mh.ler_alvo("forte" if musculo > 0 else "magro", n)
    if largura != 1:  # ombros mais estreitos (Atena)
        X[:, 0] *= 1 - (1 - largura) * suave(X[:, 1], 2.5, 5.5)
    J = mh.juntas_mh(X, F, G)
    olhos = [f for f, g in zip(F, G) if g in ("helper-l-eye", "helper-r-eye")]
    vo = np.array(sorted({i for f in olhos for i in f}))
    if mulher:  # o rosto quase neutro do MakeHuman, encaixado no lugar do rosto de homem
        M = V + 0.3 * mh.ler_alvo("homem", n)
        corpo_ = np.array(sorted({i for f, g in zip(F, G) if g == "body" for i in f}))
        topo = corpo_[X[corpo_, 1].argmax()]
        eM, eX = M[vo].mean(0), X[vo].mean(0)
        k = (X[topo, 1] - eX[1]) / (M[topo, 1] - eM[1])
        w = suave(X[:, 1], 6.75, 7.35)[:, None]
        X = X + w * ((M - eM) * k * (0.97, 1, 1) + eX - X)
    # olhos maiores (as estátuas são vistas de longe): estica a pele em volta de cada um, e o globo junto
    for l in (1, -1):
        g = X[vo[X[vo, 0] * l > 0]]
        o = (g.min(0) + g.max(0)) / 2
        d = np.linalg.norm((X - o) * (1, 1.25, 1), axis=1)
        aum = 1 + 0.2 * (1 - suave(d, 0.15, 0.36)) * suave(X[:, 0] * l, 0.07, 0.16)
        X = np.where((d < 0.5)[:, None], o + (X - o) * np.c_[aum, aum, 1 + (aum - 1) * 0.35], X)
    globos = [X[vo[X[vo, 0] * l > 0]] for l in (1, -1)]
    globos = [((g.min(0) + g.max(0)) / 2, float(g[:, 0].max() - g[:, 0].min()) / 2) for g in globos]
    faces = [f for f, g in zip(F, G) if g == "body"]
    usados = np.array(sorted({i for f in faces for i in f}))
    novo = -np.ones(n, int)
    novo[usados] = np.arange(len(usados))
    T = np.array([[novo[f[0]], novo[f[k]], novo[f[k + 1]]] for f in faces for k in range(1, len(f) - 1)])
    X = X[usados]
    # ossos: nome -> (pai, junta de início, junta de fim, raio)
    O = {"quadril": (None, "pelvis", "spine-3", 1.5), "ventre": ("quadril", "spine-3", "spine-1", 1.6),
         "peito": ("ventre", "spine-1", "neck", 1.9), "pescoco": ("peito", "neck", "head", 0.7),
         "cabeca": ("pescoco", "head", "head-2", 1.1)}
    for l in "lr":
        O[l + "clavicula"] = ("peito", l + "-clavicle", l + "-shoulder", 0.7)
        O[l + "braco"] = (l + "clavicula", l + "-shoulder", l + "-elbow", 0.75)
        O[l + "ante"] = (l + "braco", l + "-elbow", l + "-hand", 0.55)
        O[l + "mao"] = (l + "ante", l + "-hand", l + "-finger-3-1", 0.42)
        for d in range(1, 6):
            for s in range(1, 4):
                O[f"{l}d{d}{s}"] = (l + "mao" if s == 1 else f"{l}d{d}{s - 1}", f"{l}-finger-{d}-{s}", f"{l}-finger-{d}-{s + 1}", 0.17)
        O[l + "coxa"] = ("quadril", l + "-upper-leg", l + "-knee", 1.05)
        O[l + "canela"] = (l + "coxa", l + "-knee", l + "-ankle", 0.75)
        O[l + "pe"] = (l + "canela", l + "-ankle", l + "-foot-2", 0.5)
    nomes = list(O)
    D = np.zeros((len(X), len(nomes)))
    for i, k in enumerate(nomes):
        a, b = J[O[k][1]], J[O[k][2]]
        t = np.clip((X - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        D[:, i] = np.linalg.norm(X - a - t[:, None] * (b - a), axis=1) / O[k][3]
        if k[0] in "lr" and k[1:] != "clavicula":  # nada de um lado puxa o outro
            D[(X[:, 0] < 0.02) if k[0] == "l" else (X[:, 0] > -0.02), i] += 9
    # o rosto inteiro é do osso da cabeça (o nariz e o queixo ficam mais perto do peito e entortavam)
    D[X[:, 1] > np.interp(X[:, 2], [-0.6, 0.3, 0.9], [7.7, 7.35, 6.95]), nomes.index("cabeca")] = -1
    W = np.eye(len(nomes))[D.argmin(1)]
    from scipy.sparse import coo_matrix, diags
    i = np.r_[T[:, 0], T[:, 1], T[:, 2], T[:, 1], T[:, 2], T[:, 0]]
    j = np.r_[T[:, 1], T[:, 2], T[:, 0], T[:, 0], T[:, 1], T[:, 2]]
    A = coo_matrix((np.ones(len(i)), (i, j)), (len(X),) * 2).tocsr()
    A.data[:] = 1
    A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    for _ in range(9):
        W = 0.5 * W + 0.5 * (A @ W)
    # estátua: músculos mais marcados (afasta da versão alisada) e braços e pernas um pouco mais grossos
    L = X
    for _ in range(26):
        L = 0.4 * L + 0.6 * (A @ L)
    corpo_ = 1 - suave(X[:, 1], 6.3, 7.0) * (np.abs(X[:, 0]) < 1.3)
    dedo = W[:, [i for i, k in enumerate(nomes) if k[1:4] in ("mao", "pe") or (k[1] == "d" and len(k) == 4)]].sum(1)
    d = X - L
    n = np.linalg.norm(d, axis=1, keepdims=True)
    d = d / np.maximum(n, 1e-9) * np.minimum(n * 1.4, 0.26)
    for _ in range(7):  # (sem isto a pele rasga nas dobras)
        d = 0.4 * d + 0.6 * (A @ d)
    if musculo > 0:
        X = X + d * (corpo_ * (1 - np.clip(dedo * 1.5, 0, 1)))[:, None]
    _cache[chave] = (X, T, J, O, nomes, W)
    _globos[chave] = globos
    return _cache[chave]


class Figura:
    """pose: osso -> direção no mundo (membros) ou (x, y, z) graus (quadril, ventre, peito, pescoco, cabeca).
    haste: lado -> direção do cabo que a mão segura (o polegar fica para a ponta de cima). punho: lados fechados."""

    def __init__(self, pose, haste=None, punho="", musculo=1.25, largura=1.0, dedos=None, mulher=False):
        X, T, J, O, nomes, W = base(musculo, largura, mulher)
        self.X0, self.globos = X, _globos[(musculo, largura, mulher)]
        haste, self.J0, self.T = haste or {}, J, T
        R, P = {}, {}
        for k in nomes:
            pai, a, b, _ = O[k]
            Rp = R[pai] if pai else np.eye(3)
            P[k] = J[a] if pai is None else P[pai] + Rp @ (J[a] - J[O[pai][1]])
            alvo = pose.get(k)
            if k in ("quadril", "ventre", "peito", "pescoco", "cabeca"):
                R[k] = Rp @ euler(*alvo) if alvo is not None else Rp
            elif alvo is not None:
                R[k] = alinhar(Rp @ (J[b] - J[a]), alvo) @ Rp
            else:
                R[k] = Rp
            l = k[0]
            if k[1:] == "ante" and l in haste:  # torce o antebraço até a mão poder fechar em volta do cabo
                u = unit(R[k] @ (J[b] - J[a]))
                w = R[k] @ unit(J[l + "-finger-2-1"] - J[l + "-finger-5-1"])
                h = np.asarray(haste[l], float)
                w, h = w - u * (w @ u), h - u * (h @ u)
                if np.linalg.norm(h) > 0.2:
                    ang = np.degrees(np.arctan2(np.cross(w, h) @ u, w @ h))
                    R[k] = rodar(u, ang) @ R[k]
                    self.torcao = ang
            if k[1:] == "mao" and l in haste and alvo is None:
                R[k] = alinhar(R[k] @ (J[l + "-finger-2-1"] - J[l + "-finger-5-1"]), haste[l]) @ R[k]
            if k[1] == "d" and len(k) == 4:
                fecha = 1.0 if l in punho or l in haste else (dedos or 0.15)
                nos = np.array([J[f"{l}-finger-{d}-1"] for d in range(2, 6)])
                meio = nos.mean(0)
                normal = np.cross(nos[0] - nos[3], meio - J[l + "-hand"])
                if normal @ (J[l + "-finger-1-4"] - meio) < 0:
                    normal = -normal
                d0 = unit(J[b] - J[a])
                if k[2] != "1":
                    ang = {"1": 72, "2": 92, "3": 55}[k[3]] * fecha
                    R[k] = Rp @ rodar(np.cross(d0, normal), ang)
                elif fecha > 0.5:
                    R[k] = Rp @ rodar(np.cross(d0, J[l + "-finger-3-2"] + unit(normal) * 0.7 - J[a]), {"1": 12, "2": 30, "3": 40}[k[3]])
        self.R, self.P, self.O = R, P, O
        V = np.zeros_like(X)
        for i, k in enumerate(nomes):
            V += W[:, i:i + 1] * ((X - J[O[k][1]]) @ R[k].T + P[k])
        self.V = V

    def junta(self, osso, ponta=False):
        a = self.O[osso]
        return self.P[osso] + (self.R[osso] @ (self.J0[a[2]] - self.J0[a[1]]) if ponta else 0)

    def pega(self, l):
        """centro do cabo dentro da mão fechada."""
        ks = [f"{l}d{d}2" for d in range(2, 6)]
        nos = np.mean([self.P[f"{l}d{d}1"] for d in range(2, 6)], axis=0)
        return (nos + np.mean([self.junta(k, True) for k in ks], axis=0)) / 2

    def ponto(self, osso, p):
        """ponto do corpo parado (pose A) -> onde ele está na pose, preso no osso."""
        return self.P[osso] + (np.atleast_2d(p) - self.J0[self.O[osso][1]]) @ self.R[osso].T

    def local(self, osso, P):
        """pontos do mundo -> espaço do corpo parado, preso no osso."""
        return (P - self.P[osso]) @ self.R[osso] + self.J0[self.O[osso][1]]

    def chao(self):
        return self.V[:, 1].min()


class Campo:
    """grade em volta da peça; P são os pontos (n, 3). Os campos são vetores do mesmo tamanho."""

    def __init__(self, lo, hi, passo):
        self.g = Grade(lo, hi, passo)
        self.forma = self.g.X.shape
        self.P = np.c_[self.g.X.ravel(), self.g.Y.ravel(), self.g.Z.ravel()]
        self.x, self.y, self.z = self.P.T

    def malha(self, f, alvo):
        return self.g.malha(f.reshape(self.forma), alvo)

    def corpo(self, V, T):
        """distância com sinal até uma malha fechada (amostras densas + normal da mais perto)."""
        for _ in range(3):  # quebra os triângulos grandes
            e = np.stack([np.linalg.norm(V[T[:, (k + 1) % 3]] - V[T[:, k]], axis=1) for k in range(3)], 1)
            g = e.max(1) > 0.14
            if not g.any():
                break
            t, k = T[g], e[g].argmax(1)
            i = np.arange(len(t))
            a, b, c = t[i, k], t[i, (k + 1) % 3], t[i, (k + 2) % 3]
            m = len(V) + i
            V = np.r_[V, (V[a] + V[b]) / 2]
            T = np.r_[T[~g], np.c_[a, m, c], np.c_[m, b, c]]
        nf = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        N = np.zeros_like(V)
        for k in range(3):
            np.add.at(N, T[:, k], nf)
        nn = np.linalg.norm(N, axis=1)
        ok = nn > 1e-12
        V, N = V[ok], N[ok] / nn[ok, None]
        d, i = cKDTree(V).query(self.P, workers=8)
        lado = np.einsum("ij,ij->i", self.P - V[i], N[i])
        # longe da superfície a normal engana (dobras da mão, orelha): fora é o que se liga à borda da grade
        from scipy.ndimage import label
        corte = max(0.16, 1.8 * self.g.passo)
        rot, _n = label((d > corte).reshape(self.forma))
        rot = rot.ravel()
        fora = rot == rot[0]
        dentro = (rot > 0) & ~fora
        perto = d < 0.12  # perto da superfície a distância ao plano é mais lisa que a distância ao ponto
        f = np.where(perto, lado, np.where(lado < 0, -d, d))
        return np.where(fora, d, np.where(dentro, -d, f)).astype(np.float32)


# ------------------------------------------------ formas (P: n x 3)
def capsula(P, a, b, r1, r2=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.clip((P - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    r = r1 if r2 is None else r1 + (r2 - r1) * t
    return (np.linalg.norm(P - a - t[:, None] * (b - a), axis=1) - r).astype(np.float32)


def elipsoide(P, c, r, R=None):
    q = P - np.asarray(c, float)
    if R is not None:
        q = q @ R
    r = np.asarray(r, float)
    k0, k1 = np.linalg.norm(q / r, axis=1), np.linalg.norm(q / r ** 2, axis=1)
    return (k0 * (k0 - 1) / np.maximum(k1, 1e-6)).astype(np.float32)


def caixa(P, c, meia, R=None, canto=0.0):
    q = P - np.asarray(c, float)
    if R is not None:
        q = q @ R
    q = np.abs(q) - (np.asarray(meia, float) - canto)
    return (np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - canto).astype(np.float32)


def bolinhas(P, C, r, k=0.0):
    """união de esferas nos centros C (raios r)."""
    r = np.broadcast_to(r, len(C))
    d, i = cKDTree(C).query(P, k=min(4, len(C)), workers=8)
    e = d - r[i]
    if k:  # união suave das mais perto
        return (-k * np.log(np.exp(-e / k).sum(1) + 1e-30)).astype(np.float32)
    return e.min(1).astype(np.float32)


def espalhar(pts, passo, rng):
    """escolhe pontos a pelo menos "passo" um do outro."""
    pts = pts[rng.permutation(len(pts))]
    sai = []
    for p in pts:
        if not sai or np.min(np.linalg.norm(np.array(sai) - p, axis=1)) > passo:
            sai.append(p)
    return np.array(sai)


def base_de_eixo(d):
    """matriz com a coluna 1 (y) em d."""
    d = unit(d)
    x = unit(np.cross(d, (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0)))
    return np.c_[x, d, np.cross(x, d)]


def torneado(P, perfil):
    """sólido de revolução em volta do Y: perfil = [(raio, y), ...] de baixo para cima (polígono até o eixo)."""
    from skimage.draw import polygon2mask  # noqa: F401
    pts = np.r_[[[0, perfil[0][1]]], np.asarray(perfil, float), [[0, perfil[-1][1]]]]
    x, y = np.hypot(P[:, 0], P[:, 2]), P[:, 1]
    d, s = np.full(len(P), 1e9), np.ones(len(P))
    j = len(pts) - 1
    for i in range(len(pts)):
        e, w0, w1 = pts[j] - pts[i], x - pts[i][0], y - pts[i][1]
        if abs(pts[i][0]) + abs(pts[j][0]) > 1e-9:  # (a aresta do eixo não conta na distância)
            t = np.clip((w0 * e[0] + w1 * e[1]) / (e @ e), 0, 1)
            d = np.minimum(d, (w0 - e[0] * t) ** 2 + (w1 - e[1] * t) ** 2)
        c1, c2, c3 = y >= pts[i][1], y < pts[j][1], e[0] * w1 > e[1] * w0
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
        j = i
    return (s * np.sqrt(d)).astype(np.float32)
