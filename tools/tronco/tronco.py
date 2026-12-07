"""Tronco do bodybuilder (fase 1): volume esculpido por campo de distância, uma pele só.

Coordenadas: x = lado (direita negativo), y = altura (cintura em 0), z = frente.
Uso: python3 -I tools/tronco/tronco.py saida.npz
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import sdf as S  # noqa: E402

PASSO = 0.018


def espelhar(f):
    """Aplica uma forma do lado direito nos dois lados (usa |x|)."""
    def g(P):
        Q = P.copy()
        Q[..., 0] = -np.abs(Q[..., 0])
        return f(Q)
    return g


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
    pec = E(Pm, (-0.44, 1.32, 0.36), (0.52, 0.38, 0.32))
    f = U(f, pec, 0.12)
    # --- abdômen e oblíquos
    f = U(f, E(P, (0, 0.58, 0.24), (0.36, 0.64, 0.24)), 0.14)
    f = U(f, E(Pm, (-0.42, 0.4, 0.08), (0.24, 0.42, 0.3)), 0.14)
    # --- pinceladas (sulcos)
    frente = 1 / (1 + np.exp(-z / 0.05))
    tras = 1 - frente
    # linha do meio do abdômen e entre os peitorais
    f = sulco(P, f, ax, 0.035 * frente * (y > -0.05) * (y < 1.75), 0.04)
    # 3 linhas do tanquinho
    for h in (0.94, 0.66, 0.38):
        f = sulco(P, f, np.abs(y - h), 0.025 * frente * np.exp(-(ax / 0.33) ** 8), 0.035)
    # borda de baixo do peitoral
    d_pec = np.abs(pec)
    f = sulco(P, f, d_pec, 0.02 * frente * (y < 1.4), 0.035)
    # separação peito / deltoide
    f = sulco(P, f, np.abs(delt), 0.018 * (y < 1.95), 0.04)
    # borda da dorsal (linha do V nas costas) e sulco entre trapézio médio e escápula
    f = sulco(P, f, np.abs(E(Pm, (-0.78, 1.08, -0.22), (0.5, 0.66, 0.36))), 0.016 * tras * (y < 1.25), 0.04)
    f = sulco(P, f, np.abs(E(Pm, (-0.58, 1.4, -0.4), (0.36, 0.3, 0.2))), 0.014 * tras, 0.035)
    # coluna
    f = sulco(P, f, ax, 0.03 * tras * (y > 0.0) * (y < 1.8), 0.07)
    # --- cortes: só o tronco (fecha embaixo, no pescoço e no começo do braço)
    f = S.corte_suave(f, y + 0.32, 0.06)        # embaixo
    f = S.corte_suave(f, 2.3 - y, 0.04)           # pescoço
    f = S.corte_suave(f, 1.5 - ax, 0.05)           # braço
    return f


def main():
    lo, hi = np.array([-1.9, -0.6, -1.1]), np.array([1.9, 2.4, 1.1])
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
