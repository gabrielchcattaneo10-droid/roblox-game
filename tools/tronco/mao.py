"""Mão do corpo: palma, cinco dedos com falanges e unhas, aberta (relaxada) e fechada em volta da barra.

A mão é esculpida por campo de distância na pose aberta e vira malha (surface nets). A pose fechada é a
mesma malha com os dedos dobrados por "ossos" de cada falange (cada ponto segue o osso mais perto, com
mistura nas juntas): assim o jogo só precisa do caminho de cada ponto do aberto ao fechado.

Coordenadas da MÃO DIREITA (unidades do script): origem no punho, +y para o cotovelo (os dedos apontam
para -y), +x = lado da palma (virada para a coxa), +z = lado do polegar (frente).
Uso (conferir): python3 -I tools/tronco/mao.py saida.npz
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import sdf as S  # noqa: E402

PASSO = 0.0128
RAIO_BARRA = 0.148          # raio da barra do jogo (0.125 stud) em unidades do script
PULSO = (0.118, 0.12)       # raios do punho (x, z): igual ao fim do antebraço
CENTRO_PULSO_Z = 0.0        # o punho do corpo é centrado no osso

# dedos: (nome, z da junta da base, y da junta da base, comprimentos das 3 falanges, raio, abertura em graus)
DEDOS = [
    ("indicador", 0.108, -0.335, (0.13, 0.082, 0.068), 0.037, 3.0),
    ("medio", 0.036, -0.345, (0.145, 0.09, 0.072), 0.0385, 0.0),
    ("anelar", -0.036, -0.338, (0.135, 0.085, 0.07), 0.036, -3.0),
    ("minimo", -0.105, -0.315, (0.105, 0.066, 0.06), 0.032, -7.0),
]
# dobra de cada junta na mão relaxada (base, meio, ponta), em graus
RELAXADA = [(6, 10, 6), (9, 14, 8), (12, 18, 10), (16, 22, 12)]
# polegar: base (dentro da palma), direção da 1ª falange e comprimentos (metacarpo, falange, ponta)
POLEGAR_BASE = np.array([0.035, -0.05, 0.085])
POLEGAR_DIR = np.array([0.42, -0.62, 0.66])
POLEGAR_LEN = (0.145, 0.115, 0.095)
POLEGAR_RAIO = (0.053, 0.047, 0.042)
POLEGAR_DOBRA = (14, 12)     # dobra do meio e da ponta na mão relaxada (graus), para dentro da palma


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def rot(eixo, graus):
    """Matriz de rotação em volta de um eixo."""
    e = unit(eixo)
    a = np.radians(graus)
    K = np.array([[0, -e[2], e[1]], [e[2], 0, -e[0]], [-e[1], e[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def cone(P, a, b, ra, rb):
    """Cápsula que afina de ra (em a) até rb (em b)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(P - (a + t[..., None] * ab), axis=-1) - (ra + (rb - ra) * t)


def caixa(P, c, h, r):
    """Caixa de cantos redondos (centro c, meias medidas h, arredondamento r)."""
    q = np.abs(P - np.asarray(c, float)) - (np.asarray(h, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


# ---------------------------------------------------------------------------
def cadeias():
    """Juntas de cada dedo na mão relaxada: lista de (nome, [J0..J3], raios)."""
    saida = []
    for (nome, z, y, comp, raio, abre), dobras in zip(DEDOS, RELAXADA):
        J = [np.array([-0.004, y, z])]
        d = rot((1, 0, 0), -abre) @ np.array([0.0, -1.0, 0.0])
        ang = 0.0
        for L, db in zip(comp, dobras):
            ang += db
            dd = rot((0, 0, 1), ang) @ d      # dobra para o lado da palma (+x)
            J.append(J[-1] + dd * L)
        raios = [raio * 1.06, raio, raio * 0.93, raio * 0.82]
        saida.append((nome, J, raios))
    # polegar
    J = [POLEGAR_BASE.copy()]
    d = unit(POLEGAR_DIR)
    lado = unit(np.cross(d, (0, 1, 0)))       # eixo da dobra do polegar
    ang = 0.0
    for k, L in enumerate(POLEGAR_LEN):
        if k > 0:
            ang += POLEGAR_DOBRA[k - 1]
        J.append(J[-1] + rot(lado, -ang) @ d * L)
    saida.append(("polegar", J, [POLEGAR_RAIO[0] * 1.15, POLEGAR_RAIO[0], POLEGAR_RAIO[1], POLEGAR_RAIO[2] * 0.9]))
    return saida


def campo(P, ossos):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    # punho: entra no antebraço (fica escondido dentro dele)
    q = np.sqrt((x / PULSO[0]) ** 2 + ((z - CENTRO_PULSO_Z) / PULSO[1]) ** 2)
    f = np.maximum((q - 1) * min(PULSO), np.abs(y - 0.06) - 0.06)
    # palma: mais fina no punho, mais larga nos nós dos dedos
    largura = 0.12 + 0.03 * np.clip((-0.02 - y) / 0.25, 0, 1)
    # e mais grossa perto do punho (o punho é redondo), achatando até os nós dos dedos
    espessura = 0.068 + 0.05 * np.clip((y + 0.17) / 0.17, 0, 1)
    palma = caixa(np.stack([x * 0.068 / espessura, y, z * 0.15 / largura], -1), (0.0, -0.17, 0.0),
                  (0.068, 0.2, 0.15), 0.065)
    f = S.uniao_suave(f, palma, 0.09)
    # almofadas da palma (lado do polegar e lado do mínimo) e o dorso um pouco arredondado
    f = S.uniao_suave(f, S.elipsoide(P, (0.035, -0.11, 0.06), (0.05, 0.09, 0.07)), 0.03)
    f = S.uniao_suave(f, S.elipsoide(P, (0.03, -0.2, -0.08), (0.045, 0.12, 0.055)), 0.03)
    f = S.uniao_suave(f, S.elipsoide(P, (-0.02, -0.2, 0.0), (0.05, 0.15, 0.12)), 0.04)
    # dedos
    for nome, J, raios in ossos:
        dedo = cone(P, J[0], J[1], raios[0], raios[1])
        dedo = S.uniao_suave(dedo, cone(P, J[1], J[2], raios[1], raios[2]), 0.01)
        dedo = S.uniao_suave(dedo, cone(P, J[2], J[3], raios[2], raios[3]), 0.01)
        # unha (achatada no dorso da ponta)
        ponta = J[2] + (J[3] - J[2]) * 0.55
        dorso = -unit(np.cross(J[3] - J[2], (0, 0, 1))) if nome != "polegar" else unit(np.cross(J[3] - J[2], (0, 1, 0)))
        unha = S.elipsoide(P, ponta + dorso * raios[3] * 0.72, (raios[3] * 0.8, raios[3] * 1.35, raios[3] * 0.8))
        dedo = S.uniao_suave(dedo, unha, 0.006)
        k = 0.045 if nome == "polegar" else 0.03
        if nome == "polegar":
            f = S.uniao_suave(f, dedo, k)
        else:
            # junta com a palma lisa, mas sem colar um dedo no outro
            f = S.uniao_suave(f, dedo, k * np.clip((y - (J[0][1] - 0.06)) / 0.08, 0.15, 1.0))
    # corta em cima: a mão termina dentro do antebraço
    f = S.corte_suave(f, 0.12 - y, 0.01)
    return f


def malha():
    ossos = cadeias()
    lo, hi = np.array([-0.2, -0.82, -0.2]), np.array([0.2, 0.14, 0.32])
    eixos = [np.arange(a, b + PASSO, PASSO) for a, b in zip(lo, hi)]
    Pg = np.stack(np.meshgrid(*eixos, indexing="ij"), -1)
    F = campo(Pg, ossos)
    V, Q = S.surface_nets(F.astype(np.float64), lo, PASSO)
    return V, Q, ossos


# ---------------------------------------------------------------------------
# Ossos e pesos: palma (0), e 3 ossos em cada dedo
def pesos(V, ossos, mistura=0.022):
    """Cada ponto: osso dono (dedo, falange) e mistura com o osso de antes perto da junta."""
    n = len(V)
    melhor = np.full(n, np.inf)
    dono = np.full(n, -1)
    sdono = np.zeros(n)
    for i, (nome, J, raios) in enumerate(ossos):
        # distância até a linha do dedo e "quanto já andou" ao longo dele (s, negativo = antes da base)
        d_min = np.full(n, np.inf)
        s_min = np.zeros(n)
        acum = 0.0
        for k in range(3):
            a, b = J[k], J[k + 1]
            ab = b - a
            L = np.linalg.norm(ab)
            t = ((V - a) @ ab) / (L * L)
            tc = np.clip(t, 0 if k > 0 else -10, 1)
            d = np.linalg.norm(V - (a + tc[:, None] * ab), axis=1)
            novo = d < d_min
            d_min = np.where(novo, d, d_min)
            s_min = np.where(novo, acum + t * L, s_min)
            acum += L
        lim = raios[0] * (2.2 if nome == "polegar" else 1.6)
        pega = (d_min < melhor) & ((s_min > -0.04) | (d_min < lim))
        melhor = np.where(pega, d_min, melhor)
        dono = np.where(pega, i, dono)
        sdono = np.where(pega, s_min, sdono)
    W = np.zeros((n, 1 + 3 * len(ossos)))
    for i, (nome, J, raios) in enumerate(ossos):
        sel = dono == i
        L = [np.linalg.norm(J[k + 1] - J[k]) for k in range(3)]
        s = sdono[sel]
        juntas = [0.0, L[0], L[0] + L[1]]
        # mistura suave entre ossos vizinhos em cada junta (a base do polegar mistura mais com a palma)
        m0 = mistura * (2.5 if nome == "polegar" else 1.0)
        w_osso = []
        prev = np.ones(len(s))
        for k in range(3):
            mk = m0 if k == 0 else mistura * (1.4 if nome == "polegar" else 0.6)
            passou = np.clip((s - juntas[k] + mk) / (2 * mk), 0, 1)
            passou = passou * passou * (3 - 2 * passou)
            w_osso.append(passou)
        cols = [1 - w_osso[0], w_osso[0] - w_osso[1], w_osso[1] - w_osso[2], w_osso[2]]
        W[sel, 0] += cols[0]
        for k in range(3):
            W[sel, 1 + 3 * i + k] += np.clip(cols[k + 1], 0, 1)
    W[dono < 0, 0] = 1
    return W / W.sum(1, keepdims=True)


def pose_fechada(ossos):
    """Juntas da mão fechada em volta da barra (eixo z): os dedos dão a volta por baixo, o polegar por cima."""
    xb = 0.068 + RAIO_BARRA + 0.004
    B = np.array([xb, -0.305])
    novas = []
    for nome, J, raios in ossos:
        if nome == "polegar":
            continue
        R = RAIO_BARRA + raios[1] * 0.95
        Jn = [J[0].copy()]
        sentido = +1
        for k in range(3):
            L = np.linalg.norm(J[k + 1] - J[k])
            p = Jn[-1][:2]
            d = np.linalg.norm(p - B)
            # junta seguinte: no círculo em volta da barra, a L da anterior, seguindo a volta
            a = (L * L - R * R + d * d) / (2 * d)
            h2 = L * L - a * a
            if h2 < 0 or d > L + R:   # longe: vai reto em direção à barra
                nova = p + (B - p) / d * L
            else:
                base = p + a * (B - p) / d
                perp = np.array([-(B - p)[1], (B - p)[0]]) / d
                c1, c2 = base + np.sqrt(h2) * perp, base - np.sqrt(h2) * perp
                ang = lambda c: np.arctan2(c[1] - B[1], c[0] - B[0]) % (2 * np.pi)  # noqa: E731
                a0 = np.arctan2(p[1] - B[1], p[0] - B[0]) % (2 * np.pi)
                # seguir aumentando o ângulo (por baixo da barra, depois do outro lado)
                da = [((ang(c) - a0) % (2 * np.pi)) for c in (c1, c2)]
                nova = c1 if (da[0] < da[1]) == (sentido > 0) else c2
                if min(da) > np.pi:
                    nova = c1 if da[0] > da[1] else c2
            Jn.append(np.array([nova[0], nova[1], J[k + 1][2] * 0.85]))
        novas.append(Jn)
    # polegar: sai da palma e dá a volta por cima da barra, a ponta encontra o indicador do outro lado
    for nome, J, raios in ossos:
        if nome != "polegar":
            continue
        R = RAIO_BARRA + raios[2] * 0.9
        alvos = [np.radians(a) for a in (88, 45)]
        Jn = [J[0].copy(), J[1].copy()]   # o metacarpo (base do polegar, na palma) quase não mexe
        for k, angulo in zip((1, 2), alvos):
            L = np.linalg.norm(J[k + 1] - J[k])
            z = Jn[-1][2] - L * (0.45 if k == 1 else 0.55)
            alvo = np.array([B[0] + R * np.cos(angulo), B[1] + R * np.sin(angulo), z])
            Jn.append(Jn[-1] + unit(alvo - Jn[-1]) * L)
        novas.append(Jn)
    return novas, np.array([B[0], B[1], 0.0])


def mover(V, W, ossos, novas):
    """Pele seguindo os ossos (cada falange gira em volta da própria junta)."""
    saida = W[:, :1] * V
    for i, ((nome, J, raios), Jn) in enumerate(zip(ossos, novas)):
        for k in range(3):
            a, b = J[k + 1] - J[k], Jn[k + 1] - Jn[k]
            ua, ub = unit(a), unit(b)
            eixo = np.cross(ua, ub)
            s = np.linalg.norm(eixo)
            ang = np.degrees(np.arctan2(s, ua @ ub))
            M = rot(eixo, ang) if s > 1e-8 else np.eye(3)
            pos = (V - J[k]) @ M.T + Jn[k]
            saida += W[:, 1 + 3 * i + k][:, None] * pos
    return saida


def mao():
    """Malha da mão direita: pontos abertos, quadrados, pontos fechados, centro da pegada."""
    V, Q, ossos = malha()
    W = pesos(V, ossos)
    novas, centro = pose_fechada(ossos)
    Vf = mover(V, W, ossos, novas)
    return V, Q, Vf, centro


if __name__ == "__main__":
    V, Q, Vf, centro = mao()
    print(f"mão: {len(V)} pontos, {len(Q) * 2} triângulos; centro da pegada {centro}")
    np.savez(sys.argv[1], V=V, Q=Q, Vf=Vf, centro=centro)
