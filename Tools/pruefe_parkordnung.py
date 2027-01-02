"""Prüfung der Parkplätze anhand der fertigen Spielwelt.

Aus dem Projektstamm nach Änderungen an Parkplätzen, Straßen oder Sektoren
aufrufen. Standardmäßig nur vergleichen. Mit --schreiben den kompakten Plan
für verkehr.gd aktualisieren. Benötigt NumPy und Pillow wie der Konverter.

Die ursprünglichen Positionen in Zentimetern dienen als Schlüssel. Ob ein
besonderer Wagen schon vorab entfällt (z. B. Lieferverkehr), bleibt Sache
des Spiels. Die Abnahme rechnet mit der zulässigen Höchstgröße je Platz,
unabhängig vom ausgewürfelten Modell.
"""
from pathlib import Path
import math
import collections
import argparse
import re
import json
import numpy as np


def lade(p):
    return json.loads(Path("Godot",p+".json").read_text(encoding="utf-8"))


def bestand():
    welt = lade("daten/verkehr")
    zusatz = lade("strecke/strassenparker")
    b17 = [lade("strecke/b17_kurs"),lade("strecke/b17_nordkurs")]
    frei = {tuple(p) for k in b17 for p in k["frei"]}
    entfernt = {tuple(p) for p in zusatz["entfernt"]}
    plaetze = []
    for quelle, daten in enumerate([welt, zusatz, lade("strecke/unterdiessen_leben")]):
        for g in daten["geparkt"]:
            p = (g["x"],g["y"])
            if quelle==0 and p in entfernt or quelle==1 and p in frei:
                continue
            x, z = p[0]/100+1801.13,p[1]/100-34.51
            if p==(-181005,1145) or -0.1 <= z <= 60.1 and abs(x-0.3146*z) < 0.15:
                continue
            plaetze.append((p[0],p[1],g["z"],g["gier"],quelle,int("kante" in g)))
    a = welt["autos"]+lade("strecke/fahrkurse")["kurse"]
    for i,wechsel in zusatz["spuren"].items():
        a[int(i)].update(wechsel)
    for kurs in lade("strecke/unterdiessen_leben")["kurse"]:
        kurs["sp"]=[1.3]*(len(kurs["p"])//3)
        a.append(kurs)
    # Auch für die optionalen Liefertouren belegte Plätze kontrollieren.
    g=np.array(plaetze)
    schluessel=g[:,:2].astype(int).copy()
    umgestellt=np.zeros(len(g),dtype=bool)
    gd=Path("Godot/scripts/verkehr.gd").read_text(encoding="utf-8")
    hof=gd.split("const WERKSTATT_PARKER := {")[1].split("}")[0]
    for x,z,u,v,w in re.findall(r"Vector2i\((-?\d+),(-?\d+)\):Vector3\(([.0-9]+),([.0-9]+),(-?\d+)\)",hof):
        i=(schluessel==[int(x),int(z)]).all(1)
        u,v=float(u),float(v)
        c,s=math.cos(0.104),math.sin(0.104)
        g[i,:4]=[-147655+100*(u*c+v*s), -13697+100*(v*c-u*s),2064+u*0.64+v*2.18,-math.degrees(0.104)-float(w)]
        umgestellt |= i
    return g,schluessel,umgestellt,a+b17


def ortsachsen(g):
    w = np.deg2rad(g[:,3])
    return np.stack((np.cos(w),np.sin(w)),axis=1)


def raster(a,b,ort,weite=6,seite=10):
    felder = collections.defaultdict(list)
    for i,t in enumerate(np.floor(ort/seite).astype(int)):
        felder[tuple(t)].append(i)
    links, rechts = np.floor((np.minimum(a,b)-weite)/seite).astype(int), np.floor((np.maximum(a,b)+weite)/seite).astype(int)
    paar = []
    for j,((x,z),(u,v)) in enumerate(zip(links,rechts)):
        for p in range(x,u+1):
            for q in range(z,v+1):
                for i in felder.get((p,q),()):
                    paar.append((i,j))
    return np.asarray(paar,dtype=int).reshape(-1,2).T


def schnitt(g):
    ort = g[:,:2]/100
    vor = ortsachsen(g)
    rechts = vor[:,::-1]*[-1,1]
    i,j = raster(ort,ort,ort,7)
    behalten = (i<j)&(abs(g[i,2]-g[j,2])<180)
    i,j=i[behalten],j[behalten]
    a = np.stack((vor[i],rechts[i],vor[j],rechts[j]),axis=1)
    da = np.abs((a*(ort[j]-ort[i])[:,None,:]).sum(2))
    db = [np.abs((a*vor[k,None,:]).sum(2)) for k in [i,j]]
    dc = [np.abs((a*rechts[k,None,:]).sum(2)) for k in [i,j]]
    return i,j,da,db,dc



def boden(ort):
    # Oberflächen werden vor dem Test auf einen Ausschnitt je Sektor projiziert.
    from PIL import Image, ImageDraw
    n = len(ort)
    p = ort.reshape(-1,2)
    erg = np.zeros(len(p),dtype=np.int32)
    tore=[]
    for sektor in lade("daten/sektoren")["sektoren"]:
        lo = np.array(sektor["grenzen"][:2])
        hi = np.array(sektor["grenzen"][2:])
        s = 5
        w = (np.all(p>=lo-4,axis=1) & np.all(p<=hi+4,axis=1)).nonzero()[0]
        if len(w)==0:
            continue
        uv = np.rint((p[w]-lo+4)*s).astype(int)
        with (Path('Godot/daten/sektoren')/(sektor["id"]+".msh")).open("rb") as f:
            for m in sektor["abschnitte"]:
                art = m["a"]
                a = {"Road":1,"Gehweg":2,"Sidewalk":2,"Plaza":4,"Water":64}.get(art,0)
                if art=="Ground":
                    a={"Ground_222":8,"Ground_332":16}.get(m["n"],32)
                if art in {"Garagentor","Tor","Tuer"}:
                    pos=np.fromfile(f,'<f4',m['v']*3).reshape(-1,3)
                    idx=np.fromfile(f,'<i4',m['i']).reshape(-1,3)
                    if m.get('uv'):
                        f.seek(m['v']*8,1)
                    tri=pos[idx]
                    for t in tri[np.ptp(tri[:,:,1],axis=1)>1.35]:
                        # Jedes Tor besteht aus mehreren Dreiecken. Die längste
                        # waagerechte Projektion liefert die Öffnungsbreite.
                        e=t[:,[0,2]]
                        dif=e-np.roll(e,1,axis=0)
                        b=int(np.argmax(np.linalg.norm(dif,axis=1)))
                        if np.linalg.norm(dif[b])>0.62:
                            tore.append([*e[b],*e[b-1],min(t[:,1]),2.05 if art=="Tuer" else 4.0])
                    continue
                if art in {"Wall","WandSchuppen","WandBlind","WandModern","WandHalle"}:
                    pos=np.fromfile(f,'<f4',m['v']*3).reshape(-1,3)
                    idx=np.fromfile(f,'<i4',m['i']).reshape(-1,3)
                    if m.get('uv'):
                        f.seek(m['v']*8,1)
                    tri=pos[idx]
                    h=tri[:,:,1].min(1)
                    t=tri[(np.ptp(tri[:,:,1],axis=1)>1.3)]
                    if not len(t):
                        continue
                    e=t[:,:,[0,2]]
                    dif=e-np.roll(e,1,axis=1)
                    breite=np.linalg.norm(dif,axis=2)
                    b=np.argmax(breite,axis=1)
                    k=np.arange(len(t))
                    a1=e[k,b]
                    b1=e[k,b-1]
                    freiraum=np.zeros(len(t))+0.12
                    tore.extend(np.column_stack([a1,b1,t[:,:,1].min(1),freiraum])[breite[k,b]>0.5].tolist())
                    continue
                if not a:
                    f.seek(m["v"]*12+m["i"]*4+int(bool(m.get("uv")))*m["v"]*8,1)
                    continue
                pos=np.fromfile(f,'<f4',m['v']*3).reshape(-1,3)
                idx=np.fromfile(f,'<i4',m['i']).reshape(-1,3)
                if m.get('uv'):
                    f.seek(m['v']*8,1)
                maske=Image.new("L",tuple(((hi-lo+9)*s).astype(int)))
                zeichne=ImageDraw.Draw(maske)
                t=np.rint((pos[:,[0,2]]-lo+4)*s).astype(int)[idx]
                for dreieck in t.reshape(-1,6).tolist():
                    zeichne.polygon(dreieck,fill=a)
                erg[w]|=np.asarray(maske)[uv[:,1],uv[:,0]]
    return erg.reshape(n,-1), np.array(tore)


def stellen(g):
    e=ortsachsen(g)
    o=g[:,:2]/100
    r=e[:,::-1]*[-1,1]
    return np.stack([o+e*x+r*z for z in [-0.8,0,0.8,-1.65,1.65] for x in [-2,-1,0,1,2]],axis=1)

def spuren(g,a):
    # Sollspuren in beiden Fahrtrichtungen auf die Ebenen der Autos
    # projizieren. Erfasst im Unterschied zur alten Punktprobe auch Querparker.
    segmente = []
    for kurs in a:
        p = np.array(kurs["p"],float).reshape(-1,3)/100
        breit = np.array(kurs.get("bp",[]),float)
        if len(breit)!=len(p):
            breit = np.full(len(p),6.0)
        e = np.diff(p[:,:2],axis=0)
        l = np.linalg.norm(e,axis=1).clip(0.001)
        r = (e/l[:,None])[:,::-1]*[-1,1]
        for s in [1,-1]:
            sp = kurs.get("sp" if s==1 else "sg",[])
            of = np.array(sp) if len(sp)==len(p) else breit/4
            if s==-1 and 'sg' not in kurs and 'sp' in kurs:
                of=np.array(kurs['sp'])
            vec = r*s
            weg = p[:-1,:2]+vec*of[:-1,None]
            ziel = p[1:,:2]+vec*of[1:,None]
            segmente.append(np.hstack((weg,ziel,p[:-1,2:3],p[1:,2:3]))[l>0.04])
    teile = np.concatenate(segmente)
    i,j = raster(teile[:,:2],teile[:,2:4],g[:,:2]/100,5)
    delta = (g[i,2]/100 - teile[j,4])
    dz = (g[i,2]/100 - teile[j,5])
    k = (np.minimum(delta,dz)<2)&(np.maximum(delta,dz)>-2)
    i,j = i[k],j[k]
    strecke = teile[j,2:4]-teile[j,:2]
    faktor = np.linalg.norm(strecke,axis=1).clip(0.001)
    vor = strecke/faktor[:,None]
    aa = ortsachsen(g)[i]
    achsen = np.stack((vor,vor[:,::-1]*[-1,1],aa,aa[:,::-1]*[-1,1]),axis=1)
    distanz = (g[i,:2]/100 - (teile[j,:2]+teile[j,2:4])/2)
    d = abs((achsen*distanz[:,None,:]).sum(2))
    def proj(v):
        return abs((achsen*v[:,None,:]).sum(2))
    def pruefe(laenge,breite,marge=0.93,ueberhang=0.4):
        ort = proj(vor)*(0.5*faktor+ueberhang)[:,None]+proj(vor[:,::-1]*[-1,1])*marge
        box = proj(aa)*(laenge/2)+proj(aa[:,::-1]*[-1,1])*(breite/2)
        return np.unique(i[np.all(d<ort+box,axis=1)])
    return pruefe

def pruefwerte(g,a,tore,b):
    f=spuren(g,a)
    i,j=raster(tore[:,:2],tore[:,2:4],g[:,:2]/100,8)
    d = g[i,:2]/100 - (tore[j,:2]+tore[j,2:4])*0.5
    e = tore[j,:2]-tore[j,2:4]
    l = np.linalg.norm(e,axis=1)
    e/=l[:,None]
    r=e[:,::-1]*[-1,1]
    laengs=abs((d*e).sum(1))
    quer=abs((d*r).sum(1))
    vor=ortsachsen(g)[i]
    c=abs((vor*e).sum(1))
    s=abs((vor*r).sum(1))
    def trifft(h, b):
        return ((laengs < 0.5*l+h*c+b*s) & (quer<tore[j,5]+b*c+h*s)
                & (abs(tore[j,4]-g[i,2]/100)<1.9))
    tor=trifft(2.40,0.98)
    kreuzung=lade("daten/verkehr")["kreuzungen"]
    ort=np.array([[k["x"],k["y"]] for k in kreuzung])/100
    ko,stelle=raster(ort,ort,g[:,:2]/100,7)
    breite=np.array([k["breite"] for k in kreuzung])[stelle]
    mitte=np.linalg.norm(g[ko,:2]/100-ort[stelle],axis=1)
    return {
     "unbefestigt":np.where((((b[:,:15]&29)>0).sum(1)<5)&(g[:,4]!=2))[0],
     "zufahrt":np.unique(i[tor & (tore[j,5]>0.2)]),
     "wand":np.unique(i[tor & (tore[j,5]<0.2)]),
     "tor_bus": np.unique(i[trifft(3.0,1.0)]),
     "einmuendung":np.unique(ko[mitte<breite*.47+1.25]),
     "mitten_auf_strasse":np.where((b[:,15:]&1).sum(1)>=9)[0],
     "fahrspur":f(4.75,1.92),
     "fahrspur_bus":f(5.90,1.98,1.025),
     "fahrspur_rad":f(2.4,.84)
    }

def ordne(g, werte, hof):
    # 0 frei halten, 1 Zweirad, 2 Auto bis Kombi, 3 auch langer Kleinbus.
    klasse = np.full(len(g), 3)
    for k in ("fahrspur_bus", "tor_bus"):
        klasse[werte[k]] = 2
    klasse[werte["fahrspur"]] = 1
    for k in ("fahrspur_rad", "zufahrt", "wand", "einmuendung", "mitten_auf_strasse"):
        klasse[werte[k]] = 0
    # Der Werkstatthof hat eine eigene Pflasterfläche über dem Sektor.
    offen = werte["unbefestigt"]
    klasse[offen[~hof[offen]]] = 0
    # Ein langer Wagen muss auch neben einem zweiten langen Wagen Platz
    # haben, unabhängig von deren Orientierung und Zufallslackierung.
    i, j, da, db, dc = schnitt(g)
    def paare(typen):
        laenge = np.array([0,2.4,4.75,5.9])[typen]/2
        breite = np.array([0,.84,1.92,1.98])[typen]/2
        grenze = sum(db[k]*laenge[zeile,None]+dc[k]*breite[zeile,None]
                     for k,zeile in enumerate((i,j)))
        return (typen[i]>0) & (typen[j]>0) & np.all(da<grenze+0.08,axis=1)
    knapp = paare(klasse)
    kurz = np.unique(np.r_[i[knapp], j[knapp]])
    klasse[kurz] = np.minimum(klasse[kurz], 2)
    if paare(klasse).any():
        raise ValueError("Überlappende Stellplätze")
    for k, grenze in (("fahrspur_rad",1),("fahrspur",2),("fahrspur_bus",3),
                       ("zufahrt",1),("wand",1),("tor_bus",3),("einmuendung",1)):
        if np.any(klasse[werte[k]]>=grenze):
            raise ValueError("Fehler nach der Größenwahl: "+k)
    print("Paare mit weniger als 8 cm Abstand", int(knapp.sum()), "danach 0")
    return klasse


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--schreiben",action="store_true")
    args = parser.parse_args()
    g, schluessel, hof, kurse = bestand()
    rasterwerte, tore = boden(stellen(g))
    werte = pruefwerte(g,kurse,tore,rasterwerte)
    print("Plätze", len(g), "Fahrkurse", len(kurse))
    print("Vorher je Risiko", {k: len(v) for k,v in werte.items()})
    klasse = ordne(g,werte,hof)
    if (klasse>0).sum()<1000 or (klasse[g[:,4]==2]>0).sum()<80:
        raise ValueError("Zu wenige Parkplätze oder Unterdießen unvollständig")
    ergebnis = {}
    for typ, name in enumerate(("frei", "zweirad", "kurz")):
        ergebnis[name] = sorted(schluessel[klasse==typ].tolist())
        print(name,len(ergebnis[name]))
    print("Verbleibend vor den Liefertouren", int((klasse>0).sum()))
    pfad = Path("Godot/strecke/parkordnung.json")
    if args.schreiben:
        pfad.write_text(json.dumps(ergebnis,separators=(",",":")).replace("],[","],\n[")+"\n", encoding="utf-8")
    elif not pfad.exists() or lade("strecke/parkordnung")!=ergebnis:
        raise SystemExit("Parkordnung neu berechnen mit --schreiben")
    print("Parkordnung geprüft")


if __name__=="__main__":
    main()
