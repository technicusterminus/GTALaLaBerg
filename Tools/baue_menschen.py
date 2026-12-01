# Baut die Menschen der Stadt in Blender mit MPFB (MakeHuman Plugin for Blender, Assets CC0)
# und legt je Person ein GLB in Tools/Modelle/Menschen ab: Koerper nach Geschlecht, Alter,
# Gewicht, Muskeln, Groesse und Herkunft, dazu Haut, Augen, Brauen, Wimpern, Frisur,
# Kleidung und Schuhe aus dem MakeHuman-System-Assetpaket, ein Spiel-Rig (game_engine,
# 53 Knochen). Fuer die Grafik im Laptop: Low-Poly-Koerper (Proxy) statt Basismesh und
# Texturen auf hoechstens 1024 Pixel.
#
#   "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/baue_menschen.py -- [name ...]
#
# Voraussetzung: MPFB 2.0.18 in Blender installiert, makehuman_system_assets_cc0 in dessen
# Benutzerdatenordner entpackt (siehe Tools/Modelle/Menschen/QUELLE.md).
import math
import os
import sys

import bpy

from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.locationservice import LocationService
from bl_ext.user_default.mpfb.services.exportservice import ExportService

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Modelle", "Menschen")
DATEN = LocationService.get_user_data()
MAX_TEXTUR = 1024


def asset(*teile):
    return os.path.join(DATEN, *teile)


# Name: Koerper (MakeHuman-Makros 0..1), Proxy, Haut, Frisur, Brauen, Kleidung, Schuhe, Hut.
# Herkunft vor allem mitteleuropaeisch, wie in Landsberg; Kleidung aus dem Paket.
MENSCHEN = {
    "Mann_jung": dict(m=dict(gender=1.0, age=0.45, weight=0.5, muscle=0.55, height=0.55),
                      proxy="male_generic", haut="young_caucasian_male", haar="short02",
                      brauen="eyebrow001", kleidung=["male_casualsuit01"], schuhe="shoes01"),
    "Mann_mittel": dict(m=dict(gender=1.0, age=0.62, weight=0.65, muscle=0.5, height=0.5),
                        proxy="male_generic", haut="middleage_caucasian_male", haar="short04",
                        brauen="eyebrow003", kleidung=["male_casualsuit04"], schuhe="shoes02", shirt=(0.12, 0.20, 0.42)),
    "Mann_kraeftig": dict(m=dict(gender=1.0, age=0.58, weight=0.95, muscle=0.4, height=0.48),
                          proxy="male_generic", haut="middleage_caucasian_male", haar="short01",
                          brauen="eyebrow005", kleidung=["male_casualsuit02"], schuhe="shoes03", shirt=(0.22, 0.23, 0.25)),
    "Mann_anzug": dict(m=dict(gender=1.0, age=0.55, weight=0.45, muscle=0.5, height=0.62),
                       proxy="male_generic", haut="young_caucasian_male2", haar="short03",
                       brauen="eyebrow002", kleidung=["male_elegantsuit01"], schuhe="shoes04"),
    "Senior": dict(m=dict(gender=1.0, age=0.92, weight=0.6, muscle=0.3, height=0.42),
                   proxy="male_generic", haut="old_caucasian_male", haar="short04",
                   brauen="eyebrow007", kleidung=["male_casualsuit06"], schuhe="shoes02", hut="fedora01"),
    "Arbeiter": dict(m=dict(gender=1.0, age=0.5, weight=0.6, muscle=0.7, height=0.55),
                     proxy="male_generic", haut="young_caucasian_male", haar="short01",
                     brauen="eyebrow004", kleidung=["male_worksuit01"], schuhe="shoes03"),
    "Mann_afrikanisch": dict(m=dict(gender=1.0, age=0.5, weight=0.5, muscle=0.6, height=0.6,
                                    race=dict(african=0.9, caucasian=0.1, asian=0.0)),
                             proxy="male_generic", haut="young_african_male", haar="afro01",
                             brauen="eyebrow006", kleidung=["male_casualsuit03"], schuhe="shoes01"),
    "Frau_jung": dict(m=dict(gender=0.0, age=0.42, weight=0.45, muscle=0.45, height=0.5, cupsize=0.55),
                      proxy="female_generic", haut="young_caucasian_female", haar="ponytail01",
                      brauen="eyebrow010", kleidung=["female_casualsuit01"], schuhe="shoes05", shirt=(0.12, 0.42, 0.30)),
    "Frau_mittel": dict(m=dict(gender=0.0, age=0.6, weight=0.6, muscle=0.4, height=0.45, cupsize=0.6),
                        proxy="female_generic", haut="middleage_caucasian_female", haar="bob02",
                        brauen="eyebrow011", kleidung=["female_casualsuit02"], schuhe="shoes06", shirt=(0.45, 0.10, 0.14)),
    "Frau_elegant": dict(m=dict(gender=0.0, age=0.5, weight=0.4, muscle=0.45, height=0.58, cupsize=0.5),
                         proxy="female_generic", haut="young_caucasian_female2", haar="long01",
                         brauen="eyebrow009", kleidung=["female_elegantsuit01"], schuhe="shoes05"),
    "Frau_sport": dict(m=dict(gender=0.0, age=0.38, weight=0.42, muscle=0.6, height=0.55, cupsize=0.45),
                       proxy="female_generic", haut="young_asian_female", haar="braid01",
                       brauen="eyebrow012", kleidung=["female_sportsuit01"], schuhe="shoes01"),
    "Seniorin": dict(m=dict(gender=0.0, age=0.9, weight=0.68, muscle=0.3, height=0.38, cupsize=0.6),
                     proxy="female_generic", haut="old_caucasian_female", haar="bob01",
                     brauen="eyebrow008", kleidung=["female_casualsuit02"], schuhe="shoes06", shirt=(0.55, 0.50, 0.68)),
    "Punk": dict(m=dict(gender=1.0, age=0.4, weight=0.4, muscle=0.5, height=0.55),
                 proxy="male_generic", haut="young_caucasian_male2", haar=None, iro=(0.15, 0.85, 0.2),
                 brauen="eyebrow006", kleidung=["male_casualsuit05"], schuhe="shoes03", leder=True),
    "Punkerin": dict(m=dict(gender=0.0, age=0.38, weight=0.4, muscle=0.45, height=0.5, cupsize=0.45),
                     proxy="female_generic", haut="young_caucasian_female", haar=None, iro=(0.95, 0.15, 0.6),
                     brauen="eyebrow012", kleidung=["female_casualsuit01"], schuhe="shoes03", shirt=(0.06, 0.06, 0.07)),
    "Frau_strasse": dict(m=dict(gender=0.0, age=0.42, weight=0.42, muscle=0.4, height=0.56, cupsize=0.75),
                         proxy="female_generic", haut="young_caucasian_female2", haar="long01",
                         brauen="eyebrow009", kleidung=["female_casualsuit02"], schuhe="shoes03", shirt=(0.45, 0.02, 0.06)),
    "Frau_strasse2": dict(m=dict(gender=0.0, age=0.48, weight=0.5, muscle=0.4, height=0.5, cupsize=0.7),
                          proxy="female_generic", haut="middleage_caucasian_female", haar="bob01",
                          brauen="eyebrow011", kleidung=["female_sportsuit01"], schuhe="shoes03"),
    "Rollstuhlfahrer": dict(m=dict(gender=1.0, age=0.6, weight=0.6, muscle=0.4, height=0.5),
                            proxy="male_generic", haut="middleage_caucasian_male", haar="short03",
                            brauen="eyebrow003", kleidung=["male_casualsuit03"], schuhe="shoes04"),
    "Kind": dict(m=dict(gender=0.5, age=0.12, weight=0.45, muscle=0.4, height=0.5),
                 proxy="proxy741", haut="young_caucasian_male", haar="short02",
                 brauen="eyebrow001", kleidung=["male_casualsuit05"], schuhe="shoes01"),
}


def mhclo(art, name):
    return asset(art, name, name + ".mhclo")


def mhmat(art, name):
    return asset(art, name, name + ".mhmat")


def baue(name, d):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    makros = dict(gender=0.5, age=0.5, muscle=0.5, weight=0.5, proportions=0.5, height=0.5,
                  cupsize=0.5, firmness=0.5, race=dict(asian=0.05, caucasian=0.9, african=0.05))
    makros.update(d["m"])
    mensch = HumanService.create_human(macro_detail_dict=makros, feet_on_ground=True)
    HumanService.add_builtin_rig(mensch, "game_engine")
    HumanService.add_mhclo_asset(asset("proxymeshes", d["proxy"], d["proxy"] + ".proxy"), mensch,
                                 asset_type="Proxymeshes", subdiv_levels=0, material_type="GAMEENGINE")
    HumanService.set_character_skin(mhmat("skins", d["haut"]), mensch, skin_type="GAMEENGINE")
    teile = [("eyes", asset("eyes", "low-poly", "low-poly.mhclo")),
             ("Eyebrows", mhclo("eyebrows", d["brauen"])),
             ("Eyelashes", mhclo("eyelashes", "eyelashes01")),
             # Zaehne und Zunge: ohne sie sieht man beim Sprechen in einen leeren Mund.
             ("Teeth", mhclo("teeth", "teeth_base")),
             ("Tongue", mhclo("tongue", "tongue01"))]
    if d.get("haar"):
        teile.append(("Hair", mhclo("hair", d["haar"])))
    for art, datei in teile:
        HumanService.add_mhclo_asset(datei, mensch, asset_type=art.capitalize() if art == "eyes" else art,
                                     subdiv_levels=0, material_type="GAMEENGINE")
    for k in d["kleidung"] + [d["schuhe"]] + ([d["hut"]] if d.get("hut") else []):
        HumanService.add_mhclo_asset(mhclo("clothes", k), mensch, asset_type="Clothes",
                                     subdiv_levels=0, material_type="GAMEENGINE")
    kleidung_bearbeiten(name, d)
    augenfarbe(name, d)
    mimik(mensch, d)
    if d.get("hut"):
        unter_hut()
    if d.get("iro"):
        iro(mensch, d["iro"])
    return mensch


LOGO_KLEIDUNG = {"male_casualsuit02", "male_casualsuit04", "male_casualsuit06", "female_casualsuit01",
                 "female_casualsuit02"}


def kleidung_bearbeiten(name, d):
    """MakeHuman-Logo vom Shirt, Shirt umfaerben, Jacke zu Leder (Tools/kleidertexturen.py)."""
    import subprocess
    werkzeug = os.path.join(os.path.dirname(os.path.abspath(__file__)), "kleidertexturen.py")
    ordner = os.path.join(ZIEL, "_texturen")
    os.makedirs(ordner, exist_ok=True)
    for bild in list(bpy.data.images):
        pfad = bpy.path.abspath(bild.filepath)
        for k in d["kleidung"]:
            if not os.path.basename(pfad).startswith(k + "_diffuse"):
                continue
            if not (k in LOGO_KLEIDUNG or d.get("leder") or d.get("shirt")):
                continue
            neu = os.path.join(ordner, "%s_%s.png" % (name, k))
            # Bildbearbeitung im System-Python (Blender bringt kein PIL mit).
            befehl = [os.environ.get("LALABERG_PYTHON", "python"), werkzeug, pfad, neu]
            if k in LOGO_KLEIDUNG:
                befehl.append("--logo")
            if d.get("shirt"):
                befehl += ["--shirt", ",".join(str(x) for x in d["shirt"])]
            if d.get("leder"):
                befehl.append("--leder")
            subprocess.run(befehl, check=True)
            bild.filepath = neu
            bild.reload()
            print("LALABERG_MENSCH Textur", name, k)


# Augenfarben wie in Oberbayern: viel Blau und Grau, dazu Gruen, Hell- und Dunkelbraun.
# Fest je Name (gleicher Bau, gleiches Gesicht); dunkle Haut bekommt braune Augen.
AUGEN = ["blue"] * 6 + ["grey"] * 3 + ["bluegreen"] * 2 + ["green"] * 2 + ["brownlight"] * 3 + ["brown"] * 4


def augenfarbe(name, d):
    import zlib
    farbe = d.get("augen")
    if not farbe:
        teile = d.get("haut", "").split("_")          # "caucasian" enthaelt "asian"!
        dunkel = "african" in teile or "asian" in teile
        farbe = "brown" if dunkel else AUGEN[zlib.crc32(name.encode()) % len(AUGEN)]
    pfad = asset("eyes", "materials", farbe + "_eye.png")
    if not os.path.exists(pfad):
        return
    bild = bpy.data.images.load(pfad, check_existing=True)
    getauscht = []
    for ob in bpy.data.objects:
        if ob.type != "MESH" or "low-poly" not in ob.name:
            continue
        for slot in ob.material_slots:
            if slot.material and slot.material.use_nodes:
                for n in slot.material.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image and "_eye" in n.image.name.lower():
                        alt = n.image.name
                        n.image = bild
                        getauscht.append(alt)
    print("LALABERG_MENSCH Augen", name, farbe, getauscht)


def unter_hut():
    """Haar unter dem Hut wegnehmen: was hoeher als die Krempe liegt und innerhalb des Huts,
    stuende sonst durch den Filz. Nach mimik(), dort sind die Ecken schon nummeriert."""
    import bmesh
    from mathutils import Vector
    hut = next((o for o in bpy.data.objects if o.type == "MESH" and "fedora" in o.name.lower()), None)
    haar = [o for o in bpy.data.objects if o.type == "MESH" and any(
        h in o.name.lower() for h in ("short", "bob", "long", "afro", "braid", "ponytail"))]
    if hut is None:
        return
    pts = [hut.matrix_world @ v.co for v in hut.data.vertices]
    krempe = min(p.z for p in pts)
    mitte = sum(pts, Vector()) / len(pts)
    for ob in haar:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        weg = [v for v in bm.verts if (ob.matrix_world @ v.co).z > krempe + 0.012]
        bmesh.ops.delete(bm, geom=weg, context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
        print("LALABERG_MENSCH Haar unter Hut", ob.name, len(weg), "Ecken weg")


def iro(mensch, farbe):
    """Irokese: eine Reihe flacher Stacheln vom Stirnansatz bis in den Nacken, am Kopfknochen."""
    import bmesh
    from mathutils import Vector
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    kb = rig.data.bones["head"]
    a = rig.matrix_world @ kb.head_local
    b = rig.matrix_world @ kb.tail_local
    oben = (b - a).normalized()
    laenge = (b - a).length
    vorn = Vector((0, -1, 0))
    vorn = (vorn - oben * vorn.dot(oben)).normalized()
    seite = oben.cross(vorn).normalized()
    mitte = a + oben * laenge * 0.55
    r = laenge * 0.56
    bm = bmesh.new()
    zahl = 11
    for k in range(zahl):
        t = k / (zahl - 1)
        w = math.radians(-55 + t * 165)          # von vorn-oben ueber den Scheitel nach hinten-unten
        richtung = (oben * math.cos(w) + (-vorn) * math.sin(w)).normalized()
        quer = richtung.cross(seite).normalized()
        fuss = mitte + richtung * r * 0.92
        hoch = laenge * (0.85 + 0.45 * math.sin(math.pi * min(1.0, t * 1.15)))
        spitze = fuss + richtung * hoch + quer * laenge * 0.06
        br, di = laenge * 0.22, laenge * 0.06
        v = [bm.verts.new(fuss + quer * br + seite * di), bm.verts.new(fuss - quer * br + seite * di),
             bm.verts.new(fuss - quer * br - seite * di), bm.verts.new(fuss + quer * br - seite * di),
             bm.verts.new(spitze)]
        for f in ((0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)):
            bm.faces.new([v[i] for i in f])
    me = bpy.data.meshes.new("Iro")
    bm.to_mesh(me)
    bm.free()
    mat = bpy.data.materials.new("Iro")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*farbe, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.55
    me.materials.append(mat)
    ob = bpy.data.objects.new("Human.iro", me)
    bpy.context.collection.objects.link(ob)
    gruppe = ob.vertex_groups.new(name="head")
    gruppe.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    ob.parent = rig
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig


def exportiere(name, mensch):
    ExportService.bake_modifiers_remove_helpers(mensch, bake_masks=True, bake_subdiv=False,
                                                remove_helpers=True, also_proxy=True)
    mimik_setzen()
    # Mit Proxy ist das Basismesh nur Vorlage: der Low-Poly-Koerper traegt Haut und Gewichte.
    hat_proxy = any(o.type == "MESH" and o != mensch and o.name.lower().find("proxy") >= 0 or
                    (o.type == "MESH" and "generic" in o.name.lower()) for o in bpy.data.objects)
    if hat_proxy:
        bpy.data.objects.remove(mensch, do_unlink=True)
    # Einheitliche Namen: die Animationsbibliothek (uebertrage_animationen.py) spricht "Rig" an.
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.name = "Rig"
            o.data.name = "Rig"
    # Texturen verkleinern: die Pakettexturen haben bis zu 4096 Pixel.
    for bild in bpy.data.images:
        if bild.size[0] > MAX_TEXTUR or bild.size[1] > MAX_TEXTUR:
            f = MAX_TEXTUR / max(bild.size[0], bild.size[1])
            bild.scale(max(1, int(bild.size[0] * f)), max(1, int(bild.size[1] * f)))
    os.makedirs(ZIEL, exist_ok=True)
    ziel = os.path.join(ZIEL, name + ".glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=ziel, export_format="GLB", use_selection=False,
                              export_animations=False, export_skins=True, export_morph=True, export_morph_normal=False,
                              export_image_format="JPEG", export_jpeg_quality=88)
    zahl = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("LALABERG_MENSCH %s %d Flaechen %s" % (name, zahl,
          [(o.name, len(o.data.polygons)) for o in bpy.data.objects if o.type == "MESH"]))


# --- Mimik ------------------------------------------------------------------------
# Gesichtsformen aus den 34 MakeHuman-Ausdruckseinheiten (in MPFB enthalten, CC0), je Person
# gemischt und auf Koerper-Proxy, Brauen und Wimpern uebertragen (MHCLO-Zuordnung wie
# FaceService.interpolate_targets, aber mit eigenen Namen). Godot steuert sie ueber
# figur.gd (blinzeln, Gefuehle, Mundbewegung beim Sprechen).
MIMIK = {
    "Mimik_Blinzeln": {"eye-left-closure": 1.0, "eye-right-closure": 1.0},
    "Mimik_MundAuf": {"mouth-open": 1.0},
    "Mimik_Laecheln": {"mouth-corner-puller": 0.65},
    "Mimik_Lachen": {"mouth-corner-puller": 1.0, "eye-left-slit": 0.35, "eye-right-slit": 0.35, "mouth-open": 0.25},
    "Mimik_Angst": {"eyebrows-left-inner-up": 1.0, "eyebrows-right-inner-up": 1.0, "eye-left-opened-up": 0.8,
                    "eye-right-opened-up": 0.8, "mouth-open": 0.35, "mouth-retraction": 0.45},
    "Mimik_Wut": {"eyebrows-left-down": 1.0, "eyebrows-right-down": 1.0, "mouth-compression": 0.6,
                  "nose-left-elevation": 0.35, "nose-right-elevation": 0.35},
    "Mimik_Traurig": {"eyebrows-left-inner-up": 0.75, "eyebrows-right-inner-up": 0.75, "mouth-depression": 0.85},
    "Mimik_Staunen": {"eyebrows-left-up": 1.0, "eyebrows-right-up": 1.0, "eye-left-opened-up": 1.0,
                      "eye-right-opened-up": 1.0, "mouth-open": 0.55},
    "Mimik_LippenO": {"mouth-pursing": 0.8, "mouth-open": 0.3, "mouth-protusion": 0.4},
    "Mimik_LippenE": {"mouth-retraction": 0.65, "mouth-open": 0.3},
    "Mimik_LippenM": {"mouth-compression": 0.75},
}


MIMIK_VERSATZ = {}   # Objektname -> Form -> {Eckennummer vor dem Export: Verschiebung}


def mimik(mensch, d):
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    from bl_ext.user_default.mpfb.services.clothesservice import ClothesService
    from bl_ext.user_default.mpfb.services.objectservice import ObjectService
    from bl_ext.user_default.mpfb.entities.clothes.mhclo import Mhclo
    herkunft = "african" if "african" in d.get("haut", "") else ("asian" if "asian" in d.get("haut", "") else "caucasian")
    ordner = os.path.join(LocationService.get_mpfb_data("targets"), "expression", "units", herkunft)
    if not mensch.data.shape_keys:
        mensch.shape_key_add(name="Basis", from_mix=False)
    einheiten = sorted({e for m in MIMIK.values() for e in m})
    for e in einheiten:
        pfad = os.path.join(ordner, e + ".target.gz")
        if os.path.exists(pfad):
            TargetService.load_target(mensch, pfad, weight=0.0, name="einheit_" + e)
    bloecke = mensch.data.shape_keys.key_blocks
    for name, mischung in MIMIK.items():
        for b in bloecke:
            b.value = 0.0
        for e, w in mischung.items():
            if "einheit_" + e in bloecke:
                bloecke["einheit_" + e].value = w
        neu = mensch.shape_key_add(name=name, from_mix=True)
        neu.value = 0.0
    for b in bloecke:
        b.value = 0.0
    for b in list(bloecke):
        if b.name.startswith("einheit_"):
            mensch.shape_key_remove(b)
    # Verschiebungen je Kind und Ecke ausrechnen (Proxy, Brauen, Wimpern, Augen, Frisur) und die
    # Ecken nummerieren: MPFB wendet beim Export Masken an (Koerper unter der Kleidung), dabei
    # fallen Ecken weg - die Formen werden erst danach anhand der Nummer gesetzt (mimik_setzen).
    basis = [v.co.copy() for v in mensch.data.vertices]
    wurzel = mensch.parent if mensch.parent else mensch
    MIMIK_VERSATZ.clear()
    for kind in ObjectService.get_list_of_children(wurzel):
        if kind == mensch or kind.type != "MESH":
            continue
        pfad = ClothesService.find_clothes_absolute_path(kind)
        if not pfad:
            continue
        mh = Mhclo()
        mh.load(pfad)
        nummer = kind.data.attributes.new("lalaberg_index", "INT", "POINT")
        nummer.data.foreach_set("value", list(range(len(kind.data.vertices))))
        je_form = {}
        for name in MIMIK:
            quelle = mensch.data.shape_keys.key_blocks[name]
            aenderungen = {}
            for vi in mh.verts:
                if vi >= len(kind.data.vertices):
                    break
                z = mh.verts[vi]
                v0, v1, v2 = z["verts"]
                w0, w1, w2 = z["weights"]
                if max(v0, v1, v2) >= len(quelle.data):
                    continue
                off = ((quelle.data[v0].co - basis[v0]) * w0 + (quelle.data[v1].co - basis[v1]) * w1
                       + (quelle.data[v2].co - basis[v2]) * w2)
                if off.length > 0.0005:
                    aenderungen[vi] = off.copy()
            if aenderungen:
                je_form[name] = aenderungen
        if je_form:
            MIMIK_VERSATZ[kind.name] = je_form
    # Die eigenen Formen vom Basismesh wieder nehmen (es wird beim Export ohnehin entfernt).
    for name in MIMIK:
        b = mensch.data.shape_keys.key_blocks.get(name)
        if b is not None:
            mensch.shape_key_remove(b)
    print("LALABERG_MIMIK", d.get("haut"), len(MIMIK), "Formen")


def mimik_setzen():
    """Nach dem Export-Backen: die Mimik-Formen auf die verbliebenen Ecken setzen."""
    zahl = 0
    for ob in bpy.data.objects:
        je_form = MIMIK_VERSATZ.get(ob.name)
        if ob.type != "MESH" or not je_form or "lalaberg_index" not in ob.data.attributes:
            continue
        nummern = [0] * len(ob.data.vertices)
        ob.data.attributes["lalaberg_index"].data.foreach_get("value", nummern)
        if not ob.data.shape_keys:
            ob.shape_key_add(name="Basis", from_mix=False)
        for name, versatz in je_form.items():
            k = ob.shape_key_add(name=name, from_mix=False)
            for vi, alt in enumerate(nummern):
                off = versatz.get(alt)
                if off is not None:
                    k.data[vi].co = ob.data.vertices[vi].co + off
            k.value = 0.0
            zahl += 1
        ob.data.attributes.remove(ob.data.attributes["lalaberg_index"])
    print("LALABERG_MIMIK gesetzt", zahl, "Formen")


if __name__ == "__main__":
    namen = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MENSCHEN)
    for n in namen:
        exportiere(n, baue(n, MENSCHEN[n]))
