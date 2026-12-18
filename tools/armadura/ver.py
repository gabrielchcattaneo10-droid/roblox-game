"""Prévia da armadura em PNG (o rasterizador de tools/roupas/ver.py).

Uso:  python -I tools/armadura/ver.py saida.png [hd] [peca...]
  hd: na resolução final (mais lento). Sem peças: a armadura inteira em quatro vistas (frente, lado, costas, três quartos); com nomes (Elmo, ...), só
  essas malhas e mais de perto.
"""
import math
import os
import sys

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
sys.path.insert(0, os.path.join(AQUI, "..", "roupas"))
import armadura as ar  # noqa: E402
from ver import raster, png  # noqa: E402

BRONZE = (0.69, 0.49, 0.23)
OURO = (0.89, 0.71, 0.29)
CORES = {"Crista": (0.63, 0.12, 0.11), "TiraCouro": (0.36, 0.22, 0.13), "TiraVermelha": (0.63, 0.12, 0.11)}

if __name__ == "__main__":
    so = sys.argv[2:]
    hd = "hd" in so
    so = [n for n in so if n != "hd"]
    tudo = ar.pecas(previa=not hd)
    malhas = [(V, T, CORES.get(n, OURO if "Ouro" in n else BRONZE)) for n, (V, T) in tudo.items() if not so or n in so]
    todos = np.concatenate([m[0] for m in malhas])
    lo, hi = todos.min(0), todos.max(0)
    centro = (lo + hi) / 2
    escala = 480 / max(hi - lo)
    vistas = [raster(malhas, a, larg=520, alt=560, escala=escala, centro=centro) for a in (0, 90, 180, 35)]
    png(sys.argv[1], np.concatenate(vistas, axis=1))
    print(sys.argv[1])
