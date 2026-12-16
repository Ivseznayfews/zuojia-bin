"""Offline tests for the per-user installer. Never start an application."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tarfile
import tempfile
from unittest.mock import patch


launcher = Path(__file__).resolve().parents[1] / "authorwrite.py"
prepare = runpy.run_path(str(launcher))["prepare"]
os.environ.pop("DBUS_SESSION_BUS_ADDRESS", None)


def fixture(root, version, name="./opt/作家助手/authorwrite", link=False):
    with tarfile.open(root / "data.tar.xz", "w:xz") as archive:
        entry = tarfile.TarInfo(name)
        entry.mode = 0o4755
        if link:
            entry.type, entry.linkname = tarfile.SYMTYPE, "/bin/false"
            archive.addfile(entry)
        else:
            content = b"\x7fELF\x02\x01" + bytes(12) + b"\x3e\x00" + version.encode()
            entry.size = len(content)
            archive.addfile(entry, io.BytesIO(content))
    deb = root / "official.deb"
    subprocess.run(["bsdtar", "--format", "ar", "-cf", deb, "data.tar.xz"], cwd=root, check=True)
    digest = hashlib.sha256(deb.read_bytes()).hexdigest()
    (root / "upstream").write_text(f"{version}\n{digest}\n")
    return deb


def reject(message, *args):
    try:
        prepare(*args)
    except ValueError as error:
        assert message in str(error), error
    else:
        raise SystemExit(f"Unsafe installation accepted: {message}")


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    data = root / "data"
    deb = fixture(root, "5.1.0")
    with patch("os.geteuid", return_value=0):
        reject("普通用户", root, data)
    (root / "corrupt.deb").write_bytes(b"corrupt")
    reject("SHA-256", root, data, root / "corrupt.deb")
    assert not list(data.glob(".install-*"))
    (root / "download.sh").write_text(
        'set -eu\ncd "$(dirname "$0")"\n'
        '[[ "$1" == authorwrite://authorwrite_5.1.0_amd64.deb ]]\n'
        'echo download >> calls\ncp official.deb "$2"\n'
    )
    with ThreadPoolExecutor(2) as pool:
        first, second = pool.map(lambda _: prepare(root, data), range(2))
    assert first == second and (root / "calls").read_text() == "download\n"
    assert first.stat().st_mode & 0o7777 == 0o755
    (root / "download.sh").unlink()
    assert prepare(root, data) == first
    for name, link, error in [
        ("./opt/作家助手/../../../escape", False, "路径"),
        ("./opt/作家助手/authorwrite", True, "链接"),
        ("./opt/作家助手/other", False, "可执行"),
    ]:
        reject(error, root, data, fixture(root, "5.2.0", name, link))
        assert first.exists() and not list(data.glob("5.2.0-*")) and not (root / "escape").exists()
    deb = fixture(root, "5.2.0")
    shutil.copyfile(launcher, root / "authorwrite")
    (root / "authorwrite-prepare").symlink_to("authorwrite")
    result = subprocess.check_output(
        [sys.executable, "-I", root / "authorwrite-prepare", deb],
        env={**os.environ, "XDG_DATA_HOME": tmp}, text=True,
    )
    assert Path(result.strip()).read_bytes().endswith(b"5.2.0")
    upgraded = prepare(root, data, deb)
    assert first.exists() and upgraded != first and upgraded.read_bytes().endswith(b"5.2.0")
    (root / "alias").symlink_to(data)
    reject("权限", root, root / "alias")

print("PASS: installer permissions, checksum, safe extraction, concurrent and offline launches, upgrade")
