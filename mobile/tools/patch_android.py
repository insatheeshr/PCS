#!/usr/bin/env python3
"""Run once, from the mobile/ folder, after `flutter create`.

Adds what the app needs to the generated Android project:
  * internet + location permissions
  * permission to talk to the server over plain http:// (home network / Synology)
  * phone-call and web-link support for the Call and Open in Maps buttons
  * minSdk 23 (needed by the secure storage package)
It is safe to run more than once.
"""
import pathlib
import re
import sys

root = pathlib.Path("android/app")
manifest = root / "src/main/AndroidManifest.xml"
if not manifest.exists():
    sys.exit("Run this from the mobile/ folder after `flutter create` (android/ folder not found).")

m = manifest.read_text()

perms = [
    "android.permission.INTERNET",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.ACCESS_COARSE_LOCATION",
]
add = "".join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in m)
if add:
    m = re.sub(r"(<manifest[^>]*>\n)", lambda mo: mo.group(1) + add, m, count=1)

if "usesCleartextTraffic" not in m:
    m = m.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)

m = re.sub(r'android:label="[^"]*"', 'android:label="PCS"', m, count=1)

queries = (
    '        <intent>\n            <action android:name="android.intent.action.VIEW"/>\n'
    '            <data android:scheme="tel"/>\n        </intent>\n'
    '        <intent>\n            <action android:name="android.intent.action.VIEW"/>\n'
    '            <data android:scheme="https"/>\n        </intent>\n'
)
if 'android:scheme="tel"' not in m:
    if "</queries>" in m:
        m = m.replace("</queries>", queries + "    </queries>", 1)
    else:
        m = m.replace("</manifest>", "    <queries>\n" + queries + "    </queries>\n</manifest>", 1)

# Text messages (renewal reminders). Safe to run again.
sms = ('        <intent>\n            <action android:name="android.intent.action.SENDTO"/>\n'
       '            <data android:scheme="sms"/>\n        </intent>\n')
if 'android:scheme="sms"' not in m:
    if "</queries>" in m:
        m = m.replace("</queries>", sms + "    </queries>", 1)
    else:
        m = m.replace("</manifest>", "    <queries>\n" + sms + "    </queries>\n</manifest>", 1)

manifest.write_text(m)
print("Updated", manifest)

for name in ("build.gradle.kts", "build.gradle"):
    f = root / name
    if not f.exists():
        continue
    g = f.read_text()
    new = "minSdk = 23" if name.endswith(".kts") else "minSdkVersion 23"
    g2 = re.sub(r"minSdk(Version)?\s*=?\s*flutter\.minSdkVersion", new, g)
    if g2 != g:
        f.write_text(g2)
        print("Set minSdk 23 in", f)
    else:
        print("minSdk line in", f, "left as it was (already changed or different)")
print("Done.")
