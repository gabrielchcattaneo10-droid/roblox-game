"""Gera as peças SÓLIDAS de músculo (assets/musculos.glb) e o módulo Luau com onde cada uma fica.

Ideia (pedido do Gabriel): cada músculo é uma peça sólida com o formato real dele,
que nasce bem pequena DENTRO do corpo e cresce por igual (escala uniforme) com os pontos.
Quando fica grande, ela sai para fora do corpo e aparece. Mesma cor da pele.

Cada peça é modelada já no lugar certo do corpo (mesmas coordenadas de tools/gerar_corpo.py,
frente = +Z, direita do personagem = -X). O arquivo também tem 3 peças de referência
(Ref_O, Ref_X, Ref_Y) para o jogo descobrir como o Roblox girou/escalou o arquivo na importação.

Uso:  python3 -I tools/gerar_pecas.py assets/musculos.glb src/server/MusculosPecas.luau
"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import gerar_corpo as G  # noqa: E402

# ---------------------------------------------------------------------------
# Cada peça (lado direito; o esquerdo é espelhado):
#   musculos: quais músculos fazem ela crescer (média dos que estiverem na lista)
#   parte, th, y, normal: onde fica no corpo (th: 0 = frente, -90 = lado direito, 180 = costas)
#   contorno: formato visto de frente, em (lateral, cima) de -1 a 1 (lateral = para fora do corpo)
#   pico: onde é mais grosso. meia_u / meia_v: meia largura e meia altura no tamanho máximo (studs)
#   prof: quanto o centro fica para dentro da pele. topo: altura acima do centro. fundo: abaixo.
#   No tamanho máximo a peça sai (topo - prof) studs para fora da pele.
#   O topo é uma cúpula arredondada (sem ponta): altura = topo * (1 - r^BORDA)^CURVA.
BORDA, CURVA = 2.0, 0.85  # CURVA maior = borda mais suave, a peça se mistura com a pele

# Todas as peças crescem pouco para a frente e mais para os lados: cobrem a região do músculo.
OVAL = [(-0.95, 0.35), (-0.6, 0.85), (0.0, 1.0), (0.6, 0.85), (0.95, 0.35), (0.95, -0.35),
        (0.6, -0.85), (0.0, -1.0), (-0.6, -0.85), (-0.95, -0.35)]
GOMO = [(-0.95, 0.6), (-0.5, 1.0), (0.5, 1.0), (0.95, 0.6), (1.0, -0.4), (0.6, -0.95), (-0.6, -0.95), (-1.0, -0.4)]
PECAS_DEF = [
    # Peitoral inteiro (uma peça): borda de cima reta na clavícula, canto de cima indo para o ombro,
    # borda de baixo bem redonda. Largo e baixo: cobre o peito todo.
    dict(peca="Peitoral", musculos=["PeitoralEsternal", "PeitoralClavicular"],
         parte="UpperTorso", th=-28, y=1.22, normal=(-0.12, 0.0, 1),
         contorno=[(-1.0, 0.85), (-0.3, 0.95), (0.45, 0.95), (0.9, 0.8), (1.08, 0.45), (1.0, -0.05),
                   (0.7, -0.55), (0.25, -0.88), (-0.3, -0.98), (-0.8, -0.85), (-1.05, -0.4), (-1.05, 0.3)],
         pico=(0.1, -0.2), meia_u=0.58, meia_v=0.46, prof=0.16, topo=0.36, fundo=0.18),
    # Ombro: 3 peças ovais que juntas formam a bola do ombro.
    dict(peca="DeltoideAnterior", musculos=["DeltoideAnterior"],
         parte="RightUpperArm", th=-28, y=1.4, normal=(-0.35, 0.1, 1),
         contorno=OVAL, pico=(0.0, 0.15), meia_u=0.38, meia_v=0.4, prof=0.14, topo=0.3, fundo=0.16),
    dict(peca="DeltoideLateral", musculos=["DeltoideLateral"],
         parte="RightUpperArm", th=-90, y=1.4, normal=(-1, 0.15, 0),
         contorno=OVAL, pico=(0.0, 0.15), meia_u=0.46, meia_v=0.46, prof=0.15, topo=0.34, fundo=0.18),
    dict(peca="DeltoidePosterior", musculos=["DeltoidePosterior"],
         parte="RightUpperArm", th=-152, y=1.4, normal=(-0.35, 0.1, -1),
         contorno=OVAL, pico=(0.0, 0.15), meia_u=0.38, meia_v=0.4, prof=0.14, topo=0.28, fundo=0.16),
    # Bíceps: as duas cabeças bem juntas, quase uma peça só.
    dict(peca="BicepsLongo", musculos=["BicepsLongo"],
         parte="RightUpperArm", th=-12, y=0.92, normal=(-0.15, 0, 1),
         contorno=OVAL, pico=(0.0, 0.1), meia_u=0.24, meia_v=0.46, prof=0.12, topo=0.36, fundo=0.14),
    dict(peca="BicepsCurto", musculos=["BicepsCurto"],
         parte="RightUpperArm", th=10, y=0.9, normal=(0.08, 0, 1),
         contorno=OVAL, pico=(0.0, 0.05), meia_u=0.22, meia_v=0.44, prof=0.12, topo=0.33, fundo=0.13),
    # Tríceps: atrás do braço, em ferradura comprida.
    dict(peca="Triceps", musculos=["TricepsLongo", "TricepsLateral", "TricepsMedial"],
         parte="RightUpperArm", th=-170, y=0.98, normal=(-0.15, 0, -1),
         contorno=[(-0.9, 0.6), (-0.4, 1.0), (0.4, 1.0), (0.9, 0.6), (1.0, 0.0), (0.75, -0.65),
                   (0.25, -1.0), (-0.25, -1.0), (-0.75, -0.65), (-1.0, 0.0)],
         pico=(0.0, 0.2), meia_u=0.3, meia_v=0.5, prof=0.12, topo=0.32, fundo=0.13),
    # Antebraço: frente/lado (braquiorradial + flexores) e trás (extensores). Mais grosso perto do cotovelo.
    dict(peca="AntebracoFrente", musculos=["Braquiorradial", "FlexoresAntebraco"],
         parte="RightLowerArm", th=-35, y=0.16, normal=(-0.5, 0, 1),
         contorno=[(-0.9, 0.7), (0.0, 1.0), (0.9, 0.7), (0.85, 0.0), (0.45, -0.8), (0.0, -1.0),
                   (-0.45, -0.8), (-0.85, 0.0)],
         pico=(0.0, 0.35), meia_u=0.27, meia_v=0.4, prof=0.11, topo=0.27, fundo=0.12),
    dict(peca="AntebracoTras", musculos=["ExtensoresAntebraco"],
         parte="RightLowerArm", th=-150, y=0.16, normal=(-0.4, 0, -1),
         contorno=[(-0.9, 0.7), (0.0, 1.0), (0.9, 0.7), (0.85, 0.0), (0.45, -0.8), (0.0, -1.0),
                   (-0.45, -0.8), (-0.85, 0.0)],
         pico=(0.0, 0.35), meia_u=0.25, meia_v=0.38, prof=0.11, topo=0.23, fundo=0.11),
    # Trapézio de cima: do pescoço até o ombro.
    dict(peca="TrapezioSuperior", musculos=["TrapezioSuperior"],
         parte="UpperTorso", th=-160, y=1.62, normal=(-0.25, 0.75, -0.6),
         contorno=OVAL, pico=(-0.2, 0.0), meia_u=0.34, meia_v=0.22, prof=0.12, topo=0.26, fundo=0.12),
    # Trapézio do meio das costas: uma peça só no centro, em losango.
    dict(peca="Trapezio", musculos=["Trapezio"], centro=True,
         parte="UpperTorso", th=180, y=1.3, normal=(0, 0.1, -1),
         contorno=[(-1.0, 0.6), (-0.5, 0.95), (0.5, 0.95), (1.0, 0.6), (0.85, 0.0), (0.5, -0.65),
                   (0.0, -0.95), (-0.5, -0.65), (-0.85, 0.0)],
         pico=(0.0, 0.3), meia_u=0.6, meia_v=0.55, prof=0.13, topo=0.26, fundo=0.13),
    # Dorsal (asa das costas): larga embaixo da axila, afinando até a cintura.
    dict(peca="Dorsal", musculos=["Dorsal"],
         parte="UpperTorso", th=-138, y=0.98, normal=(-0.55, 0, -0.85),
         contorno=[(-0.8, 0.8), (0.2, 1.0), (0.95, 0.75), (1.0, 0.2), (0.6, -0.5), (0.0, -1.0),
                   (-0.5, -0.8), (-0.9, -0.2)],
         pico=(0.3, 0.3), meia_u=0.5, meia_v=0.6, prof=0.14, topo=0.32, fundo=0.15),
    # Abdômen: 8 gomos (4 de cada lado), como no molde. Ficam colados na linha do meio.
    dict(peca="AbdomenCima", musculos=["Abdomen"], parte="UpperTorso", th=-10, y=0.98, normal=(-0.04, 0, 1),
         contorno=GOMO, pico=(0.0, 0.0), meia_u=0.17, meia_v=0.12, prof=0.09, topo=0.2, fundo=0.07),
    dict(peca="AbdomenMeio", musculos=["Abdomen"], parte="UpperTorso", th=-10, y=0.76, normal=(-0.04, 0, 1),
         contorno=GOMO, pico=(0.0, 0.0), meia_u=0.17, meia_v=0.12, prof=0.09, topo=0.2, fundo=0.07),
    dict(peca="AbdomenMeio2", musculos=["Abdomen"], parte="UpperTorso", th=-10, y=0.54, normal=(-0.04, 0, 1),
         contorno=GOMO, pico=(0.0, 0.0), meia_u=0.17, meia_v=0.12, prof=0.09, topo=0.2, fundo=0.07),
    dict(peca="AbdomenBaixo", musculos=["Abdomen"], parte="UpperTorso", th=-10, y=0.32, normal=(-0.04, 0, 1),
         contorno=GOMO, pico=(0.0, 0.0), meia_u=0.17, meia_v=0.12, prof=0.09, topo=0.2, fundo=0.07),
    # Oblíquos: lados da cintura.
    dict(peca="Obliquos", musculos=["Obliquos"],
         parte="UpperTorso", th=-70, y=0.6, normal=(-0.9, 0, 0.4),
         contorno=OVAL, pico=(0.0, 0.0), meia_u=0.3, meia_v=0.38, prof=0.1, topo=0.2, fundo=0.1),
]


def ler_molde(caminho):
    """Malha do corpo do molde (malha 0): vértices no sistema do corpo (frente +Z, cima +Y) e triângulos."""
    if not os.path.exists(caminho):
        return None
    d = open(caminho, "rb").read()
    tam = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + tam])
    b = d[20 + tam + 8:]
    prim = j["meshes"][0]["primitives"][0]

    def acc(i, tipo, n):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        x = np.frombuffer(b, tipo, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        return x.reshape(-1, n) if n > 1 else x

    P = acc(prim["attributes"]["POSITION"], np.float32, 3).astype(float)
    tipo_i = {5125: np.uint32, 5123: np.uint16}[j["accessors"][prim["indices"]]["componentType"]]
    I = acc(prim["indices"], tipo_i, 1).reshape(-1, 3).astype(np.int64)
    # molde: cima = +Z, frente = -Y, pés em z = 0  ->  nosso: cima = +Y, frente = +Z, pés em y = -2.58
    V = np.stack([P[:, 0], P[:, 2] - 2.58, -P[:, 1]], 1)
    return V, I


# Com True, o topo de cada peça copia a pele do molde (raio contra os triângulos). Ficou com sulcos nas bordas
# das peças, então fica desligado: o molde serve para comparar (tools/comparar_molde.py).
USAR_MOLDE = False
MOLDE = ler_molde(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "molde_100.glb"))


def distancia_molde(P, N, tmin=-0.3, tmax=0.45):
    """Para cada ponto, quanto andar na direção N até a pele do molde (raio contra os triângulos).
    Pega o cruzamento mais perto do ponto (menor |t|). NaN se não cruzar."""
    V, I = MOLDE
    caixa_min, caixa_max = P.min(0) - 0.6, P.max(0) + 0.6
    T = V[I]
    centro = T.mean(1)
    perto = np.all((centro > caixa_min) & (centro < caixa_max), axis=1)
    T = T[perto]
    v0, e1, e2 = T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    saida = np.full(len(P), np.nan)
    for k in range(0, len(P), 64):
        o, dvec = P[k:k + 64, None, :], N[k:k + 64, None, :]
        pv = np.cross(dvec, e2[None])
        det = (e1[None] * pv).sum(-1)
        ok = np.abs(det) > 1e-9
        inv = np.where(ok, 1.0 / np.where(ok, det, 1), 0)
        tv = o - v0[None]
        u = (tv * pv).sum(-1) * inv
        qv = np.cross(tv, e1[None])
        v = (dvec * qv).sum(-1) * inv
        t = (e2[None] * qv).sum(-1) * inv
        acerto = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > tmin) & (t < tmax)
        ta = np.where(acerto, np.abs(t), np.inf)
        m = ta.argmin(1)
        idx = np.arange(len(m))
        saida[k:k + 64] = np.where(np.isfinite(ta[idx, m]), t[idx, m], np.nan)
    return saida


def lados():
    """Lado direito (D) e esquerdo espelhado (E) de cada peça."""
    for d in PECAS_DEF:
        n = np.array(d["normal"], float)
        if d.get("centro"):
            yield "C", dict(d, dir=n / np.linalg.norm(n))
            continue
        yield "D", dict(d, dir=n / np.linalg.norm(n))
        e = dict(d, parte=d["parte"].replace("Right", "Left"), th=-d["th"])
        n2 = n * np.array([-1, 1, 1])
        yield "E", dict(e, dir=n2 / np.linalg.norm(n2))


N_VOLTA = 56   # pontos em volta do contorno
N_ANEIS = 14   # anéis do pico até a borda


def catmull_rom_fechado(pontos, n):
    p = np.array(pontos, float)
    k = len(p)
    saida = []
    for i in range(n):
        t = i / n * k
        j = int(t)
        f = t - j
        p0, p1, p2, p3 = p[(j - 1) % k], p[j % k], p[(j + 1) % k], p[(j + 2) % k]
        saida.append(0.5 * ((2 * p1) + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f
                            + (-p0 + 3 * p1 - 3 * p2 + p3) * f ** 3))
    return np.array(saida)


def pecas():
    """Uma peça por cabeça de músculo (lado direito e esquerdo)."""
    saida = []
    for lado_corpo, cab in lados():
        forma = cab
        f = G.FORMAS[cab["parte"]]
        c = G.ponto_superficie(f, cab["th"], cab["y"])
        n = cab["dir"]
        du = G.ponto_superficie(f, cab["th"] + 1, cab["y"]) - G.ponto_superficie(f, cab["th"] - 1, cab["y"])
        eu = G.normalizar(du - np.dot(du, n) * n)
        ev = G.normalizar(np.array([0, 1.0, 0]) - n[1] * n)
        meia_u, meia_v = forma["meia_u"], forma["meia_v"]
        # "lateral" do contorno = para fora do meio do corpo
        u_medial = (-np.sign(c[0]) * eu[0]) > 0 if abs(c[0]) > 1e-6 else False
        sinal_lat = -1.0 if u_medial else 1.0

        contorno = catmull_rom_fechado(forma["contorno"], N_VOLTA)
        pico = np.array(forma["pico"], float)
        def profundidade_pele(lat, cima):
            """Quanto a pele 'cai' (ao longo de n) em relação ao plano no centro do músculo."""
            u = lat * sinal_lat * meia_u
            th = cab["th"] + u / (np.linalg.norm(du) / 2)
            s = G.ponto_superficie(f, th, cab["y"] + cima * meia_v)
            return float(np.dot(s - c, n))

        # grade: anel i (0 = pico, N_ANEIS = borda) x ponto j do contorno
        grade_lc = np.zeros((N_ANEIS + 1, N_VOLTA, 2))
        for i in range(N_ANEIS + 1):
            r = i / N_ANEIS
            grade_lc[i] = pico + r * (contorno - pico)
        pele = np.zeros((N_ANEIS + 1, N_VOLTA, 3))   # ponto na pele do corpo inicial
        nloc = np.zeros((N_ANEIS + 1, N_VOLTA, 3))   # normal da pele ali
        for i in range(N_ANEIS + 1):
            for j in range(N_VOLTA):
                lat, cima = grade_lc[i, j]
                u = lat * sinal_lat * meia_u
                th = cab["th"] + u / (np.linalg.norm(du) / 2)
                y = cab["y"] + cima * meia_v
                pele[i, j] = c + eu * u + ev * (cima * meia_v) + n * profundidade_pele(lat, cima)
                a1 = G.ponto_superficie(f, th + 1, y) - G.ponto_superficie(f, th - 1, y)
                a2 = G.ponto_superficie(f, th, y + 0.01) - G.ponto_superficie(f, th, y - 0.01)
                nl = G.normalizar(np.cross(a2, a1))
                if np.dot(nl, n) < 0:
                    nl = -nl
                nloc[i, j] = G.normalizar(nl + n)  # entre a normal da pele e a do músculo
        rs = np.linspace(0, 1, N_ANEIS + 1)[:, None]
        if USAR_MOLDE and MOLDE is not None:
            # altura = distância da pele magra até a pele do molde (o 100%)
            alt = distancia_molde(pele.reshape(-1, 3), nloc.reshape(-1, 3)).reshape(N_ANEIS + 1, N_VOLTA)
            alt = np.where(np.isnan(alt), 0.0, np.clip(alt, -0.1, forma.get("maximo", 0.6)))
            for _ in range(4):  # suaviza o ruído dos pontos do molde
                alt = 0.5 * alt + 0.25 * (np.roll(alt, 1, 1) + np.roll(alt, -1, 1))
                alt[1:-1] = 0.5 * alt[1:-1] + 0.25 * (alt[:-2] + alt[2:])
                alt[0] = alt[0].mean()
            alt *= forma.get("ganho", 1.0)
        else:
            alt = forma["topo"] * np.clip(1 - rs ** BORDA, 0, None) ** CURVA - forma["prof"]
        borda = np.clip((rs - 0.55) / 0.45, 0, 1)
        borda = borda * borda * (3 - 2 * borda)
        # topo: segue o molde no meio e afunda na borda (a borda fica escondida dentro do corpo)
        topo = pele + nloc * (alt * (1 - borda))[..., None] - n * (forma["prof"] * borda)[..., None]
        fundo_w = forma["prof"] + forma["fundo"] * np.sqrt(np.clip(1 - rs ** 2, 0, None))
        fundo = pele - n * np.broadcast_to(fundo_w, (N_ANEIS + 1, N_VOLTA))[..., None]
        # garante que o topo nunca fica abaixo do fundo
        sep = np.einsum("ijk,k->ij", topo - fundo, n)
        topo = topo + n * np.clip(0.01 - sep, 0, None)[..., None]
        ancora = c - n * (forma["prof"] + 0.5 * forma["fundo"])

        verts, tris = [], []
        aneis = []
        for grade in (topo, fundo):
            idx_lado = []
            for i in range(N_ANEIS + 1):
                if grade is fundo and i == N_ANEIS:
                    idx_lado.append(aneis[0][N_ANEIS])  # mesma borda
                    continue
                linha = []
                if i == 0:
                    linha.append(len(verts))
                    verts.append(grade[0].mean(0))
                else:
                    for j in range(N_VOLTA):
                        linha.append(len(verts))
                        verts.append(grade[i, j])
                idx_lado.append(linha)
            aneis.append(idx_lado)
        for k, idx_lado in enumerate(aneis):
            for i in range(N_ANEIS):
                a, b = idx_lado[i], idx_lado[i + 1]
                for j in range(N_VOLTA):
                    j1 = (j + 1) % N_VOLTA
                    if i == 0:
                        t = (a[0], b[j], b[j1])
                        tris.append(t if k == 0 else (t[0], t[2], t[1]))
                    else:
                        t1, t2 = (a[j], b[j], b[j1]), (a[j], b[j1], a[j1])
                        if k == 1:
                            t1, t2 = (t1[0], t1[2], t1[1]), (t2[0], t2[2], t2[1])
                        tris.extend([t1, t2])
        P = np.array(verts)
        I = G.orientar(P, np.array(tris, dtype=np.uint32))
        nome = f"Peca_{cab['peca']}_{lado_corpo}"  # ex.: Peca_Peitoral_D
        saida.append(dict(nome=nome, musculos=cab["musculos"], parte=cab["parte"], ancora=ancora,
                          P=P, I=I, N=G.normais(P, I)))
    return saida


def referencia(centro, tam=0.1):
    """Octaedro pequeno e simétrico: o centro da caixa dele é exatamente o ponto."""
    P = np.array([[tam, 0, 0], [-tam, 0, 0], [0, tam, 0], [0, -tam, 0], [0, 0, tam], [0, 0, -tam]], float)
    I = np.array([[0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4], [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5]], np.uint32)
    return dict(nome=None, P=P, I=I, N=G.normais(P, I), centro=np.array(centro, float))


REFERENCIAS = {"Ref_O": (0, 0, 0), "Ref_X": (4, 0, 0), "Ref_Y": (0, 4, 0)}


def escrever_glb(caminho, lista):
    binario = bytearray()
    views, accessors, meshes, nodes = [], [], [], []

    def acc(arr, comp, tipo, alvo, minmax=False):
        while len(binario) % 4:
            binario.append(0)
        views.append({"buffer": 0, "byteOffset": len(binario), "byteLength": arr.nbytes, "target": alvo})
        binario.extend(arr.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": comp, "count": len(arr), "type": tipo}
        if minmax:
            a["min"], a["max"] = arr.min(axis=0).tolist(), arr.max(axis=0).tolist()
        accessors.append(a)
        return len(accessors) - 1

    def malha(nome, P, I, N):
        attrs = {"POSITION": acc(P.astype(np.float32), 5126, "VEC3", 34962, True),
                 "NORMAL": acc(N.astype(np.float32), 5126, "VEC3", 34962)}
        idx = acc(I.astype(np.uint32).reshape(-1), 5125, "SCALAR", 34963)
        meshes.append({"name": nome, "primitives": [{"attributes": attrs, "indices": idx, "material": 0}]})
        nodes.append({"name": nome, "mesh": len(meshes) - 1})

    # vértices já na posição final (sem transformação nos nós): funciona
    # do mesmo jeito se o Roblox usar ou ignorar a posição dos nós
    for p in lista:
        malha(p["nome"], p["P"], p["I"], p["N"])
    for nome, pos in REFERENCIAS.items():
        r = referencia(pos)
        malha(nome, r["P"] + r["centro"], r["I"], r["N"])

    gltf = {
        "asset": {"version": "2.0", "generator": "gerar_pecas.py"},
        "scene": 0,
        "scenes": [{"name": "Musculos", "nodes": list(range(len(nodes)))}],
        "nodes": nodes, "meshes": meshes,
        "materials": [{"name": "Pele", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1],
                                                                 "metallicFactor": 0, "roughnessFactor": 0.7}}],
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


def escrever_luau(caminho, lista):
    def v3(v):
        return f"Vector3.new({v[0]:.4f}, {v[1]:.4f}, {v[2]:.4f})"

    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/gerar_pecas.py — não edite à mão.",
        "-- Posições no sistema do ARQUIVO (frente = +Z, direita do personagem = -X), em studs.",
        "",
        "export type Peca = { peca: string, musculos: { string }, parte: string, ancora: Vector3 }",
        "",
        "local M = {}",
        "",
        "M.PECAS = {",
    ]
    for p in lista:
        lista_m = ", ".join(f'"{x}"' for x in p["musculos"])
        linhas.append(f'\t{{ peca = "{p["nome"]}", musculos = {{ {lista_m} }}, parte = "{p["parte"]}", '
                      f'ancora = {v3(p["ancora"])} }},')
    linhas += ["} :: { Peca }", "", "-- Onde fica o osso de cada parte do corpo (mesmo arquivo do corpo.glb).", "M.OSSOS = {"]
    partes = sorted({p["parte"] for p in lista})
    for nome in partes:
        linhas.append(f"\t{nome} = {v3(G.OSSOS[nome][1])},")
    linhas += ["} :: { [string]: Vector3 }", "",
               "-- Centro da caixa de cada parte do corpo (o Roblox costuma pôr a origem da parte aí).",
               "M.CENTROS = {"]
    corpo, _ = G.construir_corpo()
    for nome in partes:
        P = corpo[nome]["P"]
        linhas.append(f"\t{nome} = {v3((P.min(0) + P.max(0)) / 2)},")
    linhas += ["} :: { [string]: Vector3 }", "", "-- Peças de referência (para medir a importação).", "M.REFERENCIAS = {"]
    for nome, pos in REFERENCIAS.items():
        linhas.append(f"\t{nome} = {v3(pos)},")
    linhas += ["} :: { [string]: Vector3 }", "", "return M", ""]
    with open(caminho, "w") as fp:
        fp.write("\n".join(linhas))


def main():
    lista = pecas()
    escrever_glb(sys.argv[1], lista)
    escrever_luau(sys.argv[2], lista)
    print(f"{len(lista)} peças de músculo, {sum(len(p['I']) for p in lista)} triângulos")


if __name__ == "__main__":
    main()
