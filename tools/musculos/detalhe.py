"""Relevo de um modelo de referência (.glb de personagem musculoso, em pé, olhando para +Z) para aplicar nas
malhas das regiões (regioes.py).

O relevo é a diferença entre a pele do modelo e uma versão lisa dela (muito suavizada): sobra só o detalhe
(sulcos entre os músculos, calombos, divisões), sem a forma grande. Cada vértice das malhas das regiões pega
o relevo do ponto do modelo mais perto e anda na direção da própria normal: a forma e a posição continuam as
das regiões (presas certas no corpo), a aparência vem do modelo.
"""
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import recortar  # noqa: E402  (ler o .glb e pôr o modelo no lugar do corpo)

AMOSTRA = 25000  # pontos do modelo usados para achar a forma lisa
VIZ_LISO = 64  # cada ponto da forma lisa é a média desses vizinhos (dá um raio de uns 0,15 stud)
LIMITE = 0.09  # relevo máximo (studs), para cima ou para baixo
VIZINHOS = 6  # pontos do modelo usados para cada vértice (média pesada pela distância)


def vizinhanca(T, n):
    """Arestas (i, j) da malha, nos dois sentidos."""
    e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    e = np.unique(np.concatenate([e, e[:, ::-1]]), axis=0)
    return e[:, 0], e[:, 1], np.bincount(e[:, 0], minlength=n)


def suavizar(V, T, passos):
    """Suavização de Taubin (não encolhe a malha como a média simples)."""
    i, j, grau = vizinhanca(T, len(V))
    grau = np.maximum(grau, 1)[:, None]
    for _ in range(passos):
        for fator in (0.5, -0.53):
            media = np.zeros_like(V)
            np.add.at(media, i, V[j])
            V = V + fator * (media / grau - V)
    return V


def normais(V, T):
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    N = np.zeros_like(V)
    for c in range(3):
        np.add.at(N, T[:, c], fn)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)


class Relevo:
    def __init__(self, caminho):
        V, T = recortar.ler_glb(caminho)
        V, T = recortar.soldar(V, T)
        P = V * [-recortar.ALTURA, recortar.ALTURA, -recortar.ALTURA]
        P[:, 1] += recortar.CHAO - P[:, 1].min()
        # forma lisa: cada ponto vira a média dos vizinhos numa amostra do modelo (um raio de uns 0,15 stud)
        rng = np.random.default_rng(1)
        amostra = P[rng.choice(len(P), min(AMOSTRA, len(P)), replace=False)]
        _, idx = cKDTree(amostra).query(P, k=VIZ_LISO)
        liso = amostra[idx].mean(axis=1)
        Nl = normais(P, T)  # a direção para fora é a da pele do modelo
        self.altura = np.clip(np.einsum("ij,ij->i", P - liso, Nl), -LIMITE, LIMITE)
        self.altura -= np.median(self.altura)  # relevo em volta de zero (não infla nem murcha a malha)
        self.arvore = cKDTree(liso)  # procura na forma lisa: o vértice cai no músculo certo, não num calombo vizinho
        print(f"relevo do modelo: {len(P)} pontos, de {self.altura.min():+.3f} a {self.altura.max():+.3f} studs")

    def aplicar(self, V, T, deslocamento, forca=1.0):
        """V: vértices da malha da região (no espaço dela); deslocamento: soma para levar V ao espaço do modelo."""
        N = normais(V, T)
        d, idx = self.arvore.query(V + deslocamento, k=VIZINHOS)
        peso = 1 / np.maximum(d, 1e-4)
        h = (self.altura[idx] * peso).sum(axis=1) / peso.sum(axis=1)
        # longe do modelo (mais de 0,35 stud) o relevo some aos poucos: não inventa detalhe onde o modelo não tem pele
        h *= np.clip(1 - (d[:, 0] - 0.2) / 0.15, 0, 1)
        return V + N * (h * forca)[:, None]
