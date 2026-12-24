"""Procura malhas do avesso num .glb: quanto do que se vê de cada lado é face virada para dentro (o Roblox não desenha).
    python -I conferir_faces.py ARQUIVO.glb [começo do nome]
Peça aberta mostra o avesso nas costas, e isso é normal; na frente e do lado de fora tem de dar perto de 0%."""
import json,struct,sys,numpy as np
b=open(sys.argv[1],'rb').read();n=struct.unpack('<I',b[12:16])[0];g=json.loads(b[20:20+n]);bin_=b[28+n:]
T={5126:'f4',5125:'u4',5123:'u2'};C={'SCALAR':1,'VEC3':3,'VEC2':2}
def acc(i):
    a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];k=C[a['type']];o=v.get('byteOffset',0)+a.get('byteOffset',0)
    return np.frombuffer(bin_,T[a['componentType']],a['count']*k,o).reshape(-1,k)
def raios(P,I):
    A,B,D=P[I[:,0]],P[I[:,1]],P[I[:,2]];r={}
    for nome,ax,s in (('frente -Z',2,1),('tras +Z',2,-1),('dir +X',0,-1),('esq -X',0,1),('cima',1,-1)):
        a,b=[i for i in range(3) if i!=ax]
        lo,hi=P.min(0),P.max(0);k=45
        gx,gy=np.meshgrid(np.linspace(lo[a],hi[a],k+2)[1:-1]+1e-5,np.linspace(lo[b],hi[b],k+2)[1:-1]+1e-5);best=np.full(gx.shape,np.inf);face=np.zeros(gx.shape)
        nrm=np.cross(B-A,D-A)[:,ax]
        den=(B[:,a]-A[:,a])*(D[:,b]-A[:,b])-(B[:,b]-A[:,b])*(D[:,a]-A[:,a])
        for t in np.where(abs(den)>1e-10)[0]:
            u=((gx-A[t,a])*(D[t,b]-A[t,b])-(gy-A[t,b])*(D[t,a]-A[t,a]))/den[t];v=((B[t,a]-A[t,a])*(gy-A[t,b])-(B[t,b]-A[t,b])*(gx-A[t,a]))/den[t]
            m=(u>=0)&(v>=0)&(u+v<=1)
            if not m.any(): continue
            z=(A[t,ax]+u*(B[t,ax]-A[t,ax])+v*(D[t,ax]-A[t,ax]))*s
            m&=z<best;best[m]=z[m];face[m]=1 if nrm[t]*s<0 else -1
        h=np.isfinite(best);r[nome]=f"{100*(face[h]<0).mean():.0f}%"
    return r
import re
for m in g['meshes']:
    if re.search('_E$|_Luz', m['name']) or not m['name'].startswith(tuple(sys.argv[2:] or [''])): continue
    p=m['primitives'][0]; print(f"{m['name']:16s}",raios(acc(p['attributes']['POSITION']).astype(float),acc(p['indices']).reshape(-1,3).astype(int)))
