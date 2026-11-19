"""Regenerate Babel Host icons in the app repo from the website's tower mark.

Usage: python3 tool/babel_icons.py .
Needs rsvg-convert, cwebp and magick on PATH.
"""
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(sys.argv[1])
BLUE = '#2F6FED'
BLUE_LIGHT = '#5B8CFF'

BODY = ('M7 26.5h18l-.5-4.3h-17zM8.8 21.4h14.4l-.5-3.6H9.3zM10.4 17h11.2l-.5-3.3h-10.2z'
        'M12 12.9h8l-.4-3.1h-7.2zM13.3 9h5.4V6.6l-.9-.6-.8.8-1-1.5-1 1.1-.8-.4-.9.8z')
DOORS = ('M9.6 26.5v-1.7a.9.9 0 0 1 1.8 0v1.7zM15.1 26.5v-2a.9.9 0 0 1 1.8 0v2z'
         'M20.6 26.5v-1.7a.9.9 0 0 1 1.8 0v1.7zM12.4 21.4v-1.5a.8.8 0 0 1 1.6 0v1.5z'
         'M18 21.4v-1.5a.8.8 0 0 1 1.6 0v1.5zM15.2 17v-1.4a.8.8 0 0 1 1.6 0V17z')
GLYPH = BODY + DOORS  # evenodd turns the doors into cut-outs
CX, CY, H = 16.0, 15.9, 21.2  # tower bbox x 7..25, y 5.3..26.5 in the 32-unit space


def fit(viewport, height):
    s = height / H
    return s, viewport / 2 - CX * s, viewport / 2 - CY * s


def tile_svg(size_units=32, rounded=True):
    rx = 'rx="8"' if rounded else 'rx="16"'
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">
  <defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="32" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="{BLUE_LIGHT}"/><stop offset="1" stop-color="{BLUE}"/></linearGradient></defs>
  <rect width="32" height="32" {rx} fill="url(#bg)"/>
  <path fill="#fff" fill-rule="evenodd" d="{GLYPH}"/>
</svg>'''


def glyph_svg(title, stops, comment):
    s, tx, ty = fit(240, 204)
    top, bottom = stops
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<!-- {comment} -->
<svg width="240" height="240" viewBox="0 0 240 240" xmlns="http://www.w3.org/2000/svg">
  <title>{title}</title>
  <defs>
    <linearGradient id="top" x1="0" y1="10" x2="0" y2="230" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{top}"/>
      <stop offset="1" stop-color="{bottom}"/>
    </linearGradient>
  </defs>
  <g transform="translate({tx:.3f} {ty:.3f}) scale({s:.4f})">
    <path fill="url(#top)" fill-rule="evenodd" d="{GLYPH}"/>
  </g>
</svg>
'''


def stops_of(svg_text):
    grad = re.search(r'id="top".*?</linearGradient>', svg_text, re.S).group(0)
    return re.findall(r'stop-color="(#[0-9A-Fa-f]{6})"', grad)[:2]


def vector(viewport, height, fill, width_dp=None, extra=''):
    s, tx, ty = fit(viewport, height)
    w = width_dp or viewport
    return f'''<vector xmlns:android="http://schemas.android.com/apk/res/android"{extra}
    android:width="{w}dp"
    android:height="{w}dp"
    android:viewportWidth="{viewport}"
    android:viewportHeight="{viewport}">
    <group
        android:scaleX="{s:.4f}"
        android:scaleY="{s:.4f}"
        android:translateX="{tx:.3f}"
        android:translateY="{ty:.3f}">
        <path
            android:fillType="evenOdd"
            android:fillColor="{fill}"
            android:pathData="{GLYPH}"/>
    </group>
</vector>
'''


def render(svg_text, size, out, tmp):
    src = tmp / 'in.svg'
    src.write_text(svg_text)
    png = tmp / 'out.png'
    subprocess.run(['rsvg-convert', '-w', str(size), '-h', str(size), str(src), '-o', str(png)], check=True)
    if out.suffix == '.webp':
        subprocess.run(['cwebp', '-quiet', '-lossless', str(png), '-o', str(out)], check=True)
    else:
        out.write_bytes(png.read_bytes())


def padded(svg_text, size, inner, out, tmp):
    render(svg_text, inner, tmp / 'inner.png', tmp)
    subprocess.run(['magick', '-size', f'{size}x{size}', 'xc:none', str(tmp / 'inner.png'),
                    '-gravity', 'center', '-composite', str(out)], check=True)


def main():
    res = ROOT / 'android/app/src/main/res'
    icon_src = ROOT / 'assets_source/images/icon'
    with tempfile.TemporaryDirectory() as t:
        tmp = pathlib.Path(t)

        # Tray / status glyphs keep each state's colours, swap the geometry.
        (icon_src / 'glyph.svg').write_text(glyph_svg('glyph', (BLUE_LIGHT, BLUE),
            'Babel Host tower; the Android notification drawables ic.xml and ic_service.xml carry the same path.'))
        for name in ('status_1', 'status_2', 'status_3'):
            p = icon_src / f'{name}.svg'
            p.write_text(glyph_svg(name, stops_of(p.read_text()), "glyph.svg's geometry; the state shows only in the colors."))

        # Android adaptive launcher: white tower on brand blue, inside the 66dp safe zone.
        (res / 'drawable/ic_launcher_foreground.xml').write_text(vector(108, 50, '#FFFFFF'))
        (res / 'drawable/ic_launcher_foreground_tv.xml').write_text(vector(108, 50, '#FFFFFF'))
        (res / 'values/ic_launcher_brand.xml').write_text(
            f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_brand">{BLUE}</color>\n</resources>\n')
        for xml in list(res.glob('mipmap-anydpi-v26/*.xml')) + list(res.glob('mipmap-television-anydpi-v26/*.xml')):
            xml.write_text(xml.read_text().replace('@color/ic_launcher_background', '@color/ic_launcher_brand'))

        # Notification icons.
        svc = ROOT / 'android/service/src/main/res/drawable'
        (svc / 'ic.xml').write_text(vector(240, 204, '#FFFFFF', extra='\n    xmlns:tools="http://schemas.android.com/tools"').replace(
            'android:viewportHeight="240">', 'android:viewportHeight="240"\n    tools:ignore="VectorRaster">'))
        (svc / 'ic_service.xml').write_text(vector(240, 204, BLUE, extra='\n    xmlns:tools="http://schemas.android.com/tools"').replace(
            'android:viewportHeight="240">', 'android:viewportHeight="240"\n    tools:ignore="VectorRaster">'))

        # Legacy bitmaps.
        for d, size in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
            render(tile_svg(), size, res / f'mipmap-{d}/ic_launcher.webp', tmp)
            render(tile_svg(rounded=False), size, res / f'mipmap-{d}/ic_launcher_round.webp', tmp)
        for d, size in {'mdpi': 80, 'hdpi': 120, 'xhdpi': 160, 'xxhdpi': 240, 'xxxhdpi': 320}.items():
            render(tile_svg(), size, res / f'mipmap-television-{d}/ic_launcher.webp', tmp)
        banner = tmp / 'banner.svg'
        banner.write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" width="320" height="180" viewBox="0 0 320 180">
  <rect width="320" height="180" fill="{BLUE}"/>
  <g transform="translate(36 42) scale(3)"><path fill="#fff" fill-rule="evenodd" d="{GLYPH}" transform="translate(-6 -5)"/></g>
  <text x="120" y="102" font-family="Helvetica, Arial, sans-serif" font-size="34" font-weight="700" fill="#fff">Babel Host</text>
</svg>''')
        subprocess.run(['rsvg-convert', str(banner), '-o', str(res / 'mipmap-xhdpi/ic_banner.png')], check=True)

        # In-app / Windows source icon and macOS app icon (Apple grid: 824 tile on 1024).
        render(tile_svg(), 550, ROOT / 'assets/images/icon.png', tmp)
        subprocess.run(['magick', str(ROOT / 'assets/images/icon.png'), '-define',
                        'icon:auto-resize=256,128,64,48,32,16', str(ROOT / 'assets/images/icon.ico')], check=True)
        mac = ROOT / 'macos/Runner/Assets.xcassets/AppIcon.appiconset'
        for size in (16, 32, 64, 128, 256, 512, 1024):
            padded(tile_svg(), size, round(size * 824 / 1024), mac / f'app_icon_{size}.png', tmp)
    print('icons written')


main()
