"""Gera os ícones das classes e da loja (acessórios e buffs): PNG 256x256, fundo transparente, um estilo só
(metal em relevo, luz de cima à esquerda, contorno escuro, sombra curta). Ver docs/icones.md.

Uso (numpy e pillow num venv):
  python -I tools/icones/gerar.py [pasta_de_saida]        -> um PNG por ícone + folha.png (todos juntos, para conferir)
"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from sdf import *  # noqa: E402,F401,F403


def arco(cx, cy, r, a0, a1, n=12):
    return [(cx + math.cos(a0 + (a1 - a0) * i / (n - 1)) * r, cy + math.sin(a0 + (a1 - a0) * i / (n - 1)) * r) for i in range(n)]


# =============================================================================================== peças reusadas
def raio_forma(esc=1.0, dx=0.0, dy=0.0):
    p = [(0.18, 0.92), (-0.42, 0.02), (-0.04, 0.02), (-0.24, -0.92), (0.46, 0.14), (0.06, 0.14), (0.34, 0.92)]
    return poligono([(dx + x * esc, dy + y * esc) for x, y in p])


def braco_forte(ic, dx=0.0, dy=0.0, esc=1.0):
    """Braço dobrado mostrando o bíceps: o braço deitado vem do ombro (direita), o antebraço sobe até o punho."""
    m = lambda f: mover(f, dx, dy, 0, esc)  # noqa: E731
    braco = suave(0.1,
                  segmento(0.78, -0.5, -0.22, -0.5, 0.2),  # braço deitado
                  elipse(0.18, -0.26, 0.36, 0.28, -0.08),  # bíceps estufado
                  trilha([(-0.3, -0.42), (-0.4, 0.04), (-0.42, 0.3)], [0.19, 0.16, 0.14]))  # antebraço
    ic.add(m(braco), "pele", bisel=0.14)
    ic.add(m(trilha(arco(0.18, -0.26, 0.24, math.pi * 0.85, math.pi * 0.25, 8), 0.016)), "marrom", linha=0.0,
           chapado=True, alfa=0.45)  # risco do músculo
    ic.add(m(caixa(-0.42, 0.24, 0.16, 0.05, raio=0.02)), "vermelho", linha=0.014, bisel=0.03)  # munhequeira
    ic.add(m(caixa(-0.42, 0.5, 0.21, 0.2, raio=0.1)), "pele", bisel=0.1)  # punho fechado
    for k in range(3):
        y = 0.6 - k * 0.1
        ic.add(m(segmento(-0.62, y, -0.38, y, 0.012)), "marrom", linha=0.0, chapado=True, alfa=0.55)
    ic.add(m(elipse(-0.24, 0.42, 0.07, 0.11)), "pele", linha=0.014, bisel=0.04)  # polegar
    return ic


def cabeca_leao(ic, dx=0.0, dy=0.0, esc=1.0):
    m = lambda f: mover(f, dx, dy, 0, esc)  # noqa: E731
    juba = suave(0.06, estrela(0, 0.02, 0.86, 0.66, 14, ang=np.pi / 2 + 0.11), circulo(0, -0.05, 0.66))
    ic.add(m(juba), "juba", bisel=0.12)
    ic.add(m(estrela(0, 0.0, 0.66, 0.54, 12, ang=np.pi / 2)), "juba", linha=0.016, bisel=0.08)
    ic.add(m(uniao(circulo(-0.34, 0.34, 0.13), circulo(0.34, 0.34, 0.13))), "leao", bisel=0.06)  # orelhas
    rosto = suave(0.1, circulo(0, 0.04, 0.4), elipse(0, -0.26, 0.3, 0.26))
    ic.add(m(rosto), "leao", bisel=0.1)
    ic.add(m(uniao(elipse(-0.15, 0.1, 0.075, 0.055, -0.3), elipse(0.15, 0.1, 0.075, 0.055, 0.3))), "escuro", linha=0.012, bisel=0.02)
    ic.add(m(uniao(circulo(-0.11, -0.25, 0.13), circulo(0.11, -0.25, 0.13))), "osso", linha=0.015, bisel=0.06)  # focinho
    ic.add(m(poligono([(-0.1, -0.08), (0.1, -0.08), (0.0, -0.2)])), "marrom", linha=0.014, bisel=0.04)  # nariz
    ic.add(m(trilha([(-0.08, -0.36), (0.0, -0.32), (0.08, -0.36)], 0.018)), "marrom", linha=0.0, bisel=0.01)
    return ic


def elmo_corintio(ic, metal, crista, dx=0.0, dy=0.0, esc=1.0):
    m = lambda f: mover(f, dx, dy, 0, esc)  # noqa: E731
    if crista:
        cr = corte(elipse(0, 0.3, 0.66, 0.62), caixa(0, 0.62, 0.8, 0.32))
        ic.add(m(cr), crista, bisel=0.06)
        for i in range(-4, 5):  # fios da crista
            x = i * 0.13
            ic.add(m(segmento(x * 0.95, 0.36, x * 1.05, 0.82 - abs(x) * 0.45, 0.012)), crista, linha=0.0, bisel=0.01,
                   chapado=True, alfa=0.55)
    casco = suave(0.12,
                  corte(circulo(0, 0.0, 0.56), caixa(0, 0.25, 0.7, 0.5)),  # cúpula
                  poligono([(-0.56, 0.02), (0.56, 0.02), (0.44, -0.72), (0.12, -0.8), (-0.12, -0.8), (-0.44, -0.72)]))
    vazado = uniao(caixa(0, -0.02, 0.4, 0.075, raio=0.05),  # olhos
                   caixa(0, -0.42, 0.075, 0.42, raio=0.04))  # fenda da boca e nariz
    ic.add(m(menos(casco, vazado, caixa(0, -0.12, 0.095, 0.13))), metal, bisel=0.12)
    ic.add(m(caixa(0, -0.1, 0.06, 0.2, raio=0.04)), metal, linha=0.014, bisel=0.05)  # protetor do nariz
    ic.add(m(borda(corte(circulo(0, 0.0, 0.5), caixa(0, 0.32, 0.6, 0.18)), 0.012)), metal, linha=0.0, bisel=0.01,
           chapado=True, alfa=0.5)
    return ic


def numero_x2(ic, dx, dy, esc):
    """Selo vinho com '2x' (números desenhados, nada de fonte)."""
    m = lambda f: mover(f, dx, dy, 0, esc)  # noqa: E731
    ic.add(m(circulo(0, 0, 0.42)), "vinho", bisel=0.1)
    ic.add(m(anel(0, 0, 0.38, 0.035)), "ouro", linha=0.0, bisel=0.04)
    dois = trilha(arco(-0.1, 0.1, 0.11, math.pi * 0.95, -math.pi * 0.25, 9) + [(-0.22, -0.16), (0.0, -0.16)], 0.045)
    xis = uniao(segmento(0.06, 0.05, 0.24, -0.15, 0.045), segmento(0.24, 0.05, 0.06, -0.15, 0.045))
    ic.add(m(uniao(dois, xis)), "branco", linha=0.016, bisel=0.03)
    return ic


# =============================================================================================== classes
def sedentario():
    ic = Icone()
    ic.add(caixa(0, 0.18, 0.62, 0.32, raio=0.14), "vinho", bisel=0.12)  # encosto
    ic.add(caixa(0, -0.24, 0.66, 0.2, raio=0.1), "vinho", bisel=0.1)  # assento
    for s in (-1, 1):
        ic.add(caixa(s * 0.7, -0.12, 0.17, 0.32, raio=0.12), "vinho", bisel=0.1)  # braços
        ic.add(caixa(s * 0.58, -0.6, 0.06, 0.1, raio=0.02), "madeira", bisel=0.03)  # pés
    ic.add(caixa(0, -0.22, 0.008, 0.16), "escuro", linha=0.0, chapado=True, alfa=0.6)  # costura das almofadas
    ic.add(caixa(0, 0.18, 0.008, 0.26), "escuro", linha=0.0, chapado=True, alfa=0.6)
    return ic


def frango():
    ic = Icone()
    ic.add(mover(uniao(segmento(-0.06, -0.06, 0.42, -0.54, 0.1),
                       circulo(0.5, -0.48, 0.12), circulo(0.38, -0.64, 0.12)), ang=0), "osso", bisel=0.08)
    carne = suave(0.18, elipse(-0.2, 0.2, 0.5, 0.42, 0.75), segmento(-0.1, 0.0, 0.12, -0.24, 0.16))
    ic.add(carne, "assado", bisel=0.16)
    ic.add(elipse(-0.36, 0.34, 0.14, 0.08, 0.75), "brasa", linha=0.0, bisel=0.05, alfa=0.55)  # brilho da pele
    return ic


def iniciante():
    ic = Icone()
    g = -0.55
    m = lambda f: mover(f, 0, 0, g)  # noqa: E731
    ic.add(m(segmento(-0.62, 0, 0.62, 0, 0.07)), "aco", bisel=0.05)
    for s in (-1, 1):
        ic.add(m(caixa(s * 0.36, 0, 0.12, 0.36, raio=0.06)), "ferro", bisel=0.08)
        ic.add(m(caixa(s * 0.55, 0, 0.08, 0.26, raio=0.05)), "ferro", bisel=0.06)
    return ic


def rato_de_esteira():  # cronômetro (cardio sem fim)
    ic = Icone()
    ic.add(caixa(0, 0.74, 0.12, 0.1, raio=0.03), "aco", bisel=0.05)
    ic.add(mover(caixa(0.5, 0.52, 0.08, 0.07, raio=0.02), ang=-0.75, cx=0.5, cy=0.52), "aco", bisel=0.04)
    ic.add(circulo(0, -0.08, 0.68), "aco", bisel=0.14)
    ic.add(circulo(0, -0.08, 0.54), "papel", linha=0.02, bisel=0.05)
    for i in range(12):
        a = i * math.pi / 6
        r0 = 0.42 if i % 3 else 0.36
        ic.add(segmento(math.cos(a) * r0, -0.08 + math.sin(a) * r0, math.cos(a) * 0.48, -0.08 + math.sin(a) * 0.48, 0.018),
               "escuro", linha=0.0, bisel=0.01)
    ic.add(segmento(0, -0.08, 0.22, 0.2, 0.035), "vermelho", linha=0.012, bisel=0.02)
    ic.add(segmento(0, -0.08, -0.16, -0.08, 0.03), "escuro", linha=0.0, bisel=0.02)
    ic.add(circulo(0, -0.08, 0.06), "ouro", linha=0.012, bisel=0.03)
    return ic


def estagiario():  # prancheta
    ic = Icone()
    ic.add(caixa(0, -0.06, 0.56, 0.76, raio=0.08), "madeira", bisel=0.08)
    ic.add(caixa(0, -0.12, 0.44, 0.6, raio=0.03), "papel", linha=0.016, bisel=0.03)
    for i in range(5):
        y = 0.24 - i * 0.18
        ic.add(caixa(0.06, y, 0.26, 0.022), "escuro", linha=0.0, chapado=True, alfa=0.55)
        ic.add(menos(caixa(-0.3, y, 0.05, 0.05, raio=0.01), caixa(-0.3, y, 0.028, 0.028)), "escuro", linha=0.0,
               chapado=True, alfa=0.7)
    ic.add(segmento(-0.33, 0.24, -0.29, 0.19, 0.016), "vermelho", linha=0.0, bisel=0.01)
    ic.add(segmento(-0.29, 0.19, -0.22, 0.32, 0.016), "vermelho", linha=0.0, bisel=0.01)
    ic.add(menos(caixa(0, 0.68, 0.24, 0.12, raio=0.05), circulo(0, 0.74, 0.05)), "aco", bisel=0.06)
    return ic


def marombeiro():
    return braco_forte(Icone(), 0.06, 0.04, 1.05)


def gladiador():  # gládio
    ic = Icone()
    a = -0.785
    m = lambda f: mover(f, 0, 0, a)  # noqa: E731
    ic.add(m(poligono([(-0.1, -0.12), (0.1, -0.12), (0.12, 0.5), (0.0, 0.9), (-0.12, 0.5)])), "aco", bisel=0.08)
    ic.add(m(segmento(0, -0.08, 0, 0.7, 0.012)), "branco", linha=0.0, bisel=0.01, chapado=True, alfa=0.6)
    ic.add(m(caixa(0, -0.18, 0.28, 0.06, raio=0.04)), "ouro", bisel=0.05)
    ic.add(m(caixa(0, -0.44, 0.065, 0.21, raio=0.04)), "couro", bisel=0.05)
    for i in range(4):
        ic.add(m(caixa(0, -0.3 - i * 0.09, 0.07, 0.008)), "escuro", linha=0.0, chapado=True, alfa=0.6)
    ic.add(m(circulo(0, -0.72, 0.11)), "ouro", bisel=0.06)
    return ic


def viking():  # machado
    ic = Icone()
    a = 0.55
    m = lambda f: mover(f, 0, 0, a)  # noqa: E731
    ic.add(m(segmento(0, -0.88, 0, 0.66, 0.075)), "madeira", bisel=0.06)
    for i in range(3):
        ic.add(m(caixa(0, -0.66 + i * 0.09, 0.08, 0.025)), "couro", linha=0.012, bisel=0.02)
    lamina = menos(suave(0.05, corte(circulo(0.12, 0.44, 0.5), caixa(0.42, 0.44, 0.34, 0.6)),
                         caixa(0.06, 0.44, 0.1, 0.16)),
                   circulo(0.7, 0.98, 0.32), circulo(0.7, -0.1, 0.32))
    ic.add(m(lamina), "aco", bisel=0.12)
    ic.add(m(borda(corte(circulo(0.12, 0.44, 0.44), caixa(0.5, 0.44, 0.1, 0.24)), 0.012)), "branco", linha=0.0,
           bisel=0.01, chapado=True, alfa=0.55)
    ic.add(m(caixa(0, 0.44, 0.1, 0.17, raio=0.03)), "ferro", bisel=0.05)
    return ic


def lutador():  # luva de boxe
    ic = Icone()
    m = lambda f: mover(f, 0.02, 0.0, -0.25)  # noqa: E731
    ic.add(m(caixa(0.0, -0.58, 0.32, 0.2, raio=0.08)), "branco", bisel=0.08)  # punho (cano)
    ic.add(m(caixa(0.0, -0.58, 0.33, 0.035)), "luva", linha=0.012, bisel=0.02)
    luva = suave(0.15, elipse(0.04, 0.12, 0.5, 0.56), elipse(0.0, -0.3, 0.36, 0.22))
    ic.add(m(luva), "luva", bisel=0.18)
    ic.add(m(elipse(-0.44, -0.06, 0.18, 0.3, -0.35)), "luva", bisel=0.12)  # polegar
    ic.add(m(trilha(arco(0.04, 0.12, 0.36, math.pi * 0.95, math.pi * 0.45, 8), 0.016)), "escuro", linha=0.0,
           chapado=True, alfa=0.45)
    return ic


def espartano():  # escudo com lambda
    ic = Icone()
    ic.add(circulo(0, 0, 0.84), "bronze", bisel=0.12)
    ic.add(anel(0, 0, 0.72, 0.05), "ouro", linha=0.016, bisel=0.04)
    ic.add(circulo(0, 0, 0.62), "vermelho", linha=0.016, bisel=0.08)
    lam = uniao(segmento(-0.3, -0.38, 0.0, 0.38, 0.075), segmento(0.3, -0.38, 0.0, 0.38, 0.075))
    ic.add(lam, "bronze", linha=0.02, bisel=0.05)
    return ic


def tita_de_ferro():  # kettlebell
    ic = Icone()
    ic.add(menos(caixa(0, 0.42, 0.36, 0.36, raio=0.3), caixa(0, 0.38, 0.2, 0.22, raio=0.17)), "ferro", bisel=0.1)
    corpo = menos(circulo(0, -0.24, 0.6), caixa(0, -0.92, 0.6, 0.12))
    ic.add(corpo, "ferro", bisel=0.18)
    ic.add(caixa(0, -0.78, 0.36, 0.035, raio=0.02), "ferro", linha=0.014, bisel=0.02)
    ic.add(elipse(-0.24, 0.0, 0.12, 0.07, 0.6), "aco", linha=0.0, bisel=0.03, alfa=0.5)
    return ic


def gota_de_fogo(cx, cy, r, alto, ang=0.0):
    return mover(suave(r * 0.6, circulo(cx, cy, r), poligono([(cx - r * 0.9, cy + r * 0.2), (cx, cy + alto),
                                                               (cx + r * 0.9, cy + r * 0.2)])), ang=ang, cx=cx, cy=cy)


def barbaro():  # chama
    ic = Icone().aura((255, 120, 20), 0.12, 0.55)
    fora = suave(0.1, gota_de_fogo(0, -0.3, 0.5, 1.3), gota_de_fogo(-0.36, -0.36, 0.3, 0.7, 0.4),
                 gota_de_fogo(0.38, -0.34, 0.3, 0.8, -0.35))
    ic.add(fora, "fogo", bisel=0.2)
    ic.add(suave(0.08, gota_de_fogo(0.02, -0.42, 0.3, 0.68), gota_de_fogo(-0.16, -0.46, 0.16, 0.36, 0.3)), "brasa",
           linha=0.014, bisel=0.12)
    return ic


def samurai():  # katana
    ic = Icone()
    a = 0.785
    m = lambda f: mover(f, 0, 0, a)  # noqa: E731
    lam = poligono([(-0.05, -0.18), (0.05, -0.18), (0.075, 0.6), (0.02, 0.94), (-0.05, 0.74)])
    ic.add(m(lam), "aco", bisel=0.05)
    ic.add(m(segmento(-0.02, -0.12, 0.02, 0.7, 0.01)), "branco", linha=0.0, chapado=True, alfa=0.6)
    ic.add(m(elipse(0, -0.22, 0.2, 0.06)), "ouro", bisel=0.04)  # tsuba
    ic.add(m(caixa(0, -0.55, 0.06, 0.3, raio=0.04)), "escuro", bisel=0.04)
    for i in range(5):
        y = -0.32 - i * 0.11
        ic.add(m(poligono([(-0.06, y), (0.0, y - 0.05), (0.06, y), (0.0, y + 0.05)])), "vinho", linha=0.008, bisel=0.02)
    ic.add(m(caixa(0, -0.88, 0.07, 0.04, raio=0.02)), "ouro", bisel=0.03)
    return ic


def jay_cutelo():  # troféu
    ic = Icone()
    for s in (-1, 1):
        ic.add(menos(anel(s * 0.44, 0.34, 0.2, 0.05), caixa(s * 0.2, 0.34, 0.14, 0.4)), "ouro", bisel=0.05)
    taca = suave(0.05, corte(circulo(0, 0.42, 0.5), caixa(0, 0.2, 0.6, 0.42)), caixa(0, 0.68, 0.5, 0.06))
    ic.add(taca, "ouro", bisel=0.16)
    ic.add(caixa(0, -0.26, 0.08, 0.2), "ouro", bisel=0.06)
    ic.add(caixa(0, -0.5, 0.3, 0.07, raio=0.03), "ouro", bisel=0.05)
    ic.add(caixa(0, -0.66, 0.42, 0.11, raio=0.03), "madeira", bisel=0.06)
    ic.add(estrela(0, 0.3, 0.17, 0.075, 5), "brasa", linha=0.014, bisel=0.04)
    return ic


def big_ramao():  # anilha enorme
    ic = Icone()
    furos = uniao(*[circulo(math.cos(a) * 0.48, math.sin(a) * 0.48, 0.11) for a in (math.pi / 4, 3 * math.pi / 4,
                                                                                  5 * math.pi / 4, 7 * math.pi / 4)])
    ic.add(menos(circulo(0, 0, 0.86), circulo(0, 0, 0.12), furos), "ferro", bisel=0.12)
    ic.add(menos(anel(0, 0, 0.7, 0.03), furos), "aco", linha=0.0, bisel=0.02, alfa=0.7)
    ic.add(anel(0, 0, 0.17, 0.05), "aco", linha=0.014, bisel=0.03)
    return ic


def kai_grenade():  # granada
    ic = Icone()
    ic.add(anel(0.36, 0.56, 0.14, 0.035), "aco", bisel=0.03)  # argola do pino
    ic.add(poligono([(0.06, 0.6), (0.2, 0.66), (0.5, 0.2), (0.44, 0.12)]), "aco", bisel=0.04)  # alavanca
    ic.add(caixa(0, 0.52, 0.16, 0.12, raio=0.03), "aco", bisel=0.05)
    corpo = elipse(0, -0.18, 0.48, 0.6)
    ic.add(corpo, "oliva", bisel=0.18)
    for y in (0.08, -0.18, -0.44):
        ic.add(corte(corpo, caixa(0, y, 0.6, 0.016)), "escuro", linha=0.0, chapado=True, alfa=0.6)
    for x in (-0.18, 0.18):
        ic.add(corte(corpo, caixa(x, -0.18, 0.016, 0.7)), "escuro", linha=0.0, chapado=True, alfa=0.6)
    return ic


def chris_bumpstrong():  # coroa
    ic = Icone()
    pontas = poligono([(-0.66, -0.28), (-0.7, 0.42), (-0.36, 0.06), (0.0, 0.58), (0.36, 0.06), (0.7, 0.42), (0.66, -0.28)])
    ic.add(pontas, "ouro", bisel=0.12)
    ic.add(caixa(0, -0.4, 0.68, 0.16, raio=0.05), "ouro", bisel=0.08)
    for x, y in ((-0.7, 0.46), (0.0, 0.62), (0.7, 0.46)):
        ic.add(circulo(x, y, 0.08), "ouro", bisel=0.05)
    ic.add(circulo(0, -0.4, 0.09), "rubi", linha=0.014, bisel=0.06)
    for s in (-1, 1):
        ic.add(circulo(s * 0.38, -0.4, 0.07), "safira", linha=0.014, bisel=0.05)
    ic.add(poligono([(0, 0.32), (0.08, 0.18), (0, 0.04), (-0.08, 0.18)]), "verde_gema", linha=0.014, bisel=0.04)
    return ic


def ronnie_colemao():  # touro
    ic = Icone()
    for s in (-1, 1):
        ic.add(trilha([(s * 0.3, 0.24), (s * 0.62, 0.3), (s * 0.82, 0.52), (s * 0.78, 0.78)], [0.13, 0.11, 0.07, 0.02]),
               "osso", bisel=0.06)
    cabeca = suave(0.12, poligono([(-0.44, 0.34), (0.44, 0.34), (0.26, -0.5), (-0.26, -0.5)]), circulo(0, 0.18, 0.36))
    ic.add(cabeca, "marrom", bisel=0.14)
    for s in (-1, 1):
        ic.add(elipse(s * 0.56, 0.12, 0.18, 0.08, s * -0.4), "marrom", bisel=0.05)  # orelhas
        ic.add(elipse(s * 0.18, 0.08, 0.07, 0.05, s * 0.3), "escuro", linha=0.012, bisel=0.02)
    ic.add(elipse(0, -0.42, 0.26, 0.17), "pele", bisel=0.06)  # focinho
    for s in (-1, 1):
        ic.add(circulo(s * 0.1, -0.42, 0.04), "escuro", linha=0.0, bisel=0.02)
    ic.add(menos(anel(0, -0.6, 0.12, 0.03), caixa(0, -0.5, 0.06, 0.06)), "ouro", linha=0.014, bisel=0.03)
    return ic


def eddie_halk():  # máscara de demônio
    ic = Icone()
    for s in (-1, 1):
        ic.add(trilha([(s * 0.28, 0.4), (s * 0.5, 0.6), (s * 0.52, 0.88)], [0.14, 0.09, 0.02]), "osso", bisel=0.06)
    rosto = suave(0.1, elipse(0, 0.06, 0.56, 0.6), poligono([(-0.42, -0.2), (0.42, -0.2), (0.0, -0.82)]))
    ic.add(rosto, "vermelho", bisel=0.16)
    for s in (-1, 1):
        ic.add(poligono([(s * 0.06, 0.12), (s * 0.4, 0.26), (s * 0.34, 0.06)]), "amarelo", linha=0.016, bisel=0.03)
        ic.add(segmento(s * 0.08, 0.32, s * 0.42, 0.42, 0.035), "vinho", linha=0.012, bisel=0.02)  # sobrancelhas
    boca = poligono([(-0.3, -0.24), (0.3, -0.24), (0.22, -0.42), (-0.22, -0.42)])
    ic.add(boca, "escuro", linha=0.016, bisel=0.03)
    for x in (-0.18, 0.0, 0.18):
        ic.add(poligono([(x - 0.06, -0.24), (x + 0.06, -0.24), (x, -0.36)]), "osso", linha=0.01, bisel=0.02)
    return ic


def a_montanha():
    ic = Icone()
    ic.add(poligono([(-0.1, -0.6), (0.38, 0.32), (0.88, -0.6)]), "pedra", bisel=0.1)
    ic.add(poligono([(-0.88, -0.6), (-0.22, 0.72), (0.46, -0.6)]), "pedra", bisel=0.12)
    ic.add(poligono([(-0.22, 0.72), (-0.42, 0.32), (-0.3, 0.38), (-0.2, 0.26), (-0.08, 0.38), (0.0, 0.28)]), "neve",
           linha=0.016, bisel=0.05)
    ic.add(poligono([(0.38, 0.32), (0.26, 0.09), (0.34, 0.13), (0.42, 0.04), (0.5, 0.1)]), "neve", linha=0.016, bisel=0.04)
    ic.add(caixa(0, -0.66, 0.92, 0.08, raio=0.04), "folha", bisel=0.05)
    return ic


def arnoldao():  # coroa de louros com estrela (o campeão do mundo)
    ic = Icone()
    for s in (-1, 1):
        ic.add(trilha([(s * x, y) for x, y in arco(0, 0.02, 0.62, -math.pi * 0.42, math.pi * 0.42, 10)], 0.03), "ouro",
               bisel=0.03)
        for i in range(7):
            a = -math.pi * 0.36 + i * math.pi * 0.12
            cx, cy = s * math.cos(a) * 0.62, 0.02 + math.sin(a) * 0.62
            ang = a + math.pi / 2 if s > 0 else math.pi / 2 - a
            ic.add(elipse(cx + s * math.cos(a) * 0.1, cy + math.sin(a) * 0.1, 0.17, 0.07, ang + s * 0.5), "ouro",
                   linha=0.016, bisel=0.05)
    ic.add(menos(caixa(0, -0.66, 0.16, 0.08, raio=0.03), caixa(0, -0.66, 0.01, 0.1)), "vermelho", bisel=0.04)
    ic.add(estrela(0, 0.04, 0.38, 0.16, 5), "ouro", bisel=0.1)
    return ic


def hercules():
    return cabeca_leao(Icone(), 0, 0.0, 1.0)


def ares():
    return elmo_corintio(Icone(), "bronze", "vermelho", 0, -0.06, 0.92)


def thor():
    ic = Icone().aura((70, 170, 255), 0.16, 0.75)
    ic.add(raio_forma(0.95, 0.02, 0), "raio_azul", bisel=0.12)
    ic.add(raio_forma(0.55, 0.02, 0.02), "branco", linha=0.0, bisel=0.05, alfa=0.55)
    return ic


def atlas():  # o mundo nas costas: o globo erguido por dois braços
    ic = Icone()
    for s in (-1, 1):
        ic.add(trilha([(s * 0.66, -0.92), (s * 0.6, -0.6), (s * 0.5, -0.34)], [0.13, 0.12, 0.11]), "pele", bisel=0.08)
        ic.add(elipse(s * 0.46, -0.3, 0.16, 0.12, s * -0.6), "pele", bisel=0.06)
    ic.add(circulo(0, 0.18, 0.56), "mar", bisel=0.18)
    terra = corte(circulo(0, 0.18, 0.56), uniao(elipse(-0.2, 0.38, 0.22, 0.14, 0.4), elipse(0.24, 0.0, 0.16, 0.24, -0.3),
                                                 elipse(-0.14, -0.12, 0.1, 0.12)))
    ic.add(terra, "folha", linha=0.012, bisel=0.05)
    ic.add(corte(circulo(0, 0.18, 0.56), borda(elipse(0, 0.18, 0.24, 0.56), 0.02)), "ouro", linha=0.0, bisel=0.02)
    ic.add(corte(circulo(0, 0.18, 0.56), borda(elipse(0, 0.18, 0.56, 0.2), 0.02)), "ouro", linha=0.0, bisel=0.02)
    ic.add(anel(0, 0.18, 0.56, 0.035), "ouro", linha=0.014, bisel=0.03)
    return ic


def zeus():
    ic = Icone().aura((255, 210, 80), 0.16, 0.75)
    ic.add(raio_forma(1.0, 0.0, 0.0), "ouro", bisel=0.12)
    ic.add(raio_forma(0.56, 0.0, 0.02), "brasa", linha=0.0, bisel=0.06, alfa=0.6)
    return ic


def o_criador():  # cubo geométrico roxo
    ic = Icone().aura((170, 90, 255), 0.18, 0.85)
    r = 0.72
    c = [(0, 0)] + [(math.cos(math.pi / 2 + i * math.pi / 3) * r, math.sin(math.pi / 2 + i * math.pi / 3) * r) for i in range(6)]
    topo = poligono([c[0], c[6], c[1], c[2]])
    esq = poligono([c[0], c[2], c[3], c[4]])
    dir_ = poligono([c[0], c[4], c[5], c[6]])
    ic.add(topo, "roxo_claro", linha=0.02, bisel=0.06)
    ic.add(esq, "roxo", linha=0.02, bisel=0.06)
    ic.add(dir_, "roxo_escuro", linha=0.02, bisel=0.06)
    for a, b in ((c[0], c[2]), (c[0], c[4]), (c[0], c[6])):
        ic.add(segmento(a[0], a[1], b[0], b[1], 0.018), "branco", linha=0.0, bisel=0.01, chapado=True, alfa=0.75)
    ic.add(estrela(0, 0, 0.13, 0.04, 4, ang=0), "branco", linha=0.0, bisel=0.02)
    return ic


# =============================================================================================== loja
def forca_dobro():
    ic = braco_forte(Icone(), 0.12, 0.08, 0.92)
    return numero_x2(ic, -0.5, -0.52, 0.85)


def estamina_dobro():
    ic = Icone()
    coracao = suave(0.04, circulo(-0.26, 0.22, 0.34), circulo(0.26, 0.22, 0.34),
                    poligono([(-0.56, 0.1), (0.56, 0.1), (0.0, -0.66)]))
    ic.add(mover(coracao, 0.08, 0.1), "vermelho", bisel=0.16)
    ic.add(elipse(-0.24, 0.42, 0.12, 0.07, 0.5), "branco", linha=0.0, bisel=0.03, alfa=0.55)
    return numero_x2(ic, -0.5, -0.52, 0.85)


def supino_ouro():
    ic = Icone()
    ic.add(caixa(0, -0.42, 0.5, 0.08, raio=0.03), "couro", bisel=0.05)  # banco
    for s in (-1, 1):
        ic.add(caixa(s * 0.36, -0.66, 0.05, 0.18), "ferro", bisel=0.03)
        ic.add(caixa(s * 0.36, -0.1, 0.04, 0.28), "ferro", bisel=0.03)  # suporte
    ic.add(segmento(-0.9, 0.2, 0.9, 0.2, 0.05), "ouro", bisel=0.04)
    for s in (-1, 1):
        ic.add(caixa(s * 0.62, 0.2, 0.08, 0.36, raio=0.04), "ouro", bisel=0.08)
        ic.add(caixa(s * 0.76, 0.2, 0.06, 0.26, raio=0.03), "ouro", bisel=0.06)
    return ic


def sandalias_hermes():  # pé de perfil com a sandália amarrada e a asa no calcanhar
    ic = Icone()
    for ang, comp in ((1.2, 0.46), (0.9, 0.56), (0.6, 0.54), (0.3, 0.44)):  # asa
        ic.add(mover(elipse(-0.42 - comp * 0.5, 0.1, comp * 0.5, 0.09), ang=-ang, cx=-0.42, cy=0.1), "branco",
               linha=0.016, bisel=0.06)
    pe = suave(0.12, poligono([(-0.4, 0.62), (-0.06, 0.62), (0.0, 0.1), (0.6, -0.26), (0.66, -0.44), (-0.56, -0.44),
                               (-0.52, -0.1)]), circulo(-0.42, -0.28, 0.18), circulo(0.58, -0.34, 0.12))
    ic.add(pe, "pele", bisel=0.12)
    ic.add(caixa(0.04, -0.52, 0.72, 0.08, raio=0.05), "couro", bisel=0.05)  # sola
    for a, b in (((-0.5, -0.3), (0.0, 0.05)), ((-0.1, -0.42), (0.2, -0.05)), ((0.2, -0.44), (0.42, -0.2)),
                 ((-0.42, 0.3), (-0.02, 0.36)), ((-0.42, 0.1), (0.0, 0.2))):
        ic.add(segmento(a[0], a[1], b[0], b[1], 0.04), "ouro", linha=0.014, bisel=0.03)
    ic.add(circulo(-0.06, 0.06, 0.06), "ouro", linha=0.012, bisel=0.03)
    return ic


def colar_hercules():
    ic = Icone()
    pts = arco(0, 0.26, 0.6, math.pi * 1.04, math.pi * 1.96, 15)
    ic.add(trilha(arco(0, 0.26, 0.6, math.pi * 1.0, math.pi * 2.0, 20), 0.02), "ouro", linha=0.012, bisel=0.02)
    for i, (x, y) in enumerate(pts):
        ic.add(circulo(x, y, 0.055), "ouro" if i % 2 else "rubi", linha=0.012, bisel=0.03)
    ic.add(circulo(0, -0.4, 0.44), "ouro", bisel=0.1)
    cabeca_leao(ic, 0, -0.4, 0.42)
    return ic


def elmo():
    return elmo_corintio(Icone(), "ferro", "escuro", 0, -0.06, 0.92)


def manto_leao():
    ic = Icone()
    pts = [(-0.34, 0.3), (0.34, 0.3), (0.72, -0.78)]
    for i in range(7):  # barra recortada
        x = 0.72 - i * 0.24
        pts.append((x - 0.12, -0.62 if i % 2 == 0 else -0.86))
    pts.append((-0.72, -0.78))
    ic.add(poligono(pts), "juba", bisel=0.14)
    for s in (-1, 1):
        ic.add(trilha([(s * 0.4, 0.14), (s * 0.66, -0.06), (s * 0.7, -0.3)], [0.11, 0.09, 0.06]), "juba", bisel=0.06)  # patas
    cabeca_leao(ic, 0, 0.42, 0.52)
    return ic


ICONES = {
    "Sedentario": sedentario, "Frango": frango, "Iniciante": iniciante, "RatoDeEsteira": rato_de_esteira,
    "Estagiario": estagiario, "Marombeiro": marombeiro, "Gladiador": gladiador, "Viking": viking,
    "Lutador": lutador, "Espartano": espartano, "TitaDeFerro": tita_de_ferro, "Barbaro": barbaro,
    "SamuraiDeAco": samurai, "JayCutelo": jay_cutelo, "BigRamao": big_ramao, "KaiGrenade": kai_grenade,
    "ChrisBumpstrong": chris_bumpstrong, "RonnieColemao": ronnie_colemao, "EddieHalk": eddie_halk,
    "AMontanha": a_montanha, "Arnoldao": arnoldao, "Hercules": hercules, "Ares": ares, "Thor": thor,
    "Atlas": atlas, "Zeus": zeus, "OCriador": o_criador,
    # loja
    "ForcaDobro": forca_dobro, "EstaminaDobro": estamina_dobro, "SupinoOuro": supino_ouro,
    "SandaliasHermes": sandalias_hermes, "ColarHercules": colar_hercules, "Elmo": elmo, "MantoLeao": manto_leao,
}


def main():
    from PIL import Image

    saida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, "saida")
    so = set(sys.argv[2].split(",")) if len(sys.argv) > 2 else None
    os.makedirs(saida, exist_ok=True)
    feitas = []
    for nome, f in ICONES.items():
        if so and nome not in so:
            continue
        im = salvar(f().pintar(), os.path.join(saida, nome + ".png"))
        feitas.append((nome, im))
        print("ok", nome)
    # folha de conferência: cada ícone grande e pequeno (48 px), em fundo escuro e claro
    col = 7
    lin = math.ceil(len(feitas) / col)
    folha = Image.new("RGBA", (col * 200, lin * 200), (40, 34, 30, 255))
    for i, (nome, im) in enumerate(feitas):
        x, y = (i % col) * 200, (i // col) * 200
        if (i // col + i % col) % 2:
            folha.paste((70, 60, 54, 255), (x, y, x + 200, y + 200))
        folha.alpha_composite(im.resize((140, 140), Image.LANCZOS), (x + 4, y + 4))
        folha.alpha_composite(im.resize((48, 48), Image.LANCZOS), (x + 146, y + 146))
    folha.save(os.path.join(saida, "folha.png"))


if __name__ == "__main__":
    main()
