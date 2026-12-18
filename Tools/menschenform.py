"""Kopfformen der MPFB-Exporte vor dem Godot-Import ausarbeiten (Meter, Y oben).
Die Originale, das Skelett und alle relativen Mimikformen bleiben erhalten.
Einzeln mit python Tools/menschenform.py oder im Sektorkonverter ausfuehren.
"""
import json
import shutil
import struct
from pathlib import Path

import numpy as np


def einheit(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)


def weich(x):
    t = np.clip(x, 0, 1)
    return t*t*(3-2*t)


def augen(a, dreiecke):
    """Eine gemeinsame neue Ecke je Kante, mit gekruemmter Hornhaut."""
    kanten = np.stack([dreiecke, np.roll(dreiecke, -1, axis=1)], axis=2)
    paare, index = np.unique(np.sort(kanten.reshape(-1, 2)), axis=0, return_inverse=True)
    i, j = paare.T
    if not (np.array_equal(a["JOINTS_0"][i], a["JOINTS_0"][j]) and
            np.allclose(a["WEIGHTS_0"][i], a["WEIGHTS_0"][j])):
        raise ValueError("Unerwartete Bindung der Augenkugel")
    p, n = a["POSITION"], a["NORMAL"]
    u, v, w = dreiecke.T
    x, y, z = (len(p)+index.reshape(-1, 3)).T
    for name, daten in a.items():
        neu = daten[i] if name.startswith("JOINTS") else (daten[i]+daten[j])*0.5
        if name == "POSITION":
            # Abstand der Sehne zur gewoelbten Flaeche aus den Endtangenten.
            tiefe = ((p[i]-p[j])*(n[i]-n[j])).sum(axis=1, keepdims=True)/8
            neu += einheit(n[i]+n[j])*np.clip(tiefe, 0, 0.0008)
        if name == "NORMAL":
            neu = einheit(neu)
        a[name] = np.concatenate((daten, neu))
    return np.array([[u,x,z],[x,v,y],[z,y,w],[x,y,z]]).transpose(0,2,1).reshape(-1,3)


def formen(p, mitte, name, stil, hut):
    """Dasselbe raeumliche Feld fuer Gesicht, Wimpern, Brauen und Augen."""
    x, y, z = (p-mitte).T
    r = np.abs(x)
    dx, dy, dz = np.zeros_like(p).T
    abstand, neigung, breite, bogen, profil = stil
    if name.startswith(("short", "bob", "long", "braid", "ponytail", "afro")):
        if hut:
            return p
        # Seitenscheitel, fallende Wellen und unterschiedlich hohe Haarpartien.
        oben = weich((y-0.025)/0.09)
        seite = weich((r-0.049)/0.038)*weich((0.085-y)/0.06)
        fall = weich((-y+0.02)/0.11)*seite
        welle = np.sin(x*96+z*32+neigung+1.6*np.sin(y*26))
        # Am eng anliegenden Oberkopf nur nach aussen aufbauen.
        # Seitlicher Versatz wuerde die Kopfhaut durch den Scheitel schieben.
        volumen = oben*(0.0038+0.0015*welle+0.001*profil+0.012*x*breite)
        dx += volumen*x*10 + seite*np.sign(x)*(0.002*welle+0.0022)
        dx += fall*0.006*np.sin(40*y+z*30)
        dy += volumen
        dz += volumen*(z+0.075)*10 + fall*0.004*np.sin(y*54+x*35)
    else:
        front = weich((z+0.05)/0.047)*weich((0.096-r)/0.036)
        auge = front*np.exp(-((r-0.032)/0.026)**4-((y+0.001)/0.023)**4)
        braue = front*np.exp(-((r-0.036)/0.028)**4-((y-0.015)/0.011)**2)
        dx += np.sign(x)*auge*abstand*0.0022*weich(r/0.018)
        dy += auge*neigung*(r-0.032)*0.059
        dy += braue*(0.0016*bogen+0.0023-0.10*(r-0.025))
        dz += braue*0.0017
        # Wangenbogen, Nasenruecken und Mundwinkel getrennt modellieren.
        wange = front*np.exp(-((r-0.048)/0.030)**2-((y+0.035)/0.032)**2)
        dx += np.sign(x)*breite*0.002*wange
        dz += wange*(0.001+breite*0.002)
        dz += front*profil*0.0035*np.exp(-(r/0.012)**2-((y+0.013)/0.023)**2)
        lippe = front*np.exp(-(r/0.025)**4-((y+0.057)/0.012)**2)
        dx += lippe*x*0.085*neigung
        dz += lippe*(0.001+0.0012*abstand)
    return p+np.stack((dx,dy,dz), axis=1)


def modell(quelle, ziel):
    if quelle.stem == "Menschen_Animationen":
        shutil.copy(quelle, ziel)
        return
    roh = quelle.read_bytes()
    if roh[:4] != b"glTF":
        raise ValueError(f"{quelle}: GLB fehlt, git lfs pull pruefen")
    n = struct.unpack_from("<I", roh, 12)[0]
    doc = json.loads(roh[20:20+n])
    daten = bytearray(roh[28+n:])
    teile = {m["name"]: m["primitives"][0] for m in doc["meshes"]}

    def lesen(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        typ = {5121:"u1", 5123:"<u2", 5125:"<u4", 5126:"<f4"}[a["componentType"]]
        if "byteStride" in v or "sparse" in a or a.get("byteOffset", 0):
            raise ValueError("Unerwartetes MPFB-Attribut")
        return np.frombuffer(daten, typ, v["byteLength"]//np.dtype(typ).itemsize,
                             v.get("byteOffset", 0)).reshape(a["count"], -1).copy()

    def schreiben(i, werte):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        if not np.isfinite(werte).all():
            raise ValueError(quelle)
        a["count"] = len(werte)
        if "min" in a:
            a.update(min=werte.min(axis=0).tolist(), max=werte.max(axis=0).tolist())
        if v["byteLength"] != werte.nbytes:
            v.update(byteOffset=len(daten), byteLength=werte.nbytes)
            daten.extend(werte.tobytes())
            daten.extend(bytes(-len(daten)%4))
        else:
            start = v.get("byteOffset", 0)
            daten[start:start+werte.nbytes] = werte.tobytes()

    auge = lesen(teile["low-poly"]["attributes"]["POSITION"])
    mitte = (auge.max(axis=0)+auge.min(axis=0))/2
    stil = np.random.default_rng(list(quelle.stem.encode())).uniform(-1,1,5)
    for name, teil in teile.items():
        if not name.startswith(("low-poly","male_generic","female_generic","proxy","eyebrow",
                                "eyelashes","short","bob","long","ponytail","braid","afro")):
            continue
        ids = teil["attributes"]
        a = {k: lesen(i) for k,i in ids.items()}
        if name == "low-poly":
            assert not teil.get("targets")
            index = lesen(teil["indices"])
            neu = augen(a, index.reshape(-1,3))
            assert neu.max() < len(a["POSITION"]) <= np.iinfo(index.dtype).max
            schreiben(teil["indices"], neu.astype(index.dtype).reshape(-1,1))
        p = a["POSITION"]
        maske = (p[:,1]>mitte[1]-0.28) & (abs(p[:,0])<0.155)
        def feld(q):
            return formen(q, mitte, name, stil, quelle.stem=="Senior")
        # Normalen mit den verformten Tangenten nachfuehren, auch an UV-Nahtstellen.
        q = p[maske]
        neu = feld(q)
        jac = np.stack([(feld(q+e)-neu)/0.0001 for e in np.eye(3,dtype=np.float32)*0.0001],axis=1)
        normal = a["NORMAL"][maske]
        a["NORMAL"][maske] = einheit(np.linalg.solve(jac,normal[...,None])[...,0])
        p[maske] = neu
        for k,i in ids.items():
            if k in ("POSITION","NORMAL") or name=="low-poly":
                schreiben(i,a[k])
    doc["buffers"][0]["byteLength"] = len(daten)
    js = json.dumps(doc, separators=(",",":")).encode()
    js += b" "*(-len(js)%4)
    kopf = struct.pack("<4sIII4s", b"glTF", 2, 28+len(js)+len(daten),len(js),b"JSON")
    ziel.write_bytes(kopf+js+struct.pack("<I4s",len(daten),b"BIN\0")+daten)


if __name__ == "__main__":
    tools = Path(__file__).resolve().parent
    ziel = tools.parent/"Godot/daten/modelle/Menschen"
    ziel.mkdir(parents=True, exist_ok=True)
    for glb in sorted((tools/"Modelle/Menschen").glob("*.glb")):
        modell(glb, ziel/glb.name)
        print(glb.stem)
