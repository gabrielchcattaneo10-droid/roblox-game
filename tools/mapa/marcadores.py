"""Medalhões dos lugares, a seta do jogador e o leque do olhar: uma folha só, 4 x 4 casas de 128 px (512 x 512).
  python -I tools/mapa/marcadores.py pasta      (numpy e pillow)
A ordem das casas é a de CASAS em src/client/Minimapa.luau. Mesmo traço dos ícones da tela (tools/icones/sdf.py)."""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, "..", "icones"))
import numpy as np  # noqa: E402
import sdf  # noqa: E402
from sdf import Icone, anel, borda, caixa, circulo, corte, elipse, espelho, menos, mover, poligono, segmento, trilha, uniao  # noqa: E402

sdf.MAT.update(petroleo=(sdf._c(8, 40, 52), sdf._c(26, 86, 104), sdf._c(92, 160, 176), 0.3), tinta=(sdf._c(20, 14, 16), sdf._c(46, 34, 36), sdf._c(92, 74, 74), 0.3),
               purpura=(sdf._c(44, 14, 62), sdf._c(104, 48, 134), sdf._c(176, 120, 206), 0.3), verde=(sdf._c(22, 44, 22), sdf._c(62, 98, 50), sdf._c(134, 170, 104), 0.3))


def medalha(esmalte, destaque=False):
    ic = Icone()
    ic.add(circulo(0, 0, 0.90), "ouro" if destaque else "bronze", linha=0.0, bisel=0.10)
    ic.add(circulo(0, 0, 0.73), esmalte, linha=0.025, bisel=0.05, chapado=True)
    return ic


def g(ic, *formas, mat="osso", bisel=0.045, esc=1.0, dy=0.0):
    for f in formas:
        ic.add(mover(f, 0, dy, 0, esc), mat, linha=0.03, bisel=bisel)
    return ic


def academia():  # templo de quatro colunas
    f = uniao(poligono([(-0.58, 0.16), (0.58, 0.16), (0, 0.50)]), caixa(0, 0.10, 0.50, 0.055), *[caixa(x, -0.13, 0.062, 0.20) for x in (-0.38, -0.127, 0.127, 0.38)],
              caixa(0, -0.37, 0.55, 0.06))
    return g(medalha("vinho", True), f)


def herois():  # coluna partida com os louros
    ramo = uniao(trilha([(0.24, -0.46), (0.46, -0.22), (0.52, 0.08), (0.40, 0.36)], 0.030), *[elipse(x, y, 0.125, 0.052, a) for x, y, a in
                 ((0.52, -0.30, 0.9), (0.33, -0.18, 1.9), (0.62, -0.06, 1.3), (0.41, 0.06, 2.1), (0.58, 0.20, 1.7), (0.36, 0.26, 2.5), (0.40, 0.46, 2.0))])
    ic = g(medalha("tinta", True), espelho(ramo), mat="ouro")
    return g(ic, uniao(caixa(0, 0.36, 0.21, 0.055), caixa(-0.095, 0.0, 0.043, 0.30), caixa(0, 0.0, 0.043, 0.30), caixa(0.095, 0.0, 0.043, 0.30), caixa(0, -0.36, 0.21, 0.055)))


def escudo():
    ic = medalha("vinho", True)
    ic.add(circulo(0, 0, 0.52), "bronze", linha=0.03, bisel=0.12)
    ic.add(anel(0, 0, 0.40, 0.022), "ouro", linha=0.015, bisel=0.02)
    return g(ic, poligono([(0, 0.32), (0.27, -0.27), (0.155, -0.27), (0, 0.07), (-0.155, -0.27), (-0.27, -0.27)]))  # o lambda


def coluna():
    f = uniao(caixa(0, 0.47, 0.36, 0.06), caixa(0, 0.36, 0.26, 0.05), *[caixa(x, -0.02, 0.062, 0.34) for x in (-0.165, 0, 0.165)], caixa(0, -0.44, 0.36, 0.07))
    return g(medalha("petroleo", True), f)


def pedra():  # os braços e a pedra
    ic = medalha("verde", True)
    g(ic, espelho(trilha([(0.13, -0.50), (0.46, -0.26), (0.42, 0.10)], [0.10, 0.085, 0.075])), mat="pele")
    ic.add(circulo(0, 0.14, 0.37), "pedra", linha=0.03, bisel=0.26)
    return ic


def ampulheta_anfora():  # Câmara das Relíquias: ânfora
    corpo = uniao(elipse(0, 0.02, 0.27, 0.32), poligono([(-0.10, 0.22), (0.10, 0.22), (0.08, 0.46), (-0.08, 0.46)]), caixa(0, 0.47, 0.17, 0.045), poligono([(-0.09, -0.24), (0.09, -0.24), (0.16, -0.47), (-0.16, -0.47)]))
    alcas = espelho(trilha([(0.09, 0.38), (0.30, 0.40), (0.33, 0.22), (0.22, 0.10)], 0.035))
    ic = g(medalha("tinta"), alcas, corpo, mat="bronze")
    return g(ic, caixa(0, 0.03, 0.26, 0.035), mat="ouro")


def mirante():  # serra e sol
    ic = medalha("petroleo")
    g(ic, circulo(0.20, 0.24, 0.17), mat="ouro")
    return g(ic, poligono([(-0.58, -0.32), (-0.16, 0.34), (0.05, 0.0), (0.18, 0.14), (0.56, -0.32)]))


def recepcao():  # pergaminho
    ic = g(medalha("tinta"), caixa(0, 0, 0.30, 0.36), caixa(0, 0.38, 0.38, 0.075, raio=0.07), caixa(0, -0.38, 0.38, 0.075, raio=0.07))
    return g(ic, *[caixa(0, y, 0.19, 0.022) for y in (0.17, 0.04, -0.09)], mat="vinho", bisel=0.01)


def tridente():
    f = uniao(segmento(0, -0.56, 0, 0.40, 0.05), espelho(trilha([(0, -0.02), (0.22, 0.04), (0.29, 0.20), (0.29, 0.36)], 0.048)), poligono([(-0.10, 0.36), (0.10, 0.36), (0, 0.60)]),
              espelho(poligono([(0.20, 0.32), (0.38, 0.32), (0.29, 0.52)])), caixa(0, -0.16, 0.11, 0.035))
    return g(medalha("petroleo"), f, mat="ouro")


def coliseu():  # dois andares de arcos
    def arcos(y, h, xs, w):
        return [uniao(caixa(x, y, w, h), circulo(x, y + h, w)) for x in xs]
    f = menos(uniao(caixa(0, -0.17, 0.60, 0.24), caixa(0.0, 0.20, 0.54, 0.17), caixa(0, 0.40, 0.56, 0.04)), *arcos(-0.27, 0.13, (-0.42, -0.14, 0.14, 0.42), 0.09), *arcos(0.12, 0.08, (-0.36, -0.12, 0.12, 0.36), 0.07))
    return g(medalha("vinho", True), f, bisel=0.03)


def portal():  # arco com o raio
    ic = g(medalha("purpura", True), menos(uniao(caixa(0, -0.14, 0.46, 0.34), circulo(0, 0.16, 0.46)), caixa(0, -0.20, 0.29, 0.40), circulo(0, 0.16, 0.29)))
    return g(ic, poligono([(0.07, 0.36), (-0.19, -0.08), (-0.03, -0.08), (-0.09, -0.46), (0.19, 0.04), (0.03, 0.04)]), mat="amarelo")


def teatro():  # máscara de teatro
    ic = g(medalha("tinta"), corte(elipse(0, 0.02, 0.44, 0.56), caixa(0, 0.0, 0.5, 0.46)))
    return g(ic, espelho(elipse(0.18, 0.12, 0.115, 0.075, 0.25)), menos(elipse(0, -0.16, 0.24, 0.20), caixa(0, 0.02, 0.4, 0.13)), mat="escuro", bisel=0.01)


def palestra():  # barra com anilhas
    ic = g(medalha("tinta"), caixa(0, 0, 0.62, 0.045), mat="aco")
    return g(ic, espelho(caixa(0.30, 0, 0.07, 0.36, raio=0.03)), espelho(caixa(0.46, 0, 0.06, 0.24, raio=0.03)), mat="bronze")


def estadio():  # coroa de louros
    f = uniao(trilha([(0.05, -0.46), (0.34, -0.30), (0.46, 0.02), (0.34, 0.36)], 0.030), *[elipse(x, y, 0.15, 0.062, a) for x, y, a in
              ((0.30, -0.44, 0.5), (0.20, -0.24, 1.6), (0.52, -0.22, 1.1), (0.31, -0.03, 2.0), (0.58, 0.08, 1.5), (0.29, 0.20, 2.3), (0.50, 0.34, 1.9), (0.22, 0.42, 2.5))])
    return g(medalha("verde"), espelho(f), mat="ouro")


def jogador():  # ponta de lança: aponta para a direita (leste), como a rotação 0 do Roblox
    ic = Icone()
    ic.add(poligono([(0.86, 0.0), (-0.56, 0.62), (-0.26, 0.0), (-0.56, -0.62)]), "branco", linha=0.10, bisel=0.16)
    ic.add(poligono([(0.52, 0.0), (-0.34, 0.36), (-0.16, 0.0), (-0.34, -0.36)]), "vermelho", linha=0.0, bisel=0.10)
    return ic


def leque():  # o que se vê: um facho que some com a distância
    r, a = np.hypot(sdf.X, sdf.Y), np.abs(np.arctan2(sdf.Y, sdf.X))
    img = np.zeros((sdf.N, sdf.N, 4))
    alfa = np.clip((0.62 - a) / 0.10, 0, 1) * np.clip(1 - r / 0.97, 0, 1) ** 0.8 * 0.85
    img[..., :3] = np.array([255, 236, 170]) / 255 * alfa[..., None]
    img[..., 3] = alfa
    return img


CASAS = [academia, herois, escudo, coluna, pedra, ampulheta_anfora, mirante, recepcao, tridente, coliseu, portal, teatro, palestra, estadio, jogador, leque]
if __name__ == "__main__":
    from PIL import Image
    pasta = sys.argv[1]
    folha = Image.new("RGBA", (512, 512))
    for i, f in enumerate(CASAS):
        d = f()
        im = sdf.salvar(d if isinstance(d, np.ndarray) else d.pintar(), os.path.join(pasta, "_t.png"), 124)
        folha.paste(im, (i % 4 * 128 + 2, i // 4 * 128 + 2))
    os.remove(os.path.join(pasta, "_t.png"))
    folha.save(os.path.join(pasta, "marcadores.png"))
