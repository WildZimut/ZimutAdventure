"""Generate modular GLBs from a directory of original V5 files. Python 3 + NumPy."""
import json, struct, sys
from pathlib import Path
import numpy as np

def generate(gender):
    name = 'zimut_'+gender+'.glb'
    raw = (Path(sys.argv[1])/name).read_bytes()
    size = struct.unpack_from('<I',raw,12)[0]
    doc = json.loads(raw[20:20+size])
    binary = bytearray(raw[28+size:])
    female = gender == 'female'
    sy = 1.65/1.75 if female else 1.
    sx = .92 if female else 1.
    pos, colors, weights, joints, faces = [], [], [], [], []
    def add(data, kind, fmt=5126):
        while len(binary)%4: binary.append(0)
        a = np.array(data,dtype={5126:'<f4',5123:'<u2'}[fmt])
        view = dict(buffer=0,byteOffset=len(binary),byteLength=a.nbytes)
        binary.extend(a.tobytes())
        doc['bufferViews'].append(view)
        acc = dict(bufferView=len(doc['bufferViews'])-1,componentType=fmt,type=kind,count=len(a))
        if kind=='VEC3':
            acc.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
        doc['accessors'].append(acc)
        return len(doc['accessors'])-1

    def finish(part):
        node=next(n for n in doc['nodes'] if n['name']==part)
        prim=doc['meshes'][node['mesh']]['primitives'][0]
        p=np.array(pos)
        a,b,c=np.array(faces).T
        normals=np.zeros_like(p)
        cross=np.cross(p[b]-p[a],p[c]-p[a])
        for ix in [a,b,c]: np.add.at(normals,ix,cross)
        normals/=np.maximum(1e-10,np.linalg.norm(normals,axis=1)[:,None])
        prim['attributes']=dict(POSITION=add(p,'VEC3'),NORMAL=add(normals,'VEC3'),
            COLOR_0=add(colors,'VEC4'),JOINTS_0=add(joints,'VEC4',5123),WEIGHTS_0=add(weights,'VEC4'))
        prim['indices']=add(np.array(faces).flatten(),'SCALAR',5123)
        for data in [pos,colors,weights,joints,faces]: data.clear()

    # Each cross section has its own radius, depth, offset and tint.
    def loft(rows, rig, side=0, offset=0, folds=0, count=24):
        for j,(h,w,d,z,*style) in enumerate(rows):
            col=style[0] if style else (1,1,1)
            first=len(pos)
            bone1,bone2,mix=rig(h)
            for k in range(count):
                t=k*np.pi*2/count
                factor=1+folds*(np.sin(9*t+2*h)+.45*np.cos(5*t-4*h))
                x=w*np.cos(t)*factor
                depth=d*np.sin(t)*factor+z
                if side:
                    pt=(side*h*sx, (1.3514+x)*sy, side*d*np.sin(t)*factor+z)
                else:
                    pt=((x+offset)*sx,h*sy,depth * sy if h >= 1.514 else depth)
                pos.append(pt)
                colors.append([*col,1])
                weights.append([1-mix,mix,0,0])
                joints.append([bone1,bone2,0,0])
                if j:
                    i=first+k
                    n=first+(k+1)%count
                    pair=[(i-count,i,n),(i-count,n,n-count)]
                    faces.extend([tuple(reversed(f)) for f in pair] if side else pair)
    def fixed(i): return lambda h:(i,i,0)
    def spine(h):
        v=float(np.clip((h-.93)/.135,0,3))
        return int(v),min(3,int(v)+1),v-int(v)
    seam=(1.514,.055,.057,.012)
    loft([(1.355,.084,.078,0),(1.398,.064,.06,0),(1.435,.052,.054,0),
          (1.472,.049,.051,.003),seam],lambda h:(4,5,float(np.clip((h-1.45)/.064,0,1))))
    finish('Body_Neck')
    loft([seam,(1.526,.065,.077,.016),(1.544,.078,.092,.012),(1.564,.09,.099,.009),
          (1.584,.098,.103,.007),(1.606,.104,.106,.005),(1.633,.105,.109,.003),
          (1.655,.104,.107,.002),(1.686,.099,.098,0),(1.72,.083,.08,0),
          (1.739,.052,.048,0),(1.748,.001,.001,0)],fixed(5))
    for sign in (-1,1):
        loft([(1.575,.004,.005,.006),(1.593,.014,.017,.007),(1.62,.018,.021,.009),
              (1.637,.014,.017,.01),(1.644,.002,.003,.01)],fixed(5),offset=sign*.104,count=12)
    finish('Body_Head')
    edge=(1.32,1.08,.7)
    dark=(.36,.27,.25)
    body=[(.845,.253,.164,0,dark),(.86,.253,.164,0,edge),(.875,.251,.163,0),
          (.97,.232,.157,0),(1.02,.18,.129,0),(1.035,.183,.131,0,dark),
          (1.093,.18,.128,0,dark),(1.10,.176,.126,0,edge),(1.115,.186,.133,0),
          (1.15,.173,.123,0),(1.22,.177,.132,.003),(1.29,.194,.141,.006),
          (1.345,.204,.128,0),(1.383,.19,.107,0),(1.407,.156,.095,0),
          (1.43,.101,.084,0,dark),(1.447,.086,.078,0,edge),(1.453,.079,.073,0,dark),
          (1.453,.042,.041,0,dark)]
    loft(body[4:] if female else body,spine,folds=.018,count=32)
    if female:
        finish('Female_Dress_Bodice')
        loft([(.465,.335,.203,0,dark),(.48,.336,.205,0,edge),(.492,.332,.202,0),
              (.63,.295,.185,0),(.8,.243,.16,0),(.93,.214,.149,0),
              (1.02,.182,.13,0),(1.035,.172,.12,0,dark)],spine,folds=.045,count=40)
        finish('Female_Dress_Skirt')
    for sign,arm in [(-1,7),(1,11)]:
        def sleeve(h):
            if h<.2:return 3,arm,float(np.clip((h-.085)/.115,0,1))
            return arm,arm+1,float(np.clip((h-.29)/.16,0,1))
        loft([(.095,.038,.043,0),(.133,.076,.082,0),(.172,.084,.094,0),
              (.2,.089,.092,0),(.225,.081,.083,0),(.264,.076,.075,0),
              (.32,.067,.067,0),(.353,.072,.07,0),(.37,.067,.067,0),
              (.393,.073,.072,0),(.42,.069,.069,0),(.485,.064,.062,0),
              (.506,.068,.064,0),(.516,.059,.058,0,edge),(.522,.057,.055,0,dark),
              (.559,.054,.053,0,dark),(.566,.053,.052,0,edge),(.566,.029,.03,0,dark)],
              sleeve,side=sign,folds=.024,count=16)
    finish('Female_Dress_Sleeves' if female else 'Tunic')
    # Remove the obsolete accessors and vertex data.
    old=doc['accessors']
    views=doc['bufferViews']
    doc['accessors'],doc['bufferViews']=[],[]
    packed=bytearray()
    remap={}
    def copy(i):
        if i not in remap:
            acc=old[i].copy()
            view=views[acc['bufferView']].copy()
            start=view.get('byteOffset',0)
            while len(packed)%4: packed.append(0)
            view['byteOffset']=len(packed)
            packed.extend(binary[start:start+view['byteLength']])
            acc['bufferView']=len(doc['bufferViews'])
            doc['bufferViews'].append(view)
            remap[i]=len(doc['accessors'])
            doc['accessors'].append(acc)
        return remap[i]
    for m in doc['meshes']:
        for p in m['primitives']:
            p['attributes']={k:copy(v) for k,v in p['attributes'].items()}
            if 'indices' in p:p['indices']=copy(p['indices'])
    for skin in doc['skins']:skin['inverseBindMatrices']=copy(skin['inverseBindMatrices'])
    while len(packed)%4:packed.append(0)
    doc['buffers'][0]['byteLength']=len(packed)
    doc['asset']['generator']='ZimutAdventure V6'
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    output=struct.pack('<4sIII4s',b'glTF',2,28+len(js)+len(packed),len(js),b'JSON')+js+struct.pack('<I4s',len(packed),b'BIN\0')+packed
    (Path(sys.argv[2])/name).write_bytes(output)

for gender in ['male','female']: generate(gender)
