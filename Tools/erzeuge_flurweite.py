"""Aus 8-m-Gelände ein vereinfachtes Sichtnetz und die Waldkulisse ableiten."""
from pathlib import Path
import struct
import numpy as np

ORDNER = Path(__file__).resolve().parents[1] / "Godot/strecke"
X, Z = -5355, 1780


def topologie():
    """Am Rand jeder Kachel die volle Auflösung bis zur Nachbarkachel erhalten."""
    punkte = {}
    ind = []

    def punkt(x,z):
        return punkte.setdefault((x,z),len(punkte))

    for x in range(0,50,5):
        for z in range(0,50,5):
            if 0 < x < 45 and 0 < z < 45:
                a,b,c,d = [punkt(x+i,z+j) for i,j in [(0,0),(5,0),(0,5),(5,5)]]
                ind.extend((a,b,c,b,d,c))
                continue
            rand = [(x+i,z) for i in range(0,5,1 if z==0 else 5)]
            rand += [(x+5,z+i) for i in range(0,5,1 if x==45 else 5)]
            rand += [(x+5-i,z+5) for i in range(0,5,1 if z==45 else 5)]
            rand += [(x,z+5-i) for i in range(0,5,1 if x==0 else 5)]
            for a,b in zip(rand,rand[1:]+rand[:1]):
                ind.extend((punkt(*a),punkt(*b),punkt(x+2,z+2)))
    return np.array(list(punkte)),np.array(ind,dtype="<i4")


def netz(f, punkte, ind):
    normal = np.zeros_like(punkte, dtype=float)
    a,b,c = punkte[ind].reshape(-1,3,3).transpose(1,0,2)
    flaechen = np.cross(c-a,b-a)
    assert np.all(flaechen[:,1] > 0)
    for i in range(3):
        np.add.at(normal,ind[i::3],flaechen)
    normal /= np.maximum(0.001,np.linalg.norm(normal,axis=1,keepdims=True))
    f.write(struct.pack("<ii",len(punkte),len(ind)))
    for daten in [punkte.astype("<f4"),normal.astype("<f4"),ind]:
        f.write(daten.tobytes())


def erzeuge():
    raster = {}
    index,ind = topologie()
    for pfad in sorted((ORDNER/"fuchstal").glob("*_*.bin")):
        e = tuple(map(int,pfad.stem.split("_")))
        raster[e] = np.fromfile(pfad,"<f4")
    with (ORDNER/"flurweite.bin").open("wb") as f:
        f.write(struct.pack("<i",len(raster)))
        anzahl = 0
        for (x,z),daten in raster.items():
            f.write(struct.pack("<ii",x,z))
            h = daten[:2601].reshape(51,51)
            i,j = index.T
            netz(f,np.column_stack([x+i*8,h[j,i],z+j*8]),ind)
            # Die Fernkronen stehen an denselben Stellen wie die Detailbäume.
            baum = daten[2601:].reshape(-1,3)
            u,v = ((baum[:,:2]-[x,z])/8).clip(0,49.9999).T
            i,j = u.astype(int),v.astype(int)
            u,v = u-i,v-j
            y = np.where(u+v<=1,h[j,i]*(1-u-v)+h[j,i+1]*u+h[j+1,i]*v,
                         h[j+1,i+1]*(u+v-1)+h[j+1,i]*(1-u)+h[j,i+1]*(1-v))
            f.write(struct.pack("<i",len(baum)))
            f.write(np.column_stack([baum[:,0],y,baum[:,1]]).astype("<f4").tobytes())
            anzahl += len(baum)
        # Reine Silhouette jenseits der vermessenen Kartengrenze. Das Profil
        # setzt an der äußeren Höhenreihe an und hat weder Straßen noch Kollision.
        rand = {}
        for (x,z),daten in raster.items():
            h = daten[:2601].reshape(51,51)
            for i in range(51):
                for a,b in [(0,i),(i,0),(50,i),(i,50)]:
                    rand[x+a*8,z+b*8]=h[b,a]
        teile=[]
        for i in range(-8,18):
            for j in range(-8,26):
                x,z=X+i*400,Z+j*400
                if (x,z) in raster or (x>=-2155 and z<2180):
                    continue
                teile.append((x,z))
        f.write(struct.pack("<i",len(teile)))
        for x,z in teile:
            nah = any((x+dx,z+dz) in raster for dx,dz in [(400,0),(-400,0),(0,400),(0,-400)])
            if nah:
                xs,zs = x+index[:,0]*8,z+index[:,1]*8
                tri = ind
            else:
                xs,zs = np.tile([x,x+400],2),np.repeat([z,z+400],2)
                tri=np.array([0,1,2,1,3,2],dtype="<i4")
            ys = []
            for u,v in zip(xs,zs):
                b = min(Z+7200,max(Z,v))
                # Zwischen Stadtrand und Lech reicht das Gelände 800 m weiter nach Osten.
                a = min(X+(4800 if 2180<=b<=4580 and u>=X+4800 else 4000),max(X,u))
                if b<2180:
                    a=min(-2155,max(-4555,a))
                if (a,b) not in rand and b<2180:
                    b=2180
                ort = rand.get((a,b),38.0)
                dist = min(1,np.hypot(u-a,v-b)/1100)
                knick = 68+np.sin(0.005*u+np.cos(0.002*v))*31+np.cos(0.006*v)*14
                ys.append(ort*(1-dist)+knick*dist)
            f.write(struct.pack("<ii",x,z))
            netz(f,np.column_stack([xs,ys,zs]),tri)
        print(len(raster),"Geländekacheln,",anzahl,"Fernkronen,",len(teile),"Randfelder")


if __name__=="__main__":
    erzeuge()
