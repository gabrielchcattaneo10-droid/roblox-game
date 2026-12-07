"""Corpo humano do MakeHuman (CC0, assets/makehuman/) encaixado no esqueleto R15 do jogo.

O MakeHuman tem anatomia de verdade, axilas abertas e pernas separadas, mas está em pose "A"
(braços abertos) e com proporções de gente (pernas compridas, ombros estreitos). Aqui cada parte
(tronco, braço, antebraço, mão, coxa, canela, pé) é levada do osso do MakeHuman até o osso do jogo,
esticando no comprimento e engrossando/afinando de lado. Perto das juntas as partes se misturam.

corpo() devolve, no sistema do jogo (studs):
  P0: corpo normal (pouco músculo), P1: corpo atlético (muito músculo), I: triângulos,
  parte: nome da parte R15 de cada ponto, pesos: (n, partes) quanto cada parte manda em cada ponto.
"""
import gzip
import os

import numpy as np

import molde as M

PASTA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "makehuman")
ALVOS = {
    "homem": "caucasian-male-young",
    "magro": "universal-male-young-minmuscle-minweight",
    "normal": "universal-male-young-averagemuscle-minweight",
    "forte": "universal-male-young-maxmuscle-minweight",
}

# Juntas do jogo em coordenadas do molde (x, altura, frente), lado direito (x negativo).
JOGO = {
    "ombro": (-1.2, 4.75, 0.0), "cotovelo": (-1.33, 3.65, 0.0), "punho": (-1.36, 3.05, 0.02),
    "mao": (-1.37, 2.7, 0.04), "quadril": (-0.4, 2.55, 0.0), "joelho": (-0.41, 1.3, 0.02),
    "tornozelo": (-0.41, 0.42, -0.02), "dedos": (-0.41, 0.2, 0.42),
}
# Tronco: alturas do MakeHuman -> alturas do molde (o meio é interpolado).
TRONCO_ALTURA = [(-0.2, 2.2), (1.15, 2.55), (2.9, 3.5), (5.82, 4.75), (6.86, 5.4), (7.3, 5.62)]
TRONCO_LARGURA = 0.47   # molde por unidade do MakeHuman, de lado
TRONCO_FUNDURA = 0.40   # molde por unidade do MakeHuman, frente/trás
GROSSURA = {"braco": 0.43, "antebraco": 0.42, "mao": 0.36, "coxa": 0.37, "canela": 0.36, "pe": 0.34}
CORTE_CABECA = 7.05     # acima disso (altura do MakeHuman) é cabeça: sai (o jogo usa a cabeça do avatar)
MISTURA = 8             # quanto as partes se misturam perto das juntas


def ler_obj():
    V, F, G = [], [], []
    grupo = None
    for linha in open(os.path.join(PASTA, "base.obj")):
        if linha.startswith("v "):
            V.append([float(x) for x in linha.split()[1:4]])
        elif linha.startswith("g "):
            grupo = linha.split()[1]
        elif linha.startswith("f "):
            F.append([int(t.split("/")[0]) - 1 for t in linha.split()[1:]])
            G.append(grupo)
    return np.array(V), F, G


def ler_alvo(nome, n):
    D = np.zeros((n, 3))
    for linha in gzip.open(os.path.join(PASTA, ALVOS[nome] + ".target.gz"), "rt"):
        t = linha.split()
        if len(t) == 4 and not linha.startswith("#"):
            D[int(t[0])] = [float(x) for x in t[1:]]
    return D


def juntas_mh(X, F, G):
    js = {}
    for f, g in zip(F, G):
        if g and g.startswith("joint-"):
            js.setdefault(g[6:], set()).update(f)
    return {k: X[sorted(v)].mean(0) for k, v in js.items()}


def osso(v, A, B, a, b, grossura, frente=np.array([0.0, 0.0, 1.0])):
    """Leva pontos v do osso A->B (MakeHuman) para a->b (molde): estica no comprimento, grossura de lado."""
    def base(p, q):
        u = (q - p) / np.linalg.norm(q - p)
        f = frente - u * (frente @ u)
        f /= np.linalg.norm(f)
        return u, np.cross(u, f), f
    U, S, Fr = base(A, B)
    u, s, fr = base(a, b)
    rel = v - A
    ao_longo = rel @ U * (np.linalg.norm(b - a) / np.linalg.norm(B - A))
    return a + np.outer(ao_longo, u) + np.outer(rel @ S * grossura, s) + np.outer(rel @ Fr * grossura, fr)


def tronco(v, largura=1.0, fundura=1.0):
    hm, hj = zip(*TRONCO_ALTURA)
    y = np.interp(v[:, 1], hm, hj)
    # fora da tabela: continua com a inclinação da ponta
    baixo = v[:, 1] < hm[0]
    y[baixo] = hj[0] + (v[baixo, 1] - hm[0]) * (hj[1] - hj[0]) / (hm[1] - hm[0])
    # engrossa em "V": peito e costas largos, cintura e quadril quase iguais
    peso = np.clip((y - 3.55) / 0.75, 0, 1)
    peso = peso * peso * (3 - 2 * peso)
    lx = 1 + (largura - 1) * (0.15 + 0.85 * peso)
    fz = 1 + (fundura - 1) * (0.25 + 0.75 * peso)
    return np.stack([v[:, 0] * TRONCO_LARGURA * lx, y, v[:, 2] * TRONCO_FUNDURA * fz], 1)


def corpo(forca=1.0, engrossar=None):
    """forca: quanto do músculo do MakeHuman usar no corpo grande; engrossar: {'Torso': (lado, frente), 'braco': x, ...}."""
    engrossar = engrossar or {}
    V, F, G = ler_obj()
    n = len(V)
    homem = ler_alvo("homem", n)
    formas = {k: V + homem + ler_alvo(k, n) for k in ("magro", "normal", "forte")}
    formas["grande"] = formas["normal"] + forca * (formas["forte"] - formas["normal"])
    J = juntas_mh(formas["normal"], F, G)

    faces = [f for f, g in zip(F, G) if g == "body"]
    usados = sorted({i for f in faces for i in f})
    novo = -np.ones(n, np.int64)
    novo[usados] = np.arange(len(usados))
    I = []
    for f in faces:
        for k in range(1, len(f) - 1):
            I.append([f[0], f[k], f[k + 1]])
    I = novo[np.array(I)]
    X = formas["normal"][usados]

    # partes e seus ossos (MakeHuman -> jogo), lado direito; o esquerdo é espelhado
    jogo = {k: np.array(v, float) for k, v in JOGO.items()}
    partes = {}
    for lado, L in (("r", "Right"), ("l", "Left")):
        def mj(nome):
            return J[f"{lado}-{nome}"]

        def jj(nome):
            p = jogo[nome].copy()
            if L == "Left":
                p[0] = -p[0]
            return p
        partes[f"{L}UpperArm"] = (mj("shoulder"), mj("elbow"), jj("ombro"), jj("cotovelo"), GROSSURA["braco"])
        partes[f"{L}LowerArm"] = (mj("elbow"), mj("hand"), jj("cotovelo"), jj("punho"), GROSSURA["antebraco"])
        fim_mao = mj("hand") + (mj("hand") - mj("elbow")) * 0.35
        partes[f"{L}Hand"] = (mj("hand"), fim_mao, jj("punho"), jj("mao"), GROSSURA["mao"])
        partes[f"{L}UpperLeg"] = (mj("upper-leg"), mj("knee"), jj("quadril"), jj("joelho"), GROSSURA["coxa"])
        partes[f"{L}LowerLeg"] = (mj("knee"), mj("ankle"), jj("joelho"), jj("tornozelo"), GROSSURA["canela"])
        partes[f"{L}Foot"] = (mj("ankle"), mj("foot-2"), jj("tornozelo"), jj("dedos"), GROSSURA["pe"])

    # de qual parte é cada ponto: distância até o osso (tronco = o resto)
    def dist_seg(P, A, B):
        ab = B - A
        t = np.clip((P - A) @ ab / (ab @ ab), 0, 1)
        return np.linalg.norm(P - (A + t[:, None] * ab), axis=1)
    nomes = list(partes) + ["Torso"]
    dist = np.stack([dist_seg(X, A, B) for A, B, *_ in partes.values()], 1)
    # tronco: distância até a coluna (pelve -> pescoço), um pouco favorecido
    col = dist_seg(X, np.array([0, -0.5, 0.0]), J["neck"]) * 0.55
    # abaixo da virilha (linha do meio até a junta do quadril) não é tronco: é perna
    col = np.where(X[:, 1] > 0.2 + 0.85 * np.abs(X[:, 0]), col, np.inf)
    dist = np.concatenate([dist, col[:, None]], 1)
    dono = dist.argmin(1)
    # braço/coxa colados ao tronco pelo lado errado: lado do corpo decide
    W = np.zeros((len(X), len(nomes)))
    W[np.arange(len(X)), dono] = 1
    arestas = M.vizinhos(len(X), I)
    W = M.suavizar(W, arestas, len(X), MISTURA)
    W /= W.sum(1, keepdims=True)

    saida = {}
    tipo = {"UpperArm": "braco", "LowerArm": "antebraco", "Hand": "mao", "UpperLeg": "coxa", "LowerLeg": "canela",
            "Foot": "pe"}
    for chave in ("magro", "normal", "forte", "grande"):
        Y = formas[chave][usados]
        P = np.zeros_like(Y)
        grande = chave == "grande"
        for j, nome in enumerate(nomes):
            if nome == "Torso":
                lx, fz = engrossar.get("Torso", (1.0, 1.0)) if grande else (1.0, 1.0)
                Q = tronco(Y, lx, fz)
            else:
                A, B, a, b, g = partes[nome]
                t = tipo[nome.replace("Right", "").replace("Left", "")]
                Q = osso(Y, A, B, a, b, g * (engrossar.get(t, 1.0) if grande else 1.0))
            P += W[:, j:j + 1] * Q
        saida[chave] = np.array([M.ponto(*p) for p in P])

    # parte R15 de cada ponto (para a malha e os ossos)
    altura = np.interp(X[:, 1], *zip(*TRONCO_ALTURA))
    parte = np.empty(len(X), dtype=object)
    for k in range(len(X)):
        nome = nomes[W[k].argmax()]
        if nome == "Torso":
            nome = "UpperTorso" if altura[k] >= 3.5 else "LowerTorso"
        parte[k] = nome
    # corte inclinado: na frente sai também a parte de baixo do queixo
    cabeca = X[:, 1] > CORTE_CABECA - 0.6 * np.clip(X[:, 2] - 0.9, 0, None)
    return dict(P0=saida["normal"], P1=saida["forte"], Pmagro=saida["magro"], Pgrande=saida["grande"], I=I, parte=parte,
                cabeca=cabeca, X=X)
