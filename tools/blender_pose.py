import bpy, math, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath="/home/user/roblox-game/assets/corpo.glb")
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
meshes=[o for o in bpy.data.objects if o.type=='MESH']
print("bones",[b.name for b in arm.data.bones])
print("meshes",len(meshes), "groups", len(meshes[0].vertex_groups), "mods",[m.type for m in meshes[0].modifiers])
pb=arm.pose.bones
for n,a in {"RightUpperArm":-0.6,"LeftUpperArm":0.5,"RightLowerArm":-0.6,"LeftUpperLeg":-0.5,"RightUpperLeg":0.4,"LeftLowerLeg":0.7}.items():
    pb[n].rotation_mode='XYZ'; pb[n].rotation_euler=(a,0,0)
mat=bpy.data.materials.new("pele"); mat.diffuse_color=(0.88,0.67,0.54,1)
for o in meshes:
    o.data.materials.clear(); o.data.materials.append(mat)
    for p in o.data.polygons: p.use_smooth=True
sc=bpy.context.scene
sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=8; sc.cycles.use_denoising=False
w=bpy.data.worlds.new('w'); sc.world=w; w.color=(0.6,0.6,0.65)
sun=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); sun.data.energy=4; sun.rotation_euler=(0.8,0.2,0.6); sc.collection.objects.link(sun)
sc.render.resolution_x=600; sc.render.resolution_y=600
cam=bpy.data.objects.new("cam",bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera=cam
import mathutils
for i,(ang) in enumerate((60,180+30)):
    r=9; a=math.radians(ang)
    cam.location=(r*math.sin(a), -r*math.cos(a)*-1 if False else r*math.cos(a), 0.3)
    # glTF +Z front -> Blender -Y front
    cam.location=(r*math.sin(a), -r*math.cos(a), 0.3)
    d=mathutils.Vector((0,0,0.0))-cam.location
    cam.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f"/tmp/out/bl_pose{i}.png"
    bpy.ops.render.render(write_still=True)
