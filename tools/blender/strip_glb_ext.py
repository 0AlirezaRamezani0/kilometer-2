"""Strip glTF extensions Blender's importer refuses, so a Godot export can be rendered.

Godot's glTF exporter writes ``KHR_node_visibility`` whenever a node has an explicit
``visible`` flag (the vehicle LOD rig does). Blender 4.3's glTF add-on rejects the whole
file with "Extension KHR_node_visibility is not available on this addon version", so the
extension declaration and the per-node payloads are removed here. Visibility is irrelevant
to a still render: the export has every LOD tier's nodes at their authored transforms, and
the interior/body split only hides things at runtime.

    python3 tools/blender/strip_glb_ext.py in.glb out.glb [--keep KHR_ext ...]
"""

import json
import struct
import sys

JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942
UNSUPPORTED = ("KHR_node_visibility",)


def strip(src: str, dst: str, extra: tuple = ()) -> list:
    with open(src, "rb") as f:
        data = f.read()
    magic, version, _length = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67:
        raise SystemExit("not a GLB: %s" % src)
    offset = 12
    chunks = []
    while offset < len(data):
        clen, ctype = struct.unpack_from("<II", data, offset)
        body = data[offset + 8: offset + 8 + clen]
        chunks.append([ctype, body])
        offset += 8 + clen

    wanted = tuple(UNSUPPORTED) + tuple(extra)
    removed = []
    for chunk in chunks:
        if chunk[0] != JSON_CHUNK:
            continue
        doc = json.loads(chunk[1].decode("utf-8"))
        used = [e for e in doc.get("extensionsUsed", []) if e not in wanted]
        required = [e for e in doc.get("extensionsRequired", []) if e not in wanted]
        if len(used) != len(doc.get("extensionsUsed", [])):
            removed = [e for e in doc.get("extensionsUsed", []) if e in wanted]
        if used:
            doc["extensionsUsed"] = used
        else:
            doc.pop("extensionsUsed", None)
        if required:
            doc["extensionsRequired"] = required
        else:
            doc.pop("extensionsRequired", None)
        for node in doc.get("nodes", []):
            ext = node.get("extensions")
            if not ext:
                continue
            for name in wanted:
                ext.pop(name, None)
            if not ext:
                node.pop("extensions", None)
        payload = json.dumps(doc, separators=(",", ":")).encode("utf-8")
        payload += b" " * ((4 - len(payload) % 4) % 4)
        chunk[1] = payload
        chunk.append(len(payload))

    out = b""
    for chunk in chunks:
        clen = chunk[2] if len(chunk) > 2 else len(chunk[1])
        out += struct.pack("<II", clen, chunk[0]) + chunk[1]
    with open(dst, "wb") as f:
        f.write(struct.pack("<III", magic, version, 12 + len(out)) + out)
    return removed


if __name__ == "__main__":
    argv = sys.argv[1:]
    extra = ()
    if "--keep" in argv:
        i = argv.index("--keep")
        extra = tuple(argv[i + 1:])
        argv = argv[:i]
    if len(argv) < 2:
        raise SystemExit(__doc__)
    gone = strip(argv[0], argv[1], extra)
    print("stripped %s -> %s (%s)" % (argv[0], argv[1], ", ".join(gone) or "nothing"))
