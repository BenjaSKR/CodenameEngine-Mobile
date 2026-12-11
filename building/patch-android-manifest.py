#!/usr/bin/env python3
"""Add to lime's Android manifest template what scripts need to open / install other apps:
  * REQUEST_INSTALL_PACKAGES  (Android only opens the installer for apps that declare it)
  * <queries> for the packages the mods open (so getLaunchIntentForPackage can see them)
Idempotent. Usage: patch-android-manifest.py <lime checkout dir> [package ...]
"""
import glob, os, sys

lime = sys.argv[1] if len(sys.argv) > 1 else '.haxelib/lime/git'
packages = sys.argv[2:] or ['com.bikinihorrors.abuela']

files = glob.glob(os.path.join(lime, 'templates', 'android', '**', 'AndroidManifest.xml'), recursive=True)
if not files:
    print('! no AndroidManifest.xml template found under', lime)
    sys.exit(0)

for path in files:
    s = open(path, encoding='utf-8').read()
    add = ''
    if 'REQUEST_INSTALL_PACKAGES' not in s:
        add += '\t<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />\n'
    missing = [p for p in packages if 'android:name="%s"' % p not in s]
    if missing:
        add += '\t<queries>\n' + ''.join('\t\t<package android:name="%s" />\n' % p for p in missing) + '\t</queries>\n'
    if not add:
        print('already patched:', path)
        continue
    i = s.find('<application')
    if i < 0:
        print('! no <application> in', path)
        continue
    line_start = s.rfind('\n', 0, i) + 1
    s = s[:line_start] + add + s[line_start:]
    open(path, 'w', encoding='utf-8').write(s)
    print('patched', path)
    print(add)
