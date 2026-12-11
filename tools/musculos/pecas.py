"""Músculos cartunescos: uma malha independente por músculo (ou por cabeça), esculpida sobre o corpo "Man" R15.

Cada músculo segue uma LINHA CENTRAL curva (o sentido das fibras) desenhada sobre a pele da parte do corpo (a "base").
Ao longo dela ele tem uma largura (pode ser diferente de cada lado, pontuda numa ponta e redonda na outra) e uma
altura; na seção, o topo é achatado e a borda pode ser seca (sulco marcado) ou macia (some na pele). Assim cada
peça tem o formato do músculo, e não de bola ou de caixa. A borda fica um pouco ENTERRADA na pele: a peça nasce de
dentro do corpo, sem fresta. Músculos vizinhos se sobrepõem um pouco, e onde se encontram fica o sulco da divisão.

Medidas no espaço da parte do corpo (studs, Size real do "Man", medido no Studio): X = direita do personagem,
Y = cima, Z = TRÁS (a frente é -Z). Os músculos dos dois lados são feitos no lado direito e espelhados.
Referências: a imagem do personagem musculoso (frente) e o modelo dele em ~/Downloads (costas).

Gera:
  assets/musculos_pecas.glb          -> para o Import 3D (ServerStorage > ModelosMusculos)
  src/shared/MusculosMalhas.luau     -> parte, centro e tamanho de cada peça, por grupo

Uso (precisa de numpy, scipy, scikit-image e pyfqmr):  python -I tools/musculos/pecas.py [arquivo.json]
  com o json, também salva as malhas (vértices/triângulos por peça) para a prévia no Studio.
"""
import json
import os
import struct
import sys

import numpy as np

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SAIDA_GLB = os.path.join(RAIZ, "assets", "musculos_pecas.glb")
SAIDA_LUAU = os.path.join(RAIZ, "src", "shared", "MusculosMalhas.luau")

ENTERRAR = 0.03  # quanto a borda fica dentro da pele (sem fresta entre a peça e o corpo)
FUNDO = 0.14  # até onde o fundo (escondido) entra no corpo
PASSO = 0.03  # espaço entre as fileiras da malha, ao longo do músculo (studs)
NS = 18  # fileiras na largura


def suave(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _alisar(xs, ys, de, ate, janela=0.15, n=400):
    """Tabela (xs -> ys) reamostrada e alisada: a malha do "Man" é chanfrada, e as quinas ondulariam o músculo."""
    X = np.linspace(de, ate, n)
    k = max(3, int(janela / (X[1] - X[0])) | 1)
    w = np.hanning(k + 2)[1:-1]
    Y = np.convolve(np.pad(np.interp(X, xs, ys), k // 2, mode="edge"), w / w.sum(), "valid")
    return lambda x: np.interp(x, X, Y)


# ---------------------------------------------------------------- bases (a pele onde o músculo assenta)
# UpperTorso do "Man": frente (z por altura), costas (z por altura) e topo (y pela distância do meio)
_frente_z = _alisar([-0.125, -0.047, 0.137, 0.505, 0.678, 0.804, 0.922, 1.009],
                    [-0.458, -0.508, -0.535, -0.530, -0.508, -0.452, -0.371, -0.258], -1.2, 1.3)
_costas_z = _alisar([-0.25, -0.116, 0.653, 0.783, 0.877, 0.94, 1.009],
                    [0.511, 0.539, 0.539, 0.528, 0.497, 0.444, 0.38], -1.2, 1.3)
_topo_y = _alisar([0.0, 0.28, 0.51, 0.693, 0.856, 0.894, 1.0], [1.009, 1.009, 0.999, 0.975, 0.94, 0.914, 0.85], -0.2, 1.2, 0.1)


def _chanfro(x):
    return suave(np.abs(x), 0.78, 0.9) * 0.035  # as laterais do tronco são chanfradas


def _campo(f, eixo, sinal):
    """Base que é um campo de altura: o eixo "eixo" da pele = f(os outros dois), o lado de fora no "sinal"."""
    outros = [i for i in range(3) if i != eixo]

    def base(p):
        a, b = p[:, 0], p[:, 1]
        e = 1e-3
        h = f(a, b)
        fa = (f(a + e, b) - f(a - e, b)) / (2 * e)
        fb = (f(a, b + e) - f(a, b - e)) / (2 * e)
        pt = np.zeros((len(p), 3))
        pt[:, outros[0]], pt[:, outros[1]], pt[:, eixo] = a, b, h
        n = np.zeros((len(p), 3))
        n[:, outros[0]], n[:, outros[1]], n[:, eixo] = -sinal * fa, -sinal * fb, sinal
        return pt, n / np.linalg.norm(n, axis=1, keepdims=True)
    return base


FRENTE = _campo(lambda x, y: _frente_z(y) + _chanfro(x), 2, -1)  # pontos (x, y)
COSTAS = _campo(lambda x, y: _costas_z(y) - _chanfro(x), 2, 1)  # pontos (x, y)
TOPO = _campo(lambda x, z: _topo_y(np.abs(x)) + 0 * z, 1, 1)  # pontos (x, z)


def base_elipsoide(centro, raios, polo, frente):
    """Base sobre um elipsoide (o ombro). Os pontos (u, v) são ângulos (radianos) a partir do polo, num mapa
    azimutal: u para a "frente" dada (+u = frente), v para fora e para baixo (a ponta do deltoide)."""
    centro, raios = np.array(centro, float), np.array(raios, float)
    P = np.array(polo, float) / np.linalg.norm(polo)
    eu = np.array(frente, float)
    eu -= (eu @ P) * P
    eu /= np.linalg.norm(eu)
    ev = np.cross(eu, P)
    if ev @ np.array([1.0, -1.0, 0.0]) < 0:
        ev = -ev

    def base(p):
        u, v = p[:, 0], p[:, 1]
        rho = np.maximum(np.hypot(u, v), 1e-9)
        d = np.cos(rho)[:, None] * P + (np.sin(rho) / rho)[:, None] * (u[:, None] * eu + v[:, None] * ev)
        n = d / raios
        return centro + d * raios, n / np.linalg.norm(n, axis=1, keepdims=True)
    return base


# o topo do RightUpperArm (o braço do "Man" não tem a "tampa" do ombro: o deltoide faz ela)
OMBRO = base_elipsoide(centro=(-0.08, 0.0, 0.0), raios=(0.46, 0.62, 0.37), polo=(0.25, 1.0, 0.0), frente=(0, 0, -1))


# ---------------------------------------------------------------- o músculo
def envelope(t, pico, m0, m1):
    """0 nas pontas, 1 no pico. m = formato de cada ponta: 1 = pontuda, 2 = redonda, 4+ = reta (quadrada)."""
    u = np.where(t < pico, (pico - t) / pico, (t - pico) / (1 - pico))
    m = np.where(t < pico, m0, m1)
    return np.clip(1 - np.clip(u, 0, 1) ** m, 0, 1) ** (1 / m)


def espinha(pts, n=400):
    """Catmull-Rom pelos pontos, reamostrada por comprimento: (pontos, tangentes, normais) em t = 0..1."""
    P = np.array(pts, float)
    P = np.concatenate([2 * P[:1] - P[1:2], P, 2 * P[-1:] - P[-2:-1]])
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for s in np.linspace(0, 1, 60, endpoint=False):
            out.append(0.5 * (2 * p1 + (p2 - p0) * s + (2 * p0 - 5 * p1 + 4 * p2 - p3) * s * s
                              + (3 * p1 - p0 - 3 * p2 + p3) * s ** 3))
    out.append(P[-2])
    C = np.array(out)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))])
    t = np.linspace(0, 1, n)
    C = np.stack([np.interp(t * L[-1], L, C[:, 0]), np.interp(t * L[-1], L, C[:, 1])], 1)
    T = np.gradient(C, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    N = np.stack([-T[:, 1], T[:, 0]], 1)  # tangente girada 90° (o lado "+")
    return t, C, N


def musculo(m):
    """Malha (V, T) do músculo m (veja M())."""
    tt, C, N = espinha(m["espinha"])
    base = m["base"]
    # quantas fileiras: pelo comprimento do músculo no corpo
    pts3, _ = base(C)
    comp = np.linalg.norm(np.diff(pts3, axis=0), axis=1).sum()
    nt = int(np.clip(comp / PASSO, 10, 48))
    t = (np.arange(nt) + 0.5) / nt
    s = np.sin(np.linspace(-1, 1, NS + 1) * np.pi / 2)  # mais fileiras perto da borda
    Tg, Sg = np.meshgrid(t, s, indexing="ij")  # nt x (NS+1)
    c = np.stack([np.interp(Tg, tt, C[:, 0]), np.interp(Tg, tt, C[:, 1])], -1)
    nrm = np.stack([np.interp(Tg, tt, N[:, 0]), np.interp(Tg, tt, N[:, 1])], -1)
    wn, wp = m["largura"]
    w = np.where(Sg < 0, wn, wp) * envelope(Tg, m["pico_w"], *m["ponta_w"])
    P2 = c + nrm * (Sg * w)[..., None]
    # altura: ao longo (envelope), na seção (topo achatado, borda seca ou macia de cada lado), inclinação e calombos
    p, qn, qp = m["perfil"]
    q = np.where(Sg < 0, qn, qp)
    secao = np.clip(1 - np.abs(Sg) ** p, 0, 1) ** q
    H = m["altura"] * envelope(Tg, m["pico_h"], *m["ponta_h"]) * secao
    H *= np.clip(1 - m["inclina"] * Sg, 0.15, 3)
    for t0, s0, amp, rt, rs in m["calombos"]:
        H += amp * np.exp(-((Tg - t0) / rt) ** 2 - ((Sg - s0) / rs) ** 2) * secao
    # pontas: um vértice em cada (t = 0 e 1), com altura zero
    pontas2 = np.array([C[0], C[-1]])
    P2 = np.concatenate([P2.reshape(-1, 2), pontas2])
    H = np.concatenate([H.ravel(), [0.0, 0.0]])
    b, n = base(P2)
    frente = b + n * (H - ENTERRAR)[:, None]
    b0, n0 = base(C[len(C) // 2][None])
    V = np.concatenate([frente, b0 - n0 * FUNDO])
    k = NS + 1
    ini, fim, fundo = nt * k, nt * k + 1, nt * k + 2
    T = []
    for i in range(nt - 1):
        for j in range(NS):
            a, b_, c_, d = i * k + j, i * k + j + 1, (i + 1) * k + j, (i + 1) * k + j + 1
            T += [(a, c_, d), (a, d, b_)]
    for j in range(NS):
        T.append((ini, j, j + 1))
        T.append((fim, (nt - 1) * k + j + 1, (nt - 1) * k + j))
    # borda (volta completa) ligada ao fundo
    borda = [ini] + [i * k for i in range(nt)] + [fim] + [i * k + NS for i in range(nt - 1, -1, -1)]
    for a, b_ in zip(borda, borda[1:] + borda[:1]):
        T.append((fundo, b_, a))
    T = np.array(T)
    # a frente tem que apontar para fora (confere no meio do músculo)
    i0 = (nt // 2) * k + NS // 2
    sel = T[np.any(T == i0, axis=1)]
    nf = np.cross(V[sel[:, 1]] - V[sel[:, 0]], V[sel[:, 2]] - V[sel[:, 0]]).sum(0)
    if nf @ n[i0] < 0:
        T = T[:, ::-1]
    return V, T


def M(nome, grupo, parte, base, esp, largura, altura, pico_w=0.4, ponta_w=(2, 2), pico_h=0.4, ponta_h=(2, 2),
      perfil=(2.5, 0.6, 0.6), inclina=0.0, calombos=(), crescer=None):
    """Um músculo (lado direito, espelhado no esquerdo).
    esp      pontos da linha central, na base (x, y na frente/costas; x, z no topo; u, v em radianos no ombro)
    largura  (lado -, lado +) da linha central: o lado + fica 90° no sentido anti-horário da direção da linha
    altura   o quanto ele sai da pele (studs) no ponto mais alto
    pico_*   onde (0 a 1 ao longo da linha) ficam a maior largura e a maior altura; ponta_* = formato das pontas
    perfil   (achatado do topo, borda do lado -, borda do lado +): borda < 1 = seca, > 1 = macia
    inclina  > 0 deixa o lado - mais alto (ex.: a borda de baixo do peitoral)
    calombos (t, s, altura, raio em t, raio em s): volumes extras na superfície (s = -1 a 1 na largura)
    crescer  peso de cada eixo ao crescer até o meio (veja MusculosConfig)"""
    return dict(nome=nome, grupo=grupo, parte=parte, simetrico=True, base=base, espinha=esp, largura=largura,
                altura=altura, pico_w=pico_w, ponta_w=ponta_w, pico_h=pico_h, ponta_h=ponta_h, perfil=perfil,
                inclina=inclina, calombos=calombos, crescer=crescer)


CHATO = (0.3, 0.3, 1.0)  # peças da frente/costas do tronco: o contorno quase fixo, crescendo em espessura

MUSCULOS = [
    # ---------------- OMBRO: deltoide em 3 cabeças bem separadas, cada uma um gomo grosso e torto, largo em cima e
    # afinando (redondo, sem ponta fina) até o meio do braço. A lateral é a maior. (+u = frente, +v = para baixo/fora;
    # o lado + de uma linha que desce é o de TRÁS)
    M("DeltoideLateral", "Ombros", "UpperArm", OMBRO, [(0.05, -0.82), (-0.1, 0.15), (0.08, 0.85), (-0.02, 1.38)],
      (0.72, 0.64), 0.25, pico_w=0.3, ponta_w=(3.0, 1.7), pico_h=0.33, ponta_h=(2.2, 1.8), perfil=(3.4, 0.6, 0.6),
      calombos=[(0.28, -0.35, 0.04, 0.14, 0.3), (0.55, 0.3, 0.025, 0.15, 0.3)]),
    M("DeltoideAnterior", "Ombros", "UpperArm", OMBRO, [(0.98, -0.7), (0.86, 0.05), (0.74, 0.62), (0.44, 1.2)],
      (0.6, 0.62), 0.23, pico_w=0.28, ponta_w=(3.0, 1.7), pico_h=0.3, ponta_h=(2.2, 1.8), perfil=(3.4, 0.6, 0.55),
      calombos=[(0.3, -0.3, 0.035, 0.15, 0.3)]),
    M("DeltoidePosterior", "Ombros", "UpperArm", OMBRO, [(-0.92, -0.62), (-0.94, 0.2), (-0.66, 0.72), (-0.42, 1.18)],
      (0.58, 0.56), 0.21, pico_w=0.32, ponta_w=(3.0, 1.7), pico_h=0.34, ponta_h=(2.2, 1.8), perfil=(3.4, 0.55, 0.6),
      inclina=0.1, calombos=[(0.35, 0.3, 0.03, 0.15, 0.3)]),

    # ---------------- PEITO: placa larga do esterno à axila, achatada; a borda de baixo seca e curvada (sobe para a
    # axila), a de cima macia (some na clavícula); mais cheio embaixo e para fora. Lado + = cima.
    M("Peitoral", "Peitoral", "UpperTorso", FRENTE, [(0.04, 0.44), (0.42, 0.39), (0.78, 0.48), (1.0, 0.64)],
      (0.47, 0.42), 0.27, pico_w=0.32, ponta_w=(7, 1.6), pico_h=0.42, ponta_h=(5, 1.6), perfil=(3.2, 0.45, 1.2),
      inclina=0.3, calombos=[(0.55, -0.35, 0.03, 0.2, 0.4)], crescer=CHATO),

    # ---------------- COSTAS (referência: o modelo de costas), cobrindo as costas inteiras: trapézio subindo do
    # pescoço ao ombro (no topo do tronco) e descendo em losango até o meio das costas; escápula com o infraespinhal
    # e o redondo maior; a dorsal em "V" da axila até a lombar; os eretores em duas colunas na lombar
    M("TrapezioSuperior", "Costas", "UpperTorso", TOPO, [(0.26, 0.12), (0.55, 0.12), (0.84, 0.1)], (0.22, 0.32), 0.22,
      pico_w=0.3, ponta_w=(2.2, 1.8), pico_h=0.2, ponta_h=(1.7, 1.4), perfil=(2.4, 0.9, 0.65), crescer=(0.3, 1.0, 0.3)),
    M("Trapezio", "Costas", "UpperTorso", COSTAS, [(0.84, 0.88), (0.5, 0.6), (0.22, 0.2), (0.05, -0.22)],
      (0.42, 0.16), 0.13, pico_w=0.22, ponta_w=(2.6, 1.8), pico_h=0.3, ponta_h=(2.2, 1.8), perfil=(3.4, 0.6, 0.55),
      calombos=[(0.25, -0.4, 0.025, 0.15, 0.3)], crescer=CHATO),
    M("Infraespinhal", "Costas", "UpperTorso", COSTAS, [(0.42, 0.72), (0.62, 0.53), (0.8, 0.36)],
      (0.351, 0.312), 0.136,
      pico_w=0.45, ponta_w=(2.3, 2.0), pico_h=0.45, ponta_h=(2.0, 2.0), perfil=(3.2, 0.6, 0.6),
      calombos=[(0.35, 0.3, 0.025, 0.2, 0.35)], crescer=CHATO),
    M("RedondoMaior", "Costas", "UpperTorso", COSTAS, [(0.52, 0.14), (0.72, 0.2), (0.9, 0.3)],
      (0.195, 0.195), 0.128,
      pico_w=0.5, ponta_w=(2.2, 2.0), pico_h=0.5, ponta_h=(2.0, 2.0), perfil=(3.4, 0.55, 0.55), crescer=CHATO),
    M("Dorsal", "Costas", "UpperTorso", COSTAS, [(0.84, 0.22), (0.72, -0.12), (0.52, -0.5), (0.32, -0.86)],
      (0.39, 0.234), 0.162, pico_w=0.33, ponta_w=(2.2, 2.2), pico_h=0.35, ponta_h=(2.0, 2.0), perfil=(3.4, 0.55, 0.6),
      calombos=[(0.3, -0.3, 0.03, 0.15, 0.4)], crescer=CHATO),
    M("Eretor", "Costas", "UpperTorso", COSTAS, [(0.13, -0.08), (0.14, -0.55), (0.12, -0.97)],
      (0.169, 0.169), 0.111,
      pico_w=0.55, ponta_w=(2.2, 3), pico_h=0.6, ponta_h=(2.0, 2.5), perfil=(3.2, 0.6, 0.6),
      calombos=[(0.3, 0.0, 0.015, 0.1, 0.6), (0.62, 0.0, 0.015, 0.1, 0.6)], crescer=CHATO),
]


# ---------------------------------------------------------------- abdômen (peça sólida única)
# Lido da imagem de referência: o abdômen é UMA massa contínua (não gomos soltos). No meio, a placa do reto
# abdominal, larga (até a borda curva que a separa dos oblíquos) e mais estreita embaixo, dividida em 8 gomos por
# SULCOS FINOS: a linha do meio e 3 linhas quase horizontais; cada gomo tem a face quase plana, levemente abaulada.
# Dos lados, a massa do oblíquo: em cima, faixas diagonais paralelas (os dentes do serrátil, como costelas) descendo
# para dentro; embaixo, lisa, arredondando para o quadril. A peça é um volume fechado: a face de fora com esse
# relevo e o fundo entrando no corpo (marching cubes de um campo de distância, depois simplificada).
ABD_LINHAS = (-0.33, -0.57, -0.79)  # y dos sulcos horizontais: as fileiras de cima mais altas que as de baixo
ABD_TOPO = 0.06  # y do topo do reto (por baixo do peitoral)
ABD_FUNDO = 0.12  # quanto o volume entra para dentro da pele


def _gauss(d, larg):
    return np.exp(-(d / larg) ** 2)


def _largura_reto(y):
    """Meia-largura do reto abdominal: larga em cima e afinando para baixo (o "V" da cintura fina)."""
    return np.interp(y, [-1.0, -0.79, -0.57, -0.33, 0.06], [0.19, 0.23, 0.29, 0.36, 0.43])


def _largura_total(y):
    """Até onde vai a massa toda: o contorno de baixo é um V (os oblíquos descem em diagonal da lateral até o
    quadril, junto aos gomos de baixo). É isso que faz a cintura parecer fina: o tronco do "Man" é uma caixa
    reta, mas a pele lisa que sobra embaixo, dos lados, some e o que se vê é o V dos músculos."""
    return np.interp(y, [-1.0, -0.8, -0.5, -0.2, 0.3], [0.26, 0.42, 0.68, 0.84, 0.95])


def abdomen_relevo(x, y):
    """Altura (studs, para fora da pele) do abdômen no ponto (x, y) da frente do UpperTorso."""
    ax = np.abs(x)
    larg = _largura_reto(y)
    total = _largura_total(y)
    # reto: placa com a borda arredondada na linha semilunar
    reto = 0.11 * (1 - suave(ax, larg - 0.06, larg + 0.02))
    # cada gomo abaulado (mais alto no meio dele, descendo para os sulcos)
    lin = np.array((ABD_TOPO,) + ABD_LINHAS + (-1.02,))
    yl = y + 0.03 * ax  # as linhas sobem um pouco para fora (como na foto)
    k = np.clip(np.searchsorted(-lin, -yl) - 1, 0, len(lin) - 2)
    cima, baixo = lin[k], lin[k + 1]
    fy = np.clip((yl - baixo) / (cima - baixo), 0, 1)
    fx = np.clip(ax / larg, 0, 1)
    abaulado = 0.04 * np.sin(np.pi * fy) ** 0.7 * np.sin(np.pi * fx) ** 0.7
    h_reto = reto + abaulado * (ax < larg)
    # sulcos finos: linha do meio, linhas horizontais e a borda com os lados
    sulco = 0.065 * _gauss(ax, 0.016)
    for yy in ABD_LINHAS:
        sulco = np.maximum(sulco, 0.06 * _gauss(yl - yy, 0.018) * (ax < larg + 0.02))
    sulco = np.maximum(sulco, 0.07 * _gauss(ax - larg, 0.022))
    # lados: faixas que nascem embaixo, na borda dos gomos, sobem quase em pé e vão se curvando para fora (leque)
    d = np.maximum(ax - larg, 0)  # distância para fora da borda do reto
    # cada faixa: y = y0 + 1.3 d - 0.7 d² (sobe inclinada junto aos gomos e vai deitando para fora); 0.3 entre elas
    # na vertical = umas 0.17 de largura de verdade
    fase = (y - (1.3 * d - 0.7 * d * d)) / 0.3
    f = fase - np.floor(fase)  # 0 a 1 através da faixa
    faixa = np.sin(np.pi * f) ** 0.45  # cada faixa cheia e redonda
    lado = suave(ax, larg - 0.02, larg + 0.05) * (1 - suave(ax, total - 0.09, total))
    # as faixas valem perto dos gomos e em cima; embaixo e para fora vira o oblíquo liso
    com_faixa = (1 - suave(d, 0.3, 0.48)) * (1 - suave(-y, 0.75, 0.95))
    obl = lado * (0.075 + 0.05 * faixa * com_faixa)
    sulco_faixa = 0.05 * _gauss(np.minimum(f, 1 - f) * 0.3, 0.02) * lado * com_faixa
    h = np.maximum(h_reto, obl - sulco_faixa) - sulco
    # topo e fundo: some por baixo do peitoral e na base do tronco (sem fresta)
    topo = ABD_TOPO + 0.24 * suave(ax, 0.4, 0.9)
    h = h * (1 - suave(y, topo - 0.06, topo)) * (1 - suave(-y, 0.96, 1.03))
    return h


def abdomen_solido(passo=0.0075, alvo=9000):
    from skimage.measure import marching_cubes
    import pyfqmr
    xs = np.arange(-0.97, 0.97 + passo, passo)
    ys = np.arange(-1.08, 0.38 + passo, passo)
    zs = np.arange(-0.78, -0.25 + passo, passo)
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    pele = _frente_z(Y) + _chanfro(X)
    H = abdomen_relevo(X[..., 0], Y[..., 0])[..., None]
    fora = (pele - H + ENTERRAR) - Z  # > 0: na frente da face de fora (fora da peça)
    dentro = Z - (pele + ABD_FUNDO)  # > 0: atrás do fundo
    regiao = np.maximum(np.abs(X) - 0.95, np.maximum(Y - 0.34, -1.06 - Y))
    f = np.maximum(np.maximum(fora, dentro), regiao)
    # onde o relevo é zero a "peça" teria só a casca enterrada: corta fora
    f = np.maximum(f, 0.004 - H)
    V, T, _n, _v = marching_cubes(f, 0.0, spacing=(passo, passo, passo))
    V += [xs[0], ys[0], zs[0]]
    s = pyfqmr.Simplify()
    s.setMesh(V, T)
    s.simplify_mesh(target_count=alvo, aggressiveness=5, preserve_border=True, verbose=0)
    V, T, _ = s.getMesh()
    return np.asarray(V, float), np.asarray(T, int)


# ---------------------------------------------------------------- membros e laterais (peças sólidas em "gomos")
# A pele de verdade do "Man" (vértices e triângulos medidos no Studio, em corpo_man.json, no espaço do UpperTorso)
# vira um "cilindro" em volta de um eixo (o braço, a perna, o quadril): para cada ângulo e altura, a distância do eixo
# até a pele. O músculo é um relevo h(u, v) sobre ela (u = em volta, v = ao longo, os dois em studs) feito de GOMOS:
# cada gomo é uma almofada torta (larga numa ponta e afinando na outra, topo achatado); onde dois gomos se encontram
# fica o sulco. Como no abdômen, a peça é um volume fechado (face de fora com o relevo, fundo para dentro da pele).
CORPO = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "corpo_man.json")))


def _malha_corpo(nomes):
    Vs, Ts, o = [], [], 0
    for n in nomes:
        V = np.array(CORPO[n]["v"]) + CORPO[n]["pos"]
        Vs.append(V)
        Ts.append(np.array(CORPO[n]["f"]) + o)
        o += len(V)
    return np.concatenate(Vs), np.concatenate(Ts)


def _raios(O, Dr, V, T):
    """Distância até o primeiro triângulo de cada raio (inf se não acerta)."""
    A, e1, e2 = V[T[:, 0]], V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]
    best = np.full(len(O), np.inf)
    for i in range(0, len(O), 256):
        o, d = O[i:i + 256, None, :], Dr[i:i + 256, None, :]
        p = np.cross(d, e2[None])
        det = (e1[None] * p).sum(-1)
        inv = 1 / np.where(np.abs(det) < 1e-12, np.nan, det)
        sv = o - A[None]
        u = (sv * p).sum(-1) * inv
        q = np.cross(sv, e1[None])
        v = (d * q).sum(-1) * inv
        t = (e2[None] * q).sum(-1) * inv
        ok = (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-6)
        best[i:i + 256] = np.where(ok, t, np.inf).min(1)
    return best


class Cilindro:
    """Pele das partes "nomes" em volta do eixo A -> B. u = ângulo * R0 (0 = frente, + = para fora do lado direito,
    o "+x"), v = distância ao longo do eixo a partir de A. ponto(u, v, d) = d studs para fora da pele."""

    def __init__(self, nomes, A, B, R0, v0=-0.3, v1=None, frente=(0, 0, -1), nt=144, nv=140):
        self.A, self.R0 = np.array(A, float), R0
        eixo = np.array(B, float) - self.A
        self.L = np.linalg.norm(eixo)
        self.a = eixo / self.L
        f = np.array(frente, float)
        f -= (f @ self.a) * self.a
        self.f = f / np.linalg.norm(f)
        self.l = np.cross(self.a, self.f)  # o +u
        if self.l @ np.array([1.0, 0, 0]) < 0:
            self.l = -self.l
        V, T = _malha_corpo(nomes)
        v1 = self.L + 0.3 if v1 is None else v1
        self.th = np.linspace(-np.pi, np.pi, nt + 1)
        self.vs = np.linspace(v0, v1, nv)
        TH, VV = np.meshgrid(self.th, self.vs, indexing="ij")
        dirs = np.cos(TH)[..., None] * self.f + np.sin(TH)[..., None] * self.l
        centro = self.A + VV[..., None] * self.a
        t = _raios((centro + 3 * dirs).reshape(-1, 3), (-dirs).reshape(-1, 3), V, T).reshape(TH.shape)
        r = 3 - t
        # onde o raio não acha pele (fora das partes), repete a última medida ao longo do eixo
        for i in range(r.shape[0]):
            ok = np.isfinite(r[i]) & (r[i] > 0)
            r[i] = np.interp(self.vs, self.vs[ok], r[i][ok]) if ok.any() else 0.2
        # alisa (a malha do "Man" é chanfrada e as quinas ondulariam o músculo)
        from scipy.ndimage import uniform_filter
        r = uniform_filter(np.pad(r, ((6, 6), (0, 0)), mode="wrap"), size=(5, 7), mode="nearest")[6:-6]
        self.r = r

    def ponto(self, u, v, d):
        from scipy.ndimage import map_coordinates
        th = (u / self.R0 + np.pi) % (2 * np.pi) - np.pi
        it = (th - self.th[0]) / (self.th[1] - self.th[0])
        iv = (v - self.vs[0]) / (self.vs[1] - self.vs[0])
        r = map_coordinates(self.r, [it, iv], order=1, mode="nearest")
        dirs = np.cos(th)[:, None] * self.f + np.sin(th)[:, None] * self.l
        return self.A + v[:, None] * self.a + dirs * (r + d)[:, None]


def gomo(u, v, centro, comp, larg, alt, ang=0.0, pico=0.5, pontas=(2.0, 2.0), p=3.0, curva=0.0, pico_h=None):
    """Uma almofada torta. centro (u, v); comp e larg = meio comprimento e meia largura (studs); ang = giro (graus,
    0 = ao longo do eixo); pico = onde (0..1 ao longo, de cima para baixo) é mais largo; pontas = formato de cada
    ponta (1 pontuda, 2 redonda, 4+ reta); p = achatado do topo; curva = quanto a linha do meio entorta (studs)."""
    c, s_ = np.cos(np.radians(ang)), np.sin(np.radians(ang))
    du, dv = u - centro[0], v - centro[1]
    ao_longo = dv * c + du * s_
    t = ao_longo / comp  # -1 (cima) a 1 (baixo)
    atravessa = du * c - dv * s_ - curva * (1 - t * t)
    w = larg * envelope(np.clip((t + 1) / 2, 0, 1), pico, *pontas)
    sn = np.abs(atravessa) / np.maximum(w, 1e-6)
    dentro = (np.abs(t) < 1) & (sn < 1)
    eh = envelope(np.clip((t + 1) / 2, 0, 1), pico if pico_h is None else pico_h, 1.8, 1.8)
    return np.where(dentro, alt * np.clip(1 - sn ** p, 0, 1) ** 0.5 * eh, 0.0)


def relevo_gomos(gomos):
    return lambda u, v: np.max([gomo(u, v, **g) for g in gomos], axis=0)


def solido_cilindro(base, relevo, u0, u1, v0, v1, passo=0.012, alvo=6000, fundo=0.1):
    from skimage.measure import marching_cubes
    import pyfqmr
    us = np.arange(u0 - 2 * passo, u1 + 2 * passo, passo)
    vs = np.arange(v0 - 2 * passo, v1 + 2 * passo, passo)
    U, VV = np.meshgrid(us, vs, indexing="ij")
    H = relevo(U, VV)
    hmax = H.max() + 0.02
    pd = passo / 2
    ds = np.arange(-fundo - 2 * pd, hmax + 2 * pd, pd)
    Hd = H[..., None]
    Dd = ds[None, None, :]
    f = np.maximum(Dd - (Hd - ENTERRAR), -fundo - Dd)
    f = np.maximum(f, 0.004 - Hd + 0 * Dd)
    P, T, _n, _v = marching_cubes(f, 0.0, spacing=(passo, passo, pd))
    V = base.ponto(P[:, 0] + us[0], P[:, 1] + vs[0], P[:, 2] + ds[0])
    # a frente para fora (volume com sinal positivo)
    vol = np.einsum("ij,ij->i", V[T[:, 0]], np.cross(V[T[:, 1]], V[T[:, 2]])).sum()
    if vol < 0:
        T = T[:, ::-1]
    s = pyfqmr.Simplify()
    s.setMesh(V, T)
    s.simplify_mesh(target_count=alvo, aggressiveness=5, preserve_border=True, verbose=0)
    V, T, _ = s.getMesh()
    return np.asarray(V, float), np.asarray(T, int)


_BASES = {}


def _base(nome):
    """Os cilindros (medidos uma vez só)."""
    if nome not in _BASES:
        _BASES[nome] = {
            # braço (inclinado para fora ao descer) e antebraço; perna; quadril; tronco (para as laterais)
            "braco": lambda: Cilindro(["RightUpperArm", "RightLowerArm"], (1.0, 0.75, 0.06), (1.31, -0.1, 0.12), 0.35),
            "antebraco": lambda: Cilindro(["RightLowerArm", "RightHand"], (1.3, -0.05, 0.12), (1.45, -0.85, -0.14), 0.35),
            "perna": lambda: Cilindro(["RightUpperLeg", "RightLowerLeg"], (0.39, -0.95, 0.03), (0.42, -2.2, 0.03), 0.4),
            "quadril": lambda: Cilindro(["LowerTorso", "RightUpperLeg"], (0.0, -0.5, 0.04), (0.0, -1.4, 0.04), 0.6),
            "tronco": lambda: Cilindro(["UpperTorso", "LowerTorso"], (0.0, 0.6, 0.0), (0.0, -0.9, 0.0), 0.7),
        }[nome]()
    return _BASES[nome]


def G(centro, comp, larg, alt, **kw):
    return dict(centro=centro, comp=comp, larg=larg, alt=alt, **kw)


def membro(nome, grupo, parte, base, gomos, u, v, crescer=None, alvo=3500):
    """Peça sólida em gomos sobre um cilindro (lado direito, espelhada no esquerdo)."""
    def fazer():
        V, T = solido_cilindro(_base(base), relevo_gomos(gomos), u[0], u[1], v[0], v[1], alvo=alvo)
        return V - CORPO[parte if parte in CORPO else "Right" + parte]["pos"], T
    return dict(nome=nome, grupo=grupo, parte=parte, simetrico=True, crescer=crescer, fazer=fazer)


# u: 0 = frente, + = lado de fora, ±(pi * R0) = atrás (braço/antebraço ±1.1, perna ±1.26, quadril ±1.88, tronco ±2.2)
MEMBROS = [
    # Os gomos de cada membro cobrem a volta INTEIRA dele e se sobrepõem (onde se encontram fica o sulco): nada de
    # pele lisa entre eles (senão viram "ovos" soltos).
    # BÍCEPS: duas cabeças na frente do braço, cheias embaixo (o "pico"), e o braquial por fora, perto do cotovelo
    membro("Biceps", "Biceps", "UpperArm", "braco", [
        G((0.14, 0.5), 0.46, 0.3, 0.2, pico=0.62, pontas=(1.8, 2.2), curva=0.03),
        G((-0.32, 0.48), 0.44, 0.28, 0.17, pico=0.55, pontas=(1.8, 2.0), curva=-0.02),
        G((0.5, 0.66), 0.26, 0.17, 0.13, pico=0.5, ang=-12),
    ], (-0.75, 0.8), (-0.05, 1.05)),
    # TRÍCEPS: ferradura atrás: cabeça lateral (fora, alta, a maior), longa (atrás/dentro, comprida) e medial (baixo)
    membro("Triceps", "Triceps", "UpperArm", "braco", [
        G((0.82, 0.4), 0.4, 0.27, 0.19, pico=0.4, pontas=(2.0, 1.7), ang=6),
        G((1.25, 0.44), 0.48, 0.29, 0.2, pico=0.45, pontas=(2.0, 1.8)),
        G((1.62, 0.6), 0.34, 0.24, 0.14, pico=0.5),
    ], (0.45, 1.95), (-0.1, 1.05)),
    # ANTEBRAÇO: braquiorradial grande em cima por fora, extensores atrás, flexores na frente e dentro
    membro("Antebraco", "Antebracos", "LowerArm", "antebraco", [
        G((0.3, 0.26), 0.4, 0.3, 0.2, pico=0.3, pontas=(2.2, 1.5), ang=-10),
        G((0.86, 0.34), 0.42, 0.3, 0.16, pico=0.35, pontas=(2.0, 1.5)),
        G((-0.3, 0.32), 0.42, 0.3, 0.17, pico=0.35, pontas=(2.0, 1.5)),
        G((-0.86, 0.34), 0.4, 0.28, 0.13, pico=0.35, pontas=(2.0, 1.5)),
    ], (-1.25, 1.25), (-0.15, 0.82)),
    # QUADRÍCEPS: vasto lateral (fora, grande), reto femoral (meio) e a gota do vasto medial (dentro, perto do
    # joelho). Nada na parte de dentro da coxa: as duas coxas se encostam no meio.
    membro("Quadriceps", "Quadriceps", "UpperLeg", "perna", [
        G((0.52, 0.32), 0.48, 0.36, 0.17, pico=0.3, pontas=(4.0, 2.2), pico_h=0.45, ang=-5),
        G((0.06, 0.28), 0.48, 0.3, 0.16, pico=0.3, pontas=(4.0, 2.0), pico_h=0.45),
        G((-0.14, 0.6), 0.19, 0.17, 0.17, pico=0.68, pontas=(1.8, 2.4)),
    ], (-0.75, 0.9), (-0.2, 0.8)),
    # POSTERIORES: bíceps femoral (fora) e semitendinoso (dentro), atrás da coxa
    membro("Posteriores", "Posteriores", "UpperLeg", "perna", [
        G((0.98, 0.38), 0.48, 0.34, 0.15, pico=0.3, pontas=(4.0, 2.2), pico_h=0.45),
        G((1.52, 0.38), 0.48, 0.32, 0.14, pico=0.3, pontas=(4.0, 2.2), pico_h=0.45),
    ], (0.6, 1.9), (-0.15, 0.85)),
    # PANTURRILHAS: gastrocnêmio em duas cabeças atrás (a de dentro maior), o sóleo por dentro e o tibial na frente
    membro("Panturrilha", "Panturrilhas", "LowerLeg", "perna", [
        G((1.62, 0.98), 0.36, 0.38, 0.2, pico=0.4, pontas=(2.4, 1.9)),
        G((1.0, 0.95), 0.34, 0.36, 0.17, pico=0.4, pontas=(2.4, 1.9)),
        G((0.36, 1.0), 0.38, 0.33, 0.1, pico=0.35, pontas=(2.4, 2.2)),
        G((-0.32, 1.0), 0.38, 0.36, 0.1, pico=0.4, pontas=(2.4, 2.2)),
    ], (-0.75, 2.05), (0.58, 1.4), alvo=4000),
    # GLÚTEOS: uma almofada grande e redonda atrás, saindo de baixo do quadril (a caixa do LowerTorso) para a coxa;
    # assentada na perna (na caixa do quadril ela viraria um degrau)
    membro("Gluteo", "Gluteos", "LowerTorso", "perna", [
        G((1.34, 0.12), 0.34, 0.44, 0.24, pico=0.55, pontas=(2.0, 2.4), p=2.5),
    ], (0.7, 2.0), (-0.3, 0.5), alvo=3000),
    # LATERAL (a "asa" da dorsal): sai de baixo do braço para fora e afina até a cintura. É ela que deixa o tronco
    # em V (cintura fina) sem mexer no corpo.
    membro("DorsalLateral", "Costas", "UpperTorso", "tronco", [
        G((1.25, 0.55), 0.5, 0.34, 0.24, pico=0.25, pontas=(2.0, 1.4), ang=-8),
    ], (0.6, 2.0), (-0.05, 1.2), crescer=CHATO, alvo=3000),
]

SOLIDOS = [dict(nome="Abdomen", grupo="Abdomen", parte="UpperTorso", simetrico=False, crescer=CHATO,
                fazer=abdomen_solido)]


# ---------------------------------------------------------------- saída
def pecas():
    """[(músculo, V centrado na caixa, T, centro, tamanho)] (lado direito)."""
    saida = []
    for m in MUSCULOS + SOLIDOS + MEMBROS:
        V, T = m["fazer"]() if "fazer" in m else musculo(m)
        lo, hi = V.min(0), V.max(0)
        meio = (lo + hi) / 2
        saida.append((m, V - meio, T, meio, hi - lo))
        print(f"{m['nome']:18s} {len(T):5d} triângulos, centro {meio.round(3)}, tamanho {(hi - lo).round(3)}")
    print("total (os dois lados):", sum((2 if m["simetrico"] else 1) * len(T) for m, _V, T, _c, _t in saida), "triângulos")
    return saida


def normais_suaves(V, T):
    n = np.zeros_like(V)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    for k in range(3):
        np.add.at(n, T[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def lados(lista):
    """[(nome do nó, V, T)] com o lado esquerdo espelhado (X invertido, triângulos ao contrário)."""
    for m, V, T, _c, _t in lista:
        if m["simetrico"]:
            yield m["nome"] + "_D", V, T
            yield m["nome"] + "_E", V * [-1, 1, 1], T[:, ::-1]
        else:
            yield m["nome"], V, T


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

    for nome, V, T in lados(lista):
        pos = V.astype("<f4")
        nor = normais_suaves(V, T).astype("<f4")
        ip = bloco(pos, 34962, componentType=5126, type="VEC3", min=pos.min(0).tolist(), max=pos.max(0).tolist())
        inn = bloco(nor, 34962, componentType=5126, type="VEC3")
        ii = bloco(T.astype("<u4").ravel(), 34963, componentType=5125, type="SCALAR")
        meshes.append(dict(name=nome, primitives=[dict(attributes=dict(POSITION=ip, NORMAL=inn), indices=ii, material=0)]))
        nodes.append(dict(name=nome, mesh=len(meshes) - 1))
    gltf = dict(
        asset=dict(version="2.0", generator="pecas.py"), scene=0,
        scenes=[dict(name="Musculos", nodes=list(range(len(nodes))))],
        nodes=nodes, meshes=meshes, accessors=accessors, bufferViews=views, buffers=[dict(byteLength=len(binario))],
        materials=[dict(name="Pele", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0, roughnessFactor=1))],
    )
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    with open(SAIDA_GLB, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binario)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(binario), 0x004E4942) + bytes(binario))
    print(f"{SAIDA_GLB}: {len(nodes)} malhas")


def escrever_luau(lista):
    def v(a):
        return "Vector3.new(" + ", ".join(f"{x:.4f}" for x in a) + ")"
    por_grupo = {}
    for m, _V, _T, c, t in lista:
        extra = f', crescer = {v(m["crescer"])}' if m["crescer"] else ""
        por_grupo.setdefault(m["grupo"], []).append(
            f'{{ nome = "{m["nome"]}", parte = "{m["parte"]}", simetrico = {"true" if m["simetrico"] else "false"}, centro = {v(c)}, tamanho = {v(t)}{extra} }}')
    linhas = [
        "--!strict",
        "-- GERADO por tools/musculos/pecas.py (não edite à mão: mude os músculos lá e gere de novo).",
        "-- Peças de cada grupo: parte do corpo, centro (em relação ao centro da parte, lado direito) e tamanho no",
        "-- meio do caminho (50%). As malhas ficam em ServerStorage > ModelosMusculos com o nome da peça e o lado",
        "-- (\"_D\" / \"_E\"). Grupo que não está aqui ainda não tem peça.",
        "return {",
    ]
    for g, itens in por_grupo.items():
        linhas.append(f"\t{g} = {{")
        linhas += [f"\t\t{i}," for i in itens]
        linhas.append("\t},")
    linhas.append("}")
    open(SAIDA_LUAU, "w", encoding="utf-8").write("\n".join(linhas) + "\n")
    print(SAIDA_LUAU)


if __name__ == "__main__":
    lista = pecas()
    escrever_glb(lista)
    escrever_luau(lista)
    if len(sys.argv) > 1:
        json.dump({nome: dict(v=np.round(V, 4).tolist(), n=np.round(normais_suaves(V, T), 3).tolist(), t=T.tolist())
                   for nome, V, T in lados(lista)}, open(sys.argv[1], "w"))
        print(sys.argv[1])
