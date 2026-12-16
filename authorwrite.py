#!/usr/bin/python3 -I
"""Install the version pinned by pacman into the current user's data directory."""

import fcntl
import hashlib
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile


def notify(message):
    print(message, file=sys.stderr, flush=True)
    if os.environ.get("DBUS_SESSION_BUS_ADDRESS"):
        try:
            subprocess.run(["/usr/bin/notify-send", "作家助手", message],
                           stderr=subprocess.DEVNULL, timeout=3, check=False)
        except (OSError, subprocess.TimeoutExpired):
            pass  # A notification daemon is optional.


def check_program(program):
    if program.is_symlink() or not program.is_file() or not os.access(program, os.X_OK):
        raise ValueError("缺少可执行的作家助手程序")
    with program.open("rb") as stream:
        header = stream.read(20)
    if not header.startswith(b"\x7fELF\x02\x01") or header[18:20] != b"\x3e\x00":
        raise ValueError("客户端不是 x86_64 可执行文件")


def unpack(deb, destination, digest):
    # Read the checked file through the same descriptor. Never execute DEB scripts.
    with deb.open("rb") as source:
        if hashlib.file_digest(source, "sha256").hexdigest() != digest:
            raise ValueError("官网安装包 SHA-256 校验失败")
        source.seek(0)
        destination.mkdir(mode=0o700)
        with subprocess.Popen(["/usr/bin/bsdtar", "-xOf", "-", "data.tar.xz"],
                              stdin=source, stdout=subprocess.PIPE) as process:
            with tarfile.open(fileobj=process.stdout, mode="r|xz") as archive:
                for entry in archive:
                    name = PurePosixPath(entry.name)
                    if name.is_absolute() or ".." in name.parts:
                        raise ValueError("安装包内的路径不安全")
                    if not name.is_relative_to("opt/作家助手"):
                        continue
                    target = destination / name.relative_to("opt/作家助手")
                    if entry.isdir():
                        target.mkdir(parents=True, exist_ok=True)
                        continue
                    if not entry.isreg():
                        raise ValueError("安装包包含未审核的链接或特殊文件")
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with archive.extractfile(entry) as src, target.open("xb") as out:
                        shutil.copyfileobj(src, out)
                    target.chmod(0o755 if entry.mode & 0o111 else 0o644)
            # Drain any tar padding before checking the outer archive reader.
            while process.stdout.read(65536):
                pass
            if process.wait():
                raise ValueError("无法读取官网安装包")
    check_program(destination / "authorwrite")


def prepare(assets, data, local_deb=None):
    if os.geteuid() == 0:
        raise ValueError("请使用普通用户运行，勿使用 sudo")
    version, digest = (assets / "upstream").read_text(encoding="ascii").splitlines()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version) or not re.fullmatch("[a-f0-9]{64}", digest):
        raise ValueError("版本或校验值格式错误")
    data.mkdir(parents=True, exist_ok=True, mode=0o700)
    if data.is_symlink() or data.stat().st_uid != os.geteuid() or data.stat().st_mode & 0o022:
        raise ValueError("客户端目录归属或权限不安全")
    target = data / f"{version}-{digest}"
    program = target / "authorwrite"
    # Concurrent desktop launches share one download. Only a complete installation
    # is renamed into place, leaving previous versions intact for offline rollback.
    with (data / ".install.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if target.is_symlink():
            raise ValueError("客户端目录不能是符号链接")
        if not target.exists():
            with tempfile.TemporaryDirectory(dir=data, prefix=".install-") as tmp:
                deb = Path(tmp) / "official.deb"
                if local_deb:
                    shutil.copyfile(local_deb, deb)
                else:
                    notify(f"首次启动 {version}，正在从阅文官网下载并校验客户端，请稍候。")
                    subprocess.run(["/usr/bin/bash", assets / "download.sh",
                                    f"authorwrite://authorwrite_{version}_amd64.deb", deb],
                                   check=True, env={**os.environ, "AUTHORWRITE_DRY_RUN": "0"})
                stage = Path(tmp) / "app"
                unpack(deb, stage, digest)
                stage.rename(target)
        check_program(program)
    return program


def main():
    assets = Path(__file__).resolve().parent
    base = Path(os.environ.get("XDG_DATA_HOME", ""))
    if not base.is_absolute():
        base = Path.home() / ".local/share"
    prepare_only = Path(sys.argv[0]).name == "authorwrite-prepare"
    if prepare_only and len(sys.argv) > 2:
        sys.exit("Usage: authorwrite-prepare [official.deb]")
    local_deb = Path(sys.argv[1]) if prepare_only and len(sys.argv) == 2 else None
    try:
        program = prepare(assets, base / "authorwrite-bin", local_deb)
        if prepare_only:
            print(program)
        else:
            os.execv(program, [str(program), *sys.argv[1:]])
    except (OSError, ValueError, tarfile.TarError, subprocess.CalledProcessError) as error:
        print(error, file=sys.stderr)
        notify("客户端准备失败。请检查网络与磁盘空间，执行 sudo pacman -Syu 后重试。"
               "在终端运行 authorwrite-prepare 可查看详情。")
        sys.exit(1)


if __name__ == "__main__":
    main()
