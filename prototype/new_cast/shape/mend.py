"""the light bake missed some places: level normals and the neighbour's shine there"""
import sys,cv2,numpy as np
from scipy import ndimage as N
for n in sys.argv[1:]:
    f=f'/tmp/low/{n}_'; a=cv2.imread(f+'normal.png'); m=(a.max(2)<40)|(a[...,0]<70); m=N.binary_dilation(m,iterations=1); k=m.mean(); a[m]=(255,128,128); cv2.imwrite(f+'normal.png',a); o=cv2.imread(f+'orm.png'); i=N.distance_transform_edt(m,return_indices=True)[1]; o=o[i[0],i[1]]
    if n=='bones': o[...,0]=0; o[...,1]=np.maximum(o[...,1],130)
    cv2.imwrite(f+'orm.png',o); print(n,round(k,3))
