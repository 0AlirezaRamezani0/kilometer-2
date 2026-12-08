#!/usr/bin/env python3
"""Kilometer 2 — static structural audit (no Godot binary required).

Catches the class of defect that a green headless test run cannot see:
broken resource paths, scripts nobody loads, missing .uid sidecars,
skill-tree drift, lock-file drift, orphan imported assets and
scene/script node-path mismatches.

    python3 tools/audit_project.py            # human report
    python3 tools/audit_project.py --json out.json
Exit: 0 no defects (warnings may remain), 2 defects found.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

SKIP_DIRS = {".godot", ".git", "__pycache__", ".agents", ".claude"}
RES_EXT_RE = re.compile(r'"res://([^"]+)"')
EXT_RES_LINE_RE = re.compile(r'\[ext_resource[^\]]*path="res://([^"]+)"')
SCRIPT_REF_RE = re.compile(r'\[ext_resource[^\]]*type="Script"[^\]]*path="res://([^"]+)"')

# A negative-existence assertion in a test intentionally mentions a removed
# path. Exempt only that exact string span, only in tests; a positive load of
# the same resource elsewhere must still be diagnosed.
NEGATIVE_EXISTS_RE = re.compile(
    r'\bnot\s+(?:FileAccess\.file_exists|DirAccess\.dir_exists_absolute)\s*'
    r'\(\s*(?:ProjectSettings\.globalize_path\s*\(\s*)?"res://([^\"]+)"'
)


def gd_resource_refs(text: str, is_test: bool) -> list[str]:
    ignored = {m.span(1) for m in NEGATIVE_EXISTS_RE.finditer(text)} if is_test else set()
    return [m.group(1) for m in RES_EXT_RE.finditer(text)
            if m.span(1) not in ignored and not m.group(1).endswith("/")]

defects: list[dict] = []
warnings: list[dict] = []


def add(kind: str, path: str, message: str, severity: str = "defect") -> None:
    entry = {"kind": kind, "path": path, "message": message}
    (defects if severity == "defect" else warnings).append(entry)


def walk(exts: tuple[str, ...]) -> list[str]:
    out = []
    for base, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        for f in files:
            if f.endswith(exts):
                out.append(os.path.relpath(os.path.join(base, f), ROOT))
    return sorted(out)


def rel(p: str) -> str:
    return os.path.relpath(p, ROOT)


# --------------------------------------------------------------------------- 1. resource paths
def check_res_paths() -> None:
    scenes = walk((".tscn", ".tres"))
    scripts = walk((".gd",))
    for f in scenes + scripts:
        with open(os.path.join(ROOT, f), "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        refs: list[str] = []
        if f.endswith(".gd"):
            refs = gd_resource_refs(text, f.startswith("tests/"))
        else:
            refs = EXT_RES_LINE_RE.findall(text)
        for r in set(refs):
            if "%" in r or r.endswith("/"):
                continue  # runtime-formatted path, not a static resource
            target = os.path.join(ROOT, r)
            if not os.path.exists(target):
                add("missing-resource", f, f'references missing "res://{r}"')


# --------------------------------------------------------------------------- 2. uid sidecars
def check_uid_sidecars() -> None:
    """Godot 4.4+ ids: scripts carry a `.gd.uid` sidecar, scenes/resources carry
    uid="uid://..." in their header. A tree with neither is path-referenced only:
    renaming or moving a file silently breaks every reference."""
    for f in walk((".gd",)):
        if not os.path.exists(os.path.join(ROOT, f + ".uid")):
            add("missing-uid", f, "script has no .gd.uid sidecar")
    for ext in (".tscn", ".tres"):
        for f in walk((ext,)):
            with open(os.path.join(ROOT, f), "r", encoding="utf-8", errors="replace") as fh:
                head = fh.readline()
            if 'uid="uid://' not in head:
                add("missing-uid", f, f"{ext} header has no uid= (path-only reference)",
                    severity="warning")


# --------------------------------------------------------------------------- 3. orphan scripts
def check_orphan_scripts() -> None:
    scripts = walk((".gd",))
    corpus = []
    for f in walk((".tscn", ".tres", ".gd", ".cfg", ".godot", ".md", ".sh")):
        with open(os.path.join(ROOT, f), "r", encoding="utf-8", errors="replace") as fh:
            corpus.append((f, fh.read()))
    for s in scripts:
        base = os.path.basename(s)
        stem = base[:-3]
        used = False
        for f, text in corpus:
            if f == s:
                continue
            # Production code referenced only by tests is still orphaned at
            # runtime. Test-support scripts may legitimately be used by tests.
            if s.startswith("scripts/") and f.startswith("tests/"):
                continue
            if s in text or base in text:
                used = True
                break
        if not used:
            add("orphan-script", s, "no scene, autoload or script references this file",
                severity="warning")


# --------------------------------------------------------------------------- 4. autoloads
def check_autoloads() -> None:
    proj = os.path.join(ROOT, "project.godot")
    with open(proj, "r", encoding="utf-8") as fh:
        text = fh.read()
    for m in re.finditer(r'^(\w+)="\*?res://([^"]+)"', text, re.M):
        name, path = m.group(1), m.group(2)
        if not os.path.exists(os.path.join(ROOT, path)):
            add("missing-autoload", "project.godot", f'autoload "{name}" -> res://{path} does not exist')


# --------------------------------------------------------------------------- 5. import sidecars
def check_imports() -> None:
    asset_exts = (".glb", ".png", ".ogg", ".wav", ".jpg", ".svg", ".ttf", ".exr", ".hdr", ".res")
    assets = walk(asset_exts)
    for a in assets:
        if not os.path.exists(os.path.join(ROOT, a + ".import")) and not a.endswith(".res"):
            add("missing-import", a, "asset has no .import sidecar (cold import will fail)")


# --------------------------------------------------------------------------- 6. skill trees + lock
def check_skills() -> None:
    trees = {}
    for t in (".agents/skills", ".claude/skills"):
        base = os.path.join(ROOT, t)
        if not os.path.isdir(base):
            add("skills", t, "skill tree missing")
            continue
        trees[t] = sorted(d for d in os.listdir(base) if os.path.isdir(os.path.join(base, d)))
        for name in trees[t]:
            skill_md = os.path.join(base, name, "SKILL.md")
            if not os.path.exists(skill_md):
                add("skills", f"{t}/{name}", "SKILL.md missing")
                continue
            with open(skill_md, "r", encoding="utf-8", errors="replace") as fh:
                head = fh.read(600)
            if not re.search(r"^name:\s*\S+", head, re.M):
                add("skills", f"{t}/{name}/SKILL.md", "front matter has no name:")
            if not re.search(r"^description:\s*\S+", head, re.M):
                add("skills", f"{t}/{name}/SKILL.md", "front matter has no description:",
                    severity="warning")
    a, c = trees.get(".agents/skills", []), trees.get(".claude/skills", [])
    if a != c:
        add("skills", ".agents/skills vs .claude/skills",
            f"trees differ: only-agents={sorted(set(a) - set(c))} only-claude={sorted(set(c) - set(a))}")

    lock_path = os.path.join(ROOT, "skills-lock.json")
    if os.path.exists(lock_path):
        with open(lock_path, "r", encoding="utf-8") as fh:
            lock = json.load(fh)
        locked = set(lock.get("skills", {}))
        for name in sorted(set(a) - locked):
            add("skills-lock", "skills-lock.json",
                f'skill "{name}" is installed but not tracked in the lock', severity="warning")
        for name in sorted(locked - set(a)):
            add("skills-lock", "skills-lock.json",
                f'lock tracks "{name}" but it is not installed on disk')


# --------------------------------------------------------------------------- 7. test coverage map
def check_test_coverage() -> None:
    scripts = [s for s in walk((".gd",)) if s.startswith("scripts/")]
    tests = [t for t in walk((".gd",)) if t.startswith(("tests/", "qa/"))]
    corpus = []
    for t in tests:
        with open(os.path.join(ROOT, t), "r", encoding="utf-8", errors="replace") as fh:
            corpus.append(fh.read())
    blob = "\n".join(corpus)
    uncovered = []
    for s in scripts:
        stem = os.path.basename(s)[:-3]
        camel = "".join(part.capitalize() for part in stem.split("_"))
        if s in blob or stem in blob or camel in blob:
            continue
        uncovered.append(s)
    if uncovered:
        add("coverage", "tests/", f"no test or QA script directly names these scripts (indirect exercise is possible): {uncovered}",
            severity="warning")


# --------------------------------------------------------------------------- 8. scene node paths
NODE_PATH_RE = re.compile(r'\$("?)([A-Za-z0-9_/]+)\1')
NODE_DEF_RE = re.compile(r'^\[node name="([^"]+)"', re.M)


def _scene_nodes(path: str) -> dict[str, set[str]]:
    """Map scene -> set of node paths (dotted/underscored names preserved)."""
    nodes: list[str] = []
    parent_stack: list[tuple[int, str]] = []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            m = NODE_DEF_RE.match(line)
            if not m:
                continue
            name = m.group(1)
            pm = re.search(r'parent="([^"]*)"', line)
            parent = pm.group(1) if pm else ""
            full = f"{parent}/{name}" if parent else name
            nodes.append(full.strip("/"))
    return {"__all__": set(nodes)}  # type: ignore[return-value]


def check_scene_node_paths() -> None:
    """A script's $Path must exist in the scene that instantiates it."""
    scene_script: dict[str, str] = {}
    for s in walk((".tscn",)):
        with open(os.path.join(ROOT, s), "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        for m in SCRIPT_REF_RE.finditer(text):
            scene_script.setdefault(m.group(1), s)
    for script, scene in scene_script.items():
        script_path = os.path.join(ROOT, script)
        if not os.path.exists(script_path) or not os.path.exists(os.path.join(ROOT, scene)):
            continue
        nodes = _scene_nodes(os.path.join(ROOT, scene))["__all__"]
        with open(script_path, "r", encoding="utf-8", errors="replace") as fh:
            src = fh.read()
        for m in NODE_PATH_RE.finditer(src):
            path = m.group(2)
            if path in ("/", "root"):
                continue
            if not any(n == path or n.endswith("/" + path) or path.endswith(n) for n in nodes):
                add("node-path", script, f'${path} not found in {scene}', severity="warning")


# ------------------------------------------------------------------------------------------ main
def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", default="")
    args = ap.parse_args()

    check_res_paths()
    check_uid_sidecars()
    check_autoloads()
    check_imports()
    check_skills()
    check_test_coverage()
    check_scene_node_paths()
    check_orphan_scripts()

    print(f"Kilometer 2 static audit — {ROOT}")
    print(f"  defects : {len(defects)}")
    print(f"  warnings: {len(warnings)}")
    for title, items in (("DEFECTS", defects), ("WARNINGS", warnings)):
        if not items:
            continue
        print(f"\n{title}")
        for it in items:
            print(f"  [{it['kind']}] {it['path']}: {it['message']}")
    if args.json:
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump({"defects": defects, "warnings": warnings}, fh, indent=2)
        print(f"\njson -> {args.json}")
    return 0 if not defects else 2


if __name__ == "__main__":
    sys.exit(main())
