"""Render the exported VOX scenes, including their stored transforms and palettes."""
from pathlib import Path
import math
import struct
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from signature_suits import OUT, PALETTES, REFERENCE
import armor


def read(path):
    b=path.read_bytes()
    assert b[:8]==b'VOX '+struct.pack('<i',150) and len(b)==20+struct.unpack_from('<I',b,16)[0]
    p=20;models=[];transforms=[];names=[]
    while p<len(b):
        tag=b[p:p+4];n,k=struct.unpack_from('<II',b,p+4)
        v=b[p+12:p+12+n];p+=12+n
        if tag==b'SIZE': size=np.array(struct.unpack('<iii',v))
        if tag==b'XYZI':
            cells=np.frombuffer(v[4:],np.uint8).reshape(-1,4)
            assert len(cells)==struct.unpack_from('<I',v)[0] and (cells[:,:3]<size).all()
            models.append((size,cells))
        if tag==b'nTRN' and b'_name' in v:
            i=v.index(b'_name')+5;l=struct.unpack_from('<i',v,i)[0]
            names.append(v[i+4:i+4+l].decode());transforms.append(np.array(list(map(int,v[v.index(b'_t')+6:].split()))))
        if tag==b'RGBA': palette=np.frombuffer(v,np.uint8).reshape(-1,4)[:,:3]
    assert len(models)==len(set(names))==len(transforms)==12
    placed={}
    for name,(size,cells),t in zip(names,models,transforms):
        xyz=cells[:,:3]+t-size//2
        placed[name]=dict(zip(map(tuple,xyz),cells[:,3]))
    for name,voxels in placed.items():
        other=name.replace('Right','Left') if name.startswith('Right') else name.replace('Left','Right')
        mirror={(-1-x,y,z):c for (x,y,z),c in voxels.items()}
        assert mirror==placed[other], (path.name,name,'asymmetric geometry or color')
    xyz=np.concatenate([cells[:,:3]+t-size//2 for (size,cells),t in zip(models,transforms)])
    idx=np.concatenate([cells[:,3] for _,cells in models])
    low=xyz.min(axis=0)-3
    volume=np.zeros(tuple(xyz.max(axis=0)-low+4),np.uint8)
    volume[tuple((xyz-low).T)]=idx
    return volume,low,palette

def render(model,reverse=False):
    volume,low,palette=model
    # A neutral blocky R15 mannequin in the preview only. Openings reveal
    # the same limbs that are visible under the accessory in Studio.
    mannequin=np.zeros((44,24,50),np.uint8)
    origin=np.array([-22,-12,-2])
    palette=palette.copy()
    palette[7:10]=[(194,150,119),(102,109,117),(67,72,83)]
    for part,centre in armor.PART_CENTRE.items():
        x,y,z=centre;w,h,d=armor.PART_SIZE[part]
        mid=np.array([x,-z,y+2.875])*8
        half=np.array([w,d,h])*4
        start=np.ceil(mid-half-.5).astype(int)-origin
        end=np.ceil(mid+half-.5).astype(int)-origin
        mannequin[tuple(slice(a,b) for a,b in zip(start,end))]=9 if 'Torso' in part else 10 if 'Leg' in part else 8
    xyz=np.argwhere(volume)
    mannequin[tuple((xyz+low-origin).T)]=volume[tuple(xyz.T)]
    volume,low=mannequin,origin
    # Surface ray casting with directional shadows cast through the same voxel volume.
    w,h=300,340;scale=6.12
    pitch=.13;yaw=.24+(math.pi if reverse else 0)
    ca,sa=math.cos(yaw),math.sin(yaw);cp,sp=math.cos(pitch),math.sin(pitch)
    side=np.array([ca,-sa,0]);up=np.array([-sa*sp,-ca*sp,cp]);eye=np.array([sa*cp,ca*cp,sp])
    u,v=np.meshgrid((np.arange(w)+.5-w/2)/scale,(h-15-np.arange(h)-.5)/scale)
    origin=u[:,:,None]*side+v[:,:,None]*up-low
    img=np.zeros((h,w,3),np.uint8);img[:]=[30,33,43]
    color=np.zeros((h,w),np.uint8);hit=np.zeros((h,w,3),np.int16);normal=np.zeros_like(hit)
    # Iterate grid boundaries exactly (3D DDA).
    entry=np.min(np.maximum((0-origin)/eye,(np.array(volume.shape)-origin)/eye),axis=2)
    leave=np.max(np.minimum((0-origin)/eye,(np.array(volume.shape)-origin)/eye),axis=2)
    ray=origin+eye*(entry[:,:,None]+.001);pos=np.floor(ray).astype(int);step=-np.sign(eye).astype(int)
    delta=1/np.abs(eye);ahead=(np.where(step>0,pos+1,pos)-ray)/(-eye)
    live=entry>leave
    for _ in range(150):
        axis=np.argmin(ahead,axis=2)
        for j in range(3):
            pix=(axis==j);pos[:,:,j]+=step[j]*pix;ahead[:,:,j]+=delta[j]*pix
        inside=live & np.all((pos>=0)&(pos<volume.shape),axis=2)
        py,px=np.where(inside)
        if not len(px):continue
        values=volume[tuple(pos[py,px].T)];sel=values>0
        py,px=py[sel],px[sel]
        hit[py,px]=pos[py,px];color[py,px]=values[sel]
        normal[py,px,axis[py,px]]=-step[axis[py,px]]
        live[py,px]=False
        if np.all((pos[:,:,1]<0) if step[1]<0 else (pos[:,:,1]>=volume.shape[1])):break
    mask=color!=0;cells=hit[mask];norm=normal[mask]
    light=(side*(-.47)+eye*.64+up*.72);light/=np.linalg.norm(light)
    shadow=np.zeros(len(cells),bool)
    for dist in (1.8,3,5,7,10,14,19,25,32,40):
        q=np.floor(cells+.5+norm*.65+light*dist).astype(int)
        valid=np.all((q>=0)&(q<volume.shape),axis=1)
        shadow[valid]|=volume[tuple(q[valid].T)]!=0
    brightness=.79+.32*np.maximum(0,norm@light)-.19*shadow
    img[mask]=np.clip(palette[color[mask]-1]*brightness[:,None],0,255)
    return Image.fromarray(img)

def save_preview(image,name):
    target=OUT/name
    temporary=target.with_suffix('.tmp.png')
    image.save(temporary)
    temporary.replace(target)

if __name__=='__main__':
    import sys
    reverse='--rear' in sys.argv
    columns=6
    tile=(300,364);sheet=Image.new('RGB',(tile[0]*columns,tile[1]*4),(30,33,43))
    d=ImageDraw.Draw(sheet);font=ImageFont.truetype('C:/Windows/Fonts/segoeuib.ttf',21)
    for i,name in enumerate(PALETTES):
        model=read(OUT/(name+'.vox'));col,row=i%columns,i//columns
        sheet.paste(render(model,reverse),(col*tile[0],row*tile[1]))
        d.text(((col+.5)*tile[0],(row+1)*tile[1]-19),name,font=font,fill='#ede8df',anchor='mm')
    save_preview(sheet,'Collection-Rear.png' if reverse else 'Collection.png')
    if not reverse:
        detail=Image.new('RGB',(1200,364))
        for col,name in enumerate(REFERENCE):
            index=list(PALETTES).index(name)
            x,y=(index%columns)*300,(index//columns)*364
            detail.paste(sheet.crop((x,y,x+300,y+364)),(col*300,0))
        save_preview(detail,'Reference-sets.png')
        featured=('Crimson','Magma','Hallowed','Void','Frost','Emerald','Jade','Mage')
        study=Image.new('RGB',(1200,728))
        for i,name in enumerate(featured):
            index=list(PALETTES).index(name)
            x,y=index%columns*300,index//columns*364
            study.paste(sheet.crop((x,y,x+300,y+364)),(i%4*300,i//4*364))
        save_preview(study,'Detail-study.png')

