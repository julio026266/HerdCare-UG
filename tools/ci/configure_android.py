"""Apply the README's "Android setup" to a freshly generated android/ folder.

Run after `flutter create . --platforms android`:
    python3 tools/ci/configure_android.py

- AndroidManifest.xml: permissions (internet, location, microphone, notifications, boot),
  queries for phone calls and web links, the reminder receivers, and the app name.
- app/build.gradle.kts: minSdk 24, compileSdk at least 35, core library desugaring
  (needed by flutter_local_notifications).
Safe to run more than once.
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parents[2] / "android"
manifest = root / "app/src/main/AndroidManifest.xml"
gradle = root / "app/build.gradle.kts"
if not manifest.exists() or not gradle.exists():
    sys.exit("android/ not found: run `flutter create . --platforms android` first")

# ---------------------------------------------------------------- manifest
m = manifest.read_text()

permissions = [
    "android.permission.INTERNET",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.ACCESS_COARSE_LOCATION",
    "android.permission.RECORD_AUDIO",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
]
missing = [p for p in permissions if p not in m]
if missing:
    lines = "".join(f'\n    <uses-permission android:name="{p}"/>' for p in missing)
    m = re.sub(r"(<manifest\b[^>]*>)", lambda x: x.group(1) + lines, m, count=1)

intents = """
        <intent>
            <action android:name="android.intent.action.DIAL" />
            <data android:scheme="tel" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>"""
if 'android:scheme="tel"' not in m:
    if "<queries>" in m:
        m = m.replace("<queries>", "<queries>" + intents, 1)
    else:
        m = m.replace("</manifest>", "    <queries>" + intents + "\n    </queries>\n</manifest>", 1)

receivers = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
if "ScheduledNotificationReceiver" not in m:
    m = m.replace("</application>", receivers + "    </application>", 1)

m = re.sub(r'android:label="[^"]*"', 'android:label="HerdCare UG"', m, count=1)
manifest.write_text(m)

# ---------------------------------------------------------------- gradle
g = gradle.read_text()

g = re.sub(r"minSdk\s*=\s*[^\n]+", "minSdk = 24", g, count=1)
g = re.sub(r"compileSdk\s*=\s*flutter\.compileSdkVersion", "compileSdk = maxOf(flutter.compileSdkVersion, 35)", g, count=1)

if "isCoreLibraryDesugaringEnabled" not in g:
    if "compileOptions {" in g:
        g = g.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    else:
        g = re.sub(r"(android\s*\{)", r"\1\n    compileOptions {\n        isCoreLibraryDesugaringEnabled = true\n    }", g, count=1)

if "desugar_jdk_libs" not in g:
    g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'

gradle.write_text(g)

# ---------------------------------------------------------------- root gradle
# Android lint's release check ("lintVital") crashes on the image_picker plugin's Java docs
# (a bug in lint, not in the app). Skip that check in the test build.
root_gradle = root / "build.gradle.kts"
rg = root_gradle.read_text()
if "lintVital" not in rg:
    rg += """
// HerdCare test build: skip Android lint's release check (it crashes on a plugin's sources).
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) enabled = false
    }
}
"""
    root_gradle.write_text(rg)

print("Android configured:")
print("  permissions added:", len(missing))
print("  minSdk 24, desugaring on, app name HerdCare UG, release lint check off")
