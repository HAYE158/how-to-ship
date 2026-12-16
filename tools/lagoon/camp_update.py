"""After refine.py, open the v6 copy in Blender. Preserve its mesh buffers and harvest records."""
import bpy, math, json
from pathlib import Path
from mathutils import Matrix
source = Path(bpy.data.filepath)
assert source.name == 'lagoon_island_v6.blend'
stage = Path(__file__).resolve().parents[2] / '.checks/lagoon'
layout = json.loads((stage/'layout.json').read_text(encoding='utf8'))
objects = bpy.data.objects
for key in ('P_Hut','Porch'):
    for name, _ in layout.pop(key,{}).get('instances',[]):
        if objects.get(name):
            bpy.data.objects.remove(objects[name],do_unlink=True)
for name in ('P_Hut_i','Porch'):
    if objects.get(name):
        bpy.data.objects.remove(objects[name],do_unlink=True)
basis = Matrix.Rotation(-math.pi/2,4,'X')
for key in ('SeatDetails','P_Bench'):
    for name, tr in layout[key]['instances']:
        o = objects[name]
        o.rotation_euler.z = math.atan2(o.location.y-7,o.location.x-40.5)+math.pi/2
        bpy.context.view_layer.update()
        mat=basis @ o.matrix_world @ basis.transposed()
        tr[:]=[n for i in range(4) for n in mat.col[i][:3]]
anchor=bpy.data.objects.new('MK_CabinLanding',None)
bpy.context.scene.collection.objects.link(anchor)
anchor.location=(30.30,15.50,1.31)
(stage/'layout.json').write_text(json.dumps(layout,ensure_ascii=False),encoding='utf8')
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(source.with_name('lagoon_island_v7.blend')),compress=True,copy=True)
