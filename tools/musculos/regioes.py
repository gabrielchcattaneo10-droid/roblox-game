"""Uma malha CONTÍNUA por região muscular (grupo), com as divisões anatômicas esculpidas na própria superfície.

As cabeças de músculo de cada grupo (as "formas" em src/shared/MusculosConfig.luau) viram um campo de distância
(SDF): a união lisa delas dá uma superfície só, sem peças soltas; onde duas cabeças se encontram fica um sulco
(a separação anatômica), e por cima vêm fibras leves no sentido de cada cabeça. Como o relevo é da própria malha,
ele gira, dobra e cresce junto com ela (não é uma imagem por cima).

Gera:
  assets/musculos.glb                -> as malhas, para o Import 3D (ServerStorage > ModelosMusculos)
  src/shared/MusculosMalhas.luau     -> onde cada malha fica e o tamanho dela (o jogo lê daqui)

Uso (precisa de numpy):  python -I tools/musculos/regioes.py [prefixo_das_previas]
"""
import json
import os
import re
import struct
import sys

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
sys.path.insert(0, os.path.join(RAIZ, "tools", "tronco"))
sys.path.insert(0, AQUI)
from sdf import surface_nets  # noqa: E402
import musculos as base  # noqa: E402  (corpo "Man", giro do Roblox, renderizador de prévia)

CONFIG = os.path.join(RAIZ, "src", "shared", "MusculosConfig.luau")
SAIDA_GLB = os.path.join(RAIZ, "assets", "musculos.glb")
SAIDA_LUAU = os.path.join(RAIZ, "src", "shared", "MusculosMalhas.luau")

PASSO = 0.032  # tamanho da célula da grade (studs): grande o bastante para a malha ficar facetada (como as referências)
MAX_TRIS = 19000  # o Roblox aceita até 20 mil por malha
K_UNIAO = 0.035  # quanto as cabeças se fundem (pequeno = sulco marcado entre elas)
SULCO = 0.09  # fundura extra do sulco onde duas cabeças se encontram (a definição entre os músculos)
SULCO_LARGURA = 0.022
# formato de cada cabeça (em vez de elipsoide redondo):
PONTA = 0.7  # perfil ao longo do músculo: 0,5 = oval; maior = barriga cheia e pontas afinando (fusiforme)
QUINA = 3.2  # seção transversal: 2 = círculo; maior = faces mais retas (aparência esculpida, menos redonda)
# formatos próprios (pelo começo do nome): gomos do abdômen em "almofada" quadrada, glúteo cheio
FORMATO = {"Abdomen": (0.25, 3.4), "Gluteo": (0.55, 2.2), "Serratil": (0.35, 3.2), "Digitacao": (0.35, 3.2),
           "Lombar": (0.3, 3.0), "Sartorio": (0.4, 2.6)}
# calombos: formas menores de tamanhos diferentes na superfície dos músculos grandes (como nas esculturas das
# referências, que não têm nenhuma área lisa grande). Não entram nas formas pequenas nem nos gomos.
CALOMBOS_POR_AREA = 10  # quantos por stud² da cabeça (vista de fora)
CALOMBO_TAM = (0.12, 0.22)  # raio do calombo (studs), na largura; no comprimento do músculo é 1,4 a 2 vezes
CALOMBO_ALTURA = (0.035, 0.06)  # quanto ele levanta a pele (baixo: uma elevação, não uma bola)
SEM_CALOMBOS = ("Abdomen", "Serratil", "Digitacao", "Lombar", "Sartorio")
# partes onde a separação entre as cabeças é mais marcada
SULCO_EXTRA = {"UpperLeg": 1.5, "LowerLeg": 1.4, "UpperArm": 1.2, "LowerArm": 1.2}
# "trincado": dentro de cada cabeça, divisórias finas e fundas no sentido das fibras (repartem a cabeça em
# placas, como no abdômen trincado). DIVISOES = em quantas placas (pelo começo do nome); 1 = sem divisória
FIBRA = 0.02  # fundura das divisórias
FIO = 5  # quanto maior, mais fina a divisória
DIVISOES = {
    "Peitoral": 4, "Dorsal": 4, "Trapezio": 3, "Redondo": 2, "Deltoide": 3, "Triceps": 2, "Biceps": 2,
    "Braquiorradial": 2, "Flexores": 3, "Extensores": 3, "Obliquo": 3, "Vasto": 3, "Reto": 2, "Adutores": 3,
    "BicepsFemoral": 2, "Semitendinoso": 2, "Gastrocnemio": 2, "Soleo": 3, "Tibial": 2, "Gluteo": 2, "Eretor": 2,
}
CALOMBO = 0.008  # ondulação esculpida
FUNDO = 0.22  # o que fica mais fundo que isso dentro da parte do corpo é cortado (não aparece, só gasta triângulo)


def ler_grupos():
    """{grupo: [cabeças]} na ordem do config."""
    num = r"(-?[\d.]+)"
    v3 = rf"V\({num}, {num}, {num}\)"
    padrao = re.compile(rf'M\("(\w+)", "(\w+)", (true|false), {v3}, {v3}(?:, \{{ {num}, {num}, {num} \}})?\)')
    grupos, atual = {}, None
    for linha in open(CONFIG, encoding="utf-8"):
        m = re.search(r'\bid = "(\w+)"', linha)
        if m:
            atual = m.group(1)
            grupos[atual] = []
        m = padrao.search(linha)
        if m and atual:
            g = m.groups()
            grupos[atual].append(dict(
                nome=g[0], parte=g[1], simetrico=g[2] == "true",
                pos=np.array([float(x) for x in g[3:6]]), tam=np.array([float(x) for x in g[6:9]]),
                giro=tuple(float(x) if x else 0.0 for x in g[9:12]),
            ))
    return grupos


def cabeca(L, raio, ponta=PONTA, quina=QUINA):
    """Distância aproximada até uma cabeça de músculo: fusiforme ao longo do eixo mais comprido, com a seção
    um pouco quadrada. L = pontos no espaço da cabeça, raio = meias-medidas."""
    eixo = int(np.argmax(raio))
    a, b = [i for i in range(3) if i != eixo]
    t = L[:, eixo] / raio[eixo]
    w = np.clip(1 - t * t, 0, 1) ** ponta  # largura da seção nesse ponto do comprimento
    g = (np.abs(L[:, a] / raio[a]) ** quina + np.abs(L[:, b] / raio[b]) ** quina) ** (1 / quina)
    menor = min(raio[a], raio[b])
    lado = (g - np.maximum(w, 1e-3)) * menor
    ponta = (np.abs(t) - 1) * raio[eixo]
    return np.maximum(lado, ponta)


def caixa_sdf(P, centro, meio):
    q = np.abs(P - centro) - meio
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0)


def calombos(c, R, rng):
    """Cabeças pequenas na face de fora da cabeça c (a que não está virada para o centro da parte)."""
    if c["nome"].startswith(SEM_CALOMBOS):
        return []
    raio = c["tam"] / 2
    ordem = np.argsort(raio)
    area = 4 * raio[ordem[2]] * raio[ordem[1]]
    n = int(round(CALOMBOS_POR_AREA * area))
    fora = -(c["pos"] @ R)  # o centro da parte, no espaço da cabeça
    fora = -fora / max(np.linalg.norm(fora), 1e-6)
    saida = []
    for i in range(n):
        d = rng.normal(size=3)
        d /= np.linalg.norm(d)
        if d @ fora < 0.15:
            d = d - 1.3 * (d @ fora) * fora + 0.3 * fora
            d /= np.linalg.norm(d)
        r = rng.uniform(*CALOMBO_TAM)
        alongado = np.array([r, r, r])
        alongado[ordem[2]] *= rng.uniform(1.4, 2.0)  # alongado no sentido do músculo
        local = d * raio  # na superfície da cabeça
        saida.append((c["pos"] + R @ local, R, alongado, rng.uniform(*CALOMBO_ALTURA)))
    return saida


def cabecas_da_regiao(cabecas, parte, semente=0):
    """(cabeças, calombos) no espaço da parte. Em parte com lado (braço/perna) só o lado direito; no tronco os
    dois lados."""
    lista, bumps = [], []
    rng = np.random.default_rng(semente + 99)
    for c in cabecas:
        R = np.array(base.mat_giro(*c["giro"]))
        extras = calombos(c, R, rng)
        lista.append((c["pos"], R, c["tam"] / 2, c["nome"]))
        bumps += extras
        if c["simetrico"] and parte in base.SEM_LADO:
            S = np.diag([-1.0, 1.0, 1.0])
            for pos, Re, raio, h in extras:
                bumps.append((pos * [-1, 1, 1], S @ Re @ S, raio, h))
        if c["simetrico"] and parte in base.SEM_LADO:
            S = np.diag([-1.0, 1.0, 1.0])
            lista.append((c["pos"] * [-1, 1, 1], S @ R @ S, c["tam"] / 2, c["nome"] + "_E"))
    return lista, bumps


def campo(P, cabecas, bumps, parte_box, semente, sulco=SULCO):
    """SDF da região nos pontos P (N x 3)."""
    D, FIB = [], []
    rng = np.random.default_rng(semente)
    for pos, R, raio, nome in cabecas:
        L = (P - pos) @ R  # ponto no espaço da cabeça
        forma = next((v for k, v in FORMATO.items() if nome.startswith(k)), (PONTA, QUINA))
        D.append(cabeca(L, raio, *forma))
        # divisórias ao longo do eixo mais comprido, repartindo a largura da cabeça em placas
        eixo = int(np.argmax(raio))
        a, b = [i for i in range(3) if i != eixo]
        larg = a if raio[a] >= raio[b] else b
        n = 1 if "_c" in nome else next((v for k, v in DIVISOES.items() if nome.startswith(k)), 1)
        if n > 1:
            u = L[:, larg] / raio[larg]
            treme = 0.06 * np.sin(L[:, eixo] / raio[eixo] * 2.5 + rng.uniform(0, 6.28))
            FIB.append((1 - np.abs(np.sin(np.pi * n * (u + treme + 1) / 2))) ** FIO)
        else:
            FIB.append(np.zeros(P.shape[0]))
    D = np.stack(D)  # cabeças x N
    FIB = np.stack(FIB)
    # união lisa de todas (smooth min exponencial)
    f = -K_UNIAO * np.log(np.sum(np.exp(-D / K_UNIAO), axis=0))
    # sulco entre as duas cabeças mais próximas (a divisão anatômica)
    if len(cabecas) > 1:
        ordem = np.sort(D, axis=0)
        dif = ordem[1] - ordem[0]
        perto = np.exp(-(ordem[0] / 0.1) ** 2)
        f += sulco * np.exp(-(dif / SULCO_LARGURA) ** 2) * perto
    # fibras da cabeça mais próxima e ondulação esculpida, só perto da pele
    mais_perto = np.argmin(D, axis=0)
    fib = FIB[mais_perto, np.arange(P.shape[0])]
    perto = np.exp(-(f / 0.06) ** 2)
    ond = sum(np.sin(P @ rng.normal(size=3) * 9 + rng.uniform(0, 6.28)) for _ in range(4)) / 4
    f += (FIBRA * fib + CALOMBO * ond) * perto
    # corta o que fica fundo dentro da parte do corpo
    centro, meio = parte_box
    # calombos: elevações baixas (gaussianas) na pele
    for c, R, raio, h in bumps:
        q = ((P - c) @ R) / raio
        f -= h * np.exp(-np.einsum("ij,ij->i", q, q)) * perto
    f = np.maximum(f, -(caixa_sdf(P, centro, meio) + FUNDO))
    return f


PELE_SOBRA = 0.08  # com pele: a forma das cabeças cresce isso, para a pele do modelo ser a face de fora
PELE_ALCANCE = (0.1, 0.2)  # até onde (da pele) ela manda; daí em diante volta a forma das cabeças
PASSO_PELE = 0.018  # grade fina (o detalhe da pele precisa), depois a malha é simplificada


def esculpir_regiao(regiao, parte_box, semente, sulco=SULCO, pele=None):
    """pele: (vértices, normais) da pele do modelo já assentada nesta região (no espaço da parte). Ela vira a
    face de fora do volume (com todo o detalhe do modelo); onde não tem pele fica a forma das cabeças."""
    cabecas, bumps = regiao
    mn = np.min([pos - np.abs(R) @ raio for pos, R, raio, _ in cabecas], axis=0) - 0.08
    mx = np.max([pos + np.abs(R) @ raio for pos, R, raio, _ in cabecas], axis=0) + 0.08
    if pele is not None:
        from scipy.spatial import cKDTree
        import recortar
        Vp, Np = pele
        mn = np.minimum(mn, Vp.min(axis=0) - 0.05)
        mx = np.maximum(mx, Vp.max(axis=0) + 0.05)
        n = np.ceil((mx - mn) / PASSO_PELE).astype(int) + 1
        g = [mn[i] + np.arange(n[i]) * PASSO_PELE for i in range(3)]
        X, Y, Z = np.meshgrid(*g, indexing="ij")
        P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], axis=1)
        F = campo(P, cabecas, bumps, parte_box, semente, sulco) - PELE_SOBRA
        d, i = cKDTree(Vp).query(P)
        lado = np.einsum("ij,ij->i", P - Vp[i], Np[i])  # < 0: por baixo da pele
        w = np.clip((d - PELE_ALCANCE[0]) / (PELE_ALCANCE[1] - PELE_ALCANCE[0]), 0, 1)
        F = np.maximum(F, lado * (1 - w) - w)
        V, Q = surface_nets(F.reshape(n), mn, PASSO_PELE)
        T = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
        V, T, passo = recortar.simplificar(V, T, MAX_TRIS)
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
        if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:
            T = T[:, ::-1]
        return V, T, passo
    passo = PASSO
    while True:
        n = np.ceil((mx - mn) / passo).astype(int) + 1
        g = [mn[i] + np.arange(n[i]) * passo for i in range(3)]
        X, Y, Z = np.meshgrid(*g, indexing="ij")
        P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], axis=1)
        F = campo(P, cabecas, bumps, parte_box, semente, sulco).reshape(n)
        V, Q = surface_nets(F, mn, passo)
        if len(Q) * 2 <= MAX_TRIS:
            break
        passo *= 1.12
    T = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
    # o sentido dos triângulos: para fora (volume positivo)
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:
        T = T[:, ::-1]
    return V, T, passo


def regioes(relevo=None, peles=None):
    """[(nome da malha, parte, simétrico, centro (na parte), tamanho, vértices centrados, triângulos)].
    relevo: um detalhe.Relevo (o relevo de um modelo de referência vai para a superfície das malhas)."""
    saida = []
    for k, (grupo, cabecas) in enumerate(ler_grupos().items()):
        partes = {c["parte"] for c in cabecas}
        assert len(partes) == 1, f"{grupo}: cabeças em partes diferentes {partes}"
        parte = partes.pop()
        lado = parte not in base.SEM_LADO
        tam, centro = base.CORPO[("Right" + parte) if lado else parte]
        parte_box = (np.zeros(3), np.array(tam) * 0.86 / 2)  # o "Man" é arredondado: a caixa um pouco menor
        pele = peles.get(grupo) if peles else None
        V, T, passo = esculpir_regiao(cabecas_da_regiao(cabecas, parte, k), parte_box, k * 11 + 5, SULCO * SULCO_EXTRA.get(parte, 1), pele)
        if relevo is not None:
            V = relevo.aplicar(V, T, np.array(centro), FORCA_RELEVO)
        lo, hi = V.min(axis=0), V.max(axis=0)
        meio = (lo + hi) / 2
        saida.append((grupo, parte, lado, meio, hi - lo, V - meio, T))
        print(f"{grupo:13s} {parte:11s} {len(T):6d} triângulos (célula {passo:.3f})")
    return saida


def escrever_glb(regs):
    binario = bytearray()
    accessors, views, meshes, nodes = [], [], [], []

    def malha(nome, V, T):
        tri = V[T]  # sombreamento chapado: cada triângulo com a sua normal (facetado, como as referências)
        n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        pos = tri.reshape(-1, 3).astype("<f4")
        nor = np.repeat(n, 3, axis=0).astype("<f4")
        for arr, extra in ((pos, dict(min=pos.min(0).tolist(), max=pos.max(0).tolist())), (nor, {})):
            ini = len(binario)
            binario.extend(arr.tobytes())
            views.append(dict(buffer=0, byteOffset=ini, byteLength=arr.nbytes, target=34962))
            accessors.append(dict(bufferView=len(views) - 1, componentType=5126, count=len(arr), type="VEC3", **extra))
        meshes.append(dict(name=nome, primitives=[dict(attributes=dict(POSITION=len(accessors) - 2, NORMAL=len(accessors) - 1), material=0)]))
        nodes.append(dict(name=nome, mesh=len(meshes) - 1))

    for grupo, _parte, lado, _c, _t, V, T in regs:
        if lado:
            malha(grupo + "_D", V, T)
            malha(grupo + "_E", V * [-1, 1, 1], T[:, ::-1])
        else:
            malha(grupo, V, T)
    gltf = dict(
        asset=dict(version="2.0", generator="regioes.py"), scene=0,
        scenes=[dict(name="Musculos", nodes=list(range(len(nodes))))],
        nodes=nodes, meshes=meshes, accessors=accessors, bufferViews=views, buffers=[dict(byteLength=len(binario))],
        materials=[dict(name="Pele", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0, roughnessFactor=0.8))],
    )
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    binario.extend(b"\0" * ((4 - len(binario) % 4) % 4))
    with open(SAIDA_GLB, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binario)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(binario), 0x004E4942) + bytes(binario))
    print(f"{SAIDA_GLB}: {len(nodes)} malhas")


def escrever_luau(regs):
    def v(a):
        return "Vector3.new(" + ", ".join(f"{x:.4f}" for x in a) + ")"
    linhas = [
        "--!strict",
        "-- GERADO por tools/musculos/regioes.py (não edite à mão: mude as formas no MusculosConfig e gere de novo).",
        "-- Uma malha contínua por grupo: parte do corpo, centro (em relação ao centro da parte, lado direito) e",
        "-- tamanho no meio do caminho (50%). As malhas ficam em ServerStorage > ModelosMusculos com o nome do grupo",
        "-- (\"_D\" / \"_E\" nos braços e pernas).",
        "return {",
    ]
    for grupo, parte, lado, c, t, _V, _T in regs:
        linhas.append(f'\t{grupo} = {{ parte = "{parte}", simetrico = {"true" if lado else "false"}, centro = {v(c)}, tamanho = {v(t)} }},')
    linhas.append("}")
    open(SAIDA_LUAU, "w", encoding="utf-8").write("\n".join(linhas) + "\n")
    print(SAIDA_LUAU)


def previas(regs, prefixo):
    corpo, mus = [], []
    for nome, (tam, centro) in base.CORPO.items():
        corpo += base.caixa(tuple(t * 0.86 for t in tam), centro)
    for _grupo, parte, lado, c, _t, V, T in regs:
        lados = [("Right", 1), ("Left", -1)] if lado else [("", 1)]
        for nome_lado, sx in lados:
            pc = np.array(base.CORPO[nome_lado + parte][1])
            W = (V + c) * [sx, 1, 1] + pc
            tris = W[T if sx > 0 else T[:, ::-1]]
            mus += [tuple(map(tuple, t)) for t in tris]
    for vista in ("frente", "costas", "lado"):
        img = base.render([(corpo, (200, 150, 118)), (mus, (234, 184, 146))], vista, largura=520, altura=700, escala=118.0)
        base.salvar_png(img, f"{prefixo}_{vista}.png")
        print(f"{prefixo}_{vista}.png")


FORCA_RELEVO = 1.3  # quanto do relevo do modelo de referência vai para as malhas

if __name__ == "__main__":
    # python -I regioes.py [--detalhe modelo.glb] [prefixo_das_previas]
    args = sys.argv[1:]
    relevo = None
    peles = None
    if args[:1] == ["--pele"]:
        # a pele do modelo (assentada nas formas do config por recortar.py) vira a face de fora de cada volume
        import detalhe
        import recortar
        FIBRA = 0.0
        CALOMBOS_POR_AREA = 0
        FUNDO = 0.12
        assentadas = recortar.recortar(args[1], recortar.cascas_das_regioes())
        peles = {}
        for g, _p, _l, meio, _t, Vg, Tg in assentadas:
            W = Vg + meio  # no espaço da parte
            peles[g] = (W, detalhe.normais(W, Tg))
        args = args[2:]
    if args[:1] == ["--detalhe"]:
        import detalhe
        relevo = detalhe.Relevo(args[1])
        args = args[2:]
        # o detalhe vem do modelo: sem as divisórias e calombos inventados, e com a malha mais fina por fora
        FIBRA = 0.0
        CALOMBOS_POR_AREA = 0
        FUNDO = 0.08
    regs = regioes(relevo, peles)
    escrever_glb(regs)
    escrever_luau(regs)
    if args:
        previas(regs, args[0])
