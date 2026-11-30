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
                        brauen="eyebrow003", kleidung=["male_casualsuit04"], schuhe="shoes02"),
    "Mann_kraeftig": dict(m=dict(gender=1.0, age=0.58, weight=0.95, muscle=0.4, height=0.48),
                          proxy="male_generic", haut="middleage_caucasian_male", haar="short01",
                          brauen="eyebrow005", kleidung=["male_casualsuit02"], schuhe="shoes03"),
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
                      brauen="eyebrow010", kleidung=["female_casualsuit01"], schuhe="shoes05"),
    "Frau_mittel": dict(m=dict(gender=0.0, age=0.6, weight=0.6, muscle=0.4, height=0.45, cupsize=0.6),
                        proxy="female_generic", haut="middleage_caucasian_female", haar="bob02",
                        brauen="eyebrow011", kleidung=["female_casualsuit02"], schuhe="shoes06"),
    "Frau_elegant": dict(m=dict(gender=0.0, age=0.5, weight=0.4, muscle=0.45, height=0.58, cupsize=0.5),
                         proxy="female_generic", haut="young_caucasian_female2", haar="long01",
                         brauen="eyebrow009", kleidung=["female_elegantsuit01"], schuhe="shoes05"),
    "Frau_sport": dict(m=dict(gender=0.0, age=0.38, weight=0.42, muscle=0.6, height=0.55, cupsize=0.45),
                       proxy="female_generic", haut="young_asian_female", haar="braid01",
                       brauen="eyebrow012", kleidung=["female_sportsuit01"], schuhe="shoes01"),
    "Seniorin": dict(m=dict(gender=0.0, age=0.9, weight=0.68, muscle=0.3, height=0.38, cupsize=0.6),
                     proxy="female_generic", haut="old_caucasian_female", haar="bob01",
                     brauen="eyebrow008", kleidung=["female_casualsuit02"], schuhe="shoes06"),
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
    for art, datei in (("eyes", asset("eyes", "low-poly", "low-poly.mhclo")),
                       ("Eyebrows", mhclo("eyebrows", d["brauen"])),
                       ("Eyelashes", mhclo("eyelashes", "eyelashes01")),
                       ("Hair", mhclo("hair", d["haar"]))):
        HumanService.add_mhclo_asset(datei, mensch, asset_type=art.capitalize() if art == "eyes" else art,
                                     subdiv_levels=0, material_type="GAMEENGINE")
    for k in d["kleidung"] + [d["schuhe"]] + ([d["hut"]] if d.get("hut") else []):
        HumanService.add_mhclo_asset(mhclo("clothes", k), mensch, asset_type="Clothes",
                                     subdiv_levels=0, material_type="GAMEENGINE")
    return mensch


def exportiere(name, mensch):
    ExportService.bake_modifiers_remove_helpers(mensch, bake_masks=True, bake_subdiv=False,
                                                remove_helpers=True, also_proxy=True)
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
                              export_animations=False, export_skins=True, export_morph=False,
                              export_image_format="JPEG", export_jpeg_quality=88)
    zahl = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("LALABERG_MENSCH %s %d Flaechen %s" % (name, zahl,
          [(o.name, len(o.data.polygons)) for o in bpy.data.objects if o.type == "MESH"]))


if __name__ == "__main__":
    namen = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MENSCHEN)
    for n in namen:
        exportiere(n, baue(n, MENSCHEN[n]))
