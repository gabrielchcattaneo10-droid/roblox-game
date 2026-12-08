"""Leva o corpo esculpido para o jogo: assets/corpo.glb (R15 com ossos e mapa de fibras) e
src/shared/MusculosPele.luau (caminho de cada ponto da pele: 0% -> 50% -> 100%, e o músculo que manda nele).

Entrada: niveis.npz (tools/tronco/niveis.py: mesma malha em 0%, 50% e 100%) e o mapa de normais do 50%
(tools/tronco/blender_assar.py).
Uso: python3 -I tools/tronco/gerar_jogo.py niveis.npz normal50.png assets/corpo.glb [regioes.npz]
"""
import base64
import io
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import mao as MAO  # noqa: E402
import sdf as S  # noqa: E402
import tronco as T  # noqa: E402

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
K = 0.844          # escala: unidades do script -> studs
SOLA = -3.28       # sola do pé no script
CHAO = -2.59       # sola do pé no arquivo do jogo
ESCALA_PELE = 10000
LIMITE_TRIANGULOS = 20000
LIMIAR = 0.002     # abaixo disso o ponto não cresce (studs)
MISTURA_JUNTAS = 10  # quanto a pele mistura os ossos perto das juntas (dobra lisa ao andar)
MISTURA_GRUPOS = 5   # quanto uma região se mistura com a vizinha na borda
TEXTURA = 1024       # tamanho do mapa de fibras no arquivo (o Roblox usa até 1024)

# Esqueleto no 0% (coordenadas do script; lado direito em x negativo)
JUNTAS = {
    "Root": (None, (0, -0.25, 0)),
    "HumanoidRootNode": ("Root", (0, -0.25, 0)),
    "LowerTorso": ("HumanoidRootNode", (0, -0.25, 0)),
    "UpperTorso": ("LowerTorso", (0, -0.1, 0)),
    "Head": ("UpperTorso", (0, 2.3, -0.04)),
    "RightUpperArm": ("UpperTorso", (-1.22, 1.42, 0)),
    "RightLowerArm": ("RightUpperArm", (-1.55, 0.22, -0.02)),
    "RightHand": ("RightLowerArm", (-1.68, -0.88, 0.06)),
    "RightUpperLeg": ("LowerTorso", (-0.42, -0.45, 0)),
    "RightLowerLeg": ("RightUpperLeg", (-0.46, -1.82, 0)),
    "RightFoot": ("RightLowerLeg", (-0.46, -2.95, -0.03)),
}
for _n in list(JUNTAS):
    if _n.startswith("Right"):
        pai, (x, y, z) = JUNTAS[_n]
        JUNTAS[_n.replace("Right", "Left")] = (pai.replace("Right", "Left"), (-x, y, z))
PARTES = ["UpperTorso", "LowerTorso", "Head"] + [f"{l}{p}" for l in ("Right", "Left")
                                                  for p in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]
CINTURA = -0.12    # abaixo disso é o LowerTorso, embaixo do último gominho
UV_MAO = (0.003, 0.997)   # a mão usa um cantinho liso da textura (sem fibras, cor de pele)

# Short de academia (pintado na textura de cor; o resto do corpo fica com a cor de pele do jogador)
SHORT = dict(
    cintura=-0.13,            # altura do cós (na frente; atrás sobe um pouco)
    barra=-0.98,              # altura da barra na coxa
    fenda=0.15,               # quanto a barra sobe no lado de fora da coxa (fenda lateral)
    cos=0.065,                # altura do cós
    friso=0.02,               # largura dos frisos dourados
    cor=(160, 20, 26),        # vermelho espartano
    cor_cos=(105, 12, 16),
    cor_friso=(214, 170, 62),
)


def jogo(P):
    """Coordenadas do script -> studs do arquivo (+Z = frente, direita em -X)."""
    P = np.asarray(P, float)
    return np.stack([P[..., 0] * K, (P[..., 1] - SOLA) * K + CHAO, P[..., 2] * K], -1)


# ---------------------------------------------------------------------------
def vizinhos(F, n):
    a, b = [], []
    for face in F:
        k = len(face)
        for i in range(k):
            a.append(face[i])
            b.append(face[(i + 1) % k])
    a, b = np.array(a + b), np.array(b + a)
    return a, b, np.bincount(a, minlength=n)


def alisar(D, viz, vezes):
    a, b, grau = viz
    for _ in range(vezes):
        soma = np.zeros_like(D)
        np.add.at(soma, a, D[b])
        D = 0.5 * D + 0.5 * soma / np.maximum(grau, 1)[:, None]
    return D


def sig(v, w=0.05):
    return 1 / (1 + np.exp(-v / w))


def eh_braco(P):
    """Braço (incluindo ombro de fora): embaixo da axila decide pelo campo; em cima, pela distância do meio."""
    T.PARTE[0] = "braco"
    fb = T.campo(P[None], 0.0)[0]
    T.PARTE[0] = "corpo"
    fc = T.campo(P[None], 0.0)[0]
    T.PARTE[0] = None
    ax, y = np.abs(P[:, 0]), P[:, 1]
    baixo = (y < 1.1) & (np.abs(fb) < np.abs(fc))
    alto = (y >= 1.1) & (ax > 1.12 + 0.25 * np.clip(y - 1.42, 0, None))
    return baixo | alto


def classificar(P0):
    ax, y = np.abs(P0[:, 0]), P0[:, 1]
    lado = np.where(P0[:, 0] < 0, "Right", "Left")
    braco = eh_braco(P0)
    partes = np.empty(len(P0), dtype=object)
    for k in range(len(P0)):
        if braco[k]:
            p = "UpperArm" if y[k] > 0.22 else ("LowerArm" if y[k] > -0.88 else "Hand")
            partes[k] = lado[k] + p
        elif y[k] >= CINTURA:
            partes[k] = "UpperTorso"
        elif y[k] >= -0.62 - 0.25 * np.clip(ax[k] - 0.25, 0, 1):
            partes[k] = "LowerTorso"
        else:
            p = "UpperLeg" if y[k] > -1.82 else ("LowerLeg" if y[k] > -2.95 else "Foot")
            partes[k] = lado[k] + p
    return partes


def pesos_pele(partes, viz):
    idx = {p: i for i, p in enumerate(PARTES)}
    n = len(partes)
    W = np.zeros((n, len(PARTES)))
    W[np.arange(n), [idx[p] for p in partes]] = 1.0
    W = alisar(W, viz, MISTURA_JUNTAS)
    lista = []
    for k in range(n):
        top = np.argsort(-W[k])[:4]
        ws = W[k, top]
        ws = np.where(ws > 0.03, ws, 0)
        lista.append([(PARTES[j], float(w / ws.sum())) for j, w in zip(top, ws) if w > 0])
    return lista


# ---------------------------------------------------------------------------
# Regiões: cada ponto cresce com os músculos da região dele (lado D = direita = x negativo).
def grupos_regioes(P50, partes, viz):
    x, y, z = P50[:, 0], P50[:, 1], P50[:, 2]
    ax = np.abs(x)
    nomes = []
    colunas = []

    def add(nome, musculos, w):
        nomes.append((nome, musculos))
        colunas.append(np.asarray(w, float))

    braco_sup = np.array([p.endswith("UpperArm") for p in partes], float)
    antebraco = np.array([p.endswith("LowerArm") for p in partes], float)
    coxa = np.array([p.endswith("UpperLeg") for p in partes], float)
    canela = np.array([p.endswith("LowerLeg") for p in partes], float)
    tronco = np.array([p in ("UpperTorso", "LowerTorso") for p in partes], float)
    frente = sig(z, 0.06)
    tras = 1 - frente
    # deltoide: a "bola" do ombro (tronco ou braço)
    ombro = sig(ax - 0.95, 0.05) * sig(y - 1.05, 0.06)
    # no braço: lado de fora do eixo do braço = cabeça longa do bíceps
    eixo_x = 1.32 + (1.55 - 1.32) * np.clip((1.42 - y) / 1.2, 0, 1)
    for lado, sel in (("D", x < 0), ("E", x >= 0)):
        s = sel.astype(float)
        nao_ombro = (1 - ombro)
        add(f"Peitoral_{lado}", ["PeitoralEsternal", "PeitoralClavicular"],
            s * tronco * frente * sig(y - 0.95) * (1 - sig(y - 1.85)) * nao_ombro * (1 - sig(ax - 1.0)))
        add(f"DeltoideAnterior_{lado}", ["DeltoideAnterior"], s * ombro * sig(z - 0.12, 0.06))
        add(f"DeltoideLateral_{lado}", ["DeltoideLateral"], s * ombro * (1 - sig(z - 0.12, 0.06)) * sig(z + 0.12, 0.06))
        add(f"DeltoidePosterior_{lado}", ["DeltoidePosterior"], s * ombro * (1 - sig(z + 0.12, 0.06)))
        add(f"BicepsLongo_{lado}", ["BicepsLongo"], s * braco_sup * nao_ombro * frente * sig(ax - eixo_x, 0.04))
        add(f"BicepsCurto_{lado}", ["BicepsCurto"], s * braco_sup * nao_ombro * frente * (1 - sig(ax - eixo_x, 0.04)))
        add(f"Triceps_{lado}", ["TricepsLongo", "TricepsLateral", "TricepsMedial"], s * braco_sup * nao_ombro * tras)
        add(f"AntebracoFrente_{lado}", ["Braquiorradial", "FlexoresAntebraco"], s * antebraco * frente)
        add(f"AntebracoTras_{lado}", ["ExtensoresAntebraco"], s * antebraco * tras)
        add(f"TrapezioSuperior_{lado}", ["TrapezioSuperior"], s * tronco * sig(y - 1.8) * nao_ombro)
        add(f"Dorsal_{lado}", ["Dorsal"], s * tronco * tras * sig(y - 0.25) * (1 - sig(y - 1.6)) * sig(ax - 0.3) * nao_ombro)
        add(f"Obliquos_{lado}", ["Obliquos"], s * tronco * sig(ax - 0.36) * sig(z + 0.1) * sig(y + 0.3) * (1 - sig(y - 0.95))
            * nao_ombro)
        add(f"Quadriceps_{lado}", ["RetoFemoral", "VastoLateral", "VastoMedial", "Adutores"], s * coxa * frente)
        add(f"Posterior_{lado}", ["BicepsFemoral", "Semitendinoso"], s * coxa * tras * (1 - sig(y + 0.85)))
        add(f"Tibial_{lado}", ["TibialAnterior"], s * canela * frente)
        add(f"Panturrilha_{lado}", ["GastrocnemioMedial", "GastrocnemioLateral", "Soleo"], s * canela * tras)
        add(f"Gluteo_{lado}", ["Gluteo"], s * tras * (1 - sig(y + 0.05)) * sig(y + 0.95) * sig(ax - 0.03, 0.02)
            * (coxa + tronco).clip(0, 1))
    add("Trapezio_C", ["Trapezio"], tronco * tras * sig(y - 1.1) * (1 - sig(y - 1.8)) * (1 - sig(ax - 0.6)))
    add("Abdomen_C", ["Abdomen"], tronco * frente * (1 - sig(ax - 0.36)) * sig(y + 0.2) * (1 - sig(y - 1.0)))
    G = np.stack(colunas, 1)
    # cada ponto fica com a região mais forte (a mistura vem do alisamento)
    forte = G.max(1)
    G = np.where(G == forte[:, None], G, 0) * (forte > 0.25)[:, None]
    G = (G > 0).astype(float)
    geral = 1 - G.max(1)
    G = np.concatenate([G, geral[:, None]], 1)
    nomes.append(("Geral", lista_musculos()))
    G = alisar(G, viz, MISTURA_GRUPOS)
    G /= np.maximum(G.sum(1, keepdims=True), 1e-9)
    return G, [dict(nome=n, musculos=m) for n, m in nomes]


def lista_musculos():
    import re
    texto = open(os.path.join(RAIZ, "src", "shared", "Musculos.luau")).read()
    bloco = texto[texto.index("Musculos.LISTA = {"):]
    return re.findall(r'"(\w+)"', bloco[:bloco.index("}")])


# ---------------------------------------------------------------------------
def cabeca():
    """Cabeça simples (o jogo troca pela cabeça do avatar): pescoço e crânio."""
    passo = 0.05
    lo, hi = np.array([-0.6, 2.0, -0.6]), np.array([0.6, 3.6, 0.65])
    eixos = [np.arange(a, b + passo, passo) for a, b in zip(lo, hi)]
    Pg = np.stack(np.meshgrid(*eixos, indexing="ij"), -1)
    f = S.elipsoide(Pg, (0, 2.95, 0.03), (0.44, 0.54, 0.5))
    f = S.uniao_suave(f, S.capsula(Pg, (0, 2.1, -0.04), (0, 2.7, -0.02), 0.25), 0.1)
    f = S.corte_suave(f, Pg[..., 1] - 2.15, 0.02)   # fecha embaixo do pescoço
    V, Q = S.surface_nets(f.astype(np.float64), lo, passo)
    I = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
    return V, I


def normais_tri(P, I):
    N = np.zeros_like(P)
    n = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    for k in range(3):
        np.add.at(N, I[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


def montar(d):
    P0, P50, P100 = d["P0"], d["P50"], d["P100"]
    F = [list(f) for f in d["F"]]
    Lc = [list(c) for c in d["L"]]
    UV = d["UV"]
    n = len(P0)
    viz = vizinhos(F, n)
    partes_v = classificar(P0)
    pesos = pesos_pele(partes_v, viz)
    G, grupos = grupos_regioes(P50, partes_v, viz)

    # triângulos, separando os pontos que têm UV diferentes (costura da textura)
    tris, cantos = [], []
    for f, c in zip(F, Lc):
        for i in range(1, len(f) - 1):
            tris.append((f[0], f[i], f[i + 1]))
            cantos.append((c[0], c[i], c[i + 1]))
    tris, cantos = np.array(tris), np.array(cantos)
    # a frente do arquivo é +Z: confere que as faces apontam para fora
    cen = P0[tris].mean(1)
    nf = np.cross(P0[tris[:, 1]] - P0[tris[:, 0]], P0[tris[:, 2]] - P0[tris[:, 0]])
    T.PARTE[0] = None
    T.FIBRA = 0.0
    gr = (T.campo((cen + 0.01 * nf / np.maximum(np.linalg.norm(nf, axis=1, keepdims=True), 1e-9))[None], 0.0)[0])
    if (gr < 0).mean() > 0.5:
        tris, cantos = tris[:, ::-1], cantos[:, ::-1]
    uvr = np.round(UV * 8192).astype(np.int64)
    dono = np.array([partes_v[t[0]] if partes_v[t[0]] in (partes_v[t[1]], partes_v[t[2]]) else partes_v[t[1]]
                     for t in tris], dtype=object)
    N0 = normais_tri(jogo(P0), tris)
    corpo = {}
    for nome in PARTES:
        if nome == "Head":
            continue
        sel = np.where(dono == nome)[0]
        chave = {}
        ids, uvs, I = [], [], []
        for t in sel:
            tri = []
            for v, c in zip(tris[t], cantos[t]):
                k = (v, uvr[c, 0], uvr[c, 1])
                if k not in chave:
                    chave[k] = len(ids)
                    ids.append(v)
                    uvs.append(UV[c])
                tri.append(chave[k])
            I.append(tri)
        ids = np.array(ids)
        corpo[nome] = dict(P=jogo(P0[ids]), N=N0[ids], UV=np.array(uvs), I=np.array(I, np.uint32),
                           pesos=[pesos[k] for k in ids], idx=ids)
    G_mao = {}
    for lado in ("Right", "Left"):
        sel = np.where(partes_v == lado + "Hand")[0]
        G_mao[lado] = dict(t1=(P50[sel] - P0[sel]).mean(0), t2=(P100[sel] - P0[sel] - (P50[sel] - P0[sel])).mean(0),
                           G=G[sel].mean(0))
    for lado in ("Right", "Left"):
        corpo[lado + "Hand"] = mao_do_jogo(lado, G_mao[lado], P0[partes_v == "RightLowerArm"])
    Vh, Ih = cabeca()
    corpo["Head"] = dict(P=jogo(Vh), N=normais_tri(jogo(Vh), Ih), UV=np.full((len(Vh), 2), 0.0001),
                         I=Ih.astype(np.uint32), pesos=[[("Head", 1.0)]] * len(Vh))
    info = dict(base=jogo(P0), meio=jogo(P50), cem=jogo(P100), G=G, grupos=grupos, partes=partes_v,
                tris=tris, cantos=cantos, dono=dono, UV=UV, P0=P0)
    return corpo, info


# ---------------------------------------------------------------------------
def mao_do_jogo(lado, crescer, antebraco):
    """Mão nova (tools/tronco/mao.py) no punho do corpo: malha, caminho do aberto ao fechado e a pegada."""
    V, Q, Vf, centro = MAO.mao()
    I = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
    _, (px, py, pz) = JUNTAS["RightHand"]
    _, (cx, cy, cz) = JUNTAS["RightLowerArm"]
    punho = np.array([px, py, pz], float)
    d = punho - np.array([cx, cy, cz], float)
    d /= np.linalg.norm(d)
    # gira a mão (feita com os dedos para -y) para continuar a linha do antebraço
    a, b = np.array([0.0, -1.0, 0.0]), d
    eixo = np.cross(a, b)
    ang = np.degrees(np.arctan2(np.linalg.norm(eixo), a @ b))
    R = MAO.rot(eixo, ang) if np.linalg.norm(eixo) > 1e-9 else np.eye(3)
    P, Pf = V @ R.T + punho, Vf @ R.T + punho
    c = R @ centro + punho
    # o punho da mão segue o formato do fim do antebraço (encaixe liso, sem degrau)
    e1 = np.cross(d, [0.0, 0.0, 1.0])
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(d, e1)

    def polar(Q):
        v = Q - punho
        alt = -(v @ d)                       # > 0: dentro do antebraço
        w = v + np.outer(alt, d)
        return alt, np.arctan2(w @ e2, w @ e1), np.linalg.norm(w, axis=1), w
    alt_a, th_a, r_a, _ = polar(antebraco)
    perto = (alt_a > -0.01) & (alt_a < 0.12)
    caixas = np.linspace(-np.pi, np.pi, 25)
    raio = np.array([np.percentile(r_a[perto & (th_a >= a) & (th_a < b)], 90) if (perto & (th_a >= a) & (th_a < b)).sum()
                     else np.nan for a, b in zip(caixas[:-1], caixas[1:])])
    raio = np.where(np.isnan(raio), np.nanmean(raio), raio)
    meio = (caixas[:-1] + caixas[1:]) / 2
    alt, th, r, w = polar(P)
    alvo = np.interp(th, meio, raio, period=2 * np.pi) * 0.985
    quanto = np.clip((alt + 0.07) / 0.07, 0, 1)
    quanto = quanto * quanto * (3 - 2 * quanto)
    novo_r = r + (alvo - r) * quanto
    desloca = w / np.maximum(r, 1e-9)[:, None] * (novo_r - r)[:, None]
    P, Pf = P + desloca, Pf + desloca
    polegar, palma = R @ np.array([0.0, 0.0, 1.0]), R @ np.array([1.0, 0.0, 0.0])
    if lado == "Left":
        espelho = np.array([-1.0, 1.0, 1.0])
        P, Pf, c, polegar, palma = P * espelho, Pf * espelho, c * espelho, polegar * espelho, palma * espelho
        I = I[:, ::-1]
    # faces para fora
    vol = np.einsum("ij,ij->i", P[I[:, 0]], np.cross(P[I[:, 1]], P[I[:, 2]])).sum()
    if vol < 0:
        I = I[:, ::-1]
    n = len(P)
    nome = lado + "Hand"
    Pj = jogo(P)
    return dict(P=Pj, N=normais_tri(Pj, I), UV=np.tile(np.array(UV_MAO), (n, 1)), I=I.astype(np.uint32),
                pesos=[[(nome, 1.0)]] * n,
                pele=dict(d1=np.tile(crescer["t1"] * K, (n, 1)), d2=np.tile(crescer["t2"] * K, (n, 1)),
                          G=np.tile(crescer["G"], (n, 1)), fechar=(Pf - P) * K),
                pegada=dict(centro=jogo(c), polegar=polegar, palma=palma))


# ---------------------------------------------------------------------------
def pintar_short(info, tamanho):
    """Textura de cor (RGBA): pele = branco com alfa 1 (o jogo pinta com a cor de pele do jogador);
    short = cor do short com alfa 0. Devolve também a máscara do short (para alisar o relevo do tecido)."""
    P0, tris, cantos, UV, dono = info["P0"], info["tris"], info["cantos"], info["UV"], info["dono"]
    N = tamanho * 2   # pinta no dobro e reduz (bordas lisas)
    cor = np.zeros((N, N, 3), np.float32)
    alfa = np.zeros((N, N), np.float32)
    pintado = np.zeros((N, N), bool)
    pele = np.array([255.0, 255.0, 255.0])
    fora_dos_bracos = np.array([not str(p).endswith(("Arm", "Hand")) for p in dono])
    for t in range(len(tris)):
        uv = UV[cantos[t]]
        px = np.stack([uv[:, 0] * N, (1 - uv[:, 1]) * N], 1) - 0.5
        lo = np.floor(px.min(0)).astype(int)
        hi = np.ceil(px.max(0)).astype(int)
        lo = np.clip(lo, 0, N - 1)
        hi = np.clip(hi, 0, N - 1)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        q = np.stack([xs.ravel(), ys.ravel()], 1).astype(float)
        a, b, c = px
        m = np.array([b - a, c - a]).T
        det = np.linalg.det(m)
        if abs(det) < 1e-12:
            continue
        lam = np.linalg.solve(m, (q - a).T).T
        w = np.stack([1 - lam.sum(1), lam[:, 0], lam[:, 1]], 1)
        dentro = (w > -0.02).all(1)
        if not dentro.any():
            continue
        q, w = q[dentro].astype(int), w[dentro]
        pos = w @ P0[tris[t]]
        if fora_dos_bracos[t]:
            c_, a_ = cor_short(pos)
        else:
            c_, a_ = np.tile(pele, (len(pos), 1)), np.ones(len(pos))
        cor[q[:, 1], q[:, 0]] = c_
        alfa[q[:, 1], q[:, 0]] = a_
        pintado[q[:, 1], q[:, 0]] = True
    # o que não é pele de ninguém: cor de pele (evita borda colorida nas costuras ao reduzir a textura)
    cor[~pintado] = pele
    alfa[~pintado] = 1
    # espalha um pouco as bordas das ilhas para fora (costuras sem risco)
    for _ in range(4):
        borda = ~pintado
        viz = np.zeros_like(alfa)
        soma_c = np.zeros_like(cor)
        soma_a = np.zeros_like(alfa)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            pv = np.roll(np.roll(pintado, dy, 0), dx, 1)
            soma_c += np.roll(np.roll(cor, dy, 0), dx, 1) * pv[..., None]
            soma_a += np.roll(np.roll(alfa, dy, 0), dx, 1) * pv
            viz += pv
        novo = borda & (viz > 0)
        cor[novo] = soma_c[novo] / viz[novo][:, None]
        alfa[novo] = soma_a[novo] / viz[novo]
        pintado |= novo
    rgba = np.concatenate([cor, alfa[..., None] * 255], -1).reshape(tamanho, 2, tamanho, 2, 4).mean((1, 3))
    # cantinho da mão: pele lisa
    rgba[:8, :8] = [255, 255, 255, 255]
    return np.clip(rgba, 0, 255).astype(np.uint8)


def cor_short(P):
    """Cor e alfa do short em cada ponto (coordenadas do 0%)."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    S_ = SHORT
    tras = 1 / (1 + np.exp(z / 0.08))
    topo = S_["cintura"] + 0.03 * tras
    # barra: na coxa, sobe no lado de fora (fenda lateral)
    lado_fora = np.arctan2(z, ax - 0.44)
    barra = S_["barra"] + S_["fenda"] * np.exp(-(lado_fora / 0.4) ** 2) * (ax > 0.3)
    dentro = (y < topo) & (y > barra)
    cor = np.tile(np.array([255.0, 255.0, 255.0]), (len(P), 1))
    alfa = np.ones(len(P))
    base = np.array(S_["cor"], float)
    cor[dentro] = base
    alfa[dentro] = 0
    cos = dentro & (y > topo - S_["cos"])
    cor[cos] = S_["cor_cos"]
    f = S_["friso"]
    friso = dentro & (((y <= topo - S_["cos"]) & (y > topo - S_["cos"] - f))     # embaixo do cós
                      | (y < barra + f * 1.4)                                    # na barra
                      | ((np.abs(z) < f * 1.1) & (ax > 0.5) & (y < topo - S_["cos"])))  # costura do lado
    cor[friso] = S_["cor_friso"]
    return cor, alfa


# ---------------------------------------------------------------------------
def escrever_glb(caminho, partes, textura_png, cor_rgba=None):
    ossos = {n: (pai, jogo(p)) for n, (pai, p) in JUNTAS.items()}
    nomes = list(ossos)
    indice = {n: i for i, n in enumerate(nomes)}
    binario = bytearray()
    views, accessors = [], []

    def view(dados, alvo=None):
        while len(binario) % 4:
            binario.append(0)
        off = len(binario)
        binario.extend(dados)
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(dados)}
        if alvo:
            v["target"] = alvo
        views.append(v)
        return len(views) - 1

    def acc(arr, comp, tipo, alvo=34962, minmax=False):
        a = {"bufferView": view(arr.tobytes(), alvo), "componentType": comp, "count": len(arr), "type": tipo}
        if minmax:
            a["min"] = arr.min(axis=0).tolist()
            a["max"] = arr.max(axis=0).tolist()
        accessors.append(a)
        return len(accessors) - 1

    nodes = []
    for nome in nomes:
        pai = ossos[nome][0]
        local = ossos[nome][1] - (ossos[pai][1] if pai else 0)
        nodes.append({"name": nome, "translation": [float(v) for v in local], "children": []})
    for nome in nomes:
        if ossos[nome][0]:
            nodes[indice[ossos[nome][0]]]["children"].append(indice[nome])
    for nd in nodes:
        if not nd["children"]:
            del nd["children"]
    ibm = np.zeros((len(nomes), 16), dtype=np.float32)
    for i, nome in enumerate(nomes):
        m = np.eye(4, dtype=np.float32)
        m[:3, 3] = -ossos[nome][1]
        ibm[i] = m.T.reshape(-1)
    skin = {"joints": list(range(len(nomes))), "inverseBindMatrices": acc(ibm, 5126, "MAT4", alvo=None),
            "skeleton": 0, "name": "Corpo"}
    img = Image.open(textura_png).convert("RGB").resize((TEXTURA, TEXTURA), Image.LANCZOS)
    if cor_rgba is not None:
        # tecido do short: liso (sem as fibras dos músculos por baixo)
        nm = np.asarray(img).astype(np.float32)
        tecido = (1 - cor_rgba[..., 3:4] / 255.0) * 0.85
        nm = nm * (1 - tecido) + np.array([128, 128, 255], np.float32) * tecido
        img = Image.fromarray(np.clip(nm, 0, 255).astype(np.uint8))
    buf = io.BytesIO()
    img.save(buf, "PNG", optimize=True)
    imagem_view = view(buf.getvalue())
    cor_view = None
    if cor_rgba is not None:
        buf = io.BytesIO()
        Image.fromarray(cor_rgba, "RGBA").save(buf, "PNG", optimize=True)
        cor_view = view(buf.getvalue())
    meshes, malhas = [], []
    for nome, d in partes.items():
        J = np.zeros((len(d["P"]), 4), np.uint16)
        W = np.zeros((len(d["P"]), 4), np.float32)
        for k, inf in enumerate(d["pesos"]):
            for c, (o, w) in enumerate(inf):
                J[k, c] = indice[o]
                W[k, c] = w
        uv = d["UV"].astype(np.float32).copy()
        uv[:, 1] = 1 - uv[:, 1]   # glTF: v de cima para baixo
        attrs = {"POSITION": acc(d["P"].astype(np.float32), 5126, "VEC3", minmax=True),
                 "NORMAL": acc(d["N"].astype(np.float32), 5126, "VEC3"),
                 "TEXCOORD_0": acc(uv, 5126, "VEC2"),
                 "JOINTS_0": acc(J, 5123, "VEC4"),
                 "WEIGHTS_0": acc(W, 5126, "VEC4")}
        idx = acc(d["I"].astype(np.uint32).reshape(-1), 5125, "SCALAR", alvo=34963)
        meshes.append({"name": nome + "_Geo", "primitives": [{"attributes": attrs, "indices": idx,
                                                               "material": 1 if nome == "Head" else 0}]})
        nodes.append({"name": nome + "_Geo", "mesh": len(meshes) - 1, "skin": 0})
        malhas.append(len(nodes) - 1)
    gltf = {
        "asset": {"version": "2.0", "generator": "tools/tronco/gerar_jogo.py"},
        "scene": 0,
        "scenes": [{"name": "CorpoAcademia", "nodes": [0] + malhas}],
        "nodes": nodes, "meshes": meshes, "skins": [skin],
        "images": [{"bufferView": imagem_view, "mimeType": "image/png", "name": "Fibras"}]
        + ([{"bufferView": cor_view, "mimeType": "image/png", "name": "CorShort"}] if cor_view is not None else []),
        "samplers": [{"magFilter": 9729, "minFilter": 9987}],
        "textures": [{"source": 0, "sampler": 0}] + ([{"source": 1, "sampler": 0}] if cor_view is not None else []),
        "materials": [
            {"name": "Pele", "normalTexture": {"index": 0},
             "pbrMetallicRoughness": dict({"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 0.6},
                                          **({"baseColorTexture": {"index": 1}} if cor_view is not None else {}))},
            {"name": "Cabeca", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0,
                                                         "roughnessFactor": 0.7}},
        ],
        "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(binario)}],
    }
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    while len(binario) % 4:
        binario.append(0)
    with open(caminho, "wb") as fp:
        fp.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binario)))
        fp.write(struct.pack("<II", len(js), 0x4E4F534A))
        fp.write(js)
        fp.write(struct.pack("<II", len(binario), 0x004E4942))
        fp.write(binario)


def escrever_pele(caminho, corpo, info):
    base, meio, cem, W, grupos = info["base"], info["meio"], info["cem"], info["G"], info["grupos"]
    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/tronco/gerar_jogo.py — não edite à mão.",
        "-- Pele que cresce: para cada parte, registros de 21 bytes (base64):",
        "--   x, y, z no 0%, dx, dy, dz do 0% ao 50% e ex, ey, ez do 50% ao 100%",
        "--   (int16, / ESCALA), região 1, região 2 (u8, índice em GRUPOS a partir de 1) e",
        "--   mistura (u8, 0 = só a 1, 255 = só a 2). Posições no sistema do ARQUIVO.",
        "",
        "local M = {}",
        "",
        f"M.ESCALA = {ESCALA_PELE}",
        "",
        "-- Cada região cresce com a média destes músculos.",
        "M.GRUPOS = {",
    ]
    for g in grupos:
        linhas.append(f'\t{{ nome = "{g["nome"]}", musculos = {{ {", ".join(chr(34) + m + chr(34) for m in g["musculos"])} }} }},')
    linhas += ["} :: { { nome: string, musculos: { string } } }", "", "M.PARTES = {"]
    total = 0
    for nome, d in corpo.items():
        extra = ""
        if "pele" in d:   # mão: todos os pontos (crescem junto com o punho e fecham na barra)
            pl = d["pele"]
            ids = np.arange(len(d["P"]))
            pos, d1v, d2v, w = d["P"], pl["d1"], pl["d2"], pl["G"]
            fechar = np.round(pl["fechar"] * ESCALA_PELE)
            assert np.abs(fechar).max() < 32767
            extra = f', fechar = "{base64.b64encode(fechar.astype("<i2").tobytes()).decode()}"'
        elif "idx" in d:
            idx = d["idx"]
            d1, d2 = meio[idx] - base[idx], cem[idx] - meio[idx]
            mexe = (np.linalg.norm(d1, axis=1) + np.linalg.norm(d2, axis=1)) > LIMIAR
            ids = idx[mexe]
            pos, d1v, d2v, w = base[ids], d1[mexe], d2[mexe], W[ids]
        else:
            continue
        top = np.argsort(-w, axis=1)[:, :2]
        w1 = w[np.arange(len(ids)), top[:, 0]]
        w2 = w[np.arange(len(ids)), top[:, 1]]
        mistura = np.where(w1 + w2 > 0, w2 / np.maximum(w1 + w2, 1e-9), 0)
        reg = np.zeros(len(ids), dtype=[("p", "<i2", 3), ("d", "<i2", 3), ("e", "<i2", 3), ("m", "u1", 2), ("b", "u1")])
        for campo_, v in (("p", pos), ("d", d1v), ("e", d2v)):
            assert np.abs(v).max() * ESCALA_PELE < 32767, f"{nome}: valor grande demais para int16"
            reg[campo_] = np.round(v * ESCALA_PELE)
        reg["m"] = top + 1
        reg["b"] = np.round(mistura * 255)
        texto = base64.b64encode(reg.tobytes()).decode()
        mn, mx = d["P"].min(0), d["P"].max(0)
        linhas.append(f"\t{nome} = {{ n = {len(ids)}, minimo = Vector3.new({mn[0]:.4f}, {mn[1]:.4f}, {mn[2]:.4f}), "
                      f"maximo = Vector3.new({mx[0]:.4f}, {mx[1]:.4f}, {mx[2]:.4f}),")
        linhas.append(f'\t\tdados = "{texto}"{extra} }},')
        total += len(ids)
    linhas += ["} :: { [string]: { n: number, minimo: Vector3, maximo: Vector3, dados: string, fechar: string? } }", ""]
    # pegada: onde fica a barra na mão fechada (centro) e para onde apontam o polegar e a palma (arquivo)
    linhas.append("-- Mão fechada: centro da barra, lado do polegar e lado da palma (sistema do ARQUIVO).")
    linhas.append("M.PEGADA = {")
    for nome, d in corpo.items():
        if "pegada" in d:
            g = d["pegada"]
            v = lambda a: f"Vector3.new({a[0]:.4f}, {a[1]:.4f}, {a[2]:.4f})"  # noqa: E731
            linhas.append(f"\t{nome} = {{ centro = {v(g['centro'])}, polegar = {v(g['polegar'])}, palma = {v(g['palma'])} }},")
    linhas += ["} :: { [string]: { centro: Vector3, polegar: Vector3, palma: Vector3 } }", "", "return M", ""]
    with open(caminho, "w") as fp:
        fp.write("\n".join(linhas))
    return total


def main():
    d = np.load(sys.argv[1], allow_pickle=True)
    corpo, info = montar(d)
    cor = pintar_short(info, TEXTURA)
    Image.fromarray(cor, "RGBA").save(os.path.join(RAIZ, "assets", "corpo_cor.png"))
    escrever_glb(sys.argv[3], corpo, sys.argv[2], cor)
    n = escrever_pele(os.path.join(RAIZ, "src", "shared", "MusculosPele.luau"), corpo, info)
    if len(sys.argv) > 4:   # para conferir as regiões e as partes nas fotos
        np.savez(sys.argv[4], G=info["G"], partes=info["partes"].astype(str),
                 grupos=np.array([g["nome"] for g in info["grupos"]]))
    for nome, p in corpo.items():
        print(f"  {nome}: {len(p['I'])} triângulos, {len(p['P'])} pontos")
        assert len(p["I"]) < LIMITE_TRIANGULOS, "malha com triângulos demais para o Roblox"
    regras = open(os.path.join(RAIZ, "src", "shared", "Musculos.luau")).read()
    for g in info["grupos"]:
        for m in g["musculos"]:
            assert f'"{m}"' in regras, f"músculo {m} não existe em Musculos.luau"
    print(f"corpo: {sum(len(p['I']) for p in corpo.values())} triângulos; pele que cresce: {n} pontos, "
          f"{len(info['grupos'])} regiões")


if __name__ == "__main__":
    main()
