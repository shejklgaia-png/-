import bpy, sys, math, time
sys.path.insert(0, '.')
import lib, model, numpy as np
from mathutils import Vector
def scene_setup(res=(1000,1000), spp=24):
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=spp; sc.cycles.use_denoising=True
    sc.cycles.max_bounces=3; sc.render.resolution_x,sc.render.resolution_y=res; sc.view_settings.view_transform='Standard'
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.80,.80,.83,1); w.node_tree.nodes['Background'].inputs[1].default_value=.75
    for d,e in (((.5,.9,-.9),2.0),((-.8,-.2,-.5),.6)):
        l=bpy.data.lights.new('s','SUN'); l.energy=e; l.angle=.15; o=bpy.data.objects.new('s',l); sc.collection.objects.link(o); o.rotation_euler=Vector(d).to_track_quat('-Z','Y').to_euler()
    return sc
def cam(sc,loc,target,ortho=None,lens=60):
    c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); sc.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); c.clip_end=200
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    else: c.lens=lens
    sc.camera=o; return o
def shot(sc,path): sc.render.filepath=path; bpy.ops.render.render(write_still=True)
COL={'Armor_White':(.70,.68,.67),'Armor_Grey':(.31,.31,.315),'Metal_Dark':(.085,.085,.09),'Cable_Dark':(.060,.059,.060),'Core_Orange':(.46,.15,.045)}

SC=8/8.945   # 全高8m化の倍率(カメラ用)
