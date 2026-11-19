"""Write manifest.json, SHA256SUMS and notes.md for a Babel Host release.

Usage: python3 tool/babel_manifest.py <dist dir> <pubspec.yaml>

The website reads manifest.json from its download directory to answer
/api/client/version and to fill the download page.
"""
import hashlib
import json
import pathlib
import re
import sys

KEYS = {
    'android-arm64-v8a.apk': 'android-arm64',
    'android-armeabi-v7a.apk': 'android-armv7',
    'android-x86_64.apk': 'android-x86_64',
    'windows-amd64-setup.exe': 'windows-setup',
    'windows-amd64.zip': 'windows-zip',
    'macos-arm64.dmg': 'macos-arm64',
    'macos-amd64.dmg': 'macos-amd64',
}


def main() -> None:
    dist = pathlib.Path(sys.argv[1])
    pubspec = pathlib.Path(sys.argv[2]).read_text()
    match = re.search(r'^version:\s*([0-9][^+\s]*)(?:\+(\d+))?', pubspec, re.M)
    if not match:
        raise SystemExit('no version in pubspec.yaml')
    version, build = match.group(1), int(match.group(2) or 0)

    files = {}
    sums = []
    for path in sorted(dist.iterdir()):
        if not path.is_file():
            continue
        name = path.name
        for suffix, key in KEYS.items():
            if name.endswith(f'-{version}-{suffix}'):
                files[key] = name
        if name not in ('manifest.json', 'SHA256SUMS', 'notes.md'):
            sums.append(f'{hashlib.sha256(path.read_bytes()).hexdigest()}  {name}')

    missing = [key for key in ('android-arm64', 'windows-setup', 'macos-arm64') if key not in files]
    if missing:
        raise SystemExit(f'missing release files for {missing}; dist has {sorted(p.name for p in dist.iterdir())}')

    notes_file = pathlib.Path('release-notes.md')
    notes = notes_file.read_text().strip() if notes_file.exists() else ''
    (dist / 'notes.md').write_text((notes or f'Babel Host {version}') + '\n')
    (dist / 'SHA256SUMS').write_text('\n'.join(sums) + '\n')
    (dist / 'manifest.json').write_text(json.dumps(
        {'version': version, 'build': build, 'notes': notes, 'files': files},
        ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(files, indent=2))


main()
