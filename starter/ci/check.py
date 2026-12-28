"""Check the app and its sole test package, with optional built artifacts."""
import plistlib
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
BUNDLE = "com.thatguystephen.TweakMod"
PACKAGE = "com.thatguystephen.tweakmod.marker"
FILTER = {"Filter": {"Bundles": [BUNDLE]}}


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def settings(path, separator):
    return dict(tuple(part.strip() for part in line.split(separator, 1))
                for line in path.read_text().splitlines() if separator in line)


def check_source():
    app = settings(ROOT / "app/App.xcconfig", "=")
    marker = ROOT / "marker"
    make = settings(marker / "Makefile", "=")
    control = settings(marker / "control", ":")
    require(app.get("PRODUCT_BUNDLE_IDENTIFIER") == BUNDLE, "Unexpected app ID")
    require(make.get("THEOS_PACKAGE_SCHEME") == "rootless", "Expected rootless")
    require(make.get("ARCHS") == "arm64", "Expected arm64 sample")
    require(control.get("Package") == PACKAGE, "Unexpected package ID")
    require(control.get("Architecture") == "iphoneos-arm64", "Wrong package arch")
    require(plistlib.loads((marker / "TweakModMarker.plist").read_bytes()) == FILTER,
            "Marker must target only the sample app")


def check_packages(directory):
    ipas = list(directory.glob("*.ipa"))
    debs = list(directory.glob("*.deb"))
    require(len(ipas) == len(debs) == 1, "Expected one IPA and one DEB")
    with TemporaryDirectory() as tmp:
        with ZipFile(ipas[0]) as ipa:
            base = "Payload/TweakMod.app/"
            info = plistlib.loads(ipa.read(base + "Info.plist"))
            require(info.get("CFBundleIdentifier") == BUNDLE, "Built app ID mismatch")
            require(info.get("CFBundleExecutable") == "TweakMod", "Wrong executable")
            binary = Path(tmp) / "TweakMod"
            binary.write_bytes(ipa.read(base + "TweakMod"))
            subprocess.run(["lipo", binary, "-verify_arch", "arm64"], check=True)
        for key, expected in [("Package", PACKAGE), ("Architecture", "iphoneos-arm64")]:
            value = subprocess.check_output(["dpkg-deb", "-f", debs[0], key], text=True)
            require(value.strip() == expected, f"Wrong DEB {key}")
        tree = Path(tmp) / "package"
        subprocess.run(["dpkg-deb", "-x", debs[0], tree], check=True)
        marker = tree / "var/jb/Library/MobileSubstrate/DynamicLibraries/TweakModMarker"
        files = {p for p in tree.rglob("*") if p.is_symlink() or not p.is_dir()}
        require(files == {marker.with_suffix(".dylib"), marker.with_suffix(".plist")}
                and not any(p.is_symlink() for p in files), "Unexpected package payload")
        require(plistlib.loads(marker.with_suffix(".plist").read_bytes()) == FILTER,
                "Packaged filter differs from app ID")
        subprocess.run(["lipo", marker.with_suffix(".dylib"), "-verify_arch", "arm64"],
                       check=True)


if __name__ == "__main__":
    require(len(sys.argv) <= 2, "Usage: check.py [artifact-directory]")
    check_source()
    print("App and rootless marker settings agree.")
    if len(sys.argv) == 2:
        check_packages(Path(sys.argv[1]))
        print("Package contents and architectures checked.")
