"""Prévia da tanga no corpo do "Man" (rasterizador simples em numpy, sem dependências além dele).

Uso:  python -I tools/roupas/ver.py saida.png [perna]
  perna = ângulo (graus) da coxa direita para a frente; a esquerda vai o mesmo para trás. Simula o balanço do
  jeito que o cliente faz (src/client/Tanga.luau), para conferir os pesos dos ossos.
Desenha quatro vistas lado a lado: frente, lado direito, costas e três quartos.
"""
import json
import math
import os
import struct
import sys
import zlib

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import tanga as tg  # noqa: E402

CORPO = json.load(open(os.path.join(AQUI, "..", "musculos", "corpo_man.json")))
LT = np.array(CORPO["LowerTorso"]["pos"])  # centro do LowerTorso no espaço do UpperTorso
QUADRIL_Y = -0.316  # altura da junta do quadril no espaço do LowerTorso (embaixo dele)


def rot(eixo, ang):
    eixo = np.asarray(eixo, float) / np.linalg.norm(eixo)
    x, y, z = eixo
    c, s, C = math.cos(ang), math.sin(ang), 1 - math.cos(ang)
    return np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s],
                     [y * x * C + z * s, c + y * y * C, y * z * C - x * s],
                     [z * x * C - y * s, z * y * C + x * s, c + z * z * C]])


def corpo(perna):
    """malhas do corpo no espaço do LowerTorso, com a coxa direita girada "perna" graus para a frente."""
    saida = []
    for nome in ("UpperTorso", "LowerTorso", "RightUpperLeg", "RightLowerLeg", "RightFoot"):
        V = np.array(CORPO[nome]["v"]) + CORPO[nome]["pos"] - LT
        F = np.array(CORPO[nome]["f"])
        for lado in ((1, -1) if "Right" in nome else (1,)):
            W = V * [lado, 1, 1]
            G = F if lado == 1 else F[:, ::-1]
            if "Right" in nome:
                pivo = np.array([0.39 * lado, QUADRIL_Y, 0.0])
                # +ang gira a perna para a frente (-Z): o pé vai para -Z
                R = rot([1, 0, 0], math.radians(perna) * lado)
                W = (W - pivo) @ R.T + pivo
            saida.append((W, G, (0.92, 0.72, 0.57)))
    return saida


def coxa_dir(perna, lado):
    """direção (para baixo) da coxa do lado (+1 direita, -1 esquerda)."""
    R = rot([1, 0, 0], math.radians(perna) * lado)
    return R @ np.array([0.0, -1.0, 0.0])


def balanco(perna):
    """ângulo (rad) de cada coluna: o mesmo cálculo do cliente, sem a mola (o valor de equilíbrio)."""
    _, normais = tg.ossos()
    alvo = np.zeros(len(normais))
    for i, n in enumerate(normais):
        for lado in (1, -1):
            t = coxa_dir(perna, lado)
            c = t @ n  # quanto a coxa aponta para fora debaixo desta coluna
            if c <= 0:
                continue
            w = np.clip((n[0] * lado + 0.6) / 1.2, 0, 1)
            alvo[i] = max(alvo[i], w * math.atan2(c, -t[1]))
    return np.minimum(alvo, math.radians(80))


def deformar(V, J, W, angs):
    """skinning: cada coluna gira C<i>_1 pelo ângulo (e C<i>_2 um pouco mais)."""
    ossos, normais = tg.ossos()
    nomes = [o[0] for o in ossos]
    pos = {o[0]: o[2] for o in ossos}
    mats = []
    for nome, pai, p in ossos:
        M = np.eye(4)
        if nome != "Raiz":
            i = int(nome[1:].split("_")[0]) - 1
            k = int(nome.split("_")[1])
            eixo = np.cross(normais[i], [0, 1, 0])
            a1 = angs[i]
            R1 = rot(eixo, a1)
            p1 = pos[f"C{i + 1}_1"]
            M1 = np.eye(4)
            M1[:3, :3] = R1
            M1[:3, 3] = p1 - R1 @ p1
            if k == 1:
                M = M1
            else:
                R2 = rot(eixo, a1 * 0.15)
                p2 = M1[:3, :3] @ pos[nome] + M1[:3, 3]
                M2 = np.eye(4)
                M2[:3, :3] = R2
                M2[:3, 3] = p2 - R2 @ p2
                M = M2 @ M1
        mats.append(M)
    mats = np.array(mats)
    Vh = np.c_[V, np.ones(len(V))]
    out = np.zeros_like(V)
    for k in range(4):
        out += W[:, k:k + 1] * np.einsum("nij,nj->ni", mats[J[:, k]], Vh)[:, :3]
    return out


def raster(malhas, vista, larg=420, alt=520, escala=150, centro=(0, -0.55, 0)):
    """vista = ângulo (graus) em volta do Y: 0 = olhando a frente."""
    img = np.full((alt, larg, 3), 0.86)
    zb = np.full((alt, larg), np.inf)
    R = rot([0, 1, 0], math.radians(vista))
    luz = np.array([-0.4, 0.6, -0.7])
    luz /= np.linalg.norm(luz)
    for V, F, cor in malhas:
        P = (V - centro) @ R.T
        # câmera olhando +Z (de -Z para +Z), x da imagem = -x do mundo para a frente ficar certa
        sx = larg / 2 - P[:, 0] * escala
        sy = alt / 2 - P[:, 1] * escala
        sz = P[:, 2]
        A, B, C = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
        n = np.cross(B - A, C - A)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        vis = n[:, 2] < 0
        brilho = 0.35 + 0.65 * np.clip(n @ luz, 0, 1)
        for f, b in zip(F[vis], brilho[vis]):
            xs, ys, zs = sx[f], sy[f], sz[f]
            x0, x1 = int(max(min(xs), 0)), int(min(max(xs), larg - 1)) + 1
            y0, y1 = int(max(min(ys), 0)), int(min(max(ys), alt - 1)) + 1
            if x0 >= x1 or y0 >= y1:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
            d = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
            if abs(d) < 1e-9:
                continue
            l0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / d
            l1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / d
            l2 = 1 - l0 - l1
            dentro = (l0 >= 0) & (l1 >= 0) & (l2 >= 0)
            z = l0 * zs[0] + l1 * zs[1] + l2 * zs[2]
            sub = zb[y0:y1, x0:x1]
            ok = dentro & (z < sub)
            sub[ok] = z[ok]
            img[y0:y1, x0:x1][ok] = np.array(cor) * b
    return img


def png(caminho, img):
    a = (np.clip(img, 0, 1) * 255).astype(np.uint8)
    h, w, _ = a.shape
    cru = b"".join(b"\0" + a[y].tobytes() for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    with open(caminho, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(cru, 6)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    perna = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0
    angs = balanco(perna)
    malhas = corpo(perna)
    cores = {"Tanga_Pano": (0.97, 0.96, 0.93), "Tanga_Barra": (0.95, 0.75, 0.28), "Tanga_Cinto": (0.95, 0.75, 0.28)}
    for p in tg.pecas():
        V = p["V"]
        if p["ossos"]:
            J, W = tg.pesos(V)
            V = deformar(V, J, W, angs)
        malhas.append((V, p["T"], cores[p["nome"]]))
    vistas = [raster(malhas, a) for a in (0, 90, 180, 35)]
    png(sys.argv[1], np.concatenate(vistas, axis=1))
    print(sys.argv[1], "colunas (graus):", np.round(np.degrees(angs)).tolist())
