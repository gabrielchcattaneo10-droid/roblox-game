"""Monta as imagens finais da tela de carregamento a partir das camadas do olimpo.py. Ver docs/icones.md.

    python -I tools/carregamento/artes.py PASTA_DAS_CAMADAS CINZEL.ttf SAIDA

ceu (céu, sol, montanhas e nuvens paradas), templo_e e templo_d (metades), mar, nuvem_a, nuvem_b, titulo, simbolo, folha.
Cinzel: fonte livre (OFL) do Google Fonts, ofl/cinzel.
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt, gaussian_filter

ENTRA, FONTE, SAI = sys.argv[1:4]
W, H = 2048, 1152


def srgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def rampa(v, pontos):
    xs = [p[0] for p in pontos]
    cs = np.array([srgb(p[1]) for p in pontos])
    return np.stack([np.interp(v, xs, cs[:, k]) for k in range(3)], -1)


def abrir(nome):
    im = Image.open(f"{ENTRA}/{nome}.png").convert("RGBA")
    if nome != "templo" and nome != "montanhas":  # nuvens: mais claras e quentes que no render
        a = np.array(im).astype(np.float32)
        a[..., :3] = (a[..., :3] / 255) ** 0.62 * 255 * (1.04, 1.0, 0.95)
        im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    return im


def sangrar(im):
    """Pinta a cor da borda por baixo do transparente (sem isso a borda fica escura quando a imagem encolhe)."""
    a = np.array(im)
    i = distance_transform_edt(a[..., 3] < 24, return_distances=False, return_indices=True)
    a[..., :3] = a[i[0], i[1], :3]
    return Image.fromarray(a)


def salvar(nome, im):
    im.save(f"{SAI}/{nome}.png", optimize=True)
    print(nome, im.size)


# ---------------------------------------------------------------------------------------------- céu
def ceu():
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    v = y / H
    c = rampa(v, [(0, "1F55A0"), (0.2, "4488CC"), (0.4, "93C0E6"), (0.56, "F6D3A6"), (0.72, "FFC583"), (1, "E9A878")])
    sx, sy = 0.2 * W, 0.3 * H
    d = np.hypot(x - sx, y - sy) / H
    for raio, forca, cor in ((0.5, 0.42, "FFD79A"), (0.24, 0.6, "FFE7B4"), (0.075, 1.0, "FFF8E2")):
        k = (forca * np.exp(-(d / raio) ** 2))[..., None]
        c = c * (1 - k) + srgb(cor) * k
    # raios de sol largos, saindo do sol
    a = np.arctan2(y - sy, x - sx)
    r = np.zeros_like(a)
    rng = np.random.default_rng(4)
    for _ in range(26):
        g, larg = rng.uniform(-math.pi, math.pi), rng.uniform(0.012, 0.05)
        r += rng.uniform(0.3, 1) * np.exp(-(((a - g + math.pi) % (2 * math.pi) - math.pi) / larg) ** 2)
    k = (np.clip(gaussian_filter(r, 3), 0, 1) * 0.3 * np.exp(-d / 0.55))[..., None]
    c = c * (1 - k) + srgb("FFF0C8") * k
    f = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).convert("RGBA")

    def poe(nome, larg, cx, base, vira=False, alfa=1.0, tinta=None, forca=0.0):
        n = abrir(nome)
        n = n.resize((larg, larg * n.height // n.width), Image.LANCZOS)
        if vira:
            n = n.transpose(Image.FLIP_LEFT_RIGHT)
        m = np.array(n).astype(np.float32)
        if tinta:
            m[..., :3] = m[..., :3] * (1 - forca) + srgb(tinta) * forca
        m[..., 3] *= alfa
        f.alpha_composite(Image.fromarray(m.astype(np.uint8)), (max(0, int(cx * W - larg / 2)), int(base * H - n.height))) if cx * W - larg / 2 >= 0 else f.alpha_composite(
            Image.fromarray(m.astype(np.uint8)).crop((int(larg / 2 - cx * W), 0, larg, n.height)), (0, int(base * H - n.height)))

    poe("nuvem2", 1000, 0.62, 0.64, True, 0.75, "F3CFAE", 0.45)
    poe("nuvem1", 1500, 0.92, 0.72, False, 1, "F6D9BE", 0.16)
    poe("nuvem1", 1150, 0.05, 0.74, True, 1, "FFE0B4", 0.2)
    poe("nuvem3", 900, 0.4, 0.66, False, 0.8, "F6D3AE", 0.35)
    m = abrir("montanhas").resize((W, H))
    f.alpha_composite(m)
    # bruma dourada no pé das serras
    k = np.clip((v - 0.5) / 0.35, 0, 1) ** 1.3 * 0.72
    b = np.zeros((H, W, 4), np.float32)
    b[..., :3], b[..., 3] = srgb("F4CFA8"), k * 255
    f.alpha_composite(Image.fromarray(b.astype(np.uint8)))
    return f


# ---------------------------------------------------------------------------------------------- ouro em relevo
def ouro(mascara, bisel, contorno, sombra=10):
    """Letra/desenho branco sobre preto -> ouro polido: bisel iluminado de cima, contorno escuro e sombra."""
    m = np.asarray(mascara, np.float32) / 255
    d = gaussian_filter(np.minimum(distance_transform_edt(m > 0.5), bisel), 1.2)
    gy, gx = np.gradient(d)
    luz = np.clip(0.5 - gx * 0.28 - gy * 0.55, 0, 1)
    linhas = np.where(m.max(1) > 0.5)[0]
    v = np.clip((np.arange(m.shape[0]) - linhas[0]) / (linhas[-1] - linhas[0]), 0, 1)[:, None] * np.ones_like(m)
    face = rampa(v, [(0, "FFF3C4"), (0.38, "F6CC62"), (0.52, "D99A34"), (0.6, "F0BE55"), (1, "B06F22")])
    k = np.clip((luz - 0.5) * 2, -1, 1)[..., None]
    c = np.where(k > 0, face + (srgb("FFFBE6") - face) * k * 0.85, face + (srgb("6B3A12") - face) * -k * 0.8)
    fora = distance_transform_edt(m <= 0.5)
    ac = np.clip(contorno + 0.5 - fora, 0, 1)
    escuro = srgb("2A160A")
    rgb = c * m[..., None] + escuro * (1 - m[..., None])
    som = gaussian_filter(np.roll(ac, sombra // 2, 0), sombra) * 0.75
    a = ac + som * (1 - ac)
    rgb = np.where(ac[..., None] > 0.01, rgb, srgb("140A08"))
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a * 255]).astype(np.uint8))


def titulo():
    k = 2
    f = ImageFont.truetype(FONTE, 200 * k)
    f.set_variation_by_axes([800])
    im = Image.new("L", (1400 * k, 270 * k), 0)
    d = ImageDraw.Draw(im)
    esp = 9 * k
    larg = sum(f.getlength(ch) + esp for ch in "OLYMPUS") - esp
    x = (im.width - larg) / 2
    for ch in "OLYMPUS":
        d.text((x, 205 * k), ch, font=f, fill=255, anchor="ls")
        x += f.getlength(ch) + esp
    r = ouro(im, 9 * k, 4 * k, 9 * k)
    r = r.crop(r.getbbox())
    return r.resize((1024, 1024 * r.height // r.width), Image.LANCZOS)


def simbolo():
    """Frontão-montanha partido pelo raio, abraçado por dois ramos de louro."""
    n = 1024
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    p = lambda *q: [(n / 2 + x * n / 2, n / 2 - y * n / 2) for x, y in q]  # noqa: E731
    # montanha em frontão: contorno grosso e degraus embaixo
    d.polygon(p((0, 0.74), (0.6, -0.2), (-0.6, -0.2)), fill=255)
    d.polygon(p((0, 0.53), (0.42, -0.1), (-0.42, -0.1)), fill=0)
    for y, w in ((-0.27, 0.6), (-0.38, 0.5)):
        d.rectangle([*p((-w, y))[0], *p((w, y - 0.065))[0]], fill=255)
    raio = ((0.1, 0.5), (-0.2, 0.02), (-0.03, 0.02), (-0.13, -0.56), (0.22, 0.14), (0.05, 0.14), (0.19, 0.5))
    g = Image.new("L", (n, n), 0)
    ImageDraw.Draw(g).polygon(p(*raio), fill=255)
    fora = distance_transform_edt(np.asarray(g) < 128)
    im = Image.fromarray(np.where(fora < 20, 0, np.asarray(im)).astype(np.uint8))
    im = Image.fromarray(np.maximum(np.asarray(im), np.asarray(g)))
    d = ImageDraw.Draw(im)
    for s in (-1, 1):
        for i in range(8):
            a = math.radians(-82 + i * 17)
            for lado, tam in ((1, 0.2), (-1, 0.17)):
                g0 = a + math.radians(90) - lado * math.radians(34)
                bx, by = 0.8 * math.cos(a), 0.8 * math.sin(a)
                pts = []
                for t in np.linspace(0, 1, 16):
                    pts.append((t * tam, 0.042 * math.sin(math.pi * t ** 0.8)))
                pts += [(u, -w) for u, w in reversed(pts)]
                d.polygon(p(*[(s * (bx + u * math.cos(g0) - w * math.sin(g0)), by + u * math.sin(g0) + w * math.cos(g0)) for u, w in pts]), fill=255)
        ramo = [(s * 0.8 * math.cos(math.radians(t)), 0.8 * math.sin(math.radians(t))) for t in range(-88, 44, 3)]
        d.line(p(*ramo), fill=255, width=13)
    return ouro(im, 14, 10, 18).resize((384, 384), Image.LANCZOS)


def folha():
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n * 2 - 1
    t = np.clip((x + 0.9) / 1.8, 0, 1)
    meia = 0.3 * np.sin(math.pi * t ** 0.85).clip(0) ** 0.9
    w = y - 0.12 * np.sin(x * 2)
    a = np.clip((meia - np.abs(w)) * n / 4, 0, 1)
    c = rampa(np.clip(0.5 - w * 1.6 + 0.12 * np.sin((x * 9 + np.abs(w) * 12)), 0, 1), [(0, "5F7A34"), (0.5, "8CA64C"), (1, "D6CF7E")])
    veio = np.clip(1 - np.abs(w) * 60, 0, 1)[..., None]
    c = c * (1 - veio * 0.5) + srgb("E9E3A4") * veio * 0.5
    return Image.fromarray(np.dstack([c, a * 255]).clip(0, 255).astype(np.uint8)).resize((128, 128), Image.LANCZOS)


def aparar(im):
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox())


salvar("titulo", titulo())
salvar("simbolo", simbolo())
salvar("folha", folha())
if len(sys.argv) < 5:
    salvar("ceu", ceu().convert("RGB"))
    # o Roblox entrega cada imagem com no máximo 1024 px: o templo, que é o destaque, vai em duas metades nítidas
    # (2 px repetidos na emenda; as frações impressas vão para TelaCarregamento.luau)
    t = sangrar(abrir("templo").resize((W, H)))
    x0, y0, x1, y1 = t.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox()
    m = (x0 + x1) // 2
    for nome, a, b in (("templo_e", x0, m + 2), ("templo_d", m, x1)):
        salvar(nome, t.crop((a, y0, b, y1)))
        print("   x %.5f  y %.5f  larg %.5f  alt %.5f" % (a / W, y0 / H, (b - a) / W, (y1 - y0) / H))
    m = abrir("mar").resize((W, H))
    f = Image.new("RGBA", (W, H))
    # cúmulos encostados no penhasco, atrás do banco da frente (a escada fica livre)
    for nome, larg, x, base, vira in (("nuvem1", 900, -230, 1.0, False), ("nuvem1", 860, 1440, 0.99, True), ("nuvem2", 640, 330, 0.99, True), ("nuvem2", 660, 1130, 1.0, False)):
        n = abrir(nome)
        n = n.resize((larg, larg * n.height // n.width), Image.LANCZOS)
        n = n.transpose(Image.FLIP_LEFT_RIGHT) if vira else n
        g = Image.new("RGBA", (W, H))
        g.paste(n, (x, int(base * H - n.height)))
        f.alpha_composite(g)
    f.alpha_composite(m)
    salvar("mar", sangrar(f.crop((0, H - 512, W, H))))
    salvar("nuvem_a", sangrar(aparar(abrir("nuvem2"))))
    salvar("nuvem_b", sangrar(aparar(abrir("nuvem3"))))
