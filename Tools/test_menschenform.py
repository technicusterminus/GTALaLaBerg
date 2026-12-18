"""Regressionstest der Kopfmodelle ohne Godot: python Tools/test_menschenform.py."""
import json
import struct
import tempfile
import unittest
from pathlib import Path

import numpy as np

from menschenform import modell


def glb(pfad):
    roh = pfad.read_bytes()
    n = struct.unpack_from("<I", roh, 12)[0]
    doc = json.loads(roh[20:20+n])
    return doc, roh[28+n:]


def block(glb_daten, attribut):
    doc, daten = glb_daten
    v = doc["bufferViews"][attribut["bufferView"]]
    start = v.get("byteOffset", 0)
    return daten[start:start+v["byteLength"]]


class Kopfmodelle(unittest.TestCase):
    def test_import(self):
        quelle = Path(__file__).resolve().parent/"Modelle/Menschen"
        dateien = list(quelle.glob("*.glb"))
        self.assertGreaterEqual(len(dateien), 19)
        with tempfile.TemporaryDirectory() as tmp:
            for pfad in dateien:
                with self.subTest(modell=pfad.stem):
                    ziel = Path(tmp)/pfad.name
                    modell(pfad, ziel)
                    if pfad.stem == "Menschen_Animationen":
                        self.assertEqual(pfad.read_bytes(), ziel.read_bytes())
                        continue
                    alt, neu = glb(pfad), glb(ziel)
                    d, daten = neu
                    self.assertEqual(d["buffers"][0]["byteLength"], len(daten))
                    for k in ("meshes", "skins", "nodes", "images", "materials"):
                        self.assertEqual(alt[0][k], d[k])
                    for m in d["meshes"]:
                        teil = m["primitives"][0]
                        for form in teil.get("targets", []):
                            for i in form.values():
                                a = d["accessors"][i]
                                self.assertEqual(a, alt[0]["accessors"][i])
                                for v in a["sparse"].values() if "sparse" in a else [a]:
                                    if isinstance(v, dict):
                                        self.assertEqual(block(alt, v), block(neu, v))
                        if m["name"] == "low-poly":
                            k = teil["indices"]
                            index = d["accessors"][k]
                            self.assertEqual(index["count"], 4*alt[0]["accessors"][k]["count"])
                            pos = d["accessors"][teil["attributes"]["POSITION"]]
                            ids = np.frombuffer(block(neu, index), {5123:"<u2",5125:"<u4"}[index["componentType"]])
                            self.assertLess(ids.max(), pos["count"])
                            self.assertEqual(len(ids), index["count"])
                            self.assertEqual(len(block(neu, pos)), pos["count"]*12)
                            self.assertTrue(np.isfinite(np.frombuffer(block(neu, pos), "<f4")).all())


if __name__ == "__main__":
    unittest.main()
