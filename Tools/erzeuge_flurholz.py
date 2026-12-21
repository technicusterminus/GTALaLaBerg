"""Gartengehölze, Feldraine und Strohrollen aus den Flurkacheln.
Nach erzeuge_flurkarte.py mit NumPy und Pillow ausführen.
"""
from pathlib import Path
from collections import defaultdict
from math import sin, cos, pi
from random import Random
import struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BASIS = Path(__file__).resolve().parents[1] / "Godot/strecke"
FLUR = BASIS / "fuchstal"
X, Z = -5355, 1780
FORM = (7200,4000)


def erweitere(maske, radius):
    # Quadratischer Puffer auf dem zusammenhängenden 1-m-Raster.
    for achse in [0,1]:
        k = 0
        while k < radius:
            d = min(radius-k, 2*k+1)
            maske = maske | np.roll(maske,d,achse) | np.roll(maske,-d,achse)
            k += d
    return maske


def grundlagen():
    belag = np.zeros(FORM, np.uint8)
    frei = np.zeros(FORM, bool)
    geb = Image.new("1", FORM[::-1])
    zeichne = ImageDraw.Draw(geb)
    # Der Rotkanal unterscheidet alle benötigten Bodenklassen eindeutig.
    erlaubnis = np.zeros(256,bool)
    erlaubnis[[136,128,150,122,127,194,175,160,140,173,163,130,105]] = True
    for pfad in sorted(FLUR.glob("*_*.rgb")):
        x,z = map(int,pfad.stem.split("_"))
        sl = np.s_[z-Z:z-Z+400,x-X:x-X+400]
        with Image.open(pfad) as im:
            rot = np.asarray(im.getchannel("R"))[:1200,:1200]
            frei[sl] = erlaubnis[rot].reshape(400,3,400,3).all((1,3))
            belag[sl] = rot[1::3,1::3]
        haus = pfad.with_suffix(".geo")
        if haus.exists():
            dach = np.fromfile(haus,"<f4").reshape(-1,3,6)
            for dreieck in dach:
                zeichne.polygon([(float(v[0])-X,float(v[2])-Z) for v in dreieck], fill=1)
    # Bestehende Baumstandorte und die gesamte Anflugachse aussparen.
    baeume = np.zeros(FORM,bool)
    for pfad in sorted(FLUR.glob("*.bin")):
        ort = np.fromfile(pfad,"<f4")[2601:].reshape(-1,3)
        baeume[np.clip(ort[:,1]-Z,0,7199).astype(int),
               np.clip(ort[:,0]-X,0,3999).astype(int)] = True
    zz,xx = np.ogrid[Z:Z+7200,X:X+4000]
    bahn = (abs(zz-6402+0.1044*(xx+2929))<85) & (xx>-3220) & (xx<-1640)
    haus = np.asarray(geb)
    sperre = ~frei | haus | bahn | erweitere(baeume,2)
    return belag, sperre, haus


def erzeuge():
    rng = Random(86023)
    boden, gesperrt, haus = grundlagen()
    frei = ~erweitere(gesperrt, 4)
    dorf = (boden==163) | erweitere(haus,19)
    weg = erweitere((boden==99)|(boden==144)|(boden==181),9)
    saum = weg | (np.roll(boden,1,1)!=boden) | (np.roll(boden,1,0)!=boden)
    schlag = np.asarray(Image.open(BASIS/"flurschlaege.bin"))
    raster = {}
    gruppen = defaultdict(lambda: [[],[],[]])
    anzahl = [0]*3
    belegung = np.zeros(FORM,bool)

    def setze(i,j,art):
        x,z = i+X+rng.uniform(.16,.84), j+Z+rng.uniform(.16,.84)
        e = (i//400*400+X,j//400*400+Z)
        if e not in raster:
            raster[e] = np.fromfile(FLUR/f"{e[0]}_{e[1]}.bin","<f4")[:2601].reshape(51,51)
        a,b = (x-e[0])/8, (z-e[1])/8
        u,v = a%1,b%1
        (p,q),(r,s) = raster[e][int(b):int(b)+2,int(a):int(a)+2]
        y = p*(1-u-v)+q*u+r*v if u+v<=1 else s*(u+v-1)+q*(1-v)+r*(1-u)
        if max(p,q,r,s)-min(p,q,r,s)>2.0:
            return
        dreh = rng.random()*pi*2
        breite = rng.uniform(.72,1.14)
        tiefe = rng.uniform(.8,1.12)
        hoch = rng.uniform(.68,1.26)
        ton = rng.choice([(1,.96,.78),(.70,.80,.62),(1.2,1.04,.73),(.73,.88,1.06)])
        if art==2:
            dreh = -pi*float(schlag[j//2,i//2,1])/255+rng.uniform(-.1,.1)
            breite = tiefe = hoch = rng.uniform(.92,1.06)
            ton = (1,rng.uniform(.89,1.05),.86)
        c,d = cos(dreh),sin(dreh)
        gruppen[e][art].append((c*breite,0,d*tiefe,x,0,hoch,0,y,-d*breite,0,c*tiefe,z,*ton,1))
        anzahl[art] += 1
        radius = (8,2,18)[art]
        belegung[max(0,j-radius):j+radius+1,max(0,i-radius):i+radius+1] = True
        assert not gesperrt[j,i]

    for art,maske in enumerate([
        frei & (dorf|saum),
        ~erweitere(gesperrt,2) & saum,
        frei & np.isin(boden,[194,175,160,173]) & ~dorf &
        np.repeat(np.repeat((schlag[:,:,0]==120)&(schlag[:,:,3]>244),2,0),2,1)
    ]):
        j,i = np.nonzero(maske)
        zufall = np.random.default_rng(42+art)
        if art==0:
            anteil = np.where(dorf[j,i],.010,.00058)
        elif art==1:
            # Lücken in unregelmäßigen Gehölzreihen, dazwischen einzelne Solitäre.
            anteil = np.where(np.sin(i*.036)+np.sin(j*.068)+np.sin(i*.014+j*.029)>.93,.066,.0004)
        else:
            anteil = .00135
        for n in zufall.permutation(np.flatnonzero(zufall.random(j.size)<anteil)):
            z,x = int(j[n]),int(i[n])
            if not belegung[z,x]:
                setze(x,z,art)

    # Weicher Kontakt zum Boden, auch außerhalb der kleinen Schattenkaskade.
    dunst = Image.fromarray(haus.astype(np.uint8)*255)
    zeichne = ImageDraw.Draw(dunst)
    for pfad in sorted(FLUR.glob("*_*.bin")):
        for x,z,_ in np.fromfile(pfad,"<f4")[2601:].reshape(-1,3):
            i,j = int(x-X),int(z-Z)
            zeichne.ellipse((i-3,j-3,i+3,j+3),fill=188)
    for teile in gruppen.values():
        for art,teil in enumerate(teile):
            r = (3,1,1)[art]
            for t in teil:
                i,j = int(t[3]-X),int(t[11]-Z)
                zeichne.ellipse((i-r,j-r,i+r,j+r),fill=218 if art!=2 else 148)
    dunst = dunst.filter(ImageFilter.GaussianBlur(radius=1.6))
    dunst.resize((2000,3600),Image.Resampling.BOX).save(BASIS/"flurlicht.bin",format="PNG")

    with (BASIS/"flurholz.bin").open("wb") as f:
        f.write(struct.pack("<I",len(gruppen)))
        for (x,z),teile in sorted(gruppen.items()):
            ende = f.tell()+12+sum(4+len(t)*64 for t in teile)
            f.write(struct.pack("<iiI",x,z,ende))
            for t in teile:
                f.write(struct.pack("<I",len(t)))
                f.write(np.asarray(t,"<f4").tobytes())
            assert f.tell()==ende
    print("Kacheln, Obstbäume, Heckengruppen und Ballen", len(gruppen), *anzahl)


if __name__=="__main__":
    erzeuge()
