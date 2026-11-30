# Baut einen Faltrollstuhl in Blender und legt ihn als Tools/Modelle/Rollstuhl.glb ab.
# Masse wie ein Standardrollstuhl: Sitzhoehe 0,50 m, Sitzbreite 0,44 m, Sitztiefe 0,42 m,
# Hinterraeder 24 Zoll (0,61 m) mit Greifreifen und 12 Speichen, Lenkrollen vorn 0,15 m,
# Rueckenlehne mit Schiebegriffen, Fussrasten. Die Raeder sind eigene Objekte (Rad_L, Rad_R,
# Rolle_L, Rolle_R), damit Godot sie drehen kann.
#
#   "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/baue_rollstuhl.py
#
# Masse in Metern, Z oben, vorn ist +Y (Godot: -Z).
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Modelle", "Rollstuhl.glb")


def material(name, farbe, rau, metall=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*farbe, 1.0)
    b.inputs["Roughness"].default_value = rau
    b.inputs["Metallic"].default_value = metall
    return m


def rohr(bm, von, nach, r, seiten=10):
    von, nach = Vector(von), Vector(nach)
    z = (nach - von).normalized()
    x = z.orthogonal().normalized()
    y = z.cross(x)
    a = [bm.verts.new(von + (x * math.cos(2 * math.pi * k / seiten) + y * math.sin(2 * math.pi * k / seiten)) * r) for k in range(seiten)]
    b = [bm.verts.new(nach + (x * math.cos(2 * math.pi * k / seiten) + y * math.sin(2 * math.pi * k / seiten)) * r) for k in range(seiten)]
    for k in range(seiten):
        j = (k + 1) % seiten
        bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)


def ring(bm, mitte, achse, R, r, n=40, m=8):
    """Torus um 'achse' (Einheitsvektor) durch 'mitte'."""
    achse = Vector(achse).normalized()
    u = achse.orthogonal().normalized()
    v = achse.cross(u)
    reihen = []
    for i in range(n):
        w = 2 * math.pi * i / n
        rad = u * math.cos(w) + v * math.sin(w)
        reihe = []
        for j in range(m):
            t = 2 * math.pi * j / m
            reihe.append(bm.verts.new(Vector(mitte) + rad * (R + r * math.cos(t)) + achse * r * math.sin(t)))
        reihen.append(reihe)
    for i in range(n):
        for j in range(m):
            a, b = reihen[i][j], reihen[(i + 1) % n][j]
            c, d = reihen[(i + 1) % n][(j + 1) % m], reihen[i][(j + 1) % m]
            bm.faces.new((a, b, c, d))


def quader(bm, mitte, groesse):
    x, y, z = mitte
    sx, sy, sz = (g / 2 for g in groesse)
    e = [bm.verts.new((x + dx * sx, y + dy * sy, z + dz * sz)) for dz in (-1, 1) for dy in (-1, 1) for dx in (-1, 1)]
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([e[k] for k in f])


def objekt(name, bm, mat, ursprung=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    # Ursprung auf die Radachse legen, damit Godot um sie drehen kann.
    if ursprung != (0, 0, 0):
        me.transform(Matrix.Translation(-Vector(ursprung)))
        ob.location = ursprung
    return ob


def rad(name, mitte, R, mats, speichen=12, greifreifen=True):
    """Ein Rad als ein Objekt (Reifen, Felge mit Speichen, Greifreifen) mit drei Materialien;
    Ursprung auf der Achse, damit Godot es um X dreht."""
    achse = (1, 0, 0)
    m = Vector(mitte)
    teile = []
    bm = bmesh.new()
    ring(bm, mitte, achse, R - 0.018, 0.018, 48, 10)
    teile.append(len(bm.faces))
    ring(bm, mitte, achse, R - 0.042, 0.009, 48, 6)
    if speichen:
        for k in range(speichen):
            w = 2 * math.pi * k / speichen
            rand = m + Vector((0, math.cos(w), math.sin(w))) * (R - 0.045)
            versatz = Vector((0.018 if k % 2 else -0.018, 0, 0))
            rohr(bm, m + versatz, rand, 0.0018, 4)
        rohr(bm, m - Vector((0.03, 0, 0)), m + Vector((0.03, 0, 0)), 0.022, 12)
    else:
        rohr(bm, m - Vector((0.018, 0, 0)), m + Vector((0.018, 0, 0)), R * 0.55, 12)
    teile.append(len(bm.faces))
    if greifreifen:
        aussen = 1 if mitte[0] > 0 else -1
        gm = (mitte[0] + aussen * 0.035, mitte[1], mitte[2])
        ring(bm, gm, achse, R - 0.06, 0.008, 48, 6)
        for k in range(6):
            w = 2 * math.pi * k / 6
            q = Vector(gm) + Vector((0, math.cos(w), math.sin(w))) * (R - 0.06)
            rohr(bm, q, q - Vector((aussen * 0.035, 0, 0)), 0.004, 5)
    bm.faces.ensure_lookup_table()
    for k, f in enumerate(bm.faces):
        f.material_index = 0 if k < teile[0] else (1 if k < teile[1] else 2)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for mat in mats:
        me.materials.append(mat)
    for poly in me.polygons:
        poly.use_smooth = True
    me.transform(Matrix.Translation(-m))
    ob = bpy.data.objects.new(name, me)
    ob.location = m
    bpy.context.collection.objects.link(ob)
    return ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    alu = material("Rahmen", (0.62, 0.63, 0.66), 0.35, 0.9)
    schwarz = material("Gummi", (0.03, 0.03, 0.03), 0.85)
    felge = material("Felge", (0.55, 0.56, 0.58), 0.3, 0.9)
    stoff = material("Bespannung", (0.05, 0.06, 0.08), 0.9)
    griff = material("Griffe", (0.04, 0.04, 0.04), 0.7)

    B, T, H = 0.44, 0.42, 0.50          # Sitzbreite, -tiefe, -hoehe
    hx = B / 2 + 0.03                   # Rahmen seitlich
    R = 0.305                           # Hinterrad
    hinten_y = -0.12                    # Radachse hinter der Sitzmitte
    bm = bmesh.new()
    for s in (-1, 1):
        x = s * hx
        # Seitenrahmen: Sitzrohr, vordere Stuetze, Unterrohr, Rueckenrohr mit Schiebegriff
        rohr(bm, (x, -T / 2, H), (x, T / 2 + 0.02, H), 0.012)
        rohr(bm, (x, T / 2 + 0.02, H), (x, T / 2 + 0.14, 0.12), 0.012)          # Beinstuetze nach vorn
        rohr(bm, (x, -T / 2 + 0.02, 0.20), (x, T / 2 + 0.06, 0.20), 0.012)      # Unterrohr
        rohr(bm, (x, T / 2 + 0.06, 0.20), (x, T / 2 + 0.06, H), 0.011)          # Vorderrohr (Lenkrollen)
        rohr(bm, (x, -T / 2, 0.20), (x, -T / 2 - 0.03, H + 0.42), 0.012)        # Ruecken
        rohr(bm, (x, -T / 2 - 0.03, H + 0.42), (x, -T / 2 - 0.15, H + 0.44), 0.013)   # Schiebegriff
        rohr(bm, (x, hinten_y, R), (x, -T / 2 + 0.03, 0.20), 0.01)              # Achsplatte
        # Armlehne
        rohr(bm, (x, -T / 2 + 0.03, H), (x, -T / 2 + 0.03, H + 0.22), 0.01)
        rohr(bm, (x, -T / 2 + 0.03, H + 0.22), (x, T / 2 - 0.05, H + 0.22), 0.012)
        rohr(bm, (x, T / 2 - 0.05, H + 0.22), (x, T / 2 - 0.05, H), 0.01)
        # Lenkrollengabel
        rohr(bm, (x, T / 2 + 0.06, 0.20), (x, T / 2 + 0.09, 0.08), 0.008)
    # Kreuzstreben (Faltmechanismus)
    rohr(bm, (-hx, 0.0, 0.20), (hx, 0.0, H - 0.02), 0.009)
    rohr(bm, (hx, 0.0, 0.20), (-hx, 0.0, H - 0.02), 0.009)
    objekt("Rahmen", bm, alu)

    bm = bmesh.new()
    quader(bm, (0, 0.0, H + 0.01), (B, T, 0.02))                   # Sitz
    quader(bm, (0, -T / 2 - 0.02, H + 0.22), (B, 0.02, 0.36))      # Ruecken
    objekt("Bespannung", bm, stoff)
    bm = bmesh.new()
    for s in (-1, 1):
        quader(bm, (s * 0.12, T / 2 + 0.17, 0.13), (0.17, 0.12, 0.012))          # Fussrasten
        rohr(bm, (s * hx, -T / 2 - 0.08, H + 0.43), (s * hx, -T / 2 - 0.17, H + 0.45), 0.017)   # Griffe
        quader(bm, (s * hx, -0.02, H + 0.235), (0.05, T - 0.12, 0.025))           # Armpolster
    objekt("Griffe", bm, griff)

    rad("Rad_L", (-(hx + 0.05), hinten_y, R), R, (schwarz, felge, alu))
    rad("Rad_R", (hx + 0.05, hinten_y, R), R, (schwarz, felge, alu))
    for s, n in ((-1, "Rolle_L"), (1, "Rolle_R")):
        rad(n, (s * hx, T / 2 + 0.10, 0.075), 0.075, (schwarz, felge, alu), speichen=0, greifreifen=False)

    os.makedirs(os.path.dirname(ZIEL), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=ZIEL, export_format="GLB", use_selection=True)
    print("LALABERG_ROLLSTUHL", ZIEL, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), "Flaechen")


if __name__ == "__main__":
    main()
