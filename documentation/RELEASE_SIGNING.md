# Historical v0.4.1 — Android signing and release checklist

> Historical export evidence only. See the README for the current source version. Historical exports below are not builds of the current source.

The supplied `k2-v0.4.1-arm64-debug.apk` is an **application-debuggable test APK signed by an Android debug key**, not a production release. Its APK v2/v3 signatures verify; its signing certificate SHA-256 is `0090e895788175c9dc23484d41cca3d70dcd9d6baf2d3196154184d3317edb5a`. It is not a substitute for the owner's release key.

## Create a real release build

1. Obtain the **owner's existing release keystore and alias** if this application has already been distributed. Do not replace an existing signing identity with a freshly generated key or the debug key: updates ordinarily require the original signing identity (or the store's authorized key-upgrade path).
2. Install Godot 4.7.2, matching export templates, a supported JDK and the Android SDK; configure the SDK and JDK paths in Godot's Editor Settings. The delivered build used JDK 21 and Android SDK build-tools/platform 36.
3. Configure the Android preset's **Release**, **Release User** (alias) and **Release Password** locally in the Godot export dialog. Alternatively use `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` in a protected build environment. Godot's current Android exporter expects the key and keystore passwords to match. Keep passwords and the keystore out of shared project files, archives, logs and chat; `.godot/export_credentials.cfg` is local and must not be shared. The shared preset intentionally leaves the keystore fields empty.
4. Run the import and gated QA, then export without debug enabled, for example:

   ```sh
   mkdir -p export/android
   godot --headless --path . --import
   godot --headless --path . --import  # cold-cache font load can need a second pass
   python3 tools/sync_version.py --check
   GODOT_BIN=godot bash qa/ci.sh --gates --json=reports/ci_summary_v0.4.1.json
   godot --headless --path . --export-release 'Android' export/android/k2-v0.4.1-arm64-release.apk
   ```

5. Independently inspect metadata (`aapt dump badging`), confirm **no `application-debuggable`** flag, verify the signing certificate against the owner's intended release certificate (`apksigner verify --verbose --print-certs`), check ZIP alignment, hash the exact final artifact, and install/test it on real Android devices. A successful export command alone is not sufficient.
6. For Google Play, check the current submission and Play App Signing requirements. New applications generally require an Android App Bundle, which Godot generates with the appropriate Gradle build configuration; this project's present preset exports an APK and was not set up or verified for AAB in this delivery. Clear asset permissions and non-commercial licence restrictions before publishing.

Official references: [Godot Android export and signing](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html), [Godot export credentials](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html#configuration-files), and [Android app signing](https://developer.android.com/studio/publish/app-signing).
