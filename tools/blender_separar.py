"""Separa no Blender o braço das costas no modelo (a "asa" de pele atrás da axila).

No modelo o braço está colado nas costas (dorsal) entre o cotovelo e a axila. Aqui uma fatia fina é
cortada nesse lugar (boolean), a malha é refeita por voxels e alisada só perto do corte.

Uso: /opt/bpy-venv/bin/python -I tools/blender_separar.py entrada.npz saida.npz
entrada.npz: V, I (sistema do jogo). saida.npz: V, I.
"""
import sys

import bpy  # noqa: I001  (bpy primeiro: ele carrega o bmesh)
import bmesh
import numpy as np

ESCALA = 0.85          # igual a molde.ESCALA
PE_NO_CHAO = -2.56
# fatia (coordenadas do molde): x do corte, meia largura, alturas e fundura (só a parte de trás)
CORTE_X, MEIA, H0, H1, Z0, Z1 = 0.78, 0.17, 3.3, 4.45, -1.2, 0.2
VOXEL = 0.012
RAIO = 0.45            # distância do corte (molde) que é alisada
ALISAR = 150
ALVO_TRIANGULOS = 30000


def para_jogo(x, h, z):
    return (x * ESCALA, (h - 0.17) * ESCALA + PE_NO_CHAO, z * ESCALA)


def criar(nome, V, I):
    me = bpy.data.meshes.new(nome)
    me.from_pydata(V.tolist(), [], I.tolist())
    me.update()
    ob = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def fatia(lado):
    x0, x1 = lado * (CORTE_X - MEIA), lado * (CORTE_X + MEIA)
    cantos = [para_jogo(x, h, z) for x in (x0, x1) for h in (H0, H1) for z in (Z0, Z1)]
    bm = bmesh.new()
    vs = [bm.verts.new(c) for c in cantos]
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("fatia")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("fatia", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def alisar(V, I):
    """Arredonda a região do corte (média dos vizinhos, mais forte perto do corte)."""
    n = len(V)
    x = np.abs(V[:, 0]) / ESCALA
    h = (V[:, 1] - PE_NO_CHAO) / ESCALA + 0.17
    z = V[:, 2] / ESCALA
    dx = np.abs(x - CORTE_X)
    dh = np.maximum(np.maximum(H0 - h, h - H1), 0)
    dz = np.maximum(z - Z1, 0)
    w = np.clip(1.6 * (1 - np.sqrt(dx ** 2 + dh ** 2 + dz ** 2) / RAIO), 0, 1) * 0.5
    a = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]])
    a = np.concatenate([a, a[:, ::-1]])
    grau = np.bincount(a[:, 0], minlength=n).astype(float)
    for _ in range(ALISAR):
        media = np.zeros_like(V)
        np.add.at(media, a[:, 0], V[a[:, 1]])
        media /= np.maximum(grau, 1)[:, None]
        V = V + w[:, None] * (media - V)
    return V


def main():
    d = np.load(sys.argv[1])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    corpo = criar("corpo", d["V"], d["I"])
    bpy.context.view_layer.objects.active = corpo
    for lado in (-1, 1):
        f = fatia(lado)
        m = corpo.modifiers.new("corte", "BOOLEAN")
        m.operation, m.solver, m.object = "DIFFERENCE", "EXACT", f
        bpy.ops.object.modifier_apply(modifier=m.name)
        bpy.data.objects.remove(f)
    m = corpo.modifiers.new("voxel", "REMESH")
    m.mode, m.voxel_size, m.use_smooth_shade = "VOXEL", VOXEL, True
    bpy.ops.object.modifier_apply(modifier=m.name)
    m = corpo.modifiers.new("menos", "DECIMATE")
    m.ratio = min(1.0, ALVO_TRIANGULOS / len(corpo.data.polygons))
    bpy.ops.object.modifier_apply(modifier=m.name)
    me = corpo.data
    me.calc_loop_triangles()
    V = np.array([v.co[:] for v in me.vertices])
    I = np.array([t.vertices[:] for t in me.loop_triangles])
    V = alisar(V, I)
    np.savez(sys.argv[2], V=V, I=I)
    print("separado:", len(V), "pontos,", len(I), "triângulos")


main()
