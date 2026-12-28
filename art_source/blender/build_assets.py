"""Builds every Jade Table model procedurally and exports GLB. Run inside Blender:
   exec(open(r"<project>/art_source/blender/build_assets.py").read())
Sets ROOT to the project folder first if __file__ is unavailable."""
import bpy, bmesh, math, os
from mathutils import Vector
ROOT = globals().get("ROOT", r"C:\Repository\GadotGame\mahjong")
OUT = os.path.join(ROOT, "assets", "models"); os.makedirs(OUT, exist_ok=True)
scene = bpy.data.scenes.get("JadeTable") or bpy.data.scenes.new("JadeTable")
for o in list(scene.collection.all_objects): bpy.data.objects.remove(o, do_unlink=True)
bpy.context.window.scene = scene

def mat(name, color, rough, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    return m
IVORY = mat("Ivory", (.86,.80,.68), .22); JADE = mat("Jade", (.015,.20,.11), .18)
GOLD = mat("Gold", (.83,.58,.24), .28, 1); WALNUT = mat("Walnut", (.16,.075,.035), .35)
FELT = mat("Felt", (.012,.13,.075), .95); PIPR = mat("PipRed", (.55,.02,.02), .35); PIPK = mat("PipBlack", (.01,.012,.02), .35)
CELADON = mat("Celadon", (.33,.52,.42), .12); TEA = mat("Tea", (.32,.13,.02), .05)

def add(name, bm, mats, normals=None, smooth=True):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    for p in me.polygons: p.use_smooth = smooth
    if normals: me.normals_split_custom_set_from_vertices([normals(v.co) for v in me.vertices])
    ob = bpy.data.objects.new(name, me); scene.collection.objects.link(ob); return ob

def rounded_box(size, r, seg):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x*size[0], v.co.y*size[1], v.co.z*size[2]))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
    inner = Vector([s/2-r for s in size])
    def n(p):
        q = Vector([max(-inner[i], min(inner[i], p[i])) for i in range(3)]); d = p-q
        return d.normalized() if d.length > 1e-6 else Vector((0,0,1))
    return bm, n

# --- Mahjong tile: 30 x 40 x 22 mm, one surface. Vertex colour R = jade, G = printed face.
W,H,D = .30,.40,.22; CUT = -.035
bm, nrm = rounded_box((W,H,D), .026, 3)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:]+bm.edges[:]+bm.faces[:], plane_co=(0,0,CUT), plane_no=(0,0,1))
uv = bm.loops.layers.uv.new("UVMap"); col = bm.loops.layers.float_color.new("Color")
for f in bm.faces:
    c = f.calc_center_median(); f.normal_update()
    jade = 1.0 if c.z < CUT else 0.0; front = 1.0 if f.normal.z > .25 else 0.0
    for l in f.loops:
        l[uv].uv = (l.vert.co.x/W+.5, l.vert.co.y/H+.5); l[col] = (jade, front, 0, 1)
tile = add("Tile", bm, [IVORY], nrm)
tile.data.color_attributes.active_color_index = 0; tile.data.color_attributes.render_color_index = 0

# --- Die: rounded cube with carved pips; 1 and 4 are red as on Chinese dice.
DS = .17
bm, nrm = rounded_box((DS,DS,DS), .026, 4); die = add("Die", bm, [IVORY, PIPR, PIPK], nrm)
e=.043; L={1:[(0,0)],2:[(-e,-e),(e,e)],3:[(-e,-e),(0,0),(e,e)],4:[(-e,-e),(e,e),(-e,e),(e,-e)],5:[(-e,-e),(e,e),(-e,e),(e,-e),(0,0)],6:[(-e,-e),(-e,0),(-e,e),(e,-e),(e,0),(e,e)]}
AX={1:((0,0,1),(1,0,0),(0,1,0)),6:((0,0,-1),(1,0,0),(0,1,0)),2:((0,-1,0),(1,0,0),(0,0,1)),5:((0,1,0),(1,0,0),(0,0,1)),3:((1,0,0),(0,1,0),(0,0,1)),4:((-1,0,0),(0,1,0),(0,0,1))}
bm = bmesh.new()
for n,(a,u,w) in AX.items():
    a,u,w = Vector(a),Vector(u),Vector(w); r = .026 if n==1 else .0165
    for x,y in L[n]:
        res = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=r)
        for v in res["verts"]: v.co += a*(DS/2+r*.45)+u*x+w*y
        for f in {f for v in res["verts"] for f in v.link_faces}: f.material_index = 1 if n in (1,4) else 2
pips = add("Pips", bm, [IVORY, PIPR, PIPK])
md = die.modifiers.new("Pips","BOOLEAN"); md.object = pips; md.operation='DIFFERENCE'; md.solver='EXACT'; md.material_mode='TRANSFER'
bpy.context.view_layer.update()
me2 = bpy.data.meshes.new_from_object(die.evaluated_get(bpy.context.evaluated_depsgraph_get()))
die.modifiers.clear(); die.data = me2; bpy.data.objects.remove(pips, do_unlink=True)

# --- Table: felt plus a mitred walnut frame with gold inlay.
FX,FY = 6.3,4.25   # half extents of the felt
prof = [(0,-.02,0),(0,.05,0),(.05,.11,0),(.13,.135,1),(.17,.135,0),(.62,.135,0),(.72,.105,0),(.77,.03,0),(.77,-.35,0)]
bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap")
rings=[]
for o,z,_ in prof:
    cr=.55+o; ring=[]
    for k,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(9):
            a=(k*90+i*90/8)*math.pi/180
            ring.append(bm.verts.new((sx*(FX-.55)+math.cos(a)*cr, sy*(FY-.55)+math.sin(a)*cr, z)))
    rings.append(ring)
run=0; dist=[0]
for i in range(len(prof)-1): dist.append(dist[-1]+math.hypot(prof[i+1][0]-prof[i][0],prof[i+1][1]-prof[i][1]))
N=len(rings[0])
for j in range(N):
    k=(j+1)%N; seg=(rings[0][j].co-rings[0][k].co).length
    for i in range(len(prof)-1):
        f=bm.faces.new((rings[i][j],rings[i+1][j],rings[i+1][k],rings[i][k])); f.material_index=prof[i][2]
        for l,t in zip(f.loops,((run,dist[i]),(run,dist[i+1]),(run+seg,dist[i+1]),(run+seg,dist[i]))): l[uv].uv=(t[0]*.35,t[1]*.7)
    run+=seg
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
frame = add("TableFrame", bm, [WALNUT, GOLD]); 
for p in frame.data.polygons: p.use_smooth = False
bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); vs=[]
for k,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
    for i in range(9):
        a=(k*90+i*90/8)*math.pi/180; vs.append(bm.verts.new((sx*(FX-.55)+math.cos(a)*.56, sy*(FY-.55)+math.sin(a)*.56, 0)))
f=bm.faces.new(vs)
for l in f.loops: l[uv].uv=(l.vert.co.x*.4,l.vert.co.y*.4)
felt = add("TableFelt", bm, [FELT], smooth=False)

# --- Lathe-turned pieces
def lathe(name, pts, mats, seg=48, idx=None):
    bm=bmesh.new(); rs=[]
    for r,z in pts: rs.append([bm.verts.new((math.cos(2*math.pi*k/seg)*r, math.sin(2*math.pi*k/seg)*r, z)) for k in range(seg)])
    for i in range(len(pts)-1):
        for k in range(seg):
            f=bm.faces.new((rs[i][k],rs[i][(k+1)%seg],rs[i+1][(k+1)%seg],rs[i+1][k])); f.material_index=(idx or {}).get(i,0)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    ob=add(name,bm,mats); m=ob.modifiers.new("es","EDGE_SPLIT"); m.split_angle=math.radians(42); return ob
lathe("CenterDisc",[(0,.035),(.44,.035),(.45,.045),(.49,.045),(.50,.035),(.56,.035),(.60,.02),(.61,0),(.61,-.02)],[JADE,GOLD,WALNUT],72,{1:1,2:1,3:1,4:2,5:2,6:2,7:2})
lathe("Gaiwan",[(0,0),(.34,0),(.38,.03),(.36,.035),(.16,.03),(.13,.06),(.17,.09),(.28,.22),(.33,.38),(.345,.385),(.33,.37),(.29,.30),(0,.30)],[CELADON,TEA],48,{11:1})
lathe("Vase",[(0,0),(.16,0),(.17,.02),(.15,.05),(.24,.18),(.30,.36),(.27,.54),(.14,.70),(.095,.80),(.10,.90),(.15,.96),(.14,.965),(.09,.90),(.085,.80),(0,.78)],[CELADON,GOLD],48,{9:1,10:1})

def export(names, file):
    bpy.ops.object.select_all(action='DESELECT')
    for n in names: scene.objects[n].select_set(True)
    bpy.context.view_layer.objects.active = scene.objects[names[0]]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,file), export_format='GLB', use_selection=True, use_active_scene=True, export_apply=True, export_yup=True,
        export_animations=False, export_cameras=False, export_lights=False, export_vertex_color='ACTIVE')
export(["Tile"],"tile.glb"); export(["Die"],"die.glb"); export(["TableFrame","TableFelt","CenterDisc"],"table.glb"); export(["Gaiwan","Vase"],"accessories.glb")
result={o.name:{"tris":sum(len(p.vertices)-2 for p in o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.polygons),"mats":[m.name for m in o.data.materials],"dim":[round(x,3) for x in o.dimensions]} for o in scene.objects}
