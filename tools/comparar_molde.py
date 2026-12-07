"""Imagem lado a lado: molde do Gabriel (assets/molde_100.glb) x nosso corpo com músculos a 100%.

Uso: python3 -I tools/comparar_molde.py saida.png
"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

import gerar_corpo as G  # noqa: E402
import gerar_pecas as GP  # noqa: E402


def malhas_molde(caminho):
    d = open(caminho, "rb").read()
    tam = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + tam])
    b = d[20 + tam + 8:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        n = 3 if a["type"] == "VEC3" else 1
        tipo = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]]
        x = np.frombuffer(b, tipo, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        return x.reshape(-1, n) if n > 1 else x

    saida = []
    for m in j["meshes"]:
        for p in m["primitives"]:
            P = acc(p["attributes"]["POSITION"]).astype(float)
            I = acc(p["indices"]).reshape(-1, 3).astype(np.int64)
            cor = np.array(j["materials"][p.get("material", 0)]["pbrMetallicRoughness"]["baseColorFactor"][:3]) * 255
            saida.append((np.stack([P[:, 0], P[:, 2] - 2.58, -P[:, 1]], 1), I, cor))
    return saida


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


def main():
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    molde = malhas_molde(os.path.join(raiz, "assets", "molde_100.glb"))
    for k, (P, I, cor) in enumerate(molde):  # o molde não tem lado garantido: desenha os dois
        molde[k] = (P, np.concatenate([I, I[:, ::-1]]), cor)
    partes, _ = G.construir_corpo()
    pele, short = np.array([224, 172, 138]), np.array([200, 35, 35])
    nosso = [(d["P"], d["I"], short if n == "LowerTorso" else pele) for n, d in partes.items()]
    nosso += [(p["P"], p["I"], pele) for p in GP.pecas()]
    W = 420
    img = Image.new("RGB", (W * 4, W))
    for k, ang in enumerate((0.0, math.pi)):
        img.paste(desenhar(molde, ang), (k * 2 * W, 0))
        img.paste(desenhar(nosso, ang), (k * 2 * W + W, 0))
    img.save(sys.argv[1])
    print("imagem:", sys.argv[1], "(molde, nosso 100% | frente, costas)")


if __name__ == "__main__":
    main()
