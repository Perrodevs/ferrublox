"""Strict FerruBlox ARM64 image profile for poshoDEV Privacy Guard."""

import hashlib
import io
import os
from pathlib import Path
import plistlib
import re
import stat
import struct
import subprocess
import tempfile
import zipfile


APP = "FerruBlox.app"
CONTENTS = f"{APP}/Contents"
DIRECTORIES = {APP, CONTENTS, *(f"{CONTENTS}/{name}" for name in ("MacOS", "Resources", "_CodeSignature"))}
FILES = {
    f"{CONTENTS}/Info.plist": 0o644,
    f"{CONTENTS}/MacOS/FerruBlox": 0o755,
    f"{CONTENTS}/Resources/FerruBlox.icns": 0o644,
    f"{CONTENTS}/Resources/THIRD-PARTY-NOTICES.txt": 0o644,
    f"{CONTENTS}/_CodeSignature/CodeResources": 0o644,
}
BETA_FILES = {**FILES, f"{CONTENTS}/Resources/LICENSE.txt": 0o644}
MAX_BYTES = 32 * 1024 * 1024


def require(condition, message):
    if not condition:
        raise ValueError(message)


def command(*arguments):
    return subprocess.run(arguments, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          stdin=subprocess.DEVNULL, timeout=45).stdout


def digest(payload):
    return hashlib.sha256(payload).hexdigest()


def verify_zip(payload, scan, file_modes=FILES):
    files = {}
    seen = set()
    total = 0
    try:
        with zipfile.ZipFile(io.BytesIO(payload)) as archive:
            require(not archive.comment, "Comentario ZIP no admitido.")
            for entry in archive.infolist():
                name = entry.filename.removesuffix("/")
                require(name not in seen and entry.orig_filename == entry.filename,
                        "Nombre ZIP duplicado o modificado.")
                seen.add(name)
                require(not entry.comment and entry.flag_bits & ~0x808 == 0,
                        "Metadatos ZIP no admitidos.")
                # ditto writes the Info-ZIP Unix timestamps pair, without UID or GID.
                if entry.extra:
                    require(len(entry.extra) == 12 and entry.extra[:4] == b"\x55\x58\x08\x00",
                            "Campo adicional ZIP no admitido.")
                    scan(entry.extra, "fechas ZIP")
                mode = entry.external_attr >> 16
                if entry.is_dir():
                    require(name in DIRECTORIES and mode == stat.S_IFDIR | 0o755 and entry.file_size == 0,
                            "Directorio ZIP no admitido.")
                else:
                    total += entry.file_size
                    require(name in file_modes and mode == stat.S_IFREG | file_modes[name] and total <= MAX_BYTES,
                            "Archivo ZIP no admitido.")
                    content = archive.read(entry)
                    scan(content, "archivo ZIP")
                    files[name] = digest(content)
    except (zipfile.BadZipFile, NotImplementedError, RuntimeError) as error:
        raise ValueError("ZIP inválido o con una compresión no admitida.") from error
    require(seen == DIRECTORIES | file_modes.keys(), "Estructura ZIP incompleta.")
    return files


def verify_bundle_zip(image, archive, manifest, scan):
    match = re.fullmatch(r"FerruBlox-(\d+\.\d+\.\d+-(?:alpha|beta\.\d+))-arm64\.dmg", image.name)
    require(match is not None and archive.name == image.with_suffix(".zip").name,
            "Se requieren el DMG y ZIP ARM64 de la misma versión de FerruBlox.")
    require(all(0 < item.stat().st_size <= MAX_BYTES for item in (image, archive, manifest)),
            "Un archivo rebasa el límite del perfil.")
    image_bytes, archive_bytes = image.read_bytes(), archive.read_bytes()
    checksums = {f"{digest(data)}  {path.name}" for path, data in ((image, image_bytes), (archive, archive_bytes))}
    lines = manifest.read_text(encoding="ascii").splitlines()
    require(len(lines) == 2 and set(lines) == checksums, "El manifiesto no corresponde al DMG y al ZIP.")
    scan(archive_bytes, "contenedor ZIP")
    version = match[1]
    file_modes = FILES if version.endswith("-alpha") else BETA_FILES
    return version, image_bytes, verify_zip(archive_bytes, scan, file_modes)


def image_geometry(image, data, scan):
    require(len(data) >= 512 and data[-512:-508] == b"koly", "Falta el tráiler UDIF.")
    trailer = data[-512:]
    number = lambda offset: struct.unpack_from(">Q", trailer, offset)[0]
    start, length, sectors = number(216), number(224), number(492)
    require(0 < sectors <= MAX_BYTES // 512 and number(24) == 0 and number(32) == start
            and start + length == len(data) - 512 and 0 < length <= 1 << 20,
            "Geometría UDIF fuera del perfil.")
    scan(data, "contenedor DMG")
    metadata = plistlib.loads(data[start:start + length])
    require(set(metadata) == {"resource-fork"} and set(metadata["resource-fork"]) == {"blkx", "plst"},
            "Metadatos UDIF desconocidos.")

    def inspect_metadata(value):
        if isinstance(value, dict):
            for label, field in value.items():
                scan(label.encode(), "clave UDIF")
                inspect_metadata(field)
        elif isinstance(value, list):
            for field in value:
                inspect_metadata(field)
        elif isinstance(value, (bytes, str)):
            scan(value if isinstance(value, bytes) else value.encode(), "metadatos UDIF")

    inspect_metadata(metadata)
    info = plistlib.loads(command("/usr/bin/hdiutil", "imageinfo", "-plist", image))
    parts = [p for p in info["partitions"]["partitions"] if "partition-number" in p]
    require(info["Format"] == "UDZO" and not info["Properties"]["Encrypted"]
            and info["Properties"]["Checksummed"] and not info["Properties"]["Software License Agreement"]
            and len(parts) == 1 and parts[0]["partition-number"] == 1
            and parts[0]["partition-hint"] == "Apple_HFS" and set(parts[0]["partition-filesystems"]) == {"HFS+"}
            and info["Size Information"]["Total Bytes"] == sectors * 512,
            "El DMG debe ser un UDZO con un solo volumen HFS+ verificado.")
    command("/usr/bin/hdiutil", "verify", "-quiet", image)
    return sectors * 512


def inspect_volume(mount, expected, version, scan):
    file_modes = FILES if version.endswith("-alpha") else BETA_FILES
    seen = set()

    def visit(path):
        name = path.relative_to(mount).as_posix()
        attributes = path.lstat()
        attrs = command("/usr/bin/xattr", "-s", path).decode().splitlines()
        require(set(attrs) <= {"com.apple.provenance"}, "Atributos extendidos no admitidos en el DMG.")
        for key in attrs:
            payload = bytes.fromhex(command("/usr/bin/xattr", "-spx", key, path).decode())
            require(len(payload) == 11 and payload[:2] == b"\x01\x02", "Atributo de procedencia inesperado.")
            scan(payload, "atributo del volumen")
        seen.add(name)
        mode = attributes.st_mode
        if name in DIRECTORIES | {"."} and mode == stat.S_IFDIR | 0o755:
            for child in sorted(path.iterdir()):
                visit(child)
        elif name in file_modes and mode == stat.S_IFREG | file_modes[name]:
            require(attributes.st_nlink == 1 and 0 < attributes.st_size <= MAX_BYTES,
                    "Tamaño o enlaces de archivo no admitidos.")
            payload = path.read_bytes()
            require(digest(payload) == expected[name], "El contenido del DMG difiere del ZIP.")
            scan(payload, "archivo DMG")
        else:
            raise ValueError("El volumen contiene una entrada fuera del perfil.")
    visit(mount)
    require(seen == DIRECTORIES | file_modes.keys() | {"."}, "Estructura DMG incompleta.")

    info = plistlib.loads((mount / CONTENTS / "Info.plist").read_bytes())
    require(info["CFBundleIdentifier"] == "dev.posho.FerruBlox" and info["CFBundleExecutable"] == "FerruBlox"
            and info["CFBundleShortVersionString"] == version.split("-", 1)[0] and info["CFBundlePackageType"] == "APPL"
            and info["CFBundleIconFile"] == "FerruBlox.icns" and info["LSMinimumSystemVersion"] == "13.0",
            "Los metadatos del bundle no coinciden con FerruBlox.")
    declared_release = info.get("FerruBloxReleaseVersion")
    require(declared_release == version or (version.endswith("-alpha") and declared_release is None),
            "La versión de distribución del bundle no coincide con el nombre del paquete.")
    binary = mount / CONTENTS / "MacOS/FerruBlox"
    require(command("/usr/bin/lipo", "-archs", binary).strip() == b"arm64", "Se requiere ARM64.")
    build = command("/usr/bin/xcrun", "vtool", "-show-build", binary)
    require(re.findall(rb"^\s*minos\s+(\S+)", build, flags=re.M) == [b"13.0"],
            "Deployment target ARM64 inesperado.")
    command("/usr/bin/codesign", "--verify", "--deep", "--strict", mount / APP)


def verify_ferrublox_image(image, archive, manifest, check, leaks):
    def scan(data, label):
        check(data, label)
        for encoding in ("utf-16le", "utf-16be"):
            for offset in (0, 1):
                check(data[offset:].decode(encoding, errors="ignore").encode("utf-8"), label)
        leaks(b"\n".join(re.findall(rb"[\x20-\x7e]{6,}", data)))

    version, image_bytes, expected = verify_bundle_zip(image, archive, manifest, scan)
    raw_size = image_geometry(image, image_bytes, scan)
    mount = Path(tempfile.mkdtemp(prefix="privacy-guard-ferrublox-")).resolve()
    try:
        try:
            attached = plistlib.loads(command("/usr/sbin/diskutil", "image", "attach", "--plist", "--readOnly",
                                              "--nobrowse", "--mountOptions", "noexec,nodev,nosuid",
                                              "--mountPoint", mount, image))
            entities = attached["system-entities"]
            require(len(entities) == 2, "Se esperaba un solo volumen de FerruBlox.")
            disk, volume = entities
            device = disk["dev-entry"]
            require(re.fullmatch(r"disk[0-9]+", device) and disk["content-hint"] == "GUID_partition_scheme"
                    and disk["size"] == raw_size and volume["dev-entry"] == f"{device}s1"
                    and volume["volume-name"] == "FerruBlox" and volume["filesystem-type"] == "hfs"
                    and Path(volume["mount-point"]).resolve() == mount, "Montaje de FerruBlox inesperado.")
            prefix = f"/dev/{device}s1 on {mount} ("
            encoding = command("/sbin/mount").decode().splitlines()
            flags = next((line[len(prefix):-1].split(", ") for line in encoding if line.startswith(prefix)), ())
            require({"read-only", "nobrowse", "noexec", "nodev", "nosuid"} <= set(flags), "Montaje inseguro.")
            with open(f"/dev/{device}", "rb", buffering=0) as medium:
                raw = medium.read(raw_size)
            require(len(raw) == raw_size, "Lectura parcial de la imagen.")
            scan(raw, "sectores HFS+ y GPT")
            inspect_volume(mount, expected, version, scan)
        finally:
            if os.path.ismount(mount):
                command("/usr/sbin/diskutil", "eject", mount)
    finally:
        if not os.path.ismount(mount):
            mount.rmdir()
    print(f"DMG FerruBlox verificado · {len(expected)} archivos idénticos al ZIP · SHA-256 {digest(image_bytes)}", flush=True)
