#!/usr/bin/env python3
"""Prueft APK/AAB-Grunddaten und die 16-KB-Ausrichtung nativer arm64-Bibliotheken."""

import hashlib
import struct
import sys
import zipfile
from pathlib import Path


def main() -> int:
    if len(sys.argv) != 3:
        print("Aufruf: verify_android_artifacts.py <app.apk> <app.aab>", file=sys.stderr)
        return 2

    apk = Path(sys.argv[1])
    aab = Path(sys.argv[2])
    fehler = []

    for artifact in (apk, aab):
        if not artifact.is_file() or artifact.stat().st_size == 0:
            fehler.append(f"{artifact}: fehlt oder ist leer")
            continue
        digest = hashlib.sha256(artifact.read_bytes()).hexdigest()
        print(f"{artifact.name}: {artifact.stat().st_size} Bytes")
        print(f"SHA256 {artifact.name}: {digest}")

    if apk.is_file():
        with zipfile.ZipFile(apk) as archive:
            anzahl = 0
            for name in archive.namelist():
                if not (name.startswith("lib/arm64-v8a/") and name.endswith(".so")):
                    continue
                anzahl += 1
                data = archive.read(name)
                if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
                    fehler.append(name + ": kein Little-Endian-ELF64")
                    continue
                phoff = struct.unpack_from("<Q", data, 0x20)[0]
                phentsize = struct.unpack_from("<H", data, 0x36)[0]
                phnum = struct.unpack_from("<H", data, 0x38)[0]
                alignments = []
                for index in range(phnum):
                    offset = phoff + index * phentsize
                    if struct.unpack_from("<I", data, offset)[0] == 1:
                        alignments.append(struct.unpack_from("<Q", data, offset + 0x30)[0])
                if not alignments:
                    fehler.append(name + ": keine PT_LOAD-Segmente")
                    continue
                alignment = min(alignments)
                print(f"{name}: p_align={alignment}")
                if alignment < 16384:
                    fehler.append(f"{name}: p_align={alignment} < 16384")
            print(f"Gepruefte arm64-Bibliotheken: {anzahl}")
            if anzahl == 0:
                fehler.append("Keine arm64-v8a-Bibliotheken gefunden")

    if fehler:
        print("ARTEFAKT-PRUEFUNG FEHLGESCHLAGEN:", file=sys.stderr)
        for item in fehler:
            print(" - " + item, file=sys.stderr)
        return 1

    print("ARTEFAKT-PRUEFUNG OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
