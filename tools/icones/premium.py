"""Ícones da loja de Robux, dos presentes e da comunidade. Mesmo estilo dos outros (sdf.py). Ver docs/icones.md.
  python -I tools/icones/premium.py pasta_de_saida"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from sdf import *  # noqa: E402,F401,F403
from gerar import arco  # noqa: E402


def tridente():
    ic = Icone()
    m = lambda f: mover(f, 0, -0.02, -0.5, 0.86)  # noqa: E731
    ic.add(m(segmento(0, -0.9, 0, 0.3, 0.06)), "bronze", bisel=0.05)
    ic.add(m(trilha([(-0.4, 0.78), (-0.42, 0.36), (-0.24, 0.16), (0, 0.12), (0.24, 0.16), (0.42, 0.36), (0.4, 0.78)], 0.065)), "mar", bisel=0.05)
    ic.add(m(segmento(0, 0.1, 0, 0.84, 0.065)), "mar", bisel=0.05)
    for x, y in ((-0.4, 0.74), (0, 0.82), (0.4, 0.74)):
        ic.add(m(poligono([(x - 0.13, y), (x + 0.13, y), (x, y + 0.26)])), "mar", bisel=0.05)
    ic.add(m(caixa(0, 0.08, 0.14, 0.06, raio=0.03)), "ouro", bisel=0.03)
    ic.add(m(circulo(0, -0.88, 0.09)), "ouro", bisel=0.04)
    return ic


def presente():  # ânfora de presente com laço dourado e louros
    ic = Icone()
    ic.add(caixa(0, -0.34, 0.62, 0.46, raio=0.05), "vinho", bisel=0.12)
    ic.add(caixa(0, 0.2, 0.72, 0.15, raio=0.05), "vermelho", bisel=0.08)
    ic.add(caixa(0, -0.34, 0.11, 0.46), "ouro", linha=0.014, bisel=0.05)
    ic.add(caixa(0, 0.2, 0.13, 0.15), "ouro", linha=0.014, bisel=0.05)
    for s in (-1, 1):
        ic.add(menos(elipse(s * 0.32, 0.56, 0.32, 0.17, s * 0.35), elipse(s * 0.34, 0.57, 0.17, 0.07, s * 0.35)), "ouro", bisel=0.06)
    ic.add(circulo(0, 0.44, 0.12), "ouro", bisel=0.06)
    for k in range(5):
        ic.add(caixa(-0.5 + 0.25 * k, -0.7, 0.05, 0.025), "ouro", linha=0.0, chapado=True, alfa=0.8)
    return ic


def oferta():  # cornucópia: ânfora transbordando moedas
    ic = Icone()
    for x, y in ((-0.34, 0.5), (0.02, 0.62), (0.36, 0.5), (-0.16, 0.42), (0.2, 0.42)):
        ic.add(circulo(x, y, 0.2), "ouro", bisel=0.06)
        ic.add(anel(x, y, 0.13, 0.018), "bronze", linha=0.0, bisel=0.02, alfa=0.7)
    corpo = suave(0.1, elipse(0, -0.24, 0.52, 0.5), caixa(0, 0.24, 0.42, 0.08))
    for s in (-1, 1):
        ic.add(trilha([(s * 0.4, 0.2), (s * 0.72, 0.14), (s * 0.7, -0.14), (s * 0.48, -0.24)], 0.055), "bronze", bisel=0.04)
    ic.add(corpo, "assado", bisel=0.16)
    ic.add(caixa(0, 0.28, 0.5, 0.07, raio=0.04), "bronze", bisel=0.04)
    ic.add(corte(corpo, caixa(0, -0.2, 0.6, 0.13)), "escuro", linha=0.012, bisel=0.06)
    for k in range(-2, 3):
        ic.add(caixa(k * 0.19, -0.2, 0.05, 0.05, ang=math.pi / 4), "ouro", linha=0.0, bisel=0.02)
    ic.add(caixa(0, -0.78, 0.26, 0.08, raio=0.03), "bronze", bisel=0.04)
    return ic


def pena(cx, cy, comp, larg, ang):
    return mover(elipse(cx + comp / 2, cy, comp / 2, larg), ang=ang, cx=cx, cy=cy)


def asas():
    ic = Icone()
    for k in range(6):  # penas longas de baixo para cima
        a, c = -1.35 + k * 0.33, 0.62 + k * 0.05
        for s in (1, -1):
            f = pena(0.14, -0.02 + k * 0.05, c, 0.1, a)
            ic.add(f if s == 1 else espelhado(f), "branco", linha=0.016, bisel=0.07)
    for k in range(4):
        a = -1.1 + k * 0.42
        for s in (1, -1):
            f = pena(0.12, 0.06 + k * 0.05, 0.4, 0.085, a)
            ic.add(f if s == 1 else espelhado(f), "osso", linha=0.016, bisel=0.06)
    for s in (1, -1):
        ic.add(trilha([(s * 0.08, -0.16), (s * 0.14, 0.2), (s * 0.4, 0.42), (s * 0.72, 0.5)], [0.09, 0.09, 0.07, 0.04]), "ouro", bisel=0.05)
    return ic


def espelhado(f):
    return lambda x, y: f(-x, y)


def halo():
    ic = Icone()
    for i in range(16):
        a = i * math.pi / 8
        r = 0.94 if i % 2 == 0 else 0.76
        ic.add(poligono([(math.cos(a + d) * q, math.sin(a + d) * q) for d, q in ((-0.12, 0.52), (0.12, 0.52), (0.0, r))]), "ouro", linha=0.014, bisel=0.05)
    ic.add(anel(0, 0, 0.5, 0.11), "ouro", bisel=0.08)
    ic.add(anel(0, 0, 0.5, 0.03), "brasa", linha=0.0, bisel=0.02)
    ic.aura((255, 206, 90), 0.1, 0.5)
    return ic


def rastro():  # três fitas ondulando atrás de uma passada
    ic = Icone()
    for dy, mat, r in ((-0.4, "raio_azul", 0.09), (0.0, "ouro", 0.12), (0.4, "vermelho", 0.09)):
        pts = [(-0.86 + 1.5 * t / 13, dy * (0.35 + 0.65 * (1 - t / 13)) + math.sin(t * 0.7 + dy * 3) * 0.12) for t in range(14)]
        ic.add(trilha(pts, [0.015 + r * t / 13 for t in range(14)]), mat, linha=0.018, bisel=0.06)
    ic.add(estrela(0.66, 0.0, 0.3, 0.12, 4), "brasa", bisel=0.06)
    return ic


def tanga():
    ic = Icone()
    saia = poligono([(-0.5, 0.36), (0.5, 0.36), (0.72, -0.62), (0.36, -0.7), (0.0, -0.62), (-0.36, -0.7), (-0.72, -0.62)])
    ic.add(saia, "papel", bisel=0.12)
    for x0, x1 in ((-0.34, -0.5), (-0.16, -0.24), (0.04, 0.04), (0.22, 0.28), (0.38, 0.54)):
        ic.add(segmento(x0, 0.28, x1, -0.52, 0.014), "pedra", linha=0.0, chapado=True, alfa=0.55)
    ic.add(corte(saia, caixa(0, -0.62, 0.8, 0.09)), "ouro", linha=0.014, bisel=0.04)
    ic.add(caixa(0, 0.38, 0.56, 0.1, raio=0.05), "ouro", bisel=0.06)
    ic.add(circulo(0, 0.38, 0.19), "ouro", bisel=0.07)
    ic.add(circulo(0, 0.38, 0.09), "rubi", linha=0.014, bisel=0.05)
    return ic


def patrono():  # cálice de vinho com louros
    ic = Icone()
    for s in (-1, 1):
        for k in range(5):
            a = -0.9 + k * 0.42
            x, y = math.cos(a) * 0.72, math.sin(a) * 0.72 + 0.02
            ic.add(elipse(s * x, y, 0.18, 0.08, s * (a + 1.1)), "folha", linha=0.016, bisel=0.05)
    taca = suave(0.05, corte(elipse(0, 0.36, 0.46, 0.62), caixa(0, 0.0, 0.6, 0.38)), caixa(0, 0.34, 0.45, 0.05))
    ic.add(caixa(0, -0.42, 0.07, 0.2), "ouro", bisel=0.05)
    ic.add(caixa(0, -0.66, 0.34, 0.08, raio=0.05), "ouro", bisel=0.05)
    ic.add(taca, "ouro", bisel=0.12)
    ic.add(elipse(0, 0.38, 0.4, 0.1), "rubi", linha=0.014, bisel=0.05)
    ic.add(caixa(0, 0.06, 0.07, 0.07, ang=math.pi / 4), "rubi", linha=0.014, bisel=0.04)
    return ic


def comunidade():  # três campeões lado a lado
    ic = Icone()
    for x, y, e, mat in ((-0.46, 0.18, 0.72, "bronze"), (0.46, 0.18, 0.72, "bronze"), (0, 0.1, 0.92, "ouro")):
        ic.add(suave(0.06, elipse(x, y - 0.62 * e, 0.42 * e, 0.4 * e), caixa(x, y - 0.8 * e, 0.4 * e, 0.12 * e)), mat, bisel=0.1)
        ic.add(circulo(x, y + 0.14 * e, 0.27 * e), "pele", bisel=0.1)
        for s in (-1, 1):
            for k in range(3):
                a = 0.5 + k * 0.4
                ic.add(elipse(x + s * math.cos(a) * 0.27 * e, y + 0.16 * e + math.sin(a) * 0.25 * e, 0.09 * e, 0.045 * e, s * (a + 1.3)), "folha", linha=0.012, bisel=0.03)
    return ic


def cadeado():
    ic = Icone()
    ic.add(uniao(corte(anel(0, 0.2, 0.34, 0.09), caixa(0, 0.5, 0.6, 0.3)), segmento(-0.34, 0.2, -0.34, 0, 0.09), segmento(0.34, 0.2, 0.34, 0, 0.09)), "aco", bisel=0.06)
    ic.add(caixa(0, -0.32, 0.56, 0.42, raio=0.08), "bronze", bisel=0.1)
    ic.add(uniao(circulo(0, -0.24, 0.1), segmento(0, -0.24, 0, -0.46, 0.05)), "escuro", linha=0.0, chapado=True)
    return ic


ICONES = {"Tridente": tridente, "Presente": presente, "Oferta": oferta, "Asas": asas, "Halo": halo, "Rastro": rastro, "Tanga": tanga,
          "Patrono": patrono, "Comunidade": comunidade, "Cadeado": cadeado}

if __name__ == "__main__":
    from PIL import Image
    saida = sys.argv[1]
    os.makedirs(saida, exist_ok=True)
    folha = Image.new("RGBA", (5 * 200, 2 * 200), (40, 34, 38, 255))
    for i, (nome, f) in enumerate(ICONES.items()):
        im = salvar(f().pintar(), os.path.join(saida, nome + ".png"))
        folha.alpha_composite(im.resize((170, 170), Image.LANCZOS), ((i % 5) * 200 + 4, (i // 5) * 200 + 4))
        folha.alpha_composite(im.resize((40, 40), Image.LANCZOS), ((i % 5) * 200 + 158, (i // 5) * 200 + 158))
    folha.save(sys.argv[2] if len(sys.argv) > 2 else os.path.join(saida, "folha.png"))
