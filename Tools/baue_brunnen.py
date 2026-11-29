# Baut den Marienbrunnen auf dem Hauptplatz in Blender und legt ihn als GLB in
# Tools/Modelle ab. Vorbild: Fotos des Brunnens (Wikimedia Commons) und die
# Masse aus den Stadtdaten - Mitte (0,3 | -5,2), Becken gut 2,6 m Halbmesser,
# Saeule bis 4,3 m ueber dem Pflaster, die Madonna darauf bis 5,5 m.
#
#   "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/baue_brunnen.py
#
# Aufbau von unten: eine flache achteckige Stufe, das achteckige Becken mit
# profiliertem Rand und Wasserspiegel, in der Mitte ein Stock mit vier
# Speiern, darauf die Saeule mit Basis und Kapitell, oben die vergoldete
# Madonna mit Krone und Strahlenkranz.
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Modelle")


def material(name, farbe, rau, metall=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*farbe, 1.0)
    b.inputs["Roughness"].default_value = rau
    b.inputs["Metallic"].default_value = metall
    return m


def prisma(bm, mat_index, r_unten, r_oben, y0, y1, seiten=8, drehung=math.pi / 8, mitte=(0, 0)):
    """Achteckiger (oder n-eckiger) Stumpf mit Deckel."""
    unten, oben = [], []
    for i in range(seiten):
        w = 2 * math.pi * i / seiten + drehung
        unten.append(bm.verts.new((mitte[0] + math.cos(w) * r_unten, mitte[1] + math.sin(w) * r_unten, y0)))
        oben.append(bm.verts.new((mitte[0] + math.cos(w) * r_oben, mitte[1] + math.sin(w) * r_oben, y1)))
    for i in range(seiten):
        j = (i + 1) % seiten
        bm.faces.new((unten[i], unten[j], oben[j], oben[i])).material_index = mat_index
    bm.faces.new(list(reversed(unten))).material_index = mat_index
    bm.faces.new(oben).material_index = mat_index


def ring_wand(bm, mat_index, r_aussen, r_innen, y0, y1, seiten=8, drehung=math.pi / 8):
    """Beckenwand: aussen, oben (Rand) und innen."""
    ao, au, io, iu = [], [], [], []
    for i in range(seiten):
        w = 2 * math.pi * i / seiten + drehung
        c, s = math.cos(w), math.sin(w)
        au.append(bm.verts.new((c * r_aussen, s * r_aussen, y0)))
        ao.append(bm.verts.new((c * r_aussen, s * r_aussen, y1)))
        iu.append(bm.verts.new((c * r_innen, s * r_innen, y0)))
        io.append(bm.verts.new((c * r_innen, s * r_innen, y1)))
    for i in range(seiten):
        j = (i + 1) % seiten
        bm.faces.new((au[i], au[j], ao[j], ao[i])).material_index = mat_index
        bm.faces.new((ao[i], ao[j], io[j], io[i])).material_index = mat_index
        bm.faces.new((io[i], io[j], iu[j], iu[i])).material_index = mat_index


def drehkoerper(bm, mat_index, profil, seiten=16):
    """Rotationskoerper aus einem Profil [(r, y), ...] von unten nach oben."""
    ringe = []
    for r, y in profil:
        ringe.append([bm.verts.new((math.cos(2 * math.pi * i / seiten) * r,
                                    math.sin(2 * math.pi * i / seiten) * r, y)) for i in range(seiten)])
    for a, b in zip(ringe, ringe[1:]):
        for i in range(seiten):
            j = (i + 1) % seiten
            bm.faces.new((a[i], a[j], b[j], b[i])).material_index = mat_index
    bm.faces.new(ringe[-1]).material_index = mat_index


def kugel(bm, mat_index, mitte, r, ringe=8, seiten=12):
    vs = []
    for k in range(ringe + 1):
        phi = math.pi * k / ringe
        reihe = []
        for i in range(seiten):
            th = 2 * math.pi * i / seiten
            reihe.append(bm.verts.new((mitte[0] + r * math.sin(phi) * math.cos(th),
                                       mitte[1] + r * math.sin(phi) * math.sin(th),
                                       mitte[2] + r * math.cos(phi))))
        vs.append(reihe)
    for a, b in zip(vs, vs[1:]):
        for i in range(seiten):
            j = (i + 1) % seiten
            bm.faces.new((a[i], a[j], b[j], b[i])).material_index = mat_index


def baue():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    stein = material("Kalkstein", (0.62, 0.60, 0.55), 0.85)
    gold = material("Gold", (1.0, 0.76, 0.33), 0.25, 1.0)
    wasser = material("Wasser", (0.05, 0.12, 0.13), 0.05)
    bm = bmesh.new()
    S, G, W = 0, 1, 2

    # Stufe und Becken.
    prisma(bm, S, 3.25, 3.15, 0.0, 0.16)
    ring_wand(bm, S, 2.85, 2.55, 0.16, 0.80)
    prisma(bm, S, 2.98, 2.98, 0.80, 0.90)                      # Randplatte, steht vor
    # Die Randplatte ist voll - der Wasserspiegel liegt knapp darunter und
    # deckt die Mitte ab; die Platte selbst wird innen vom Wasser verdeckt.
    prisma(bm, W, 2.56, 2.56, 0.16, 0.86)                      # Wasser, Oberflaeche bei 0,86

    # Brunnenstock mit vier Speiern.
    prisma(bm, S, 0.80, 0.70, 0.86, 1.70)
    prisma(bm, S, 0.90, 0.90, 1.70, 1.85)
    for i in range(4):
        w = math.pi / 2 * i
        rohr = Vector((math.cos(w), math.sin(w), 0))
        for k in range(6):
            a = rohr * (0.72 + k * 0.07) + Vector((0, 0, 1.45 - k * 0.012))
            prisma(bm, G, 0.045, 0.045, a.z - 0.04, a.z + 0.04, 6, 0, (a.x, a.y))

    # Saeule: attische Basis, Schaft mit Schwellung, Kapitell, Deckplatte.
    drehkoerper(bm, S, [(0.42, 1.85), (0.42, 1.95), (0.34, 2.02), (0.36, 2.08), (0.27, 2.15),
                        (0.25, 2.6), (0.245, 3.4), (0.23, 3.95), (0.30, 4.05), (0.34, 4.18), (0.34, 4.26)])
    prisma(bm, S, 0.40, 0.40, 4.26, 4.34, 4, math.pi / 4)

    # Madonna (vergoldet): Wolkensockel, faltenreiches Gewand, Taille, Oberkoerper,
    # Schultern, Arme mit dem Kind, Kopf mit Schleier, Krone und Strahlenkranz.
    # Ein Drehkoerper genuegt nicht - das Gewand bekommt Falten (Sternprofil),
    # die Arme sind eigene Glieder.
    def gewand(y0, y1, r0, r1, falten, tiefe, ringe=6):
        reihen = []
        for k in range(ringe + 1):
            t = k / ringe
            y = y0 + (y1 - y0) * t
            r = r0 + (r1 - r0) * t
            reihe = []
            for i in range(32):
                w = 2 * math.pi * i / 32
                rr = r * (1.0 + tiefe * (1.0 - t * 0.6) * math.cos(w * falten))
                reihe.append(bm.verts.new((math.cos(w) * rr, math.sin(w) * rr * 0.85, y)))
            reihen.append(reihe)
        for a, b in zip(reihen, reihen[1:]):
            for i in range(32):
                j = (i + 1) % 32
                bm.faces.new((a[i], a[j], b[j], b[i])).material_index = G
        return reihen
    drehkoerper(bm, G, [(0.28, 4.34), (0.33, 4.40), (0.30, 4.47)], 16)            # Wolkensockel
    gewand(4.47, 4.95, 0.27, 0.17, 7, 0.10)                                         # Rock mit Falten
    gewand(4.95, 5.15, 0.17, 0.15, 5, 0.04, 3)                                      # Taille, Mieder
    drehkoerper(bm, G, [(0.15, 5.15), (0.17, 5.22), (0.16, 5.26), (0.07, 5.29)], 14)  # Schultern
    kugel(bm, G, (0.0, 0.0, 5.37), 0.08)                                            # Kopf
    drehkoerper(bm, G, [(0.10, 5.24), (0.095, 5.33), (0.08, 5.42), (0.03, 5.46)], 14)  # Schleier
    drehkoerper(bm, G, [(0.062, 5.44), (0.07, 5.48), (0.08, 5.52)], 10)            # Krone
    for i in range(16):                                                             # Strahlenkranz
        w = 2 * math.pi * i / 16
        p = Vector((0, -0.05, 5.37)) + Vector((math.cos(w) * 0.21, 0, math.sin(w) * 0.21))
        prisma(bm, G, 0.012, 0.004, p.z - 0.016, p.z + 0.016, 4, 0, (p.x, p.y))
    # Arme: linker haelt das Kind vor der Brust, rechter das Zepter.
    for von, nach in (((0.13, 0.02, 5.20), (0.10, 0.12, 5.05)), ((-0.13, 0.02, 5.20), (-0.15, 0.10, 5.04))):
        v, n = Vector(von), Vector(nach)
        achse = n - v
        for k in range(5):
            q = v + achse * (k / 4)
            prisma(bm, G, 0.045, 0.045, q.z - 0.04, q.z + 0.04, 6, 0, (q.x, q.y))
    kugel(bm, G, (0.05, 0.13, 5.12), 0.055, 6, 8)                                   # Kind
    drehkoerper(bm, G, [(0.04, 5.0), (0.05, 5.08), (0.03, 5.12)], 8)                # Koerper des Kindes (genaehert)
    prisma(bm, G, 0.012, 0.012, 4.95, 5.45, 6, 0, (-0.17, 0.10))                    # Zepter
    kugel(bm, G, (-0.17, 0.10, 5.47), 0.025, 4, 6)

    me = bpy.data.meshes.new("Marienbrunnen")
    bm.to_mesh(me)
    bm.free()
    for m in (stein, gold, wasser):
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = p.material_index == G
    ob = bpy.data.objects.new("Marienbrunnen", me)
    bpy.context.collection.objects.link(ob)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    ziel = os.path.join(ZIEL, "Brunnen_Marienbrunnen.glb")
    bpy.ops.export_scene.gltf(filepath=ziel, export_format="GLB", use_selection=True)
    print("LALABERG_BRUNNEN %s %d Flaechen" % (ziel, len(me.polygons)))


if __name__ == "__main__":
    baue()
