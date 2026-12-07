"""Corpo magro (0%) feito no Blender: um corpo de pessoa normal, e o modelo "encolhido" em cima dele.

1. Monta um manequim magro com formato humano (metaballs ao longo do esqueleto R15, coluna reta).
2. Pega a malha do modelo (mesma malha, mesmos pontos) e encolhe cada ponto até a pele do manequim
   (Shrinkwrap), depois alisa (sem mexer em mãos e pés, que ficam iguais ao modelo).
3. Salva a posição de cada ponto no corpo magro. A pele do jogo cresce de lá até o modelo.

Roda com o Python do Blender (bpy):
  /opt/bpy-venv/bin/python -I tools/blender_magro.py entrada.npz saida.npz [manequim.npz]
entrada.npz: V (pontos do modelo, sistema do jogo) e I (triângulos). saida.npz: B (pontos no corpo magro).
"""
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

ESCALA, PE_NO_CHAO = 0.85, -2.56   # igual a tools/molde.py


def ponto(x, h, z):
    """Coordenadas do molde (x, altura, frente) -> sistema do jogo."""
    return Vector((x * ESCALA, (h - 0.17) * ESCALA + PE_NO_CHAO, z * ESCALA))


# ---------------------------------------------------------------------------
# Manequim magro. Coordenadas do molde, lado direito (x negativo); o esquerdo é espelhado.
#   ("bola", centro, raios x/altura/frente)   ("tubo", ponta A, ponta B, raio)
CENTRO = [
    ("tubo", (0, 5.15, -0.04), (0, 5.5, -0.02), 0.21),      # pescoço
    ("bola", (0, 4.6, -0.01), (0.66, 0.62, 0.4)),       # caixa torácica
    ("bola", (0, 4.0, 0.02), (0.55, 0.55, 0.33)),       # barriga
    ("bola", (0, 3.5, 0.0), (0.5, 0.38, 0.3)),          # cintura
    ("bola", (0, 3.0, -0.02), (0.68, 0.48, 0.38)),      # quadril (short)
]
LADO = [
    ("tubo", (-0.12, 5.1, -0.06), (-1.0, 4.85, -0.02), 0.25),   # caimento do ombro (pescoço até o ombro)
    ("bola", (-1.13, 4.8, 0.0), (0.28, 0.27, 0.27)),   # ombro
    ("bola", (-0.78, 4.35, -0.1), (0.4, 0.34, 0.17)),   # axila / dorsal fino, achatado (liga o tronco ao braço)
    ("tubo", (-1.2, 4.75, 0.0), (-1.33, 3.68, 0.0), 0.2),    # braço
    ("tubo", (-1.33, 3.66, 0.0), (-1.36, 3.08, 0.0), 0.17),  # antebraço
    ("bola", (-1.37, 2.85, 0.0), (0.17, 0.25, 0.17)),   # mão (só para o encaixe; a mão fica igual ao modelo)
    ("tubo", (-0.3, 2.6, 0.0), (-0.41, 1.35, 0.02), 0.3),    # coxa (encostada em cima: sem buraco no meio das pernas)
    ("tubo", (-0.41, 1.3, 0.0), (-0.41, 0.5, -0.02), 0.2),   # canela
    ("bola", (-0.41, 0.35, 0.1), (0.2, 0.18, 0.35)),    # pé (só para o encaixe)
]
PELE_RAIO = 1.0   # multiplica todos os raios
ALISAR_MANEQUIM = 60  # suaviza as emendas entre as formas


def elementos():
    for e in CENTRO:
        yield e
    for e in LADO:
        yield e
        if e[0] == "bola":
            _, (x, h, z), r = e
            yield ("bola", (-x, h, z), r)
        else:
            _, (x1, h1, z1), (x2, h2, z2), r = e
            yield ("tubo", (-x1, h1, z1), (-x2, h2, z2), r)


def manequim():
    """Junta elipsoides e cápsulas, une tudo (remesh por voxels) e alisa as emendas."""
    import bmesh
    bm = bmesh.new()
    for e in elementos():
        if e[0] == "bola":
            _, c, (rx, rh, rz) = e
            geo = bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=1.0)
            vs = geo["verts"]
            for v in vs:
                v.co = ponto(*c) + Vector((v.co.x * rx, v.co.y * rh, v.co.z * rz)) * ESCALA * PELE_RAIO
        else:
            _, a, b, r = e
            pa, pb = ponto(*a), ponto(*b)
            eixo = pb - pa
            q = Vector((0, 0, 1)).rotation_difference(eixo.normalized())
            rr = r * ESCALA * PELE_RAIO
            geo = bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=rr, radius2=rr, depth=eixo.length)
            for v in geo["verts"]:
                v.co = (pa + pb) / 2 + q @ v.co
            for pnt in (pa, pb):
                geo = bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=rr)
                for v in geo["verts"]:
                    v.co = v.co + pnt
    me = bpy.data.meshes.new("magro")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("magro", me)
    bpy.context.scene.collection.objects.link(obj)
    rm = obj.modifiers.new("unir", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 0.02
    sm = obj.modifiers.new("alisar", "SMOOTH")
    sm.factor = 1.0
    sm.iterations = ALISAR_MANEQUIM
    dg = bpy.context.evaluated_depsgraph_get()
    malha = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    alvo = bpy.data.objects.new("magro_malha", malha)
    bpy.context.scene.collection.objects.link(alvo)
    return alvo


def main():
    entrada, saida = sys.argv[1], sys.argv[2]
    extra = sys.argv[3] if len(sys.argv) > 3 else None
    bpy.ops.wm.read_factory_settings(use_empty=True)
    d = np.load(entrada)
    V, I = d["V"], d["I"]
    alvo = manequim()

    me = bpy.data.meshes.new("modelo")
    me.from_pydata([tuple(v) for v in V], [], [tuple(int(i) for i in t) for t in I])
    obj = bpy.data.objects.new("modelo", me)
    bpy.context.scene.collection.objects.link(obj)

    # mãos e pés ficam iguais ao modelo; o resto encolhe até o manequim
    h = (V[:, 1] - PE_NO_CHAO) / ESCALA + 0.17
    ax = np.abs(V[:, 0]) / ESCALA
    mao = np.clip((3.05 - h) / 0.2, 0, 1) * (ax > 0.95)
    pe = np.clip((0.6 - h) / 0.2, 0, 1)
    peso = 1 - np.maximum(mao, pe)
    grupo = obj.vertex_groups.new(name="encolhe")
    for i, w in enumerate(peso):
        if w > 0:
            grupo.add([i], float(w), "REPLACE")

    sw = obj.modifiers.new("encolher", "SHRINKWRAP")
    sw.target = alvo
    sw.wrap_method = "NEAREST_SURFACEPOINT"
    sw.vertex_group = "encolhe"
    lisa = obj.modifiers.new("alisar", "CORRECTIVE_SMOOTH")
    lisa.iterations = 12
    lisa.factor = 0.5
    lisa.smooth_type = "LENGTH_WEIGHTED"
    lisa.use_only_smooth = True
    lisa.vertex_group = "encolhe"
    sw2 = obj.modifiers.new("encostar", "SHRINKWRAP")
    sw2.target = alvo
    sw2.wrap_method = "NEAREST_SURFACEPOINT"
    sw2.vertex_group = "encolhe"
    lisa2 = obj.modifiers.new("alisar2", "LAPLACIANSMOOTH")
    lisa2.iterations = 4
    lisa2.lambda_factor = 0.4
    lisa2.vertex_group = "encolhe"

    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    m2 = ev.to_mesh()
    B = np.array([v.co[:] for v in m2.vertices])
    assert len(B) == len(V)
    np.savez(saida, B=B)
    if extra:
        mm = alvo.data
        MV = np.array([v.co[:] for v in mm.vertices])
        MI = np.array([p.vertices[:] for p in mm.polygons if len(p.vertices) == 3] +
                      [(p.vertices[0], p.vertices[2], p.vertices[3]) for p in mm.polygons if len(p.vertices) == 4] +
                      [(p.vertices[0], p.vertices[1], p.vertices[2]) for p in mm.polygons if len(p.vertices) == 4])
        np.savez(extra, V=MV, I=MI)
    print("corpo magro:", len(B), "pontos; manequim:", len(alvo.data.vertices), "pontos")


if __name__ == "__main__":
    main()
