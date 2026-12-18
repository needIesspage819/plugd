#!/usr/bin/env python3
"""Read-only preflight for Plugd's device IPA, not an install or signature-trust check."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import stat
import struct
import subprocess
import sys
import tempfile
import unicodedata
from xml.parsers.expat import ExpatError
import zipfile
import zlib

APP = "Payload/Plugd.app"
WIDGET = APP + "/PlugIns/PlugdWidgets.appex"
GROUP = "group.com.plugd.app"
MIN_OS = "26.0"
MB = 1024 * 1024
MAX_ARCHIVE = 512 * MB
MAX_EXPANDED = 768 * MB
MAX_MEMBER = 128 * MB
MAX_ENTITLEMENTS = MB
MAX_CENTRAL = 16 * MB
MAX_ENTRIES = 12000
MAX_PLIST = 256 * 1024


def ensure(condition, message):
    if not condition:
        raise ValueError(message)


def check_footer(file, size):
    # The release packages a plain, unspanned ZIP with no trailing comment. Read
    # just the footer before ZipFile allocates or parses the central directory.
    ensure(size >= 22, "truncated ZIP footer")
    file.seek(-22, os.SEEK_END)
    marker, disk, central_disk, disk_count, count, central_size, offset, comment = struct.unpack("<4s4H2IH", file.read(22))
    ensure(marker == b"PK\x05\x06" and disk == central_disk == comment == 0 and disk_count == count,
           "expected a plain single-volume ZIP without a trailer/comment")
    ensure(0 < count <= MAX_ENTRIES, "ZIP footer entry count exceeds limit")
    ensure(0 < central_size <= MAX_CENTRAL and offset + central_size == size - 22,
           "ZIP central directory is oversized or out of bounds")
    file.seek(0)
    return count


def check_archive(z, count):
    entries = z.infolist()
    ensure(len(entries) == count, "ZIP central directory count differs from the footer")
    ensure(sum(m.file_size for m in entries) <= MAX_EXPANDED, "ZIP expanded size exceeds limit")
    explicit, spelling, files = set(), {}, set()
    for m in entries:
        raw = m.orig_filename
        name = raw[:-1] if raw.endswith("/") else raw
        parts = name.split("/")
        ensure(raw == m.filename and len(raw) <= 1024 and len(parts) <= 32
               and not any(c in raw for c in "\\:")
               and not any(ord(c) < 32 or ord(c) == 127 for c in raw)
               and all(p and p not in (".", "..") for p in parts), f"unsafe ZIP path: {raw!r}")
        ensure((name in ("Payload", APP) and m.is_dir()) or name.startswith(APP + "/"),
               f"unexpected path outside Plugd payload: {raw!r}")
        mode = stat.S_IFMT(m.external_attr >> 16) if m.create_system == 3 else 0
        ensure(mode in (0, stat.S_IFDIR if m.is_dir() else stat.S_IFREG), f"ZIP entry is a link or special file: {raw!r}")
        ensure(name not in explicit, f"duplicate ZIP path: {raw!r}")
        ensure(not (m.flag_bits & 1) and m.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED),
               f"unsupported encryption or compression: {raw!r}")
        ensure(m.file_size <= MAX_MEMBER and (not m.is_dir() or m.file_size == 0), f"invalid ZIP member size: {raw!r}")
        explicit.add(name)
        if not m.is_dir():
            files.add(name)
        for i in range(1, len(parts) + 1):
            prefix = "/".join(parts[:i])
            canon = unicodedata.normalize("NFC", prefix).casefold()
            ensure(spelling.setdefault(canon, prefix) == prefix, f"case/Unicode ZIP path collision: {raw!r}")
    for f in spelling.values():
        ensure(f.rpartition("/")[0] not in files, f"ZIP file used as directory: {f!r}")
    bad = z.testzip()  # Bounded above; checks each local header, decompression and CRC.
    ensure(bad is None, f"invalid ZIP member CRC: {bad!r}")
    return entries


def device_binary(data, label):
    ensure(len(data) >= 32, f"{label}: truncated Mach-O header")
    magic, cpu, _sub, kind, count, size, _flags, _reserved = struct.unpack_from("<8I", data)
    ensure((magic, cpu, kind) == (0xfeedfacf, 0x0100000c, 2), f"{label}: expected arm64 device executable")
    end = 32 + size
    ensure(0 < count <= 4096 and end <= len(data) and count * 8 <= size, f"{label}: invalid Mach-O commands")
    platform_versions, codesigs, cursor = [], [], 32
    for _ in range(count):
        ensure(cursor + 8 <= end, f"{label}: truncated Mach-O command")
        cmd, length = struct.unpack_from("<2I", data, cursor)
        ensure(length >= 8 and length % 8 == 0 and cursor + length <= end, f"{label}: bad Mach-O command size")
        if cmd == 0x32:  # LC_BUILD_VERSION
            ensure(length >= 24, f"{label}: truncated build-version command")
            platform, minos = struct.unpack_from("<2I", data, cursor + 8)
            platform_versions.append((platform, minos))
        if cmd == 0x1d:  # LC_CODE_SIGNATURE
            ensure(length == 16, f"{label}: invalid code-signature command")
            offset, byte_count = struct.unpack_from("<2I", data, cursor + 8)
            ensure(end <= offset and byte_count >= 12 and offset + byte_count <= len(data),
                   f"{label}: code signature is out of bounds")
            ensure(struct.unpack_from(">I", data, offset)[0] == 0xfade0cc0, f"{label}: missing signature superblob")
            codesigs.append(offset)
        cursor += length
    ensure(cursor == end and len(codesigs) <= 1, f"{label}: inconsistent Mach-O command table")
    ensure(platform_versions == [(2, 26 << 16)], f"{label}: Mach-O is not an iOS 26.0 device build")
    return bool(codesigs)


def read_codesign_groups(binary):
    """Read only Apple's codesign display output; do not verify trust or sign anything."""
    if sys.platform != "darwin" or not Path("/usr/bin/codesign").is_file():
        return None
    with tempfile.TemporaryDirectory(prefix="plugd-preflight-") as tmp:
        path = Path(tmp) / "binary"
        path.write_bytes(binary)  # Fixed name only; no archive paths are extracted or executed.
        path.chmod(0o700)
        proc = subprocess.run(
            ["/usr/bin/codesign", "--display", "--entitlements", ":-", str(path)],
            capture_output=True, timeout=15, check=False,
        )
    ensure(proc.returncode == 0, "macOS codesign could not inspect binary entitlements")
    ensure(len(proc.stdout) <= MAX_ENTITLEMENTS, "entitlements output exceeds preflight limit")
    if not proc.stdout.strip():
        return []
    payload = proc.stdout if proc.stdout.startswith(b"bplist") else proc.stdout.strip()
    ent = plistlib.loads(payload)
    ensure(isinstance(ent, dict), "codesign entitlements are not a plist dictionary")
    groups = ent.get("com.apple.security.application-groups", [])
    ensure(isinstance(groups, list) and all(isinstance(i, str) for i in groups), "malformed App Group entitlement")
    return groups


def bundle(z, base, bundle_id, exe, kind, groups_reader, warnings):
    name = base + "/Info.plist"
    ensure(z.getinfo(name).file_size <= MAX_PLIST, f"{bundle_id}: Info.plist exceeds limit")
    info = plistlib.loads(z.read(name))
    ensure(isinstance(info, dict), f"{bundle_id}: Info.plist is not a dictionary")
    expected = {
        "CFBundleIdentifier": bundle_id, "CFBundleExecutable": exe, "CFBundlePackageType": kind,
        "MinimumOSVersion": MIN_OS, "CFBundleSupportedPlatforms": ["iPhoneOS"],
    }
    for key, value in expected.items():
        ensure(info.get(key) == value, f"{bundle_id}: unexpected {key}")
    if kind == "XPC!":
        ext = info.get("NSExtension")
        ensure(isinstance(ext, dict) and ext.get("NSExtensionPointIdentifier") == "com.apple.widgetkit-extension",
               f"{bundle_id}: not a WidgetKit extension")
    version, build = info.get("CFBundleShortVersionString"), info.get("CFBundleVersion")
    ensure(all(isinstance(v, str) and re.fullmatch(r"[0-9]+(?:\.[0-9]+)*", v) for v in (version, build)),
           f"{bundle_id}: missing or malformed version/build")
    binary = z.read(base + "/" + exe)
    signed = device_binary(binary, bundle_id)
    status = "unsigned" if not signed else "unchecked"
    if signed:
        try:
            groups = groups_reader(binary)
            if groups is not None:
                status = "matched" if groups == [GROUP] else "missing_or_unexpected"
        except (OSError, ValueError, ExpatError, plistlib.InvalidFileException, subprocess.SubprocessError) as error:
            warnings.append(f"{bundle_id}: entitlement inspection failed: {error}")
    if status != "matched":
        warnings.append(f"{bundle_id}: App Group {status}; shared widgets are not confirmed")
    return {"id": bundle_id, "minimum_ios": MIN_OS, "version": version, "build": build,
            "signature_blob_present": signed, "app_group": status,
            "embedded_profile_present": base + "/embedded.mobileprovision" in z.namelist()}


def preflight(path, version=None, build=None, sha256=None, require_app_group=False, groups_reader=read_codesign_groups):
    warnings = []
    with path.open("rb") as file:
        size = os.fstat(file.fileno())
        ensure(stat.S_ISREG(size.st_mode) and 0 < size.st_size <= MAX_ARCHIVE, "IPA file is empty, irregular, or exceeds limit")
        digest = hashlib.sha256()
        bytes_read = 0
        for chunk in iter(lambda: file.read(MB), b""):
            bytes_read += len(chunk)
            ensure(bytes_read <= MAX_ARCHIVE, "IPA grew beyond limit")
            digest.update(chunk)
        actual_hash = digest.hexdigest()
        ensure(sha256 is None or actual_hash == sha256.lower(), "IPA SHA-256 does not match expected")
        count = check_footer(file, bytes_read)
        with zipfile.ZipFile(file) as z:
            entries = check_archive(z, count)
            app = bundle(z, APP, "com.plugd.app", "Plugd", "APPL", groups_reader, warnings)
            widget = bundle(z, WIDGET, "com.plugd.app.widgets", "PlugdWidgets", "XPC!", groups_reader, warnings)
    ensure((app["version"], app["build"]) == (widget["version"], widget["build"]), "App/widget version or build mismatch")
    ensure(version is None or app["version"] == version, "IPA version does not match expected")
    ensure(build is None or app["build"] == build, "IPA build number does not match expected")
    passed = not require_app_group or all(b["app_group"] == "matched" for b in (app, widget))
    return {"ok": passed, "sha256": actual_hash, "bytes": bytes_read, "entries": len(entries),
            "app": app, "widget": widget, "warnings": warnings,
            "hardware_install_and_widget_sync": "not tested"}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("ipa", type=Path)
    p.add_argument("--version", help="expected CFBundleShortVersionString")
    p.add_argument("--build", help="expected CFBundleVersion")
    p.add_argument("--sha256", help="expected IPA SHA-256")
    p.add_argument("--require-app-group", action="store_true", help="fail unless macOS codesign confirms both groups")
    args = p.parse_args()
    try:
        r = preflight(args.ipa, args.version, args.build, args.sha256, args.require_app_group)
    except (OSError, ValueError, KeyError, zipfile.BadZipFile, plistlib.InvalidFileException,
            RuntimeError, EOFError, ExpatError, struct.error, zlib.error) as error:
        r = {"ok": False, "error": str(error)}
    print(json.dumps(r, indent=2))
    raise SystemExit(0 if r["ok"] else 1)


if __name__ == "__main__":
    main()
