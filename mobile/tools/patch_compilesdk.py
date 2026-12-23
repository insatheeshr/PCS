#!/usr/bin/env python3
"""Raise compileSdk to 36 for every Android library (needed by file_picker).

Run from the mobile folder:  python3 tools/patch_compilesdk.py
Safe to run twice.
"""
import pathlib
import sys

MARK = "// PCS: compileSdk 36 for all plugins"
GROOVY = f"""{MARK}
subprojects {{
    afterEvaluate {{ p ->
        if (p.hasProperty("android")) {{
            p.android {{ compileSdkVersion 36 }}
        }}
    }}
}}

"""
KTS = f"""{MARK}
subprojects {{
    afterEvaluate {{
        extensions.findByName("android")?.withGroovyBuilder {{ "compileSdkVersion"(36) }}
    }}
}}

"""

root = pathlib.Path("android")
for name, block in (("build.gradle.kts", KTS), ("build.gradle", GROOVY)):
    f = root / name
    if not f.exists():
        continue
    text = f.read_text()
    if MARK in text:
        print(f"{f}: already patched")
        sys.exit(0)
    idx = text.find("subprojects {")
    text = block + text if idx < 0 else text[:idx] + block + text[idx:]
    f.write_text(text)
    print(f"{f}: patched")
    sys.exit(0)
print("No android/build.gradle found. Run this from the mobile folder.")
sys.exit(1)
