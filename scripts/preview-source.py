#!/usr/bin/env python3
"""Build a SideStore source entry from the actual Preview IPA."""
import datetime
import hashlib
import json
import os
import pathlib
import plistlib
import zipfile

ipa = pathlib.Path("build/XWinCodePreview.ipa")
with zipfile.ZipFile(ipa) as archive:
    info = plistlib.loads(archive.read("Payload/XWinCodePreview.app/Info.plist"))

bundle = info["CFBundleIdentifier"]
version = info["CFBundleShortVersionString"]
build = info["CFBundleVersion"]
if bundle != "dev.xwincode.preview" or version != f"2.1.{build}" or not build.isdecimal():
    raise SystemExit("Unexpected Preview bundle identifier or version")

repo = os.environ["GITHUB_REPOSITORY"]
base = f"https://github.com/{repo}/releases/download/xwincode-preview-v{version}"
icon = f"{base}/icon.png"
source_url = f"https://raw.githubusercontent.com/{repo}/xwincode-preview-feed/source.json"
entry = {
    "version": version,
    "buildVersion": build,
    "date": datetime.datetime.now(datetime.timezone.utc).date().isoformat(),
    "downloadURL": f"{base}/{ipa.name}",
    "size": ipa.stat().st_size,
    "sha256": hashlib.sha256(ipa.read_bytes()).hexdigest(),
    "minOSVersion": info["MinimumOSVersion"],
}
source = {
    "name": "XWinCode Preview",
    "identifier": bundle,
    "sourceURL": source_url,
    "iconURL": icon,
    "apps": [{
        "name": "XWinCode Preview",
        "bundleIdentifier": bundle,
        "developerName": "OnelightCyber and contributors",
        "localizedDescription": "Companion app for live SwiftUI previews from XWinCode on Windows.",
        "iconURL": icon,
        "versions": [entry],
    }],
    "news": [],
}
pathlib.Path("build/source.json").write_text(json.dumps(source, indent=2) + "\n", encoding="utf-8")
pathlib.Path("build/SHA256.txt").write_text(f"{entry['sha256']}  {ipa.name}\n", encoding="utf-8")
print(version)
