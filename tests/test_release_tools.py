#!/usr/bin/env python3
"""Regression tests for the release gate and current-version synchronizer.

They use temporary miniature projects and a fake engine; no real saves or
source files are touched. Run: python3 tests/test_release_tools.py
"""
from __future__ import annotations

import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

FAKE_ENGINE = r'''#!/usr/bin/env python3
import os, pathlib, sys, time
mode = os.environ.get("FAKE_MODE", "ok")
if "--version" in sys.argv:
    print(os.environ.get("FAKE_VERSION", "4.7.2.stable.official.ed1daf0bf"))
    raise SystemExit(0)
if "--import" in sys.argv:
    counter = pathlib.Path("import-count")
    count = int(counter.read_text()) + 1 if counter.exists() else 1
    counter.write_text(str(count))
    if mode == "bad-import-exit":
        print("bad import")
        raise SystemExit(17)
    if mode == "bad-import-error":
        print("ERROR: an unexpected missing scene")
    if mode in ("font-retry", "font-retry-fails") and (count == 1 or mode == "font-retry-fails"):
        print("ERROR: Cannot open file 'res://.godot/imported/Estedad-Medium.ttf-abcdef.fontdata'.")
        print("ERROR: Failed loading resource: res://.godot/imported/Estedad-Medium.ttf-abcdef.fontdata.")
        print("ERROR: Failed loading resource: res://assets/fonts/Estedad-Medium.ttf.")
        print("ERROR: Error loading custom project font 'res://assets/fonts/Estedad-Medium.ttf'")
    raise SystemExit(0)
if mode == "hang":
    time.sleep(8)
if mode == "empty":
    raise SystemExit(0)
print("  [PASS] fake_assertion")
if mode == "engine-error":
    print("ERROR: unexpected engine failure")
if mode == "script-error":
    print("SCRIPT ERROR: unexpected script failure")
if mode == "toolkit-errors":
    for message in ("K2_TOOLKIT_PROBE_ERROR", "K2_TOOLKIT_ATTRIBUTION", "K2_TOOLKIT_REPEAT"):
        print("ERROR: " + message)
if mode == "toolkit-unknown":
    print("ERROR: K2_TOOLKIT_INTRUDER")
if mode == "fail-line":
    print("  [FAIL] fake_failure")
'''


class GateTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory(prefix="k2-gate-test-")
        self.root = Path(self.tmp.name)
        (self.root / "qa").mkdir()
        (self.root / "tests").mkdir()
        (self.root / ".godot").mkdir()
        shutil.copy2(ROOT / "qa/ci.sh", self.root / "qa/ci.sh")
        (self.root / "tests/test_probe.gd").write_text("# fixture\n", encoding="utf-8")
        self.engine = self.root / "fake_godot"
        self.engine.write_text(FAKE_ENGINE, encoding="utf-8")
        self.engine.chmod(0o755)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def gate(self, mode: str = "ok", *args: str, version: str | None = None) -> subprocess.CompletedProcess[str]:
        env = os.environ.copy()
        env.update(GODOT_BIN=str(self.engine), FAKE_MODE=mode)
        if version is not None:
            env["FAKE_VERSION"] = version
        return subprocess.run(
            ["bash", "qa/ci.sh", "--no-smoke", "--json=reports/gate.json", *args],
            cwd=self.root, env=env, text=True, capture_output=True, timeout=15,
        )

    def summary(self) -> dict:
        return json.loads((self.root / "reports/gate.json").read_text(encoding="utf-8"))

    def test_green_real_check_passes(self) -> None:
        result = self.gate()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.summary()["entrypoints"][0]["status"], "ok")

    def test_zero_exit_with_engine_error_is_red(self) -> None:
        result = self.gate("engine-error")
        self.assertNotEqual(result.returncode, 0)
        row = self.summary()["entrypoints"][0]
        self.assertEqual((row["engine_errors"], row["status"]), (1, "FAIL"))

    def test_script_error_and_explicit_failure_are_red(self) -> None:
        for mode in ("script-error", "fail-line"):
            with self.subTest(mode=mode):
                self.assertNotEqual(self.gate(mode).returncode, 0)

    def test_zero_checks_and_empty_filter_are_red(self) -> None:
        self.assertNotEqual(self.gate("empty").returncode, 0)
        self.assertEqual(self.summary()["entrypoints"][0]["status"], "FAIL")
        self.assertNotEqual(self.gate("ok", "-k", "no-such-test").returncode, 0)
        self.assertEqual(self.summary()["bad_entrypoints"], 1)

    def test_timeout_is_reported_as_timeout(self) -> None:
        result = self.gate("hang", "--timeout=1")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.summary()["entrypoints"][0]["status"], "TIMEOUT")

    def test_expected_toolkit_errors_are_narrowly_scoped(self) -> None:
        self.assertNotEqual(self.gate("toolkit-errors").returncode, 0, "must not mask errors in other suites")
        (self.root / "tests/test_probe.gd").rename(self.root / "tests/test_qa_toolkit.gd")
        self.assertEqual(self.gate("toolkit-errors").returncode, 0)
        self.assertNotEqual(self.gate("toolkit-unknown").returncode, 0)

    def test_import_nonzero_or_unexpected_error_is_red(self) -> None:
        for mode in ("bad-import-exit", "bad-import-error"):
            with self.subTest(mode=mode):
                self.assertNotEqual(self.gate(mode, "--import").returncode, 0)
                self.assertFalse((self.root / "reports/gate.json").exists())

    def test_exact_cold_font_errors_require_clean_retry(self) -> None:
        result = self.gate("font-retry", "--import")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual((self.root / "import-count").read_text(), "2")
        (self.root / "import-count").unlink()
        self.assertNotEqual(self.gate("font-retry-fails", "--import").returncode, 0)

    def test_wrong_engine_version_is_environment_error(self) -> None:
        result = self.gate("ok", version="4.8.stable.official.other")
        self.assertEqual(result.returncode, 2)
        self.assertIn("requires Godot 4.7.2-stable", result.stderr)


class VersionTests(unittest.TestCase):
    FILES = (
        "tools/sync_version.py", "scripts/ui/version_info.gd", "export_presets.cfg",
        "README.md", "PROJECT_INDEX.md", "AGENTS.md", "documentation/ARCHITECTURE.md",
        "documentation/TESTING.md", "CHANGELOG.md",
    )

    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory(prefix="k2-version-test-")
        self.root = Path(self.tmp.name)
        for name in self.FILES:
            target = self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / name, target)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def sync(self, *args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run([sys.executable, "tools/sync_version.py", *args],
                              cwd=self.root, text=True, capture_output=True, timeout=10)

    def test_clean_metadata_passes(self) -> None:
        result = self.sync("--check")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_stable_readme_drift_is_detected_and_healed(self) -> None:
        path = self.root / "README.md"
        text = path.read_text(encoding="utf-8")
        text, count = re.subn(r'(?m)^(Current release: \*\*)v\d+\.\d+\.\d+', r'\g<1>v9.9.9', text)
        self.assertEqual(count, 1)
        path.write_text(text, encoding="utf-8")
        self.assertNotEqual(self.sync("--check").returncode, 0)
        self.assertEqual(self.sync().returncode, 0)
        self.assertEqual(self.sync("--check").returncode, 0)
        self.assertNotIn("Current release: **v9.9.9", path.read_text(encoding="utf-8"))

    def test_android_windows_and_other_active_docs_are_checked(self) -> None:
        version_src = (self.root / "scripts/ui/version_info.gd").read_text(encoding="utf-8")
        code = re.search(r'(?m)^const CODE := (\d+)$', version_src).group(1)
        wrong = "3" if code != "3" else "2"
        persian = lambda n: n.translate(str.maketrans("0123456789", "۰۱۲۳۴۵۶۷۸۹"))
        changes = {
            "export_presets.cfg": (f'version/code={code}', f'version/code={wrong}'),
            "PROJECT_INDEX.md": (f' / code `{code}`)', f' / code `{wrong}`)'),
            "AGENTS.md": (f'(کد {persian(code)})', f'(کد {persian(wrong)})'),
            "documentation/ARCHITECTURE.md": (f' / code {code});', f' / code {wrong});'),
            "documentation/TESTING.md": (f'Android `versionCode` **{code}**', f'Android `versionCode` **{wrong}**'),
        }
        for name, (old, new) in changes.items():
            with self.subTest(name=name):
                path = self.root / name
                text = path.read_text(encoding="utf-8")
                self.assertIn(old, text)
                path.write_text(text.replace(old, new, 1), encoding="utf-8")
                self.assertNotEqual(self.sync("--check").returncode, 0)
                self.assertEqual(self.sync().returncode, 0)
                self.assertEqual(self.sync("--check").returncode, 0)

    def test_every_export_metadata_field_detects_drift(self) -> None:
        path = self.root / "export_presets.cfg"
        originals = path.read_text(encoding="utf-8")
        replacements = {
            r'(?m)^version/name="[^"]+"$': 'version/name="v9.9.9"',
            r'(?m)^export_path="export/android/k2-[^"]+-arm64\.apk"$': 'export_path="export/android/k2-v9.9.9-arm64.apk"',
            r'(?m)^application/file_description="[^"]+"$': 'application/file_description="Kilometer 2 (v9.9.9)"',
            r'(?m)^application/file_version="[^"]+"$': 'application/file_version="9.9.9.9"',
            r'(?m)^application/product_version="[^"]+"$': 'application/product_version="9.9.9.9"',
        }
        for pattern, replacement in replacements.items():
            with self.subTest(pattern=pattern):
                drifted, count = re.subn(pattern, replacement, originals)
                self.assertEqual(count, 1)
                path.write_text(drifted, encoding="utf-8")
                self.assertNotEqual(self.sync("--check").returncode, 0)
                self.assertEqual(self.sync().returncode, 0)
                self.assertEqual(path.read_text(encoding="utf-8"), originals)

    def test_missing_or_duplicate_fields_fail_instead_of_false_green(self) -> None:
        preset = self.root / "export_presets.cfg"
        original = preset.read_text(encoding="utf-8")
        preset.write_text(re.sub(r'(?m)^version/name=.*\n', '', original), encoding="utf-8")
        self.assertNotEqual(self.sync("--check").returncode, 0)
        preset.write_text(original + '\nversion/name="v0.0.0"\n', encoding="utf-8")
        self.assertNotEqual(self.sync("--check").returncode, 0)
        preset.write_text(original, encoding="utf-8")
        readme = self.root / "README.md"
        readme.write_text(readme.read_text(encoding="utf-8").replace("<!-- k2-release -->", ""), encoding="utf-8")
        self.assertNotEqual(self.sync("--check").returncode, 0)

    def test_bump_updates_current_metadata_not_history(self) -> None:
        version = self.root / "scripts/ui/version_info.gd"
        text = version.read_text(encoding="utf-8")
        text = re.sub(r'(?m)^const BASE := "[^"]+"$', 'const BASE := "v9.8.7"', text)
        text = re.sub(r'(?m)^const TRACK := "[^"]*"$', 'const TRACK := "stable"', text)
        text = re.sub(r'(?m)^const CODE := \d+$', 'const CODE := 321', text)
        version.write_text(text, encoding="utf-8")
        changelog_before = (self.root / "CHANGELOG.md").read_bytes()
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.sync("--check").returncode, 0)
        self.assertEqual((self.root / "CHANGELOG.md").read_bytes(), changelog_before)
        preset = (self.root / "export_presets.cfg").read_text(encoding="utf-8")
        self.assertIn('version/name="v9.8.7 stable"', preset)
        self.assertIn('export_path="export/android/k2-v9.8.7-stable-arm64.apk"', preset)
        self.assertIn('application/product_version="9.8.7.321"', preset)
        self.assertIn("(v0.3.3)", (self.root / "README.md").read_text(encoding="utf-8"))

    def test_empty_track_has_no_suffix_or_dangling_space(self) -> None:
        version = self.root / "scripts/ui/version_info.gd"
        text = version.read_text(encoding="utf-8")
        base = re.search(r'(?m)^const BASE := "([^"]+)"$', text).group(1)
        text = re.sub(r'(?m)^const TRACK := "[^"]*"$', 'const TRACK := ""', text)
        version.write_text(text, encoding="utf-8")
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.sync("--check").returncode, 0)
        preset = (self.root / "export_presets.cfg").read_text(encoding="utf-8")
        self.assertIn(f'version/name="{base}"', preset)
        self.assertIn(f'export_path="export/android/k2-{base}-arm64.apk"', preset)


class StaticAuditTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        spec = importlib.util.spec_from_file_location("k2_audit", ROOT / "tools/audit_project.py")
        cls.audit = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.audit)

    def test_expected_absence_only_exempts_the_exact_negative_test_reference(self) -> None:
        src = 'check(not FileAccess.file_exists("res://retired.png"), "removed")'
        self.assertEqual(self.audit.gd_resource_refs(src, True), [])
        self.assertEqual(self.audit.gd_resource_refs(src, False), ["retired.png"])
        mixed = src + '; load("res://retired.png")'
        self.assertEqual(self.audit.gd_resource_refs(mixed, True), ["retired.png"])
        directory = 'check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://gone")))'
        self.assertEqual(self.audit.gd_resource_refs(directory, True), [])
        positive = 'check(FileAccess.file_exists("res://missing.png"))'
        self.assertEqual(self.audit.gd_resource_refs(positive, True), ["missing.png"])

    def test_coverage_corpus_excludes_production_scripts(self) -> None:
        # A script's own class_name must not count as a test reference to itself.
        with tempfile.TemporaryDirectory(prefix="k2-audit-test-") as tmp:
            original_root = self.audit.ROOT
            try:
                self.audit.ROOT = tmp
                root = Path(tmp)
                (root / "scripts").mkdir()
                (root / "tests").mkdir()
                (root / "scripts/unique_widget.gd").write_text("class_name UniqueWidget\n", encoding="utf-8")
                self.audit.warnings.clear()
                self.audit.check_test_coverage()
                self.assertEqual(len(self.audit.warnings), 1)
                self.assertIn("unique_widget.gd", self.audit.warnings[0]["message"])
                (root / "tests/test_widget.gd").write_text("var obj: UniqueWidget\n", encoding="utf-8")
                self.audit.warnings.clear()
                self.audit.check_test_coverage()
                self.assertEqual(self.audit.warnings, [])
            finally:
                self.audit.ROOT = original_root
                self.audit.warnings.clear()


if __name__ == "__main__":
    unittest.main(verbosity=2)
