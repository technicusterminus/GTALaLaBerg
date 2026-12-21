"""Flurgrenzen, Abstände und Bearbeitungsrichtungen aus der vorhandenen Südkarte.

Aufruf mit Python, NumPy und Pillow. Die Kulturen sind Spielgestaltung, keine
Behauptung über die tatsächliche Fruchtfolge eines bestimmten Landwirts.
"""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageFilter

BASIS = Path(__file__).resolve().parents[1] / "Godot/strecke"
BREITE, HOEHE = 2000, 3600
# Nur Acker- und Grünlandfarben, nie Straßen, Bebauung, Wald oder Fluggelände.
FARBEN = [
    (136,148,81), (128,148,82), (150,165,98), (122,144,73), (127,145,66),
    (194,161,93), (175,164,99), (160,153,93), (140,153,84), (173,136,85),
    (181,157,118),
]
# 1 Wiese, 2 Heu, 3 Mais, 4 Weizen, 5 Roggen, 6 Stoppelacker,
# 7 Pflugland, 8 Sonnenblumen, 9 Erdbeerbeete, 10 Klee.
KULTUREN = [
    (1,1,1,1,10), (2,1,3,10), (1,2,2,10), (3,10,3,9), (3,1,5,10),
    (4,8,4,6), (5,4,6), (6,5,4,7), (10,1,3,2), (7,6,7), (7,6,9)
]


def flurkarte():
    # 3 Eingabepixel pro Meter. Alle Kacheln gemeinsam auswerten, damit
    # sich die Maschinenspuren auf der anderen Seite der Kachel fortsetzen.
    farbe = np.zeros((HOEHE, BREITE, 3), np.uint8)
    for pfad in sorted((BASIS/"fuchstal").glob("*_*.rgb")):
        x,z = map(int, pfad.stem.split("_"))
        i,j = (x+5355)//2, (z-1780)//2
        with Image.open(pfad) as teil:
            assert teil.size == (1201,1201)
            farbe[j:j+200,i:i+200] = np.asarray(teil)[3:1200:6,3:1200:6]
    return farbe


def schlaege(grund):
    """Gleichfarbige waagerechte Läufe mit der vorigen Zeile verbinden."""
    gruppen = np.zeros(grund.shape, np.int32)
    eltern = [0]

    def wurzel(k):
        while eltern[k] != k:
            eltern[k] = eltern[eltern[k]]
            k = eltern[k]
        return k

    for j, zeile in enumerate(grund):
        teile = np.r_[0,np.flatnonzero(zeile[1:] != zeile[:-1])+1,BREITE]
        for x,y in zip(teile[:-1],teile[1:]):
            art = zeile[x]
            if not art:
                continue
            oben = gruppen[j-1,x:y][grund[j-1,x:y] == art] if j else []
            if len(oben):
                nr = wurzel(int(oben[0]))
                if np.any(oben[1:] != oben[0]):
                    for andere in np.unique(oben):
                        eltern[wurzel(int(andere))] = nr
            else:
                nr = len(eltern)
                eltern.append(nr)
            gruppen[j,x:y] = nr
    return np.array([wurzel(i) for i in range(len(eltern))], np.int32)[gruppen]


def erzeuge():
    bild = flurkarte()
    grund = np.zeros((HOEHE, BREITE), np.uint8)
    kodiert = bild.astype(np.int32) @ np.array([65536,256,1],np.int32)
    for i,(r,g,b) in enumerate(FARBEN):
        grund[kodiert == (r*65536 + g*256 + b)] = i+1
    gruppen = schlaege(grund)
    z,x = np.nonzero(gruppen)
    ids = gruppen[z,x]
    tabelle = np.zeros((ids.max()+1,3), np.uint8)
    art = np.zeros(len(tabelle),np.uint8)
    art[ids] = grund[z,x]
    n = np.bincount(ids)
    # Hauptachse aus den zentralen Momenten des Schlages.
    def mittel(a):
        return np.bincount(ids, a)/np.maximum(1,n)
    mx,mz = mittel(x),mittel(z)
    a = mittel(x*x) - mx*mx
    b = mittel(z*z) - mz*mz
    c = mittel(x*z) - mx*mz
    winkel = np.arctan2(2*c, a-b)*0.5
    for i in np.flatnonzero(n>=120):
        sorte = KULTUREN[art[i]-1]
        schluessel = (int(mx[i])*73856093 ^ int(mz[i])*19349663 ^ int(n[i])*83492791)
        typ = sorte[schluessel%len(sorte)]
        if n[i] > 42000:
            typ = 1
        tabelle[i] = (typ*20,round((winkel[i] % math.pi)*255/math.pi),(schluessel>>12)%256)
    daten = np.zeros((HOEHE,BREITE,4), np.uint8)
    daten[:,:,:3] = tabelle[gruppen]
    # Kontinuierliche Vorgewende statt eines Gitters an Sektorgrenzen.
    rand = np.zeros_like(grund)
    for achse in [0,1]:
        for d in [-1,1]:
            rand[gruppen != np.roll(gruppen,d,axis=achse)] = 255
    rand[grund==0] = 255
    daten[:,:,3] = 255-np.asarray(Image.fromarray(rand).filter(ImageFilter.GaussianBlur(2.1)))
    daten[grund==0,3] = 0
    assert np.all(daten[grund==0,0]==0)
    assert np.all(daten[bild[:,:,0]==119,0]==0)
    kulturen = np.bincount(tabelle[:,0]//20)[1:]
    assert len(kulturen)==10 and np.all(kulturen>0)
    assert len(np.unique(tabelle[:,1]))>10
    print("Schläge",int(kulturen.sum()),"Kulturen",kulturen,"Richtungen",len(np.unique(tabelle[:,1])))
    Image.fromarray(daten).save(BASIS/"flurschlaege.bin",format="PNG")
    Image.fromarray(bild).resize((1000,1800),Image.Resampling.BOX).save(BASIS/"flurferne.bin",format="PNG")


if __name__=="__main__":
    erzeuge()
