"""Testes do protótipo de crescimento (peitoral, bíceps, deltoide).

Para cada região, cresce só aquele músculo (0%, 50%, 100%) e confere:
  - a pele nunca é empurrada para dentro do corpo;
  - o lado oposto (costas / tríceps) praticamente não se mexe;
  - a direção principal do crescimento é a certa (peitoral para frente, deltoide para o lado...);
  - partes que não deveriam ser afetadas ficam paradas.
Com --imagens PASTA, também desenha a região de frente, de lado e de costas.

Uso:  python3 -I tools/testar_musculos.py [--imagens /tmp/testes]
Coordenadas do arquivo: frente = +Z, direita do personagem = -X.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import gerar_corpo as G  # noqa: E402

REGIOES = {
    "Peitoral": ["PeitoralClavicular", "PeitoralEsternal"],
    "Biceps": ["BicepsLongo", "BicepsCurto"],
    "Deltoide": ["DeltoideAnterior", "DeltoideLateral", "DeltoidePosterior"],
}
TOL_DENTRO = 0.01   # studs que a pele pode afundar (erro numérico)
TOL_OPOSTO = 0.015  # studs que o lado oposto pode se mexer


def deslocamentos(partes, cabs, musculos, g):
    tr = G.transformacoes_jogo(cabs, {mu: g for mu in musculos})
    saida = {}
    for nome, d in partes.items():
        P, _ = G.esfolar(d["P"], d["N"], d["pesos"], tr)
        saida[nome] = P - d["P"]
    return saida


def testar():
    partes, cabs = G.construir_corpo()
    falhas = []
    linhas = []

    def conferir(cond, texto):
        linhas.append(("OK   " if cond else "FALHA") + "  " + texto)
        if not cond:
            falhas.append(texto)

    for regiao, musculos in REGIOES.items():
        for g in (0.5, 1.0):
            D = deslocamentos(partes, cabs, musculos, g)
            pct = int(g * 100)
            # 1) nada afunda para dentro do corpo
            pior = 0.0
            for nome, d in D.items():
                para_fora = np.einsum("ij,ij->i", d, partes[nome]["N"])
                pior = min(pior, float(para_fora.min()))
            conferir(pior > -TOL_DENTRO, f"{regiao} {pct}%: pele não entra no corpo (pior {pior:+.3f})")
            # 2) partes que não têm esse músculo ficam paradas
            donos = {c["parte"] for c in cabs if c["musculo"] in musculos}
            if regiao != "Deltoide":  # deltoide cobre o ombro: mexe no tronco perto do braço (de propósito)
                outras = max(float(np.abs(d).max()) for n, d in D.items() if n not in donos and n != "LowerTorso")
                conferir(outras < TOL_OPOSTO, f"{regiao} {pct}%: outras partes paradas (máx {outras:.3f})")

            if regiao == "Peitoral":
                P0, d = partes["UpperTorso"]["P"], D["UpperTorso"]
                costas = P0[:, 2] < 0
                m_costas = float(np.linalg.norm(d[costas], axis=1).max())
                conferir(m_costas < TOL_OPOSTO, f"Peitoral {pct}%: costas não aumentam (máx {m_costas:.3f})")
                conferir(float(d[:, 2].min()) > -TOL_DENTRO, f"Peitoral {pct}%: nada anda para trás ({d[:, 2].min():+.3f})")
                frente, lado, vert = float(d[:, 2].max()), float(np.abs(d[:, 0]).max()), float(np.abs(d[:, 1]).max())
                conferir(frente > 1.5 * lado and frente > 1.5 * vert,
                         f"Peitoral {pct}%: cresce mais para frente ({frente:.3f}) que para o lado ({lado:.3f}) e vertical ({vert:.3f})")
            else:
                for braco in ("RightUpperArm", "LeftUpperArm"):
                    P0, d = partes[braco]["P"], D[braco]
                    cx, cz = P0[:, 0].mean(), P0[:, 2].mean()
                    if regiao == "Biceps":
                        triceps = (P0[:, 2] - cz) < -0.12
                        m_tri = float(np.linalg.norm(d[triceps], axis=1).max())
                        conferir(m_tri < TOL_OPOSTO, f"Bíceps {pct}% {braco}: tríceps não incha (máx {m_tri:.3f})")
                        frente = float(d[:, 2].max())
                        conferir(frente > 0.05 * g, f"Bíceps {pct}% {braco}: frente do braço cresce ({frente:.3f})")
                    else:
                        fora = np.sign(cx)  # direita = -X
                        lateral = float((d[:, 0] * fora).max())
                        dentro = (P0[:, 0] - cx) * fora < -0.15
                        medial = float(np.linalg.norm(d[dentro], axis=1).max())
                        conferir(lateral > 0.08 * g, f"Deltoide {pct}% {braco}: ombro abre para o lado ({lateral:.3f})")
                        conferir(medial < 0.05, f"Deltoide {pct}% {braco}: lado de dentro do braço quase parado ({medial:.3f})")
    return partes, cabs, linhas, falhas


def imagens(partes, cabs, pasta):
    from PIL import Image, ImageDraw
    os.makedirs(pasta, exist_ok=True)
    pele, short = np.array([224, 172, 138]), np.array([200, 35, 35])
    L = np.array([0.35, 0.6, 0.7])
    L /= np.linalg.norm(L)
    vistas = (("frente", 0.0), ("lado", -math.pi / 2), ("costas", math.pi))

    def desenhar(tr, ang, W=360):
        img = Image.new("RGB", (W, W), (36, 36, 44))
        dr = ImageDraw.Draw(img)
        ca, sa = math.cos(ang), math.sin(ang)
        tris = []
        for nome, d in partes.items():
            P, N = G.esfolar(d["P"], d["N"], d["pesos"], tr)
            R = np.stack([P[:, 0] * ca + P[:, 2] * sa, P[:, 1], -P[:, 0] * sa + P[:, 2] * ca], 1)
            RN = np.stack([N[:, 0] * ca + N[:, 2] * sa, N[:, 1], -N[:, 0] * sa + N[:, 2] * ca], 1)
            T = R[d["I"]]
            fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 2]
            n = RN[d["I"]].sum(1)
            n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
            sh = 0.3 + 0.7 * np.clip(n @ L, 0, None)
            cor = short if nome == "LowerTorso" else pele
            for i in np.nonzero(fn > 0)[0]:
                tris.append((T[i, :, 2].mean(), T[i], tuple(int(x) for x in np.clip(cor * sh[i], 0, 255))))
        tris.sort(key=lambda t: t[0])
        for _, T, cor in tris:
            dr.polygon([(W / 2 + x * 62, W * 0.47 - y * 62) for x, y, _ in T], fill=cor)
        return img

    for regiao, musculos in REGIOES.items():
        grade = Image.new("RGB", (360 * 3, 360 * 3))
        for i, g in enumerate((0.0, 0.5, 1.0)):
            tr = G.transformacoes_jogo(cabs, {mu: g for mu in musculos})
            for j, (_, ang) in enumerate(vistas):
                grade.paste(desenhar(tr, ang), (j * 360, i * 360))
        caminho = os.path.join(pasta, f"teste_{regiao.lower()}.png")
        grade.save(caminho)
        print("imagem:", caminho, "(linhas: 0%, 50%, 100% | colunas: frente, lado, costas)")


if __name__ == "__main__":
    partes, cabs, linhas, falhas = testar()
    print("\n".join(linhas))
    if "--imagens" in sys.argv:
        imagens(partes, cabs, sys.argv[sys.argv.index("--imagens") + 1])
    print(f"\n{len(linhas) - len(falhas)}/{len(linhas)} verificações ok")
    sys.exit(1 if falhas else 0)
