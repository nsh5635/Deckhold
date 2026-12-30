import sys,re
who=sys.argv[1];L=eval(sys.argv[2]);out=sys.argv[3];sys.path.insert(0,'/tmp/ladies')
from cfg import C
s=open('/tmp/sm/near.py').read().replace('rig/storm_mage_rig',f'/tmp/{who}/rig/{C[who]["id"]}_rig').replace('/tmp/sm/w/n',f'/tmp/{who}/n/{out}').replace('samples=12','samples=6')
i=s.index('for i,(n,f,a) in enumerate(');j=s.index(':\n',i);exec(s[:i]+'for i,(n,f,a) in enumerate(L)'+s[j:])
