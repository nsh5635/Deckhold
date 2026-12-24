import os; W = os.environ["KNIGHT_DIR"]
import bpy,numpy as np
bpy.ops.wm.open_mainfile(filepath=W + '/low.blend'); lo=bpy.data.objects['low']; me=lo.data
print(lo.matrix_world, me.uv_layers.keys()); n=len(me.vertices); v=np.empty(n*3); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); print(v.min(0),v.max(0))
np.save(W + '/v.npy',v); f=np.empty(len(me.polygons)*3,int); me.polygons.foreach_get('vertices',f); np.save(W + '/f.npy',f.reshape(-1,3))
uv=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv',uv); np.save(W + '/uv.npy',uv.reshape(-1,2))
import cv2 # and the colour of every face
t = cv2.imread(W + '/texture_diffuse.png')[:, :, 2::-1]; c = uv.reshape(-1, 3, 2).mean(1); np.save(W + '/fc.npy', t[np.clip(((1 - c[:, 1]) * 2048).astype(int), 0, 2047), np.clip((c[:, 0] * 2048).astype(int), 0, 2047)] / 255)
