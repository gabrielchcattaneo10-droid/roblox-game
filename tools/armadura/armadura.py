"""Armadura de hoplita esculpida (enfeite do suporte de armadura em src/server/Ambiente.luau).

Referências do usuário: elmo coríntio de bronze com gravuras de volutas e crista vermelha; couraça anatômica com
detalhes dourados, ombreiras em lâminas, saiote de tiras de couro (pteruges) e grevas.

Cada malha é um MeshPart de uma cor só (o jogo pinta), por isso o dourado fica em malhas separadas:
  Elmo, ElmoOuro, Crista              -> elmo coríntio (casco com as aberturas em T, volutas em relevo, crista)
  Couraca, CouracaOuro                -> couraça musculosa, bordas, medalhão, volutas e cinto
  Ombreiras, OmbreirasOuro            -> quatro lâminas em cada ombro, com a beirada dourada
  TiraCouro, TiraVermelha, TiraOuro   -> as duas camadas de tiras do saiote e as tachas
  Grevas, GrevasOuro                  -> caneleiras com o joelho e a panturrilha, penduradas no poste

Espaço: o do suporte (studs; origem no chão, no meio da base; X = direita, Y = cima, Z = TRÁS, a frente é -Z).
Cada malha sai centrada; o centro e o tamanho vão para src/shared/ArmaduraMalhas.luau.

Gera:
  assets/armadura.glb               -> Import 3D em ServerStorage > ModelosArmadura
  src/shared/ArmaduraMalhas.luau    -> centro e tamanho de cada malha

Uso (numpy, scipy, scikit-image e pyfqmr, como tools/musculos/pecas.py):
  python -I tools/armadura/armadura.py [previa.png]
"""
import json
import math
import os
import struct
import sys

import numpy as np

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SAIDA_GLB = os.path.join(RAIZ, "assets", "armadura.glb")
SAIDA_LUAU = os.path.join(RAIZ, "src", "shared", "ArmaduraMalhas.luau")
MAX_TRI = 19500  # o Import 3D aceita até 20 mil triângulos por malha

ELMO = np.array([0.0, 6.45, 0.0])  # centro do crânio do elmo
PEITO = np.array([0.0, 4.35, 0.0])  # centro da couraça


# ---------------------------------------------------------------- ferramentas
def suave(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def uniao(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def casca(f, dentro, fora=0.0):
    """faixa entre f = -dentro e f = fora (a chapa de metal de uma superfície f)."""
    return np.maximum(f - fora, -(f + dentro))


def bossa(x, y, cx, cy, rx, ry, p=2.0):
    """almofada de 0 a 1: topo achatado, borda marcada (relevo de músculo, rebite)."""
    q = (np.abs((x - cx) / rx) ** p + np.abs((y - cy) / ry) ** p)
    return np.clip(1 - q, 0, 1) ** 0.55


class Grade:
    def __init__(self, lo, hi, passo):
        self.lo, self.passo = np.asarray(lo, float), passo
        eixos = [np.arange(a, b + passo, passo, dtype=np.float32) for a, b in zip(lo, hi)]
        self.X, self.Y, self.Z = np.meshgrid(*eixos, indexing="ij")

    def malha(self, f, alvo=MAX_TRI):
        from skimage.measure import marching_cubes
        f = np.asarray(f, np.float32)
        f[[0, -1], :, :] = f[:, [0, -1], :] = 1
        f[:, :, [0, -1]] = 1
        V, T, _n, _v = marching_cubes(f, 0.0, spacing=(self.passo,) * 3)
        V, T = simplificar(V + self.lo, T, alvo)
        # triângulos virados para fora (volume com sinal positivo)
        vol = np.einsum("ij,ij->i", V[T[:, 0]], np.cross(V[T[:, 1]], V[T[:, 2]])).sum()
        return V, (T if vol > 0 else T[:, ::-1])


def simplificar(V, T, alvo):
    if len(T) > alvo:
        import pyfqmr
        s = pyfqmr.Simplify()
        s.setMesh(V, T)
        s.simplify_mesh(target_count=alvo, aggressiveness=4, preserve_border=True, verbose=0)
        V, T, _ = s.getMesh()
    return np.asarray(V, float), np.asarray(T, np.int64)


def amostrar(pts, passo=0.004):
    """polilinha -> pontos a cada "passo" (para a distância por KD-tree)."""
    pts = np.asarray(pts, float)
    saida = [pts[:1]]
    for a, b in zip(pts[:-1], pts[1:]):
        n = max(1, int(np.linalg.norm(b - a) / passo))
        saida.append(a + (b - a) * (np.arange(1, n + 1) / n)[:, None])
    return np.concatenate(saida)


def voluta(c, r0, voltas, sentido, ang0, fim=0.18):
    """espiral (enrolando para dentro) a partir do ângulo ang0, raio r0 até r0*fim."""
    t = np.linspace(0, 1, int(160 * voltas))
    a = ang0 + sentido * t * voltas * 2 * math.pi
    r = r0 * fim ** t
    return np.c_[c[0] + r * np.cos(a), c[1] + r * np.sin(a)]


def ramo(a, b, curva, n=60):
    """arco de a até b, empenado para o lado por "curva" (fração do comprimento)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.linspace(0, 1, n)[:, None]
    d = b - a
    perp = np.array([-d[1], d[0]])
    return a + d * t + perp * curva * 4 * t * (1 - t)


def vinha(a, b, curva, volutas):
    """um ramo de a até b e, ao longo dele, volutas (t ao longo do ramo, raio, voltas, lado, sentido)."""
    caule = ramo(a, b, curva, 120)
    linhas = [caule]
    for t, r, voltas, lado, sentido in volutas:
        i = int(t * (len(caule) - 1))
        p = caule[i]
        tg = caule[min(i + 1, len(caule) - 1)] - caule[max(i - 1, 0)]
        tg /= np.linalg.norm(tg)
        nrm = np.array([-tg[1], tg[0]]) * lado
        c = p + nrm * r
        ang0 = math.atan2(p[1] - c[1], p[0] - c[0])
        linhas.append(voluta(c, r, voltas, sentido, ang0))
    return linhas


def distancia_tracos(P2, linhas):
    """distância (2D) de cada ponto até a curva mais perto."""
    from scipy.spatial import cKDTree
    pts = np.concatenate([amostrar(l) for l in linhas])
    d, _ = cKDTree(pts).query(P2, workers=-1)
    return d


def relevo_ouro(f, mascara, d2, largura, alto=0.018, fundo=0.012):
    """traço em relevo sobre a superfície f: só onde mascara, com d2 = distância 2D até o traço."""
    g = np.ones_like(f)
    g[mascara] = np.maximum(casca(f[mascara], fundo, alto), d2[mascara] - largura)
    return g


# ---------------------------------------------------------------- elmo coríntio
# (espaço do elmo: origem no centro do crânio)
def _elmo_campos(X, Y, Z):
    th = np.arctan2(X, -Z)  # 0 = frente, +-pi = nuca
    a = np.abs(th)
    s = np.clip(-Y / 0.95, 0, 1)
    # casco de cima (elipsoide) + a parte de baixo, que desce até o queixo, aperta na frente e abre na nuca
    q = np.sqrt((X / 0.58) ** 2 + (Y / 0.68) ** 2 + (Z / 0.68) ** 2)
    domo = (q - 1) * 0.6
    w = suave(Z, -0.25, 0.25)
    rx = (0.58 - 0.07 * s ** 1.4) * (1 - w) + (0.58 + 0.05 * s ** 2) * w
    rz = np.where(Z < 0, 0.68 - 0.12 * s ** 1.3, 0.68 + 0.16 * s ** 2)
    loft = (np.sqrt((X / rx) ** 2 + (Z / rz) ** 2) - 1) * np.minimum(rx, rz)
    fora = uniao(domo, np.maximum(loft, Y), 0.02)
    # beirada de baixo: queixo na frente, o recorte da orelha e o protetor da nuca
    ybot = -0.97 + 0.17 * suave(a, 1.55, 2.3) + 0.3 * np.exp(-((a - 1.75) / 0.24) ** 2) + 0.05 * suave(a, 0.2, 1.1)
    # aberturas (vista de frente): olhos amendoados, a fenda entre as faces e o protetor do nariz
    lx = np.abs(X) - 0.205
    ly = Y + 0.13 + 0.16 * lx  # a ponta de fora do olho desce
    olho = ((np.abs(lx / 0.17) ** 1.7 + np.abs(ly / 0.072) ** 2) ** 0.5 - 1) * 0.072
    larg = 0.10 - 0.045 * suave(-Y, 0.25, 0.95)
    fenda = np.maximum(np.abs(X) - larg, Y + 0.21)
    nariz = np.where(Y > -0.36, np.abs(X), np.sqrt(X ** 2 + (Y + 0.36) ** 2)) - 0.05
    abertura = np.maximum(np.minimum(olho, fenda), -np.maximum(nariz, Y - 0.05))
    abertura = np.maximum(abertura, Z + 0.12)  # só na frente
    # sobrancelhas em relevo em cima dos olhos e uma quina no meio do casco (onde vai a crista)
    sob = 0.028 * np.exp(-((olho - 0.045) / 0.025) ** 2) * (ly > 0) * (Z < 0)
    fora = fora - sob
    return fora, ybot, abertura, th


def elmo(previa=False):
    g = Grade((-0.72, -1.05, -0.82), (0.72, 1.4, 1.15), 0.009 if not previa else 0.016)
    X, Y, Z = g.X, g.Y, g.Z
    fora, ybot, abertura, th = _elmo_campos(X, Y, Z)
    corte = ybot - Y
    metal = np.maximum(np.maximum(casca(fora, 0.05), corte), -abertura)
    saida = {"Elmo": g.malha(metal)}

    # ouro: borda em volta das aberturas, faixa na beirada de baixo, volutas nas faces e uma fita na testa
    perto = (np.abs(fora) < 0.03) & (corte < 0) & (abertura > 0)
    u, v = th * 0.62, Y
    linhas = []
    for lado in (1, -1):
        # face: um ramo descendo pela bochecha, volutas para os dois lados
        for l in vinha((0.36, -0.30), (0.62, -0.86), 0.12,
                       [(0.12, 0.07, 1.6, 1, 1), (0.42, 0.06, 1.5, -1, -1), (0.7, 0.055, 1.4, 1, 1), (0.95, 0.05, 1.3, -1, -1)]):
            linhas.append(l * [lado, 1])
        # nuca e lateral de trás: duas volutas grandes
        for l in vinha((0.95, -0.12), (1.25, -0.55), -0.1, [(0.3, 0.08, 1.7, 1, 1), (0.85, 0.07, 1.5, -1, -1)]):
            linhas.append(l * [lado, 1])
        # testa: fita ondulada saindo do meio com volutas pequenas
        for l in vinha((0.02, 0.17), (0.5, 0.12), -0.05, [(0.3, 0.045, 1.4, 1, 1), (0.65, 0.04, 1.4, -1, -1), (0.95, 0.04, 1.3, 1, 1)]):
            linhas.append(l * [lado, 1])
    d2 = np.full(X.shape, 9.0, np.float32)
    d2[perto] = distancia_tracos(np.c_[u[perto], v[perto]], linhas)
    traco = relevo_ouro(fora, perto, d2, 0.013)
    borda = np.maximum(casca(fora, 0.012, 0.02), np.abs(abertura - 0.032) - 0.016)
    beira = np.maximum(casca(fora, 0.012, 0.02), np.abs(corte + 0.04) - 0.018)
    # suporte da crista: uma quilha dourada no meio do casco, da testa até a nuca
    phi = np.arctan2(-Z, Y)  # no plano do meio: 0 = topo, + = frente, - = trás
    suporte = np.maximum(np.maximum(np.abs(X) - 0.05, casca(fora, 0.01, 0.07)), 0.22 - Y + 0.25 * np.clip(Z, 0, None))
    suporte = np.maximum(suporte, (phi - 0.85) * 0.7)  # não passa da frente da crista
    ouro = np.minimum(np.minimum(traco, borda), np.minimum(beira, suporte))
    ouro = np.maximum(ouro, -abertura)
    ouro = np.maximum(ouro, corte - 0.005)
    saida["ElmoOuro"] = g.malha(ouro)

    # crista: leque de crina no plano do meio, alta em cima e caindo atrás da nuca; fios em sulcos
    rho = np.sqrt(Y ** 2 + Z ** 2)
    env = np.exp(-((phi + 0.35) / 0.95) ** 2)
    rout = 0.7 + 0.55 * env + 0.022 * np.sin(phi * 57) + 0.06 * suave(-phi, 1.2, 2.3)
    hw = 0.11 - 0.05 * np.clip((rho - 0.66) / 0.55, 0, 1) + 0.012 * np.abs(np.sin(phi * 80))
    crista = np.maximum(np.maximum(np.abs(X) - hw, rho - rout), 0.6 - rho)
    crista = np.maximum(crista, np.maximum((phi - 0.95) * rho, (-2.35 - phi) * rho))
    crista = np.maximum(crista, -(fora + 0.02))  # só por fora do casco (senão aparece pelos olhos)
    saida["Crista"] = g.malha(crista)
    return {k: (V + ELMO, T) for k, (V, T) in saida.items()}


# ---------------------------------------------------------------- couraça e ombreiras
# (espaço da couraça: origem no centro dela)
SUPER = 2.4  # expoente da seção (caixa bem arredondada)


def _secao(X, Z, a, bf, bb):
    """distância (aprox.) até a seção superelíptica de meia-largura a, frente bf e trás bb."""
    b = np.where(Z < 0, bf, bb)
    q = (np.abs(X / a) ** SUPER + np.abs(Z / b) ** SUPER) ** (1 / SUPER)
    return (q - 1) * np.minimum(a, b)


def _segmento(x, y, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d), 0, 1)
    return np.sqrt((x - a[0] - t * d[0]) ** 2 + (y - a[1] - t * d[1]) ** 2)


def _couraca_campos(X, Y, Z):
    ys = [-1.2, -0.85, -0.45, 0.1, 0.55, 1.0]
    a = np.interp(Y, ys, [0.95, 0.86, 0.83, 0.92, 1.0, 0.98])
    bf = np.interp(Y, ys, [0.52, 0.49, 0.49, 0.54, 0.53, 0.42])
    bb = np.interp(Y, ys, [0.48, 0.46, 0.46, 0.47, 0.46, 0.4])
    lado = _secao(X, Z, a, bf, bb)
    topo = Y - (0.98 - 0.3 * np.abs(X) ** 2)
    fora = -uniao(-lado, -topo, 0.14)  # ombros arredondados
    x, y = np.abs(X), Y
    frente, tras = suave(-Z, 0.05, 0.35), suave(Z, 0.05, 0.35)
    # músculos da frente: peitorais, seis gomos, a linha do quadril em V e o umbigo
    h = 0.10 * bossa(x, y, 0.43, 0.43, 0.42, 0.3, 2.4)
    for cy in (0.02, -0.29, -0.58):
        h += 0.05 * bossa(x, y, 0.175, cy, 0.145, 0.13, 2.6)
    h += 0.03 * np.exp(-(_segmento(x, y, (0.6, -0.42), (0.3, -0.98)) / 0.085) ** 2)
    h -= 0.03 * np.exp(-((x / 0.035) ** 2 + ((y + 0.8) / 0.045) ** 2))
    h *= frente
    # costas: escápulas, o sulco da coluna e a lombar
    h += tras * (0.06 * bossa(x, y, 0.42, 0.45, 0.36, 0.32)
                 - 0.03 * np.exp(-(x / 0.06) ** 2) * suave(y, -1.1, -0.9))
    fora = fora - h
    pescoco = np.maximum((np.sqrt((X / 0.34) ** 2 + ((Z - 0.03) / 0.3) ** 2) - 1) * 0.3, 0.45 - Y)
    braco = np.sqrt((x - 1.0) ** 2 + (Y - 0.32) ** 2 + (Z * 0.8) ** 2) - 0.33
    ybot = -1.15 - 0.06 * np.exp(-(X / 0.3) ** 2) * (Z < 0)
    return fora, pescoco, braco, ybot


def _ombreira_campos(X, Y, Z):
    """lâminas de cada ombro: uma casca sobre o deltoide cortada em faixas ao longo do eixo do braço; cada faixa
    abre para fora embaixo e cobre o começo da de baixo (em escama), com a beirada dourada."""
    x = np.abs(X)
    S = np.array([0.95, 0.42, 0.0])
    e = np.array([0.55, 1.0, 0.0])
    e /= np.linalg.norm(e)
    dx, dy, dz = x - S[0], Y - S[1], Z - S[2]
    alt = dx * e[0] + dy * e[1]  # altura ao longo do eixo (para cima e para dentro)
    q = np.sqrt((dx / 0.5) ** 2 + (dy / 0.56) ** 2 + (dz / 0.6) ** 2)
    base = (q - 1) * 0.52
    metal = np.ones_like(X)
    beira = np.ones_like(X)
    faixas = [(0.62, 0.2), (0.27, -0.06), (0.01, -0.3), (-0.23, -0.52)]
    for topo, fundo in faixas:
        abre = 0.055 * np.clip((topo - alt) / (topo - fundo), 0, 1) ** 1.5
        f = base - abre
        faixa = np.maximum(alt - topo, fundo - alt)
        lado = -0.3 - dx  # só do lado de fora (o de dentro fica na couraça)
        metal = np.minimum(metal, np.maximum(np.maximum(casca(f, 0.035), faixa), lado))
        beira = np.minimum(beira, np.maximum(np.maximum(casca(f, 0.045, 0.014), np.abs(alt - fundo - 0.028) - 0.028), lado))
    return metal, beira


def couraca(previa=False):
    g = Grade((-1.62, -1.28, -0.78), (1.62, 1.42, 0.74), 0.012 if not previa else 0.02)
    X, Y, Z = g.X, g.Y, g.Z
    fora, pescoco, braco, ybot = _couraca_campos(X, Y, Z)
    corte = ybot - Y
    metal = np.maximum(np.maximum(casca(fora, 0.06), corte), np.maximum(-pescoco, -braco))
    saida = {"Couraca": g.malha(metal)}

    # ouro: bordas enroladas (pescoço, cavas e barra), a onda grega em cima da barra, volutas nos flancos e o
    # medalhão no peito
    chapa = casca(fora, 0.075, 0.022)
    borda = np.minimum(np.abs(pescoco - 0.035) - 0.035, np.abs(braco - 0.035) - 0.035)
    borda = np.maximum(np.maximum(chapa, borda), np.maximum(-pescoco, -braco))
    barra = np.maximum(casca(fora, 0.085, 0.03), np.abs(corte + 0.05) - 0.05)
    perto = (np.abs(fora) < 0.03) & (corte < -0.02)
    th = np.arctan2(X, -Z)
    u, v = th * 0.75, Y
    linhas = []
    onda = np.linspace(-2.6, 2.6, 2400)
    linhas.append(np.c_[onda, -0.97 + 0.03 * np.sin(onda / 0.16 * 2 * math.pi)])
    linhas.append(np.c_[onda, np.full_like(onda, -1.02)])
    linhas.append(np.c_[onda, np.full_like(onda, -0.92)])
    for lado in (1, -1):
        for l in vinha((0.6, 0.12), (0.52, -0.82), 0.08,
                       [(0.1, 0.06, 1.5, 1, 1), (0.35, 0.055, 1.5, -1, -1), (0.6, 0.05, 1.4, 1, 1), (0.85, 0.045, 1.3, -1, -1)]):
            linhas.append(l * [lado, 1])
    # medalhão: anel e roseta de oito pétalas
    linhas.append(np.c_[0.16 * np.cos(np.linspace(0, 2 * math.pi, 300)), 0.72 + 0.16 * np.sin(np.linspace(0, 2 * math.pi, 300))])
    for k in range(8):
        a = k * math.pi / 4
        linhas.append(voluta((0.07 * math.cos(a), 0.72 + 0.07 * math.sin(a)), 0.05, 1.1, 1, a + math.pi, 0.3))
    d2 = np.full(X.shape, 9.0, np.float32)
    d2[perto] = distancia_tracos(np.c_[u[perto], v[perto]], linhas)
    d2 = np.where(Z < 0.25, d2, np.where(np.abs(v + 0.97) < 0.08, d2, 9.0))  # volutas e medalhão só na frente
    traco = relevo_ouro(fora, perto, d2, 0.014)
    ouro = np.minimum(np.minimum(borda, barra), traco)
    saida["CouracaOuro"] = g.malha(ouro)

    lam, beira = _ombreira_campos(X, Y, Z)
    saida["Ombreiras"] = g.malha(lam)
    saida["OmbreirasOuro"] = g.malha(beira)
    return {k: (V + PEITO, T) for k, (V, T) in saida.items()}


# ---------------------------------------------------------------- saiote (pteruges)
def saiote(previa=False):
    g = Grade((-1.3, -2.2, -0.9), (1.3, -0.92, 0.9), 0.011 if not previa else 0.02)
    X, Y, Z = g.X, g.Y, g.Z
    t = np.clip((-1.0 - Y) / 1.1, 0, 1)
    rd = _secao(X, Z, 0.95 + 0.2 * t, 0.52 + 0.14 * t, 0.48 + 0.14 * t)
    th = np.arctan2(X, -Z)
    saida = {}
    tachas = np.ones_like(X)
    for nome, o, n, fase, y0, y1 in (("TiraVermelha", 0.02, 20, 0.0, -1.0, -2.1), ("TiraCouro", 0.08, 20, 0.5, -1.0, -1.75)):
        d = th / (2 * math.pi / n) - fase
        arco = (d - np.round(d)) * (2 * math.pi / n) * 0.78
        hw, hh, cr = 0.085, (y0 - y1) / 2, 0.06
        qx, qy = np.abs(arco) - hw + cr, np.abs(Y - (y0 + y1) / 2) - hh + cr
        ret = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) + np.minimum(np.maximum(qx, qy), 0) - cr
        tira = np.maximum(np.abs(rd - o) - 0.024, ret)
        saida[nome] = g.malha(tira)
        tachas = np.minimum(tachas, np.sqrt(arco ** 2 + (Y - y1 - 0.12) ** 2 + (rd - o - 0.02) ** 2) - 0.036)
    saida["TiraOuro"] = g.malha(tachas)
    return {k: (V + PEITO, T) for k, (V, T) in saida.items()}


# ---------------------------------------------------------------- grevas
def grevas(previa=False):
    g = Grade((-0.72, 0.78, -0.42), (0.72, 2.45, 0.3), 0.009 if not previa else 0.016)
    X, Y, Z = g.X, g.Y, g.Z
    x = np.abs(X) - 0.38  # cada greva no seu lado (espelhada)
    xl = np.abs(x)
    y = Y - 1.6
    ys = [-0.8, -0.6, -0.2, 0.15, 0.45, 0.8]
    a = np.interp(y, ys, [0.19, 0.17, 0.22, 0.25, 0.22, 0.24])
    bf = np.interp(y, ys, [0.18, 0.17, 0.2, 0.21, 0.2, 0.22])
    fora = _secao(x, Z + 0.02, a, bf, bf)
    h = 0.05 * bossa(xl, y, 0.0, 0.55, 0.13, 0.12) + 0.018 * np.exp(-(xl / 0.035) ** 2) * suave(-y, -0.4, 0.4)
    h += 0.035 * bossa(xl, y, 0.15, 0.1, 0.1, 0.3)
    fora = fora - h * suave(-Z, -0.05, 0.15)
    limite = np.maximum(np.abs(y) - 0.74, Z - 0.1)  # aberta atrás
    metal = np.maximum(casca(fora, 0.04), limite)
    saida = {"Grevas": g.malha(metal)}
    chapa = casca(fora, 0.05, 0.016)
    beira = np.maximum(chapa, np.maximum(np.abs(limite + 0.035) - 0.035, limite))
    perto = (np.abs(fora) < 0.025) & (limite < -0.02)
    th = np.arctan2(x, -Z)
    linhas = []
    for s in (1, -1):  # duas volutas no joelho, viradas para o meio
        linhas.append(voluta((0.12 * s, 0.58), 0.09, 1.7, s, 0.0 if s > 0 else math.pi))
    d2 = np.full(X.shape, 9.0, np.float32)
    d2[perto] = distancia_tracos(np.c_[(th * 0.22)[perto], y[perto]], linhas)
    ouro = np.minimum(beira, relevo_ouro(fora, perto, d2, 0.012))
    saida["GrevasOuro"] = g.malha(ouro)
    return saida


# ---------------------------------------------------------------- montar e salvar
# triângulos de cada malha: são sete armaduras no mapa, então só o elmo e o ouro fino ficam com muitos
ALVO = dict(Elmo=14000, ElmoOuro=15000, Crista=9000, Couraca=12000, CouracaOuro=15000, Ombreiras=9000,
            OmbreirasOuro=6000, TiraVermelha=5000, TiraCouro=5000, TiraOuro=3000, Grevas=7000, GrevasOuro=8000)


def pecas(previa=False):
    tudo = {}
    tudo.update(elmo(previa))
    tudo.update(couraca(previa))
    tudo.update(saiote(previa))
    tudo.update(grevas(previa))
    return {nome: simplificar(V, T, ALVO[nome]) for nome, (V, T) in tudo.items()}


def normais_suaves(V, T):
    n = np.zeros_like(V)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    for k in range(3):
        np.add.at(n, T[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def escrever_glb(lista):
    binario = bytearray()
    accessors, views, meshes, nodes = [], [], [], []

    def bloco(arr, target, **extra):
        ini = len(binario)
        binario.extend(arr.tobytes())
        binario.extend(b"\0" * ((4 - len(binario) % 4) % 4))
        views.append(dict(buffer=0, byteOffset=ini, byteLength=arr.nbytes, target=target))
        accessors.append(dict(bufferView=len(views) - 1, count=len(arr), **extra))
        return len(accessors) - 1

    for nome, V, T in lista:
        pos = V.astype("<f4")
        nor = normais_suaves(V, T).astype("<f4")
        ip = bloco(pos, 34962, componentType=5126, type="VEC3", min=pos.min(0).tolist(), max=pos.max(0).tolist())
        inn = bloco(nor, 34962, componentType=5126, type="VEC3")
        ii = bloco(T.astype("<u4").ravel(), 34963, componentType=5125, type="SCALAR")
        meshes.append(dict(name=nome, primitives=[dict(attributes=dict(POSITION=ip, NORMAL=inn), indices=ii, material=0)]))
        nodes.append(dict(name=nome, mesh=len(meshes) - 1))
    gltf = dict(
        asset=dict(version="2.0", generator="armadura.py"), scene=0,
        scenes=[dict(name="Armadura", nodes=list(range(len(nodes))))],
        nodes=nodes, meshes=meshes, accessors=accessors, bufferViews=views, buffers=[dict(byteLength=len(binario))],
        materials=[dict(name="Metal", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0, roughnessFactor=1))],
    )
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    with open(SAIDA_GLB, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binario)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(binario), 0x004E4942) + bytes(binario))
    print(f"{SAIDA_GLB}: {len(nodes)} malhas")


def escrever_luau(info):
    def v(a):
        return "Vector3.new(" + ", ".join(f"{x:.4f}" for x in a) + ")"
    linhas = [
        "--!strict",
        "-- GERADO por tools/armadura/armadura.py (não edite à mão: mude lá e gere de novo).",
        "-- Malhas da armadura de enfeite (Import 3D de assets/armadura.glb em ServerStorage > ModelosArmadura):",
        "-- centro no espaço do suporte (chão, meio da base; a frente é -Z) e tamanho de cada uma.",
        "return {",
    ]
    for nome, c, t in info:
        linhas.append(f"\t{nome} = {{ centro = {v(c)}, tamanho = {v(t)} }},")
    linhas.append("}")
    open(SAIDA_LUAU, "w", encoding="utf-8").write("\n".join(linhas) + "\n")
    print(SAIDA_LUAU)


if __name__ == "__main__":
    tudo = pecas()
    lista, info = [], []
    for nome, (V, T) in tudo.items():
        lo, hi = V.min(0), V.max(0)
        meio = (lo + hi) / 2
        lista.append((nome, V - meio, T))
        info.append((nome, meio, hi - lo))
        print(f"{nome:14s} {len(T):6d} triângulos, centro {meio.round(3)}, tamanho {(hi - lo).round(3)}")
    escrever_glb(lista)
    escrever_luau(info)
