"""Tronco do bodybuilder (fase 1): volume esculpido por campo de distância, uma pele só.

Coordenadas: x = lado (direita negativo), y = altura (cintura em 0), z = frente.
Uso: python3 -I tools/tronco/tronco.py saida.npz
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import sdf as S  # noqa: E402

PASSO = 0.015
GOMOS = 8                        # quantos gominhos do abdômen aparecem (2, 4, 6 ou 8)
ABS_LINHAS = (1.1, 0.82, 0.54, 0.22)   # altura do meio de cada fileira de gominhos (de cima para baixo)
ABS_SULCOS = (0.96, 0.68, 0.4)         # linhas entre as fileiras


def espelhar(f):
    """Aplica uma forma do lado direito nos dois lados (usa |x|)."""
    def g(P):
        Q = P.copy()
        Q[..., 0] = -np.abs(Q[..., 0])
        return f(Q)
    return g


def abaixo(y, h, w=0.06):
    """1 abaixo da altura h, 0 acima, com transição suave (máscara sem degrau)."""
    return 1 / (1 + np.exp((y - h) / w))


def sulco(P, f, dist, fundo, largura):
    """Pincelada de sulco: afunda a pele ao longo de uma linha (dist = distância até a linha)."""
    return f + fundo * np.exp(-(dist / largura) ** 2)


def campo(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    E = S.elipsoide
    U = S.uniao_suave
    ax = np.abs(x)
    Pm = P.copy()
    Pm[..., 0] = -ax   # lado direito espelhado
    C = S.capsula
    # --- massa base: caixa torácica larga, cintura fina, quadril
    f = E(P, (0, 1.15, -0.06), (0.9, 0.76, 0.6))
    f = U(f, E(P, (0, 0.42, 0.0), (0.5, 0.62, 0.39)), 0.25)        # cintura
    f = U(f, E(P, (0, -0.12, -0.02), (0.58, 0.4, 0.42)), 0.2)      # quadril
    f = U(f, C(P, (0, 1.8, -0.06), (0, 2.5, -0.04), 0.3), 0.15)    # pescoço
    # --- costas: dorsais largas (asa do V), trapézio, redondo maior, eretores
    f = U(f, E(Pm, (-0.78, 1.08, -0.22), (0.5, 0.66, 0.36)), 0.2)
    f = U(f, E(Pm, (-0.42, 0.55, -0.2), (0.3, 0.45, 0.25)), 0.2)   # dorsal descendo até a cintura
    f = U(f, C(Pm, (-0.05, 2.02, -0.12), (-0.95, 1.8, -0.05), 0.22), 0.18)   # trapézio (pescoço -> ombro)
    f = U(f, E(P, (0, 1.5, -0.36), (0.42, 0.5, 0.22)), 0.15)       # trapézio médio
    f = U(f, E(Pm, (-0.58, 1.4, -0.4), (0.36, 0.3, 0.2)), 0.1)      # infraespinhal (em cima da escápula)
    f = U(f, E(Pm, (-0.86, 1.3, -0.3), (0.26, 0.22, 0.2)), 0.1)     # redondo maior (liga a dorsal ao braço)
    f = U(f, C(Pm, (-0.15, -0.05, -0.33), (-0.15, 0.9, -0.33), 0.12), 0.12)  # eretores da espinha
    # --- ombros: deltoides grandes e redondos, descendo para o braço
    delt = E(Pm, (-1.2, 1.55, 0.0), (0.44, 0.5, 0.5))
    f = U(f, delt, 0.16)
    f = U(f, E(Pm, (-1.3, 1.15, 0.0), (0.36, 0.42, 0.38)), 0.15)   # começo do braço
    # --- peito: dois peitorais volumosos, projetados para frente
    pec = E(Pm, (-0.47, 1.32, 0.31), (0.58, 0.42, 0.29))
    f = U(f, pec, 0.12)
    # --- abdômen e oblíquos
    f = U(f, E(P, (0, 0.58, 0.24), (0.36, 0.64, 0.24)), 0.14)
    f = U(f, E(Pm, (-0.42, 0.4, 0.08), (0.24, 0.42, 0.3)), 0.14)
    # --- pinceladas (sulcos e volumes finos)
    frente = 1 / (1 + np.exp(-z / 0.05))
    tras = 1 - frente
    lado = 1 / (1 + np.exp(-(ax - 0.5) / 0.05))
    # gominhos do abdômen: 4 fileiras x 2 colunas, cada um um pouco estufado
    for k, h in enumerate(ABS_LINHAS):
        if k >= GOMOS // 2:
            break
        alto = 0.13 if k < 3 else 0.17
        gomo = np.exp(-((ax - 0.17) / 0.13) ** 4 - ((y - h) / alto) ** 4)
        f = f - 0.03 * gomo * frente
    # linha do meio do abdômen e entre os peitorais
    f = sulco(P, f, ax, 0.05 * frente * (1 - abaixo(y, -0.1)) * abaixo(y, 1.75), 0.035)
    # linhas do tanquinho (entre as fileiras de gominhos)
    for h in ABS_SULCOS:
        f = sulco(P, f, np.abs(y - h), 0.04 * frente * np.exp(-(ax / 0.34) ** 8), 0.03)
    # borda lateral do abdômen (separa dos oblíquos)
    f = sulco(P, f, np.abs(ax - 0.36 - 0.05 * (0.7 - y)), 0.035 * frente * (1 - abaixo(y, -0.05)) * abaixo(y, 1.05), 0.035)
    # serrátil: "dedinhos" na costela, embaixo do peitoral
    for k in range(4):
        hc = 1.08 - 0.13 * k
        d = np.abs((y - hc) - 0.45 * (ax - 0.62))
        f = sulco(P, f, d, 0.022 * frente * np.exp(-((ax - 0.62) / 0.12) ** 2) * abaixo(np.abs(z), 0.45), 0.025)
    # borda de baixo do peitoral
    f = sulco(P, f, np.abs(pec), 0.03 * frente * abaixo(y, 1.42), 0.035)
    # separação peito / deltoide e as 3 cabeças do deltoide
    f = sulco(P, f, np.abs(delt), 0.026 * abaixo(y, 1.95), 0.035)
    for zc in (-0.17, 0.17):
        d = np.abs(z - zc - 0.15 * (1.55 - y) * np.sign(zc))
        f = sulco(P, f, d, 0.02 * np.exp(-((ax - 1.32) / 0.2) ** 2) * abaixo(y, 1.85) * (1 - abaixo(y, 1.1)), 0.03)
    # trapézio: contorno do "losango" nas costas
    trap = np.abs(E(P, (0, 1.5, -0.36), (0.42, 0.5, 0.22)))
    f = sulco(P, f, trap, 0.022 * tras, 0.035)
    # borda da dorsal (linha do V nas costas) e sulcos da escápula
    f = sulco(P, f, np.abs(E(Pm, (-0.78, 1.08, -0.22), (0.5, 0.66, 0.36))), 0.028 * tras * abaixo(y, 1.3), 0.035)
    f = sulco(P, f, np.abs(E(Pm, (-0.58, 1.4, -0.4), (0.36, 0.3, 0.2))), 0.02 * tras * abaixo(y, 1.38, 0.05), 0.035)
    f = sulco(P, f, np.abs(E(Pm, (-0.86, 1.3, -0.3), (0.26, 0.22, 0.2))), 0.014 * tras * abaixo(y, 1.3, 0.05), 0.035)
    # coluna e os dois eretores do lado
    f = sulco(P, f, ax, 0.045 * tras * (1 - abaixo(y, -0.1)) * abaixo(y, 1.8), 0.05)
    f = sulco(P, f, np.abs(ax - 0.29), 0.022 * tras * (1 - abaixo(y, -0.1)) * abaixo(y, 0.85), 0.04)
    # --- cortes: só o tronco (fecha embaixo, no pescoço e no começo do braço)
    f = S.corte_suave(f, y + 0.32, 0.06)        # embaixo
    f = S.corte_suave(f, 2.3 - y, 0.04)           # pescoço
    f = S.corte_suave(f, 1.5 - ax, 0.05)           # braço
    return f


def main():
    lo, hi = np.array([-1.6, -0.45, -0.95]), np.array([1.6, 2.4, 1.0])
    eixos = [np.arange(a, b + PASSO, PASSO) for a, b in zip(lo, hi)]
    X, Y, Z = np.meshgrid(*eixos, indexing="ij")
    P = np.stack([X, Y, Z], -1)
    F = np.empty(X.shape)
    for i in range(0, X.shape[0], 16):
        F[i:i + 16] = campo(P[i:i + 16])
    V, Q = S.surface_nets(F, lo, PASSO)
    np.savez(sys.argv[1], V=V, Q=Q)
    print("tronco:", len(V), "pontos,", len(Q), "quadrados")


if __name__ == "__main__":
    main()
