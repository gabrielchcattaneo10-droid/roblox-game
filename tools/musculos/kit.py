"""Malhas dos músculos a partir de um kit de músculos separados (.glb com um nó por músculo, nomes em inglês
com _L/_R, frente em -Z, em pé).

Cada músculo do kit vai para o grupo do jogo dele (GRUPO_DO_MUSCULO). Os músculos de uma mesma parte do corpo
recebem juntos uma transformação (escala por eixo + deslocamento) que leva a caixa deles para a caixa das malhas
antigas daquela parte (regioes.py, que estavam no lugar certo do corpo "Man"). Os membros usam só o lado
direito (o esquerdo é espelhado no jogo).

    python -I kit.py kit.glb [prefixo_das_previas]
"""
import json
import os
import re
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import musculos as base  # noqa: E402
import recortar  # noqa: E402
import regioes  # noqa: E402

GRUPO_DO_MUSCULO = [
    (r"Pectoralis", "Peitoral"),
    (r"Deltoid", "Ombros"),
    (r"Biceps_Brachii|Brachialis", "Biceps"),
    (r"Triceps", "Triceps"),
    (r"Forearm", "Antebracos"),
    (r"Latissimus|Teres|Trapezius|Erector", "Costas"),
    (r"Rectus_Abdominis|Oblique|Serratus", "Abdomen"),
    (r"Gluteus", "Gluteos"),
    (r"Rectus_Femoris|Vastus", "Quadriceps"),
    (r"Biceps_Femoris|Semitendinosus", "Posteriores"),
    (r"Gastrocnemius|Soleus", "Panturrilhas"),
]
PARTE_DO_GRUPO = {
    "Peitoral": "UpperTorso", "Costas": "UpperTorso", "Abdomen": "UpperTorso", "Gluteos": "LowerTorso",
    "Ombros": "UpperArm", "Biceps": "UpperArm", "Triceps": "UpperArm", "Antebracos": "LowerArm",
    "Quadriceps": "UpperLeg", "Posteriores": "UpperLeg", "Panturrilhas": "LowerLeg",
}


def ler_kit(caminho):
    """{nome do nó: (vértices, triângulos)} (o kit não tem transformações nos nós)."""
    b = open(caminho, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    binario = b[20 + n + 8:]
    saida = {}
    for nd in j["nodes"]:
        if nd.get("mesh") is None:
            continue
        assert not any(k in nd for k in ("matrix", "translation", "rotation", "scale")), nd["name"]
        p = j["meshes"][nd["mesh"]]["primitives"][0]

        def acc(i, tipo, k):
            a = j["accessors"][i]
            bv = j["bufferViews"][a["bufferView"]]
            o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
            return np.frombuffer(binario, tipo, a["count"] * k, o).reshape(-1, k)
        V = acc(p["attributes"]["POSITION"], np.float32, 3).astype(float)
        tipo = {5125: np.uint32, 5123: np.uint16}[j["accessors"][p["indices"]]["componentType"]]
        T = acc(p["indices"], tipo, 1).reshape(-1, 3).astype(int)
        saida[nd["name"]] = (V, T)
    return saida


def grupo_de(nome):
    for padrao, g in GRUPO_DO_MUSCULO:
        if re.search(padrao, nome):
            return g
    raise ValueError(f"músculo sem grupo: {nome}")


def montar(caminho):
    kit = ler_kit(caminho)
    # caixa das malhas antigas por parte (no espaço do corpo, lado direito nos membros)
    antigas = recortar.cascas_das_regioes()
    caixa_alvo = {}
    for g, (W, _n) in antigas.items():
        p = PARTE_DO_GRUPO[g]
        lo, hi = caixa_alvo.get(p, (W.min(axis=0), W.max(axis=0)))
        caixa_alvo[p] = (np.minimum(lo, W.min(axis=0)), np.maximum(hi, W.max(axis=0)))
    # músculos do kit por grupo (membros: só os _R)
    por_grupo = {g: [] for g in PARTE_DO_GRUPO}
    for nome, (V, T) in kit.items():
        g = grupo_de(nome)
        if PARTE_DO_GRUPO[g] not in base.SEM_LADO and not nome.endswith("_R"):
            continue
        por_grupo[g].append((V, T))
    # caixa do kit por parte
    caixa_kit = {}
    for g, pecas in por_grupo.items():
        p = PARTE_DO_GRUPO[g]
        for V, _T in pecas:
            lo, hi = caixa_kit.get(p, (V.min(axis=0), V.max(axis=0)))
            caixa_kit[p] = (np.minimum(lo, V.min(axis=0)), np.maximum(hi, V.max(axis=0)))
    regs = []
    for g, p in PARTE_DO_GRUPO.items():
        lado = p not in base.SEM_LADO
        pc = np.array(base.CORPO[("Right" + p) if lado else p][1])
        klo, khi = caixa_kit[p]
        alo, ahi = caixa_alvo[p]
        esc = (ahi - alo) / (khi - klo)
        Vs, Ts, base_i = [], [], 0
        for V, T in por_grupo[g]:
            Vs.append((V - klo) * esc + alo - pc)
            Ts.append(T + base_i)
            base_i += len(V)
        V, T = np.concatenate(Vs), np.concatenate(Ts)
        lo, hi = V.min(axis=0), V.max(axis=0)
        meio = (lo + hi) / 2
        regs.append((g, p, lado, meio, hi - lo, V - meio, T))
        print(f"{g:13s} {p:11s} {len(por_grupo[g]):2d} músculos, {len(T):6d} triângulos, escala {esc.round(2)}")
    return regs


if __name__ == "__main__":
    regs = montar(sys.argv[1])
    regioes.escrever_glb(regs)
    regioes.escrever_luau(regs)
    if len(sys.argv) > 2:
        recortar.previas(regs, sys.argv[2])
