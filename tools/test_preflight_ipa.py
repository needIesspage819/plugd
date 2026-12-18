"""Run python3 -B tools/test_preflight_ipa.py; no credentials, real signing or network."""
import hashlib
from pathlib import Path
import plistlib
import stat
import struct
import tempfile
import warnings
import zipfile

from preflight_ipa import APP, WIDGET, GROUP, preflight


def macho(mark, platform=2, minos=26 << 16, signed=True):
    build_version = struct.pack("<6I", 0x32, 24, platform, minos, minos, 0)
    sigblob = struct.pack(">3I", 0xfade0cc0, 13, 0) + mark  # structural fixture only
    codesig = struct.pack("<4I", 0x1d, 16, 32 + 24 + 16, len(sigblob)) if signed else b""
    commands = build_version + codesig
    return struct.pack("<8I", 0xfeedfacf, 0x0100000c, 0, 2, 1+signed, len(commands), 0, 0) + commands + (sigblob if signed else b"")


def plist(bundle, exe, kind, minos="26.0", build="42"):
    info = dict(CFBundleIdentifier=bundle, CFBundleExecutable=exe, CFBundlePackageType=kind,
                MinimumOSVersion=minos, CFBundleSupportedPlatforms=["iPhoneOS"],
                CFBundleVersion=build, CFBundleShortVersionString="0.6.94")
    if kind == "XPC!":
        info["NSExtension"] = {"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"}
    return plistlib.dumps(info)


def fixture(path, overrides=None, extra=()):
    members = {
        APP + "/Info.plist": plist("com.plugd.app", "Plugd", "APPL"),
        APP + "/Plugd": macho(b"A"),
        WIDGET + "/Info.plist": plist("com.plugd.app.widgets", "PlugdWidgets", "XPC!"),
        WIDGET + "/PlugdWidgets": macho(b"W"),
        APP + "/test.dat": b"CRC-test-data",
    }
    members.update(overrides or {})
    with warnings.catch_warnings(), zipfile.ZipFile(path, "w") as z:
        warnings.simplefilter("ignore", UserWarning)  # The intentionally duplicate entry.
        for name, data in list(members.items()) + list(extra):
            z.writestr(name, data, compress_type=zipfile.ZIP_STORED)


def fails(path, text, **kwargs):
    try:
        preflight(path, **kwargs)
    except (ValueError, zipfile.BadZipFile) as error:
        assert text in str(error), (text, str(error))
    else:
        raise AssertionError("expected rejection: " + text)


with tempfile.TemporaryDirectory() as d:
    path = Path(d, "fixture.ipa")
    fixture(path)
    observed = []

    def correct_groups(blob):
        observed.append(blob[-1:])
        return [GROUP]

    verified = preflight(path, "0.6.94", "42", hashlib.sha256(path.read_bytes()).hexdigest(), True, correct_groups)
    assert verified["ok"] and observed == [b"A", b"W"]
    assert verified["hardware_install_and_widget_sync"] == "not tested"

    def wrong_widget(blob):
        return [GROUP] if blob.endswith(b"A") else ["group.other"]

    warning = preflight(path, groups_reader=wrong_widget)
    assert warning["ok"] and warning["widget"]["app_group"] == "missing_or_unexpected"
    assert not preflight(path, require_app_group=True, groups_reader=wrong_widget)["ok"]
    assert not preflight(path, require_app_group=True, groups_reader=lambda _: None)["ok"]
    fails(path, "does not match expected", build="43")
    fails(path, "SHA-256", sha256="0"*64)

    fixture(path, {WIDGET + "/PlugdWidgets": macho(b"W", signed=False)})
    assert preflight(path, groups_reader=correct_groups)["widget"]["app_group"] == "unsigned"
    assert not preflight(path, require_app_group=True, groups_reader=correct_groups)["ok"]
    fixture(path, {APP + "/Plugd": macho(b"A", platform=7)})
    fails(path, "not an iOS 26.0 device build")
    fixture(path, {APP + "/Plugd": macho(b"A", minos=27 << 16)})
    fails(path, "not an iOS 26.0 device build")
    fixture(path, {WIDGET + "/Info.plist": plist("com.other.widgets", "PlugdWidgets", "XPC!")})
    fails(path, "unexpected CFBundleIdentifier")
    fixture(path, {WIDGET + "/Info.plist": plist("com.plugd.app.widgets", "PlugdWidgets", "XPC!", minos="27.0")})
    fails(path, "unexpected MinimumOSVersion")
    fixture(path, {WIDGET + "/Info.plist": plist("com.plugd.app.widgets", "PlugdWidgets", "XPC!", build="43")})
    fails(path, "version or build mismatch")

    for extra, expected in [
        ([(APP + "/../other", b"no")], "unsafe ZIP path"),
        ([("/absolute", b"no")], "unsafe ZIP path"),
        ([(APP + "\\file", b"no")], "unsafe ZIP path"),
        ([(APP + "/Plugd", b"no")], "duplicate ZIP path"),
        ([(APP + "/TEST.dat", b"no")], "case/Unicode ZIP path collision"),
        ([(APP + "/test.dat/child", b"no")], "file used as directory"),
        ([("Payload/Other.app/file", b"no")], "unexpected path outside Plugd payload"),
    ]:
        fixture(path, extra=extra)
        fails(path, expected)
    link = zipfile.ZipInfo(APP + "/linked")
    link.create_system = 3
    link.external_attr = (stat.S_IFLNK | 0o777) << 16
    fixture(path, extra=[(link, b"/etc/passwd")])
    fails(path, "link or special file")
    fixture(path)
    oversized = bytearray(path.read_bytes())
    struct.pack_into("<HH", oversized, len(oversized)-22+8, 12001, 12001)
    path.write_bytes(oversized)
    fails(path, "footer entry count exceeds limit")
    fixture(path)
    oversized = bytearray(path.read_bytes())
    struct.pack_into("<I", oversized, len(oversized)-22+12, 17*1024*1024)
    path.write_bytes(oversized)
    fails(path, "central directory is oversized")
    fixture(path)
    path.write_bytes(path.read_bytes().replace(b"CRC-test-data", b"CRC-test-fail"))
    fails(path, "CRC")

print("IPA preflight fixtures passed: dual-target groups, strict/default semantics, metadata and device mismatch, unsafe ZIP paths/collisions/links/CRC.")
