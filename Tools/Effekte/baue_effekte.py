"""Schreibt die Effekseer-Projekte (.efkproj) des Spiels. Alles in Metern, 60 Bilder je Sekunde.

  python -X utf8 Tools/Effekte/baue_effekte.py Tools/Effekte/quelle
Danach wandelt Tools/Effekte/baue.sh sie mit dem Effekseer-Programm um und legt sie als Godot-Ressource ab.
"""
import sys
from pathlib import Path

G = 9.81 / 3600          # Erdbeschleunigung in m je Bild²


def sp(w):
    """Wert oder Spanne -> Mitte, Größt-, Kleinstwert."""
    a, b = w if isinstance(w, tuple) else (w, w)
    return f"<Center>{(a + b) / 2:g}</Center><Max>{max(a, b):g}</Max><Min>{min(a, b):g}</Min>"


def xyz(x=0, y=0, z=0):
    return f"<X>{sp(x)}</X><Y>{sp(y)}</Y><Z>{sp(z)}</Z>"


def rgba(f):
    """Farbe mit Deckkraft. ("ton", Farbwinkel, Sättigung, Helligkeit, Deckkraft) würfelt nur die Helligkeit:
    einzeln gewürfelte Kanäle machen grauen Rauch bunt."""
    art = "<ColorSpace>0</ColorSpace>"
    if f[0] == "ton":
        f, art = f[1:], "<ColorSpace>1</ColorSpace>"
    return "".join(f"<{k}>{sp(w)}</{k}>" for k, w in zip("RGBA", f)) + art


def knoten(name, *, zahl=1, dauer=0.01, ab=0, leben=60, endlos=False, bild=None, misch=1, hell=1.0, folge=0, folge_start=0,
           ort=None, kugel=None, kreis=None, hinaus=None, tempo=None, weg=None, fall=0.0,
           gross=1.0, wachs=None, strich=None, dreh=(-180, 180), drehtempo=0.0, tafel=3,
           farbe=None, verlauf=None, ein=0, aus=0, teil=None, mitlauf=False, sanft=0.0, kinder=""):
    """Ein Partikelknoten. misch: 1 deckend überblendet, 2 leuchtend addiert. tafel: 3 zur Kamera gedreht,
    4 längs der Flugrichtung, 2 fest im Raum. sanft: auf dieser Strecke vor Boden und Wänden ausblenden,
    ebenso dicht vor der Kamera."""
    t = [f"<Name>{name}</Name>"]
    bindung = 2 if mitlauf else 1
    anzahl = "<Infinite>True</Infinite>" if endlos else f"<Value>{zahl}</Value>"
    t.append(f"<CommonValues><MaxGeneration>{anzahl}</MaxGeneration><LocationEffectType>{bindung}</LocationEffectType>"
             f"<RotationEffectType>{bindung}</RotationEffectType><ScaleEffectType>{bindung}</ScaleEffectType>"
             f"<Life>{sp(leben)}</Life><GenerationTime>{sp(dauer)}</GenerationTime>"
             f"<GenerationTimeOffset>{sp(ab)}</GenerationTimeOffset></CommonValues>")
    if weg:                                             # gebremster Flug: schnell los, langsam aus
        t.append(f"<LocationValues><Type>2</Type><Easing><Start>{xyz(*(ort or (0, 0, 0)))}</Start><End>{xyz(*weg)}</End>"
                 "<StartSpeed>30</StartSpeed><EndSpeed>-30</EndSpeed></Easing></LocationValues>")
    elif tempo or ort or hinaus:
        v = tempo or (0, hinaus or 0, 0)
        t.append(f"<LocationValues><Type>1</Type><PVA><Location>{xyz(*(ort or (0, 0, 0)))}</Location>"
                 f"<Velocity>{xyz(*v)}</Velocity></PVA></LocationValues>")
    if fall:
        t.append(f"<LocationAbsValues><Type>1</Type><Gravity><Gravity><X>0</X><Y>{-fall * G:.6f}</Y><Z>0</Z></Gravity></Gravity></LocationAbsValues>")
    if kugel:                                           # (Radius, Neigung X, Drehung Y): lokale y-Achse zeigt nach außen
        t.append(f"<GenerationLocationValues><Type>1</Type><EffectsRotation>True</EffectsRotation><Sphere><Radius>{sp(kugel[0])}</Radius>"
                 f"<RotationX>{sp(kugel[1])}</RotationX><RotationY>{sp(kugel[2])}</RotationY></Sphere></GenerationLocationValues>")
    if kreis:
        t.append(f"<GenerationLocationValues><Type>3</Type><EffectsRotation>True</EffectsRotation><Circle><Division>{kreis[1]}</Division>"
                 f"<Radius>{sp(kreis[0])}</Radius><AngleStart>{sp(0)}</AngleStart><AngleEnd>{sp(360)}</AngleEnd><Type>1</Type></Circle></GenerationLocationValues>")
    if tafel == 2:
        t.append("<RotationValues><Type>0</Type><Fixed><Rotation><X>90</X><Y>0</Y><Z>0</Z></Rotation></Fixed></RotationValues>")
    elif tafel == 3:
        t.append(f"<RotationValues><Type>1</Type><PVA><Rotation>{xyz(0, 0, dreh)}</Rotation><Velocity>{xyz(0, 0, drehtempo)}</Velocity></PVA></RotationValues>")
    if strich:
        t.append(f"<ScalingValues><Type>1</Type><PVA><Scale>{xyz(strich[0], strich[1], 1)}</Scale></PVA></ScalingValues>")
    elif wachs is not None:
        t.append(f"<ScalingValues><Type>4</Type><SingleEasing><Start>{sp(gross)}</Start><End>{sp(wachs)}</End>"
                 "<StartSpeed>20</StartSpeed><EndSpeed>-20</EndSpeed></SingleEasing></ScalingValues>")
    else:
        t.append(f"<ScalingValues><Type>3</Type><SinglePVA><Scale>{sp(gross)}</Scale></SinglePVA></ScalingValues>")
    if bild:
        r = [f"<ColorTexture>{bild}</ColorTexture><AlphaBlend>{misch}</AlphaBlend><EmissiveScaling>{hell:g}</EmissiveScaling>"
             "<ZWrite>False</ZWrite><ZTest>True</ZTest><Wrap>1</Wrap>"]
        if ein:
            r.append(f"<FadeInType>1</FadeInType><FadeIn><Frame>{ein}</Frame></FadeIn>")
        if aus:
            r.append(f"<FadeOutType>1</FadeOutType><FadeOut><Frame>{aus}</Frame></FadeOut>")
        if folge:                                       # Bildfolge 8 x 8, weich überblendet
            r.append("<UV>2</UV><UVAnimation><AnimationParams><Start><X>0</X><Y>0</Y></Start><Size><X>128</X><Y>128</Y></Size>"
                     f"<FrameLength><Value>{folge}</Value></FrameLength><FrameCountX>8</FrameCountX><FrameCountY>8</FrameCountY>"
                     f"<LoopType>{1 if endlos else 0}</LoopType><StartSheet>{sp(folge_start)}</StartSheet></AnimationParams>"
                     "<FlipbookInterpolationType>1</FlipbookInterpolationType></UVAnimation>")
        elif teil is not None:                          # eins der vier Splitterbilder
            r.append(f"<UV>1</UV><UVFixed><Start><X>{teil % 2 * 64}</X><Y>{teil // 2 * 64}</Y></Start><Size><X>64</X><Y>64</Y></Size></UVFixed>")
        t.append("<RendererCommonValues>" + "".join(r) + "</RendererCommonValues>")
        if sanft:
            t.append(f"<AdvancedRendererCommonValuesValues><SoftParticleParams><Enabled>True</Enabled><Distance>{sanft}</Distance>"
                     f"<DistanceNear>{min(2.0, sanft * 2.5):g}</DistanceNear><DistanceNearOffset>{min(0.6, sanft):g}</DistanceNearOffset>"
                     "</SoftParticleParams></AdvancedRendererCommonValuesValues>")
        if verlauf:
            f = (f"<ColorAll><Type>2</Type><Easing><Start>{rgba(verlauf[0])}</Start><End>{rgba(verlauf[1])}</End>"
                 "<StartSpeed>0</StartSpeed><EndSpeed>0</EndSpeed></Easing></ColorAll>")
        else:
            f = f"<ColorAll><Type>1</Type><Random>{rgba(farbe or (255, 255, 255, 255))}</Random></ColorAll>"
        t.append(f"<DrawingValues><Type>2</Type>{f}<Sprite><Billboard>{tafel}</Billboard></Sprite></DrawingValues>")
    else:
        t.append("<IsRendered>False</IsRendered><DrawingValues><Type>0</Type></DrawingValues>")
    return f"<Node>{''.join(t)}<Children>{kinder}</Children></Node>"


def projekt(name, laenge, *teile):
    return name, ("<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<EffekseerProject><Root><Name>Root</Name><Children>"
                  + "".join(teile) + "</Children></Root><ToolVersion>1.80.5</ToolVersion><Version>3</Version>"
                  f"<StartFrame>0</StartFrame><EndFrame>{laenge}</EndFrame><IsLoop>False</IsLoop></EffekseerProject>\n")


def grau(a, b, deckung):
    return "ton", 0, 0, (a, b), deckung


def erde(a, b, deckung):
    return "ton", 24, 54, (a, b), deckung


def wasser(a, b, deckung):
    return "ton", 146, 16, (a, b), deckung


GLUEH = ((255, 176, 82, 255), (255, 58, 6, 0))


def alle():
    # Ein Wagen geht hoch: Blitz, Feuerball, Druckwelle am Boden, Funken, Trümmer, schwarze Rauchsäule.
    yield projekt("explosion", 150,
        knoten("Blitz", leben=6, bild="glimmen.png", misch=2, hell=2.2, gross=8.0, wachs=13.0, aus=5, farbe=(255, 214, 150, 255)),
        knoten("Kern", sanft=0.7, zahl=5, dauer=.4, leben=(60, 66), bild="feuerball.png", hell=1.7, folge=1, ort=((-.8, .8), (.4, 1.2), (-.8, .8)),
               weg=((-2.6, 2.6), (1.0, 3.4), (-2.6, 2.6)), gross=(3.0, 4.2), wachs=(5.6, 7.6), dreh=(-180, 180), aus=12),
        knoten("Pilz", sanft=0.7, zahl=7, dauer=2.2, ab=2, leben=(110, 127), bild="feuerball.png", hell=1.7, folge=2, ort=((-.7, .7), (.8, 1.6), (-.7, .7)),
               weg=((-1.7, 1.9), (4.6, 8.6), (-1.7, 1.7)), gross=(2.8, 3.8), wachs=(6.0, 8.4), dreh=(-40, 40), drehtempo=(-.3, .3), aus=14),
        knoten("Glut", zahl=4, leben=26, bild="glimmen.png", misch=2, hell=1.5, ort=((-.6, .6), (.6, 1.8), (-.6, .6)),
               gross=3.2, wachs=5.5, verlauf=((255, 150, 60, 150), (180, 40, 6, 0))),
        knoten("Funken", zahl=64, dauer=.02, leben=(30, 78), bild="strich.png", misch=2, hell=1.9, tafel=4, kugel=(.3, (0, 82), (0, 360)),
               hinaus=(.10, .34), fall=1.0, strich=((.035, .07), (.35, .9)), verlauf=GLUEH),
        *[knoten(f"Truemmer{i}", zahl=7, dauer=.02, leben=(70, 115), bild="splitter.png", teil=i, kugel=(.4, (0, 62), (0, 360)), hinaus=(.10, .26), fall=1.0,
                 gross=(.07, .30), drehtempo=(-14, 14), aus=12, farbe=grau(28, 66, 255)) for i in range(4)])

    # Staub, Druckwelle und Rauchsäule liegen getrennt: das Spiel dunkelt sie nachts ab, das Feuer nicht.
    yield projekt("explosion_staub", 470,
        knoten("Druckwelle", leben=20, bild="druckring.png", misch=2, tafel=2, ort=(0, .15, 0), gross=1.0, wachs=30.0, aus=18, farbe=(220, 200, 170, 110)),
        knoten("Bodenstaub", sanft=0.9, zahl=24, dauer=.05, leben=(85, 140), hell=1.9, bild="staub.png", folge=2, kugel=((.5, 1.1), (76, 88), (0, 360)),
               weg=(0, (4.5, 10.5), 0), gross=(1.4, 2.2), wachs=(4.0, 6.4), dreh=(-180, 180), ein=3, aus=60, farbe=erde(118, 158, (150, 215))),
        knoten("Saeule", sanft=0.9, zahl=20, dauer=10, ab=10, leben=(215, 255), hell=1.35, bild="rauch.png", folge=4, ort=((-.8, .8), (.8, 1.8), (-.8, .8)),
               weg=((.8, 5.4), (8.0, 16.0), (-1.8, 2.4)), gross=(2.2, 3.2), wachs=(6.4, 10.0), dreh=(-60, 60), drehtempo=(-.25, .25), ein=14, aus=90,
               farbe=grau(48, 86, (160, 215))))

    # Motorbrand, läuft bis er gestoppt wird.
    yield projekt("motorbrand", 240,
        knoten("Flammen", sanft=0.14, endlos=True, dauer=7, leben=(44, 62), bild="flamme.png", hell=2.2, folge=1, folge_start=(0, 63), mitlauf=True,
               ort=((-.34, .34), (.28, .50), (-.20, .20)), tempo=(0, (.004, .010), 0), gross=(.85, 1.35), wachs=(.7, 1.5), dreh=(-9, 9), ein=8, aus=18),
        knoten("Schein", endlos=True, dauer=9, leben=20, bild="glimmen.png", misch=2, hell=1.2, mitlauf=True, ort=((-.15, .15), (.3, .6), (-.1, .1)),
               gross=(1.5, 2.3), farbe=(255, 120, 34, (34, 62)), ein=8, aus=10),
        knoten("Flug", endlos=True, dauer=5, leben=(36, 84), bild="strich.png", misch=2, hell=1.8, tafel=4, ort=((-.35, .35), .5, (-.25, .25)),
               tempo=((-.008, .014), (.018, .05), (-.01, .01)), strich=((.014, .03), (.05, .12)), verlauf=GLUEH))

    # Rußiger Rauch über dem Motorbrand, nachts abgedunkelt.
    yield projekt("brandrauch", 240,
        knoten("Russ", sanft=0.4, endlos=True, dauer=8, leben=(120, 175), hell=1.3, bild="rauch.png", folge=3, ort=((-.25, .25), (.65, .95), (-.2, .2)),
               weg=((.5, 2.4), (4.5, 7.5), (-.8, 1.0)), gross=(.6, 1.0), wachs=(2.2, 3.6), dreh=(-180, 180), ein=7, aus=80, farbe=grau(44, 80, (140, 195))))

    # Zerschossener Motor: heller Dampf und dünner Rauch ohne Feuer.
    yield projekt("qualm", 240,
        knoten("Qualm", sanft=0.3, endlos=True, dauer=6, leben=(110, 165), hell=1.5, bild="rauch.png", folge=3, ort=((-.22, .22), (0, .12), (-.2, .2)),
               weg=((.3, 1.7), (2.6, 4.6), (-.6, .8)), gross=(.35, .55), wachs=(1.4, 2.5), ein=10, aus=80, farbe=grau(118, 168, (90, 140))))

    # Rauchspur einer Rakete: jeder Ballen bleibt stehen, wo er entstand.
    yield projekt("raketenspur", 240,
        knoten("Spur", sanft=0.3, endlos=True, dauer=1, leben=(70, 110), hell=1.6, bild="rauch.png", folge=1, folge_start=(0, 40), ort=((-.04, .04), (-.04, .04), (-.04, .04)),
               weg=((-.1, .3), (.1, .5), (-.2, .2)), gross=(.16, .26), wachs=(.8, 1.4), dreh=(-180, 180), ein=2, aus=60, farbe=grau(165, 205, (110, 165))))

    # Kugel auf Blech.
    yield projekt("treffer_blech", 50,
        knoten("Aufblitzen", leben=4, bild="glimmen.png", misch=2, hell=3.0, gross=.34, wachs=.16, farbe=(255, 222, 160, 255)),
        knoten("Funken", zahl=15, leben=(9, 30), bild="strich.png", misch=2, hell=2.0, tafel=4, kugel=(.01, (0, 66), (0, 360)), hinaus=(.05, .17), fall=1.0,
               strich=((.009, .018), (.10, .32)), verlauf=GLUEH),
        knoten("Dunst", zahl=2, leben=(22, 34), hell=1.6, bild="staub.png", folge=1, folge_start=14, weg=((-.06, .06), (.10, .26), (-.06, .06)), gross=.10, wachs=(.30, .46), aus=20, farbe=grau(96, 120, 52)))

    # Kugel auf Putz, Stein oder Asphalt.
    yield projekt("treffer_stein", 90,
        knoten("Staub", sanft=0.16, zahl=5, leben=(36, 66), hell=1.8, bild="staub.png", folge=1, folge_start=(0, 8), weg=((-.16, .16), (.20, .62), (-.16, .16)), gross=(.12, .2), wachs=(.5, .95), aus=34,
               farbe=erde(168, 205, (150, 220))),
        knoten("Nachhall", sanft=0.2, zahl=2, ab=3, leben=(70, 86), hell=1.8, bild="staub.png", folge=2, weg=((-.1, .1), (.3, .5), (-.1, .1)), gross=.3, wachs=(.9, 1.3), ein=6, aus=50, farbe=erde(170, 195, 90)),
        *[knoten(f"Brocken{i}", zahl=3, leben=(22, 44), bild="splitter.png", teil=i, kugel=(.01, (0, 58), (0, 360)), hinaus=(.03, .095), fall=1.0, gross=(.012, .042), drehtempo=(-16, 16), aus=5,
                 farbe=erde(120, 180, 255)) for i in range(4)])

    # Mündungsfeuer: +y zeigt aus dem Lauf.
    yield projekt("muendung", 40,
        knoten("Stern", leben=3, bild="muendung.png", misch=2, hell=3.0, ort=(0, .07, 0), gross=(.24, .34)),
        knoten("Zunge", zahl=2, leben=3, bild="strich.png", misch=2, hell=1.8, tafel=4, tempo=((-.006, .006), (.05, .09), (-.006, .006)), strich=((.06, .10), (.26, .44)), farbe=(255, 190, 96, 255)),
        knoten("Koerner", zahl=5, leben=(5, 11), bild="strich.png", misch=2, hell=1.8, tafel=4, kugel=(.01, (0, 20), (0, 360)), hinaus=(.06, .14), strich=(.007, (.05, .12)), verlauf=GLUEH),
        knoten("Pulverrauch", sanft=0.05, zahl=2, leben=(24, 36), hell=1.5, bild="staub.png", folge=1, folge_start=10, weg=((-.05, .05), (.22, .5), (-.05, .05)), gross=.10, wachs=(.34, .55), aus=22, farbe=grau(190, 215, 54)))

    # Sprung oder Sturz ins Wasser: Krone, Tropfen, Gischt, Ring.
    yield projekt("gischt", 110,
        knoten("Krone", sanft=0.12, zahl=46, dauer=.06, leben=(26, 46), hell=2.3, bild="staub.png", folge=1, folge_start=(0, 10), kugel=((.15, .35), (8, 40), (0, 360)), hinaus=(.04, .115), fall=.95, gross=(.18, .36), aus=16,
               farbe=wasser(232, 255, (70, 135))),
        knoten("Tropfen", zahl=150, dauer=.10, leben=(30, 58), hell=2.0, bild="tropfen.png", kugel=(.2, (4, 52), (0, 360)), hinaus=(.05, .12), fall=1.0, gross=(.014, .050), aus=6, farbe=wasser(240, 255, (160, 230))),
        knoten("Schleier", sanft=0.3, zahl=6, ab=4, leben=(56, 88), hell=2.2, bild="staub.png", folge=2, weg=((-.9, .9), (.5, 1.2), (-.9, .9)), gross=(.5, .8), wachs=(1.5, 2.3), ein=6, aus=50, farbe=(232, 240, 246, 62)),
        knoten("Ring", zahl=3, dauer=13, leben=66, bild="druckring.png", tafel=2, ort=(0, .03, 0), gross=.5, wachs=(3.4, 4.4), ein=3, aus=54, farbe=(236, 244, 250, 120)))


if __name__ == "__main__":
    ziel = Path(sys.argv[1])
    for name, text in alle():
        (ziel / f"{name}.efkproj").write_text(text, encoding="utf-8")
        print(name, len(text))
