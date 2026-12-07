"""Gera o corpo e os músculos a partir do molde do Gabriel (assets/molde_100.glb).

Ideia:
  - O molde é o corpo com 100% dos músculos.
  - Corpo inicial (assets/corpo.glb): o próprio molde "murcho" só onde há músculo (a pele afunda
    para dentro), dividido nas 15 partes R15 com ossos para andar e mexer.
  - Cada músculo (assets/musculos.glb): uma peça sólida cujo topo é exatamente a pele do molde.
    Ela nasce pequena, escondida dentro do corpo, e cresce por igual até, no 100%, ficar igual ao molde.

Uso: python3 -I tools/gerar_molde.py assets/corpo.glb assets/musculos.glb src/server/MusculosPecas.luau [pasta_previa]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import gerar_corpo as G  # noqa: E402  (escrever_glb do corpo)
import gerar_pecas as GP  # noqa: E402  (escrever_glb das peças, referências, contorno)
import molde as M  # noqa: E402

# ---------------------------------------------------------------------------
# Esqueleto R15, em coordenadas do molde (x, altura, frente); lado direito em x negativo.
JUNTAS = {
    "Root": (None, (0, 2.95, 0)),
    "HumanoidRootNode": ("Root", (0, 2.95, 0)),
    "LowerTorso": ("HumanoidRootNode", (0, 2.95, 0)),
    "UpperTorso": ("LowerTorso", (0, 3.5, 0)),
    "Head": ("UpperTorso", (0, 5.4, 0)),
    "RightUpperArm": ("UpperTorso", (-1.2, 4.75, 0)),
    "RightLowerArm": ("RightUpperArm", (-1.33, 3.65, 0)),
    "RightHand": ("RightLowerArm", (-1.36, 3.05, 0)),
    "RightUpperLeg": ("LowerTorso", (-0.4, 2.55, 0)),
    "RightLowerLeg": ("RightUpperLeg", (-0.41, 1.3, 0)),
    "RightFoot": ("RightLowerLeg", (-0.41, 0.45, 0)),
}
for _n in list(JUNTAS):
    if _n.startswith("Right"):
        pai, (x, y, z) = JUNTAS[_n]
        JUNTAS[_n.replace("Right", "Left")] = (pai.replace("Right", "Left"), (-x, y, z))
OSSOS = {n: (pai, tuple(M.ponto(*p))) for n, (pai, p) in JUNTAS.items()}

# Eixo de cada parte (o corpo magro encolhe na direção dele).
SEGMENTOS = {
    "UpperTorso": ((0, 3.5, 0), (0, 5.2, 0)),
    "LowerTorso": ((0, 2.5, 0), (0, 3.5, 0)),
    "Head": ((0, 5.4, 0), (0, 6.1, 0)),
    "RightUpperArm": ((-1.2, 4.75, 0), (-1.33, 3.65, 0)),
    "RightLowerArm": ((-1.33, 3.65, 0), (-1.36, 3.05, 0)),
    "RightHand": ((-1.36, 3.05, 0), (-1.37, 2.75, 0)),
    "RightUpperLeg": ((-0.4, 2.55, 0), (-0.41, 1.3, 0)),
    "RightLowerLeg": ((-0.41, 1.3, 0), (-0.41, 0.45, 0)),
    "RightFoot": ((-0.41, 0.45, 0), (-0.41, 0.2, 0.2)),
}
for _n in list(SEGMENTOS):
    if _n.startswith("Right"):
        SEGMENTOS[_n.replace("Right", "Left")] = tuple((-x, y, z) for x, y, z in SEGMENTOS[_n])

PARTES = ["UpperTorso", "LowerTorso", "Head"] + [f"{l}{p}" for l in ("Right", "Left")
                                                  for p in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]

# ---------------------------------------------------------------------------
# Músculos. Coordenadas do molde (x, altura, frente), lado direito; o esquerdo é espelhado.
#   alvo: perto do centro do músculo na pele. normal: para onde ele aponta.
#   meia_u / meia_v: meia largura / meia altura (unidades do molde). contorno: formato (lateral, cima).
#   murchar: quanto o corpo inicial encolhe ali, na direção do osso (0.4 = 40% mais perto).
OVAL = GP.OVAL
RET = [(-1.0, 0.85), (-0.6, 1.0), (0.6, 1.0), (1.0, 0.85), (1.0, -0.85), (0.6, -1.0), (-0.6, -1.0), (-1.0, -0.85)]
PEITO = [(-1.0, 0.85), (-0.3, 0.95), (0.45, 0.95), (0.9, 0.8), (1.08, 0.45), (1.0, -0.05),
         (0.7, -0.55), (0.25, -0.88), (-0.3, -0.98), (-0.8, -0.85), (-1.05, -0.4), (-1.05, 0.3)]
MUSCULOS = [
    dict(peca="Peitoral", musculos=["PeitoralEsternal", "PeitoralClavicular"], parte="UpperTorso",
         alvo=(-0.5, 4.6, 0.5), normal=(-0.1, 0.05, 1), meia_u=0.52, meia_v=0.34, contorno=PEITO, murchar=0.45),
    dict(peca="DeltoideAnterior", musculos=["DeltoideAnterior"], parte="RightUpperArm",
         alvo=(-1.2, 4.75, 0.3), normal=(-0.4, 0.2, 1), meia_u=0.3, meia_v=0.4, contorno=OVAL, murchar=0.6),
    dict(peca="DeltoideLateral", musculos=["DeltoideLateral"], parte="RightUpperArm",
         alvo=(-1.5, 4.95, 0.0), normal=(-1, 0.75, 0), meia_u=0.42, meia_v=0.6, contorno=OVAL, murchar=0.6),
    dict(peca="DeltoidePosterior", musculos=["DeltoidePosterior"], parte="RightUpperArm",
         alvo=(-1.2, 4.75, -0.3), normal=(-0.4, 0.2, -1), meia_u=0.3, meia_v=0.4, contorno=OVAL, murchar=0.6),
    dict(peca="BicepsLongo", musculos=["BicepsLongo"], parte="RightUpperArm",
         alvo=(-1.42, 4.05, 0.25), normal=(-0.3, 0, 1), meia_u=0.18, meia_v=0.38, contorno=OVAL, murchar=0.5),
    dict(peca="BicepsCurto", musculos=["BicepsCurto"], parte="RightUpperArm",
         alvo=(-1.22, 4.02, 0.25), normal=(0.2, 0, 1), meia_u=0.18, meia_v=0.36, contorno=OVAL, murchar=0.5),
    dict(peca="Triceps", musculos=["TricepsLongo", "TricepsLateral", "TricepsMedial"], parte="RightUpperArm",
         alvo=(-1.35, 4.05, -0.25), normal=(-0.15, 0, -1), meia_u=0.3, meia_v=0.45, contorno=OVAL, murchar=0.5),
    dict(peca="AntebracoFrente", musculos=["Braquiorradial", "FlexoresAntebraco"], parte="RightLowerArm",
         alvo=(-1.38, 3.35, 0.15), normal=(-0.5, 0, 1), meia_u=0.26, meia_v=0.32, contorno=OVAL, murchar=0.38),
    dict(peca="AntebracoTras", musculos=["ExtensoresAntebraco"], parte="RightLowerArm",
         alvo=(-1.38, 3.35, -0.15), normal=(-0.5, 0, -1), meia_u=0.26, meia_v=0.32, contorno=OVAL, murchar=0.38),
    dict(peca="TrapezioSuperior", musculos=["TrapezioSuperior"], parte="UpperTorso",
         alvo=(-0.6, 5.2, -0.1), normal=(-0.3, 0.9, -0.3), meia_u=0.4, meia_v=0.28, contorno=OVAL, murchar=0.45),
    dict(peca="Trapezio", musculos=["Trapezio"], parte="UpperTorso", centro=True,
         alvo=(0, 4.8, -0.48), normal=(0, 0.1, -1), meia_u=0.55, meia_v=0.45, contorno=OVAL, murchar=0.35),
    dict(peca="Dorsal", musculos=["Dorsal"], parte="UpperTorso",
         alvo=(-0.8, 4.15, -0.3), normal=(-0.7, 0, -0.7), meia_u=0.5, meia_v=0.6, contorno=OVAL, murchar=0.22),
    dict(peca="Abdomen", musculos=["Abdomen"], parte="UpperTorso", centro=True,
         alvo=(0, 3.9, 0.4), normal=(0, 0, 1), meia_u=0.38, meia_v=0.42, contorno=RET, murchar=0.25),
    dict(peca="Obliquos", musculos=["Obliquos"], parte="UpperTorso",
         alvo=(-0.65, 3.85, 0.1), normal=(-0.9, 0, 0.35), meia_u=0.25, meia_v=0.32, contorno=OVAL, murchar=0.2),
]
LIMIAR = 0.004       # abaixo disso a pele não afunda (studs)
MISTURA_JUNTAS = 16  # quanto a pele mistura os ossos perto das juntas (dobra lisa ao andar)
LISO = 80            # vezes que os amassados do corpo magro são apagados
ALISAR = 60          # vezes que o corpo magro é alisado sem encolher
FOLGA_BAIXO = 0.03   # o fundo da peça fica um pouco para dentro do corpo magro
SOBRA = 0.012        # quanto a faixa emprestada do vizinho fica afundada
ESCALA_MIN = 0.2     # igual a Pecas.ESCALA_MIN (tamanho com 0%)
N_VOLTA = 56
ESCALA_PELE = 10000  # posições da pele em décimos de milésimo de stud
LIMITE_TRIANGULOS = 20000  # máximo por malha no Roblox


def lados():
    for d in MUSCULOS:
        if d.get("centro"):
            yield "C", d
            continue
        yield "D", d
        x, y, z = d["alvo"]
        nx, ny, nz = d["normal"]
        yield "E", dict(d, parte=d["parte"].replace("Right", "Left"), alvo=(-x, y, z), normal=(-nx, ny, nz))


def raio_contorno(contorno, pico):
    """Função ângulo -> distância do pico até o contorno."""
    q = contorno - pico
    ang = np.arctan2(q[:, 1], q[:, 0])
    r = np.linalg.norm(q, axis=1)
    ordem = np.argsort(ang)
    ang, r = ang[ordem], r[ordem]
    ang = np.concatenate([ang - 2 * np.pi, ang, ang + 2 * np.pi])
    r = np.concatenate([r, r, r])
    return lambda a: np.interp(a, ang, r)


def preparar_musculos(raio_molde):
    """Centro, eixos e contorno de cada peça, no nosso sistema."""
    saida = []
    for lado, d in lados():
        n = np.array(d["normal"], float)
        n = n / np.linalg.norm(n)
        alvo = M.ponto(*d["alvo"])
        t = raio_molde.cruzar((alvo + n * 0.5)[None], -n[None], 0.5, folga=0.5)[0]
        c = alvo + n * 0.5 - n * (0.5 if np.isnan(t) else t)
        eu = np.cross(np.array([0, 1.0, 0]), n)
        eu = eu / np.linalg.norm(eu)
        ev = np.cross(n, eu)
        sinal = 1.0 if abs(c[0]) < 1e-6 else float(np.sign(np.dot(eu, [c[0], 0, 0])))
        contorno = GP.catmull_rom_fechado(d["contorno"], N_VOLTA)
        saida.append(dict(d, lado=lado, c=c, n=n, eu=eu * sinal, ev=ev, contorno=contorno,
                          pico=np.zeros(2), mu=d["meia_u"] * M.ESCALA, mv=d["meia_v"] * M.ESCALA,
                          R=raio_contorno(contorno, np.zeros(2))))
    return saida


def ancora_dentro(ancora, para_dentro, P, base, Nbase):
    """Centro de crescimento: entra no corpo até a peça pequena (0%) ficar toda escondida."""
    para_dentro = para_dentro / max(np.linalg.norm(para_dentro), 1e-9)
    for _ in range(30):
        Q = ancora + (P - ancora) * ESCALA_MIN
        perto = np.concatenate([np.argmin(((Q[i:i + 256, None] - base[None]) ** 2).sum(-1), axis=1)
                                for i in range(0, len(Q), 256)])
        if np.max(np.sum((Q - base[perto]) * Nbase[perto], axis=1)) < -0.01:
            break
        ancora = ancora + para_dentro * 0.02
    return ancora


def normais_peca(P, Ip, N_topo):
    """Normais da peça; em cima usa as do modelo inteiro, para não aparecer emenda (rachadura) entre peças."""
    Np = M.normais(P, Ip.astype(np.int64))
    Np[:len(N_topo)] = N_topo
    return Np


def suave(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def peso_musculo(m, P, N):
    """Quanto cada ponto da pele está "dentro" do músculo (1 no meio, 0 fora)."""
    rel = P - m["c"]
    u = rel @ m["eu"] / m["mu"]
    v = rel @ m["ev"] / m["mv"]
    prof = rel @ m["n"]
    r = np.hypot(u, v) / m["R"](np.arctan2(v, u))
    w = 1 - suave(r, 0.7, 1.05)
    w *= (N @ m["n"] > 0.15) & (np.abs(prof) < 0.35 * (m["mu"] + m["mv"]))
    return w


def classificar(V):
    """Parte R15 de cada vértice do corpo (regras em coordenadas do molde)."""
    x = V[:, 0] / M.ESCALA
    y = (V[:, 1] - M.PE_NO_CHAO) / M.ESCALA + 0.17
    ax = np.abs(x)
    lado = np.where(x < 0, "Right", "Left")
    limite_braco = np.where(y < 4.0, 0.92, 1.02)
    braco = ax > limite_braco
    partes = np.empty(len(V), dtype=object)
    for k in range(len(V)):
        if braco[k]:
            p = "UpperArm" if y[k] > 3.65 else ("LowerArm" if y[k] > 3.05 else "Hand")
            partes[k] = lado[k] + p
        elif y[k] >= 3.5:
            partes[k] = "UpperTorso"
        elif y[k] >= 2.45:
            partes[k] = "LowerTorso"
        else:
            p = "UpperLeg" if y[k] > 1.3 else ("LowerLeg" if y[k] > 0.45 else "Foot")
            partes[k] = lado[k] + p
    return partes


def pesos_pele(partes, arestas, n):
    """Pesos dos ossos: cada vértice segue a sua parte, misturando um pouco perto das juntas."""
    idx = {p: i for i, p in enumerate(PARTES)}
    W = np.zeros((n, len(PARTES)))
    W[np.arange(n), [idx[p] for p in partes]] = 1.0
    W = M.suavizar(W, arestas, n, MISTURA_JUNTAS)
    lista = []
    for k in range(n):
        top = np.argsort(-W[k])[:4]
        ws = W[k, top]
        ws = np.where(ws > 0.02, ws, 0)
        s = ws.sum()
        lista.append([(PARTES[j], float(w / s)) for j, w in zip(top, ws) if w > 0])
    return lista


def construir():
    malhas = M.ler()
    V, I = M.simplificar(*malhas["Continuous_Skin_Body"], 19000)
    arestas = M.vizinhos(len(V), I)
    N = M.normais(V, I)
    Ns = M.suavizar(N, arestas, len(V), 3)
    Ns /= np.linalg.norm(Ns, axis=1, keepdims=True)
    raio = M.Raio(V, I)

    musculos = preparar_musculos(raio)
    # quanto cada ponto murcha (0 = igual ao modelo) e de qual músculo ele é
    W = np.stack([m["murchar"] * peso_musculo(m, V, Ns) for m in musculos], 1)
    W = M.suavizar(W, arestas, len(V), 20)
    # músculos só no tronco acima da cintura e nos braços acima do punho (short, pernas e mãos ficam iguais)
    partes_v = classificar(V)
    y = (V[:, 1] - M.PE_NO_CHAO) / M.ESCALA + 0.17
    braco = np.array(["Arm" in p or "Hand" in p for p in partes_v])
    W *= np.where(braco, suave(y, 3.0, 3.25), suave(y, 3.5, 3.75))[:, None]
    murcha = W.max(1)
    # corpo magro: cada ponto chega mais perto do osso da sua parte (sem dobrar a pele)
    Wp = np.zeros((len(V), len(PARTES)))
    Wp[np.arange(len(V)), [PARTES.index(p) for p in partes_v]] = 1.0
    Wp = M.suavizar(Wp, arestas, len(V), 4)
    Wp /= Wp.sum(1, keepdims=True)
    base = np.zeros_like(V)
    for j, nome in enumerate(PARTES):
        a, b = (M.ponto(*e) for e in SEGMENTOS[nome])
        ab = b - a
        t = np.clip((V - a) @ ab / (ab @ ab), 0, 1)
        q = a + t[:, None] * ab
        base += Wp[:, j:j + 1] * (q + (V - q) * (1 - murcha)[:, None])
    # alisa o corpo magro onde ele encolheu: primeiro tira os amassados (detalhes do modelo),
    # depois Taubin (alisa sem encolher mais)
    mascara = np.clip(murcha / 0.05, 0, 1)[:, None]
    for _ in range(LISO):
        base = base + mascara * (M.suavizar(base, arestas, len(V), 1) - base)
    for _ in range(ALISAR):
        for fator in (0.5, -0.53):
            media = M.suavizar(base, arestas, len(V), 1) * 2 - base
            base = base + mascara * fator * (media - base)
    # nunca deixa o corpo magro passar para fora do modelo
    fora = np.sum((base - V) * Ns, axis=1) + 0.01 * mascara[:, 0]
    base -= Ns * np.clip(fora, 0, None)[:, None]
    afunda = np.linalg.norm(V - base, axis=1)
    dono = np.where((afunda > LIMIAR) & (murcha > 1e-3), W.argmax(1), -1)
    # ---- corpo dividido nas partes R15
    pesos = pesos_pele(partes_v, arestas, len(V))
    Nb = M.normais(base, I)
    corpo = {}
    dono_tri = np.array([partes_v[t[0]] if partes_v[t[0]] in (partes_v[t[1]], partes_v[t[2]]) else partes_v[t[1]]
                         for t in I], dtype=object)
    for nome in PARTES:
        if nome == "Head":
            continue
        sel = I[dono_tri == nome]
        usados = np.unique(sel)
        mapa = -np.ones(len(V), np.int64)
        mapa[usados] = np.arange(len(usados))
        corpo[nome] = dict(P=base[usados], N=Nb[usados], I=mapa[sel].astype(np.uint32),
                           pesos=[pesos[k] for k in usados], idx=usados)
    Vh, Ih = malhas["Roblox_Style_Head"]
    corpo["Head"] = dict(P=Vh, N=M.normais(Vh, Ih), I=Ih.astype(np.uint32), pesos=[[("Head", 1.0)]] * len(Vh))

    # ---- peças de músculo: o pedaço da pele do modelo em cima, o corpo magro embaixo
    lista = []
    Nbase = M.normais(base, I)
    for k, m in enumerate(musculos):
        # a peça pega também uma faixa do vizinho, um pouco afundada: assim não sobra fresta (rachadura)
        sel = I[np.any(dono[I] == k, axis=1)]
        if len(sel) == 0:
            continue
        usados = np.unique(sel)
        mapa = -np.ones(len(V), np.int64)
        mapa[usados] = np.arange(len(usados))
        topo = mapa[sel]
        nu = len(usados)
        cima = V[usados] - Ns[usados] * (SOBRA * (dono[usados] != k))[:, None]
        baixo = base[usados] - Ns[usados] * FOLGA_BAIXO
        tris = [topo, topo[:, [0, 2, 1]] + nu]
        # parede na borda (arestas usadas por um só triângulo)
        ar = np.concatenate([topo[:, [0, 1]], topo[:, [1, 2]], topo[:, [2, 0]]])
        chave = np.minimum(ar[:, 0], ar[:, 1]) * nu + np.maximum(ar[:, 0], ar[:, 1])
        _, inv, cont = np.unique(chave, return_inverse=True, return_counts=True)
        borda = ar[cont[inv] == 1]
        if len(borda):
            a_, b_ = borda[:, 0], borda[:, 1]
            tris += [np.stack([b_, a_, a_ + nu], 1), np.stack([b_, a_ + nu, b_ + nu], 1)]
        P = np.concatenate([cima, baixo])
        Ip = np.concatenate(tris).astype(np.uint32)
        ancora = ancora_dentro(base[usados].mean(0), -Ns[usados].mean(0), P, base, Nbase)
        lista.append(dict(nome=f"Peca_{m['peca']}_{m['lado']}", musculos=m["musculos"], parte=m["parte"],
                          ancora=ancora, P=P, I=Ip, N=normais_peca(P, Ip, N[usados])))
    return corpo, lista, dict(V=V, I=I, base=base, afunda=afunda, W=W, musculos=musculos)


def escrever_luau(caminho, lista, corpo):
    def v3(v):
        return f"Vector3.new({v[0]:.4f}, {v[1]:.4f}, {v[2]:.4f})"

    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/gerar_molde.py — não edite à mão.",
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
    partes = sorted({p["parte"] for p in lista})
    linhas += ["} :: { Peca }", "", "-- Junta (osso) de cada parte do corpo (mesmo arquivo do corpo.glb).", "M.OSSOS = {"]
    for nome in partes:
        linhas.append(f"\t{nome} = {v3(OSSOS[nome][1])},")
    linhas += ["} :: { [string]: Vector3 }", "",
               "-- Centro da caixa de cada parte do corpo (o Roblox costuma pôr a origem da parte aí).",
               "M.CENTROS = {"]
    for nome in partes:
        P = corpo[nome]["P"]
        linhas.append(f"\t{nome} = {v3((P.min(0) + P.max(0)) / 2)},")
    linhas += ["} :: { [string]: Vector3 }", "", "-- Peças de referência (para medir a importação).", "M.REFERENCIAS = {"]
    for nome, pos in GP.REFERENCIAS.items():
        linhas.append(f"\t{nome} = {v3(pos)},")
    linhas += ["} :: { [string]: Vector3 }", "", "return M", ""]
    with open(caminho, "w") as fp:
        fp.write("\n".join(linhas))


def escrever_pele(caminho, corpo, info):
    """Dados para a pele crescer no jogo (src/shared/MusculosPele.luau).

    Para cada parte do corpo, cada ponto da pele que cresce: posição no corpo magro, quanto anda até
    ficar igual ao modelo (100%) e os 2 músculos que mandam nele. Tudo em base64 (inteiros de 16 bits).
    """
    import base64
    V, base, W = info["V"], info["base"], info["W"]
    grupos = info["musculos"]
    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/gerar_molde.py — não edite à mão.",
        "-- Pele que cresce: para cada parte, registros de 15 bytes (base64):",
        "--   x, y, z do corpo magro e dx, dy, dz até o modelo (int16, / ESCALA), músculo 1, músculo 2 (u8, índice",
        "--   em GRUPOS a partir de 1) e mistura (u8, 0 = só o 1, 255 = só o 2). Posições no sistema do ARQUIVO.",
        "",
        "local M = {}",
        "",
        f"M.ESCALA = {ESCALA_PELE}",
        "",
        "-- Cada grupo cresce com a média destes músculos.",
        "M.GRUPOS = {",
    ]
    for g in grupos:
        lista_m = ", ".join(f'"{x}"' for x in g["musculos"])
        linhas.append(f'\t{{ nome = "{g["peca"]}_{g["lado"]}", musculos = {{ {lista_m} }} }},')
    linhas += ["} :: { { nome: string, musculos: { string } } }", "", "M.PARTES = {"]
    total = 0
    for nome, d in corpo.items():
        if "idx" not in d:
            continue
        idx = d["idx"]
        delta = V[idx] - base[idx]
        mexe = np.linalg.norm(delta, axis=1) > LIMIAR
        if not mexe.any():
            continue
        ids = idx[mexe]
        w = W[ids]
        top = np.argsort(-w, axis=1)[:, :2]
        w1 = w[np.arange(len(ids)), top[:, 0]]
        w2 = w[np.arange(len(ids)), top[:, 1]]
        mistura = np.where(w1 + w2 > 0, w2 / np.maximum(w1 + w2, 1e-9), 0)
        reg = np.zeros(len(ids), dtype=[("p", "<i2", 3), ("d", "<i2", 3), ("m", "u1", 2), ("b", "u1")])
        reg["p"] = np.round(base[ids] * ESCALA_PELE)
        reg["d"] = np.round(delta[mexe] * ESCALA_PELE)
        reg["m"] = top + 1
        reg["b"] = np.round(mistura * 255)
        texto = base64.b64encode(reg.tobytes()).decode()
        P = d["P"]
        mn, mx = P.min(0), P.max(0)
        linhas.append(f'\t{nome} = {{ n = {len(ids)}, minimo = Vector3.new({mn[0]:.4f}, {mn[1]:.4f}, {mn[2]:.4f}), '
                      f'maximo = Vector3.new({mx[0]:.4f}, {mx[1]:.4f}, {mx[2]:.4f}),')
        linhas.append(f'\t\tdados = "{texto}" }},')
        total += len(ids)
    linhas += ["} :: { [string]: { n: number, minimo: Vector3, maximo: Vector3, dados: string } }", "", "return M", ""]
    with open(caminho, "w") as fp:
        fp.write("\n".join(linhas))
    return total


def main():
    corpo_glb, musc_glb, luau = sys.argv[1:4]
    corpo, lista, info = construir()
    G.OSSOS = OSSOS
    G.escrever_glb(corpo_glb, corpo, [])
    GP.escrever_glb(musc_glb, lista)
    escrever_luau(luau, lista, corpo)
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    n = escrever_pele(os.path.join(raiz, "src", "shared", "MusculosPele.luau"), corpo, info)
    print(f"  pele que cresce: {n} pontos")
    for nome, d in corpo.items():
        print(f"  {nome}: {len(d['I'])} triângulos")
    # conferências: limite do Roblox por malha e nomes de músculo existentes no jogo
    regras = open(os.path.join(raiz, "src", "shared", "Musculos.luau")).read()
    for d in list(corpo.values()) + lista:
        assert len(d["I"]) < LIMITE_TRIANGULOS, "malha com triângulos demais para o Roblox"
    for p in lista:
        for m in p["musculos"]:
            assert f'"{m}"' in regras, f"músculo {m} não existe em Musculos.luau"
    print(f"corpo: {sum(len(d['I']) for d in corpo.values())} triângulos; "
          f"{len(lista)} peças de músculo, {sum(len(p['I']) for p in lista)} triângulos")


if __name__ == "__main__":
    main()
