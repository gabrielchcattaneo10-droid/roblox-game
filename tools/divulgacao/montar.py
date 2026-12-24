"""Miniaturas (1920x1080) e propostas de ícone (512x512) da página do jogo, a partir de fotos tiradas dentro do jogo
(assets/divulgacao/fotos). Uso: python3 tools/divulgacao/montar.py"""
import math, os
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets")
FOTOS, SAIDA = os.path.join(RAIZ, "divulgacao", "fotos"), os.path.join(RAIZ, "divulgacao")

def acabamento(im):
    im = ImageEnhance.Color(im).enhance(1.12)
    im = ImageEnhance.Contrast(im).enhance(1.07)
    return im.filter(ImageFilter.UnsharpMask(2, 70, 2))

# nome -> canto esquerdo do recorte 16:9 (a foto é mais larga que 16:9)
for nome, x in {"1_esfera": 160, "2_arena": 120, "3_templo": 108, "4_escadaria": 140, "5_salao": 60, "6_coliseu": 60}.items():
    im = Image.open(os.path.join(FOTOS, nome + ".jpg")).convert("RGB")
    l = round(im.height * 16 / 9)
    x = min(x, im.width - l)
    im = acabamento(im.crop((x, 0, x + l, im.height)).resize((1920, 1080), Image.LANCZOS))
    im.save(os.path.join(SAIDA, f"miniatura_{nome}.jpg"), quality=93)

def moldura(im):
    """escurece os cantos e põe um filete dourado: o ícone se destaca em fundo claro e escuro"""
    n = im.width
    v = Image.new("L", (n, n), 0)
    ImageDraw.Draw(v).ellipse((-n * .12, -n * .12, n * 1.12, n * 1.12), fill=255)
    v = v.filter(ImageFilter.GaussianBlur(n * .09))
    im = Image.composite(im, ImageEnhance.Brightness(im).enhance(.45), v)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, n - 1, n - 1), outline=(120, 72, 24), width=round(n * .022))
    d.rectangle((round(n * .010),) * 2 + (n - 1 - round(n * .010),) * 2, outline=(240, 190, 84), width=round(n * .012))
    return im

for nome, foto, (x, y, l) in (("A_guerreiro", "icone_guerreiro", (565, 262, 578)), ("B_esfera", "1_esfera", (640, 300, 520))):
    im = Image.open(os.path.join(FOTOS, foto + ".jpg")).convert("RGB").crop((x, y, x + l, y + l)).resize((1024, 1024), Image.LANCZOS)
    moldura(acabamento(im)).resize((512, 512), Image.LANCZOS).save(os.path.join(SAIDA, f"icone_{nome}.png"))

# C: o símbolo da tela de carregamento sobre raios de sol
n = 1024
im = Image.new("RGB", (n, n), (120, 22, 34))
d = ImageDraw.Draw(im)
for k in range(24):
    if k % 2 == 0:
        a, b = math.radians(k * 15 - 7.5), math.radians(k * 15 + 7.5)
        d.polygon([(n / 2, n / 2), (n / 2 + n * math.cos(a), n / 2 + n * math.sin(a)), (n / 2 + n * math.cos(b), n / 2 + n * math.sin(b))], fill=(158, 36, 46))
luz = Image.new("L", (n, n), 0)
ImageDraw.Draw(luz).ellipse((n * .16, n * .16, n * .84, n * .84), fill=190)
im = Image.composite(Image.new("RGB", (n, n), (255, 206, 104)), im, luz.filter(ImageFilter.GaussianBlur(120)))
s = Image.open(os.path.join(RAIZ, "carregamento", "simbolo.png")).convert("RGBA")
s = s.crop(s.getbbox())
f = n * .8 / max(s.size)
s = s.resize((round(s.width * f), round(s.height * f)), Image.LANCZOS)
im.paste(s, ((n - s.width) // 2, (n - s.height) // 2), s)
moldura(im).resize((512, 512), Image.LANCZOS).save(os.path.join(SAIDA, "icone_C_simbolo.png"))
