"""Gera assets/templo.glb (importar à mão no Studio: Import 3D em ServerStorage > ModelosTemplo) e
src/shared/TemploMalhas.luau (centro e tamanho de cada malha).

    python exportar.py          esculpe tudo e exporta (uns 3 minutos)
    python exportar.py PASTA    usa as prévias .npz que estatuas.py e reliquias.py deixaram na PASTA
"""
import glob
import os
import sys

import numpy as np

from estatuas import ESTATUAS  # (figura.py, que ele carrega, põe tools/armadura no caminho)
import armadura
from reliquias import RELIQUIAS

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")

if __name__ == "__main__":
    malhas = {}
    if len(sys.argv) > 1:
        for a in sorted(glob.glob(os.path.join(sys.argv[1], "*.npz"))):
            d = np.load(a)
            for n in {k.split("|")[0] for k in d.files}:
                malhas[n] = (d[n + "|V"], d[n + "|T"])
    else:
        for f in [*ESTATUAS.values(), *RELIQUIAS.values()]:
            malhas.update(f())
    lista, linhas = [], []
    for n in sorted(malhas):
        V, T = malhas[n]
        lo, hi = V.min(0), V.max(0)
        assert len(T) < 20000, n  # limite do Roblox por malha
        lista.append((n, V - (lo + hi) / 2, T))
        v = lambda a: "Vector3.new(" + ", ".join(f"{x:.3f}" for x in a) + ")"  # noqa: E731
        linhas.append(f"\t{n} = {{ centro = {v((lo + hi) / 2)}, tamanho = {v(hi - lo)} }},")
    armadura.SAIDA_GLB = os.path.join(RAIZ, "assets", "templo.glb")
    armadura.escrever_glb(lista)
    with open(os.path.join(RAIZ, "src", "shared", "TemploMalhas.luau"), "w", encoding="utf-8") as f:
        f.write("--!strict\n-- GERADO por tools/templo/exportar.py (não edite à mão: mude lá e gere de novo).\n"
                "-- Estátuas e relíquias do templo (Import 3D de assets/templo.glb em ServerStorage > ModelosTemplo): centro no\n"
                "-- espaço da peça (chão, meio da base; a frente é -Z) e tamanho de cada malha, em studs.\n"
                "return {\n" + "\n".join(linhas) + "\n}\n")
    print(len(lista), "malhas,", sum(len(T) for _, _, T in lista), "triângulos")
