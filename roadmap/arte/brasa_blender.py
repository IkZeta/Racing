"""Genera un estudio de las tres etapas y una referencia aislada para modelado."""
import math
from pathlib import Path

import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Ejecutar en segundo plano desde la terminal con blender -b.")

bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
root=Path(__file__).resolve().parents[2] / 'build' / 'brasa'
def aim(obj,target):
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
for idx in (1,2,3):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(root/f'Brasa_{idx}.glb'))
    objects=list(bpy.context.selected_objects)
    roots=[obj for obj in objects if obj.parent is None]
    for obj in roots:
        obj.location.x+=(2-idx)*2.12
        obj.rotation_mode="XYZ"
        obj.rotation_euler.z=math.radians({1: -24, 2: 0, 3: 36}[idx])
        obj.scale*=0.7
    bpy.context.view_layer.update()
    meshes=[o for o in objects if o.type=='MESH']
    verts=[o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    height=max(v.z for v in verts)-min(v.z for v in verts)
    for obj in roots:
        obj.location.z-=min(v.z for v in verts)
    print('Stage',idx,'height',height,'triangles',sum(len(o.data.polygons) for o in meshes),'root',roots)
    assert abs(height-[1.569,1.707,1.773][idx-1])<0.003
    for obj in meshes:
        assert len(obj.data.color_attributes)>0
bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,-0.002))
plane=bpy.context.object
plane.name="Estudio"
mat=bpy.data.materials.new('Azul')
mat.diffuse_color=(0.10,0.18,0.37,1)
plane.data.materials.append(mat)
bpy.ops.object.camera_add(location=(0,12,2.9))
cam=bpy.context.object
cam.data.type='ORTHO'
cam.data.ortho_scale=6.75
aim(cam,(0,0,.8))
sc.camera=cam
for name,pos,power,size,col in [('Sol',(4,4,6),650,5,(1.0,0.89,0.78)),('Cielo',(-4.5,4,3.8),440,4,(.7,.87,1)),('Ribete',(-2,-3,4.5),780,3,(1,.85,.67))]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    lamp=bpy.context.object
    lamp.name=name
    aim(lamp,(0,0,.8))
    lamp.data.energy=power
    lamp.data.shape='DISK'
    lamp.data.size=size
    lamp.data.color=col
sc.world=bpy.data.worlds.new('Luz de estudio')
sc.world.color=(0.35,0.4,0.52)
sc.render.engine='CYCLES'
sc.cycles.samples=16
sc.cycles.max_bounces=3
sc.cycles.sample_clamp_indirect=1.5
sc.cycles.use_denoising=False
sc.render.resolution_x=1500
sc.render.resolution_y=550
sc.render.resolution_percentage=100
sc.render.filepath='//Brasa.png'
sc.render.film_transparent=False
sc.view_settings.view_transform="Standard"
sc.view_settings.exposure=-1.05
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(root/'Brasa.blend'),compress=True)
bpy.ops.render.render(write_still=True)

# La referencia de una sola criatura evita que se modele el grupo completo.
for name in ['Brasa_2', 'Brasa_3']:
    for obj in bpy.data.objects[name].children_recursive:
        obj.hide_render = True
plane.hide_render = True
sc.render.film_transparent = True
cam.location = (2.12, 12, 2.2)
cam.data.ortho_scale = 1.94
aim(cam, (2.12, 0, .8))
sc.render.resolution_x = 896
sc.render.resolution_y = 896
sc.render.image_settings.color_mode = 'RGBA'
sc.render.filepath = '//Brasa_Inicial.png'
bpy.ops.render.render(write_still=True)
