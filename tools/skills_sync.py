#!/usr/bin/env python3
"""Kilometer 2 — agent-skill manager (install / verify / mirror / lock).

The repo keeps two mirrored skill trees (`.agents/skills` for generic agents,
`.claude/skills` for Claude Code) and a `skills-lock.json` recording where each
skill came from. Before this script the lock could not be verified: none of the
26 recorded hashes matched any file on disk, and 6 installed skills were not
tracked at all. This tool makes the rule explicit and checkable:

    computedHash = sha256( <skill dir>/SKILL.md )          # UTF-8 file bytes, LF

Commands
    python3 tools/skills_sync.py check                # verify + parity (exit 2 on drift)
    python3 tools/skills_sync.py lock                 # regenerate every hash from disk
    python3 tools/skills_sync.py mirror               # .agents/skills -> .claude/skills
    python3 tools/skills_sync.py list                 # tracked vs installed
    python3 tools/skills_sync.py install <owner/repo> <skillPath> [--name N] [--ref main]
    python3 tools/skills_sync.py update [--dry-run]   # re-fetch tracked skills, report drift

`install` pulls SKILL.md plus every file under the skill directory from GitHub,
writes it into both trees, and records the hash in the lock.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TREES = (".agents/skills", ".claude/skills")
LOCK = os.path.join(ROOT, "skills-lock.json")
API = "https://api.github.com"
RAW = "https://raw.githubusercontent.com"


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def load_lock() -> dict:
    if not os.path.exists(LOCK):
        return {"version": 2, "skills": {}}
    with open(LOCK, "r", encoding="utf-8") as fh:
        return json.load(fh)


def save_lock(lock: dict) -> None:
    lock["skills"] = {k: lock["skills"][k] for k in sorted(lock["skills"])}
    with open(LOCK, "w", encoding="utf-8") as fh:
        json.dump(lock, fh, indent=2)
        fh.write("\n")


def installed(tree: str) -> list[str]:
    base = os.path.join(ROOT, tree)
    if not os.path.isdir(base):
        return []
    return sorted(d for d in os.listdir(base) if os.path.isdir(os.path.join(base, d)))


def front_matter(path: str) -> dict:
    meta = {}
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        lines = fh.read(1200).splitlines()
    if not lines or lines[0].strip() != "---":
        return meta
    for line in lines[1:]:
        if line.strip() == "---":
            break
        if ":" in line:
            k, v = line.split(":", 1)
            meta[k.strip()] = v.strip()
    return meta


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "k2-skills-sync"})
    with urllib.request.urlopen(req, timeout=45) as resp:
        return resp.read()


def repo_tree(repo: str, ref: str) -> list[dict]:
    data = json.loads(fetch(f"{API}/repos/{repo}/git/trees/{ref}?recursive=1"))
    if data.get("truncated"):
        print("  ! github tree truncated; only the skill dir is used")
    return data.get("tree", [])


# --------------------------------------------------------------------------- commands
def cmd_check(_args) -> int:
    lock = load_lock()["skills"]
    bad = 0
    for tree in TREES:
        names = installed(tree)
        print(f"{tree}: {len(names)} skills")
        for name in names:
            skill_md = os.path.join(ROOT, tree, name, "SKILL.md")
            if not os.path.exists(skill_md):
                print(f"  DEFECT {name}: SKILL.md missing")
                bad += 1
                continue
            meta = front_matter(skill_md)
            if "name" not in meta:
                print(f"  DEFECT {name}: front matter has no name:")
                bad += 1
            if "description" not in meta:
                print(f"  WARN   {name}: front matter has no description:")
    a, c = installed(TREES[0]), installed(TREES[1])
    if a != c:
        print(f"  DEFECT trees differ: only-agents={sorted(set(a) - set(c))} "
              f"only-claude={sorted(set(c) - set(a))}")
        bad += 1
    for name in a:
        if name not in lock:
            print(f"  DEFECT {name}: installed but not tracked in skills-lock.json")
            bad += 1
            continue
        want = lock[name]["computedHash"]
        got = sha256_file(os.path.join(ROOT, TREES[0], name, "SKILL.md"))
        if want != got:
            print(f"  DRIFT  {name}: lock={want[:12]} disk={got[:12]} "
                  f"(run: python3 tools/skills_sync.py lock)")
            bad += 1
    for name in sorted(set(lock) - set(a)):
        print(f"  DEFECT {name}: tracked but not installed")
        bad += 1
    print(f"\nCHECK: {'clean' if bad == 0 else str(bad) + ' problem(s)'}")
    return 0 if bad == 0 else 2


def cmd_lock(_args) -> int:
    lock = load_lock()
    skills = lock.setdefault("skills", {})
    for name in installed(TREES[0]):
        skill_md = os.path.join(ROOT, TREES[0], name, "SKILL.md")
        if not os.path.exists(skill_md):
            continue
        entry = skills.setdefault(name, {"source": "local", "sourceType": "local",
                                        "skillPath": f".agents/skills/{name}/SKILL.md"})
        entry["computedHash"] = sha256_file(skill_md)
        meta = front_matter(skill_md)
        entry["version"] = meta.get("version", entry.get("version", "unversioned"))
    save_lock(lock)
    print(f"LOCK: {len(skills)} skills hashed (sha256 of SKILL.md)")
    return 0


def cmd_mirror(_args) -> int:
    src = os.path.join(ROOT, TREES[0])
    dst = os.path.join(ROOT, TREES[1])
    os.makedirs(dst, exist_ok=True)
    for name in installed(TREES[0]):
        s, d = os.path.join(src, name), os.path.join(dst, name)
        if os.path.isdir(d):
            shutil.rmtree(d)
        shutil.copytree(s, d)
    for name in sorted(set(installed(TREES[1])) - set(installed(TREES[0]))):
        print(f"  - removing stale mirror entry {name}")
        shutil.rmtree(os.path.join(dst, name))
    print(f"MIRROR: {len(installed(TREES[0]))} skills -> {TREES[1]}")
    return 0


def cmd_list(_args) -> int:
    lock = load_lock()["skills"]
    names = installed(TREES[0])
    print(f"{len(names)} installed / {len(lock)} tracked")
    for name in names:
        src = lock.get(name, {}).get("source", "—")
        print(f"  {name:48s} {src}")
    return 0


def cmd_install(args) -> int:
    repo, skill_path = args.repo, args.skill_path
    ref = args.ref
    name = args.name or os.path.basename(skill_path.rstrip("/"))
    tree = repo_tree(repo, ref)
    prefix = skill_path.rstrip("/") + "/"
    files = [t["path"] for t in tree if t["type"] == "blob" and t["path"].startswith(prefix)]
    if not files:
        print(f"FETCH: no files under {skill_path} in {repo}@{ref}")
        return 2
    for tree_name in TREES:
        dest_root = os.path.join(ROOT, tree_name, name)
        for path in files:
            rel = path[len(prefix):]
            dest = os.path.join(dest_root, rel)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            with open(dest, "wb") as fh:
                fh.write(fetch(f"{RAW}/{repo}/{ref}/{path}"))
        print(f"  installed {tree_name}/{name}: {len(files)} file(s)")
    lock = load_lock()
    lock.setdefault("skills", {})[name] = {
        "source": repo,
        "sourceType": "github",
        "skillPath": prefix + "SKILL.md",
        "computedHash": sha256_file(os.path.join(ROOT, TREES[0], name, "SKILL.md")),
    }
    save_lock(lock)
    print(f"LOCK: {name} -> {repo} ({TREES[0]}/{name})")
    return 0


def cmd_update(args) -> int:
    lock = load_lock()["skills"]
    drift = 0
    for name, meta in lock.items():
        if meta.get("sourceType") != "github":
            continue
        repo, path = meta["source"], meta["skillPath"]
        prefix = path.rsplit("/", 1)[0] + "/"
        try:
            tree = repo_tree(repo, "main")
        except urllib.error.URLError as exc:
            print(f"  ! {name}: {exc}")
            continue
        files = [t["path"] for t in tree if t["type"] == "blob" and t["path"].startswith(prefix)]
        changed = []
        for p in files:
            rel = p[len(prefix):]
            local = os.path.join(ROOT, TREES[0], name, rel)
            try:
                remote = fetch(f"{RAW}/{repo}/main/{p}")
            except urllib.error.URLError:
                continue
            if not os.path.exists(local) or open(local, "rb").read() != remote:
                changed.append(rel)
        if changed:
            drift += 1
            print(f"  DRIFT {name}: {len(changed)} file(s) differ upstream: {changed[:4]}")
            if not args.dry_run:
                for p in files:
                    rel = p[len(prefix):]
                    for tree_name in TREES:
                        dest = os.path.join(ROOT, tree_name, name, rel)
                        os.makedirs(os.path.dirname(dest), exist_ok=True)
                        with open(dest, "wb") as fh:
                            fh.write(fetch(f"{RAW}/{repo}/main/{p}"))
                meta["computedHash"] = sha256_file(
                    os.path.join(ROOT, TREES[0], name, "SKILL.md"))
    if not args.dry_run and drift:
        save_lock(lock)
    print(f"UPDATE: {drift} skill(s) stale{' (dry run)' if args.dry_run else ''}")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("check").set_defaults(func=cmd_check)
    sub.add_parser("lock").set_defaults(func=cmd_lock)
    sub.add_parser("mirror").set_defaults(func=cmd_mirror)
    sub.add_parser("list").set_defaults(func=cmd_list)
    p_inst = sub.add_parser("install")
    p_inst.add_argument("repo")
    p_inst.add_argument("skill_path")
    p_inst.add_argument("--name", default="")
    p_inst.add_argument("--ref", default="main")
    p_inst.set_defaults(func=cmd_install)
    p_upd = sub.add_parser("update")
    p_upd.add_argument("--dry-run", action="store_true")
    p_upd.set_defaults(func=cmd_update)
    args = ap.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
