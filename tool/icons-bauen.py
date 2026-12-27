#!/usr/bin/env python3
"""Erzeugt alle VRTX-Icons aus einer Quelle. Voraussetzung: Pillow."""
from pathlib import Path
from math import sqrt
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
BASE = 1024
S = 4
CANVAS = BASE * S
GRAPHIT = '#0B0D0C'
VOLT = '#C7F464'
LINIE = '#303830'
WEISS = '#FFFFFF'


def rgb(wert):
    wert = wert.lstrip('#')
    return tuple(int(wert[i:i + 2], 16) for i in (0, 2, 4))


def luminanz(wert):
    kanäle = []
    for wert_einzel in rgb(wert):
        c = wert_einzel / 255
        kanäle.append(c / 12.92 if c <= 0.04045 else ((c + 0.05) / 1.055) ** 2.4)
    return 0.2126 * kanäle[0] + 0.7152 * kanäle[1] + 0.0722 * kanäle[2]


def kontrast(a, b):
    hell, dunkel = sorted((luminanz(a), luminanz(b)), reverse=True)
    return (hell + 0.05) / (dunkel + 0.05)


def skalierte_box(box, faktor):
    x0, y0, x1, y1 = box
    return tuple(round((BASE / 2 + (v - BASE / 2) * faktor) * S) for v in (x0, y0, x1, y1))


def hantel(farbe=VOLT, faktor=1.0):
    bild = Image.new('RGBA', (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(bild)
    formen = [
        ((352, 472, 672, 552), 28),
        ((296, 382, 360, 642), 20),
        ((664, 382, 728, 642), 20),
        ((220, 422, 284, 602), 18),
        ((740, 422, 804, 602), 18),
    ]
    for box, radius in formen:
        draw.rounded_rectangle(
            skalierte_box(box, faktor),
            radius=round(radius * faktor * S),
            fill=farbe,
        )
    return bild


def master(abgerundet):
    bild = Image.new('RGBA', (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(bild)
    if abgerundet:
        draw.rounded_rectangle(
            (0, 0, CANVAS - 1, CANVAS - 1),
            radius=224 * S,
            fill=GRAPHIT,
            outline=LINIE,
            width=8 * S,
        )
    else:
        draw.rectangle((0, 0, CANVAS - 1, CANVAS - 1), fill=GRAPHIT)
    return Image.alpha_composite(bild, hantel()).resize(
        (BASE, BASE), Image.Resampling.LANCZOS
    )


def speichern(bild, relativ, groesse=None):
    ziel = ROOT / relativ
    ziel.parent.mkdir(parents=True, exist_ok=True)
    if groesse is not None:
        bild = bild.resize((groesse, groesse), Image.Resampling.LANCZOS)
    bild.save(ziel)


def pruefe_kontraste():
    paare = [
        ('Icon', VOLT, GRAPHIT, 4.5),
        ('hell Text', '#151814', '#F7F8F4', 4.5),
        ('hell sekundär', '#4B5348', '#F7F8F4', 4.5),
        ('hell Akzent', '#385000', '#F7F8F4', 4.5),
        ('dunkel Text', '#F1F5EC', '#141816', 4.5),
        ('dunkel sekundär', '#A8B3A4', '#141816', 4.5),
        ('dunkel Akzent', VOLT, '#141816', 4.5),
        ('hell Fortschritt', '#385000', '#CBD1C7', 3.0),
        ('dunkel Fortschritt', VOLT, '#303830', 3.0),
    ]
    for name, vordergrund, hintergrund, minimum in paare:
        wert = kontrast(vordergrund, hintergrund)
        print(f'{name}: {wert:.2f}:1')
        assert wert >= minimum, (name, wert, minimum)


def main():
    pruefe_kontraste()
    quadrat = master(False)
    rund = master(True)
    foreground = hantel().resize((BASE, BASE), Image.Resampling.LANCZOS)
    bbox = foreground.getbbox()
    assert bbox is not None
    for x in (bbox[0], bbox[2]):
        for y in (bbox[1], bbox[3]):
            assert sqrt((x - BASE / 2) ** 2 + (y - BASE / 2) ** 2) <= 338, bbox

    speichern(quadrat, 'assets/icon/app_icon.png')
    speichern(foreground, 'assets/icon/app_icon_fg.png')
    speichern(rund, 'public/icon-192.png', 192)

    densities = {
        'mdpi': (48, 108, 96, 24),
        'hdpi': (72, 162, 144, 36),
        'xhdpi': (96, 216, 192, 48),
        'xxhdpi': (144, 324, 288, 72),
        'xxxhdpi': (192, 432, 384, 96),
    }
    for density, (launcher, fg, launch, notification) in densities.items():
        speichern(rund, f'platform-overlays/android/app/src/main/res/mipmap-{density}/ic_launcher.png', launcher)
        speichern(rund, f'platform-overlays/android/app/src/main/res/mipmap-{density}/launch_image.png', launch)
        speichern(foreground, f'platform-overlays/android/app/src/main/res/drawable-{density}/ic_launcher_foreground.png', fg)
        speichern(hantel(WEISS, 1.35), f'platform-overlays/android/app/src/main/res/drawable-{density}/ic_stat_vrtx.png', notification)

    ico = ROOT / 'platform-overlays/windows/runner/resources/app_icon.ico'
    ico.parent.mkdir(parents=True, exist_ok=True)
    rund.save(ico, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print('Icons erfolgreich erzeugt und Safe Zone sowie Kontraste geprüft.')


if __name__ == '__main__':
    main()
