"""Gera o corpo do jogo e a pele que cresce.

Ideia:
  - Corpo: o corpo humano do MakeHuman (CC0, assets/makehuman/, tools/makehuman.py), com axilas abertas e
    pernas separadas, encaixado no esqueleto R15 do jogo. Vai para assets/corpo.glb (15 partes com ossos).
  - Pele que cresce (src/shared/MusculosPele.luau): para cada ponto, o caminho do corpo normal (0%) até o
    fisiculturista (100%: músculo do MakeHuman no máximo, mais grosso) e o músculo que manda nele.
    O jogo move a pele no próprio personagem (src/client/pele.client.luau).

Uso: python3 -I tools/gerar_molde.py assets/corpo.glb
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import gerar_corpo as G  # noqa: E402  (escrever_glb do corpo)
import gerar_pecas as GP  # noqa: E402  (escrever_glb das peças, referências, contorno)
import makehuman as MH  # noqa: E402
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
LIMIAR = 0.004       # abaixo disso a pele não cresce (studs)
MISTURA_JUNTAS = 16  # quanto a pele mistura os ossos perto das juntas (dobra lisa ao andar)
MISTURA_GRUPOS = 6   # quanto um músculo se mistura com o vizinho na borda
MENOS_FRENTE = 0.45  # peito e ombro da frente: tira isso do quanto crescem para frente
DEFINICAO = 0.3      # realce dos sulcos entre músculos (0 = igual ao MakeHuman)
FORCA_100 = 1.5      # músculo do MakeHuman no 100% (1 = o máximo dele)
ENGROSSAR_100 = {"Torso": (1.3, 1.25), "braco": 1.75, "antebraco": 1.5, "coxa": 1.4, "canela": 1.3}
DEPOIS_DO_100 = 0.8  # quanto cresce a cada 100% a mais, comparado com o caminho até o 100%
TANQUINHO = 0.035    # fundura das linhas do tanquinho (studs)
COLUNA = 0.03        # fundura do sulco da coluna (studs)
N_VOLTA = 56         # pontos no contorno de cada músculo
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


def taubin(P, arestas, vezes):
    """Alisa sem encolher."""
    n = len(P)
    for _ in range(vezes):
        for fator in (0.5, -0.53):
            media = M.suavizar(P, arestas, n, 1) * 2 - P
            P = P + fator * (media - P)
    return P


def lista_musculos():
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    texto = open(os.path.join(raiz, "src", "shared", "Musculos.luau")).read()
    bloco = texto[texto.index("Musculos.LISTA = {"):]
    bloco = bloco[:bloco.index("}")]
    import re
    return re.findall(r'"(\w+)"', bloco)


def construir():
    """Corpo do MakeHuman (axilas abertas, pernas separadas) encaixado no esqueleto do jogo.

    base = corpo normal (0%); alvo = fisiculturista (100%): o músculo do MakeHuman no máximo e um
    pouco mais, com o tronco engrossando em "V" e braços/coxas mais grossos.
    """
    malhas = M.ler()
    c = MH.corpo(forca=FORCA_100, engrossar=ENGROSSAR_100)
    # tira a cabeça (o jogo usa a do avatar)
    fica = ~c["cabeca"]
    I = c["I"][fica[c["I"]].all(1)]
    usados = np.unique(I)
    mapa = -np.ones(len(fica), np.int64)
    mapa[usados] = np.arange(len(usados))
    I = mapa[I]
    base, alvo0, partes_v = c["P0"][usados], c["Pgrande"][usados], c["parte"][usados]
    n = len(base)
    arestas = M.vizinhos(n, I)
    N = M.normais(alvo0, I)
    Ns = M.suavizar(N, arestas, n, 3)
    Ns /= np.linalg.norm(Ns, axis=1, keepdims=True)
    y = (alvo0[:, 1] - M.PE_NO_CHAO) / M.ESCALA + 0.17
    xm = alvo0[:, 0] / M.ESCALA

    # ---- grupos: cada ponto da pele cresce com o músculo da região dele
    musculos = preparar_musculos(M.Raio(alvo0, I))
    grupos = [dict(nome=f"{m['peca']}_{m['lado']}", musculos=m["musculos"]) for m in musculos]
    braco = np.array(["Arm" in p or "Hand" in p for p in partes_v])
    Wu = np.stack([peso_musculo(m, alvo0, Ns) for m in musculos], 1)
    Wu *= np.where(braco, suave(y, 3.0, 3.25), suave(y, 3.5, 3.75))[:, None]
    frente = suave(Ns[:, 2], -0.35, 0.35)
    extras = []
    for lado, L in (("D", "Right"), ("E", "Left")):
        coxa = (partes_v == f"{L}UpperLeg").astype(float)
        canela = (partes_v == f"{L}LowerLeg").astype(float)
        quadril = ((partes_v == "LowerTorso") & ((xm < 0) if lado == "D" else (xm >= 0))).astype(float)
        extras += [
            (f"Quadriceps_{lado}", ["RetoFemoral", "VastoLateral", "VastoMedial", "Adutores"], coxa * frente),
            (f"Posterior_{lado}", ["BicepsFemoral", "Semitendinoso"], coxa * (1 - frente)),
            (f"Tibial_{lado}", ["TibialAnterior"], canela * frente),
            (f"Panturrilha_{lado}", ["GastrocnemioMedial", "GastrocnemioLateral", "Soleo"], canela * (1 - frente)),
            (f"Gluteo_{lado}", ["Gluteo"], quadril * (1 - frente) * suave(3.35 - y, 0, 0.25)),
        ]
    grupos += [dict(nome=nome, musculos=ms) for nome, ms, _ in extras]
    grupos.append(dict(nome="Geral", musculos=lista_musculos()))
    G = np.concatenate([Wu, np.stack([w for _, _, w in extras], 1)], 1)
    geral = np.clip(1 - G.sum(1), 0, 1)
    G = np.concatenate([G, geral[:, None]], 1)
    G = M.suavizar(G, arestas, n, MISTURA_GRUPOS)
    G /= np.maximum(G.sum(1, keepdims=True), 1e-9)

    # ---- o alvo do 100%
    d = alvo0 - base
    idx = {g["nome"]: k for k, g in enumerate(grupos)}
    # peito e ombro da frente: crescem mais cobrindo a região do que para frente
    frente_g = sum(G[:, idx[f"{p}_{l}"]] for p in ("Peitoral", "DeltoideAnterior") for l in ("D", "E"))
    frente_g += 0.5 * sum(G[:, idx[f"DeltoideLateral_{l}"]] for l in ("D", "E"))
    d[:, 2] -= MENOS_FRENTE * frente_g * np.clip(d[:, 2], 0, None)
    # definição: realça os sulcos entre os músculos do MakeHuman
    detalhe = taubin(alvo0, arestas, 2) - taubin(alvo0, arestas, 14)
    d += DEFINICAO * detalhe
    # tanquinho: linha do meio e 3 linhas de lado a lado
    abd = G[:, idx["Abdomen_C"]]
    sulco = np.exp(-(xm / 0.045) ** 2)
    for h in (4.22, 3.97, 3.72):
        sulco = np.maximum(sulco, np.exp(-((y - h) / 0.04) ** 2) * (np.abs(xm) < 0.4))
    d -= Ns * (TANQUINHO * abd * sulco * (Ns[:, 2] > 0.3))[:, None]
    # coluna: sulco no meio das costas
    coluna = np.exp(-(xm / 0.06) ** 2) * suave(y, 3.4, 3.7) * (1 - suave(y, 4.9, 5.2)) * (Ns[:, 2] < -0.4)
    d -= Ns * (COLUNA * coluna)[:, None]
    alvo = base + d
    # depois do 100% cresce na direção "lisa" (sem realçar detalhe de novo)
    extra = M.suavizar(d, arestas, n, 30) * DEPOIS_DO_100

    # ---- corpo dividido nas partes R15 (a malha é o corpo normal)
    pesos = pesos_pele(partes_v, arestas, n)
    Nb = M.normais(base, I)
    corpo = {}
    dono_tri = np.array([partes_v[t[0]] if partes_v[t[0]] in (partes_v[t[1]], partes_v[t[2]]) else partes_v[t[1]]
                         for t in I], dtype=object)
    # tronco: corta em cima/embaixo numa linha reta (borda do short limpa)
    tronco_t = np.isin(dono_tri, ["UpperTorso", "LowerTorso"])
    meio_y = M.ponto(0, 3.5, 0)[1]
    dono_tri[tronco_t] = np.where(base[I[tronco_t]].mean(1)[:, 1] >= meio_y, "UpperTorso", "LowerTorso")
    for nome in PARTES:
        if nome == "Head":
            continue
        sel = I[dono_tri == nome]
        usados = np.unique(sel)
        mapa = -np.ones(n, np.int64)
        mapa[usados] = np.arange(len(usados))
        corpo[nome] = dict(P=base[usados], N=Nb[usados], I=mapa[sel].astype(np.uint32),
                           pesos=[pesos[k] for k in usados], idx=usados)
    Vh, Ih = malhas["Roblox_Style_Head"]
    corpo["Head"] = dict(P=Vh, N=M.normais(Vh, Ih), I=Ih.astype(np.uint32), pesos=[[("Head", 1.0)]] * len(Vh))
    return corpo, dict(V=alvo, I=I, base=base, alvo=alvo, extra=extra, G=G, grupos=grupos)


def escrever_pele(caminho, corpo, info):
    """Dados para a pele crescer no jogo (src/shared/MusculosPele.luau).

    Para cada parte do corpo, cada ponto da pele que cresce: posição no corpo magro, quanto anda até
    ficar igual ao modelo (100%) e os 2 músculos que mandam nele. Tudo em base64 (inteiros de 16 bits).
    """
    import base64
    alvo, base, W = info["alvo"], info["base"], info["G"]
    grupos = info["grupos"]
    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/gerar_molde.py — não edite à mão.",
        "-- Pele que cresce: para cada parte, registros de 21 bytes (base64):",
        "--   x, y, z do corpo magro, dx, dy, dz até o 100% e ex, ey, ez por 100% a mais depois disso",
        "--   (int16, / ESCALA), músculo 1, músculo 2 (u8, índice",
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
        linhas.append(f'\t{{ nome = "{g["nome"]}", musculos = {{ {lista_m} }} }},')
    linhas += ["} :: { { nome: string, musculos: { string } } }", "", "M.PARTES = {"]
    total = 0
    for nome, d in corpo.items():
        if "idx" not in d:
            continue
        idx = d["idx"]
        delta = alvo[idx] - base[idx]
        mexe = np.linalg.norm(delta, axis=1) > LIMIAR
        if not mexe.any():
            continue
        ids = idx[mexe]
        w = W[ids]
        top = np.argsort(-w, axis=1)[:, :2]
        w1 = w[np.arange(len(ids)), top[:, 0]]
        w2 = w[np.arange(len(ids)), top[:, 1]]
        mistura = np.where(w1 + w2 > 0, w2 / np.maximum(w1 + w2, 1e-9), 0)
        reg = np.zeros(len(ids), dtype=[("p", "<i2", 3), ("d", "<i2", 3), ("e", "<i2", 3), ("m", "u1", 2),
                                        ("b", "u1")])
        reg["e"] = np.round(info["extra"][ids] * ESCALA_PELE)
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
    corpo_glb = sys.argv[1]
    corpo, info = construir()
    G.OSSOS = OSSOS
    G.escrever_glb(corpo_glb, corpo, [])
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    n = escrever_pele(os.path.join(raiz, "src", "shared", "MusculosPele.luau"), corpo, info)
    for nome, d in corpo.items():
        print(f"  {nome}: {len(d['I'])} triângulos")
        assert len(d["I"]) < LIMITE_TRIANGULOS, "malha com triângulos demais para o Roblox"
    regras = open(os.path.join(raiz, "src", "shared", "Musculos.luau")).read()
    for g in info["grupos"]:
        for m in g["musculos"]:
            assert f'"{m}"' in regras, f"músculo {m} não existe em Musculos.luau"
    print(f"corpo: {sum(len(d['I']) for d in corpo.values())} triângulos; pele que cresce: {n} pontos, "
          f"{len(info['grupos'])} grupos")


if __name__ == "__main__":
    main()
