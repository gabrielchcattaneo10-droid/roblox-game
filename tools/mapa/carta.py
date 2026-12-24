"""Desenha a carta do mapa a partir da varredura do mundo (assets/mapa/mundo.npz, feita por tools/mapa/varrer.luau).
  python -I tools/mapa/carta.py pasta      (numpy, scipy e pillow)
Sai carta.png (2 px por stud; canto noroeste em X1, Z1) e as seis folhas de 1024 px, com sobra entre elas, que
src/client/Minimapa.luau usa (a mesma conta de lá: COLUNAS e LINHAS)."""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter, median_filter, minimum_filter

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
X1, Z1, PX = -326, -261, 2
COLUNAS, LINHAS, LADO = (0, 720), (0, 570, 1140), 1024
d = np.load(os.path.join(RAIZ, "assets", "mapa", "mundo.npz"))
K, H, pal = d["K"].astype(int), d["H"].astype(np.float32) / 2 - 40, [str(s) for s in d["pal"]]
ALT, LARG = K.shape
yy, xx = np.mgrid[0:ALT, 0:LARG].astype(np.float32)


def ruido(tam, semente, oitavas=4):
    g = np.random.default_rng(semente).uniform(-1, 1, (96, 96)).astype(np.float32)
    s, p, t = 0, 1.0, 0
    for k in range(oitavas):
        s = s + p * map_coordinates(g, [yy / tam * 2 ** k + 5 * k, xx / tam * 2 ** k + 11 * k], order=1, mode="grid-wrap"); t += p; p *= 0.5
    return s / t


# ---------------------------------------------------------------- cor de cada coisa
def rgb(*c):
    return np.array(c, np.float32) / 255


GRAMA, MATA, ROCHA, NEVOA = rgb(150, 156, 104), rgb(112, 124, 78), rgb(168, 150, 122), rgb(196, 190, 160)
PALETA = np.zeros((len(pal) + 1, 3), np.float32)
tipo = np.zeros(len(pal) + 1, int)  # 0 construção, 1 grama do mundo, 2 rocha, 3 água, 4 mata, 5 vale do cenário (névoa)
for i, s in enumerate(pal, 1):
    c, mat, lugar, nome = s.split("|")
    if c == "Terrain":
        tipo[i], PALETA[i] = (1, GRAMA) if "Grass" in mat or mat == "Ground" else (2, ROCHA)
        continue
    v = np.array([int(c[j:j + 2], 16) for j in (0, 2, 4)], np.float32) / 255
    if "Montanhas" in lugar:
        tipo[i], PALETA[i] = 5, NEVOA
        continue
    if nome == "Agua" or mat == "Glass":
        tipo[i], PALETA[i] = 3, rgb(74, 138, 160)
        continue
    if nome in ("Leaf", "Trunk", "Cylinder", "Tree", "Bush") or c == "a3a2a5" and ("Jardins" in lugar or "Decoracao" in lugar or "Canteiro" in lugar):
        tipo[i], PALETA[i] = 4, rgb(96, 118, 62)
        continue
    # tinta de carta antiga: menos saturada, puxada para o pergaminho, sem branco puro nem preto
    lum = v @ [0.3, 0.55, 0.15]
    v = lum + (v - lum) * 0.82
    v = v * 0.80 + rgb(222, 200, 156) * 0.20
    PALETA[i] = np.clip(v, 0.14, 0.93)
PALETA[0], tipo[0] = GRAMA, 1
C, Tp = PALETA[K], tipo[K]
mundo = (Tp == 1) | (Tp == 2) | (Tp == 5)
mata = gaussian_filter((Tp == 4).astype(np.float32), 1.2)
C = np.stack([np.where(mundo, gaussian_filter(C[..., k], 2.0), C[..., k]) for k in range(3)], -1)

# ---------------------------------------------------------------- grama e serra pintadas à mão
n1, n2, n3 = ruido(150, 1), ruido(26, 2), ruido(5, 3, 2)
Hs = gaussian_filter(np.where(mundo, H, -15), 4)
serra = np.clip((gaussian_filter(H, 14) - 6) / 26, 0, 1) * mundo
C = np.where((Tp == 1)[..., None], C * (1 + 0.10 * n1 + 0.07 * n2)[..., None] + (n1 * 0.02)[..., None] * rgb(255, 210, 90), C)
C = C * (1 - serra[..., None] * 0.55) + ROCHA * (serra * 0.55)[..., None]
gy, gx = np.gradient(gaussian_filter(H, 7))
encosta = np.clip((-gx - gy) * 1.6, -0.30, 0.30) * np.clip((gaussian_filter(H, 14) - 2) / 8, 0, 1) * mundo
C = C * (1 + encosta)[..., None]
curva = np.abs(((gaussian_filter(H, 9) - 3) / 12) % 1 - 0.5) > 0.465  # curvas de nível na serra
C = np.where((curva & mundo & (gaussian_filter(H, 14) > 3))[..., None], C * 0.86, C)

# ---------------------------------------------------------------- luz e sombra pela altura
Hc = np.where(mundo, np.minimum(H, 2.0), H)
Hc = median_filter(Hc, 3)
sombra = np.zeros_like(Hc)
for k in range(1, 15):  # o sol vem do noroeste; a sombra anda 0,42 stud por stud de altura
    alto = np.roll(Hc, (k, k), (0, 1)) - Hc
    sombra = np.maximum(sombra, np.clip(alto / (k * 1.15) - 0.55, 0, 1) * np.clip(alto / 2.0, 0, 1))
sombra = gaussian_filter(sombra, 1.1) * ~(mundo & (H > 4))
C = C * (1 - 0.46 * sombra)[..., None] + rgb(48, 36, 60) * (0.10 * sombra)[..., None]
d1 = Hc - np.roll(Hc, (2, 2), (0, 1))
luz = np.clip(d1 / 2.5, -1, 1) * ~mundo
C = C * (1 + 0.13 * luz)[..., None]
# escuro nos pés das coisas altas
C = C * (1 - 0.24 * np.clip((gaussian_filter(np.maximum(Hc, -16), 5) - np.maximum(Hc, -16)) / 5, 0, 1) * ~mundo)[..., None]

# ---------------------------------------------------------------- tinta: contorno onde a altura salta e onde a obra encontra a grama
salto = maximum_filter(Hc, 3) - minimum_filter(Hc, 3)
fino = np.clip((salto - 0.7) / 2.2, 0, 1)
fora = maximum_filter(mundo.astype(np.float32), 5) * ~mundo
grosso = gaussian_filter(fora, 0.7)
tinta = np.clip(gaussian_filter(fino, 0.6) * 0.55 + grosso * 0.85, 0, 0.88) * (1 - 0.8 * np.clip(mata * 1.5, 0, 1))
C = C * (1 - tinta[..., None]) + rgb(62, 40, 28) * tinta[..., None]
# halo claro da obra na grama, como nas cartas impressas
longe = np.clip(gaussian_filter((~mundo).astype(np.float32), 7) * 2, 0, 1) * mundo
C = C * (1 - 0.20 * longe)[..., None] + rgb(226, 212, 160) * (0.20 * longe)[..., None]

# ---------------------------------------------------------------- árvores (as da varredura saem só no tronco)
arv = []
for s in d["flora"]:
    s = str(s)
    nome, x, y, z, sx, sz, _ = s.split(";")
    m, parte = nome.rsplit("/", 1)
    if parte not in ("Leaves", "Bush") and not (m == "Tree" and parte == "Trunk") and parte != "Leaf":
        continue
    r = (float(sx) + float(sz)) / 4 * (0.80 if m == "Oliveira" else 1.0 if m == "Tree" else 0.72)
    arv.append(((float(x) - X1) * PX, (float(z) - Z1) * PX, r * PX, m))
arv.sort(key=lambda a: a[1])
rng = np.random.default_rng(7)
for x, y, r, m in arv:
    R = int(r * 1.5 + 6)
    x0, x1, y0, y1 = int(max(x - R, 0)), int(min(x + R + 4, LARG)), int(max(y - R, 0)), int(min(y + R + 4, ALT))
    if x0 >= x1 or y0 >= y1:
        continue
    Y, X = np.mgrid[y0:y1, x0:x1]
    f = rng.uniform(0, 6.28, 3)
    dx, dy = X - x, Y - y
    a, q = np.arctan2(dy, dx), np.hypot(dx, dy)
    k = 5 if m == "Cipreste" else 7
    borda = r * (1 + 0.10 * np.sin(k * a + f[0]) + 0.06 * np.sin((k * 2 + 1) * a + f[1]))
    sx, sy = dx - r * 0.35 - 1, dy - r * 0.35 - 1
    som = np.clip((r * 1.02 - np.hypot(sx, sy)) / 2.5 + 0.5, 0, 1) * 0.34
    P = C[y0:y1, x0:x1]
    P *= (1 - som)[..., None]
    cob = np.clip(borda - q + 0.5, 0, 1)
    base = rgb(74, 98, 62) if m == "Cipreste" else rgb(120, 134, 82) if m == "Oliveira" else rgb(104, 128, 66)
    if "Flor" in m or "Flower" in m or "Laurel" in m:
        base = rgb(168, 116, 128) if m in ("FlorRosa", "FlorLilas") else rgb(150, 154, 110)
    vol = np.clip(-(dx + dy) / (r * 1.414 + 1e-3), -1, 1)
    tufo = np.sin(dx / max(r, 6) * 6 + f[0]) * np.sin(dy / max(r, 6) * 6 + f[1])
    cor = base * (1 + 0.24 * vol + 0.09 * tufo)[..., None]
    lin = np.clip(1 - np.abs(q - borda + 0.9) / 1.1, 0, 1) * (0.75 if r > 5 else 0.35)
    cor = cor * (1 - lin[..., None]) + rgb(50, 48, 30) * lin[..., None]
    P[:] = P * (1 - cob[..., None]) + cor * cob[..., None]

nevoa = gaussian_filter((Tp == 5).astype(np.float32), 22)
C = C * (1 - nevoa[..., None]) + NEVOA * nevoa[..., None]
# ---------------------------------------------------------------- papel: fibra, tom quente, e o mundo some na névoa clara nas beiradas
C = C * (1 + 0.030 * n3 + 0.022 * ruido(60, 9))[..., None]
C = np.clip(C, 0, 1) ** 0.94
lum = (C @ rgb(77, 140, 38))[..., None]
C = lum + (C - lum) * 0.98
C = C * np.array([1.03, 1.0, 0.93], np.float32)
im = Image.fromarray((np.clip(C, 0, 1) * 255 + 0.5).astype(np.uint8))
pasta = sys.argv[1]
im.save(os.path.join(pasta, "carta.png"))
for j, y in enumerate(LINHAS):
    for i, x in enumerate(COLUNAS):
        im.crop((x, y, x + LADO, y + LADO)).save(os.path.join(pasta, f"carta_{j + 1}_{i + 1}.png"))
