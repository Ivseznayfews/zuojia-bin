"""Verify an unsigned artifact as data, using only the checked-out .SRCINFO as policy."""

import argparse
import hashlib
import json
import os
import re
import subprocess
import tarfile
from collections import defaultdict
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parent.parent
PROGRAM = "opt/作家助手/authorwrite"
LINKS = {"usr/bin/authorwrite", "usr/bin/authorwrite-prepare"}
LAUNCHER = "usr/bin/authorwrite-compat"
DESKTOP = "usr/share/applications/authorwrite.desktop"
PIN = "opt/作家助手/upstream"
FILES = {
    "download.sh": "opt/作家助手/download.sh",
    "authorwrite.py": PROGRAM,
    "authorwrite-compat": LAUNCHER,
    "authorwrite.desktop": DESKTOP,
    "authorwrite.svg": "usr/share/icons/hicolor/scalable/apps/authorwrite.svg",
}
# Review changes to the compatibility launcher independently of the build recipe.
LAUNCHER_SHA256 = "ac50d16b58546b7841cf39e5c960136f969d0f3287a260b9b8bbbcb0ab34b47f"


def require(ok, message):
    if not ok:
        raise SystemExit("ERROR: " + message)


def fields(data):
    result = defaultdict(list)
    for line in data.decode("utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            key, sep, value = line.partition(" = ")
            require(sep and value, "Malformed package metadata.")
            result[key].append(value)
    return result


def identity(src):
    for key, value in (("pkgbase", "authorwrite-bin"), ("pkgname", "authorwrite-bin"),
                       ("arch", "x86_64")):
        require(src[key] == [value], f"Unexpected .SRCINFO {key}.")
    require(not src["install"] and not src["epoch"], "Review .SRCINFO install/epoch.")
    for key, pattern in (("pkgver", r"[0-9]+\.[0-9]+\.[0-9]+"), ("pkgrel", r"[1-9][0-9]*")):
        require(len(src[key]) == 1 and re.fullmatch(pattern, src[key][0]),
                f"Invalid .SRCINFO {key}.")
    return {key: src[key][0] for key in ("pkgname", "pkgver", "pkgrel", "arch")}


def provenance():
    sha = os.environ.get("GITHUB_SHA")
    run = os.environ.get("GITHUB_RUN_ID")
    attempt = os.environ.get("GITHUB_RUN_ATTEMPT")
    if os.environ.get("GITHUB_ACTIONS") or run or attempt:
        require(sha and re.fullmatch(r"[1-9][0-9]*", run or "")
                and re.fullmatch(r"[1-9][0-9]*", attempt or ""), "Missing Actions run identity.")
    if not sha:
        sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    require(re.fullmatch("[0-9a-f]{40}", sha), "Invalid source commit SHA.")
    return {"commit_sha": sha, "run_id": run, "run_attempt": attempt}


def check_archive(package, src, version):
    # Never extract the archive to disk, invoke a launcher or source package metadata.
    ver = src["pkgver"][0]
    deb = f"authorwrite_{ver}_amd64.deb"
    require(src["source"] == [*FILES, "authorwrite://" + deb] and src["noextract"] == [deb],
            "Unexpected installer sources.")
    hashes = src["sha256sums"]
    require(len(hashes) == len(FILES) + 1 and all(re.fullmatch("[a-f0-9]{64}", h) for h in hashes),
            "Expected SHA-256 for every installer source and the official DEB.")
    expected = dict(zip(FILES.values(), hashes[:-1], strict=True))
    expected[PIN] = hashlib.sha256(f"{ver}\n{hashes[-1]}\n".encode()).hexdigest()
    metadata = {".BUILDINFO", ".MTREE", ".PKGINFO"}
    required = set(expected) | metadata | LINKS
    directories = {str(d) for path in required for d in PurePosixPath(path).parents if str(d) != "."}
    seen = set()
    paths = []
    content = {}
    require(package.stat().st_size <= 2 * 1024 * 1024, "Installer package is unexpectedly large.")
    with tarfile.open(package, "r|zst") as archive:
        for entry in archive:
            name = entry.name
            require(".INSTALL" not in name.split("/"), "Unexpected .INSTALL. Review before signing.")
            require(name not in seen and not {"", ".", ".."}.intersection(name.split("/"))
                    and name.isprintable(), f"Duplicate or unsafe archive path: {name!r}")
            seen.add(name)
            paths.append(name)
            require(entry.uid == entry.gid == 0, f"Unexpected file owner: {name!r}")
            if name in LINKS:
                require(entry.issym() and entry.linkname == "/" + PROGRAM, "Invalid launcher link.")
                continue
            if entry.isdir():
                require(name in directories and entry.mode == 0o755,
                        f"Unreviewed package directory or mode: {name!r}")
                continue
            require(name in required and entry.isreg(), f"Unreviewed package path: {name!r}")
            mode = 0o755 if name in (PROGRAM, LAUNCHER) else 0o644
            require(entry.mode == mode, f"Unexpected package mode: {name!r}")
            limit = 1024 * 1024 if name in metadata else 65536
            require(0 < entry.size <= limit, f"Invalid size: {name!r}")
            if name in expected or name == ".PKGINFO":
                content[name] = archive.extractfile(entry).read()
    require(not (required - seen), f"Missing package entries: {sorted(required - seen)}")
    require(hashlib.sha256(content[LAUNCHER]).hexdigest() == LAUNCHER_SHA256,
            "Compatibility launcher changed. Review before updating its checksum.")
    commands = [line.strip() for line in content[DESKTOP].decode().splitlines()
                if re.match(r"^\s*Exec\s*=", line)]
    require(commands == ["Exec=/usr/bin/authorwrite-compat %U"], "Unexpected desktop command.")
    for name, digest in expected.items():
        require(hashlib.sha256(content[name]).hexdigest() == digest, f"Installer digest mismatch: {name}")

    # Cross-check the metadata read by libarchive, which is used by pacman.
    listing = subprocess.check_output(["bsdtar", "-tf", package]).decode().splitlines()
    require([name.removesuffix("/") for name in listing] == paths,
            "Inconsistent archive paths reported by libarchive.")
    raw = subprocess.check_output(["bsdtar", "-xOqf", package, ".PKGINFO"])
    require(raw == content[".PKGINFO"], "Inconsistent .PKGINFO archive entry.")
    # The Arch implementation of repo-add uses field names as shell variables.
    # Only accept the exact keys and line format produced by this recipe.
    for line in raw.decode().split("\n"):
        require(line.isprintable() and (not line or line.startswith("#") or
                re.fullmatch(r"[a-z]+ = .+", line)), "Noncanonical .PKGINFO line.")
    pkg = fields(raw)
    allowed = {"pkgname", "pkgbase", "pkgver", "pkgdesc", "url", "arch", "builddate",
               "packager", "size", "license", "xdata", "provides", "conflict", "depend",
               "optdepend", "makedepend"}
    require(pkg.keys() <= allowed, "Unreviewed .PKGINFO field.")
    require(pkg["pkgver"] == [version], "Unexpected .PKGINFO pkgver.")
    for key in ("builddate", "size"):
        require(len(pkg[key]) == 1 and re.fullmatch(r"[1-9][0-9]*", pkg[key][0]),
                f"Unexpected .PKGINFO {key}.")
    require(pkg["xdata"] == ["pkgtype=pkg"] and len(pkg["packager"]) == 1,
            "Unexpected package type or packager field.")
    for key in ("pkgname", "pkgbase", "pkgdesc", "url", "arch", "license", "provides",
                "conflict", "depend", "optdepend", "makedepend"):
        source_key = {"conflict": "conflicts", "depend": "depends", "optdepend": "optdepends",
                      "makedepend": "makedepends"}.get(key, key)
        require(sorted(pkg[key]) == sorted(src[source_key]), f"Unexpected .PKGINFO {key}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--create-manifest", action="store_true", help="build job only")
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    source = (ROOT / ".SRCINFO").read_bytes()
    src = fields(source)
    manifest = identity(src)
    version = f"{manifest['pkgver']}-{manifest['pkgrel']}"
    filename = f"authorwrite-bin-{version}-x86_64.pkg.tar.zst"
    folder = args.directory.absolute()
    package, record = folder / filename, folder / "manifest.json"
    expected = {package} if args.create_manifest else {package, record}
    require(folder.is_dir() and not folder.is_symlink() and set(folder.iterdir()) == expected,
            f"Expected only {filename}" + ("" if args.create_manifest else " and manifest.json"))
    for path in expected:
        require(not path.is_symlink() and path.is_file() and path.stat().st_size,
                f"Expected nonempty regular file: {path.name}")
    with package.open("rb") as stream:
        checksum = hashlib.file_digest(stream, "sha256").hexdigest()
    manifest.update(provenance(), filename=filename, sha256=checksum,
                    srcinfo_sha256=hashlib.sha256(source).hexdigest())
    # Exact canonical JSON also rejects duplicate keys, unknown fields and type coercion.
    encoded = (json.dumps(manifest, sort_keys=True, indent=2) + "\n").encode()
    if not args.create_manifest:
        require(record.stat().st_size == len(encoded) and record.read_bytes() == encoded,
                "Manifest mismatch. Check run, attempt, commit, .SRCINFO and package SHA-256.")
    check_archive(package, src, version)
    if args.create_manifest:
        with record.open("xb") as stream:
            stream.write(encoded)
    print(f"Verified {filename}  SHA-256 {checksum}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, tarfile.TarError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"ERROR: Cannot verify package: {error}") from error
