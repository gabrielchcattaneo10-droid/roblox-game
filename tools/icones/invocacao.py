"""Imagens da invocação de classe (src/client/ClassesTela.luau). Ver docs/icones.md.

  circulo.png  512x512  círculo de invocação grego (anéis, grega, losangos, sol de doze lados), branco: a tela tinge
  brilho.png   256x256  brilho redondo macio, branco: o orbe e o facho
  verso.png    256x256  verso da carta (mármore escuro, moldura de ouro, templo)

Uso: python -I tools/icones/invocacao.py [pasta_de_saida]
"""
import math
import os
import sys

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from sdf import *  # noqa: E402,F401,F403


def _grade(n):
    xs = np.linspace(-1, 1, n)
    return np.meshgrid(xs, xs[::-1])


def _salvar_branco(alfa, caminho, lado):
    a = np.clip(alfa, 0, 1)
    rgba = np.zeros(a.shape + (4,), dtype=np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = (a * 255 + 0.5).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").resize((lado, lado), Image.LANCZOS).save(caminho)


def fazer_circulo(caminho):
    n = 1536
    x, y = _grade(n)
    px = 2 / n
    r = np.hypot(x, y)
    ang = np.arctan2(y, x)
    cobre = lambda d: np.clip(0.5 - d / px, 0, 1)  # noqa: E731
    a = np.zeros_like(x)

    def anel_(raio, w, forca=1.0):
        nonlocal a
        a = np.maximum(a, cobre(np.abs(r - raio) - w) * forca)

    anel_(0.965, 0.012)
    anel_(0.93, 0.005)
    # faixa da grega entre 0.79 e 0.9
    dentro, fora = 0.79, 0.9
    repet = 36
    u = (ang / (2 * np.pi) * repet) % 1.0
    v = (r - dentro) / (fora - dentro)
    w = 0.15
    tile = ((v >= 0) & (v <= w)) | ((u <= w) & (v >= 0) & (v <= 1 - w)) | ((v >= 1 - 2 * w) & (v <= 1 - w) & (u <= 1 - 2 * w)) \
        | ((u >= 1 - 3 * w) & (u <= 1 - 2 * w) & (v >= 2 * w) & (v <= 1 - w)) | ((v >= 2 * w) & (v <= 3 * w) & (u >= 2 * w) & (u <= 1 - 2 * w))
    a = np.maximum(a, tile.astype(float) * ((r > dentro) & (r < fora)))
    anel_(0.775, 0.006)
    anel_(0.7, 0.01)
    # 12 losangos no anel de 0.64
    for i in range(12):
        t = i * np.pi / 6
        cx, cy = math.cos(t) * 0.635, math.sin(t) * 0.635
        f = mover(poligono([(0, 0.05), (0.03, 0), (0, -0.05), (-0.03, 0)]), cx, cy, t - np.pi / 2)
        a = np.maximum(a, cobre(f(x, y)))
        if i % 3 == 0:
            g = circulo(cx * 0.88, cy * 0.88, 0.014)
            a = np.maximum(a, cobre(g(x, y)))
    anel_(0.56, 0.005)
    # dodecágono (um sol de doze lados) ligando os losangos por dentro
    pts = [(math.cos(i * np.pi / 6 + np.pi / 12) * 0.54, math.sin(i * np.pi / 6 + np.pi / 12) * 0.54) for i in range(12)]
    for i in range(12):
        (ax, ay), (bx, by) = pts[i], pts[(i + 1) % 12]
        a = np.maximum(a, cobre(segmento(ax, ay, bx, by, 0.006)(x, y)) * 0.85)
    anel_(0.27, 0.006, 0.8)
    for i in range(24):
        t = i * np.pi / 12
        comp = 0.5 if i % 2 == 0 else 0.4
        a = np.maximum(a, cobre(segmento(math.cos(t) * 0.29, math.sin(t) * 0.29, math.cos(t) * comp, math.sin(t) * comp, 0.003)(x, y)) * 0.5)
    _salvar_branco(a, caminho, 512)


def fazer_brilho(caminho):
    x, y = _grade(512)
    r = np.hypot(x, y)
    a = np.exp(-(r / 0.42) ** 2) * 0.9 + np.exp(-(r / 0.14) ** 2) * 0.35
    a *= np.clip((1 - r) / 0.15, 0, 1)
    _salvar_branco(a, caminho, 256)


def fazer_verso(caminho):
    ic = Icone()
    ic.add(caixa(0, 0, 0.66, 0.92, raio=0.1), "escuro", bisel=0.06)
    ic.add(borda(caixa(0, 0, 0.58, 0.84, raio=0.07), 0.025), "ouro", linha=0.012, bisel=0.03)
    ic.add(borda(caixa(0, 0, 0.5, 0.76, raio=0.05), 0.008), "ouro", linha=0.0, bisel=0.01, alfa=0.7)
    for sx in (-1, 1):
        for sy in (-1, 1):
            ic.add(poligono([(sx * 0.5, sy * 0.86), (sx * 0.56, sy * 0.76), (sx * 0.5, sy * 0.66), (sx * 0.44, sy * 0.76)]), "ouro",
                   linha=0.01, bisel=0.02)
    # o templo
    ic.add(poligono([(-0.4, 0.22), (0.4, 0.22), (0.0, 0.46)]), "ouro", bisel=0.06)
    ic.add(caixa(0, 0.18, 0.42, 0.04), "ouro", bisel=0.03)
    for i in range(5):
        ic.add(caixa(-0.32 + i * 0.16, -0.08, 0.04, 0.22), "ouro", bisel=0.03)
    ic.add(caixa(0, -0.33, 0.44, 0.04), "ouro", bisel=0.03)
    ic.add(caixa(0, -0.41, 0.5, 0.04), "ouro", bisel=0.03)
    ic.add(circulo(0, 0.31, 0.05), "escuro", linha=0.0, bisel=0.02)
    salvar(ic.pintar(), caminho)


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, "saida")
    os.makedirs(saida, exist_ok=True)
    fazer_circulo(os.path.join(saida, "circulo.png"))
    fazer_brilho(os.path.join(saida, "brilho.png"))
    fazer_verso(os.path.join(saida, "verso.png"))
    print("ok")


if __name__ == "__main__":
    main()
