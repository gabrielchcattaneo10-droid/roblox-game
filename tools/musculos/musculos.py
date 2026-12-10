"""Malhas dos músculos (uma por cabeça e lado) a partir de src/shared/MusculosConfig.luau. Python puro, sem
bibliotecas.

Cada peça vira uma "escultura": um volume arredondado (superelipsoide), com o lado que encosta no corpo achatado,
fibras no sentido do músculo e calombos facetados (sombreamento chapado, como músculo esculpido de jogo).

Obsoleto para o jogo: as malhas agora saem de regioes.py (uma contínua por grupo). Daqui ele só usa o
corpo, o giro e o renderizador de prévia.

Uso:
  python3 -I tools/musculos/musculos.py glb assets/musculos.glb      -> o arquivo para o Import 3D do Studio
  python3 -I tools/musculos/musculos.py ver /tmp/musculos            -> prévias PNG (frente, costas, lado) no corpo
"""
import json
import math
import os
import re
import struct
import sys
import zlib

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CONFIG = os.path.join(RAIZ, "src", "shared", "MusculosConfig.luau")

# Corpo "Man" do Roblox: tamanho (caixa da malha) e centro de cada parte, em relação à HumanoidRootPart
CORPO = {
    "Head": ((1.159, 1.182, 1.161), (0, 1.586, 0)),
    "UpperTorso": ((1.787, 2.018, 1.078), (0, 0.05, -0.019)),
    "LowerTorso": ((1.665, 0.633, 1.042), (0, -0.672, 0.02)),
    "LeftUpperArm": ((0.943, 1.288, 0.76), (-1.148, 0.315, 0.075)),
    "LeftLowerArm": ((0.813, 1.233, 0.904), (-1.394, -0.22, -0.001)),
    "LeftHand": ((0.741, 0.937, 0.795), (-1.506, -0.904, -0.329)),
    "RightUpperArm": ((0.944, 1.288, 0.76), (1.148, 0.315, 0.075)),
    "RightLowerArm": ((0.813, 1.233, 0.904), (1.394, -0.22, -0.001)),
    "RightHand": ((0.741, 0.937, 0.795), (1.506, -0.904, -0.329)),
    "LeftUpperLeg": ((0.775, 1.952, 0.83), (-0.39, -1.436, 0.01)),
    "LeftLowerLeg": ((0.716, 1.377, 0.83), (-0.42, -2.242, 0.01)),
    "LeftFoot": ((0.728, 0.853, 1.244), (-0.42, -2.588, -0.184)),
    "RightUpperLeg": ((0.775, 1.952, 0.83), (0.39, -1.436, 0.01)),
    "RightLowerLeg": ((0.716, 1.377, 0.83), (0.42, -2.242, 0.01)),
    "RightFoot": ((0.728, 0.853, 1.244), (0.42, -2.588, -0.185)),
}
SEM_LADO = {"UpperTorso", "LowerTorso", "Head"}

# Formato de cada tipo de músculo (pelo começo do nome):
#   e      arredondamento (1 = oval, menor = mais "quadrado", como os gomos do abdômen)
#   fibra  eixo das fibras no espaço da peça ("x" ou "y"); None = sem fibras
#   calombo tamanho dos calombos esculpidos
FORMAS = {
    "Abdomen": dict(e=0.6, fibra=None, calombo=0.035),
    "Peitoral": dict(e=0.75, fibra="x", calombo=0.035),
    "Trapezio": dict(e=0.8, fibra="x", calombo=0.035),
    "Eretor": dict(e=0.7, fibra="y", calombo=0.025),
    "Serratil": dict(e=0.6, fibra="x", calombo=0.02),
    "Gluteo": dict(e=0.9, fibra="x", calombo=0.03),
}
FORMA_PADRAO = dict(e=0.75, fibra="y", calombo=0.035)
LONG, LAT = 64, 34  # resolução da malha (cada peça ~4300 triângulos): precisa ser fina para os cortes das fibras
FEIXES = 5  # feixes de fibra em volta do músculo
PROF_FIBRA = 0.02  # fundura dos cortes entre feixes


# ---------------------------------------------------------------- config
def ler_config():
    texto = open(CONFIG, encoding="utf-8").read()
    num = r"(-?[\d.]+)"
    v3 = rf"V\({num}, {num}, {num}\)"
    padrao = re.compile(
        rf'M\("(\w+)", "(\w+)", (true|false), {v3}, {v3}(?:, \{{ {num}, {num}, {num} \}})?\)'
    )
    pecas = []
    for m in padrao.finditer(texto):
        g = m.groups()
        pecas.append(dict(
            nome=g[0], parte=g[1], simetrico=g[2] == "true",
            pos=tuple(float(x) for x in g[3:6]), tam=tuple(float(x) for x in g[6:9]),
            giro=tuple(float(x) if x else 0.0 for x in g[9:12]),
        ))
    escala_min = float(re.search(r"Config\.ESCALA_MINIMA = ([\d.]+)", texto).group(1))
    return pecas, escala_min


# ---------------------------------------------------------------- matemática
def mat_giro(gx, gy, gz):
    """Matriz de CFrame.Angles(gx, gy, gz) do Roblox (graus): R = Rx * Ry * Rz."""
    a, b, c = math.radians(gx), math.radians(gy), math.radians(gz)
    rx = [[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]
    ry = [[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]]
    rz = [[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]]
    return mul(mul(rx, ry), rz)


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def aplicar(m, v):
    return tuple(m[i][0] * v[0] + m[i][1] * v[1] + m[i][2] * v[2] for i in range(3))


def transposta(m):
    return [[m[j][i] for j in range(3)] for i in range(3)]


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cruz(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    n = math.sqrt(a[0] ** 2 + a[1] ** 2 + a[2] ** 2) or 1.0
    return (a[0] / n, a[1] / n, a[2] / n)


def ruido(x, y, z, semente):
    """Ruído de valor 3D (-1 a 1), liso."""
    def h(i, j, k):
        n = (i * 73856093) ^ (j * 19349663) ^ (k * 83492791) ^ (semente * 2654435761)
        n = (n ^ (n >> 13)) * 1274126177
        return ((n ^ (n >> 16)) & 0xFFFF) / 32767.5 - 1.0

    xi, yi, zi = math.floor(x), math.floor(y), math.floor(z)
    fx, fy, fz = x - xi, y - yi, z - zi
    sx, sy, sz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
    def lerp(a, b, t):
        return a + (b - a) * t
    c = [[[h(xi + a, yi + b, zi + c) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)]
    return lerp(
        lerp(lerp(c[0][0][0], c[0][0][1], sz), lerp(c[0][1][0], c[0][1][1], sz), sy),
        lerp(lerp(c[1][0][0], c[1][0][1], sz), lerp(c[1][1][0], c[1][1][1], sz), sy),
        sx,
    )


# ---------------------------------------------------------------- escultura
def forma_de(nome):
    for prefixo, f in FORMAS.items():
        if nome.startswith(prefixo):
            return f
    return FORMA_PADRAO


def esculpir(peca, semente):
    """Triângulos (lista de 3 pontos) da peça direita, centrada na origem, do tamanho "tam" (studs)."""
    f = forma_de(peca["nome"])
    e = f["e"]
    tam = peca["tam"]
    # para onde fica o corpo (o centro da parte), no espaço da peça: esse lado fica achatado
    R = mat_giro(*peca["giro"])
    dentro = norm(aplicar(transposta(R), tuple(-c for c in peca["pos"])))

    def pot(w, k):
        return math.copysign(abs(w) ** k, w)

    grade = []
    for j in range(LAT + 1):
        v = -math.pi / 2 + math.pi * j / LAT
        linha = []
        for i in range(LONG):
            u = -math.pi + 2 * math.pi * i / LONG
            p = (pot(math.cos(v), e) * pot(math.cos(u), e), pot(math.sin(v), e), pot(math.cos(v), e) * pot(math.sin(u), e))
            n = norm(p)
            # fibras: sulcos ao longo do músculo (a fase anda com a posição de lado)
            d = 0.0
            # "seco": cortes finos e fundos entre os feixes (não ondas suaves), com a fase tremendo um pouco
            if f["fibra"] is not None:
                ang = u if f["fibra"] == "y" else math.atan2(p[1], p[2] if abs(p[2]) > 1e-6 else 1e-6)
                treme = 0.35 * ruido(p[0] * 3 + 1, p[1] * 3 + 2, p[2] * 3 + 3, semente + 5)
                corte = (1 - abs(math.sin(FEIXES * (ang + treme) / 2))) ** 4
                d -= PROF_FIBRA * corte
            # calombos esculpidos (duas escalas) e vincos
            c = f["calombo"]
            r1 = ruido(p[0] * 2.3 + 11, p[1] * 2.3 + 7, p[2] * 2.3 + 3, semente)
            r2 = ruido(p[0] * 5.1 + 5, p[1] * 5.1 + 1, p[2] * 5.1 + 9, semente + 1)
            r3 = ruido(p[0] * 10.0 + 2, p[1] * 10.0 + 8, p[2] * 10.0 + 4, semente + 2)
            vinco = (1 - abs(r2)) ** 3  # vincos finos e marcados (dobras do músculo esculpido)
            d += c * (0.6 * r1 + 0.5 * vinco - 0.2) + 0.006 * r3
            # o lado de dentro (contra o corpo) não tem relevo e fica achatado
            lado = n[0] * dentro[0] + n[1] * dentro[1] + n[2] * dentro[2]
            if lado > 0:
                d *= 1 - lado
            p = (p[0] + n[0] * d, p[1] + n[1] * d, p[2] + n[2] * d)
            k = p[0] * dentro[0] + p[1] * dentro[1] + p[2] * dentro[2]
            if k > 0:
                p = (p[0] - dentro[0] * k * 0.65, p[1] - dentro[1] * k * 0.65, p[2] - dentro[2] * k * 0.65)
            linha.append(p)
        grade.append(linha)
    # caixa -> exatamente "tam", centrada
    xs = [p[0] for l in grade for p in l]
    ys = [p[1] for l in grade for p in l]
    zs = [p[2] for l in grade for p in l]
    mn, mx = (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))
    def ajusta(p):
        return tuple((p[a] - (mn[a] + mx[a]) / 2) / (mx[a] - mn[a]) * tam[a] for a in range(3))
    grade = [[ajusta(p) for p in l] for l in grade]
    tris = []
    for j in range(LAT):
        for i in range(LONG):
            a, b = grade[j][i], grade[j][(i + 1) % LONG]
            c, d = grade[j + 1][i], grade[j + 1][(i + 1) % LONG]
            if j > 0:
                tris.append((a, c, b))
            if j < LAT - 1:
                tris.append((b, c, d))
    return tris


def espelhar(tris):
    return [tuple((-p[0], p[1], p[2]) for p in (t[0], t[2], t[1])) for t in tris]


def todas_as_pecas():
    """(nome final, parte, triângulos no espaço da peça, offset pos, matriz de giro) de cada peça e lado."""
    pecas, _ = ler_config()
    saida = []
    for k, pc in enumerate(pecas):
        tris = esculpir(pc, k * 7 + 3)
        R = mat_giro(*pc["giro"])
        lados = [("Right", "_D"), ("Left", "_E")] if pc["simetrico"] else [("", "")]
        for lado, suf in lados:
            parte = pc["parte"] if (not pc["simetrico"] or pc["parte"] in SEM_LADO) else lado + pc["parte"]
            if lado == "Left":
                M = [[R[0][0], -R[0][1], -R[0][2]], [-R[1][0], R[1][1], R[1][2]], [-R[2][0], R[2][1], R[2][2]]]
                pos = (-pc["pos"][0], pc["pos"][1], pc["pos"][2])
                saida.append((pc["nome"] + suf, parte, espelhar(tris), pos, M))
            else:
                saida.append((pc["nome"] + suf, parte, tris, pc["pos"], R))
    return saida


# ---------------------------------------------------------------- GLB
def escrever_glb(caminho):
    pecas = todas_as_pecas()
    binario = bytearray()
    accessors, views, meshes, nodes = [], [], [], []
    for nome, _parte, tris, _pos, _R in pecas:
        pos, nor = [], []
        for t in tris:
            n = norm(cruz(sub(t[1], t[0]), sub(t[2], t[0])))
            for p in t:
                pos.append(p)
                nor.append(n)  # normal da face: sombreamento chapado (facetado)
        ini = len(binario)
        for p in pos:
            binario += struct.pack("<3f", *p)
        views.append(dict(buffer=0, byteOffset=ini, byteLength=len(pos) * 12, target=34962))
        mn = [min(p[a] for p in pos) for a in range(3)]
        mx = [max(p[a] for p in pos) for a in range(3)]
        accessors.append(dict(bufferView=len(views) - 1, componentType=5126, count=len(pos), type="VEC3", min=mn, max=mx))
        ini = len(binario)
        for n in nor:
            binario += struct.pack("<3f", *n)
        views.append(dict(buffer=0, byteOffset=ini, byteLength=len(nor) * 12, target=34962))
        accessors.append(dict(bufferView=len(views) - 1, componentType=5126, count=len(nor), type="VEC3"))
        meshes.append(dict(name=nome, primitives=[dict(attributes=dict(POSITION=len(accessors) - 2, NORMAL=len(accessors) - 1), material=0)]))
        nodes.append(dict(name=nome, mesh=len(meshes) - 1))
    gltf = dict(
        asset=dict(version="2.0", generator="musculos.py"),
        scene=0,
        scenes=[dict(name="Musculos", nodes=list(range(len(nodes))))],
        nodes=nodes, meshes=meshes, accessors=accessors, bufferViews=views,
        buffers=[dict(byteLength=len(binario))],
        materials=[dict(name="Pele", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0, roughnessFactor=0.8))],
    )
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    binario += b"\0" * ((4 - len(binario) % 4) % 4)
    total = 12 + 8 + len(js) + 8 + len(binario)
    with open(caminho, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(binario), 0x004E4942) + bytes(binario))
    ntri = sum(len(p[2]) for p in pecas)
    print(f"{caminho}: {len(pecas)} malhas, {ntri} triângulos (maior: {max(len(p[2]) for p in pecas)})")


# ---------------------------------------------------------------- prévia
def caixa(tam, centro):
    hx, hy, hz = (t / 2 for t in tam)
    c = [(centro[0] + sx * hx, centro[1] + sy * hy, centro[2] + sz * hz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    tris = []
    for a, b, cc, d in faces:
        tris.append((c[a], c[b], c[cc]))
        tris.append((c[a], c[cc], c[d]))
    return tris


def cena():
    corpo, musculos = [], []
    for nome, (tam, centro) in CORPO.items():
        # o corpo "Man" é arredondado: a caixa um pouco menor que a da malha
        corpo += caixa(tuple(t * 0.86 for t in tam), centro)
    for _nome, parte, tris, pos, R in todas_as_pecas():
        centro = CORPO[parte][1]
        for t in tris:
            musculos.append(tuple(tuple(centro[a] + pos[a] + v for a, v in enumerate(aplicar(R, p))) for p in t))
    return corpo, musculos


def render(tris_cor, vista, largura=420, altura=640, escala=95.0):
    """vista: 'frente' (olhando o peito), 'costas' ou 'lado' (o lado direito do personagem)."""
    luz = norm((-0.4, 0.6, -0.7))
    img = [[(40, 44, 52)] * largura for _ in range(altura)]
    zbuf = [[1e9] * largura for _ in range(altura)]
    def proj(p):
        if vista == "frente":
            x, y, z = -p[0], p[1], p[2]
        elif vista == "costas":
            x, y, z = p[0], p[1], -p[2]
        else:
            x, y, z = p[2], p[1], -p[0]
        return (largura / 2 + x * escala, altura * 0.42 - y * escala, z)
    luz_v = {"frente": luz, "costas": (luz[0], luz[1], -luz[2]), "lado": (-luz[2], luz[1], luz[0])}[vista]
    for tris, cor in tris_cor:
        for t in tris:
            n = norm(cruz(sub(t[1], t[0]), sub(t[2], t[0])))
            a, b, c = proj(t[0]), proj(t[1]), proj(t[2])
            # luz no espaço do mundo: a câmera gira, a luz gira junto (vem sempre de cima/frente da câmera)
            k = max(0.0, n[0] * luz_v[0] + n[1] * luz_v[1] + n[2] * luz_v[2])
            sh = 0.35 + 0.65 * k
            rgb = tuple(min(255, int(ch * sh)) for ch in cor)
            x0, x1 = int(max(0, min(a[0], b[0], c[0]))), int(min(largura - 1, max(a[0], b[0], c[0])) + 1)
            y0, y1 = int(max(0, min(a[1], b[1], c[1]))), int(min(altura - 1, max(a[1], b[1], c[1])) + 1)
            den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(den) < 1e-9:
                continue
            for y in range(y0, y1):
                for x in range(x0, x1):
                    w0 = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / den
                    w1 = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / den
                    w2 = 1 - w0 - w1
                    if w0 < 0 or w1 < 0 or w2 < 0:
                        continue
                    z = w0 * a[2] + w1 * b[2] + w2 * c[2]
                    if z < zbuf[y][x]:
                        zbuf[y][x] = z
                        img[y][x] = rgb
    return img


def salvar_png(img, caminho):
    h, w = len(img), len(img[0])
    cru = b"".join(b"\0" + bytes(c for px in linha for c in px) for linha in img)
    def bloco(tipo, dado):
        return struct.pack(">I", len(dado)) + tipo + dado + struct.pack(">I", zlib.crc32(tipo + dado) & 0xFFFFFFFF)
    with open(caminho, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bloco(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + bloco(b"IDAT", zlib.compress(cru, 6)) + bloco(b"IEND", b""))


def ver(prefixo):
    corpo, musculos = cena()
    pele = (234, 184, 146)
    for vista in ("frente", "costas", "lado"):
        img = render([(corpo, (200, 150, 118)), (musculos, pele)], vista)
        salvar_png(img, f"{prefixo}_{vista}.png")
        print(f"{prefixo}_{vista}.png")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "glb":
        escrever_glb(sys.argv[2])
    elif len(sys.argv) == 3 and sys.argv[1] == "ver":
        ver(sys.argv[2])
    else:
        print(__doc__)
