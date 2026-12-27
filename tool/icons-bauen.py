#!/usr/bin/env python3
"""Erzeugt alle VRTX-Icons aus einer Quelle. Voraussetzung: Pillow."""
from pathlib import Path
from math import sqrt
import struct
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
BASE = 1024
S = 4
CANVAS = BASE * S
GRAPHIT = '#0B0D0C'
VOLT = '#C7F464'
LINIE = '#303830'
WEISS = '#FFFFFF'
ICO_GROESSEN = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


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


STANDARD_FORMEN = [
    ((336, 472, 688, 552), 28),
    ((296, 382, 364, 642), 20),
    ((660, 382, 728, 642), 20),
    ((216, 422, 304, 602), 18),
    ((720, 422, 808, 602), 18),
]

KOMPAKT_FORMEN = [
    ((320, 460, 704, 564), 30),
    ((280, 356, 384, 668), 28),
    ((640, 356, 744, 668), 28),
    ((192, 428, 296, 596), 24),
    ((728, 428, 832, 596), 24),
]


def hantel(farbe=VOLT, faktor=1.0, kompakt=False):
    """Zeichnet eine zusammenhaengende Hantel mit sichtbarer Scheibenstaffelung."""
    bild = Image.new('RGBA', (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(bild)
    formen = KOMPAKT_FORMEN if kompakt else STANDARD_FORMEN
    for box, radius in formen:
        draw.rounded_rectangle(
            skalierte_box(box, faktor),
            radius=round(radius * faktor * S),
            fill=farbe,
        )
    return bild


def master(abgerundet, kompakt=False):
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
    return Image.alpha_composite(
        bild, hantel(kompakt=kompakt)
    ).resize((BASE, BASE), Image.Resampling.LANCZOS)


def benachrichtigung(groesse):
    """Erzeugt eine kompakte weisse Silhouette mit optischem Abstand zum Rand."""
    quelle = hantel(WEISS, kompakt=True)
    bbox = quelle.getbbox()
    assert bbox is not None
    ausschnitt = quelle.crop(bbox)
    breite = max(1, round(groesse * 0.80))
    hoehe = max(1, round(ausschnitt.height * breite / ausschnitt.width))
    klein = ausschnitt.resize((breite, hoehe), Image.Resampling.LANCZOS)
    alpha = klein.getchannel('A').point(lambda wert: 0 if wert <= 2 else wert)
    klein.putalpha(alpha)
    ebene = Image.new('RGBA', (groesse, groesse), (0, 0, 0, 0))
    ebene.paste(klein, ((groesse - breite) // 2, (groesse - hoehe) // 2))
    return Image.alpha_composite(
        Image.new('RGBA', (groesse, groesse), (0, 0, 0, 0)), ebene
    )


def speichern(bild, relativ, groesse=None):
    ziel = ROOT / relativ
    ziel.parent.mkdir(parents=True, exist_ok=True)
    if groesse is not None:
        bild = bild.resize((groesse, groesse), Image.Resampling.LANCZOS)
    bild.save(ziel)


def komponentenzahl(bild, groesse=128, schwelle=128):
    """Zählt vierfach zusammenhaengende Alpha-Komponenten auf einem Prüfbild."""
    if bild.size != (groesse, groesse):
        bild = bild.resize((groesse, groesse), Image.Resampling.LANCZOS)
    alpha = bild.getchannel('A')
    pixel = alpha.load()
    assert pixel is not None
    gesehen = set()
    anzahl = 0
    for y in range(groesse):
        for x in range(groesse):
            if pixel[x, y] < schwelle or (x, y) in gesehen:
                continue
            anzahl += 1
            stapel = [(x, y)]
            gesehen.add((x, y))
            while stapel:
                px, py = stapel.pop()
                for nx, ny in ((px - 1, py), (px + 1, py), (px, py - 1), (px, py + 1)):
                    if not (0 <= nx < groesse and 0 <= ny < groesse):
                        continue
                    if (nx, ny) in gesehen or pixel[nx, ny] < schwelle:
                        continue
                    gesehen.add((nx, ny))
                    stapel.append((nx, ny))
    return anzahl


def pruefe_formen(standard, kompakt):
    for name, bild in (('Standard', standard), ('Kompakt', kompakt)):
        for groesse in (16, 24, 32, 48, 64, 128, 192):
            anzahl = komponentenzahl(bild, groesse=groesse)
            assert anzahl == 1, (name, groesse, anzahl)
        print(f'{name}: durchgehend zusammenhaengend von 16 bis 192 px')


def rechteck_schnitt(a, b):
    return (
        max(0, min(a[2], b[2]) - max(a[0], b[0])),
        max(0, min(a[3], b[3]) - max(a[1], b[1])),
    )


def pruefe_kompaktgeometrie(bild):
    """Verhindert die frühere H-Form aus zwei gleich hohen Blöcken."""
    assert len(KOMPAKT_FORMEN) == 5
    griff = KOMPAKT_FORMEN[0][0]
    assert griff[2] - griff[0] > 2.5 * (griff[3] - griff[1])
    for innen_index, aussen_index in ((1, 3), (2, 4)):
        innen = KOMPAKT_FORMEN[innen_index][0]
        aussen = KOMPAKT_FORMEN[aussen_index][0]
        innen_hoehe = innen[3] - innen[1]
        aussen_hoehe = aussen[3] - aussen[1]
        assert innen_hoehe >= 1.5 * aussen_hoehe, (innen, aussen)
        assert all(wert > 0 for wert in rechteck_schnitt(griff, innen))
        assert all(wert > 0 for wert in rechteck_schnitt(innen, aussen))

    for groesse in (16, 24, 32, 48):
        klein = bild.resize((groesse, groesse), Image.Resampling.LANCZOS)
        alpha = klein.getchannel('A')

        def max_hoehe(box):
            skaliert = tuple(round(wert * groesse / BASE) for wert in box)
            region = alpha.crop(skaliert)
            if region.width == 0 or region.height == 0:
                return 0
            return max(
                sum(region.getpixel((x, y)) >= 64 for y in range(region.height))
                for x in range(region.width)
            )

        innen = max(
            max_hoehe((296, 356, 384, 668)),
            max_hoehe((640, 356, 728, 668)),
        )
        aussen = max(
            max_hoehe((192, 428, 280, 596)),
            max_hoehe((744, 428, 832, 596)),
        )
        assert innen > aussen, (groesse, innen, aussen)
        print(f'Kompakt {groesse}px: sichtbare Stufen, innen={innen}px, aussen={aussen}px')


def pruefe_safe_zone(*bilder):
    for name, bild in bilder:
        assert bild.size == (BASE, BASE)
        bbox = bild.getbbox()
        assert bbox is not None
        alpha = bild.getchannel('A')
        pixel = alpha.load()
        assert pixel is not None
        max_radius = 0.0
        for y in range(bbox[1], bbox[3]):
            for x in range(bbox[0], bbox[2]):
                if pixel[x, y] <= 8:
                    continue
                radius = sqrt((x + 0.5 - BASE / 2) ** 2 + (y + 0.5 - BASE / 2) ** 2)
                max_radius = max(max_radius, radius)
        assert max_radius <= 338, (name, bbox, max_radius)
        print(f'{name}: Safe Zone eingehalten, bbox={bbox}, max_radius={max_radius:.2f}')


def pruefe_benachrichtigungen():
    for groesse in (24, 36, 48, 72, 96):
        bild = benachrichtigung(groesse)
        alpha = bild.getchannel('A')
        raender = [
            (0, 0, groesse, 1),
            (0, groesse - 1, groesse, groesse),
            (0, 0, 1, groesse),
            (groesse - 1, 0, groesse, groesse),
        ]
        for box in raender:
            assert alpha.crop(box).getextrema()[1] == 0, (groesse, box)
        sichtbar = alpha.point(lambda wert: 255 if wert >= 8 else 0)
        bbox = sichtbar.getbbox()
        assert bbox is not None
        assert bbox[0] >= 2 and bbox[1] >= 2, (groesse, bbox)
        assert bbox[2] <= groesse - 2 and bbox[3] <= groesse - 2, (groesse, bbox)
        assert komponentenzahl(bild, groesse=groesse, schwelle=8) == 1, groesse
        print(f'Benachrichtigung {groesse}px: Rand frei, bbox={bbox}')


def ico_groessen(pfad):
    daten = pfad.read_bytes()
    reserviert, typ, anzahl = struct.unpack_from('<HHH', daten, 0)
    assert reserviert == 0 and typ == 1 and anzahl > 0
    groessen = []
    for index in range(anzahl):
        breite, hoehe = struct.unpack_from('<BB', daten, 6 + index * 16)
        groessen.append((breite or 256, hoehe or 256))
    return groessen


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
    kompakt_rund = master(True, kompakt=True)
    foreground = hantel().resize((BASE, BASE), Image.Resampling.LANCZOS)
    kompakt_foreground = hantel(kompakt=True).resize((BASE, BASE), Image.Resampling.LANCZOS)
    pruefe_kompaktgeometrie(kompakt_foreground)
    pruefe_formen(foreground, kompakt_foreground)
    pruefe_safe_zone(('Standard', foreground), ('Kompakt', kompakt_foreground))
    pruefe_benachrichtigungen()

    speichern(quadrat, 'assets/icon/app_icon.png')
    speichern(foreground, 'assets/icon/app_icon_fg.png')
    speichern(kompakt_rund, 'public/icon-192.png', 192)

    densities = {
        'mdpi': (48, 108, 96, 24),
        'hdpi': (72, 162, 144, 36),
        'xhdpi': (96, 216, 192, 48),
        'xxhdpi': (144, 324, 288, 72),
        'xxxhdpi': (192, 432, 384, 96),
    }
    for density, (launcher, fg, launch, notification) in densities.items():
        launcher_bild = kompakt_rund if launcher <= 96 else rund
        speichern(launcher_bild, f'platform-overlays/android/app/src/main/res/mipmap-{density}/ic_launcher.png', launcher)
        speichern(rund, f'platform-overlays/android/app/src/main/res/mipmap-{density}/launch_image.png', launch)
        speichern(foreground, f'platform-overlays/android/app/src/main/res/drawable-{density}/ic_launcher_foreground.png', fg)
        speichern(benachrichtigung(notification), f'platform-overlays/android/app/src/main/res/drawable-{density}/ic_stat_vrtx.png')

    ico = ROOT / 'platform-overlays/windows/runner/resources/app_icon.ico'
    ico.parent.mkdir(parents=True, exist_ok=True)
    kompakt_rund.save(ico, sizes=ICO_GROESSEN)
    assert ico_groessen(ico) == ICO_GROESSEN, ico_groessen(ico)
    print(f'Windows-ICO: {ICO_GROESSEN}')
    print('Icons erfolgreich erzeugt; Komponenten, Scheibenstaffelung, Safe Zone, Kontraste, Benachrichtigungsränder und ICO-Grössen geprüft.')


if __name__ == '__main__':
    main()
