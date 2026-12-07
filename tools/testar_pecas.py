"""Testes das peças sólidas de músculo (peito, bíceps, deltoide).

Cada peça cresce por igual a partir da âncora (escala uniforme), como no jogo:
  escala = ESCALA_MIN + (1 - ESCALA_MIN) * crescimento
Confere:
  - com crescimento 0 a peça está toda escondida dentro do corpo;
  - com 100% ela aparece para fora do corpo (pelo lado certo: peito para frente etc.);
  - a peça nunca aparece do outro lado do corpo (costas / tríceps).
Com --imagens PASTA, desenha cada região em 0%, 50% e 100% de frente, de lado e de costas.

Uso: python3 -I tools/testar_pecas.py [--imagens /tmp/testes]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import gerar_corpo as G  # noqa: E402
import gerar_pecas as GP  # noqa: E402

ESCALA_MIN = 0.2  # igual a Pecas.luau
REGIOES = {
    "Peitoral": ["PeitoralClavicular", "PeitoralEsternal"],
    "Biceps": ["BicepsLongo", "BicepsCurto"],
    "Deltoide": ["DeltoideAnterior", "DeltoideLateral", "DeltoidePosterior"],
    "Costas": ["TrapezioSuperior", "Trapezio", "Dorsal"],
    "Triceps": ["TricepsLongo", "TricepsLateral", "TricepsMedial"],
    "Antebraco": ["Braquiorradial", "FlexoresAntebraco", "ExtensoresAntebraco"],
    "Abdomen": ["Abdomen", "Obliquos"],
}


def dentro(P, nomes):
    """True para cada ponto que está dentro de alguma das partes do corpo."""
    res = np.zeros(len(P), bool)
    for nome in nomes:
        f = G.FORMAS[nome]
        y_topo, y_base = f["perfil"][0][0], f["perfil"][-1][0]
        for k, (x, y, z) in enumerate(P):
            if res[k] or not (y_base <= y <= y_topo):
                continue
            a, b, dz = G.interp_perfil(f["perfil"], y)
            q = abs((x - G.cx_em(f, y)) / a) ** f["p"] + abs((z - dz) / b) ** f["p"]
            res[k] = q <= 1.0
    return res


def escalar(p, g):
    s = ESCALA_MIN + (1 - ESCALA_MIN) * g
    return p["ancora"] + (p["P"] - p["ancora"]) * s


def testar(lista):
    linhas, falhas = [], []
    corpo = list(G.FORMAS.keys())

    def conferir(cond, texto):
        linhas.append(("OK   " if cond else "FALHA") + "  " + texto)
        if not cond:
            falhas.append(texto)

    for p in lista:
        P0 = escalar(p, 0.0)
        escondido = dentro(P0, corpo).mean()
        conferir(escondido > 0.999, f"{p['nome']} 0%: escondida dentro do corpo ({escondido * 100:.0f}%)")
        P1 = escalar(p, 1.0)
        fora = ~dentro(P1, corpo)
        conferir(fora.mean() > 0.15, f"{p['nome']} 100%: aparece fora do corpo ({fora.mean() * 100:.0f}% da peça)")
        if fora.any():
            media = P1[fora].mean(0) - p["ancora"]
            if "Peitoral" in p["nome"]:
                ok = media[2] > 0  # frente = +Z
                conferir(ok and P1[fora][:, 2].min() > 0, f"{p['nome']} 100%: aparece só na frente do peito")
            elif "Biceps" in p["nome"]:
                cz = -0.03  # tolerância: borda do lado de dentro do braço
                conferir(P1[fora][:, 2].min() > cz, f"{p['nome']} 100%: aparece só na frente do braço (nada no tríceps)")
            elif "Trapezio_" in p["nome"] or "Dorsal" in p["nome"] or "Triceps" in p["nome"]:
                conferir(P1[fora][:, 2].max() < 0.2, f"{p['nome']} 100%: aparece atrás (pode passar um pouco para o lado)")
            elif "DeltoideLateral" in p["nome"]:
                conferir(abs(media[0]) > abs(media[2]), f"{p['nome']} 100%: aparece para o lado")
    return linhas, falhas


def imagens(lista, pasta):
    from PIL import Image, ImageDraw
    os.makedirs(pasta, exist_ok=True)
    partes, cabs = G.construir_corpo()
    tr0 = G.transformacoes_jogo(cabs, 0.0)
    corpo = {}
    for nome, d in partes.items():
        P, N = G.esfolar(d["P"], d["N"], d["pesos"], tr0)
        corpo[nome] = (P, N, d["I"])
    pele, short = np.array([224, 172, 138]), np.array([200, 35, 35])
    L = np.array([0.35, 0.6, 0.7])
    L /= np.linalg.norm(L)
    vistas = (0.0, -math.pi / 2, math.pi)

    def desenhar(malhas, ang, W=360):
        img = Image.new("RGB", (W, W), (36, 36, 44))
        dr = ImageDraw.Draw(img)
        ca, sa = math.cos(ang), math.sin(ang)
        tris = []
        for P, N, I, cor in malhas:
            R = np.stack([P[:, 0] * ca + P[:, 2] * sa, P[:, 1], -P[:, 0] * sa + P[:, 2] * ca], 1)
            RN = np.stack([N[:, 0] * ca + N[:, 2] * sa, N[:, 1], -N[:, 0] * sa + N[:, 2] * ca], 1)
            T = R[I]
            fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 2]
            n = RN[I].sum(1)
            n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
            sh = 0.3 + 0.7 * np.clip(n @ L, 0, None)
            for i in np.nonzero(fn > 0)[0]:
                tris.append((T[i, :, 2].mean(), T[i], tuple(int(x) for x in np.clip(cor * sh[i], 0, 255))))
        tris.sort(key=lambda t: t[0])
        for _, T, cor in tris:
            dr.polygon([(W / 2 + x * 62, W * 0.47 - y * 62) for x, y, _ in T], fill=cor)
        return img

    for regiao, musculos in REGIOES.items():
        grade = Image.new("RGB", (360 * 3, 360 * 3))
        for i, g in enumerate((0.0, 0.5, 1.0)):
            malhas = [(P, N, I, short if n == "LowerTorso" else pele) for n, (P, N, I) in corpo.items()]
            for p in lista:
                if set(p["musculos"]) & set(musculos):
                    malhas.append((escalar(p, g), p["N"], p["I"], pele))
            for j, ang in enumerate(vistas):
                grade.paste(desenhar(malhas, ang), (j * 360, i * 360))
        caminho = os.path.join(pasta, f"pecas_{regiao.lower()}.png")
        grade.save(caminho)
        print("imagem:", caminho, "(linhas: 0%, 50%, 100% | colunas: frente, lado, costas)")


if __name__ == "__main__":
    lista = GP.pecas()
    linhas, falhas = testar(lista)
    print("\n".join(linhas))
    if "--imagens" in sys.argv:
        imagens(lista, sys.argv[sys.argv.index("--imagens") + 1])
    print(f"\n{len(linhas) - len(falhas)}/{len(linhas)} verificações ok")
    sys.exit(1 if falhas else 0)
