"""Tanga grega (roupa padrão): pano branco enrolado no quadril, curto (meio da coxa), com dobras de estátua e uma
fenda na frente esquerda, barra dourada e cinto dourado com medalhão.

Três malhas (cada uma vira um MeshPart, para trocar cor e material de cada uma no jogo):
  Tanga_Pano   -> o pano (com ossos: balança)
  Tanga_Barra  -> a barra dourada da bainha e da borda da fenda (com os mesmos ossos: balança junto)
  Tanga_Cinto  -> o cinto e o medalhão (rígido)

Ossos (no Pano e na Barra, cada malha com o seu jogo): "Raiz" na cintura e, em volta, N colunas com dois ossos cada
("C<i>_1" no quadril e "C<i>_2" no meio do pano, filho do primeiro). O cliente gira as colunas para fora conforme a
coxa e a velocidade (src/client/Tanga.luau).

Espaço: o do LowerTorso do "Man" (studs, X = direita, Y = cima, Z = TRÁS; a frente é -Z), escala 1.

Gera:
  assets/tanga.glb               -> Import 3D em ServerStorage > ModelosRoupas
  src/shared/TangaMalhas.luau    -> centro e tamanho de cada peça, colunas dos ossos
  [arquivo.json]                 -> malhas com pesos dos ossos, para a prévia no Studio

Uso (só precisa de numpy):  python -I tools/roupas/tanga.py [arquivo.json]
Prévia em PNG no corpo do "Man":  python -I tools/roupas/ver.py saida.png [graus da perna]
"""
import json
import math
import os
import struct
import sys

import numpy as np

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SAIDA_GLB = os.path.join(RAIZ, "assets", "tanga.glb")
SAIDA_LUAU = os.path.join(RAIZ, "src", "shared", "TangaMalhas.luau")

TAU = 2 * math.pi
Y_TOPO = 0.27  # beirada de cima do pano (o LowerTorso vai até 0,316)
Y_BARRA = -0.92  # bainha (meio da coxa)
ESPESSURA = 0.024
FIM = -0.55  # ângulo onde termina a volta de fora (a borda da fenda): frente esquerda (0 = frente, + = direita)
SOBRA = 0.45  # quanto a volta de fora passa por cima do começo do pano (radianos)
SUBIDA = 0.34  # quanto a bainha sobe na fenda
LARG_FENDA = 0.8  # largura (radianos) da subida da bainha na fenda
N_COL = 8  # colunas de ossos
Y_OSSO1, Y_OSSO2 = -0.15, -0.55
NT, NV = 132, 30  # malha do pano: em volta e de cima para baixo (máx. 20 mil triângulos por malha)


def suave(x, a, b):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- a forma do pano
# O pano cai do corpo: em cada altura ele é uma superelipse (quase uma caixa arredondada em cima, onde o "Man" é
# quadradão, e mais redonda embaixo) do tamanho que cobre o LowerTorso e as coxas com folga, e nunca entra de volta
# para dentro descendo (pano pendurado). Embaixo ele abre um pouco (saia em "A").
CORPO = json.load(open(os.path.join(RAIZ, "tools", "musculos", "corpo_man.json")))
FOLGA = 0.035


def _pontos_corpo():
    lt = np.array(CORPO["LowerTorso"]["pos"])
    pts = [np.array(CORPO["LowerTorso"]["v"]) + CORPO["LowerTorso"]["pos"] - lt]
    coxa = np.array(CORPO["RightUpperLeg"]["v"]) + CORPO["RightUpperLeg"]["pos"] - lt
    pts += [coxa, coxa * [-1, 1, 1]]
    return np.concatenate(pts)


PONTOS = _pontos_corpo()


def forma(v):
    """razão profundidade/largura e expoente da superelipse em v (0 = cintura, 1 = bainha)."""
    k = 0.64 + 0.06 * suave(v, 0.2, 1.0)
    p = 7.0 - 4.0 * suave(v, 0.1, 0.8)
    return k, p


def _norma(x, z, k, p):
    return (np.abs(x) ** p + np.abs(z / k) ** p) ** (1 / p)


def _tabela_largura():
    ys = np.linspace(Y_TOPO + 0.05, Y_BARRA - 0.4, 120)
    rx = []
    for y in ys:
        v = (Y_TOPO - y) / (Y_TOPO - Y_BARRA)
        k, p = forma(np.clip(v, 0, 1))
        sel = PONTOS[np.abs(PONTOS[:, 1] - y) < 0.05]
        rx.append(_norma(sel[:, 0], sel[:, 2], k, p).max() + FOLGA if len(sel) else 0)
    rx = np.maximum.accumulate(np.array(rx))  # descendo, o pano não volta para dentro
    # alisado (os degraus do corpo virariam vincos de lado a lado), sem ficar menor que o corpo em lugar nenhum
    # (sobe a curva alisada inteira o tanto que precisar, em vez de juntar com a crua: isso faria quinas)
    w = np.hanning(41)
    lis = np.convolve(np.pad(rx, 20, mode="edge"), w / w.sum(), "valid")
    rx = lis + max(0.0, (rx - lis).max())
    return ys[::-1], rx[::-1]


_YS, _RX = _tabela_largura()


def contorno(th, v, y=None):
    """ponto da superelipse (x, z) no ângulo th (0 = frente / -Z, pi/2 = direita / +X), na altura y (padrão: a
    altura de v numa bainha reta)."""
    if y is None:
        y = Y_TOPO + v * (Y_BARRA - Y_TOPO)
    k, p = forma(v)
    rx = np.interp(y, _YS, _RX) + 0.11 * suave(v, 0.3, 1.0) ** 1.3
    rz = rx * k
    s, c = np.sin(th), np.cos(th)
    # superelipse: |x/rx|^p + |z/rz|^p = 1
    x = rx * np.sign(s) * np.abs(s) ** (2 / p)
    z = -rz * np.sign(c) * np.abs(c) ** (2 / p)
    return x, z


def dobras(th, v):
    """relevo das dobras (studs, para fora). th em volta (mod 2pi: as duas voltas dobram juntas)."""
    a = th % TAU
    # as dobras descem em leque a partir do nó (na fenda): perto dele elas entortam
    perto = np.exp(-(((a - FIM % TAU + math.pi) % TAU - math.pi) / 1.0) ** 2)
    torto = 0.9 * v * perto
    f = (0.62 * np.sin(7 * a + 1.1 * np.sin(2 * a + 0.4) + torto)
         + 0.28 * np.sin(12 * a + 1.7 + 1.3 * torto + 0.6 * np.sin(3 * a))
         + 0.10 * np.sin(19 * a + 0.6))
    f = np.sign(f) * np.abs(f) ** 0.75  # cristas cheias, vales marcados
    amp = 0.006 + 0.075 * v ** 1.25
    # a ponta de fora (a aba da fenda) cai mais lisa, como pano dobrado na beirada
    return amp * f * (1 - 0.6 * suave(th, T1 - 0.35, T1 - 0.05))


def bainha(t):
    """altura da bainha. t = ângulo ao longo do pano (de COMECO até FIM + volta)."""
    a = t % TAU
    y = Y_BARRA + 0.025 * np.sin(2 * a + 1.0) + 0.02 * np.cos(a)  # um pouco mais curto na frente
    fora = suave(t, T1 - LARG_FENDA, T1)  # a volta de fora sobe até a borda da fenda
    dentro = 1 - suave(t, T0, T0 + SOBRA + 0.35)  # o começo (por baixo) sobe também
    return y + SUBIDA * np.maximum(fora ** 1.6, dentro ** 1.6)


T1 = FIM + TAU  # fim da volta (ângulo "desenrolado")
T0 = T1 - TAU - SOBRA  # começo do pano


def superficie(t, v):
    """ponto do pano (sem espessura), t ao longo do pano e v de cima (0) para baixo (1)."""
    y = Y_TOPO + v * (bainha(t) - Y_TOPO)
    x, z = contorno(t, v, y)
    # a volta de fora fica por fora: o raio cresce um pouco ao longo do pano
    m = 1 + 0.05 * (t - T0) / (T1 - T0)
    return np.stack([x * m, y, z * m], -1)


def normais_grade(P):
    du = np.gradient(P, axis=0)
    dv = np.gradient(P, axis=1)
    n = np.cross(du, dv)  # du em volta (frente -> direita -> trás), dv para baixo: du x dv = para fora
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def pano():
    t = np.linspace(T0, T1, NT)
    v = np.linspace(0, 1, NV)
    tt, vv = np.meshgrid(t, v, indexing="ij")
    P0 = superficie(tt, vv)
    N0 = normais_grade(P0)
    P = P0 + N0 * dobras(tt, vv)[..., None]
    N = normais_grade(P)
    return t, v, tt, vv, P, N


# ---------------------------------------------------------------- malhas
def casca(P, N, esp):
    """grade (nt, nv) -> sólido fino: face de fora, de dentro e as quatro beiradas."""
    nt, nv = P.shape[:2]
    fora = P + N * esp / 2
    dentro = P - N * esp / 2
    V = np.concatenate([fora.reshape(-1, 3), dentro.reshape(-1, 3)])
    idx = np.arange(nt * nv).reshape(nt, nv)
    k = nt * nv
    T = []
    for i in range(nt - 1):
        for j in range(nv - 1):
            a, b, c, d = idx[i, j], idx[i + 1, j], idx[i, j + 1], idx[i + 1, j + 1]
            T += [(a, c, b), (b, c, d)]  # fora
            T += [(a + k, b + k, c + k), (b + k, d + k, c + k)]  # dentro
    def beirada(linha):
        for a, b in zip(linha[:-1], linha[1:]):
            T.append((a, b, a + k))
            T.append((b, b + k, a + k))
    beirada(idx[:, 0])  # topo
    beirada(idx[::-1, -1])  # bainha
    beirada(idx[0, ::-1])  # começo
    beirada(idx[-1, :])  # fim (a borda da fenda)
    return V, np.array(T)[:, ::-1]  # (montados no sentido do relógio: virados para ficar para fora)


def tubo(C, Nn, D, a0, a1, b0, b1, ns=3):
    """faixa com volume ao longo da curva C: seção retangular de cantos arredondados no plano (N, D).
    a = para fora (N), b = ao longo de D. Pontas fechadas."""
    # seção: retângulo com cantos arredondados, sentido anti-horário no plano (a, b)
    ca, cb = (a0 + a1) / 2, (b0 + b1) / 2
    ha, hb = (a1 - a0) / 2, (b1 - b0) / 2
    r = min(ha, hb) * 0.45
    sec = []
    for k, (sa, sb) in enumerate([(1, 1), (-1, 1), (-1, -1), (1, -1)]):
        a_ini = k * math.pi / 2
        for s in range(ns + 1):
            ang = a_ini + s / ns * math.pi / 2
            sec.append((ca + sa * (ha - r) + r * math.cos(ang), cb + sb * (hb - r) + r * math.sin(ang)))
    sec = np.array(sec)
    m = len(sec)
    V = (C[:, None, :] + Nn[:, None, :] * sec[None, :, 0:1] + D[:, None, :] * sec[None, :, 1:2]).reshape(-1, 3)
    n = len(C)
    T = []
    for i in range(n - 1):
        for s in range(m):
            a, b = i * m + s, i * m + (s + 1) % m
            c, d = a + m, b + m
            T += [(a, b, c), (b, d, c)]
    # tampas
    for base, inv in ((0, True), ((n - 1) * m, False)):
        for s in range(1, m - 1):
            tri = (base, base + s, base + s + 1)
            T.append(tri[::-1] if inv else tri)
    T = np.array(T)
    return V, orientar(V, T, C)


def orientar(V, T, C):
    """deixa os triângulos de um tubo virados para fora da curva central (vira o tubo inteiro se precisar)."""
    A, B, Cc = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    n = np.cross(B - A, Cc - A)
    g = (A + B + Cc) / 3
    # ponto da curva mais perto de cada triângulo
    d = ((g[:, None, :] - C[None, :, :]) ** 2).sum(-1)
    perto = C[d.argmin(1)]
    if ((n * (g - perto)).sum(-1) < 0).mean() > 0.5:
        T = T[:, ::-1]
    return T


def juntar(partes):
    Vs, Ts, o = [], [], 0
    for V, T in partes:
        Vs.append(V)
        Ts.append(T + o)
        o += len(V)
    return np.concatenate(Vs), np.concatenate(Ts)


# ---------------------------------------------------------------- ossos
ANG_COL = np.arange(N_COL) * TAU / N_COL  # 0 = frente, + = para a direita


def ossos():
    """[(nome, pai, posição)] e as normais (para fora) das colunas, no meio da altura do pano."""
    lista = [("Raiz", None, np.array([0.0, 0.2, 0.0]))]
    normais = []
    for i, a in enumerate(ANG_COL):
        for k, y in ((1, Y_OSSO1), (2, Y_OSSO2)):
            v = (Y_TOPO - y) / (Y_TOPO - Y_BARRA)
            x, z = contorno(a, v)
            pai = "Raiz" if k == 1 else f"C{i + 1}_1"
            lista.append((f"C{i + 1}_{k}", pai, np.array([float(x), y, float(z)])))
        normais.append([math.sin(a), 0.0, -math.cos(a)])
    return lista, np.array(normais)


def pesos(V):
    """até 4 ossos por vértice: as 2 colunas vizinhas (pelo ângulo) e, na altura, Raiz->C1 ou C1->C2."""
    nomes = [o[0] for o in ossos()[0]]
    ind = {n: i for i, n in enumerate(nomes)}
    ang = np.arctan2(V[:, 0], -V[:, 2]) % TAU
    f = ang / (TAU / N_COL)
    i0 = np.floor(f).astype(int) % N_COL
    i1 = (i0 + 1) % N_COL
    w1 = f - np.floor(f)
    w0 = 1 - w1
    y = V[:, 1]
    raiz = suave(y, -0.12, 0.08)  # 1 em cima (cinto), 0 embaixo
    baixo = suave(-y, -Y_OSSO2 - 0.08, -Y_OSSO2 + 0.12)  # 0 em cima, 1 perto da bainha
    J = np.zeros((len(V), 4), int)
    W = np.zeros((len(V), 4))
    for n in range(len(V)):
        a, b = i0[n] + 1, i1[n] + 1
        if raiz[n] > 0:
            js = [ind["Raiz"], ind[f"C{a}_1"], ind[f"C{b}_1"], ind["Raiz"]]
            ws = [raiz[n], (1 - raiz[n]) * w0[n], (1 - raiz[n]) * w1[n], 0.0]
        else:
            js = [ind[f"C{a}_1"], ind[f"C{b}_1"], ind[f"C{a}_2"], ind[f"C{b}_2"]]
            ws = [(1 - baixo[n]) * w0[n], (1 - baixo[n]) * w1[n], baixo[n] * w0[n], baixo[n] * w1[n]]
        J[n], W[n] = js, ws
    W /= W.sum(1, keepdims=True)
    return J, W


# ---------------------------------------------------------------- peças
def pecas():
    t, v, tt, vv, P, N = pano()
    V_pano, T_pano = casca(P, N, ESPESSURA)

    # barra dourada: na bainha (toda a volta) e na borda da fenda, por fora e por dentro do pano (abraça a beirada)
    e = ESPESSURA / 2 + 0.012
    hem, hN = P[:, -1], N[:, -1]
    hD = P[:, -1] - P[:, -2]
    hD /= np.linalg.norm(hD, axis=1, keepdims=True)
    faixa1 = tubo(hem, hN, hD, -e, e, -0.085, 0.014)
    # filete fino acima da faixa (só por fora): o detalhe clássico de duas linhas
    faixa2 = tubo(hem - hD * 0.125, hN, hD, 0.0, e, -0.018, 0.018)
    borda, bN = P[-1, :], N[-1, :]
    bD = P[-1, :] - P[-2, :]
    bD /= np.linalg.norm(bD, axis=1, keepdims=True)
    lado1 = tubo(borda[:-1], bN[:-1], bD[:-1], -e, e, -0.07, 0.014)
    lado2 = tubo(borda[:-3] - bD[:-3] * 0.11, bN[:-3], bD[:-3], 0.0, e, -0.016, 0.016)
    V_barra, T_barra = juntar([faixa1, faixa2, lado1, lado2])

    # cinto: um pouco por fora do pano, mais baixo do lado esquerdo (caído, como nas estátuas)
    th = np.linspace(0, TAU, 109)
    yc = 0.165 - 0.035 * np.sin(th + 0.3)
    vc = (Y_TOPO - yc) / (Y_TOPO - Y_BARRA)
    x, z = contorno(th, vc)
    m = 1.05 + 0.03
    C = np.stack([x * m, yc, z * m], -1)
    tang = np.gradient(C, axis=0)
    up = np.array([0.0, 1.0, 0.0])
    Nc = np.cross(tang, up)
    Nc /= np.linalg.norm(Nc, axis=1, keepdims=True)
    if (Nc * C).sum(1).mean() < 0:
        Nc = -Nc
    Dc = np.cross(Nc, tang)
    Dc /= np.linalg.norm(Dc, axis=1, keepdims=True)
    if Dc[:, 1].mean() < 0:
        Dc = -Dc
    cinto = tubo(C, Nc, Dc, 0.0, 0.045, -0.06, 0.06)
    friso = [tubo(C, Nc, Dc, 0.04, 0.058, b - 0.012, b + 0.012) for b in (-0.045, 0.045)]
    # medalhão no nó (em cima da fenda)
    k = int(np.argmin(np.abs(((th - FIM) + math.pi) % TAU - math.pi)))
    centro, nrm, cima = C[k] + Nc[k] * 0.045, Nc[k], Dc[k]
    lado = np.cross(cima, nrm)
    def disco(r, a0, a1, ns=28):
        ang = np.linspace(0, TAU, ns + 1)
        anel = centro + r * (np.cos(ang)[:, None] * lado + np.sin(ang)[:, None] * cima)
        Nr = np.tile(nrm, (len(anel), 1))
        Dr = np.cos(ang)[:, None] * lado + np.sin(ang)[:, None] * cima
        # disco = tubo em volta do anel com seção grossa para dentro (fecha no meio)
        return tubo(anel, Nr, Dr, a0, a1, -r, 0.0)
    medalhao = [disco(0.115, 0.0, 0.035), disco(0.115, 0.035, 0.055, 28)]
    # aro (borda levantada) e botão no meio
    aro_ang = np.linspace(0, TAU, 33)
    aro = centro + 0.1 * (np.cos(aro_ang)[:, None] * lado + np.sin(aro_ang)[:, None] * cima)
    aroD = np.cos(aro_ang)[:, None] * lado + np.sin(aro_ang)[:, None] * cima
    aro_t = tubo(aro, np.tile(nrm, (33, 1)), aroD, 0.05, 0.075, -0.012, 0.012)
    V_cinto, T_cinto = juntar([cinto] + friso + medalhao + [aro_t])

    return [
        dict(nome="Tanga_Pano", V=V_pano, T=T_pano, ossos=True),
        dict(nome="Tanga_Barra", V=V_barra, T=T_barra, ossos=True),
        dict(nome="Tanga_Cinto", V=V_cinto, T=T_cinto, ossos=False),
    ]


# ---------------------------------------------------------------- saída
def normais_suaves(V, T):
    n = np.zeros_like(V)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    for k in range(3):
        np.add.at(n, T[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def escrever_glb(lista):
    binario = bytearray()
    accessors, views, meshes, nodes, skins = [], [], [], [], []
    lista_ossos, _ = ossos()

    def bloco(arr, target, **extra):
        ini = len(binario)
        binario.extend(arr.tobytes())
        binario.extend(b"\0" * ((4 - len(binario) % 4) % 4))
        views.append(dict(buffer=0, byteOffset=ini, byteLength=arr.nbytes, **({"target": target} if target else {})))
        accessors.append(dict(bufferView=len(views) - 1, count=len(arr), **extra))
        return len(accessors) - 1

    raiz_cena = []
    for p in lista:
        V, T = p["V"], p["T"]
        pos = V.astype("<f4")
        nor = normais_suaves(V, T).astype("<f4")
        attrs = dict(
            POSITION=bloco(pos, 34962, componentType=5126, type="VEC3", min=pos.min(0).tolist(), max=pos.max(0).tolist()),
            NORMAL=bloco(nor, 34962, componentType=5126, type="VEC3"),
        )
        if p["ossos"]:
            J, W = pesos(V)
            attrs["JOINTS_0"] = bloco(J.astype("<u2"), 34962, componentType=5123, type="VEC4")
            attrs["WEIGHTS_0"] = bloco(W.astype("<f4"), 34962, componentType=5126, type="VEC4")
        ii = bloco(T.astype("<u4").ravel(), 34963, componentType=5125, type="SCALAR")
        meshes.append(dict(name=p["nome"], primitives=[dict(attributes=attrs, indices=ii, material=0)]))
        no = dict(name=p["nome"], mesh=len(meshes) - 1)
        if p["ossos"]:
            # um jogo de ossos para esta malha (nós próprios, com os mesmos nomes nas duas malhas)
            primeiro = len(nodes) + 1
            pos_glob = {}
            juntas = []
            for nome, pai, pos_o in lista_ossos:
                pos_glob[nome] = pos_o
                rel = pos_o - (pos_glob[pai] if pai else 0)
                juntas.append(len(nodes) + 1 + len(juntas))
            ibm = np.zeros((len(lista_ossos), 4, 4), "<f4")
            for k, (_n, _p, pos_o) in enumerate(lista_ossos):
                m = np.eye(4)
                m[:3, 3] = -pos_o
                ibm[k] = m.T  # glTF: matrizes em coluna
            iibm = bloco(ibm.reshape(-1, 16), None, componentType=5126, type="MAT4")
            skins.append(dict(name=p["nome"] + "_Ossos", joints=juntas, inverseBindMatrices=iibm, skeleton=primeiro))
            no["skin"] = len(skins) - 1
            nodes.append(no)
            raiz_cena.append(len(nodes) - 1)
            idx = {}
            for nome, pai, pos_o in lista_ossos:
                rel = pos_o - (pos_glob[pai] if pai else 0)
                nodes.append(dict(name=nome, translation=[float(c) for c in rel]))
                idx[nome] = len(nodes) - 1
                if pai:
                    nodes[idx[pai]].setdefault("children", []).append(idx[nome])
            raiz_cena.append(idx["Raiz"])
        else:
            nodes.append(no)
            raiz_cena.append(len(nodes) - 1)
    gltf = dict(
        asset=dict(version="2.0", generator="tanga.py"), scene=0,
        scenes=[dict(name="Tanga", nodes=raiz_cena)],
        nodes=nodes, meshes=meshes, skins=skins, accessors=accessors, bufferViews=views,
        buffers=[dict(byteLength=len(binario))],
        materials=[dict(name="Pano", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0, roughnessFactor=1))],
    )
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    with open(SAIDA_GLB, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binario)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(binario), 0x004E4942) + bytes(binario))
    print(f"{SAIDA_GLB}: {len(meshes)} malhas, {sum(len(p['V']) for p in lista)} vértices")


def escrever_luau(lista):
    def v(a):
        return "Vector3.new(" + ", ".join(f"{x:.4f}" for x in a) + ")"
    lista_ossos, normais = ossos()
    sob = PONTOS[(PONTOS[:, 1] < Y_TOPO) & (PONTOS[:, 1] > Y_BARRA)]
    corpo = [np.abs(sob[:, 0]).max(), 0.0, np.abs(sob[:, 2]).max()]
    linhas = [
        "--!strict",
        "-- GERADO por tools/roupas/tanga.py (não edite à mão: mude lá e gere de novo).",
        "-- Peças da tanga: centro e tamanho no espaço do LowerTorso do \"Man\" (escala 1). As malhas ficam em",
        "-- ServerStorage > ModelosRoupas com estes nomes. \"ossos\" = tem os ossos das colunas (balança).",
        "-- colunas[i] = direção (para fora) da coluna de ossos C<i>_1 / C<i>_2; pontas[i] = ponto da bainha dela.",
        "-- corpo = meia-largura (X) e meia-profundidade (Z) do corpo sem músculos debaixo do pano; quadril = Size do",
        "-- LowerTorso nessa escala (para saber quanto o corpo de agora cresceu).",
        "return {",
        f"\tcorpo = {v(corpo)},",
        f"\tquadril = {v(CORPO['LowerTorso']['size'])},",
        "\tpecas = {",
    ]
    for p in lista:
        mn, mx = p["V"].min(0), p["V"].max(0)
        linhas.append(f'\t\t{{ nome = "{p["nome"]}", ossos = {"true" if p["ossos"] else "false"}, '
                      f'centro = {v((mn + mx) / 2)}, tamanho = {v(mx - mn)} }},')
    linhas.append("\t},")
    linhas.append("\tcolunas = {")
    linhas += [f"\t\t{v(n)}," for n in normais]
    linhas.append("\t},")
    # ponta de baixo de cada coluna (na bainha): o fim da corrente de pontos do pano no cliente
    linhas.append("\tpontas = {")
    for a in ANG_COL:
        x, z = contorno(a, 1.0, Y_BARRA)
        linhas.append(f"\t\t{v([float(x), Y_BARRA, float(z)])},")
    linhas.append("\t},")
    linhas.append("\tossos = {")
    for nome, pai, pos in lista_ossos:
        linhas.append(f'\t\t{{ nome = "{nome}", pai = {f"{chr(34)}{pai}{chr(34)}" if pai else "nil"}, posicao = {v(pos)} }},')
    linhas.append("\t},")
    linhas.append("}")
    open(SAIDA_LUAU, "w", encoding="utf-8").write("\n".join(linhas) + "\n")
    print(SAIDA_LUAU)


if __name__ == "__main__":
    lista = pecas()
    escrever_glb(lista)
    escrever_luau(lista)
    if len(sys.argv) > 1:
        saida = {}
        for p in lista:
            item = dict(v=np.round(p["V"], 4).tolist(), n=np.round(normais_suaves(p["V"], p["T"]), 3).tolist(),
                        t=p["T"].tolist())
            if p["ossos"]:
                J, W = pesos(p["V"])
                item["j"] = J.tolist()
                item["w"] = np.round(W, 3).tolist()
            saida[p["nome"]] = item
        saida["_ossos"] = [dict(nome=n, pai=pa, p=[round(float(c), 4) for c in pos]) for n, pa, pos in ossos()[0]]
        json.dump(saida, open(sys.argv[1], "w"))
        print(sys.argv[1])
