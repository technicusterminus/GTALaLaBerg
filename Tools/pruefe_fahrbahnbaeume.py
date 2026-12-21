# Im Ordner Godot ausführen, nachdem die Sektoren erzeugt wurden.
from pathlib import Path
import math,struct,json
d=Path("daten")
sectors=json.loads((d/"sektoren.json").read_text(encoding="utf-8"))["sektoren"]
grid={}
for s in sectors:
 for x,y,z,*_ in s.get("baeume",[]):
  grid.setdefault((math.floor(x/8),math.floor(z/8)),[]).append((x,y,z))
blocked=set()
for s in sectors:
 with (d/"sektoren"/(s["id"]+".msh")).open("rb") as f:
  for a in s["abschnitte"]:
   n,m=a["v"],a["i"]
   if a["a"]=="Road":
    v=list(struct.iter_unpack("<fff",f.read(n*12)))
    for i,j,k in struct.iter_unpack("<III",f.read(m*4)):
     (x,y,z),(u,h,w),(r,t,q)=v[i],v[j],v[k]
     det=(u-x)*(q-z)-(w-z)*(r-x)
     if abs(det)<.00001:continue
     for gx in range(math.floor(min(x,u,r)/8),math.floor(max(x,u,r)/8)+1):
      for gz in range(math.floor(min(z,w,q)/8),math.floor(max(z,w,q)/8)+1):
       for X,Y,Z in grid.get((gx,gz),()):
        a1=((X-x)*(q-z)-(Z-z)*(r-x))/det
        b1=((Z-z)*(u-x)-(X-x)*(w-z))/det
        if min(a1,b1,1-a1-b1)>=0 and abs(Y-(y+a1*(h-y)+b1*(t-y)))<1.6:
         blocked.add((math.floor(X*10),math.floor(Z*10)))
   else: f.seek(n*12+m*4,1)
   if a.get("uv"): f.seek(n*8,1)
print("TREE",sum(map(len,grid.values())),len(blocked))
Path("scripts/fahrbahnbaeume.gd").write_text("extends RefCounted\n# Stammpositionen im Straßenbelag, aus den Road-Dreiecken.\nconst ORTE := {\n"+"".join("    Vector2i(%d,%d):true,\n"%p for p in sorted(blocked))+"}\n",encoding="utf8")
