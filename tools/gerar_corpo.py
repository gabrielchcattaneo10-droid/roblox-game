"""Gera o corpo do personagem (corpo.glb): um corpo R15 liso, com pele única
e um osso em cada cabeça de músculo. Mover um osso de músculo para fora
empurra a pele daquela região de forma suave, sem emendas.

Também gera src/shared/MusculosOssos.luau com a direção e o deslocamento
máximo de cada osso de músculo.

Convenção do arquivo (exigida pelo Roblox): personagem olha para +Z, cima = +Y.
A direita do personagem fica em -X. Unidades em studs.

Uso: python3 tools/gerar_corpo.py <arquivo.glb> <arquivo_luau> [pasta_previa]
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
# Músculos: (id, parte, theta centro em graus, y centro, meia-abertura theta, meia-altura y,
#            direção (x,y,z), deslocamento máximo em studs)
# theta: 0 = frente (+Z), -90 = lado direito do personagem (-X), 180 = costas.
# Definidos para o lado direito; o esquerdo é espelhado. lado "C" = centro (sem espelho).
MUSCULOS = []


def m(musculo, parte, th, y, dth, dy, direcao, dmax, centro=False):
    MUSCULOS.append(dict(musculo=musculo, parte=parte, th=th, y=y, dth=dth, dy=dy,
                         dir=np.array(direcao, float) / np.linalg.norm(direcao), dmax=dmax, centro=centro))


# Tronco
m("PeitoralClavicular", "UpperTorso", -27, 1.45, 30, 0.12, (-0.2, 0.15, 1), 0.16)
m("PeitoralEsternal", "UpperTorso", -27, 1.16, 32, 0.24, (-0.15, -0.05, 1), 0.30)
for yy in (0.86, 0.63, 0.41):
    m("Abdomen", "UpperTorso", -10, yy, 9, 0.1, (0, 0, 1), 0.06)
m("Abdomen", "LowerTorso", -10, 0.12, 9, 0.16, (0, 0, 1), 0.05)
m("Obliquos", "UpperTorso", -78, 0.55, 22, 0.3, (-1, 0, 0.25), 0.08)
m("Dorsal", "UpperTorso", -135, 1.0, 32, 0.38, (-0.8, 0, -0.6), 0.30)
m("Trapezio", "UpperTorso", 180, 1.45, 38, 0.25, (0, 0.2, -1), 0.18, centro=True)
m("TrapezioSuperior", "UpperTorso", -90, 1.76, 40, 0.12, (-0.3, 1, -0.1), 0.12)
m("Gluteo", "LowerTorso", -148, -0.15, 34, 0.3, (-0.2, -0.1, -1), 0.25)
# Braço
m("DeltoideAnterior", "RightUpperArm", -15, 1.5, 45, 0.22, (-0.25, 0.1, 1), 0.14)
m("DeltoideLateral", "RightUpperArm", -90, 1.42, 45, 0.3, (-1, -0.05, 0), 0.18)
m("DeltoidePosterior", "RightUpperArm", -165, 1.5, 45, 0.22, (-0.25, 0.1, -1), 0.12)
m("BicepsLongo", "RightUpperArm", -25, 0.95, 28, 0.35, (-0.25, 0, 1), 0.22)
m("BicepsCurto", "RightUpperArm", 25, 0.92, 28, 0.33, (0.2, 0, 1), 0.19)
m("TricepsLateral", "RightUpperArm", -130, 1.15, 30, 0.25, (-0.6, 0, -0.8), 0.13)
m("TricepsLongo", "RightUpperArm", 160, 1.0, 35, 0.35, (0.3, 0, -1), 0.22)
m("TricepsMedial", "RightUpperArm", 180, 0.62, 30, 0.14, (0, 0, -1), 0.07)
# Antebraço
m("Braquiorradial", "RightLowerArm", -45, 0.25, 35, 0.3, (-0.7, 0, 0.7), 0.11)
m("FlexoresAntebraco", "RightLowerArm", 30, 0.15, 40, 0.35, (0.3, 0, 1), 0.09)
m("ExtensoresAntebraco", "RightLowerArm", -160, 0.15, 45, 0.35, (-0.3, 0, -1), 0.08)
# Coxa
m("RetoFemoral", "RightUpperLeg", 0, -0.65, 22, 0.42, (0, 0, 1), 0.22)
m("VastoLateral", "RightUpperLeg", -55, -0.7, 30, 0.4, (-0.5, 0, 0.85), 0.2)
m("VastoMedial", "RightUpperLeg", 45, -1.0, 28, 0.2, (0.6, 0, 0.8), 0.18)
m("Adutores", "RightUpperLeg", 100, -0.45, 30, 0.3, (1, 0, 0), 0.08)
m("BicepsFemoral", "RightUpperLeg", -150, -0.7, 28, 0.38, (-0.4, 0, -1), 0.14)
m("Semitendinoso", "RightUpperLeg", 160, -0.75, 28, 0.36, (0.3, 0, -1), 0.12)
# Panturrilha
m("GastrocnemioLateral", "RightLowerLeg", -150, -1.6, 30, 0.25, (-0.3, 0, -1), 0.13)
m("GastrocnemioMedial", "RightLowerLeg", 155, -1.65, 30, 0.28, (0.3, 0, -1), 0.15)
m("Soleo", "RightLowerLeg", 180, -1.95, 60, 0.18, (0, 0, -1), 0.07)
m("TibialAnterior", "RightLowerLeg", -20, -1.6, 22, 0.3, (-0.3, 0, 1), 0.06)

# Nível usado para "assar" as normais (luz e sombra) dos músculos.
# Ossos que só se movem não mudam a iluminação no Roblox, então gravamos as
# normais de um corpo levemente treinado para a definição aparecer.
G_NORMAIS = 0.35

# Corpo inicial já levemente esculpido (fração do músculo gravada na forma de repouso).
# Os ossos andam o resto: final = G_BASE + (1 - G_BASE) * treino.
G_BASE = 0.2


def todos_musculos():
    """Lista final com lado direito, esquerdo e nome único de osso."""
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


def bump(r):
    r = np.clip(r, 0, 1)
    return (1 - r * r) ** 2


def pesos_parte(nome, ys, ths, musculos):
    """Retorna lista por vértice de [(osso, peso)] (até 4)."""
    nv = len(ys)
    influencias = [dict() for _ in range(nv)]
    # articulações
    base = np.ones(nv)
    vizinhos = []
    for parte, vizinho, y0, y1 in ARTICULACOES:
        if parte != nome:
            continue
        t = np.clip((ys - y0) / (y1 - y0), 0, 1)
        w = 0.5 * t * t * (3 - 2 * t)  # smoothstep, até 0.5 no limite
        vizinhos.append((vizinho, w))
    for vizinho, w in vizinhos:
        for k in np.nonzero(w > 1e-4)[0]:
            influencias[k][vizinho] = influencias[k].get(vizinho, 0) + w[k]
            base[k] -= w[k]
    # músculos (o peso sai do osso da própria parte)
    for mu in musculos:
        if mu["parte"] != nome:
            continue
        dth = (ths - mu["th"] + 180) % 360 - 180
        r = np.sqrt((dth / mu["dth"]) ** 2 + ((ys - mu["y"]) / mu["dy"]) ** 2)
        w = bump(r) * 0.98
        for k in np.nonzero(w > 1e-3)[0]:
            ww = min(w[k], base[k])
            influencias[k][mu["osso"]] = ww
            base[k] -= ww
    lista = []
    for k in range(nv):
        inf = influencias[k]
        inf[nome] = inf.get(nome, 0) + max(base[k], 0)
        top = sorted(inf.items(), key=lambda kv: -kv[1])[:4]
        soma = sum(w for _, w in top) or 1
        lista.append([(o, w / soma) for o, w in top])
    return lista


def deformar(P, pesos, desloc):
    """desloc: osso -> vetor (aplica crescimento)."""
    Q = P.copy()
    for k, inf in enumerate(pesos):
        for o, w in inf:
            if o in desloc:
                Q[k] += w * desloc[o]
    return Q


def normais(P, I):
    N = np.zeros_like(P)
    f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    for c in range(3):
        np.add.at(N, I[:, c], f)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


def deslocamentos(musculos, g):
    return {mu["osso"]: mu["dir"] * mu["dmax"] * g for mu in musculos}


def construir_corpo():
    musculos = todos_musculos()
    partes = {}
    for nome in FORMAS:
        P, ys, ths, I = construir_parte(nome)
        pesos = pesos_parte(nome, ys, ths, musculos)
        # orientação das faces para fora
        c = P.mean(axis=0)
        f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
        if np.mean(np.sum(f * (P[I[:, 0]] - c), axis=1)) < 0:
            I = I[:, [0, 2, 1]]
        P = deformar(P, pesos, deslocamentos(musculos, G_BASE))
        Pg = deformar(P, pesos, deslocamentos(musculos, G_NORMAIS - G_BASE))
        N = normais(Pg, I)
        partes[nome] = dict(P=P, I=I, N=N, ys=ys, ths=ths, pesos=pesos)
    return partes, musculos


# ---------------------------------------------------------------------------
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


def escrever_glb(caminho, partes):
    nomes_ossos = list(OSSOS.keys())
    musculos = todos_musculos()
    globais = {n: np.array(OSSOS[n][1], float) for n in OSSOS}
    pais = {n: OSSOS[n][0] for n in OSSOS}
    for mu in musculos:
        # osso do músculo fica no centro da barriga do músculo, filho do osso da parte
        f = FORMAS[mu["parte"]]
        a, b, dz = interp_perfil(f["perfil"], mu["y"])
        th = math.radians(mu["th"])
        x = cx_em(f, mu["y"]) + a * sgnpow(math.sin(th), 2 / f["p"])
        z = dz + b * sgnpow(math.cos(th), 2 / f["p"])
        globais[mu["osso"]] = np.array([x, mu["y"], z])
        pais[mu["osso"]] = mu["parte"]
        nomes_ossos.append(mu["osso"])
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
        UV = uv_parte(nome, d["ys"]).astype(np.float32)
        attrs = {
            "POSITION": acc(P, 5126, "VEC3", minmax=True),
            "NORMAL": acc(d["N"].astype(np.float32), 5126, "VEC3"),
            "TEXCOORD_0": acc(UV, 5126, "VEC2"),
            "JOINTS_0": acc(J, 5123, "VEC4"),
            "WEIGHTS_0": acc(W, 5126, "VEC4"),
        }
        idx = acc(d["I"].astype(np.uint32).reshape(-1), 5125, "SCALAR", alvo=34963)
        mat = 1 if (nome == "LowerTorso" or "UpperLeg" in nome) else 0
        meshes.append({"name": nome + "_Geo", "primitives": [{"attributes": attrs, "indices": idx, "material": mat}]})
        nodes.append({"name": nome + "_Geo", "mesh": len(meshes) - 1, "skin": 0})
        malha_nodes.append(len(nodes) - 1)

    buf = io.BytesIO()
    textura_short().save(buf, "PNG")
    img_view = view(buf.getvalue())

    gltf = {
        "asset": {"version": "2.0", "generator": "gerar_corpo.py"},
        "scene": 0,
        "scenes": [{"name": "CorpoAcademia", "nodes": [0] + malha_nodes}],
        "nodes": nodes,
        "meshes": meshes,
        "skins": [skin],
        "materials": [
            {"name": "Pele", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 0.7}},
            {"name": "PeleShort", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.7}, "alphaMode": "BLEND"},
        ],
        "textures": [{"source": 0, "sampler": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9729, "wrapS": 33071, "wrapT": 33071}],
        "images": [{"bufferView": img_view, "mimeType": "image/png", "name": "short_academia"}],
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


def escrever_luau(caminho, musculos):
    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/gerar_corpo.py — não edite à mão.",
        "-- Cada osso de músculo do corpo: para onde ele empurra a pele (já no sistema do Roblox,",
        "-- onde a frente é -Z) e quanto ele anda no máximo, em studs.",
        "",
        "export type Osso = { osso: string, musculo: string, direcao: Vector3, maximo: number }",
        "",
        "local OSSOS: { Osso } = {",
    ]
    for mu in musculos:
        d = mu["dir"] * np.array([-1, 1, -1])  # arquivo (+Z frente) -> Roblox (-Z frente)
        linhas.append(
            f'\t{{ osso = "{mu["osso"]}", musculo = "{mu["musculo"]}", '
            f"direcao = Vector3.new({d[0]:.4f}, {d[1]:.4f}, {d[2]:.4f}), maximo = {mu['dmax'] * (1 - G_BASE):.3f} }},"
        )
    linhas += ["}", "", "return OSSOS", ""]
    with open(caminho, "w") as fp:
        fp.write("\n".join(linhas))


def main():
    glb, luau = sys.argv[1], sys.argv[2]
    partes, musculos = construir_corpo()
    escrever_glb(glb, partes)
    escrever_luau(luau, musculos)
    tris = sum(len(d["I"]) for d in partes.values())
    print(f"{len(partes)} partes, {tris} triângulos, {len(musculos)} ossos de músculo")


if __name__ == "__main__":
    main()
