"""Gera os modelos 3D dos músculos (musculos.glb), a textura com veias e o
módulo Luau com as posições (src/server/MusculosForma.luau).

Cada cabeça de músculo é uma "lente": um domo virado para fora do corpo e um
fundo raso que fica escondido dentro do corpo. As coordenadas são normalizadas
pelo tamanho da parte R15 (-0.5 a 0.5 em cada eixo), então funciona com
qualquer tamanho de avatar.

Uso: python3 tools/gerar_musculos.py <pasta_saida> <arquivo_luau>
"""
import io
import json
import math
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# ---------------------------------------------------------------------------
# Faces: converte (u, v, n) da face para (x, y, z) normalizado da parte.
# Roblox: frente = -Z, direita do personagem = +X, cima = +Y.
FACES = {
    "frente": (lambda u, v, n: (u, v, -0.5 - n), "Z"),
    "tras": (lambda u, v, n: (u, v, 0.5 + n), "Z"),
    "direita": (lambda u, v, n: (0.5 + n, v, u), "X"),
    "esquerda": (lambda u, v, n: (-0.5 - n, v, u), "X"),
    "topo": (lambda u, v, n: (u, 0.5 + n, v), "Y"),
}
ESPELHO_FACE = {"frente": "frente", "tras": "tras", "direita": "esquerda", "esquerda": "direita", "topo": "topo"}
ESPELHA_U = {"frente": True, "tras": True, "direita": False, "esquerda": False, "topo": True}

# (parte, face, músculo, contorno [(u,v)], H altura para fora, D fundo, ângulo das fibras)
# Lado direito do personagem; o lado esquerdo é espelhado automaticamente.
# espelhar=False -> peça única no centro.
M = []


def mus(parte, face, musculo, contorno, H, D, fibra=0, espelhar=True):
    M.append(dict(parte=parte, face=face, musculo=musculo, contorno=contorno, H=H, D=D, fibra=fibra, espelhar=espelhar))


# ---- Tronco (UpperTorso) ----
mus("UpperTorso", "frente", "PeitoralClavicular",
    [(0.02, 0.42), (0.2, 0.46), (0.38, 0.46), (0.49, 0.42), (0.47, 0.33), (0.3, 0.31), (0.12, 0.31), (0.02, 0.34)], 0.20, 0.06, 75)
mus("UpperTorso", "frente", "PeitoralEsternal",
    [(0.02, 0.28), (0.2, 0.275), (0.36, 0.285), (0.47, 0.295), (0.49, 0.2), (0.45, 0.06), (0.34, -0.05), (0.18, -0.1), (0.05, -0.09), (0.02, 0.05)], 0.30, 0.08, 85)
for i, vc in enumerate([-0.15, -0.28, -0.41]):
    h = 0.055
    mus("UpperTorso", "frente", "Abdomen",
        [(0.025, vc + h), (0.09, vc + h + 0.005), (0.16, vc + h - 0.01), (0.17, vc), (0.16, vc - h), (0.09, vc - h - 0.005), (0.025, vc - h)], 0.12, 0.04, 0)
mus("UpperTorso", "direita", "Obliquos",
    [(-0.45, -0.05), (-0.1, -0.02), (0.15, -0.15), (0.1, -0.45), (-0.3, -0.48), (-0.47, -0.3)], 0.08, 0.03, 40)
mus("UpperTorso", "tras", "Dorsal",
    [(0.10, 0.25), (0.30, 0.30), (0.47, 0.28), (0.47, 0.05), (0.38, -0.25), (0.22, -0.42), (0.08, -0.35), (0.06, 0.0)], 0.24, 0.07, 60)
mus("UpperTorso", "tras", "Trapezio",
    [(0, 0.50), (0.22, 0.47), (0.38, 0.42), (0.15, 0.25), (0.05, 0.0), (0, -0.05), (-0.05, 0), (-0.15, 0.25), (-0.38, 0.42), (-0.22, 0.47)], 0.16, 0.05, 0, espelhar=False)
mus("UpperTorso", "topo", "TrapezioSuperior",
    [(0.08, -0.15), (0.25, -0.1), (0.42, 0.0), (0.40, 0.2), (0.2, 0.3), (0.08, 0.25)], 0.12, 0.04, 90)
# ---- Quadril (LowerTorso) ----
mus("LowerTorso", "tras", "Gluteo",
    [(0.03, 0.40), (0.25, 0.48), (0.45, 0.35), (0.48, -0.2), (0.40, -0.8), (0.2, -0.95), (0.03, -0.8)], 0.32, 0.08, 70)
mus("LowerTorso", "frente", "Abdomen",
    [(0.025, 0.45), (0.16, 0.44), (0.17, 0.0), (0.14, -0.35), (0.025, -0.4)], 0.10, 0.04, 0)
# ---- Braço (UpperArm) ----
mus("RightUpperArm", "frente", "DeltoideAnterior",
    [(-0.35, 0.5), (0.1, 0.5), (0.4, 0.45), (0.3, 0.15), (0.1, 0.0), (-0.15, 0.15), (-0.38, 0.38)], 0.24, 0.07, 0)
mus("RightUpperArm", "direita", "DeltoideLateral",
    [(-0.38, 0.5), (0.38, 0.5), (0.42, 0.3), (0.2, 0.05), (0.0, -0.05), (-0.2, 0.05), (-0.42, 0.3)], 0.30, 0.08, 0)
mus("RightUpperArm", "topo", "DeltoideLateral",
    [(-0.2, -0.38), (0.2, -0.42), (0.45, -0.3), (0.45, 0.3), (0.2, 0.42), (-0.2, 0.38)], 0.10, 0.04, 90)
mus("RightUpperArm", "tras", "DeltoidePosterior",
    [(0.4, 0.45), (-0.1, 0.5), (-0.35, 0.38), (-0.15, 0.15), (0.1, 0.0), (0.3, 0.15)], 0.22, 0.07, 0)
mus("RightUpperArm", "frente", "BicepsLongo",
    [(0.01, 0.14), (0.22, 0.16), (0.42, 0.05), (0.47, -0.2), (0.38, -0.44), (0.15, -0.52), (0.01, -0.38)], 0.36, 0.09, 0)
mus("RightUpperArm", "frente", "BicepsCurto",
    [(-0.01, 0.12), (-0.22, 0.14), (-0.42, 0.0), (-0.46, -0.26), (-0.34, -0.47), (-0.12, -0.52), (-0.01, -0.38)], 0.30, 0.09, 0)
mus("RightUpperArm", "tras", "TricepsLateral",
    [(0.05, 0.15), (0.3, 0.2), (0.45, 0.05), (0.42, -0.2), (0.25, -0.3), (0.08, -0.15)], 0.24, 0.07, 0)
mus("RightUpperArm", "tras", "TricepsLongo",
    [(-0.02, 0.2), (-0.25, 0.25), (-0.42, 0.1), (-0.45, -0.2), (-0.3, -0.4), (-0.1, -0.35), (-0.02, -0.1)], 0.30, 0.08, 0)
mus("RightUpperArm", "tras", "TricepsMedial",
    [(-0.15, -0.32), (0.2, -0.3), (0.3, -0.45), (0.1, -0.52), (-0.2, -0.5)], 0.15, 0.05, 0)
# ---- Antebraço (LowerArm) ----
mus("RightLowerArm", "frente", "Braquiorradial",
    [(0.02, 0.5), (0.44, 0.5), (0.48, 0.15), (0.35, -0.3), (0.12, -0.2), (0.02, 0.2)], 0.24, 0.06, 0)
mus("RightLowerArm", "frente", "FlexoresAntebraco",
    [(-0.02, 0.5), (-0.44, 0.47), (-0.48, 0.1), (-0.32, -0.45), (-0.08, -0.48), (0.0, -0.1)], 0.22, 0.06, 10)
mus("RightLowerArm", "tras", "ExtensoresAntebraco",
    [(-0.4, 0.45), (0.4, 0.45), (0.42, 0.0), (0.2, -0.4), (-0.2, -0.4), (-0.42, 0.0)], 0.18, 0.05, 0)
# ---- Coxa (UpperLeg) ----
mus("RightUpperLeg", "frente", "RetoFemoral",
    [(-0.14, 0.47), (0.14, 0.47), (0.22, 0.05), (0.15, -0.38), (0.0, -0.5), (-0.15, -0.38), (-0.22, 0.05)], 0.32, 0.08, 0)
mus("RightUpperLeg", "frente", "VastoLateral",
    [(0.23, 0.46), (0.47, 0.4), (0.5, -0.1), (0.42, -0.45), (0.26, -0.4), (0.24, 0.0)], 0.30, 0.08, 10)
mus("RightUpperLeg", "frente", "VastoMedial",
    [(-0.23, 0.02), (-0.44, -0.06), (-0.5, -0.32), (-0.36, -0.52), (-0.18, -0.44), (-0.2, -0.2)], 0.32, 0.08, -15)
mus("RightUpperLeg", "frente", "Adutores",
    [(-0.24, 0.46), (-0.48, 0.42), (-0.49, 0.12), (-0.36, 0.06), (-0.24, 0.12)], 0.18, 0.05, -30)
mus("RightUpperLeg", "esquerda", "Adutores",
    [(-0.3, 0.45), (0.3, 0.45), (0.35, 0.0), (0.1, -0.4), (-0.2, -0.35), (-0.38, 0.1)], 0.12, 0.04, 20)
mus("RightUpperLeg", "tras", "BicepsFemoral",
    [(0.03, 0.4), (0.4, 0.4), (0.45, 0.0), (0.35, -0.45), (0.1, -0.45), (0.03, 0.0)], 0.25, 0.07, 0)
mus("RightUpperLeg", "tras", "Semitendinoso",
    [(-0.03, 0.4), (-0.4, 0.4), (-0.45, 0.0), (-0.35, -0.45), (-0.1, -0.45), (-0.03, 0.0)], 0.22, 0.07, 0)
# ---- Panturrilha (LowerLeg) ----
mus("RightLowerLeg", "tras", "GastrocnemioLateral",
    [(0.02, 0.45), (0.38, 0.42), (0.42, 0.1), (0.25, -0.25), (0.05, -0.15)], 0.30, 0.08, 0)
mus("RightLowerLeg", "tras", "GastrocnemioMedial",
    [(-0.02, 0.45), (-0.4, 0.4), (-0.45, 0.0), (-0.28, -0.32), (-0.05, -0.2)], 0.33, 0.08, 0)
mus("RightLowerLeg", "tras", "Soleo",
    [(-0.35, -0.2), (0.35, -0.2), (0.3, -0.45), (0.0, -0.5), (-0.3, -0.45)], 0.15, 0.05, 0)
mus("RightLowerLeg", "frente", "TibialAnterior",
    [(0.05, 0.45), (0.35, 0.45), (0.32, 0.0), (0.15, -0.4), (0.05, -0.1)], 0.15, 0.05, 0)

# ---------------------------------------------------------------------------


def catmull_rom_fechado(pontos, por_segmento=8):
    p = np.array(pontos, dtype=float)
    n = len(p)
    saida = []
    for i in range(n):
        p0, p1, p2, p3 = p[(i - 1) % n], p[i], p[(i + 1) % n], p[(i + 2) % n]
        for k in range(por_segmento):
            t = k / por_segmento
            t2, t3 = t * t, t * t * t
            saida.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    return np.array(saida)


def gerar_lente(d):
    contorno = catmull_rom_fechado(d["contorno"])
    A = len(contorno)
    centro = contorno.mean(axis=0)
    R = 10
    H, D = d["H"], d["D"]
    para_xyz, eixo = FACES[d["face"]]
    ang = math.radians(d["fibra"])
    ca, sa = math.cos(ang), math.sin(ang)
    rel = contorno - centro
    rot = np.stack([rel[:, 0] * ca + rel[:, 1] * sa, -rel[:, 0] * sa + rel[:, 1] * ca], axis=1)
    escala_uv = max(np.abs(rot).max() * 2, 1e-6)

    pos, uvs = [], []

    def add(u, v, n):
        pos.append(para_xyz(u, v, n))
        du, dv = u - centro[0], v - centro[1]
        ru, rv = du * ca + dv * sa, -du * sa + dv * ca
        uvs.append((0.5 + ru / escala_uv, 0.5 - rv / escala_uv))
        return len(pos) - 1

    tris = []
    for lado in (1, -1):  # 1 = domo para fora, -1 = fundo para dentro
        c = add(centro[0], centro[1], H if lado == 1 else -D)
        aneis = []
        for i in range(1, R + 1):
            s = i / R
            # perfil mais "cheio" no meio, como um músculo de verdade
            if lado == 1:
                n = H * (1 - s ** 2.4) ** 0.8
            else:
                n = -D * (1 - s ** 2) ** 0.5
            anel = []
            for j in range(A):
                u, v = centro + s * (contorno[j] - centro)
                anel.append(add(u, v, n))
            aneis.append(anel)
        for j in range(A):
            tris.append((c, aneis[0][j], aneis[0][(j + 1) % A], lado))
        for i in range(R - 1):
            for j in range(A):
                a, b = aneis[i][j], aneis[i][(j + 1) % A]
                cc, dd = aneis[i + 1][j], aneis[i + 1][(j + 1) % A]
                tris.append((a, cc, dd, lado))
                tris.append((a, dd, b, lado))

    P = np.array(pos, dtype=np.float64)
    # direção "para fora" da face
    fora = np.array(para_xyz(0, 0, 1)) - np.array(para_xyz(0, 0, 0))
    indices = []
    for a, b, c, lado in tris:
        nrm = np.cross(P[b] - P[a], P[c] - P[a])
        if np.dot(nrm, fora * lado) < 0:
            b, c = c, b
        indices.append((a, b, c))
    I = np.array(indices, dtype=np.uint32)
    N = np.zeros_like(P)
    for a, b, c in I:
        nrm = np.cross(P[b] - P[a], P[c] - P[a])
        N[a] += nrm
        N[b] += nrm
        N[c] += nrm
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)

    # âncora: ponto mais fundo (o músculo cresce a partir dele)
    ancora = np.array(para_xyz(centro[0], centro[1], -D))
    mn, mx = P.min(axis=0), P.max(axis=0)
    return dict(P=P, N=N, UV=np.array(uvs), I=I, centro=(mn + mx) / 2, tamanho=mx - mn, ancora=ancora, eixo=eixo)


def espelhar(d):
    e = dict(d)
    e["face"] = ESPELHO_FACE[d["face"]]
    if ESPELHA_U[d["face"]]:
        e["contorno"] = [(-u, v) for u, v in reversed(d["contorno"])]
        e["fibra"] = -d["fibra"]
    e["parte"] = d["parte"].replace("Right", "Left")
    return e


def textura(tam=512, semente=7):
    rng = np.random.default_rng(semente)
    img = np.zeros((tam, tam, 4), dtype=np.float32)
    # fibras musculares (linhas verticais finas e onduladas)
    x = np.arange(tam)[None, :].repeat(tam, 0).astype(np.float32)
    y = np.arange(tam)[:, None].repeat(tam, 1).astype(np.float32)
    onda = 3 * np.sin(y / 37.0) + 2 * np.sin(y / 13.0 + x / 50.0)
    fibras = 0.5 + 0.5 * np.sin((x + onda) * 2 * math.pi / 6.0)
    ruido = rng.random((tam // 8, tam // 8)).astype(np.float32)
    ruido = np.array(Image.fromarray((ruido * 255).astype(np.uint8)).resize((tam, tam), Image.BICUBIC)) / 255.0
    alfa_fibras = (fibras ** 3) * (0.10 + 0.10 * ruido)
    img[..., 0] = 0.25
    img[..., 1] = 0.05
    img[..., 2] = 0.05
    img[..., 3] = alfa_fibras

    # veias: caminhos aleatórios que se ramificam
    camada = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    luz = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    dc, dl = ImageDraw.Draw(camada), ImageDraw.Draw(luz)

    def veia(x0, y0, dx, dy, largura, passos):
        px, py = x0, y0
        for _ in range(passos):
            dx += rng.normal(0, 0.25)
            dy += rng.normal(0, 0.08)
            norma = math.hypot(dx, dy) or 1
            dx, dy = dx / norma, dy / norma
            nx, ny = px + dx * 6, py + dy * 6
            dc.line([(px, py), (nx, ny)], fill=(70, 95, 150, 150), width=max(1, int(largura)))
            dl.line([(px - 1, py - 1), (nx - 1, ny - 1)], fill=(255, 235, 225, 60), width=max(1, int(largura * 0.4)))
            px, py = nx, ny
            largura *= 0.993
            if largura > 2.2 and rng.random() < 0.035:
                veia(px, py, dx + rng.normal(0, 0.9), dy, largura * 0.6, passos // 2)
            if not (-20 < px < tam + 20 and -20 < py < tam + 20):
                break

    for _ in range(4):
        veia(rng.uniform(0.15, 0.85) * tam, -10, rng.normal(0, 0.2), 1.0, rng.uniform(4, 6.5), 120)
    camada = camada.filter(ImageFilter.GaussianBlur(1.2))
    luz = luz.filter(ImageFilter.GaussianBlur(0.8))

    base = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA")
    base = Image.alpha_composite(base, camada)
    base = Image.alpha_composite(base, luz)
    return base


def escrever_glb(caminho, malhas, png_bytes):
    binario = bytearray()
    buffer_views, accessors, meshes, nodes = [], [], [], []

    def add_view(dados, alvo=None):
        while len(binario) % 4:
            binario.append(0)
        off = len(binario)
        binario.extend(dados)
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(dados)}
        if alvo:
            bv["target"] = alvo
        buffer_views.append(bv)
        return len(buffer_views) - 1

    for nome, m in malhas:
        P = m["P"].astype(np.float32) * 4.0
        N = m["N"].astype(np.float32)
        UV = m["UV"].astype(np.float32)
        I = m["I"].astype(np.uint32).reshape(-1)
        acc = {}
        for chave, arr, tipo in (("POSITION", P, "VEC3"), ("NORMAL", N, "VEC3"), ("TEXCOORD_0", UV, "VEC2")):
            v = add_view(arr.tobytes(), 34962)
            a = {"bufferView": v, "componentType": 5126, "count": len(arr), "type": tipo}
            if chave == "POSITION":
                a["min"] = P.min(axis=0).tolist()
                a["max"] = P.max(axis=0).tolist()
            accessors.append(a)
            acc[chave] = len(accessors) - 1
        v = add_view(I.tobytes(), 34963)
        accessors.append({"bufferView": v, "componentType": 5125, "count": len(I), "type": "SCALAR"})
        meshes.append({"name": nome, "primitives": [{"attributes": acc, "indices": len(accessors) - 1, "material": 0}]})
        nodes.append({"name": nome, "mesh": len(meshes) - 1})

    img_view = add_view(png_bytes)
    gltf = {
        "asset": {"version": "2.0", "generator": "gerar_musculos.py"},
        "scene": 0,
        "scenes": [{"name": "Musculos", "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": [{
            "name": "Musculo",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.6},
            "alphaMode": "BLEND",
            "doubleSided": False,
        }],
        "textures": [{"source": 0, "sampler": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": [{"bufferView": img_view, "mimeType": "image/png", "name": "musculo_veias"}],
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(binario)}],
    }
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    while len(binario) % 4:
        binario.append(0)
    total = 12 + 8 + len(js) + 8 + len(binario)
    with open(caminho, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(js), 0x4E4F534A))
        f.write(js)
        f.write(struct.pack("<II", len(binario), 0x004E4942))
        f.write(binario)


def v3(a):
    return "Vector3.new(%.4f, %.4f, %.4f)" % tuple(float(x) for x in a)


def main():
    pasta, arquivo_luau = sys.argv[1], sys.argv[2]
    todas = []
    contagem = {}
    for d in M:
        lados = [("D", d), ("E", espelhar(d))] if d["espelhar"] else [("C", d)]
        for sufixo, dd in lados:
            base = dd["musculo"] + "_" + sufixo
            contagem[base] = contagem.get(base, 0) + 1
            nome = base if contagem[base] == 1 else f"{base}{contagem[base]}"
            todas.append((nome, dd, gerar_lente(dd)))

    tex = textura()
    tex.save(f"{pasta}/musculo_veias.png")
    buf = io.BytesIO()
    tex.save(buf, "PNG")
    escrever_glb(f"{pasta}/musculos.glb", [(n, m) for n, _, m in todas], buf.getvalue())

    linhas = [
        "--!strict",
        "-- ARQUIVO GERADO por tools/gerar_musculos.py — não edite à mão.",
        "-- Posição de cada cabeça de músculo, em coordenadas normalizadas da parte do corpo",
        "-- (-0.5 a 0.5). 'ancora' é o ponto dentro do corpo de onde o músculo cresce.",
        "",
        "export type Forma = {",
        "\tnome: string,",
        "\tmusculo: string,",
        "\tparte: string,",
        "\teixo: string,",
        "\tcentro: Vector3,",
        "\ttamanho: Vector3,",
        "\tancora: Vector3,",
        "}",
        "",
        "local FORMAS: { Forma } = {",
    ]
    for nome, dd, m in todas:
        linhas.append(
            f'\t{{ nome = "{nome}", musculo = "{dd["musculo"]}", parte = "{dd["parte"]}", eixo = "{m["eixo"]}", '
            f'centro = {v3(m["centro"])}, tamanho = {v3(m["tamanho"])}, ancora = {v3(m["ancora"])} }},'
        )
    linhas += ["}", "", "return FORMAS", ""]
    with open(arquivo_luau, "w") as f:
        f.write("\n".join(linhas))
    print(len(todas), "peças geradas")


if __name__ == "__main__":
    main()
