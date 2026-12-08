"""Tronco do bodybuilder (fase 1): volume esculpido por campo de distância, uma pele só.

Coordenadas: x = lado (direita negativo), y = altura (cintura em 0), z = frente.
Uso: python3 -I tools/tronco/tronco.py saida.npz [nivel: 0.5 = 50%, 1 = 100%]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import sdf as S  # noqa: E402

PASSO = 0.015
PERNAS = True
DEFINICAO = [1.0]   # 0 no começo (sem linhas), 1 a partir do 50%; muda com o nível em campo()
BRACOS = True
FIBRA = 0.007   # fundura das fibras (0 = sem fibras)
GOMOS = 8                        # quantos gominhos do abdômen aparecem (2, 4, 6 ou 8)
ABS_LINHAS = (0.78, 0.52, 0.26, 0.0)   # altura do meio de cada fileira de gominhos (de cima para baixo)
ABS_SULCOS = (0.65, 0.39, 0.13)         # linhas entre as fileiras


def espelhar(f):
    """Aplica uma forma do lado direito nos dois lados (usa |x|)."""
    def g(P):
        Q = P.copy()
        Q[..., 0] = -np.abs(Q[..., 0])
        return f(Q)
    return g


def abaixo(y, h, w=0.06):
    """1 abaixo da altura h, 0 acima, com transição suave (máscara sem degrau)."""
    return 1 / (1 + np.exp((y - h) / w))


def fibras(f, peso, fase, periodo=0.075, fundo=None):
    """Fibras do músculo: linhas finas e paralelas (fase = posição de lado a lado das fibras)."""
    fundo = (FIBRA if fundo is None else fundo) * DEFINICAO[0]
    return f + fundo * peso * (0.5 - 0.5 * np.cos(2 * np.pi * fase / periodo))


def dentro(e, borda=0.04):
    """1 dentro/na pele de um volume (e = distância até ele), 0 longe."""
    return 1 / (1 + np.exp((e - 0.02) / borda))


def sulco(P, f, dist, fundo, largura):
    fundo = fundo * DEFINICAO[0]
    """Pincelada de sulco: afunda a pele ao longo de uma linha (dist = distância até a linha)."""
    return f + fundo * np.exp(-(dist / largura) ** 2)


def pernas(P, Pm, f, t, L, frente, tras):
    """Quadril, glúteos, coxas, joelhos, panturrilhas e pés, fundidos ao tronco."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    ax = np.abs(x)
    E, U, C = S.elipsoide, S.uniao_suave, S.capsula
    g = 1 + 0.2 * t      # quanto engrossa no 100%
    # pernas: cada uma separada (nada de pele entre as coxas)
    p = None

    def junta(a, b, k):
        return b if a is None else U(a, b, k)
    p = junta(p, C(Pm, (-0.42, -0.4, -0.02), (-0.46, -1.8, 0.02), 0.3 * g), 0.1)          # eixo da coxa
    p = junta(p, E(Pm, L((-0.6, -1.05, 0.04), (-0.62, -1.05, 0.04)), (0.22 * g, 0.6, 0.28 * g)), 0.12)   # vasto lateral
    p = junta(p, E(Pm, L((-0.46, -0.95, 0.2), (-0.47, -0.95, 0.24)), (0.21 * g, 0.62, 0.19 * g)), 0.1)  # reto femoral
    p = junta(p, E(Pm, L((-0.33, -1.5, 0.14), (-0.31, -1.48, 0.16)), (0.19 * g, 0.29, 0.18 * g)), 0.08)  # vasto medial (gota)
    p = junta(p, E(Pm, (-0.32, -0.95, -0.02), (0.17 * g, 0.5, 0.24 * g)), 0.1)             # adutores (equilibra o lado de dentro)
    p = junta(p, E(Pm, L((-0.45, -1.1, -0.2), (-0.45, -1.1, -0.24)), (0.25 * g, 0.62, 0.21 * g)), 0.12)  # posterior
    p = junta(p, E(Pm, (-0.46, -1.82, 0.06), (0.2, 0.17, 0.2)), 0.1)                       # joelho
    p = junta(p, C(Pm, (-0.46, -1.88, 0.0), (-0.46, -3.0, -0.03), 0.165), 0.08)             # canela
    p = junta(p, E(Pm, L((-0.39, -2.25, -0.13), (-0.38, -2.25, -0.16)), (0.16 * g, 0.4, 0.18 * g)), 0.14)  # panturrilha (dentro)
    p = junta(p, E(Pm, L((-0.54, -2.2, -0.11), (-0.56, -2.2, -0.13)), (0.14 * g, 0.36, 0.16 * g)), 0.14)  # panturrilha (fora)
    p = junta(p, E(Pm, (-0.54, -2.35, 0.1), (0.1, 0.45, 0.1)), 0.06)                       # tibial
    p = junta(p, E(Pm, (-0.46, -3.13, 0.16), (0.2, 0.14, 0.38)), 0.1)                      # pé
    # quadril e glúteos
    f = U(f, E(Pm, L((-0.3, -0.42, -0.26), (-0.32, -0.42, -0.3)), (0.37 * g, 0.38 * g, 0.3 * g)), 0.15)
    f = U(f, p, 0.16)
    # sulcos das pernas
    lado_x = ax - 0.46
    # entre vasto lateral e reto femoral (frente da coxa, linha descendo)
    f = sulco(P, f, np.abs(lado_x + 0.13 + 0.05 * (y + 1.0)), (0.022 + 0.008 * t) * frente * abaixo(y, -0.55) * (1 - abaixo(y, -1.6)), 0.03)
    # contorno da "gota" (vasto medial)
    f = sulco(P, f, np.abs(E(Pm, L((-0.33, -1.5, 0.14), (-0.31, -1.48, 0.16)), (0.19 * g, 0.29, 0.18 * g))),
              0.02 * frente * (1 - abaixo(y, -1.75)), 0.03)
    # dobra do glúteo (embaixo, atrás)
    f = sulco(P, f, np.abs(y + 0.8 - 0.15 * (ax - 0.3)), 0.022 * tras * abaixo(ax, 0.62, 0.08) * (1 - abaixo(ax, 0.08, 0.04)), 0.045)
    # posterior: divisão no meio
    f = sulco(P, f, np.abs(lado_x), 0.02 * tras * abaixo(y, -0.85) * (1 - abaixo(y, -1.6)), 0.03)
    # panturrilha: divisão entre as duas cabeças e borda de baixo
    f = sulco(P, f, np.abs(lado_x + 0.08), 0.022 * tras * abaixo(y, -1.95) * (1 - abaixo(y, -2.45)), 0.03)
    # joelho: linha embaixo da patela
    f = sulco(P, f, np.abs(y + 1.97), 0.015 * frente * abaixo(np.abs(lado_x), 0.15), 0.03)
    # fibras: coxa (ao longo da perna), panturrilha
    coxa = (1 - abaixo(y, -1.7)) * abaixo(y, -0.55)
    f = fibras(f, coxa * (1 - abaixo(ax, 0.2)) * frente, lado_x + 0.08 * (y + 1.0), fundo=0.005)
    canela = (1 - abaixo(y, -2.6)) * abaixo(y, -1.95) * tras
    f = fibras(f, canela, lado_x - 0.05 * (y + 2.2), fundo=0.004)
    # separa as duas pernas abaixo da virilha
    fenda = 0.02 + 0.07 * np.clip((-0.6 - y) / 0.35, 0, 1)
    f = S.corte_suave(f, np.maximum(ax - fenda, y + 0.6), 0.05)
    return f


def bracos(P, Pm, t):
    """Braço, antebraço e mão (lado direito espelhado). Devolve o campo só do braço."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    ax = np.abs(x)
    E, U, C = S.elipsoide, S.uniao_suave, S.capsula
    g = 1 + 0.25 * t
    abre = 0.18 * t                                  # no 100% o braço abre um pouco (dorsal grande)
    ombro = np.array([-1.32 - 0.1 * t, 1.42, 0.0])
    cotovelo = np.array([-1.55 - abre, 0.22, -0.02])
    punho = np.array([-1.68 - abre * 1.2, -0.88, 0.06])

    def em(a, b, u, dx=0.0, dz=0.0):
        p = a + (b - a) * u
        return (p[0] + dx, p[1], p[2] + dz)
    f = C(Pm, ombro, cotovelo, 0.2 * g)
    # braço: bíceps (2 cabeças), braquial, tríceps (3 cabeças)
    f = U(f, E(Pm, em(ombro, cotovelo, 0.5, 0.03, 0.17 * g), (0.17 * g, 0.42, 0.18 * g)), 0.12)   # bíceps
    f = U(f, E(Pm, em(ombro, cotovelo, 0.42, -0.07, 0.14 * g), (0.12 * g, 0.36, 0.14 * g)), 0.1)  # bíceps curto
    f = U(f, E(Pm, em(ombro, cotovelo, 0.72, -0.12, 0.05), (0.11 * g, 0.3, 0.13 * g)), 0.1)       # braquial
    f = U(f, E(Pm, em(ombro, cotovelo, 0.45, 0.07, -0.16 * g), (0.15 * g, 0.45, 0.17 * g)), 0.12)  # tríceps longo
    f = U(f, E(Pm, em(ombro, cotovelo, 0.38, -0.12, -0.1 * g), (0.14 * g, 0.36, 0.15 * g)), 0.1)  # tríceps lateral
    f = U(f, E(Pm, em(ombro, cotovelo, 0.95, 0.0, -0.11), (0.09, 0.09, 0.07)), 0.08)              # cotovelo
    # antebraço: braquiorradial, flexores, extensores, afinando no punho
    f = U(f, C(Pm, cotovelo, punho, 0.12), 0.1)
    f = U(f, E(Pm, em(cotovelo, punho, 0.22, -0.08, 0.06), (0.13 * g, 0.34, 0.14 * g)), 0.12)    # braquiorradial
    f = U(f, E(Pm, em(cotovelo, punho, 0.3, 0.06, 0.06), (0.12 * g, 0.36, 0.13 * g)), 0.12)     # flexores
    f = U(f, E(Pm, em(cotovelo, punho, 0.3, -0.04, -0.07), (0.11 * g, 0.36, 0.11 * g)), 0.12)   # extensores
    # mão relaxada: palma achatada (virada para a coxa), dedos juntos e polegar
    mao = punho + np.array([0.0, -0.02, 0.0])
    f = U(f, E(Pm, mao + [0.0, -0.19, 0.01], (0.1, 0.2, 0.16)), 0.06)                          # palma
    f = U(f, E(Pm, mao + [0.01, -0.47, 0.03], (0.085, 0.19, 0.14)), 0.05)                        # dedos
    f = U(f, C(Pm, mao + [0.05, -0.12, 0.12], mao + [0.07, -0.34, 0.18], 0.055), 0.05)              # polegar
    dedos = abaixo(y, mao[1] - 0.34, 0.03) * (1 - abaixo(y, mao[1] - 0.64, 0.03))
    for k in range(3):
        f = sulco(P, f, np.abs(z - mao[2] - 0.02 - (k - 1) * 0.07), 0.016 * dedos, 0.014)
    # sulcos: entre bíceps e tríceps (dos lados), cabeça lateral do tríceps
    lado = np.abs(z - 0.0) 
    f = sulco(P, f, lado, 0.012 * (1 - abaixo(y, ombro[1] - 1.05)) * abaixo(y, ombro[1] - 0.25)
              * abaixo(np.abs(ax - np.abs(ombro[0]) - 0.15), 0.12), 0.03)
    # fibras do bíceps e do antebraço (ao longo do braço)
    f = fibras(f, (1 - abaixo(y, cotovelo[1] + 0.15)) * abaixo(y, ombro[1] - 0.25) * (1 / (1 + np.exp(-z / 0.05))),
               ax - np.abs(ombro[0]))
    f = fibras(f, (1 - abaixo(y, punho[1] + 0.2)) * abaixo(y, cotovelo[1] - 0.1), ax - np.abs(cotovelo[0]) + 0.3 * z)
    return f


FENDA_BRACO = 0.08   # meia largura da fenda entre o braço e o corpo (embaixo da axila)


PARTE = [None]   # None = corpo todo; "braco" ou "corpo" = só um lado da fenda (usado por niveis.py)


def juntar_braco(f, fa, y):
    """Junta o braço no ombro; embaixo da axila deixa uma fenda (braço solto do corpo)."""
    if PARTE[0] == "braco":
        return fa
    if PARTE[0] == "corpo":
        return f
    junta = 1 - abaixo(y, 1.2, 0.05)
    f2 = S.uniao_suave(f, fa, 0.02 + 0.12 * junta)
    fenda = np.abs(f - fa) - FENDA_BRACO
    return np.maximum(f2, -fenda * (1 - junta) - 1.0 * junta)


def normal(P):
    """Corpo de pessoa comum (0%): mesmo esqueleto, sem músculo marcado, cintura quase da largura do peito."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    Pm = P.copy()
    Pm[..., 0] = -np.abs(x)
    E, U, C = S.elipsoide, S.uniao_suave, S.capsula
    f = E(P, (0, 1.2, -0.03), (0.8, 0.72, 0.44))                           # peito
    f = U(f, E(P, (0, 1.55, -0.04), (0.95, 0.38, 0.4)), 0.25)              # parte de cima, mais larga
    f = U(f, E(P, (0, 0.42, 0.0), (0.64, 0.62, 0.41)), 0.3)                # barriga
    f = U(f, E(P, (0, -0.15, -0.02), (0.64, 0.42, 0.42)), 0.25)            # quadril
    f = U(f, C(P, (0, 1.8, -0.06), (0, 2.7, -0.04), 0.27), 0.15)           # pescoço
    f = U(f, C(Pm, (-0.15, 1.85, -0.05), (-1.18, 1.58, 0.0), 0.24), 0.25)    # caimento do ombro
    f = U(f, E(Pm, (-1.27, 1.45, 0.0), (0.3, 0.36, 0.31)), 0.25)           # ombro
    ombro, cotovelo, punho = (-1.32, 1.42, 0.0), (-1.55, 0.22, -0.02), (-1.68, -0.88, 0.06)
    braco = C(Pm, ombro, cotovelo, 0.185)
    braco = U(braco, E(Pm, (-1.42, 0.85, 0.02), (0.2, 0.45, 0.21)), 0.12)   # volume do braço
    braco = U(braco, C(Pm, cotovelo, punho, 0.125), 0.1)
    braco = U(braco, E(Pm, (cotovelo[0] - 0.03, -0.05, 0.03), (0.12, 0.34, 0.12)), 0.1)   # antebraço
    mao = np.array(punho) + [0.0, -0.02, 0.0]
    braco = U(braco, E(Pm, mao + [0.0, -0.19, 0.01], (0.09, 0.19, 0.15)), 0.06)
    braco = U(braco, E(Pm, mao + [0.01, -0.46, 0.03], (0.08, 0.18, 0.13)), 0.05)
    braco = U(braco, C(Pm, mao + [0.05, -0.12, 0.11], mao + [0.07, -0.33, 0.17], 0.05), 0.05)
    if PERNAS:
        f = U(f, E(Pm, (-0.3, -0.38, -0.2), (0.34, 0.32, 0.24)), 0.28)   # glúteo
        perna = C(Pm, (-0.42, -0.4, -0.02), (-0.46, -1.8, 0.02), 0.19)
        perna = U(perna, E(Pm, (-0.45, -0.85, 0.0), (0.3, 0.65, 0.3)), 0.2)     # coxa afinando no joelho
        perna = U(perna, E(Pm, (-0.46, -1.82, 0.05), (0.18, 0.16, 0.18)), 0.1)      # joelho
        perna = U(perna, C(Pm, (-0.46, -1.88, 0.0), (-0.46, -3.0, -0.03), 0.15), 0.12)
        perna = U(perna, E(Pm, (-0.46, -2.25, -0.08), (0.17, 0.4, 0.17)), 0.16)    # panturrilha
        perna = U(perna, E(Pm, (-0.46, -3.13, 0.16), (0.19, 0.13, 0.36)), 0.1)     # pé
        f = U(f, perna, 0.2)
        fenda = 0.02 + 0.07 * np.clip((-0.6 - y) / 0.35, 0, 1)
        f = S.corte_suave(f, np.maximum(np.abs(x) - fenda, y + 0.6), 0.05)
        f = S.corte_suave(f, y + 3.28, 0.02)
    f = juntar_braco(f, braco, y)   # depois das pernas (o campo "só braço" não leva as pernas junto)
    f = S.corte_suave(f, np.maximum(2.3 - y, np.abs(x) - 0.45), 0.04)
    return f


def campo(P, nivel=0.5):
    """Abaixo de 50%: mistura o corpo de 50% com o corpo comum (0%)."""
    if nivel >= 0.5:
        DEFINICAO[0] = 1.0
        return campo_musculoso(P, nivel)
    w = 1 - nivel / 0.5
    DEFINICAO[0] = float(nivel / 0.5) ** 1.5
    f = campo_musculoso(P, 0.5)
    return (1 - w) * f + w * normal(P)


def campo_musculoso(P, nivel=0.5):
    """nivel 0.5 = o tronco aprovado (50%); 1.0 = 100% (bem maior)."""
    t = (nivel - 0.5) / 0.5

    def L(a, b):
        return tuple(np.asarray(a, float) + (np.asarray(b, float) - np.asarray(a, float)) * t)
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    E = S.elipsoide
    U = S.uniao_suave
    ax = np.abs(x)
    Pm = P.copy()
    Pm[..., 0] = -ax   # lado direito espelhado
    C = S.capsula
    # --- massa base: caixa torácica larga, cintura fina, quadril
    f = E(P, (0, 1.15, -0.06), L((0.9, 0.76, 0.6), (1.0, 0.8, 0.66)))
    f = U(f, E(P, (0, 0.42, 0.0), (0.5, 0.62, 0.39)), 0.25)        # cintura
    f = U(f, E(P, (0, -0.12, -0.02), (0.58, 0.4, 0.42)), 0.2)      # quadril
    f = U(f, C(P, (0, 1.8, -0.06), (0, 2.7, -0.04), 0.3 + 0.04 * t), 0.15)    # pescoço
    # --- costas: dorsais largas (asa do V), trapézio, redondo maior, eretores
    dors = E(Pm, L((-0.76, 1.12, -0.2), (-0.86, 1.13, -0.22)), L((0.5, 0.76, 0.31), (0.6, 0.86, 0.35)))
    f = U(f, dors, 0.2)
    f = U(f, E(Pm, (-0.42, 0.68, -0.2), (0.3, 0.45, 0.25)), 0.2)   # dorsal descendo até a cintura
    f = U(f, C(Pm, L((-0.05, 2.02, -0.12), (-0.05, 2.1, -0.14)), L((-0.95, 1.8, -0.05), (-1.08, 1.8, -0.06)), 0.22 + 0.08 * t), 0.18)   # trapézio (pescoço -> ombro)
    f = U(f, E(P, L((0, 1.5, -0.36), (0, 1.52, -0.42)), L((0.42, 0.5, 0.22), (0.5, 0.58, 0.26))), 0.15)       # trapézio médio
    f = U(f, E(Pm, L((-0.58, 1.4, -0.4), (-0.64, 1.42, -0.46)), L((0.36, 0.3, 0.2), (0.42, 0.34, 0.23))), 0.1)      # infraespinhal (em cima da escápula)
    f = U(f, E(Pm, L((-0.86, 1.3, -0.3), (-0.98, 1.32, -0.34)), L((0.26, 0.22, 0.2), (0.31, 0.26, 0.24))), 0.1)     # redondo maior (liga a dorsal ao braço)
    f = U(f, C(Pm, (-0.15, -0.05, -0.33), (-0.15, 0.9, -0.33), 0.12), 0.12)  # eretores da espinha
    # --- ombros: deltoides grandes e redondos, descendo para o braço
    delt = E(Pm, L((-1.2, 1.55, 0.0), (-1.34, 1.58, 0.0)), L((0.44, 0.5, 0.5), (0.56, 0.6, 0.6)))
    f = U(f, delt, 0.16)
    if not BRACOS:
        f = U(f, E(Pm, L((-1.3, 1.15, 0.0), (-1.44, 1.15, 0.0)), L((0.36, 0.42, 0.38), (0.42, 0.48, 0.44))), 0.15)
    # --- peito: dois peitorais volumosos, projetados para frente
    pec = E(Pm, L((-0.47, 1.45, 0.31), (-0.53, 1.47, 0.35)), L((0.58, 0.42, 0.29), (0.68, 0.5, 0.34)))
    f = U(f, pec, 0.12)
    # --- abdômen e oblíquos
    f = U(f, E(P, L((0, 0.42, 0.24), (0, 0.42, 0.27)), L((0.36, 0.6, 0.24), (0.38, 0.62, 0.26))), 0.14)
    f = U(f, E(Pm, (-0.42, 0.4, 0.08), (0.24, 0.42, 0.3)), 0.14)
    # --- pinceladas (sulcos e volumes finos)
    frente = 1 / (1 + np.exp(-z / 0.05))
    tras = 1 - frente
    lado = 1 / (1 + np.exp(-(ax - 0.5) / 0.05))
    # gominhos do abdômen: 4 fileiras x 2 colunas, cada um um pouco estufado
    for k, h in enumerate(ABS_LINHAS):
        if k >= GOMOS // 2:
            break
        alto = 0.12 if k < 3 else 0.14
        gomo = np.exp(-((ax - 0.17) / 0.13) ** 4 - ((y - h) / alto) ** 4)
        f = f - (0.03 + 0.015 * t) * DEFINICAO[0] * gomo * frente
    # linha do meio do abdômen e entre os peitorais
    f = sulco(P, f, ax, 0.05 * frente * (1 - abaixo(y, -0.1)) * abaixo(y, 1.75), 0.035)
    # linhas do tanquinho (entre as fileiras de gominhos)
    for h in ABS_SULCOS:
        f = sulco(P, f, np.abs(y - h), (0.04 + 0.012 * t) * frente * np.exp(-(ax / 0.34) ** 8), 0.03)
    # borda lateral do abdômen (separa dos oblíquos)
    f = sulco(P, f, np.abs(ax - 0.36 - 0.05 * (0.7 - y)), 0.035 * frente * (1 - abaixo(y, -0.05)) * abaixo(y, 1.05), 0.035)
    # serrátil: "dedinhos" na costela, embaixo do peitoral
    for k in range(4):
        hc = 1.16 - 0.13 * k
        d = np.abs((y - hc) - 0.45 * (ax - 0.62))
        f = sulco(P, f, d, 0.022 * frente * np.exp(-((ax - 0.62) / 0.12) ** 2) * abaixo(np.abs(z), 0.45), 0.025)
    # borda de baixo do peitoral
    f = sulco(P, f, np.abs(pec), 0.03 * frente * abaixo(y, 1.55), 0.035)
    # separação peito / deltoide e as 3 cabeças do deltoide
    f = sulco(P, f, np.abs(delt), 0.026 * abaixo(y, 1.95), 0.035)
    for zc in (-0.17, 0.17):
        d = np.abs(z - zc - 0.15 * (1.55 - y) * np.sign(zc))
        f = sulco(P, f, d, 0.02 * np.exp(-((ax - 1.32) / 0.2) ** 2) * abaixo(y, 1.85) * (1 - abaixo(y, 1.1)), 0.03)
    # trapézio: contorno do "losango" nas costas
    trap = np.abs(E(P, (0, 1.5, -0.36), (0.42, 0.5, 0.22)))
    f = sulco(P, f, trap, 0.022 * tras, 0.035)
    # borda da dorsal (linha do V nas costas) e sulcos da escápula
    f = sulco(P, f, np.abs(dors), 0.014 * tras * abaixo(y, 0.97, 0.12), 0.05)
    f = sulco(P, f, np.abs(E(Pm, (-0.58, 1.4, -0.4), (0.36, 0.3, 0.2))), 0.02 * tras * abaixo(y, 1.38, 0.05), 0.035)
    f = sulco(P, f, np.abs(E(Pm, (-0.86, 1.3, -0.3), (0.26, 0.22, 0.2))), 0.014 * tras * abaixo(y, 1.3, 0.05), 0.035)
    # coluna e os dois eretores do lado
    f = sulco(P, f, ax, 0.045 * tras * (1 - abaixo(y, -0.1)) * abaixo(y, 1.8), 0.05)
    f = sulco(P, f, np.abs(ax - 0.29), 0.022 * tras * (1 - abaixo(y, -0.1)) * abaixo(y, 0.85), 0.04)
    # --- fibras
    # peitoral: fibras em leque, indo para a axila
    fase = np.arctan2(1.68 - y, 1.05 - ax) * 0.75   # (o corte do ângulo fica fora do músculo)
    f = fibras(f, dentro(pec) * frente * (1 - lado * 0.5), fase)
    # deltoide: fibras descendo pelo ombro
    fase = np.arctan2(z, ax - 0.7) * 0.55
    f = fibras(f, dentro(delt) * (1 - abaixo(ax, 0.95)), fase)
    # trapézio: fibras saindo do pescoço para o ombro
    fase = np.arctan2(y - 2.3, ax) * 0.9
    f = fibras(f, (1 - abaixo(y, 1.75)) * abaixo(y, 2.05) * tras * abaixo(ax, 1.0), fase)
    # dorsal: fibras subindo para a axila
    fase = np.arctan2(1.62 - y, 1.0 - ax) * 0.9
    f = fibras(f, dentro(dors) * tras * abaixo(y, 1.47), fase, fundo=0.004)
    if PERNAS:
        f = pernas(P, Pm, f, t, L, frente, tras)
    if BRACOS:
        fa = bracos(P, Pm, t)
        # junta o braço no ombro; embaixo da axila deixa uma fenda (braço solto do corpo)
        f = juntar_braco(f, fa, y)
    # --- cortes (fecha no pescoço; sem braços, no começo do braço; sem pernas, embaixo)
    if PERNAS:
        f = S.corte_suave(f, y + 3.28, 0.02)    # sola do pé
    else:
        f = S.corte_suave(f, y + 0.32, 0.06)    # embaixo
    f = S.corte_suave(f, np.maximum(2.3 + 0.12 * t - y, ax - 0.45), 0.04)           # pescoço
    if not BRACOS:
        f = S.corte_suave(f, 1.5 + 0.15 * t - ax, 0.05)           # braço
    return f


def main():
    nivel = float(sys.argv[2]) if len(sys.argv) > 2 else 0.5
    lo, hi = np.array([-2.25, -3.35, -1.05]), np.array([2.25, 2.45, 1.1])
    if not PERNAS:
        lo[1] = -0.45
    eixos = [np.arange(a, b + PASSO, PASSO) for a, b in zip(lo, hi)]
    F = np.empty([len(e) for e in eixos], np.float32)
    Y, Z = np.meshgrid(eixos[1], eixos[2], indexing="ij")
    for i, xv in enumerate(eixos[0]):
        P = np.stack([np.full_like(Y, xv), Y, Z], -1)[None]
        F[i] = campo(P, nivel)[0]
    V, Q = S.surface_nets(F.astype(np.float64), lo, PASSO)
    np.savez(sys.argv[1], V=V, Q=Q)
    print("corpo:", len(V), "pontos,", len(Q), "quadrados")


if __name__ == "__main__":
    main()
