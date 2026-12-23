# Pedra do Atlas Stone Lift: esfera de rocha natural (lascas, amassados e furinhos), raio 0,5.
# O relevo fica dentro de 4% do raio, para as mãos e o peito encostarem nela sem furar nem flutuar.
# flatpak run --filesystem=home org.blender.Blender -b --python-exit-code 3 -P $PWD/tools/pedra/pedra.py
import bpy, math, os, random
from mathutils import Vector, noise
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1)
o = bpy.context.object
o.name = "PedraAtlas"
def direcao():
    z, a = random.uniform(-1, 1), random.uniform(0, 2 * math.pi)
    r = math.sqrt(1 - z * z)
    return Vector((r * math.cos(a), r * math.sin(a), z))
lascas = [(direcao(), random.uniform(0.955, 0.985)) for _ in range(34)]   # planos que tiram um pedaço
furos = [(direcao(), random.uniform(0.05, 0.13), random.uniform(0.01, 0.028)) for _ in range(46)]
for v in o.data.vertices:
    d = v.co.normalized()
    r = 1 + 0.014 * noise.noise(d * 1.7) + 0.012 * noise.noise(d * 5) + 0.007 * noise.noise(d * 14)
    for n, corte in lascas:
        c = d.dot(n)
        if c > 0.5:
            r = min(r, corte / c + 0.004 * noise.noise(d * 9))
    for n, raio, fundo in furos:
        a = math.acos(max(-1, min(1, d.dot(n))))
        if a < raio:
            r -= fundo * (1 - (a / raio) ** 2)
    v.co = d * r * 0.5
m = o.modifiers.new("menos", "DECIMATE")
m.ratio = 0.3
bpy.ops.object.modifier_apply(modifier="menos")
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(24))
rs = [v.co.length for v in o.data.vertices]
print("tris", len(o.data.polygons), "raio", min(rs), max(rs))
assert min(rs) > 0.46 and max(rs) < 0.52
saida = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "pedra", "pedra_atlas.glb")
os.makedirs(os.path.dirname(saida), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=saida, export_format="GLB", export_apply=True)
