"""Gera o corpo do personagem (corpo.glb): um corpo R15 liso, com pele única e short.
Os músculos são peças sólidas à parte (tools/gerar_pecas.py). A lista MUSCULOS abaixo
diz onde cada músculo fica no corpo (usada pelas peças).

Convenção do arquivo (exigida pelo Roblox): personagem olha para +Z, cima = +Y.
A direita do personagem fica em -X. Unidades em studs.

Uso: python3 tools/gerar_corpo.py <arquivo.glb>
"""
import io
import json
import math
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw

# ---------------------------------------------------------------------------
# Esqueleto (posição global de cada osso). Lado direito em -X.
OSSOS = {
    "Root": (None, (0, 0, 0)),
    "HumanoidRootNode": ("Root", (0, 0, 0)),
    "LowerTorso": ("HumanoidRootNode", (0, 0, 0)),
    "UpperTorso": ("LowerTorso", (0, 0.2, 0)),
    "Head": ("UpperTorso", (0, 1.82, 0)),
    "RightUpperArm": ("UpperTorso", (-1.0, 1.55, 0)),
    "RightLowerArm": ("RightUpperArm", (-1.17, 0.45, 0)),
    "RightHand": ("RightLowerArm", (-1.24, -0.5, 0)),
    "LeftUpperArm": ("UpperTorso", (1.0, 1.55, 0)),
    "LeftLowerArm": ("LeftUpperArm", (1.17, 0.45, 0)),
    "LeftHand": ("LeftLowerArm", (1.24, -0.5, 0)),
    "RightUpperLeg": ("LowerTorso", (-0.38, -0.2, 0)),
    "RightLowerLeg": ("RightUpperLeg", (-0.4, -1.28, 0)),
    "RightFoot": ("RightLowerLeg", (-0.4, -2.3, 0)),
    "LeftUpperLeg": ("LowerTorso", (0.38, -0.2, 0)),
    "LeftLowerLeg": ("LeftUpperLeg", (0.4, -1.28, 0)),
    "LeftFoot": ("LeftLowerLeg", (0.4, -2.3, 0)),
}

# ---------------------------------------------------------------------------
# Formato de cada parte: tubo vertical com seção "superelipse".
# Tabela: (y, meia-largura a, meia-profundidade b, deslocamento z), de cima para baixo.
# p = expoente da superelipse (2 = elipse, maior = mais "quadrado").
FORMAS = {
    # tronco esculpido: trapézio descendo até o ombro, ombro largo que cobre o topo do braço,
    # peito, cintura afinando (formato em V)
    "UpperTorso": dict(cx=0, p=2.4, perfil=[
        (1.97, 0.19, 0.18, -0.03), (1.86, 0.25, 0.22, -0.03), (1.78, 0.52, 0.31, -0.02),
        (1.68, 0.86, 0.39, 0.0), (1.52, 0.97, 0.45, 0.02), (1.28, 0.93, 0.49, 0.04),
        (1.0, 0.84, 0.46, 0.03), (0.65, 0.73, 0.41, 0.01), (0.15, 0.70, 0.41, 0.0)]),
    # quadril: desce e arredonda entre as coxas, cobrindo o topo das pernas
    "LowerTorso": dict(cx=0, p=2.3, perfil=[
        (0.30, 0.70, 0.41, 0.0), (0.0, 0.74, 0.43, 0.0), (-0.25, 0.80, 0.46, -0.02),
        (-0.45, 0.76, 0.45, -0.01), (-0.58, 0.50, 0.36, 0.0), (-0.64, 0.22, 0.2, 0.0)]),
    "Head": dict(cx=0, p=2.0, perfil=[
        (3.08, 0.12, 0.14, 0.02), (3.0, 0.38, 0.42, 0.02), (2.8, 0.50, 0.54, 0.03),
        (2.5, 0.52, 0.56, 0.04), (2.25, 0.44, 0.48, 0.05), (2.1, 0.28, 0.30, 0.0),
        (1.78, 0.25, 0.25, -0.02)]),
    # braço: começa dentro do ombro do tronco e desce levemente para fora
    "RightUpperArm": dict(cx=-1.0, p=2.0, cxs=[(1.8, -0.93), (1.5, -1.02), (0.4, -1.17)], perfil=[
        (1.80, 0.20, 0.22, 0.0), (1.68, 0.31, 0.32, 0.0), (1.48, 0.31, 0.31, 0.0),
        (1.1, 0.27, 0.27, 0.0), (0.7, 0.24, 0.24, 0.0), (0.38, 0.23, 0.23, 0.0)]),
    "RightLowerArm": dict(cx=-1.17, p=2.0, cxs=[(0.55, -1.165), (-0.58, -1.24)], perfil=[
        (0.55, 0.23, 0.22, 0.0), (0.3, 0.25, 0.23, 0.0), (0.0, 0.23, 0.20, 0.0),
        (-0.35, 0.19, 0.15, 0.0), (-0.58, 0.17, 0.13, 0.0)]),
    "RightHand": dict(cx=-1.24, p=2.2, perfil=[
        (-0.5, 0.16, 0.12, 0.0), (-0.65, 0.19, 0.11, 0.0), (-0.9, 0.18, 0.10, 0.02),
        (-1.07, 0.12, 0.07, 0.02)]),
    # coxa: topo largo, escondido dentro do quadril
    "RightUpperLeg": dict(cx=-0.38, p=2.0, cxs=[(0.0, -0.36), (-1.33, -0.4)], perfil=[
        (0.0, 0.36, 0.40, 0.0), (-0.25, 0.41, 0.43, 0.0), (-0.65, 0.37, 0.39, 0.0),
        (-1.05, 0.29, 0.30, 0.0), (-1.33, 0.26, 0.27, 0.0)]),
    "RightLowerLeg": dict(cx=-0.4, p=2.0, perfil=[
        (-1.22, 0.26, 0.27, 0.0), (-1.5, 0.28, 0.31, -0.04), (-1.8, 0.25, 0.28, -0.03),
        (-2.1, 0.19, 0.20, 0.0), (-2.32, 0.17, 0.18, 0.0)]),
    "RightFoot": dict(cx=-0.4, p=2.4, perfil=[
        (-2.22, 0.17, 0.20, 0.0), (-2.35, 0.20, 0.36, 0.12), (-2.5, 0.21, 0.42, 0.17),
        (-2.56, 0.19, 0.40, 0.17)]),
}
for nome in list(FORMAS):
    if nome.startswith("Right"):
        f = dict(FORMAS[nome])
        f["cx"] = -f["cx"]
        if "cxs" in f:
            f["cxs"] = [(y, -c) for y, c in f["cxs"]]
        FORMAS[nome.replace("Right", "Left")] = f

# Mistura suave nas articulações: (parte, osso vizinho, y do início, y do fim da mistura)
ARTICULACOES = [
    ("UpperTorso", "LowerTorso", 0.45, 0.15),
    ("LowerTorso", "UpperTorso", 0.0, 0.30),
    ("RightUpperArm", "RightLowerArm", 0.7, 0.38),
    ("RightLowerArm", "RightUpperArm", 0.25, 0.55),
    ("RightLowerArm", "RightHand", -0.3, -0.58),
    ("RightHand", "RightLowerArm", -0.7, -0.5),
    ("RightUpperLeg", "RightLowerLeg", -1.0, -1.33),
    ("RightLowerLeg", "RightUpperLeg", -1.5, -1.22),
    ("RightLowerLeg", "RightFoot", -2.1, -2.32),
    ("RightFoot", "RightLowerLeg", -2.4, -2.22),
    ("Head", "UpperTorso", 2.0, 1.78),
]
for a in list(ARTICULACOES):
    if "Right" in a[0]:
        ARTICULACOES.append((a[0].replace("Right", "Left"), a[1].replace("Right", "Left"), a[2], a[3]))

# ---------------------------------------------------------------------------
# CONFIGURAÇÃO DOS MÚSCULOS
#
# Cada cabeça de músculo tem parâmetros próprios, nos eixos LOCAIS do músculo:
#   frente  = quanto a pele sobe para fora do corpo no máximo (studs)  -> profundidade
#   medial  = quanto o contorno abre em direção ao meio do corpo (studs)
#   lateral = quanto o contorno abre para o lado de fora (studs)
#   cima / baixo = quanto o contorno abre para cima / para baixo (studs)
#   (não existe "trás": nenhum osso empurra para dentro do corpo)
#   inclinacao = quanto as bordas giram (graus): faz a sombra do músculo aumentar com o crescimento
#   inicial = volume inicial (0 a 1): o formato já aparece pequeno no corpo de quem nunca treinou
#   borda / cheio = forma: borda alta = contorno bem marcado; cheio alto = meio mais estufado
#   suavidade = quanto o músculo influencia a pele vizinha além do contorno (0 = nada)
# Região (limite anatômico): centro (theta, y) e tamanho (meia-abertura theta, meia-altura y).
# Fora da região o peso do osso é zero, então o músculo não invade os vizinhos nem as costas.
# theta: 0 = frente (+Z), -90 = lado direito do personagem (-X), 180 = costas.
# Definidos para o lado direito; o esquerdo é espelhado.
MUSCULOS = []


def m(musculo, parte, th, y, dth, dy, normal, frente, medial=0.0, lateral=0.0, cima=0.0, baixo=0.0,
      inclinacao=22, inicial=0.2, borda=2.6, cheio=1.3, suavidade=0.0, centro=False):
    MUSCULOS.append(dict(musculo=musculo, parte=parte, th=th, y=y, dth=dth, dy=dy,
                         dir=np.array(normal, float) / np.linalg.norm(normal), dmax=frente,
                         medial=medial, lateral=lateral, cima=cima, baixo=baixo,
                         ang=math.radians(inclinacao), inicial=inicial, borda=borda, cheio=cheio,
                         suavidade=suavidade, centro=centro))


# PROTÓTIPO: só peitoral, bíceps e deltoide (como pedido). Os outros entram depois.
# Peitoral: muita profundidade para frente, lateral moderada, quase nada para o meio, zero para trás.
m("PeitoralClavicular", "UpperTorso", -27, 1.45, 30, 0.12, (-0.2, 0.15, 1), frente=0.14,
  medial=0.01, lateral=0.05, cima=0.03, baixo=0.0, inclinacao=18, borda=2.6, cheio=1.3, suavidade=0.2)
m("PeitoralEsternal", "UpperTorso", -27, 1.16, 32, 0.24, (-0.15, -0.05, 1), frente=0.27,
  medial=0.015, lateral=0.08, cima=0.0, baixo=0.05, inclinacao=26, borda=3.2, cheio=1.15, suavidade=0.2)
# Bíceps: cresce na frente do braço; o contorno não chega no tríceps (região só na frente).
m("BicepsLongo", "RightUpperArm", -25, 0.95, 28, 0.35, (-0.25, 0, 1), frente=0.22,
  medial=0.01, lateral=0.04, cima=0.03, baixo=0.03, inclinacao=24, borda=2.4, cheio=1.4)
m("BicepsCurto", "RightUpperArm", 25, 0.92, 28, 0.33, (0.2, 0, 1), frente=0.19,
  medial=0.04, lateral=0.01, cima=0.03, baixo=0.03, inclinacao=22, borda=2.4, cheio=1.4)
# Deltoide: três cabeças em volta do ombro, cada uma empurra para o seu lado.
m("DeltoideAnterior", "RightUpperArm", -15, 1.5, 45, 0.22, (-0.25, 0.1, 1), frente=0.14,
  medial=0.03, lateral=0.03, cima=0.02, baixo=0.04, inclinacao=18)
m("DeltoideLateral", "RightUpperArm", -90, 1.42, 45, 0.3, (-1, -0.05, 0), frente=0.20,
  medial=0.04, lateral=0.04, cima=0.03, baixo=0.05, inclinacao=20)
m("DeltoidePosterior", "RightUpperArm", -165, 1.5, 45, 0.22, (-0.25, 0.1, -1), frente=0.12,
  medial=0.03, lateral=0.03, cima=0.02, baixo=0.04, inclinacao=18)

LADOS = {"L": (1, 0), "N": (0, 1), "O": (-1, 0), "S": (0, -1)}  # direções no plano (u = volta, v = altura)


def ponto_superficie(f, th_graus, y):
    a, b, dz = interp_perfil(f["perfil"], y)
    th = math.radians(th_graus)
    return np.array([cx_em(f, y) + a * sgnpow(math.sin(th), 2 / f["p"]), y,
                     dz + b * sgnpow(math.cos(th), 2 / f["p"])])


def normalizar(v):
    return v / (np.linalg.norm(v) + 1e-12)


def todos_musculos():
    """Cabeças de músculo (lado direito, esquerdo e centro), cada uma com seus ossos."""
    saida = []
    contagem = {}
    for d in MUSCULOS:
        variantes = [("C", d)] if d["centro"] else [("D", d), ("E", espelhar(d))]
        for lado, dd in variantes:
            base = f"M_{dd['musculo']}_{lado}"
            contagem[base] = contagem.get(base, 0) + 1
            nome = base if contagem[base] == 1 else f"{base}{contagem[base]}"
            e = dict(dd)
            e["osso"] = nome
            f = FORMAS[e["parte"]]
            c = ponto_superficie(f, e["th"], e["y"])
            n = e["dir"]
            # tangentes: eu = sentido de theta crescente, ev = para cima (ambas no plano do músculo)
            du = ponto_superficie(f, e["th"] + 1, e["y"]) - ponto_superficie(f, e["th"] - 1, e["y"])
            eu = normalizar(du - np.dot(du, n) * n)
            ev = normalizar(np.array([0, 1.0, 0]) - n[1] * n)
            largura_u = np.linalg.norm(du) / 2 * e["dth"]  # meia-largura em studs
            largura_v = e["dy"]
            e["multi"] = True
            # +u aponta para o meio do corpo (medial) ou para fora (lateral)?
            u_medial = (-np.sign(c[0]) * eu[0]) > 0 if abs(c[0]) > 1e-6 else True
            abre = {
                "L": e["medial"] if u_medial else e["lateral"],
                "O": e["lateral"] if u_medial else e["medial"],
                "N": e["cima"],
                "S": e["baixo"],
            }
            ossos = [dict(nome=nome, tipo="centro", pos=c, T=n * e["dmax"], eixo=np.array([1.0, 0, 0]), ang=0.0)]
            for chave, (su, sv) in LADOS.items():
                t = normalizar(eu * su + ev * sv)
                ext = largura_u if su else largura_v
                eixo = normalizar(np.cross(n, t))
                # osso da borda fica no contorno: gira em volta dele, então a pele de dentro sobe
                # e nada é empurrado para dentro do corpo
                ossos.append(dict(nome=f"{nome}_{chave}", tipo=chave, pos=c + t * ext,
                                  T=n * e["dmax"] * 0.4 + t * abre[chave], eixo=eixo, ang=e["ang"]))
            e["ossos"] = ossos
            saida.append(e)
    return saida


def espelhar(d):
    e = dict(d)
    e["parte"] = d["parte"].replace("Right", "Left")
    e["th"] = -d["th"] if d["th"] not in (180, -180) else 180
    e["dir"] = d["dir"] * np.array([-1, 1, 1])
    return e


# ---------------------------------------------------------------------------
def interp_perfil(perfil, y):
    ys = [p[0] for p in perfil]
    # perfil de cima para baixo -> inverter para np.interp
    ys_r = ys[::-1]
    return tuple(np.interp(y, ys_r, [p[i] for p in perfil][::-1]) for i in (1, 2, 3))


def cx_em(f, y):
    if "cxs" not in f:
        return f["cx"]
    pts = f["cxs"][::-1]
    return float(np.interp(y, [p[0] for p in pts], [p[1] for p in pts]))


def sgnpow(v, e):
    return np.sign(v) * np.abs(v) ** e


def construir_parte(nome, n_th=40, n_y=36):
    f = FORMAS[nome]
    perfil = f["perfil"]
    y_topo, y_base = perfil[0][0], perfil[-1][0]
    p = f["p"]
    pos, ys, ths = [], [], []
    # anéis do topo à base; o primeiro e o último fecham em um ponto (tampas)
    for i in range(n_y + 1):
        s = i / n_y
        y = y_topo + (y_base - y_topo) * s
        a, b, dz = interp_perfil(perfil, y)
        # arredonda as tampas
        cap = 0.08
        fator = 1.0
        if s < cap:
            fator = math.sqrt(max(0.0, 1 - ((cap - s) / cap) ** 2))
        elif s > 1 - cap:
            fator = math.sqrt(max(0.0, 1 - ((s - (1 - cap)) / cap) ** 2))
        fator = max(fator, 0.02)
        for j in range(n_th):
            th = -math.pi + 2 * math.pi * j / n_th
            x = cx_em(f, y) + a * fator * sgnpow(math.sin(th), 2 / p)
            z = dz + b * fator * sgnpow(math.cos(th), 2 / p)
            pos.append((x, y, z))
            ys.append(y)
            ths.append(math.degrees(th))
    tris = []
    for i in range(n_y):
        for j in range(n_th):
            a0 = i * n_th + j
            a1 = i * n_th + (j + 1) % n_th
            b0 = (i + 1) * n_th + j
            b1 = (i + 1) * n_th + (j + 1) % n_th
            tris.append((a0, b0, b1))
            tris.append((a0, b1, a1))
    return np.array(pos), np.array(ys), np.array(ths), np.array(tris, dtype=np.uint32)


def forma_musculo(r, borda, cheio):
    r = np.clip(r, 0, 1)
    return (1 - r ** borda) ** cheio


def pesos_parte(nome, ys, ths, cabecas):
    """Retorna lista por vértice de [(osso, peso)] (até 4)."""
    nv = len(ys)
    influencias = [dict() for _ in range(nv)]
    base = np.ones(nv)
    for parte, vizinho, y0, y1 in ARTICULACOES:
        if parte != nome:
            continue
        t = np.clip((ys - y0) / (y1 - y0), 0, 1)
        w = 0.5 * t * t * (3 - 2 * t)
        for k in np.nonzero(w > 1e-4)[0]:
            influencias[k][vizinho] = influencias[k].get(vizinho, 0) + w[k]
            base[k] -= w[k]
    for cab in cabecas:
        if cab["parte"] != nome:
            continue
        u = ((ths - cab["th"] + 180) % 360 - 180) / cab["dth"]
        v = (ys - cab["y"]) / cab["dy"]
        r = np.sqrt(u * u + v * v)
        w = forma_musculo(r / (1 + cab["suavidade"]), cab["borda"], cab["cheio"]) * 0.98
        phi = np.arctan2(v, u)
        for k in np.nonzero(w > 1e-3)[0]:
            wk = min(w[k], base[k])
            if wk <= 0:
                continue
            base[k] -= wk
            if not cab["multi"]:
                influencias[k][cab["osso"]] = wk
                continue
            borda = min(r[k], 1.0) ** 1.2
            influencias[k][cab["osso"]] = wk * (1 - borda)
            cu, sv = math.cos(phi[k]), math.sin(phi[k])
            lobos = {"L": max(cu, 0) ** 2, "O": max(-cu, 0) ** 2, "N": max(sv, 0) ** 2, "S": max(-sv, 0) ** 2}
            for chave, l in lobos.items():
                if l > 1e-4:
                    influencias[k][f"{cab['osso']}_{chave}"] = wk * borda * l
    lista = []
    for k in range(nv):
        inf = influencias[k]
        inf[nome] = inf.get(nome, 0) + max(base[k], 0)
        top = sorted(inf.items(), key=lambda kv: -kv[1])[:4]
        soma = sum(w for _, w in top) or 1
        lista.append([(o, w / soma) for o, w in top])
    return lista


def rotacao(eixo, ang):
    eixo = normalizar(eixo)
    x, y, z = eixo
    c, s_, C = math.cos(ang), math.sin(ang), 1 - math.cos(ang)
    return np.array([[c + x * x * C, x * y * C - z * s_, x * z * C + y * s_],
                     [y * x * C + z * s_, c + y * y * C, y * z * C - x * s_],
                     [z * x * C - y * s_, z * y * C + x * s_, c + z * z * C]])


def transformacoes_base(cabecas):
    """Forma inicial: cada músculo no seu volume inicial."""
    tr = {}
    for cab in cabecas:
        g = cab["inicial"]
        for o in cab["ossos"]:
            tr[o["nome"]] = (o["pos"], rotacao(o["eixo"], o["ang"] * g), o["T"] * g)
    return tr


def esfolar(P, N, pesos, tr):
    """Skinning linear: aplica as transformações dos ossos nos vértices e normais."""
    Q = P.copy()
    M = N.copy()
    for k, inf in enumerate(pesos):
        dp = np.zeros(3)
        dn = np.zeros(3)
        mexeu = False
        for o, w in inf:
            if o in tr:
                origem, R, t = tr[o]
                dp += w * (origem + t + R @ (P[k] - origem) - P[k])
                dn += w * (R @ N[k] - N[k])
                mexeu = True
        if mexeu:
            Q[k] = P[k] + dp
            M[k] = normalizar(N[k] + dn)
    return Q, M


def normais(P, I):
    N = np.zeros_like(P)
    f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    for c in range(3):
        np.add.at(N, I[:, c], f)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


# O short é uma "capa" em volta do topo de cada coxa, guardada na malha do quadril
# (LowerTorso, que inteiro tem a cor do short). Ela usa os mesmos ossos da coxa, então
# acompanha o movimento da perna e o crescimento do quadríceps. Sem textura: só cor.
SHORT_FOLGA = 0.05
SHORT_FIM = -0.45


def orientar(P, I):
    c = P.mean(axis=0)
    f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    if np.mean(np.sum(f * (P[I[:, 0]] - c), axis=1)) < 0:
        I = I[:, [0, 2, 1]]
    return I


def construir_short(perna):
    f = FORMAS[perna]
    perfil = [(y, a + SHORT_FOLGA, b + SHORT_FOLGA, dz) for y, a, b, dz in f["perfil"]]
    perfil = [linha for linha in perfil if linha[0] > SHORT_FIM]
    a, b, dz = interp_perfil(f["perfil"], SHORT_FIM)
    perfil.append((SHORT_FIM, a + SHORT_FOLGA, b + SHORT_FOLGA, dz))
    temp = dict(f)
    temp["perfil"] = perfil
    FORMAS["_short"] = temp
    try:
        return construir_parte("_short", n_y=12)
    finally:
        del FORMAS["_short"]


# Os músculos agora são peças sólidas (tools/gerar_pecas.py) que crescem por inteiro.
# Com False, o corpo não tem ossos de músculo: a pele fica lisa e não é puxada.
OSSOS_DE_MUSCULO = False


def construir_corpo():
    cabecas = todos_musculos() if OSSOS_DE_MUSCULO else []
    partes = {}
    tr_base = transformacoes_base(cabecas)
    for nome in FORMAS:
        P, ys, ths, I = construir_parte(nome)
        I = orientar(P, I)
        pesos = pesos_parte(nome, ys, ths, cabecas)
        if nome == "LowerTorso":
            for perna in ("RightUpperLeg", "LeftUpperLeg"):
                Ps, ys_s, ths_s, Is = construir_short(perna)
                Is = orientar(Ps, Is)
                pesos_s = pesos_parte(perna, ys_s, ths_s, cabecas)
                I = np.concatenate([I, Is + len(P)])
                P = np.concatenate([P, Ps])
                ys = np.concatenate([ys, ys_s])
                ths = np.concatenate([ths, ths_s])
                pesos = pesos + pesos_s
        P, _ = esfolar(P, normais(P, I), pesos, tr_base)
        N = normais(P, I)
        partes[nome] = dict(P=P, I=I, N=N, ys=ys, ths=ths, pesos=pesos)
    return partes, cabecas


def transformacoes_jogo(cabecas, g):
    """Igual ao Roblox: a partir do corpo de repouso, ossos já na posição de G_BASE."""
    tr = {}
    for cab in cabecas:
        k = (1 - cab["inicial"]) * (g if not isinstance(g, dict) else g.get(cab["musculo"], 0))
        for o in cab["ossos"]:
            tr[o["nome"]] = (o["pos"] + o["T"] * cab["inicial"], rotacao(o["eixo"], o["ang"] * k), o["T"] * k)
    return tr


def textura_short(tam=256):
    """Metade de cima: short (opaco). Metade de baixo: transparente (mostra a pele)."""
    img = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, tam, tam // 2], fill=(28, 30, 36, 255))
    d.rectangle([0, tam // 2 - 10, tam, tam // 2], fill=(200, 40, 40, 255))  # faixa na barra
    d.rectangle([0, 0, tam, 8], fill=(200, 40, 40, 255))  # elástico
    return img


def uv_parte(nome, ys):
    """UV só importa para o short (quadril e coxas)."""
    if nome == "LowerTorso":
        v = np.full_like(ys, 0.2)
        v = 0.03 + 0.4 * (0.3 - ys) / 0.94
    elif "UpperLeg" in nome:
        t = (-0.05 - ys) / 1.28  # 0 no quadril, 1 no joelho
        v = np.where(t < 0.32, 0.05 + t / 0.32 * 0.44, 0.75)
    else:
        v = np.full_like(ys, 0.9)
    u = np.full_like(ys, 0.5)
    return np.stack([u, v], axis=1)


def escrever_glb(caminho, partes, cabecas):
    nomes_ossos = list(OSSOS.keys())
    globais = {n: np.array(OSSOS[n][1], float) for n in OSSOS}
    pais = {n: OSSOS[n][0] for n in OSSOS}
    for cab in cabecas:
        for o in cab["ossos"]:
            # osso fica onde o músculo está no corpo inicial, filho do osso da parte
            globais[o["nome"]] = o["pos"] + o["T"] * cab["inicial"]
            pais[o["nome"]] = cab["parte"]
            nomes_ossos.append(o["nome"])
    indice = {n: i for i, n in enumerate(nomes_ossos)}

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
    # nós dos ossos (posição local = global - global do pai)
    for n in nomes_ossos:
        pai = pais[n]
        local = globais[n] - (globais[pai] if pai else 0)
        nodes.append({"name": n, "translation": [float(v) for v in local], "children": []})
    for n in nomes_ossos:
        if pais[n]:
            nodes[indice[pais[n]]]["children"].append(indice[n])
    for nd in nodes:
        if not nd["children"]:
            del nd["children"]

    ibm = np.zeros((len(nomes_ossos), 16), dtype=np.float32)
    for i, n in enumerate(nomes_ossos):
        mtx = np.eye(4, dtype=np.float32)
        mtx[:3, 3] = -globais[n]
        ibm[i] = mtx.T.reshape(-1)  # glTF é column-major
    ibm_acc = acc(ibm, 5126, "MAT4", alvo=None)
    skin = {"joints": list(range(len(nomes_ossos))), "inverseBindMatrices": ibm_acc, "skeleton": 0, "name": "Corpo"}

    meshes = []
    malha_nodes = []
    for nome, d in partes.items():
        P = d["P"].astype(np.float32)
        J = np.zeros((len(P), 4), dtype=np.uint16)
        W = np.zeros((len(P), 4), dtype=np.float32)
        for k, inf in enumerate(d["pesos"]):
            for c, (o, w) in enumerate(inf):
                J[k, c] = indice[o]
                W[k, c] = w
        attrs = {
            "POSITION": acc(P, 5126, "VEC3", minmax=True),
            "NORMAL": acc(d["N"].astype(np.float32), 5126, "VEC3"),
            "JOINTS_0": acc(J, 5123, "VEC4"),
            "WEIGHTS_0": acc(W, 5126, "VEC4"),
        }
        idx = acc(d["I"].astype(np.uint32).reshape(-1), 5125, "SCALAR", alvo=34963)
        mat = 0
        meshes.append({"name": nome + "_Geo", "primitives": [{"attributes": attrs, "indices": idx, "material": mat}]})
        nodes.append({"name": nome + "_Geo", "mesh": len(meshes) - 1, "skin": 0})
        malha_nodes.append(len(nodes) - 1)


    gltf = {
        "asset": {"version": "2.0", "generator": "gerar_corpo.py"},
        "scene": 0,
        "scenes": [{"name": "CorpoAcademia", "nodes": [0] + malha_nodes}],
        "nodes": nodes,
        "meshes": meshes,
        "skins": [skin],
        "materials": [
            {"name": "Pele", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 0.7}},
        ],
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(binario)}],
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
    return globais


def escrever_luau(caminho, cabecas):
    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/gerar_corpo.py — não edite à mão.",
        "-- Cada osso de músculo: quanto ele anda (studs) e gira (radianos) no crescimento máximo.",
        "-- Vetores já no sistema do Roblox (frente = -Z, direita do personagem = +X).",
        "",
        "export type Osso = { osso: string, musculo: string, desloca: Vector3, eixo: Vector3, angulo: number }",
        "",
        "local OSSOS: { Osso } = {",
    ]
    conv = np.array([-1, 1, -1])  # arquivo (+Z frente) -> Roblox (-Z frente)
    for cab in cabecas:
        for o in cab["ossos"]:
            t = o["T"] * (1 - cab["inicial"]) * conv
            e = o["eixo"] * conv
            linhas.append(
                f'\t{{ osso = "{o["nome"]}", musculo = "{cab["musculo"]}", '
                f"desloca = Vector3.new({t[0]:.4f}, {t[1]:.4f}, {t[2]:.4f}), "
                f"eixo = Vector3.new({e[0]:.4f}, {e[1]:.4f}, {e[2]:.4f}), angulo = {o['ang'] * (1 - cab['inicial']):.4f} }},"
            )
    linhas += ["}", "", "return OSSOS", ""]
    with open(caminho, "w") as fp:
        fp.write("\n".join(linhas))


def main():
    glb = sys.argv[1]
    partes, cabecas = construir_corpo()
    escrever_glb(glb, partes, cabecas)
    if len(sys.argv) > 2:
        escrever_luau(sys.argv[2], cabecas)
    tris = sum(len(d["I"]) for d in partes.values())
    nossos = sum(len(c["ossos"]) for c in cabecas)
    print(f"{len(partes)} partes, {tris} triângulos, {nossos} ossos de músculo")


if __name__ == "__main__":
    main()
