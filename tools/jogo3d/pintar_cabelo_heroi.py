# Pinta por cima das manchas cor de pele no cabelo do heroi do Tripo (textura BaseColor).
# Uso: python3 pintar_cabelo_heroi.py heroi_tripo_knight.glb <BaseColor.jpg> <saida.jpg>
# Precisa de numpy e opencv-python-headless. Triangulos da cabeca (y > 0.84) que sao >= 60% cabelo
# tem os pixels de pele trocados por cabelo (cv2.inpaint); o rosto de verdade fica igual.
import json,struct,sys,numpy as np,cv2
glb, tex_in = sys.argv[1], sys.argv[2]
f=open(glb,'rb').read()
l=struct.unpack('<I',f[12:16])[0]; j=json.loads(f[20:20+l]); off=20+l; b=f[off+8:]
def acc(i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    dt={5126:np.float32,5123:np.uint16,5121:np.uint8,5125:np.uint32}[a['componentType']]
    o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0); isz=np.dtype(dt).itemsize
    if st and st!=n*isz:
        arr=np.frombuffer(b,dtype=np.uint8,count=st*a['count'],offset=o).reshape(a['count'],st)[:,:n*isz].copy().view(dt).reshape(a['count'],n)
    else: arr=np.frombuffer(b,dtype=dt,count=a['count']*n,offset=o).reshape(a['count'],n)
    arr=arr.astype(float)
    if a.get('normalized'): arr/= (255.0 if dt==np.uint8 else 65535.0)
    return arr
pr=j['meshes'][0]['primitives'][0]; at=pr['attributes']
P=acc(at['POSITION']); UV=acc(at['TEXCOORD_0']); I=acc(pr['indices']).astype(int).reshape(-1,3)
tex=cv2.imread(tex_in); H,W=tex.shape[:2]
print('tris',len(I),'verts',len(P))
# ilhas: uniao de triangulos que compartilham vertice (indices ja sao por UV no glTF)
pai=np.arange(len(P))
def ach(x):
    while pai[x]!=x:
        pai[x]=pai[pai[x]]; x=pai[x]
    return x
for t in I:
    a,bb,c=ach(t[0]),ach(t[1]),ach(t[2]); pai[bb]=a; pai[ach(c)]=a
raiz=np.array([ach(t[0]) for t in I])
hsv=cv2.cvtColor(tex,cv2.COLOR_BGR2HSV)
ilhas={}
for k,r in enumerate(raiz): ilhas.setdefault(r,[]).append(k)
y_olhos=0.86
res=[]
for r,tris in ilhas.items():
    tr=I[tris]; ycen=P[tr].mean(axis=(0,1))[1]
    if ycen<0.84: continue
    mask=np.zeros((H,W),np.uint8)
    pts=(UV[tr]*[W,H]).astype(np.int32)
    cv2.fillPoly(mask,list(pts),255)
    px=hsv[mask>0]
    if len(px)<50: continue
    v=px[:,2]/255.0; s=px[:,1]/255.0; h=px[:,0]*2
    pele=(v>0.62)&(s>0.15)&(s<0.55)&(h>5)&(h<40)
    cabelo=(v<0.6)&(h>5)&(h<45)
    res.append((r,len(tris),round(float(ycen),3),len(px),round(float(pele.mean()),3),round(float(cabelo.mean()),3)))
res.sort(key=lambda x:-x[3])
for x in res: print(x)

# ---- correcao: triangulos da cabeca que sao quase todos cabelo -> pixels de pele viram cabelo
saida = sys.argv[3]
conserto=np.zeros((H,W),np.uint8)
n_tri=0
v=hsv[:,:,2]/255.0; s=hsv[:,:,1]/255.0; h=hsv[:,:,0]*2.0
pele_img=((v>0.55)&(s>0.12)&(s<0.6)&(h>3)&(h<42)).astype(np.uint8)
cab_img=((v<0.6)&(h>3)&(h<48)).astype(np.uint8)
for k,t in enumerate(I):
    if P[t].mean(0)[1] < 0.84: continue
    m=np.zeros((H,W),np.uint8)
    pts=np.clip((UV[t]*[W,H]).astype(np.int32),0,[W-1,H-1])
    x0,y0=pts.min(0); x1,y1=pts.max(0)+1
    if x1-x0<2 or y1-y0<2: continue
    sub=np.zeros((y1-y0,x1-x0),np.uint8)
    cv2.fillPoly(sub,[pts-[x0,y0]],1)
    area=sub.sum()
    if area<4: continue
    fc=(cab_img[y0:y1,x0:x1]*sub).sum()/area
    if fc>=0.6:
        n_tri+=1
        conserto[y0:y1,x0:x1] |= (pele_img[y0:y1,x0:x1]*sub*255).astype(np.uint8)
conserto=cv2.dilate(conserto,np.ones((3,3),np.uint8),iterations=1)
print('triangulos de cabelo',n_tri,'pixels consertados',int((conserto>0).sum()))
novo=cv2.inpaint(tex,conserto,6,cv2.INPAINT_TELEA)
cv2.imwrite(saida,novo,[cv2.IMWRITE_JPEG_QUALITY,95])
cv2.imwrite(saida+'_mascara.png',conserto)
