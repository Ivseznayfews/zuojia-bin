"""Exercise the real verifier with small, deliberately invalid copies of a build."""
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile

verifier = Path(__file__).resolve().parents[1] / "scripts/verify-package.py"
artifact = Path(sys.argv[1]).resolve()
manifest = json.loads((artifact / "manifest.json").read_bytes())
pkg = artifact / manifest["filename"]


def check(path, *, create=False, reject=None, **env):
    cmd = [sys.executable, "-I", verifier]
    if create:
        cmd.append("--create-manifest")
    result = subprocess.run([*cmd, path], capture_output=True, text=True, env={**os.environ, **env})
    if reject is None:
        if result.returncode:
            raise SystemExit(result.stderr)
    elif result.returncode == 0 or reject not in result.stderr:
        raise SystemExit(f"Expected rejection for {reject!r}, got {result!r}")
    else:
        print(f"Rejected as expected: {reject}")


check(artifact)
check(artifact, reject="Manifest mismatch", GITHUB_SHA="0" * 40)
check(artifact, reject="Manifest mismatch", GITHUB_SHA=manifest["commit_sha"],
      GITHUB_RUN_ID="999999999999", GITHUB_RUN_ATTEMPT="42")

# The installer contains only reviewed files. Never execute the package under test.
program = "opt/作家助手/authorwrite"
link = "usr/bin/authorwrite"
desktop = "usr/share/applications/authorwrite.desktop"
entries = {}
modes = {}
with tarfile.open(pkg, "r|zst") as source:
    for member in source:
        if not member.isdir():
            entries[member.name] = None if member.issym() else source.extractfile(member).read()
            modes[member.name] = member.mode


def fixture(changes, reason):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)
        with tarfile.open(path / pkg.name, "w:zst") as out:
            for name, value in (entries | changes).items():
                info = tarfile.TarInfo(name)
                info.mode = modes.get(name, 0o644)
                if value is None:
                    info.type, info.linkname = tarfile.SYMTYPE, "/" + program
                    out.addfile(info)
                else:
                    info.size = len(value)
                    out.addfile(info, io.BytesIO(value))
        check(path, create=True, reject=reason)
        if reason is None:
            check(path)
            with (path / pkg.name).open("ab") as stream:
                stream.write(b"changed")
            check(path, reject="Manifest mismatch")


fixture({}, None)
fixture({".INSTALL": b"unexpected"}, "Unexpected .INSTALL")
fixture({"./.INSTALL": b"unexpected"}, "Unexpected .INSTALL")
fixture({"usr/share/libalpm/hooks/a.hook": b"unexpected"}, "Unreviewed package path")
fixture({".PKGINFO": entries[".PKGINFO"] + b"extra = value\n"}, "Unreviewed .PKGINFO")
for field in ("pkgname", "pkgver", "arch", "size", "builddate"):
    fixture({".PKGINFO": entries[".PKGINFO"] + f"{field} = wrong\n".encode()}, f".PKGINFO {field}")
fixture({".PKGINFO": entries[".PKGINFO"] + b"xdata = extra\n"}, "Unexpected package type")
fixture({desktop: b"Exec=/bin/false\n"}, "Unexpected desktop command")
for path in (program, "opt/作家助手/upstream", "opt/作家助手/download.sh",
             "usr/share/icons/hicolor/scalable/apps/authorwrite.svg"):
    fixture({path: b"changed"}, "Installer digest mismatch")
fixture({"opt/作家助手/resources/app.asar": b"vendor application"}, "Unreviewed package path")
fixture({"usr/bin/authorwrite-prepare": b"changed"}, "Invalid launcher link")
fixture({"usr/bin/authorwrite-compat": b"changed"}, "Compatibility launcher changed")
fixture({link: b"changed"}, "Invalid launcher link")
