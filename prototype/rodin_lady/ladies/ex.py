import json,struct,numpy as np
b=open('/tmp/butterfly/butterfly_pbr.glb','rb').read();n,=struct.unpack('<I',b[12:16]);j=json.loads(b[20:20+n]);B=b[28+n:]
def acc(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);k={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']];t={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];return np.frombuffer(B,t,a['count']*k,o).reshape(-1,k)
p=j['meshes'][0]['primitives'][0];print(j['nodes'],p,j['materials'],j['textures'],j['images'])
P=acc(p['attributes']['POSITION']);U=acc(p['attributes']['TEXCOORD_0']);N=acc(p['attributes']['NORMAL']);F=acc(p['indices']).reshape(-1,3)
P=np.stack([P[:,0],-P[:,2],P[:,1]],1);N=np.stack([N[:,0],-N[:,2],N[:,1]],1)
np.savez('w/m.npz',P=P,U=U,N=N,F=F);print(P.min(0),P.max(0),U.min(0),U.max(0))
for i,im in enumerate(j['images']):
    v=j['bufferViews'][im['bufferView']];o=v.get('byteOffset',0);open(f'w/t{i}.png','wb').write(B[o:o+v['byteLength']])
from PIL import Image
for i in range(3):x=Image.open(f'w/t{i}.png');print(x.size,x.mode);x.convert('RGB').resize((1000,1000)).save(f'w/t{i}s.jpg')
