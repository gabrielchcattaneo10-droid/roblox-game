"""Ícones da interface (menu, atributos, prêmios, botões) e as texturas do OLYMPUS (mármore escuro e meandro), no
mesmo estilo dos ícones das classes (sdf.py). Ver docs/icones.md, seção "Interface".

Uso (numpy e pillow num venv):
  python -I tools/icones/interface.py [pasta_de_saida]   -> um PNG por ícone, marmore.png, meandro.png e folha_ui.png
"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from sdf import *  # noqa: E402,F401,F403
from gerar import arco, braco_forte, raio_forma, jay_cutelo, gota_de_fogo  # noqa: E402


def m_(f, dx=0.0, dy=0.0, ang=0.0, esc=1.0):
    return mover(f, dx, dy, ang, esc)


# ------------------------------------------------------------------------------------------------ algarismos 1 2 3
def algarismo(n, cx, cy, h, r):
    """Desenha 1, 2 ou 3 com traços (nada de fonte)."""
    s = h / 2
    if n == 1:
        return uniao(segmento(cx, cy - s, cx, cy + s, r), segmento(cx, cy + s, cx - s * 0.45, cy + s * 0.6, r),
                     segmento(cx - s * 0.4, cy - s, cx + s * 0.4, cy - s, r))
    if n == 2:
        return trilha(arco(cx, cy + s * 0.45, s * 0.5, math.pi * 0.95, -math.pi * 0.3, 9)
                      + [(cx - s * 0.5, cy - s), (cx + s * 0.55, cy - s)], r)
    return uniao(trilha(arco(cx, cy + s * 0.48, s * 0.48, math.pi * 0.9, -math.pi * 0.5, 8), r),
                 trilha(arco(cx, cy - s * 0.48, s * 0.52, math.pi * 0.5, -math.pi * 0.9, 8), r))


# ------------------------------------------------------------------------------------------------ menu
def loja():  # bolsa de moedas
    ic = Icone()
    saco = suave(0.12, circulo(0, -0.26, 0.6), poligono([(-0.3, 0.2), (0.3, 0.2), (0.16, 0.42), (-0.16, 0.42)]))
    ic.add(saco, "couro", bisel=0.18)
    ic.add(suave(0.04, elipse(-0.2, 0.6, 0.2, 0.14, 0.5), elipse(0.2, 0.6, 0.2, 0.14, -0.5)), "couro", bisel=0.08)
    ic.add(caixa(0, 0.36, 0.26, 0.06, raio=0.03), "ouro", linha=0.016, bisel=0.04)  # cordão
    ic.add(circulo(0, -0.3, 0.28), "ouro", bisel=0.1)  # dracma na frente
    ic.add(anel(0, -0.3, 0.21, 0.025), "ouro", linha=0.0, bisel=0.02, alfa=0.7)
    ic.add(caixa(0, -0.3, 0.035, 0.12), "ouro", linha=0.012, bisel=0.02)
    return ic


def atributos():  # três colunas gregas de alturas diferentes
    ic = Icone()
    ic.add(caixa(0, -0.74, 0.82, 0.08, raio=0.02), "pedra", bisel=0.05)
    for x, h, mat in ((-0.5, 0.42, "bronze"), (0.0, 0.84, "ouro"), (0.5, 0.62, "bronze")):
        topo = -0.66 + h * 1.6
        ic.add(caixa(x, (topo - 0.66) / 2, 0.16, (topo + 0.66) / 2), mat, bisel=0.08)
        for k in (-0.07, 0.0, 0.07):
            ic.add(caixa(x + k, (topo - 0.66) / 2, 0.008, (topo + 0.66) / 2 - 0.06), "escuro", linha=0.0, chapado=True, alfa=0.4)
        ic.add(caixa(x, topo + 0.05, 0.22, 0.05, raio=0.02), mat, linha=0.014, bisel=0.03)
    return ic


def missoes():  # pergaminho com selo
    ic = Icone()
    ic.add(caixa(0, 0, 0.5, 0.62, raio=0.04), "papel", bisel=0.06)
    for y in (0.62, -0.62):
        ic.add(caixa(0, y, 0.64, 0.1, raio=0.1), "madeira", bisel=0.06)
    for k in range(4):
        y = 0.34 - k * 0.2
        ic.add(caixa(-0.04 if k % 2 else 0, y, 0.34 if k % 2 else 0.38, 0.022), "marrom", linha=0.0, chapado=True, alfa=0.6)
    ic.add(circulo(0.3, -0.38, 0.18), "vinho", bisel=0.08)
    ic.add(estrela(0.3, -0.38, 0.1, 0.05, 5), "ouro", linha=0.01, bisel=0.02)
    return ic


def evento():  # espada cravada na areia
    ic = Icone()
    ic.add(corte(elipse(0, -0.78, 0.86, 0.4), caixa(0, -0.6, 1, 0.3)), "amarelo", bisel=0.12)
    ic.add(poligono([(-0.08, -0.56), (0.08, -0.56), (0.07, 0.3), (-0.07, 0.3)]), "aco", bisel=0.05)
    ic.add(segmento(0, -0.5, 0, 0.26, 0.012), "branco", linha=0.0, chapado=True, alfa=0.6)
    ic.add(caixa(0, 0.34, 0.34, 0.06, raio=0.04), "ouro", bisel=0.04)
    ic.add(caixa(0, 0.56, 0.06, 0.18, raio=0.03), "couro", bisel=0.04)
    ic.add(circulo(0, 0.8, 0.09), "ouro", bisel=0.05)
    for x in (-0.36, 0.4):
        ic.add(circulo(x, -0.48, 0.05), "amarelo", linha=0.012, bisel=0.02)
    return ic


def classe():  # frontão de templo
    ic = Icone()
    ic.add(poligono([(-0.84, 0.3), (0.84, 0.3), (0.0, 0.78)]), "ouro", bisel=0.1)
    ic.add(poligono([(-0.5, 0.36), (0.5, 0.36), (0.0, 0.64)]), "bronze", linha=0.014, bisel=0.04)
    ic.add(caixa(0, 0.22, 0.86, 0.07), "ouro", bisel=0.04)
    for x in (-0.6, -0.2, 0.2, 0.6):
        ic.add(caixa(x, -0.28, 0.12, 0.42), "branco", bisel=0.06)
        ic.add(caixa(x, -0.28, 0.008, 0.38), "pedra", linha=0.0, chapado=True, alfa=0.5)
    ic.add(caixa(0, -0.76, 0.9, 0.07), "ouro", bisel=0.04)
    return ic


def inventario():  # baú
    ic = Icone()
    ic.add(caixa(0, -0.3, 0.78, 0.4, raio=0.05), "madeira", bisel=0.1)
    ic.add(corte(caixa(0, 0.1, 0.78, 0.4, raio=0.05), elipse(0, -0.02, 0.8, 0.56)), "madeira", bisel=0.12)
    for x in (-0.5, 0.5):
        ic.add(caixa(x, -0.12, 0.08, 0.6), "ouro", linha=0.014, bisel=0.04)
    ic.add(caixa(0, 0.08, 0.8, 0.05), "ouro", linha=0.014, bisel=0.03)
    ic.add(caixa(0, -0.04, 0.14, 0.16, raio=0.03), "ouro", bisel=0.05)
    ic.add(circulo(0, -0.02, 0.04), "escuro", linha=0.0, chapado=True)
    return ic


def recepcao():  # sino de bronze
    ic = Icone()
    ic.add(anel(0, 0.7, 0.12, 0.04), "bronze", bisel=0.03)
    sino = suave(0.1, corte(circulo(0, 0.18, 0.44), caixa(0, 0.4, 0.5, 0.3)),
                 poligono([(-0.44, 0.18), (0.44, 0.18), (0.66, -0.46), (-0.66, -0.46)]))
    ic.add(sino, "bronze", bisel=0.16)
    ic.add(caixa(0, -0.5, 0.74, 0.08, raio=0.04), "ouro", bisel=0.05)
    ic.add(circulo(0, -0.66, 0.11), "ouro", bisel=0.05)
    ic.add(elipse(-0.2, 0.2, 0.08, 0.2, -0.2), "brasa", linha=0.0, bisel=0.03, alfa=0.35)
    return ic


def marquinho():  # haltere de ouro
    ic = Icone()
    g = -0.55
    m = lambda f: mover(f, 0, 0, g)  # noqa: E731
    ic.add(m(segmento(-0.62, 0, 0.62, 0, 0.07)), "aco", bisel=0.05)
    for s in (-1, 1):
        ic.add(m(caixa(s * 0.36, 0, 0.12, 0.36, raio=0.06)), "ouro", bisel=0.08)
        ic.add(m(caixa(s * 0.55, 0, 0.08, 0.26, raio=0.05)), "bronze", bisel=0.06)
    return ic


def config():  # engrenagem de bronze
    ic = Icone()
    dentes = uniao(*[mover(caixa(0, 0.68, 0.13, 0.16, raio=0.03), ang=i * math.pi / 4) for i in range(8)])
    ic.add(menos(uniao(circulo(0, 0, 0.6), dentes), circulo(0, 0, 0.22)), "bronze", bisel=0.12)
    ic.add(anel(0, 0, 0.4, 0.03), "ouro", linha=0.0, bisel=0.02, alfa=0.7)
    return ic


# ------------------------------------------------------------------------------------------------ atributos
def dinheiro():  # pilha de dracmas
    ic = Icone()
    for k in range(4):
        y = -0.62 + k * 0.16
        ic.add(elipse(-0.24, y, 0.48, 0.16), "ouro", bisel=0.06)
    ic.add(circulo(0.34, 0.22, 0.46), "ouro", bisel=0.12)
    ic.add(anel(0.34, 0.22, 0.36, 0.03), "ouro", linha=0.0, bisel=0.02, alfa=0.7)
    ic.add(uniao(elipse(0.34, 0.26, 0.13, 0.18), circulo(0.27, 0.36, 0.05), circulo(0.41, 0.36, 0.05)), "bronze",
           linha=0.012, bisel=0.04)  # coruja de Atena
    return ic


def coracao_forma(dx=0.0, dy=0.0, esc=1.0):
    return mover(suave(0.04, circulo(-0.26, 0.22, 0.34), circulo(0.26, 0.22, 0.34),
                       poligono([(-0.56, 0.1), (0.56, 0.1), (0.0, -0.66)])), dx, dy, 0, esc)


def estamina():
    ic = Icone()
    ic.add(coracao_forma(0, 0.06, 1.15), "vermelho", bisel=0.16)
    ic.add(elipse(-0.3, 0.44, 0.13, 0.08, 0.5), "branco", linha=0.0, bisel=0.03, alfa=0.55)
    return ic


def forca():
    return braco_forte(Icone(), 0.06, 0.02, 1.05)


def regen():  # gota verde com o "+"
    ic = Icone()
    gota = suave(0.2, circulo(0, -0.22, 0.56), poligono([(-0.44, 0.02), (0.0, 0.9), (0.44, 0.02)]))
    ic.add(gota, "verde_gema", bisel=0.18)
    ic.add(uniao(caixa(0, -0.2, 0.26, 0.07, raio=0.03), caixa(0, -0.2, 0.07, 0.26, raio=0.03)), "branco",
           linha=0.016, bisel=0.04)
    return ic


def altura():  # coluna com régua
    ic = Icone()
    ic.add(caixa(-0.18, 0, 0.22, 0.66), "branco", bisel=0.08)
    for k in (-0.1, 0.0, 0.1):
        ic.add(caixa(-0.18 + k, 0, 0.008, 0.6), "pedra", linha=0.0, chapado=True, alfa=0.5)
    ic.add(caixa(-0.18, 0.74, 0.32, 0.08, raio=0.02), "branco", bisel=0.04)
    ic.add(caixa(-0.18, -0.74, 0.32, 0.08, raio=0.02), "branco", bisel=0.04)
    ic.add(caixa(0.5, 0, 0.12, 0.82, raio=0.03), "ouro", bisel=0.05)
    for k in range(9):
        y = -0.72 + k * 0.18
        w = 0.08 if k % 2 else 0.05
        ic.add(caixa(0.44 + w, y, w, 0.014), "marrom", linha=0.0, chapado=True)
    return ic


def dado():  # dado de marfim
    ic = Icone()
    ic.add(mover(caixa(0, 0, 0.6, 0.6, raio=0.16), ang=0.2), "osso", bisel=0.14)
    for x, y in ((-0.3, 0.3), (0.0, 0.0), (0.3, -0.3), (-0.3, -0.3), (0.3, 0.3)):
        ic.add(mover(circulo(x, y, 0.09), ang=0.2), "vinho", linha=0.0, bisel=0.04)
    return ic


def trofeu():
    return jay_cutelo()


def medalha(n, metal):
    def f():
        ic = Icone()
        ic.add(poligono([(-0.4, 0.92), (-0.12, 0.92), (0.1, 0.2), (-0.16, 0.2)]), "vinho", bisel=0.04)
        ic.add(poligono([(0.4, 0.92), (0.12, 0.92), (-0.1, 0.2), (0.16, 0.2)]), "vinho", bisel=0.04)
        ic.add(circulo(0, -0.22, 0.6), metal, bisel=0.14)
        ic.add(anel(0, -0.22, 0.48, 0.03), metal, linha=0.0, bisel=0.02, alfa=0.7)
        ic.add(algarismo(n, 0, -0.22, 0.56, 0.065), "escuro", linha=0.0, bisel=0.03, alfa=0.85)
        return ic

    return f


def lira():  # lira grega
    ic = Icone()
    for s in (-1, 1):
        braco = trilha([(s * 0.2, -0.56), (s * 0.5, -0.3), (s * 0.56, 0.1), (s * 0.4, 0.46), (s * 0.48, 0.74),
                        (s * 0.64, 0.8)], [0.09, 0.09, 0.08, 0.07, 0.06, 0.06])
        ic.add(braco, "ouro", bisel=0.08)
    ic.add(caixa(0, 0.5, 0.5, 0.05, raio=0.03), "madeira", bisel=0.03)
    ic.add(elipse(0, -0.6, 0.36, 0.16), "ouro", bisel=0.08)
    for x in (-0.2, -0.07, 0.07, 0.2):
        ic.add(segmento(x, 0.46, x * 0.8, -0.52, 0.012), "branco", linha=0.006, bisel=0.01)
    return ic


def olho():
    ic = Icone()
    amendoa = corte(circulo(0, -0.42, 0.86), circulo(0, 0.42, 0.86))
    ic.add(amendoa, "branco", bisel=0.08)
    ic.add(circulo(0, 0, 0.3), "mar", linha=0.016, bisel=0.06)
    ic.add(circulo(0, 0, 0.13), "escuro", linha=0.0, bisel=0.02)
    ic.add(circulo(-0.08, 0.08, 0.05), "branco", linha=0.0, chapado=True)
    return ic


def olho_fechado():
    ic = Icone()
    ic.add(trilha(arco(0, 0.42, 0.86, -math.pi * 0.2, -math.pi * 0.8, 14), 0.06), "branco", bisel=0.04)
    for a in (-0.62, -0.5, -0.38):
        x, y = math.cos(a * math.pi) * 0.86, 0.42 + math.sin(a * math.pi) * 0.86
        ic.add(segmento(x, y, x * 1.2, y - 0.22, 0.04), "branco", linha=0.014, bisel=0.02)
    return ic


def visto():
    ic = Icone()
    ic.add(trilha([(-0.6, 0.02), (-0.18, -0.46), (0.66, 0.5)], 0.14), "verde_gema", bisel=0.1)
    return ic


def livro():  # livro aberto (tutorial)
    ic = Icone()
    for s in (-1, 1):
        ic.add(poligono([(0, -0.5), (s * 0.86, -0.38), (s * 0.86, 0.5), (0, 0.38)]), "vinho", bisel=0.05)
        ic.add(poligono([(0, -0.42), (s * 0.76, -0.3), (s * 0.76, 0.56), (0, 0.46)]), "papel", linha=0.016, bisel=0.04)
        for k in range(4):
            y = 0.3 - k * 0.18
            ic.add(segmento(s * 0.14, y, s * 0.62, y + 0.05, 0.016), "marrom", linha=0.0, chapado=True, alfa=0.5)
    return ic


def tocha():  # ao vivo
    ic = Icone().aura((255, 140, 30), 0.12, 0.5)
    ic.add(poligono([(-0.12, -0.92), (0.12, -0.92), (0.2, -0.1), (-0.2, -0.1)]), "madeira", bisel=0.06)
    ic.add(caixa(0, -0.08, 0.28, 0.08, raio=0.03), "bronze", bisel=0.04)
    ic.add(suave(0.1, gota_de_fogo(0, 0.2, 0.3, 0.62), gota_de_fogo(-0.2, 0.14, 0.18, 0.4, 0.4),
                 gota_de_fogo(0.2, 0.14, 0.16, 0.36, -0.4)), "fogo", bisel=0.16)
    ic.add(gota_de_fogo(0.0, 0.12, 0.16, 0.3), "brasa", linha=0.012, bisel=0.08)
    return ic


def espadas():  # duas espadas cruzadas (pontos do evento)
    ic = Icone()
    for s in (-1, 1):
        a = s * 0.72
        m = lambda f, a=a: mover(f, 0, 0.04, a, 1.18)  # noqa: E731
        ic.add(m(poligono([(-0.07, -0.3), (0.07, -0.3), (0.06, 0.66), (0.0, 0.86), (-0.06, 0.66)])), "aco", bisel=0.05)
        ic.add(m(caixa(0, -0.34, 0.24, 0.05, raio=0.03)), "ouro", bisel=0.03)
        ic.add(m(caixa(0, -0.56, 0.05, 0.18, raio=0.03)), "couro", bisel=0.03)
        ic.add(m(circulo(0, -0.78, 0.07)), "ouro", bisel=0.04)
    return ic


def raio():  # força no evento / energia
    ic = Icone()
    ic.add(raio_forma(0.95), "amarelo", bisel=0.08)
    return ic


# ------------------------------------------------------------------------------------------------ botões
def estrela_cheia():
    ic = Icone()
    ic.add(estrela(0, 0.02, 0.9, 0.4, 5), "ouro", bisel=0.12)
    return ic


def estrela_vazia():
    ic = Icone()
    ic.add(estrela(0, 0.02, 0.9, 0.4, 5), "escuro", linha=0.02, bisel=0.08, alfa=0.9)
    ic.add(borda(estrela(0, 0.02, 0.82, 0.36, 5), 0.02), "bronze", linha=0.0, bisel=0.02)
    return ic


def seta():  # aponta para a direita (gira com Rotation para os outros lados)
    ic = Icone()
    ic.add(poligono([(-0.42, 0.62), (0.58, 0.0), (-0.42, -0.62)]), "ouro", bisel=0.1)
    return ic


def proxima():
    ic = Icone()
    ic.add(poligono([(-0.6, 0.56), (0.24, 0.0), (-0.6, -0.56)]), "ouro", bisel=0.1)
    ic.add(caixa(0.42, 0, 0.1, 0.56, raio=0.03), "ouro", bisel=0.06)
    return ic


def pausa():
    ic = Icone()
    for x in (-0.26, 0.26):
        ic.add(caixa(x, 0, 0.14, 0.6, raio=0.04), "ouro", bisel=0.06)
    return ic


def subir():  # evoluir: seta para cima em losango
    ic = Icone()
    ic.add(poligono([(0, 0.86), (0.62, 0.12), (0.26, 0.12), (0.26, -0.7), (-0.26, -0.7), (-0.26, 0.12), (-0.62, 0.12)]),
           "verde_gema", bisel=0.1)
    return ic


ICONES = {
    "Loja": loja, "Atributos": atributos, "Missoes": missoes, "Evento": evento, "Classe": classe,
    "Inventario": inventario, "Recepcao": recepcao, "Marquinho": marquinho, "Config": config,
    "Dinheiro": dinheiro, "Estamina": estamina, "Forca": forca, "Regen": regen, "Altura": altura, "Dado": dado,
    "Trofeu": trofeu, "Ouro": medalha(1, "ouro"), "Prata": medalha(2, "aco"), "Bronze": medalha(3, "bronze"),
    "Lira": lira, "Olho": olho, "OlhoFechado": olho_fechado, "Visto": visto, "Livro": livro, "Tocha": tocha,
    "Espadas": espadas, "Raio": raio, "EstrelaCheia": estrela_cheia, "EstrelaVazia": estrela_vazia,
    "Seta": seta, "Proxima": proxima, "Pausa": pausa, "Subir": subir,
}


# ------------------------------------------------------------------------------------------------ texturas
def ruido(n, escala, semente):
    """Ruído de valor que fecha nas bordas (a textura emenda sem costura)."""
    rng = np.random.default_rng(semente)
    g = rng.random((escala, escala))
    t = np.linspace(0, escala, n, endpoint=False)
    i0 = np.floor(t).astype(int)
    f = t - i0
    f = f * f * (3 - 2 * f)
    i1 = (i0 + 1) % escala
    a = g[np.ix_(i0, i0)] * (1 - f)[None, :] + g[np.ix_(i0, i1)] * f[None, :]
    b = g[np.ix_(i1, i0)] * (1 - f)[None, :] + g[np.ix_(i1, i1)] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def marmore(caminho, n=256):
    """Mármore escuro: fundo grafite com veios claros finos (multiplica a cor do quadro: ImageColor3)."""
    from PIL import Image

    turb = sum(ruido(n, 4 * 2 ** k, 7 + k) / 2 ** k for k in range(5))
    xs = np.linspace(0, 2 * np.pi, n, endpoint=False)
    X_, Y_ = np.meshgrid(xs, xs)
    veio = np.abs(np.sin(X_ + Y_ + turb * 5.5))  # veios diagonais tortos
    fino = np.clip(1 - veio / 0.06, 0, 1) ** 2
    medio = np.clip(1 - veio / 0.22, 0, 1) ** 3 * 0.35
    base = 0.5 + 0.16 * ruido(n, 16, 3) + 0.08 * ruido(n, 64, 5)
    v = np.clip(base + fino * 0.5 + medio * 0.6, 0, 1)
    rgb = np.stack([v * 1.0, v * 0.97, v * 1.02], axis=-1)
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB").save(caminho)


def meandro(caminho, lado=64):
    """Uma volta da grega (meandro) num quadrado transparente: repete com ScaleType Tile."""
    from PIL import Image

    N2 = 512
    xs = np.linspace(0, 1, N2)
    X_, Y_ = np.meshgrid(xs, xs[::-1])
    w = 0.085
    tracos = [
        (0.0, 0.08, 1.0, 0.08),  # base
        (0.0, 0.92, 1.0, 0.92),  # topo
        (0.12, 0.08, 0.12, 0.74), (0.12, 0.74, 0.74, 0.74), (0.74, 0.74, 0.74, 0.3), (0.74, 0.3, 0.4, 0.3),
        (0.4, 0.3, 0.4, 0.5),
    ]
    d = np.full_like(X_, 9.0)
    for ax, ay, bx, by in tracos:
        d = np.minimum(d, segmento(ax, ay, bx, by, 0)(X_, Y_))
    a = np.clip((w / 2 - d) / (1.5 / N2), 0, 1)
    rgb = np.ones((N2, N2, 3))
    img = np.concatenate([rgb, a[..., None]], axis=-1)
    im = Image.fromarray((img * 255).astype(np.uint8), "RGBA").resize((lado, lado), Image.LANCZOS)
    im.save(caminho)


def main():
    from PIL import Image

    saida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, "saida_ui")
    os.makedirs(saida, exist_ok=True)
    feitas = []
    for nome, f in ICONES.items():
        im = salvar(f().pintar(), os.path.join(saida, nome + ".png"))
        feitas.append((nome, im))
        print("ok", nome)
    marmore(os.path.join(saida, "marmore.png"))
    meandro(os.path.join(saida, "meandro.png"))
    col = 8
    lin = math.ceil(len(feitas) / col)
    folha = Image.new("RGBA", (col * 160, lin * 160), (30, 28, 33, 255))
    for i, (nome, im) in enumerate(feitas):
        x, y = (i % col) * 160, (i // col) * 160
        if (i // col + i % col) % 2:
            folha.paste((43, 40, 46, 255), (x, y, x + 160, y + 160))
        folha.alpha_composite(im.resize((110, 110), Image.LANCZOS), (x + 4, y + 4))
        folha.alpha_composite(im.resize((32, 32), Image.LANCZOS), (x + 122, y + 122))
    folha.save(os.path.join(saida, "folha_ui.png"))


if __name__ == "__main__":
    main()
