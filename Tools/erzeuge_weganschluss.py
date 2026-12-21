"""Unterbrochene Uferpfade im originalen Grundriss über dem tatsächlichen Gelände verlegen."""
import io
import json
import struct
from pathlib import Path
import numpy as np
import shapely as sh  # Shapely ab 2.1 mit GEOS ab 3.10, nur für den Generator

BASIS = Path(__file__).resolve().parents[1] / "Godot"
DATEN = BASIS / "daten/sektoren"
# Nur die nachgemessenen schmalen Wege. Die Wohnstraßen parallel zum Lech
# behalten ihre eigenen Gehwege. Je Stützstelle Z, linke und rechte X-Grenze.
SAEUME = {
    "S_N1_P3": [(1500,-425,-248),(1610,-425,-238),(1720,-463,-201),
                (1800,-463,-122),(1900,-446,-5),(2000,-424,0)],
    "S_N1_N1": [(-407,-367,-329),(-391,-384,-341),(-370,-404,-341),
                (-338,-416,-365),(-292,-443,-389),(-262,-453,-400)],
    # Vor der Fahrstraße zur Wendeschleife enden. Ihr Gehweg trägt die
    # Passantenroute. Nördlich bleiben die Gewässerquerungen unverändert.
    "S_N1_P1": [(702,-98,-49),(721,-104,-50),(750,-114,-48),
                (771,-125,-61),(814,-135,-72),(841,-144,-95),(869,-152,-116)],
    "S_N1_P2": [(1000,-264,-107),(1090,-310,-171),(1200,-370,-216),(1250,-385,-215),
                (1330,-402,-225),(1450,-425,-216),(1500,-425,-248)],
    "S_P0_P1": [(550,-10,14),(772,-10,14)],
    "S_P0_P2": [(1000,25,94),(1070,35,102)],
    "S_P0_P4": [(2060,101,171),(2210,190,258)]
}
ARTEN = ("Road_111", "Gehweg_332", "Bordstein_0")
INSEL = [(690,-15,10),(780,-35,10),(850,-54,-16),
         (900,-80,-46),(960,-120,-80),(1000,-160,-107)]


def lese(e,schnitt):
    with (DATEN / (e["id"]+".msh")).open("rb") as f:
        for nr,a in enumerate(e["abschnitte"]):
            v = np.fromfile(f,"<f4",a["v"]*3).reshape(-1,3)
            i = np.fromfile(f,"<i4",a["i"]).reshape(-1,3)
            if a.get("uv"):
                f.seek(a["v"]*8,1)
            if a["n"] in ARTEN or a["a"] == "Ground" or a["n"]=="Plaza_f333":
                t = v[i]
                if str(nr) in schnitt:
                    t = schneide(t,schnitt[str(nr)])
                if a["n"]=="Plaza_f333":
                    if (e["id"]=="S_P0_P1" and t[:,:,0].min()>2 and t[:,:,0].max()<10
                            and t[:,:,2].min()>577 and t[:,:,2].max()<608):
                        yield "Uferpflaster",t
                else:
                    yield a["n"],t


def dammnaehte(netze):
    # An der erhaltenen langen Dreieckskante liegt stellenweise ein
    # abgesenkter Zwischenpunkt der ehemaligen Gehwegabschnitte. Die
    # gemeinsame Kantenhöhe gilt für alle Kopien dieses Knotens.
    wiese = np.concatenate([t for key,t in netze if key=="Ground_221gruen"])
    p = wiese.reshape(-1,3)
    nah = (p[:,0]>0)&(p[:,0]<19)&(p[:,2]>560)&(p[:,2]<624)
    knoten = np.unique(p[nah],axis=0).astype(float)
    korrektur = {}
    for tri in wiese.astype(float):
        for a,b in zip(tri,tri[[1,2,0]]):
            richtung = (b-a)[::2]
            quadrat = richtung @ richtung
            if quadrat<64:
                continue
            lokal = knoten[:,::2]-a[::2]
            s = (lokal@richtung)/quadrat
            abstand = np.linalg.norm(lokal-s[:,None]*richtung,axis=1)
            hoehe = a[1]+s*(b[1]-a[1])
            auf_kante = (s>.02)&(s<.98)&(abstand<.0005)
            for i in np.flatnonzero(auf_kante & (abs(hoehe-knoten[:,1]-.15)<.001)):
                korrektur[tuple(knoten[i])] = hoehe[i]
    return korrektur


def glatte_wege(t,aus,grund,nachbarwege,name):
    # Die alten Schenkel stoßen im Knick nur an der Mittellinie an.
    # Erst vereinigen, dann die keilförmigen Löcher am Außenrand schließen.
    # Überlappungen an den Einmündungen ergeben so nur eine einzige Fläche.
    umweg = t[:,:,::2].astype(float)
    if name=="S_P0_P2":
        # Die exportierte Gerade durchschneidet die Bucht. Auf der
        # Landseite anschließen, ohne einen Steg ins Wasser zu setzen.
        x,z = umweg.transpose(2,0,1)
        bucht = (x>54)&(z>1010)&(z<1054)
        x[bucht] += 5.55*(.5+.5*np.cos((z[bucht]-1032)*np.pi/22))
    alt = sh.polygons(umweg)
    land = sh.polygons(grund[:,:,::2])
    baum = sh.STRtree(land)
    treffer = baum.query(alt[aus],predicate="intersects")
    deckung = np.bincount(treffer[0],sh.area(sh.intersection(
        alt[aus][treffer[0]],land[treffer[1]])),minlength=int(aus.sum()))
    # Der Stichweg am Kieshang endet am tatsächlichen Wasserrand.
    # Bei Brücken die nicht unterlegten Originaldreiecke behalten.
    stich = sh.intersects(alt[aus],sh.box(-367,1868,-363,1872))
    # Am Damm treffen gerundete Kanten des ehemaligen Pflasters auf das
    # Wiesennetz. Die Abweichung beträgt dort bis 10,4 Quadratzentimeter.
    toleranz = .0015 if name=="S_P0_P1" else .0005
    aus[aus] = ((abs(deckung-sh.area(alt[aus]))<toleranz) & (deckung>0.0001)) | stich
    weg = sh.union_all(alt[aus])
    rund = weg.buffer(.80,quad_segs=5).buffer(-1.25,quad_segs=5).buffer(.45,quad_segs=5)
    rund = rund.simplify(.03)
    # Anschlüsse an unveränderte Wege behalten ihre tatsächliche Endkante.
    rand = sh.union_all(alt[(~aus)&sh.intersects(alt,weg.buffer(.30))])
    rund = rund.difference(rand).union(weg.intersection(rand.buffer(.20)).difference(rand))
    # Der Sektorschnitt verläuft teils diagonal durch die Wege. Dort
    # behalten beide Seiten dieselbe Endkante, ohne Rundung oder Überstand.
    if nachbarwege:
        nachbar = sh.union_all(sh.polygons(np.concatenate(nachbarwege)[:,:,::2]))
        naht = weg.intersection(nachbar.buffer(.005)).buffer(.55)
        if not naht.is_empty:
            rund = rund.difference(naht).union(weg.intersection(naht))
    # An den Anschlüssen kann ein kleiner Keil ringsum vom Belag
    # eingeschlossen sein. Bestehende Fahrbahnen und Inseln aussparen.
    keile = [sh.Polygon(ring) for teil in sh.get_parts(rund)
             if isinstance(teil,sh.Polygon) for ring in teil.interiors]
    rund = sh.union_all([rund]+[p for p in keile if p.area<.10 and p.intersection(rand).area==0])
    # Mit jeder Geländeebene einzeln verschneiden. Die neu erzeugten Punkte
    # gehören exakt zu derselben Ebene wie die Wiese unter dem Weg.
    kandidaten = baum.query(rund,predicate="intersects")
    if stich.any():
        rund = rund.intersection(sh.union_all(land[kandidaten]))
    teile = sh.intersection(land[kandidaten],rund)
    dreiecke, index = sh.get_parts(sh.constrained_delaunay_triangles(teile),return_index=True)
    ort = sh.get_coordinates(dreiecke).reshape(-1,4,2)[:,:3]
    trag = grund[kandidaten[index]]
    a,b,c = trag.transpose(1,0,2)
    n = np.cross(b-a,c-a)
    y = a[:,1,None]-((ort-a[:,None,::2])*n[:,None,::2]).sum(2)/n[:,1,None]
    neu = np.stack((ort[:,:,0],y+.036,ort[:,:,1]),axis=2).astype("<f4")
    # In Godot zeigt die Vorderseite im Uhrzeigersinn nach oben.
    norm = np.cross(neu[:,1]-neu[:,0],neu[:,2]-neu[:,0])[:,1]
    neu[norm>0] = neu[norm>0,::-1]
    neu = neu[abs(norm)>.0001]
    assert np.all(np.cross(neu[:,1]-neu[:,0],neu[:,2]-neu[:,0])[:,1]<0)
    print("Vereinigter Grundriss in m², vor und nach Ausrundung:",round(weg.area,2),round(rund.area,2))
    assert abs(rund.area - weg.area) < .02*weg.area
    assert abs(grundriss(neu)-rund.area) < .01
    return neu


def sperren(t):
    # Nur die betroffenen Teilstücke sperren. Dadurch bleiben alle
    # übrigen Dreiecksindizes und die Reihenfolge der Daten unverändert.
    r = np.diff(np.r_[0,t.astype(np.int8),0])
    return np.flatnonzero(r).astype("<i4")


def schreibe(f,e,liste):
    name = e["id"]
    # Gleise und Einschnitte verarbeitet rueckweg.gd vor dem Uferweg.
    schnitte = json.loads((BASIS/"strecke/einschnitt.json").read_text("utf-8-sig"))
    schnitt = schnitte.get(name,{})
    netze = list(lese(e,schnitt.get("mesh",{})))
    teile = dict(netze)
    z,l,r = np.array(SAEUME[name]).T
    alt = set()
    sauber = []
    grund = np.concatenate([t for key,t in netze if key.startswith("Ground")]).astype(float)
    ersatz = np.empty((0,3,3),"<f4")
    naehte = {}
    if name=="S_P0_P1":
        naehte = dammnaehte(netze)
        for ort,hoehe in naehte.items():
            grund[np.all(grund==ort,axis=2),1] = hoehe
        # Einzelne Dreiecke am Damm wurden als Pflaster klassifiziert
        # und stellen dort zugleich den einzigen Boden. Die gekippte
        # Innenkante an die gemeinsamen Knoten der Wiese anschließen.
        pflaster = teile["Uferpflaster"]
        alt.update(tri.tobytes() for tri in pflaster)
        ersatz = pflaster.copy()
        ecken = grund.reshape(-1,3)
        for p in ersatz.reshape(-1,3):
            nah = np.linalg.norm(ecken[:,::2]-p[::2],axis=1)<.01
            if nah.any():
                p[1] = ecken[nah,1].min()
        grund = np.concatenate([grund,ersatz])
    # Die Geländedreiecke reichen teils über die Sektorgrenzen hinaus.
    # Nachbarboden nur als Höhenquelle, nie als zusätzliche Spielfläche.
    nachbarwege = []
    for key in SAEUME:
        if key == name or np.max(np.abs(np.subtract(liste[key]["index"],e["index"]))) > 1:
            continue
        umfeld = list(lese(liste[key],schnitte.get(key,{}).get("mesh",{})))
        nachbar = np.concatenate([t for k,t in umfeld if k.startswith("Ground")])
        a,b = np.array(e["grenzen"]).reshape(2,2)
        nah = (nachbar[:,:,::2].max(1)>a-20).all(1)&(nachbar[:,:,::2].min(1)<b+20).all(1)
        grund = np.concatenate([grund,nachbar[nah]])
        wege = dict(umfeld)["Road_111"]
        am_rand = (wege[:,:,::2].max(1)>a-20).all(1)&(wege[:,:,::2].min(1)<b+20).all(1)
        if am_rand.any():
            nachbarwege.append(wege[am_rand])
    f.write(struct.pack("<I",len(name)))
    f.write(name.encode("ascii"))
    for art in ARTEN:
        t = teile[art]
        x,_,y = t.mean(1).T
        aus = (y>z[0])&(y<z[-1])&(x>np.interp(y,z,l))&(x<np.interp(y,z,r))
        if name=="S_N1_P1":
            u,v,w = np.array(INSEL).T
            aus |= (y>u[0])&(y<u[-1])&(x>np.interp(y,u,v))&(x<np.interp(y,u,w))
        if art=="Bordstein_0":
            # Eine Bordsteinkante besteht aus vier Dreiecken.
            aus = np.repeat(aus.reshape(-1,4).any(1),4)
        if art=="Road_111":
            sauber = glatte_wege(t,aus,grund,nachbarwege,name)
            belag = sh.union_all(sh.polygons(t[aus][:,:,::2]))
            rest = sh.STRtree(sh.polygons(t[~aus][:,:,::2]))
        if art!="Bordstein_0":
            alt.update(tri.tobytes() for tri in t[aus])
        block(f,aus)
        print(name,art,int(aus.sum()),"ersetzt")
    koerper = np.fromfile(DATEN/(name+".col"),"<f4").reshape(-1,3,3)
    if "kollision" in schnitt:
        koerper = schneide(koerper,schnitt["kollision"])
    aus = np.array([tri.tobytes() in alt for tri in koerper])
    assert aus.sum()>=len(alt)
    block(f,aus)
    neu=np.array(sauber,dtype="<f4")
    assert len(neu)>0 and np.isfinite(neu).all()
    # strassenprofil.gd glättet beim Laden die alten Stützpunkte, auch
    # in der Kollision. Diesen Versatz hier für den fertigen Belag ausgleichen.
    profil = json.loads((BASIS/"strecke/strassenprofil.json").read_text("utf-8-sig"))
    raster = np.floor(np.abs(neu[:,:,::2]*100)+.5)*np.sign(neu[:,:,::2])
    entfallen = []
    for x,y,z,delta in profil["hoehen"].get(name,[]):
        ort = sh.Point(x,z)
        if belag.distance(ort)<.01 and not len(rest.query(ort.buffer(.01))):
            entfallen.extend(np.rint([x*100,z*100]).astype(int))
            continue
        gleich = (raster == np.rint([x*100,z*100])).all(2)
        treffend = gleich & (abs(neu[:,:,1]-delta-y)<.24)
        neu[:,:,1][treffend] -= delta
    f.write(struct.pack("<I",len(neu)*3))
    f.write(neu.tobytes())
    f.write(struct.pack("<I",len(entfallen)))
    f.write(np.array(entfallen,dtype="<i4").tobytes())
    f.write(struct.pack("<I",len(ersatz)*3))
    f.write(ersatz.tobytes())
    f.write(struct.pack("<I",len(naehte)))
    for ort,hoehe in naehte.items():
        indizes = np.flatnonzero(np.all(koerper.reshape(-1,3)==ort,axis=1)).astype("<i4")
        assert len(indizes)>0
        f.write(struct.pack("<4fI",*ort,hoehe,len(indizes)))
        f.write(indizes.tobytes())
    print(name,len(neu),"angepasste Dreiecke")


def schneide(t,patch):
    alt = np.delete(t, np.array(patch["weg"],dtype=int),0)
    return np.concatenate([alt,np.array(patch["neu"],"<f4").reshape(-1,3,3)])


def grundriss(t):
    return np.abs(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])[:,1]).sum()/2


def block(f,aus):
    folgen=sperren(aus)
    f.write(struct.pack("<II",len(aus)*3,len(folgen)))
    f.write((folgen*3).tobytes())


if __name__=="__main__":
    daten = json.loads((BASIS/"daten/sektoren.json").read_text("utf-8-sig"))
    liste = {e["id"]:e for e in daten["sektoren"]}
    f = io.BytesIO()
    f.write(struct.pack("<I",len(SAEUME)))
    for key in SAEUME:
        schreibe(f,liste[key],liste)
    (BASIS/"strecke/weganschluss.bin").write_bytes(f.getvalue())
