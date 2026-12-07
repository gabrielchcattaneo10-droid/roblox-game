"""Imagens do corpo do jogo feito a partir do modelo: 0%, 50%, 100% e o modelo original.

Uso: python3 -I tools/ver_molde.py saida.png
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

import gerar_molde as GM  # noqa: E402
import molde as M  # noqa: E402

PELE, SHORT = np.array([224, 172, 138]), np.array([200, 35, 35])


def desenhar(malhas, ang, W=420):
    img = Image.new("RGB", (W, W), (36, 36, 44))
    dr = ImageDraw.Draw(img)
    L = np.array([0.35, 0.6, 0.7])
    L /= np.linalg.norm(L)
    ca, sa = math.cos(ang), math.sin(ang)
    tris = []
    for P, I, cor in malhas:
        R = np.stack([P[:, 0] * ca + P[:, 2] * sa, P[:, 1], -P[:, 0] * sa + P[:, 2] * ca], 1)
        T = R[I]
        fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
        n = fn / (np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12)
        sh = 0.3 + 0.7 * np.clip(np.abs(n @ L), 0, None)
        vis = np.nonzero(fn[:, 2] > 0)[0]
        for i in vis:
            tris.append((T[i, :, 2].mean(), T[i], tuple(int(x) for x in np.clip(cor * sh[i], 0, 255))))
    tris.sort(key=lambda t: t[0])
    for _, T, cor in tris:
        dr.polygon([(W / 2 + x * 68, W * 0.5 - y * 68) for x, y, _ in T], fill=cor)
    return img


def cena(corpo, info, g):
    """Corpo com todos os músculos em g (0 = magro, 1 = 100%, 2 = 200%), igual ao jogo faz na pele."""
    P = info["base"] + (info["alvo"] - info["base"]) * min(g, 1) ** GM.CURVA + info["extra"] * max(g - 1, 0)
    m = []
    for nome, d in corpo.items():
        cor = SHORT if nome == "LowerTorso" else PELE
        m.append((P[d["idx"]] if "idx" in d else d["P"], d["I"], cor))
    return m


def main():
    corpo, info = GM.construir()
    malhas = M.ler()
    ref = [(V, I, SHORT if "Shorts" in n else PELE) for n, (V, I) in malhas.items()
           if n in ("Continuous_Skin_Body", "Red_Athletic_Shorts", "Roblox_Style_Head")]
    W = 420
    colunas = [cena(corpo, info, g) for g in (0, 0.5, 1, 2)] + [ref]
    angulos = (0.0, math.pi / 2, math.pi)
    img = Image.new("RGB", (W * len(colunas), W * len(angulos)))
    for i, ang in enumerate(angulos):
        for k, m in enumerate(colunas):
            img.paste(desenhar(m, ang), (k * W, i * W))
    img.save(sys.argv[1])
    print("imagem:", sys.argv[1], "(colunas: 0%, 50%, 100%, 200%, modelo | linhas: frente, lado, costas)")


if __name__ == "__main__":
    main()
