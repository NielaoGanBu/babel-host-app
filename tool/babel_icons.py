"""Regenerate the client icons with ImageMagick, then run tool/generate_status_icons.dart for the tray.

Usage: python3 tool/babel_icons.py . /path/to/babel-icons-a-plus/a1
"""
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(sys.argv[1])
SOURCE = pathlib.Path(sys.argv[2])
ART = ET.parse(SOURCE / 'app-icon-adaptive-fg.svg')
LAYERS = [p.attrib['d'] for p in ART.findall('.//{*}clipPath/{*}path')]
if len(LAYERS) != 3:
    raise ValueError('Expected the three A1 tower layers')
GLYPH = ''.join(LAYERS)
MINT = '#5CE8C3'
SCALE = 204 / 56
OFFSET = 120 - 32 * SCALE


def glyph_svg(title, stops, comment):
    top, bottom = stops
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<!-- {comment} -->
<svg width="240" height="240" viewBox="0 0 240 240" xmlns="http://www.w3.org/2000/svg">
  <title>{title}</title>
  <defs>
    <linearGradient id="top" x1="0" y1="4" x2="0" y2="60" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{top}"/>
      <stop offset="1" stop-color="{bottom}"/>
    </linearGradient>
  </defs>
  <g transform="translate({OFFSET:.4f} {OFFSET:.4f}) scale({SCALE:.6f})">
    <path fill="url(#top)" d="{GLYPH}"/>
  </g>
</svg>
'''


def stops_of(svg_text):
    grad = re.search(r'id="top".*?</linearGradient>', svg_text, re.S).group(0)
    return re.findall(r'stop-color="(#[0-9A-Fa-f]{6})"', grad)[:2]


def notification(fill):
    return f'''<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools"
    android:width="240dp"
    android:height="240dp"
    android:viewportWidth="240"
    android:viewportHeight="240"
    tools:ignore="VectorRaster">
    <group
        android:scaleX="{SCALE:.6f}"
        android:scaleY="{SCALE:.6f}"
        android:translateX="{OFFSET:.4f}"
        android:translateY="{OFFSET:.4f}">
        <path
            android:fillColor="{fill}"
            android:pathData="{GLYPH}"/>
    </group>
</vector>
'''


def foreground():
    faces = []
    edges = []
    for i, (path, color) in enumerate(zip(LAYERS, ['#9CB0C9', '#E8F2FC', MINT])):
        face = ART.find(f'.//{{*}}linearGradient[@id="bh-f{i}"]')
        edge = ART.find(f'.//{{*}}linearGradient[@id="bh-b{i}"]')
        axis = face.attrib
        edges.append(f'''            <path
                android:fillColor="{edge[1].attrib['stop-color']}"
                android:pathData="{path}"/>''')
        faces.append(f'''        <path android:pathData="{path}">
            <aapt:attr name="android:fillColor">
                <gradient
                    android:type="linear"
                    android:startX="{axis['x1']}" android:startY="{axis['y1']}"
                    android:endX="{axis['x2']}" android:endY="{axis['y2']}"
                    android:startColor="{face[0].attrib['stop-color']}"
                    android:centerColor="{color}"
                    android:endColor="{face[-1].attrib['stop-color']}"/>
            </aapt:attr>
        </path>''')
    return '\n'.join(['''<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group
        android:scaleX="0.82"
        android:scaleY="0.82"
        android:translateX="27.76"
        android:translateY="27.4115">
        <group android:translateY="0.85">''', *edges, '        </group>', *faces,
        '    </group>', '</vector>', ''])


def magick(*args):
    subprocess.run(['magick', *args], check=True)


def resize(src, size, out):
    magick(src, '-filter', 'Lanczos', '-resize', str(size), '-strip', '-depth', '8',
           '-define', 'webp:lossless=true', out)


def main():
    res = ROOT / 'android/app/src/main/res'
    icon_src = ROOT / 'assets_source/images/icon'
    (icon_src / 'glyph.svg').write_text(glyph_svg('glyph', (MINT, '#158D85'),
        'Babel Host tower; the Android notification drawables ic.xml and ic_service.xml carry the same path.'))
    for name in ('status_1', 'status_2', 'status_3'):
        p = icon_src / f'{name}.svg'
        p.write_text(glyph_svg(name, stops_of(p.read_text()), "glyph.svg's geometry; the state shows only in the colors."))

    for suffix in ('', '_tv'):
        (res / f'drawable/ic_launcher_foreground{suffix}.xml').write_text(foreground())
    (res / 'values/ic_launcher_brand.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_brand">#0B1120</color>\n</resources>\n')
    svc = ROOT / 'android/service/src/main/res/drawable'
    (svc / 'ic.xml').write_text(notification('#FFFFFF'))
    (svc / 'ic_service.xml').write_text(notification(MINT))

    icon = ROOT / 'assets/images/icon.png'
    shutil.copyfile(SOURCE / 'app-icon-1024.png', icon)
    resize(icon, 512, res.parent / 'ic_launcher-playstore.png')
    resize(SOURCE / 'app-cover-1600x900.png', 320, res / 'mipmap-xhdpi/ic_banner.png')
    with tempfile.TemporaryDirectory() as t:
        tmp = pathlib.Path(t)
        square, circle, mac_tile = tmp / 'square.png', tmp / 'circle.png', tmp / 'mac.png'
        outline = ET.parse(SOURCE / 'favicon.svg').find('{*}path').attrib['d']
        for output, shape in [(square, f"scale 16,16 path '{outline}'"), (circle, 'circle 512,512 512,0')]:
            magick(icon, '(', '-size', '1024x1024', 'xc:black', '-fill', 'white', '-draw', shape, ')',
                   '-alpha', 'off', '-compose', 'CopyOpacity', '-composite', output)
        for d, size in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
            resize(square, size, res / f'mipmap-{d}/ic_launcher.webp')
            resize(circle, size, res / f'mipmap-{d}/ic_launcher_round.webp')
        for d, size in {'mdpi': 80, 'hdpi': 120, 'xhdpi': 160, 'xxhdpi': 240, 'xxxhdpi': 320}.items():
            resize(square, size, res / f'mipmap-television-{d}/ic_launcher.webp')

        magick(square, '-filter', 'Lanczos', '-define',
               'icon:auto-resize=256,128,96,64,48,40,32,24,20,16', ROOT / 'assets/images/icon.ico')
        shutil.copyfile(ROOT / 'assets/images/icon.ico', ROOT / 'windows/runner/resources/app_icon.ico')
        mac = ROOT / 'macos/Runner/Assets.xcassets/AppIcon.appiconset'
        magick(square, '-resize', '824', '-background', 'none', '-gravity', 'center', '-extent', '1024x1024', mac_tile)
        for size in (16, 32, 64, 128, 256, 512, 1024):
            resize(mac_tile, size, mac / f'app_icon_{size}.png')


if __name__ == '__main__':
    main()
