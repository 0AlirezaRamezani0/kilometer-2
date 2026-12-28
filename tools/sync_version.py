#!/usr/bin/env python3
"""Synchronize current release metadata from scripts/ui/version_info.gd.

    python3 tools/sync_version.py          # update presets and current docs
    python3 tools/sync_version.py --check  # fail on drift, missing or ambiguous markers

Historical version references (e.g. CHANGELOG.md) are deliberately untouched.
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION_GD = ROOT / "scripts/ui/version_info.gd"
PRESET = ROOT / "export_presets.cfg"


def read_version() -> tuple[str, str, str]:
    src = VERSION_GD.read_text(encoding="utf-8")
    base = re.search(r'^const BASE := "([^"]+)"$', src, re.M)
    track = re.search(r'^const TRACK := "([^"]*)"$', src, re.M)
    code = re.search(r'^const CODE := (\d+)$', src, re.M)
    if not (base and track and code):
        raise SystemExit("version_info.gd: BASE/TRACK/CODE constants not found")
    base_version = base.group(1)
    if not re.fullmatch(r"v\d+\.\d+\.\d+(\.\d+)?", base_version):
        raise SystemExit(f"version_info.gd: expected BASE like v0.3.4, got {base_version!r}")
    if track.group(1) and not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9.-]*", track.group(1)):
        raise SystemExit("version_info.gd: TRACK contains invalid characters")
    if int(code.group(1)) <= 0:
        raise SystemExit("version_info.gd: CODE must be positive")
    # Human-facing release names use a space, as in "v0.3.4 stable".
    build = f"{base_version} {track.group(1)}" if track.group(1) else base_version
    return build, code.group(1), f"{base_version[1:]}.{code.group(1)}"


def replace_one(text: str, pattern: str, replacement: str, label: str) -> str:
    healed, count = re.subn(pattern, lambda _m: replacement, text, flags=re.M)
    if count != 1:
        raise SystemExit(f"{label}: expected exactly one version field/marker, found {count}")
    return healed


def expected_files(build: str, code: str, windows_version: str) -> dict[Path, str]:
    text = PRESET.read_text(encoding="utf-8")
    # Keep filenames shell-friendly while retaining the exact readable label.
    file_build = build.replace(" ", "-")
    fields = [
        (r'^version/code=\d+$', f'version/code={code}', 'Android version/code'),
        (r'^version/name="[^"]*"$', f'version/name="{build}"', 'Android version/name'),
        (r'^export_path="export/android/k2-[^"]*-arm64\.apk"$', f'export_path="export/android/k2-{file_build}-arm64.apk"', 'Android export path'),
        (r'^application/file_description="Kilometer 2 \([^)]*\)"$', f'application/file_description="Kilometer 2 ({build})"', 'Windows description'),
        (r'^application/file_version="[0-9.]+"$', f'application/file_version="{windows_version}"', 'Windows file version'),
        (r'^application/product_version="[0-9.]+"$', f'application/product_version="{windows_version}"', 'Windows product version'),
    ]
    for pattern, replacement, label in fields:
        text = replace_one(text, pattern, replacement, f"{PRESET.name}: {label}")
    result = {PRESET: text}

    release_line = (f'Current release: **{build}** · Android `versionCode` **{code}** · '
                    f'Windows metadata **{windows_version}**. <!-- k2-release -->')
    persian_code = code.translate(str.maketrans("0123456789", "۰۱۲۳۴۵۶۷۸۹"))
    doc_fields = [
        ("README.md", r'^Current release: .* <!-- k2-release -->$', release_line),
        ("PROJECT_INDEX.md", r'^# Kilometer 2 — AI Agent Project Index \(`[^`]+` / code `\d+`\)$',
         f'# Kilometer 2 — AI Agent Project Index (`{build}` / code `{code}`)'),
        ("AGENTS.md", r'^\| نسخه فعلی سورس \| .* \|$',
         f'| نسخه فعلی سورس | `{build}` (کد {persian_code}) |'),
        ("documentation/ARCHITECTURE.md", r'^\| `export_presets\.cfg` \| .* \|$',
         f'| `export_presets.cfg` | Android preset (`k2-{file_build}-arm64.apk`, `{build}` / code {code}); excludes `tests/`, `tools/`, `qa/`, `reports/` |'),
        ("documentation/TESTING.md", r'^Current release: .* <!-- k2-release -->$', release_line),
    ]
    for relative, pattern, replacement in doc_fields:
        path = ROOT / relative
        if not path.is_file():
            raise SystemExit(f"missing current documentation file: {relative}")
        result[path] = replace_one(path.read_text(encoding="utf-8"), pattern, replacement, relative)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    build, code, windows_version = read_version()
    expected = expected_files(build, code, windows_version)
    changed = [path for path, text in expected.items() if path.read_text(encoding="utf-8") != text]
    if args.check:
        if changed:
            print("OUT OF SYNC: " + ", ".join(str(p.relative_to(ROOT)) for p in changed) + f" (expected {build})")
            return 1
        print(f"OK: current release metadata reports {build} (Android {code}, Windows {windows_version})")
        return 0
    for path in changed:
        path.write_text(expected[path], encoding="utf-8")
    print(f"version {build} (Android {code}, Windows {windows_version}); updated: " +
          (", ".join(str(p.relative_to(ROOT)) for p in changed) if changed else "nothing"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
