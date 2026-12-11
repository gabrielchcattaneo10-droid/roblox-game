"""Recorta um modelo 3D de personagem musculoso (.glb, em pé, braços para baixo, olhando para +Z) nas regiões
dos grupos musculares, já encaixadas no corpo "Man" do Roblox.

Cada região é um pedaço da pele esculpida do modelo (peitoral, costas, abdômen, glúteos; e por lado: ombros,
bíceps, tríceps, antebraços, quadríceps, posteriores, panturrilhas). No meio do caminho (50%) os pedaços juntos
formam a pele inteira do modelo; cada um cresce com o seu grupo. Cabeça, mãos, pés e a frente do quadril ficam
de fora (aparece o corpo normal).

Gera (igual ao regioes.py, então o jogo não muda):
  assets/musculos.glb                -> as malhas, para o Import 3D (ServerStorage > ModelosMusculos)
  src/shared/MusculosMalhas.luau     -> onde cada malha fica e o tamanho dela

Uso (precisa de numpy):  python -I tools/musculos/recortar.py modelo.glb [prefixo_das_previas]
"""
import json
import os
import struct
import sys
import zlib

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import musculos as base  # noqa: E402  (medidas do corpo "Man")
import regioes  # noqa: E402  (escrever o .glb e o .luau)

ALTURA = 5.25  # altura do modelo em studs (ele vem com altura 1)
CHAO = -3.01  # y da sola do pé do "Man", em relação à HumanoidRootPart
MAX_TRIS = 19000
# limites entre as regiões, no espaço da parte do corpo (y para cima, z para TRÁS)
# Marcos do modelo (studs, em relação à HumanoidRootPart, depois de posto no lugar), medidos nas vistas dele.
# Para outro modelo, meça de novo (as prévias com o prefixo ajudam).
M = dict(
    braco_x=0.98,  # |x| acima disso é braço
    ombro_x=0.88, ombro_y=0.55,  # a "tampa" do ombro entra mais para dentro
    cabeca_x=0.6, pescoco_y=1.2,  # acima do pescoço (e perto do meio) é cabeça: fica de fora
    cintura_y=-0.92,  # embaixo disso é perna
    frente_z=0.02,  # no tronco: z menor (para a frente) é peitoral/abdômen
    peito_y=0.15,  # borda de baixo do peitoral
    gluteo_topo=-0.45, gluteo_baixo=-1.15,
    deltoide_y=0.5,  # no braço: acima disso é ombro
    braco_z=0.08,  # no braço: frente = bíceps, trás = tríceps
    cotovelo_y=0.0, punho_y=-0.62,  # abaixo do punho é mão: fica de fora
    joelho_y=-2.05, tornozelo_y=-2.5,  # abaixo do tornozelo é pé: fica de fora
    coxa_z=0.05,  # na coxa: frente = quadríceps, trás = posteriores
)


def ler_glb(caminho):
    d = open(caminho, "rb").read()
    n, _ = struct.unpack("<II", d[12:20])
    j = json.loads(d[20:20 + n])
    off = 20 + n
    bn, _ = struct.unpack("<II", d[off:off + 8])
    B = d[off + 8:off + 8 + bn]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        tipo = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        arr = np.frombuffer(B, tipo, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        return arr.reshape(-1, k) if k > 1 else arr

    Vs, Ts, base_i = [], [], 0
    for malha in j["meshes"]:
        for p in malha["primitives"]:
            V = acc(p["attributes"]["POSITION"]).astype(float)
            T = acc(p["indices"]).reshape(-1, 3).astype(np.int64) if "indices" in p else np.arange(len(V)).reshape(-1, 3)
            Vs.append(V)
            Ts.append(T + base_i)
            base_i += len(V)
    return np.concatenate(Vs), np.concatenate(Ts)


def soldar(V, T, tol=1e-6):
    """Junta vértices repetidos (o modelo vem com a malha separada nas costuras do UV)."""
    chave = np.round(V / tol).astype(np.int64)
    _, unico, inv = np.unique(chave, axis=0, return_index=True, return_inverse=True)
    return V[unico], inv.reshape(-1)[T]


def simplificar(V, T, max_tris):
    """Agrupa os vértices numa grade (cada célula vira um vértice): menos triângulos e faces retas (facetado)."""
    passo = 0.01
    while True:
        cel = np.floor(V / passo).astype(np.int64)
        _, inv = np.unique(cel, axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        soma = np.zeros((inv.max() + 1, 3))
        np.add.at(soma, inv, V)
        cont = np.bincount(inv)
        Vn = soma / cont[:, None]
        Tn = inv[T]
        ok = (Tn[:, 0] != Tn[:, 1]) & (Tn[:, 1] != Tn[:, 2]) & (Tn[:, 0] != Tn[:, 2])
        Tn = Tn[ok]
        if len(Tn) <= max_tris:
            usados, novo = np.unique(Tn, return_inverse=True)
            return Vn[usados], novo.reshape(-1, 3), passo
        passo *= 1.15


FOLGA = 0.02  # distância mínima da pele do modelo até a pele do corpo "Man" (senão ela some dentro dele)
# quanto cada parte do modelo é ampliada (largura, profundidade) a partir do eixo dela: o modelo é quase do
# tamanho do "Man" em vários lugares (posterior da coxa, lombar, antebraço) e sumiria dentro dele
AMPLIAR = {"UpperTorso": (1.0, 1.22), "LowerTorso": (1.0, 1.55), "UpperArm": (1.15, 1.15), "LowerArm": (1.2, 1.2),
           "UpperLeg": (1.18, 1.18), "LowerLeg": (1.22, 1.22)}
# eixos que podem ser ampliados: no tronco só a profundidade (a cintura não alarga)
EIXOS_AMPLIAR = {"UpperTorso": (0, 1), "LowerTorso": (0, 1)}


def corpo_dist(P):
    """Distância até o corpo "Man" (união das partes como caixas arredondadas, um pouco menores que a malha)."""
    d = np.full(len(P), np.inf)
    for nome, (tam, centro) in base.CORPO.items():
        meio = np.asarray(tam) * 0.94 / 2
        r = min(0.15, meio.min() * 0.9)
        q = np.abs(P - np.asarray(centro)) - (meio - r)
        d = np.minimum(d, np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0) - r)
    return d


def afastar_do_corpo(P):
    """Empurra para fora (pelo gradiente da distância) os pontos que estão dentro ou rentes ao corpo."""
    P = P.copy()
    for _ in range(3):
        d = corpo_dist(P)
        m = d < FOLGA
        if not m.any():
            break
        Q = P[m]
        e = 1e-3
        g = np.stack([(corpo_dist(Q + e * np.eye(3)[i]) - corpo_dist(Q - e * np.eye(3)[i])) / (2 * e) for i in range(3)], 1)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        P[m] = Q + g * (FOLGA - d[m])[:, None]
    return P


def encaixe(Pp, Np, nome_parte, parte):
    """Transformação da parte do modelo para a do "Man": centraliza (em x e z) e amplia até a superfície de fora
    (a que olha para longe do eixo da parte) ficar por fora do corpo. Pp/Np = vértices e normais da parte."""
    tam, centro = base.CORPO[nome_parte]
    lo, hi = np.percentile(Pp, 3, axis=0), np.percentile(Pp, 97, axis=0)  # sem as pontas soltas
    meio = (lo + hi) / 2
    desloca = np.array([centro[0] - meio[0], 0, centro[2] - meio[2]])
    if parte in base.SEM_LADO:
        # no tronco o modelo já está centrado; o quadril só tem os glúteos (atrás), então centralizar puxaria eles
        # para dentro do corpo: amplia a partir do centro da parte, sem mover
        meio, desloca = np.asarray(centro, float), np.zeros(3)
    kx, kz = AMPLIAR[parte]
    kk = np.array([kx, 1.0, kz])
    return (lambda Q, kk=kk: (Q - meio) * kk + meio + desloca), kk, desloca


def caixa_dist(P, tam, centro):
    q = np.abs(P - np.asarray(centro)) - np.asarray(tam) / 2
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0)


def moldar(R, NR, S, NS):
    """Deforma a pele R do modelo (normais NR) até a forma grande dela assentar na casca S (normais NS), sem
    perder o detalhe: calcula, numa amostra da forma LISA de R, quanto falta até a casca (o ponto da casca mais
    perto que olha para o mesmo lado), suaviza esse deslocamento e aplica em todos os vértices."""
    from scipy.spatial import cKDTree
    rng = np.random.default_rng(2)
    am = rng.choice(len(R), min(6000, len(R)), replace=False)
    arv_r = cKDTree(R[am])
    _, viz = arv_r.query(R[am], k=min(48, len(am)))
    liso = R[am][viz].mean(axis=1)  # forma lisa na amostra (sem os sulcos e calombos)
    n_am = NR[am]
    arv_s = cKDTree(S)
    _, cand = arv_s.query(liso, k=24)
    ok = np.einsum("ijk,ik->ij", NS[cand], n_am) > 0.2  # o lado de fora da casca, não a tampa de dentro
    primeiro = np.where(ok.any(axis=1), ok.argmax(axis=1), 0)
    alvo = S[cand[np.arange(len(am)), primeiro]]
    D = alvo - liso
    # suaviza o deslocamento (vira uma deformação lenta: o detalhe do modelo fica igual)
    _, viz2 = arv_r.query(R[am], k=min(32, len(am)))
    for _ in range(3):
        D = D[viz2].mean(axis=1)
    def desloc(X):
        d, idx = arv_r.query(X, k=8)
        peso = 1 / np.maximum(d, 1e-4)
        return (D[idx] * peso[..., None]).sum(axis=1) / peso.sum(axis=1)[:, None]

    moldar.desloc = desloc  # o mesmo deslocamento, para outros pontos (o volume por baixo da pele)
    return R + desloc(R)


def recortar(caminho, cascas=None):
    """cascas: {grupo: (vértices, normais)} no espaço do corpo (lado direito nos membros): a pele do modelo é
    moldada nelas (posição e tamanho certos). Sem cascas, encaixa ampliando cada parte."""
    V, T = ler_glb(caminho)
    V, T = soldar(V, T)
    # olhava para +Z -> o Roblox olha para -Z (gira 180° no Y); altura 1 -> studs, pé no chão do "Man"
    P = V * [-ALTURA, ALTURA, -ALTURA]
    P[:, 1] += CHAO - P[:, 1].min()
    C = P[T].mean(axis=1)  # centro de cada triângulo
    # normal de cada vértice (média das faces em volta, pesada pela área)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    N = np.zeros_like(P)
    for c in range(3):
        np.add.at(N, T[:, c], fn)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)

    # divide pelos marcos do próprio modelo (em studs, já no lugar do corpo): cada região vai para a parte do
    # corpo "Man" equivalente (as articulações dos dois quase coincidem: cotovelo, punho, joelho)
    x, y, z = C[:, 0], C[:, 1], C[:, 2]
    ax = np.abs(x)
    grupo = np.full(len(T), "", dtype=object)
    braco = (ax > M["braco_x"]) | ((ax > M["ombro_x"]) & (y > M["ombro_y"]))
    tronco = ~braco & (y > M["cintura_y"]) & (y < M["pescoco_y"] + (ax > M["cabeca_x"]) * 0.4)
    # tronco: costas atrás; na frente, peitoral em cima e abdômen embaixo
    grupo[tronco & (z > M["frente_z"])] = "Costas"
    grupo[tronco & (z <= M["frente_z"]) & (y >= M["peito_y"])] = "Peitoral"
    grupo[tronco & (z <= M["frente_z"]) & (y < M["peito_y"])] = "Abdomen"
    # glúteos: atrás, entre a lombar e o começo da coxa
    glut = ~braco & (z > 0) & (y <= M["gluteo_topo"]) & (y > M["gluteo_baixo"])
    grupo[glut] = "Gluteos"
    perna = ~braco & ~glut & (y <= M["cintura_y"]) & (y > M["tornozelo_y"])
    # braços e pernas: só o lado direito (x > 0); o esquerdo é o espelho dele
    d = x > 0
    sup = braco & d & (y > M["cotovelo_y"])
    grupo[sup & (y >= M["deltoide_y"])] = "Ombros"
    grupo[sup & (y < M["deltoide_y"]) & (z <= M["braco_z"])] = "Biceps"
    grupo[sup & (y < M["deltoide_y"]) & (z > M["braco_z"])] = "Triceps"
    grupo[braco & d & (y <= M["cotovelo_y"]) & (y > M["punho_y"])] = "Antebracos"
    coxa = perna & d & (y > M["joelho_y"])
    grupo[coxa & (z <= M["coxa_z"])] = "Quadriceps"
    grupo[coxa & (z > M["coxa_z"])] = "Posteriores"
    grupo[perna & d & (y <= M["joelho_y"])] = "Panturrilhas"

    recortar.ultimo = (P, T, N, grupo)
    PARTE_DO_GRUPO = {
        "Peitoral": "UpperTorso", "Costas": "UpperTorso", "Abdomen": "UpperTorso", "Gluteos": "LowerTorso",
        "Ombros": "UpperArm", "Biceps": "UpperArm", "Triceps": "UpperArm", "Antebracos": "LowerArm",
        "Quadriceps": "UpperLeg", "Posteriores": "UpperLeg", "Panturrilhas": "LowerLeg",
    }
    # uma transformação por parte do corpo, calculada com todas as regiões dela juntas (as emendas batem)
    encaixes = {}
    for p in set(PARTE_DO_GRUPO.values()):
        nome_parte = p if p in base.SEM_LADO else "Right" + p
        do_grupo = np.isin(grupo, [g for g, q in PARTE_DO_GRUPO.items() if q == p])
        vs = np.unique(T[do_grupo])
        encaixes[nome_parte] = encaixe(P[vs], N[vs], nome_parte, p)
    regs = []
    for g, p in PARTE_DO_GRUPO.items():
        lado = p not in base.SEM_LADO
        nome_parte = ("Right" + p) if lado else p
        sel = grupo == g
        Tg = T[sel]
        usados, novo = np.unique(Tg, return_inverse=True)
        pc = np.array(base.CORPO[nome_parte][1])
        transf, k, desloca = encaixes[nome_parte]
        if cascas is not None:
            Sv, Sn = cascas[g]
            Vg = moldar(P[usados], N[usados], Sv, Sn) - pc
        else:
            Vg = afastar_do_corpo(transf(P[usados])) - pc
        Tg = novo.reshape(-1, 3)
        Vg, Tg, passo = simplificar(Vg, Tg, MAX_TRIS)
        lo, hi = Vg.min(axis=0), Vg.max(axis=0)
        meio = (lo + hi) / 2
        regs.append((g, p, lado, meio, hi - lo, Vg - meio, Tg))
        print(f"{g:13s} {nome_parte:14s} {sel.sum():7d} -> {len(Tg):6d} triângulos (célula {passo:.3f}, ampliada {k[0]:.2f}/{k[2]:.2f}, deslocada {desloca[0]:+.2f}/{desloca[2]:+.2f})")
    return regs


PROFUNDIDADE = 0.3  # quanto de "carne" do modelo vai por baixo da pele em cada volume
PASSO_VOL = 0.018


def volumes(caminho, cascas):
    """Um volume FECHADO por região: o pedaço sólido do modelo (a pele dele e PROFUNDIDADE de carne por baixo,
    cortado na divisa com as regiões vizinhas), deformado devagar até assentar na casca da região (a posição e
    o tamanho certos, das formas do config). A face de fora é a pele do modelo, com todo o detalhe."""
    from scipy.spatial import cKDTree
    import regioes as rg
    recortar(caminho)  # só para dividir o modelo nas regiões
    P, T, N, grupo = recortar.ultimo
    # região de cada vértice (a do triângulo dele; vértice de divisa fica com a última)
    rot = np.full(len(P), "", dtype=object)
    for c in range(3):
        rot[T[:, c]] = grupo
    arvore = cKDTree(P)
    PARTE_DO_GRUPO = {
        "Peitoral": "UpperTorso", "Costas": "UpperTorso", "Abdomen": "UpperTorso", "Gluteos": "LowerTorso",
        "Ombros": "UpperArm", "Biceps": "UpperArm", "Triceps": "UpperArm", "Antebracos": "LowerArm",
        "Quadriceps": "UpperLeg", "Posteriores": "UpperLeg", "Panturrilhas": "LowerLeg",
    }
    regs = []
    for g, p in PARTE_DO_GRUPO.items():
        lado = p not in base.SEM_LADO
        pc = np.array(base.CORPO[("Right" + p) if lado else p][1])
        mv = rot == g
        lo, hi = P[mv].min(axis=0) - 0.06, P[mv].max(axis=0) + 0.06
        n = np.ceil((hi - lo) / PASSO_VOL).astype(int) + 1
        eixos = [lo[i] + np.arange(n[i]) * PASSO_VOL for i in range(3)]
        X, Y, Z = np.meshgrid(*eixos, indexing="ij")
        G = np.stack([X.ravel(), Y.ravel(), Z.ravel()], axis=1)
        d, i = arvore.query(G)
        lado_pele = np.einsum("ij,ij->i", G - P[i], N[i])  # < 0: dentro do modelo
        F = np.maximum(lado_pele, d - PROFUNDIDADE)
        F = np.where(rot[i] == g, F, np.maximum(d, 0.005))  # fora da região: vazio (corta na divisa)
        V, Q = rg.surface_nets(F.reshape(n), lo, PASSO_VOL)
        Tv = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
        # assenta na casca: o deslocamento suave calculado com a pele da região vale para o volume todo
        usados = np.where(mv)[0]
        Sv, Sn = cascas[g]
        moldar(P[usados], N[usados], Sv, Sn)
        V = V + moldar.desloc(V) - pc
        V, Tv, passo = simplificar(V, Tv, MAX_TRIS)
        a, b, c = V[Tv[:, 0]], V[Tv[:, 1]], V[Tv[:, 2]]
        if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:
            Tv = Tv[:, ::-1]
        lo2, hi2 = V.min(axis=0), V.max(axis=0)
        meio = (lo2 + hi2) / 2
        regs.append((g, p, lado, meio, hi2 - lo2, V - meio, Tv))
        print(f"{g:13s} volume {len(Tv):6d} triângulos (célula {passo:.3f})")
    return regs


def previas(regs, prefixo):
    """Prévia rápida (cada triângulo pintado como um ponto, sombreado)."""
    tris_cor = []
    cores = {}
    for i, (g, parte, lado, c, _t, Vg, Tg) in enumerate(regs):
        cor = np.array([(234, 184, 146), (215, 160, 125)][i % 2], float)
        for nome_lado, sx in ([("Right", 1), ("Left", -1)] if lado else [("", 1)]):
            pc = np.array(base.CORPO[nome_lado + parte][1])
            W = (Vg + c) * [sx, 1, 1] + pc
            tris_cor.append((W[Tg if sx > 0 else Tg[:, ::-1]], cor))
        cores[g] = cor
    for vista, M in (("frente", [[-1, 0, 0], [0, 1, 0], [0, 0, -1]]), ("costas", [[1, 0, 0], [0, 1, 0], [0, 0, 1]]),
                     ("lado", [[0, 0, -1], [0, 1, 0], [-1, 0, 0]])):
        M = np.array(M, float)
        Wd, Hd, esc = 600, 900, 150
        img = np.zeros((Hd, Wd, 3), np.uint8)
        img[:] = (40, 44, 52)
        tudo_c, tudo_z, tudo_s, tudo_cor = [], [], [], []
        for tri, cor in tris_cor:
            Q = tri @ M.T
            n = np.cross(Q[:, 1] - Q[:, 0], Q[:, 2] - Q[:, 0])
            n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
            ok = n[:, 2] > 0
            Qk = Q[ok]
            # o centro e pontos entre o centro e cada canto (cobre o triângulo inteiro, sem furos na prévia)
            cc = np.concatenate([Qk.mean(axis=1)] + [(Qk.mean(axis=1) + Qk[:, j]) / 2 for j in range(3)])
            sh = np.tile(np.clip(n[ok] @ np.array([0.35, 0.5, 0.79]), 0, 1) * 0.7 + 0.3, 4)
            tudo_c.append(cc)
            tudo_s.append(sh)
            tudo_cor.append(np.repeat(cor[None], len(cc), 0))
        cc = np.concatenate(tudo_c)
        sh = np.concatenate(tudo_s)
        cor = np.concatenate(tudo_cor)
        o = np.argsort(cc[:, 2])
        xs = (Wd / 2 + cc[o, 0] * esc).astype(int)
        ys = (Hd * 0.42 - cc[o, 1] * esc).astype(int)
        px = (sh[o, None] * cor[o]).clip(0, 255).astype(np.uint8)
        for dx in (0, 1, 2):
            for dy in (0, 1, 2):
                m = (xs + dx >= 0) & (xs + dx < Wd) & (ys + dy >= 0) & (ys + dy < Hd)
                img[ys[m] + dy, xs[m] + dx] = px[m]
        cru = b"".join(b"\0" + img[y].tobytes() for y in range(Hd))

        def bl(t, x):
            return struct.pack(">I", len(x)) + t + x + struct.pack(">I", zlib.crc32(t + x) & 0xFFFFFFFF)
        caminho = f"{prefixo}_{vista}.png"
        open(caminho, "wb").write(b"\x89PNG\r\n\x1a\n" + bl(b"IHDR", struct.pack(">IIBBBBB", Wd, Hd, 8, 2, 0, 0, 0)) + bl(b"IDAT", zlib.compress(cru)) + bl(b"IEND", b""))
        print(caminho)


def cascas_das_regioes():
    """As malhas de regioes.py (formas do config, posições certas) como cascas, no espaço do corpo."""
    import detalhe
    regioes.FIBRA = 0.0
    regioes.CALOMBOS_POR_AREA = 0
    saida = {}
    for g, parte, lado, meio, _t, V, T in regioes.regioes():
        pc = np.array(base.CORPO[("Right" + parte) if lado else parte][1])
        W = V + meio + pc
        saida[g] = (W, detalhe.normais(W, T))
    return saida


if __name__ == "__main__":
    # python -I recortar.py modelo.glb [prefixo]   -> volumes do modelo assentados nas formas do config
    regs = volumes(sys.argv[1], cascas_das_regioes())
    regioes.escrever_glb(regs)
    regioes.escrever_luau(regs)
    if len(sys.argv) > 2:
        previas(regs, sys.argv[2])
