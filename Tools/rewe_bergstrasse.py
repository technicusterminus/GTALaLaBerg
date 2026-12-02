"""Straßenachse und sichtbare Hausfronten zwischen REWE und Bayertor.

Quellen sind die mitgelieferten Straßenzüge, das bayerische LoD2 und die
Spielkollision. Nach der Sektorkonvertierung mit python Tools/rewe_bergstrasse.py
ausführen. Die mitgelieferte Maske und die Fassadenliste landen in Godot/strecke.

Bildreferenzen für die Ausstattung der Altstadt:
https://www.youtube.com/watch?v=z5Gwr8T9iXA
https://www.youtube.com/watch?v=pLNUWiLAG6k (Bayertor 0:43, Hauptplatz 7:07)
https://www.youtube.com/watch?v=Q9B2PHg-t5A
https://www.landsberg.de/tourismus/erlebnisse/sehenswuerdigkeiten/bayertor-stadtmauer/
"""
from collections import defaultdict
from functools import lru_cache
from heapq import heappop, heappush
from pathlib import Path
import argparse
import json
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ETAPPEN = [
    ("Breslauer Straße", (-1456, 1), (-1015, 789)),
    ("Katharinenstraße", (-1015, 789), (-203, 260)),
    ("Karolinenbrücke", (-203, 260), (-96, 215)),
    ("Hubert-von-Herkomer-Straße", (-96, 215), (-25, 37)),
    ("Hauptplatz", (-25, 37), (28,-20)),
    ("Alte Bergstraße", (59,-15), (397,108)),
]


def achse(teile, start, ziel):
    graph = defaultdict(list)
    for linie in teile:
        punkte = list(zip(linie[::2], linie[1::2]))
        for a,b in zip(punkte,punkte[1:]):
            graph[a].append(b)
            graph[b].append(a)
    def naechster(p):
        return min(graph,key=lambda v: math.dist(v,(p[0]*100,p[1]*100)))
    a,b = naechster(start),naechster(ziel)
    kosten, vorher, suche = {a:0}, {}, [(0,a)]
    while suche:
        weg,p = heappop(suche)
        if p == b:
            break
        if weg > kosten[p]:
            continue
        for q in graph[p]:
            neu = weg+math.dist(p,q)
            if neu < kosten.get(q,math.inf):
                kosten[q],vorher[q] = neu,p
                heappush(suche,(neu,q))
    punkte = [b]
    while punkte[-1] != a:
        punkte.append(vorher[punkte[-1]])
    return np.array(punkte[::-1])/100


def erstellen(root, ausgabe):
    quelle = root/"Content/SourceData"
    ort = json.loads((quelle/"Orte/orte.json").read_bytes())
    strassen = {r["n"]:r["teile"] for r in ort["strassen"]}
    zuege = [achse(strassen[name],a,b) for name,a,b in ETAPPEN]
    # Der kurze Durchgang unter dem Schmalzturm hat keinen eigenen Straßennamen.
    zuege[4] = np.vstack((zuege[4], [39.0,-22.95], [49.74,-18.59], zuege[5][0]))
    # Die Maske beschränkt den Materialwechsel auf vorhandene Straßenflächen.
    # 1 Pixel = 1 Meter; rot Vorstadt, grün historische Berggasse.
    masken = [Image.new("L",(1920,960)) for _ in range(2)]
    for i in [0,1,5]:
        punkte = [(round(x+1500),round(z+64)) for x,z in zuege[i]]
        ImageDraw.Draw(masken[int(i==5)]).line(punkte,fill=255,width=13 if i==5 else 15,joint="curve")
    masken = [m.filter(ImageFilter.GaussianBlur(1.1)) for m in masken]
    wohnfenster = Image.new("L",masken[0].size)
    starts = np.vstack([z[:-1] for z in zuege])
    delta = np.vstack([np.diff(z,axis=0) for z in zuege])
    laengen = np.linalg.norm(delta,axis=1)
    abschnitte = np.repeat(np.arange(len(zuege)),[len(z)-1 for z in zuege])
    station = np.r_[0,np.cumsum(laengen)[:-1]]
    def projektion(p):
        f = np.clip(np.sum((p-starts)*delta,axis=1)/laengen**2,0,1)
        richtungen = starts+f[:,None]*delta-p
        ds = np.linalg.norm(richtungen,axis=1)
        i = int(np.argmin(ds))
        return ds[i],richtungen[i],int(abschnitte[i]),station[i]+f[i]*laengen[i]

    @lru_cache(maxsize=None)
    def dreiecke(kx,kz):
        def vorzeichen(k):
            return ('N' if k<0 else 'P')+str(abs(k))
        pfad = root/"Godot/daten/sektoren"/f"S_{vorzeichen(kx)}_{vorzeichen(kz)}.col"
        p = np.fromfile(pfad,dtype="<f4").reshape(-1,3,3)
        xz = p[:,:,[0,2]]
        return p,xz.min(1),xz.max(1)

    sektoren = {tuple(e["index"]):e for e in json.loads((root/"Godot/daten/sektoren.json").read_bytes())["sektoren"]}

    @lru_cache(maxsize=None)
    def gehwege(kx,kz):
        sektor = sektoren[kx,kz]
        dreiecke = []
        with (root/"Godot/daten/sektoren"/(sektor["id"]+".msh")).open("rb") as netz:
            for teil in sektor["abschnitte"]:
                v,i = teil["v"],teil["i"]
                if teil["a"] in ("Road","Sidewalk","Gehweg","Plaza"):
                    pos = np.fromfile(netz,dtype="<f4",count=3*v).reshape(-1,3)
                    idx = np.fromfile(netz,dtype="<i4",count=i).reshape(-1,3)
                    dreiecke.append(pos[idx][:,:,[0,2]])
                else:
                    netz.seek(v*12+i*4,1)
                if teil.get("uv"):
                    netz.seek(v*8,1)
        t = np.concatenate(dreiecke) if dreiecke else np.empty((0,3,2))
        return t,t.min(axis=1),t.max(axis=1)

    def oeffentlich(p):
        tri,lo,hi = gehwege(*np.floor(p/500).astype(int))
        t = tri[np.all((p>=lo)&(p<=hi),axis=1)]
        kanten = np.roll(t,-1,axis=1)-t
        rel = p-t
        kreuz = kanten[:,:,0]*rel[:,:,1]-kanten[:,:,1]*rel[:,:,0]
        return np.any(np.all(kreuz>1e-7,axis=1)|np.all(kreuz< -1e-7,axis=1))

    def boden(p):
        tri,lo,hi = dreiecke(*np.floor(p/500).astype(int))
        t = tri[np.all((lo<=p)&(hi>=p),axis=1)]
        if len(t)==0:
            return None
        a,b = t[:,1]-t[:,0],t[:,2]-t[:,0]
        det = a[:,0]*b[:,2]-a[:,2]*b[:,0]
        gueltig = np.abs(det)>1e-6
        det[~gueltig] = 1
        x,z = p[0]-t[:,0,0],p[1]-t[:,0,2]
        u,v = (x*b[:,2]-z*b[:,0])/det,(z*a[:,0]-x*a[:,2])/det
        y = t[:,0,1]+u*a[:,1]+v*b[:,1]
        werte = y[gueltig & (u>=0) & (v>=0) & (u+v<=1)]
        return float(max(werte)) if len(werte) else None

    def hat_wand(p,n,y):
        # In Hanglage weichen DGM und LoD2-Höhen ab. Nur tatsächlich im
        # exportierten Sektor stehende Wände in Höhe des Türsturzes belegen.
        tri,lo,hi = dreiecke(*np.floor(p/500).astype(int))
        t=tri[np.all((lo-0.35<=p)&(hi+0.35>=p),axis=1)]
        a,b=t[:,1]-t[:,0],t[:,2]-t[:,0]
        normal=np.cross(a,b)
        richtung=np.array([-n[0],0,-n[1]])
        start=np.array([p[0]+n[0]*0.36,y+2.70,p[1]+n[1]*0.36])
        det=normal@richtung
        ok=np.abs(det)>1e-6
        det[~ok]=1
        f=np.sum(normal*(t[:,0]-start),axis=1)/det
        punkt=start+f[:,None]*richtung
        for j in range(3):
            ok &= np.sum(np.cross(t[:,(j+1)%3]-t[:,j],punkt-t[:,j])*normal,axis=1)>=-1e-5
        return bool(np.any(ok & (f>=0) & (f<0.7)))

    haeuser = json.loads((quelle/"Geodaten/Stadt/lod2-stadt-game.json").read_bytes())["buildings"]
    kandidaten = []
    for haus in haeuser:
        x,z,X,Z = haus["bounds"]
        mitte = np.array([(x+X)/2-605,(z+Z)/2+100])
        if not (-1510<mitte[0]<390 and -45<mitte[1]<850) or projektion(mitte)[0]>45:
            continue
        funktion=haus["properties"].get("function","").split("_")[-1]
        if funktion not in ("1000","2000") and not (funktion=="9998" and projektion(mitte)[2]==5):
            continue
        wahl = []
        for wand in haus["surfaces"]:
            if wand["type"]!="GroundSurface":
                continue
            ring = np.array(wand["rings"][0])[:-1]
            e = ring[:,[0,2]]+[-605,100]
            umlauf = np.sign(np.sum(e[:,0]*np.roll(e[:,1],-1)-e[:,1]*np.roll(e[:,0],-1)))
            for a,b in zip(e,np.roll(e,-1,axis=0)):
                breite = np.linalg.norm(b-a)
                if not 3.5<breite<48:
                    continue
                m = (a+b)/2
                d,r,i,weg = projektion(m)
                n = np.array([b[1]-a[1],a[0]-b[0]])*umlauf/breite
                if i in (2,4) or d<2.2 or d>(28 if i<2 else 12) or n@r < d*0.86:
                    continue
                if i==5 and (m[0]<61 or m[0]>365):
                    continue
                y = boden(m+n*0.64)
                if y is None or not hat_wand(m,n,y):
                    continue
                wahl.append((d,weg,i,m,n,breite,y))
        if wahl:
            d,weg,i,m,n,breite,y=min(wahl,key=lambda v:v[0])
            # Café Zirnheld, Alte Bergstraße 400, OSM-Adressgebäude 100785043.
            cafe = haus["id"]=="DEBY_LOD2_2462105"
            kandidaten.append((not cafe,d,weg,i,m,n,breite,y,int(haus["id"].split("_")[-1]),funktion))
    fronten = []
    gaerten = {}
    hauswege = {}
    umrisse = {h["id"]: h for h in haeuser}
    for normal,d,weg,i,m,n,breite,y,nr,funktion in sorted(kandidaten,key=lambda v:(v[0],v[1],v[8])):
        if any(np.linalg.norm(m-f[0])<(10 if i==5 else 20) for f in fronten):
            continue
        art = ("windfang","haustuer")[nr%2]
        if not normal:
            art = "cafe"
        elif funktion != "1000" and i == 5:
            art = ("ausleger","schaukasten","portal")[nr%3]
        elif funktion != "1000" and i in (1,3):
            art = ("vitrine","markise","portal")[nr%3]
        if funktion == "1000":
            for flaeche in umrisse[f"DEBY_LOD2_{nr}"]["surfaces"]:
                if flaeche["type"] == "GroundSurface":
                    ring = [(round(x+895),round(z+164)) for x,_,z in flaeche["rings"][0]]
                    pinsel = ImageDraw.Draw(wohnfenster)
                    ton = 40*(1+nr%5)
                    pinsel.polygon(ring,fill=ton)
                    pinsel.line(ring,fill=ton,width=4)
        if funktion == "1000" and i < 2 and breite >= 5:
            # Nur seitlich der Haustür und hinter dem öffentlichen Gehweg pflanzen.
            quer = np.array([n[1],-n[0]])
            beete = []
            for seite in (-1,1):
                nutzbreite = min(4.2,breite/2-1.25)
                tiefe = min(2.8,d-7.1)
                if nutzbreite<1.2 or tiefe<1.15:
                    continue
                x = seite*(1.05+nutzbreite/2)
                z = 0.55+tiefe/2
                mitte = m+x*quer+z*n
                ecken = [mitte+dx*quer+dz*n for dx,dz in
                         [(-nutzbreite/2,-tiefe/2),(nutzbreite/2,-tiefe/2),
                          (-nutzbreite/2,tiefe/2),(nutzbreite/2,tiefe/2)]]
                if min(projektion(p)[0] for p in ecken)<6.6 or any(oeffentlich(p) for p in [mitte,*ecken]):
                    continue
                h = [boden(p) for p in ecken]
                if any(v is None or abs(v-y)>0.85 for v in h):
                    continue
                dx = (h[1]+h[3]-h[0]-h[2])/(2*nutzbreite)
                dz = (h[2]+h[3]-h[0]-h[1])/(2*tiefe)
                if max(abs(dx),abs(dz))>0.2 or abs(h[0]+h[3]-h[1]-h[2])>0.22:
                    continue
                beete.append([round(v,3) for v in (x,sum(h)/4-y,z,nutzbreite,tiefe,dx,dz)])
            if beete:
                gaerten[str(nr)] = beete
                # Die vordere Platte bleibt am inneren Gehwegrand. Auf steilen
                # oder durch andere Gebäude belegten Parzellen endet der Weg früher.
                platten = []
                for z in np.arange(0.36,min(d-6.35,9.5),0.59):
                    p = m+n*z
                    h = boden(p)
                    vorher = y+platten[-1][1] if platten else y
                    if h is None or abs(h-vorher)>0.16 or projektion(p)[0]<6.35 or any(
                            oeffentlich(p+n*0.24+quer*seite) for seite in (-0.42,0,0.42)):
                        break
                    platten.append([round(z,3),round(h-y,3)])
                hauswege[str(nr)] = platten
        fronten.append((m,[round(m[0],2),round(y,2),round(m[1],2),round(n[0],5),round(n[1],5),round(breite,2),art,nr],weg,i))
    fronten.sort(key=lambda f:f[2])
    Image.merge("RGB",(masken[0],masken[1],wohnfenster)).save(ausgabe/"stadtstrecke.png")
    daten={"fronten":[f[1] for f in fronten],"gaerten":gaerten,"hauswege":hauswege,"etappen":[{"name":name,"linie":z.tolist()} for (name,_,_),z in zip(ETAPPEN,zuege)]}
    (ausgabe/"stadtstrecke.json").write_text(json.dumps(daten,ensure_ascii=False,separators=(",",":")),encoding="utf-8")
    print([(ETAPPEN[i][0],round(laengen[abschnitte==i].sum()),sum(f[3]==i for f in fronten)) for i in range(6)])


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1])
    parser.add_argument("--ausgabe",type=Path)
    args=parser.parse_args()
    erstellen(args.root,args.ausgabe or args.root/"Godot/strecke")
